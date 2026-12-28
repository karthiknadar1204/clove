#!/usr/bin/env python3
import argparse
import base64
import hashlib
import json
import os
import plistlib
import re
import shutil
import stat
import subprocess
import tempfile
import zipfile
from datetime import datetime, timezone
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
TEAM = '2R4H96945K'
BUNDLE = 'com.karthiknadar.clove'
DISTRIBUTION_FEED = 'https://meetmorrow.space/updates/morrow/appcast.xml'
ARCHS = ('arm64', 'x86_64')
HELPERS = (
    'Autoupdate',
    'Updater.app/Contents/MacOS/Updater',
    'XPCServices/Installer.xpc/Contents/MacOS/Installer',
    'XPCServices/Downloader.xpc/Contents/MacOS/Downloader',
)


class Rejected(Exception):
    pass


def require(condition, check):
    if not condition:
        raise Rejected(check)


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, timeout=90)


def extract(archive, directory, expected_hash):
    local = directory / 'preview.zip'
    shutil.copyfile(archive, local)
    digest = hashlib.sha256(local.read_bytes()).hexdigest()
    require(digest == expected_hash.lower(), 'zip-sha256')
    with zipfile.ZipFile(local) as bundle:
        for item in bundle.infolist():
            path = PurePosixPath(item.filename)
            require(path.parts[0] in ('Morrow.app', '__MACOSX') and '..' not in path.parts,
                    'zip-member-path')
            if stat.S_ISLNK(item.external_attr >> 16):
                target = PurePosixPath(bundle.read(item).decode())
                require(not target.is_absolute() and '..' not in target.parts, 'zip-link-target')
    extracted = directory / 'extracted'
    run('/usr/bin/ditto', '-x', '-k', local, extracted)
    app = extracted / 'Morrow.app'
    require(list(extracted.iterdir()) == [app] and not app.is_symlink(), 'zip-root')
    return app, digest


def verify_signing(binary, is_main):
    require(os.access(binary, os.X_OK), 'executable-permission')
    run('/usr/bin/codesign', '--verify', '--strict', '--all-architectures', binary)
    archs = run('/usr/bin/lipo', '-archs', binary).stdout.decode().split()
    require(set(archs) == set(ARCHS), 'universal-binary')
    for arch in ARCHS:
        display = ('/usr/bin/codesign', '--display', '--arch', arch)
        metadata = run(*display, '--verbose=4', binary).stderr.decode()
        require(f'TeamIdentifier={TEAM}' in metadata.splitlines(), f'{binary.name}-signing-team')
        require('Authority=Developer ID Application:' in metadata and
                'Authority=Developer ID Certification Authority' in metadata and
                'Authority=Apple Root CA' in metadata, 'developer-id-chain')
        require(re.search(r'^Timestamp=.+', metadata, re.MULTILINE), f'{binary.name}-secure-timestamp')
        require(re.search(r'flags=0x[0-9a-f]+\(.*\bruntime\b', metadata), f'{binary.name}-hardened-runtime')
        raw = run(*display, '--entitlements', '-', '--xml', binary).stdout
        entitlements = plistlib.loads(raw) if raw else {}
        require(not any(name.startswith('com.apple.security.cs.') or name.endswith('get-task-allow')
                        for name in entitlements), 'debug-or-runtime-exceptions')
        if is_main:
            require(entitlements == {
                'com.apple.application-identifier': f'{TEAM}.{BUNDLE}',
                'com.apple.developer.team-identifier': TEAM,
                'com.apple.security.personal-information.calendars': True,
                'keychain-access-groups': [],
            }, 'app-entitlements')


