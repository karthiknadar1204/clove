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
import time
import uuid
from http.server import HTTPServer
from pathlib import Path
from xml.etree import ElementTree

from test_signed_update import SPARKLE, handler, sign
from verify_phase11_artifact import ROOT, DISTRIBUTION_FEED, Rejected, feed_kind, require, verify_update_policy

LAUNCHCTL_SERVICE_NOT_FOUND = 113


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


def build_installer(directory, tools, bundle, env):
    sources = tools.parents[2] / 'checkouts/Sparkle/sparkle-cli'
    framework = tools / 'Sparkle.xcframework/macos-arm64_x86_64'
    cli = directory / 'Installer.app/Contents/MacOS/Installer'
    cli.parent.mkdir(parents=True)
    (cli.parents[1] / 'Info.plist').write_bytes(plistlib.dumps({
        'CFBundleIdentifier': bundle + '.installer', 'CFBundleVersion': '1',
        'CFBundleName': cli.name, 'CFBundleExecutable': cli.name, 'LSUIElement': True,
    }))
    subprocess.run(['clang', '-fobjc-arc', '-DSPU_OBJC_DIRECT_MEMBERS=__attribute__((objc_direct_members))',
                    '-DSPU_OBJC_DIRECT=__attribute__((objc_direct))', '-F', framework, '-framework', 'Sparkle',
                    '-framework', 'Cocoa', '-Xlinker', '-rpath', '-Xlinker', framework,
                    sources / 'main.m', sources / 'SPUCommandLineDriver.m', sources / 'SPUCommandLineUserDriver.m',
                    '-o', cli], check=True, env=env)
    subprocess.run(['codesign', '--force', '--sign', '-', cli.parents[2]], check=True, env=env)
    return cli


def wait_for(condition, failure):
    deadline = time.monotonic() + 10
    while not condition():
        require(time.monotonic() < deadline, failure)
        time.sleep(0.05)


def check_installation(probe, cli, bundle, archive, tampered, env):
    app = probe.parents[2]
    state = app.parent / 'probe-state'
    restored = app.parent / 'restored-state'
    command = [cli, '--check-immediately', '--verbose', '--user-agent-name', 'UpdateCheck',
               '--', app, '-AppleLanguages', '(en)']
    jobs = [f'gui/{os.getuid()}/{bundle}-sparkle-{role}' for role in ('updater', 'progress')]

    def idle():
        return all(subprocess.run(['/bin/launchctl', 'print', job], capture_output=True).returncode == LAUNCHCTL_SERVICE_NOT_FOUND
                   for job in jobs)

    def check_version(version):
        subprocess.run(['codesign', '--verify', '--strict', app], check=True, env=env)
        info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
        require(info['CFBundleIdentifier'] == bundle and info['CFBundleVersion'] == version, 'installed-version')

    check_version('1')
    old = subprocess.Popen([probe, '--wait-for-update'], env=env)
    try:
        wait_for(state.exists, 'probe-launch')
        saved = state.read_bytes()
        signed = archive.read_bytes()
        archive.write_bytes(tampered)
        try:
            result = subprocess.run(command, capture_output=True, timeout=30, env=env, text=True)
            require(result.returncode == 1 and 'improperly signed' in result.stderr,
                    ('installer-tamper-rejection', result.returncode, result.stderr[:800]))
        finally:
            archive.write_bytes(signed)
        wait_for(idle, 'installer-cleanup')
        check_version('1')
        require(old.poll() is None and not restored.exists(), 'unexpected-relaunch')
        subprocess.run(command, check=True, timeout=30, env=env)
        require(old.wait(timeout=10) == 0, 'old-process-exit')
        wait_for(restored.exists, 'missing-relaunch')
        check_version('2')
        require(saved and restored.read_bytes() == saved == state.read_bytes(), 'lost-local-state')
    finally:
        if old.poll() is None:
            old.terminate()
            old.wait(timeout=5)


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
        cli = build_installer(directory, tools, bundle, env)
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
            tampered = received.read_bytes()
            require(tampered != archive.read_bytes(), 'missing-archive-tampering')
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
            signed_feed = feed.read_bytes()
            feed.write_bytes(signed_feed.replace(bundle.encode(), b'org.example.unrelated'))
            run_tool('sign_update', feed)
            run_tool('sign_update', '--verify', feed)
            check_feed('wrong-bundle')
            feed.write_bytes(signed_feed)
            check_installation(probe, cli, bundle, archive, tampered, env)
        finally:
            server.shutdown()
            thread.join()


if __name__ == '__main__':
    os.umask(0o077)
    scratch = ROOT / 'build/qa-updates'
    scratch.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=scratch) as directory:
        exercise(Path(directory))
    print('Passed signed feed, bundle identity, tamper rejection, retry, extraction, install, relaunch and local state')
