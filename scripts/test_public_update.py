#!/usr/bin/env python3
import argparse
import base64
import hashlib
import json
import os
import secrets
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from test_signed_update import sparkle_bin
from verify_phase11_artifact import ROOT, Rejected, require
from verify_public_update import PREFIX, verify, verify_archive, verify_billing, verify_feed, verify_staging


def rejected(reason, operation, *args):
    try:
        operation(*args)
    except Rejected as error:
        require(str(error) == reason, f'expected {reason}, received {error}')
        return
    raise AssertionError(f'Accepted invalid input for {reason}')


def exercise(work, preview):
    report = json.loads((preview / 'local-verification.json').read_bytes())
    version, build = report['version'], report['build']
    seed = secrets.token_bytes(32)
    key = Ed25519PrivateKey.from_private_bytes(seed).public_key()
    env = dict(os.environ, HOME=str(work), CFFIXED_USER_HOME=str(work), TMPDIR=str(work))

    def sparkle(name, *args):
        return subprocess.run([sparkle_bin() / name, '--ed-key-file', '-', *args], check=True,
                              capture_output=True, input=base64.b64encode(seed), timeout=35, env=env).stdout

    stage = work / 'staging'
    stage.mkdir()
    archive = stage / f'Morrow-{version}-{build}.zip'
    shutil.copyfile(preview / f'Morrow-{version}-Preview.zip', archive)
    data = archive.read_bytes()
    require(hashlib.sha256(data).hexdigest() == report['zip_sha256'], 'preview-checksum')
    rejected('preview-or-test-product', verify, stage, report, 0)
    rejected('update-feed', verify_archive, data, version, build)
    with zipfile.ZipFile(archive) as bundle:
        rejected('sandbox-archive', verify_billing, bundle.read('Morrow.app/Contents/MacOS/Morrow'))
    notes = archive.with_suffix('.txt')
    notes.write_text('Offline validation with a disposable test key.')
    sparkle('generate_appcast', '--maximum-deltas', '0', '--embed-release-notes', '--download-url-prefix',
            'http://127.0.0.1:3131/', stage)
    notes.unlink()
    feed = stage / 'appcast.xml'
    rejected('download-url', verify_feed, feed.read_bytes(), key, 0)
    signature = sparkle('sign_update', '-p', archive).strip()
    original = feed.read_bytes().replace(b'http://127.0.0.1:3131/', PREFIX.encode())
    original = original.replace(b'<enclosure ', b'<enclosure sparkle:edSignature="' + signature + b'" ')

    def signed(xml):
        feed.write_bytes(xml)
        sparkle('sign_update', feed)
        return feed.read_bytes()

    valid = signed(original)
    xml, payload, filename, release, number = verify_staging(stage, key, 0)
    require((filename, release, number) == (archive.name, version, build), 'feed-metadata')
    require(xml == valid and data == payload, 'staged-pair')
    notes.write_text('Unintended extra release file')
    rejected('staging-files', verify_staging, stage, key, 0)
    notes.unlink()
    archive.write_bytes(data[:-1])
    rejected('archive-length', verify_staging, stage, key, 0)
    archive.write_bytes(data[:-1] + bytes([data[-1] ^ 1]))
    rejected('archive-signature', verify_staging, stage, key, 0)
    archive.write_bytes(data)
    untrusted_key = Ed25519PrivateKey.generate().public_key()
    rejected('feed-signature', verify_staging, stage, untrusted_key, 0)
    rejected('feed-signature', verify_feed, valid.replace(b'Offline', b'Changed'), key, 0)
    rejected('signed-feed-length', verify_feed, valid + b'changed', key, 0)
    rejected('build-order', verify_feed, valid, key, int(build))
    rejected('download-url', verify_feed, signed(original.replace(b'.space/', b'.space.example.org/')), key, 0)
    rejected('feed-identity', verify_feed, signed(original.replace(b'com.karthiknadar.clove', b'org.example')), key, 0)
    rejected('embedded-release-notes', verify_feed, signed(original.replace(b'plain-text', b'html')), key, 0)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('preview', type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(dir=ROOT / 'build', prefix='release-prep-update-') as scratch:
        exercise(Path(scratch), args.preview)
    print('Passed offline Sparkle checks with a disposable signing key. The private Morrow preview was rejected.')