def verify_profile(contents):
    profile = contents / 'embedded.provisionprofile'
    data = plistlib.loads(run('/usr/bin/security', 'cms', '-D', '-i', profile).stdout)
    require(data['TeamIdentifier'] == [TEAM] and
            data['Entitlements']['com.apple.application-identifier'] in (f'{TEAM}.{BUNDLE}', f'{TEAM}.*'),
            'provisioning-identity')
    require(data.get('ProvisionsAllDevices') and not data.get('ProvisionedDevices') and
            data['ExpirationDate'].replace(tzinfo=timezone.utc) > datetime.now(timezone.utc),
            'distribution-profile')


def verify_privacy(resources):
    manifests = set(resources.rglob('PrivacyInfo.xcprivacy'))
    main = resources / 'PrivacyInfo.xcprivacy'
    expected = {main} | {
        resources / f'AppAuth_{name}.bundle/Contents/Resources/PrivacyInfo.xcprivacy'
        for name in ('AppAuth', 'AppAuthCore')
    }
    require(manifests == expected, 'privacy-manifest-inventory')
    for path in manifests:
        manifest = plistlib.loads(path.read_bytes())
        require(manifest.get('NSPrivacyTracking') is False and 'NSPrivacyTrackingDomains' not in manifest,
                'privacy-tracking')
        for key in ('NSPrivacyAccessedAPITypes', 'NSPrivacyCollectedDataTypes'):
            require(key not in manifest or (isinstance(manifest[key], list) and manifest[key]),
                    'privacy-empty-array')
        if path != main:
            require(manifest == {'NSPrivacyTracking': False}, 'appauth-disclosure-changed')
            require(b'<!-- Modified by Morrow:' in path.read_bytes(), 'appauth-modification-notice')

    app = plistlib.loads(main.read_bytes())
    reasons = app.get('NSPrivacyAccessedAPITypes', [])
    require(len(reasons) == 2 and {item['NSPrivacyAccessedAPIType']: item['NSPrivacyAccessedAPITypeReasons']
                                  for item in reasons} == {
        'NSPrivacyAccessedAPICategoryUserDefaults': ['CA92.1'],
        'NSPrivacyAccessedAPICategorySystemBootTime': ['35F9.1'],
    }, 'privacy-required-reasons')
    data = app.get('NSPrivacyCollectedDataTypes', [])
    require(len(data) == 4 and {item['NSPrivacyCollectedDataType'] for item in data} == {
        'NSPrivacyCollectedDataType' + kind
        for kind in ('UserID', 'EmailAddress', 'OtherUserContent', 'PurchaseHistory')
    }, 'privacy-data-types')
    for item in data:
        require(item.get('NSPrivacyCollectedDataTypeTracking') is False
                and item.get('NSPrivacyCollectedDataTypeLinked') is True
                and item.get('NSPrivacyCollectedDataTypePurposes') == ['NSPrivacyCollectedDataTypePurposeAppFunctionality'],
                'privacy-data-use')


def verify_resources(contents):
    resources = contents / 'Resources'
    verify_privacy(resources)
    require((resources / 'GoogleReturn.html').is_file(), 'oauth-return-page')
    require((resources / 'AppIcon.icns').read_bytes().startswith(b'icns'), 'app-icon')
    require((resources / 'AppAuth-LICENSE.txt').read_bytes() ==
            (ROOT / 'docs/phase-03/AppAuth-LICENSE.txt').read_bytes(), 'appauth-notice')
    config = resources / 'GoogleDesktop.json'
    source = ROOT / 'build/phase10/google-production-client.json'
    client = json.loads(source.read_bytes())['installed']
    fields = ('client_id', 'client_secret', 'project_id', 'token_uri', 'auth_uri', 'redirect_uris')
    require(json.loads(config.read_bytes()) == {'installed': {key: client[key] for key in fields}},
            'desktop-client-binding')
    require(client['project_id'] == 'meetmorrow-prod-1204' and client['redirect_uris'] == ['http://localhost']
            and client['token_uri'] == 'https://oauth2.googleapis.com/token'
            and client['auth_uri'] in ('https://accounts.google.com/o/oauth2/auth',
                                       'https://accounts.google.com/o/oauth2/v2/auth')
            and client['client_id'].endswith('.apps.googleusercontent.com') and client['client_secret'].strip(),
            'google-production')
    excluded = {'.pem', '.p8', '.p12', '.db', '.sqlite', '.sqlite3', '.log', '.key', '.env', '.xcconfig'}
    for file in contents.rglob('*'):
        if file.is_symlink():
            require(contents in file.resolve(strict=True).parents, 'bundle-symlink')
        elif file.is_file() and file != config:
            require(file.suffix.lower() not in excluded and file.name != '.env', 'private-file')
            data = file.read_bytes()
            require(client['client_secret'].encode() not in data and b'BEGIN PRIVATE KEY' not in data,
                    'credential-isolation')


