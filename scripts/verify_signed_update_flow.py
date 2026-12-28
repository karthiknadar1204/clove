#!/usr/bin/env python3
import base64
import hashlib
import http.client
import os
import plistlib
import secrets
import subprocess
import tempfile
import threading
import uuid
from http.server import HTTPServer
from pathlib import Path
from xml.etree import ElementTree

from test_signed_update import SPARKLE, handler, sign
from verify_phase11_artifact import ROOT, DISTRIBUTION_FEED, Rejected, feed_kind, require, verify_update_policy


def check_policy(settings):
    for feed, expected in [('', 'disabled'), (DISTRIBUTION_FEED, 'distribution'),
                           ('http://127.0.0.1:1024/appcast.xml', 'loopback'),
                           ('http://127.0.0.1:65535/appcast.xml', 'loopback')]:
        require(feed_kind(feed) == expected, 'feed-policy')
        verify_update_policy({**settings, 'SUFeedURL': feed}, feed)
    for invalid in ['https://meetmorrow.space.example.org/updates/morrow/appcast.xml',
                    'http://127.0.0.1:65536/appcast.xml', 'http://127.0.0.1:1023/appcast.xml',
                    'http://127.0.0.1:9000/appcast.xml?query=1', 'file:///tmp/appcast.xml']:
        try:
            feed_kind(invalid)
        except Rejected:
            continue
        raise Rejected('unsafe-feed-accepted')
    for interval in [1728000, None, False, '0']:
        try:
            verify_update_policy({**settings, 'SUFeedURL': '', 'SUSignedFeedFailureExpirationInterval': interval}, '')
        except Rejected:
            continue
        raise Rejected('invalid-expiration-accepted')


def build_probe(directory, tools):
    probe = directory / 'UpdateCheck.app/Contents/MacOS/UpdateCheck'
    probe.parent.mkdir(parents=True)
    framework = tools / 'Sparkle.xcframework/macos-arm64_x86_64'
    subprocess.run(['swiftc', '-swift-version', '6', '-F', framework, '-framework', 'Sparkle', '-Xlinker',
                    '-rpath', '-Xlinker', framework, '-module-cache-path', directory.parent / 'modules',
                    Path(__file__).with_name('SparkleFeedProbe.swift'), '-o', probe], check=True)
    return probe


def candidate(probe, metadata, prefix, directory, env):
    app = probe.parents[2]
    package = directory / 'candidate.zip'
    for version, source in [('2', ''), ('1', prefix + 'appcast.xml')]:
        info = {**metadata, 'CFBundleVersion': version, 'CFBundleShortVersionString': f'0.{version}.0', 'SUFeedURL': source}
        (app / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
        subprocess.run(['codesign', '--force', '--sign', '-', app], check=True, env=env)
        if version == '2':
            subprocess.run(['/usr/bin/ditto', '-ck', '--keepParent', app, package], check=True, env=env)
    return package


def download(server, path):
    connection = http.client.HTTPConnection(*server.server_address, timeout=5)
    try:
        connection.request('GET', '/Morrow.zip')
        with connection.getresponse() as response:
            require(response.status == 200, 'payload-response')
            path.write_bytes(response.read())
    finally:
        connection.close()


def exercise(directory):
    settings = plistlib.loads((ROOT / 'Config/Morrow-Release.plist').read_bytes())
    check_policy(settings)
    tools = ROOT / 'build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle'
    probe = build_probe(directory, tools)
    env = dict(os.environ, CFFIXED_USER_HOME=str(directory), TMPDIR=str(directory), HOME=str(directory))
    seed = secrets.token_bytes(32)
    public = subprocess.check_output([probe, '--public-key'], input=seed, env=env).decode().strip()

    def run_tool(name, *args):
        subprocess.run([tools / 'bin' / name, '--ed-key-file', '-', *args],
                       check=True, input=base64.b64encode(seed), env=env, timeout=35)

    def check_feed(expected):
        result = subprocess.run([probe, '-AppleLanguages', '(en)'], capture_output=True,
                                timeout=25, env=env, text=True)
        require(result.returncode == 0 and result.stdout.strip() == expected,
                ('framework-probe', expected, result.returncode, result.stdout, result.stderr[:500]))

    staging = directory / 'staging'
    staging.mkdir()
    feed, archive = staging / 'appcast.xml', staging / 'Morrow.zip'
    with HTTPServer(('127.0.0.1', 0), handler(feed, archive, 'sequence')) as server:
        prefix = f'http://127.0.0.1:{server.server_port}/'
        bundle = f'com.karthiknadar.clove.update-check-{uuid.uuid4()}'
        metadata = {
            **settings, 'CFBundleIdentifier': bundle, 'CFBundlePackageType': 'APPL',
            'CFBundleExecutable': probe.name, 'CFBundleName': probe.name, 'LSUIElement': True,
            'LSMinimumSystemVersion': '14.0', 'SUPublicEDKey': public,
        }
        package = candidate(probe, metadata, prefix, directory, env)
        sha256 = hashlib.sha256(package.read_bytes()).hexdigest()
        sign(package, sha256, staging, prefix, bundle, run_tool)
        enclosure = ElementTree.parse(feed).find('channel/item/enclosure')
        signature = enclosure.attrib[SPARKLE + 'edSignature']
        received = directory / 'download.zip'
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            check_feed('invalid-signature')
            check_feed('accepted')
            download(server, received)
            require(received.read_bytes() != archive.read_bytes(), 'missing-archive-tampering')
            verification = subprocess.run([tools / 'bin/sign_update', '--ed-key-file', '-', '--verify', received, signature],
                                          env=env, input=base64.b64encode(seed), capture_output=True, timeout=15)
            require(verification.returncode == 1 and b'failed to pass signing verification' in verification.stdout,
                    'tampered-archive')
            check_feed('accepted')
            download(server, received)
            run_tool('sign_update', '--verify', received, signature)
            require(hashlib.sha256(received.read_bytes()).hexdigest() == sha256, 'zip-hash')
            extracted = directory / 'extracted'
            subprocess.run(['/usr/bin/ditto', '-xk', received, extracted], check=True, env=env)
            app = extracted / 'UpdateCheck.app'
            subprocess.run(['codesign', '--verify', '--strict', app], check=True, env=env)
            require(plistlib.loads((app / 'Contents/Info.plist').read_bytes())['CFBundleVersion'] == '2',
                    'extracted-version')
            feed.write_bytes(feed.read_bytes().replace(bundle.encode(), b'org.example.unrelated'))
            run_tool('sign_update', feed)
            run_tool('sign_update', '--verify', feed)
            check_feed('wrong-bundle')
        finally:
            server.shutdown()
            thread.join()


if __name__ == '__main__':
    os.umask(0o077)
    scratch = ROOT / 'build/qa-updates'
    scratch.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=scratch) as directory:
        exercise(Path(directory))
    print('Passed signed feed, bundle identity, tamper rejection, retry and archive extraction')
