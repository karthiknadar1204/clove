#!/usr/bin/env python3
import argparse
import base64
import hashlib
import io
import json
import plistlib
import re
import zipfile
from pathlib import Path
from xml.etree import ElementTree as XML

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey

from test_signed_update import SPARKLE
from verify_phase11_artifact import BUNDLE, DISTRIBUTION_FEED, ROOT, Rejected, require, verify_update_policy

PREFIX = DISTRIBUTION_FEED.removesuffix('appcast.xml')


def verify_signature(public_key, signature, data, reason):
    try:
        public_key.verify(base64.b64decode(signature, validate=True), data)
    except (InvalidSignature, ValueError) as error:
        raise Rejected(reason) from error


def verify_feed(data, public_key, previous_build):
    body, marker, trailer = data.rpartition(b'<!-- sparkle-signatures:\n')
    match = re.fullmatch(rb'edSignature: (\S+)\nlength: (\d+)\n-->\n?', trailer)
    require(marker and match and int(match[2]) == len(body), 'signed-feed-length')
    verify_signature(public_key, match[1], body, 'feed-signature')
    root = XML.fromstring(body)
    require(root.tag == 'rss' and [node.tag for node in root] == ['channel'], 'feed-channel')
    channel = root.find('channel')
    require([n.text for n in channel.findall(SPARKLE + 'bundleIdentifier')] == [BUNDLE], 'feed-identity')
    require(len(channel.findall('item')) == 1, 'one-release')
    item = channel.find('item')
    expected = {'title', 'pubDate', SPARKLE + 'version', SPARKLE + 'shortVersionString',
                SPARKLE + 'minimumSystemVersion', 'description', 'enclosure'}
    require(len(item) == len(expected) and {child.tag for child in item} == expected, 'feed-fields')
    version = item.findtext(SPARKLE + 'shortVersionString', '')
    build = item.findtext(SPARKLE + 'version', '')
    require(re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+', version), 'release-version')
    require(re.fullmatch(r'[1-9][0-9]*', build) and int(build) > previous_build >= 0, 'build-order')
    require(item.findtext(SPARKLE + 'minimumSystemVersion') == '14.0', 'minimum-macos')
    notes = item.find('description')
    require(notes.get(SPARKLE + 'format') == 'plain-text' and len(notes) == 0 and (notes.text or '').strip(),
            'embedded-release-notes')
    enclosure = item.find('enclosure')
    name = f'Morrow-{version}-{build}.zip'
    require(enclosure.get('url') == PREFIX + name, 'download-url')
    require(enclosure.get('type') in ('application/octet-stream', 'application/zip'), 'download-type')
    require(set(enclosure.attrib) == {'url', 'length', 'type', SPARKLE + 'edSignature'}, 'enclosure-fields')
    return name, version, build, enclosure


def verify_archive(data, version, build):
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        info = plistlib.loads(archive.read('Morrow.app/Contents/Info.plist'))
        require(info['CFBundleIdentifier'] == BUNDLE and info['CFBundleExecutable'] == 'Morrow' and
                info['CFBundleVersion'] == build and info['CFBundleShortVersionString'] == version and
                info['LSMinimumSystemVersion'] == '14.0', 'archive-identity')
        verify_update_policy(info, DISTRIBUTION_FEED)
        binary = archive.read('Morrow.app/Contents/MacOS/Morrow')
        verify_billing(binary)


def verify_billing(binary):
    test_product = json.loads((ROOT / 'docs/phase-05/dodo-test-resources.json').read_text())['product_id']
    require(not any(value in binary for value in (test_product.encode(), b'test.dodopayments.com',
                                                  b'test.checkout.dodopayments.com')), 'sandbox-archive')


def verify_staging(directory, public_key, previous_build):
    feed = directory / 'appcast.xml'
    require(feed.is_file() and not feed.is_symlink(), 'appcast-file')
    require(feed.stat().st_size <= 1024 * 1024, 'oversized-feed')
    xml = feed.read_bytes()
    name, version, build, enclosure = verify_feed(xml, public_key, previous_build)
    archive = directory / name
    require(archive.is_file() and not archive.is_symlink() and set(directory.iterdir()) == {feed, archive},
            'staging-files')
    data = archive.read_bytes()
    require(str(len(data)) == enclosure.get('length'), 'archive-length')
    verify_signature(public_key, enclosure.get(SPARKLE + 'edSignature'), data, 'archive-signature')
    return xml, data, name, version, build


def verify(directory, report, previous_build):
    require(report.get('scope') != 'local-preview' and report.get('dodo') == 'live', 'preview-or-test-product')
    require(report.get('feed') == 'distribution', 'distribution-only')
    require(all(report.get(k) is True for k in ('passed', 'developer_id', 'staple', 'gatekeeper')), 'release-evidence')
    key = plistlib.loads((ROOT / 'Config/Morrow-Release.plist').read_bytes())['SUPublicEDKey']
    public_key = Ed25519PublicKey.from_public_bytes(base64.b64decode(key, validate=True))
    xml, data, name, version, build = verify_staging(directory, public_key, previous_build)
    require((version, build) == (report['version'], report['build']), 'release-metadata')
    require(hashlib.sha256(data).hexdigest() == report['zip_sha256'], 'release-checksum')
    verify_archive(data, version, build)
    return {'passed': True, 'scope': 'offline-hosting-check', 'version': version, 'build': build,
            'archive': PREFIX + name, 'archive_sha256': report['zip_sha256'],
            'feed': DISTRIBUTION_FEED, 'feed_sha256': hashlib.sha256(xml).hexdigest()}


def main():
    parser = argparse.ArgumentParser(description='Check a signed Morrow staging directory against a trusted final release report. No uploads.')
    parser.add_argument('directory', type=Path)
    parser.add_argument('--verification', type=Path, required=True)
    parser.add_argument('--previous-build', type=int, required=True, help='Last published build number, or 0 for the first release')
    args = parser.parse_args()
    try:
        result = verify(args.directory, json.loads(args.verification.read_bytes()), args.previous_build)
    except Rejected as error:
        result = {'passed': False, 'failed': str(error)}
    except (OSError, ValueError, KeyError, AttributeError, TypeError, XML.ParseError, zipfile.BadZipFile,
            plistlib.InvalidFileException) as error:
        result = {'passed': False, 'failed': type(error).__name__}
    print(json.dumps(result, indent=2))
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