def verify_binary(binary):
    require(set(run('/usr/bin/lipo', '-archs', binary).stdout.decode().split()) == set(ARCHS),
            'universal-binary')
    with tempfile.TemporaryDirectory() as directory:
        for arch in ARCHS:
            target = Path(directory) / arch
            run('/usr/bin/lipo', binary, '-thin', arch, '-output', target)
            verify_slice(target.read_bytes())


def verify_slice(blob):
    hosts = set(re.findall(rb'[A-Za-z0-9.-]*\.dodopayments\.com', blob))
    require(hosts == {b'test.dodopayments.com', b'test.checkout.dodopayments.com'}, 'dodo-test-only')
    require(set(re.findall(rb'(?:bus|pdt)_[A-Za-z0-9]+', blob)) == {
        b'bus_0NscM8t9zLaOUIOTpG2vh', b'pdt_0NscQ4OA1MLmPBb45MYKV',
    }, 'meetpaw-only')
    require(not any(item in blob for item in (
        b'--google-client-json', b'--license-unlocked-fixture', b'--google-test-backend',
        b'--ui-testing', b'--fixed-test-anchor', b'--phase09-test-backend',
        b'--reminders-revoked-on-save', b'--reminders-revoked-after-completion',
        b'--license-test-backend', b'Development setup', b'Import Desktop client JSON',
        b'Wednesday, November 18', b'This feature belongs to Phase ', b'This development build needs',
        str(Path.home()).encode(),
    )), 'development-artifacts')
    require(all(b'https://meetmorrow.space/' + path in blob for path in (b'support', b'privacy', b'terms')),
            'release-links')


def feed_kind(feed):
    if feed == '':
        return 'disabled'
    if feed == DISTRIBUTION_FEED:
        return 'distribution'
    match = re.fullmatch(r'http://127\.0\.0\.1:([1-9][0-9]{3,4})/appcast\.xml', feed)
    require(match and 1024 <= int(match[1]) <= 65535, 'unapproved-feed')
    return 'loopback'


def verify_update_policy(info, feed):
    feed_kind(feed)
    require(info.get('SUFeedURL', '') == feed, 'update-feed')
    interval = info.get('SUSignedFeedFailureExpirationInterval')
    require(type(interval) in (int, float) and interval == 0, 'signed-feed-failure-expiration')
    for flag in ('SURequireSignedFeed', 'SURequireFeedBundleIdentifier', 'SUVerifyUpdateBeforeExtraction'):
        require(info.get(flag) is True, flag)
    for flag in ('SUAllowsKeyRotationBeforeExtraction', 'SUAllowsPackageUpdates', 'SUEnableAutomaticChecks',
                 'SUAllowsAutomaticUpdates', 'SUEnableJavaScript', 'SUEnableSystemProfiling'):
        require(info.get(flag) is False, flag)
    settings = plistlib.loads((ROOT / 'Config/Morrow-Release.plist').read_bytes())
    key = info['SUPublicEDKey']
    require(key == settings['SUPublicEDKey'] and len(base64.b64decode(key, validate=True)) == 32,
            'sparkle-key')


def verify_updates(contents, info, feed):
    verify_update_policy(info, feed)
    require((contents / 'Resources/Sparkle-LICENSE.txt').read_bytes() ==
            (ROOT / 'Sources/Morrow/Updates/Sparkle-LICENSE.txt').read_bytes(), 'sparkle-notice')
    framework = contents / 'Frameworks/Sparkle.framework'
    version = plistlib.loads((framework / 'Resources/Info.plist').read_bytes())
    require(version['CFBundleIdentifier'] == 'org.sparkle-project.Sparkle' and
            version['CFBundleShortVersionString'] == '2.11.0', 'sparkle-version')
    links = run('/usr/bin/otool', '-L', contents / 'MacOS/Morrow').stdout
    require(links.count(b'@rpath/Sparkle.framework/Versions/B/Sparkle ') == len(ARCHS),
            'sparkle-linkage')
    for path in ('Sparkle', *HELPERS):
        verify_signing(framework / 'Versions/B' / path, is_main=False)


def verify_app(app, feed):
    app = app.resolve(strict=True)
    run('/usr/bin/codesign', '--verify', '--deep', '--strict', '--all-architectures', app)
    contents = app / 'Contents'
    info = plistlib.loads((contents / 'Info.plist').read_bytes())
    require(info['CFBundleIdentifier'] == BUNDLE and info['CFBundleExecutable'] == 'Morrow'
            and info['LSUIElement'] is True and info['LSMinimumSystemVersion'] == '14.0',
            'app-identity')
    require(info.get('NSCalendarsFullAccessUsageDescription') and
            info.get('NSRemindersFullAccessUsageDescription'), 'permission-descriptions')
    require(re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+', info['CFBundleShortVersionString']) and
            re.fullmatch(r'[1-9][0-9]*', info['CFBundleVersion']), 'app-version')
    binary = contents / 'MacOS/Morrow'
    verify_signing(binary, is_main=True)
    verify_profile(contents)
    verify_resources(contents)
    verify_binary(binary)
    verify_updates(contents, info, feed)
    return info['CFBundleShortVersionString'], info['CFBundleVersion']


def verify(args):
    scratch = ROOT / 'build/phase11/verification'
    scratch.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as directory:
        app, digest = extract(args.archive, Path(directory), args.sha256)
        version, build = verify_app(app, args.expected_feed)
        run('/usr/bin/xcrun', 'stapler', 'validate', app)
        decision = run('/usr/sbin/spctl', '--assess', '--type', 'execute', '--verbose=3', app)
        require(b'source=Notarized Developer ID' in decision.stderr, 'notarized-gatekeeper-source')
        run('/usr/bin/syspolicy_check', 'distribution', app)
        return {
            'passed': True, 'zip_sha256': digest, 'version': version, 'build': build,
            'architectures': ARCHS, 'developer_id': True, 'staple': True, 'gatekeeper': True,
            'sparkle_helpers': len(HELPERS), 'feed': feed_kind(args.expected_feed),
            'dodo': 'test', 'google_client': 'production',
        }


def main():
    parser = argparse.ArgumentParser(description='Verify a private Morrow Phase 11 ZIP.')
    parser.add_argument('archive', type=Path)
    parser.add_argument('--sha256', required=True)
    parser.add_argument('--expected-feed', default='', help='Exact loopback or Morrow distribution URL. Defaults to disabled.')
    try:
        report = verify(parser.parse_args())
    except Rejected as error:
        report = {'passed': False, 'failed': str(error)}
    except subprocess.SubprocessError as error:
        report = {'passed': False, 'failed': Path(error.cmd[0]).name}
    except (OSError, ValueError, TypeError, KeyError, IndexError, plistlib.InvalidFileException,
            zipfile.BadZipFile) as error:
        report = {'passed': False, 'failed': type(error).__name__}
    print(json.dumps(report, indent=2))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
