#!/usr/bin/env python3
"""Verify Google Meet routing and shortcuts without promoting deferred release gates."""
import argparse
import hashlib
import json
import plistlib
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DERIVED = 'build/Phase04DerivedData'
checks = []


def record(name, passed, evidence, pending=False):
    status = 'passed' if passed else 'pending' if pending else 'failed'
    checks.append(dict(name=name, status=status, evidence=evidence))
    print(status.upper() + ' ' + name, flush=True)


def run(name, command, out):
    path = out / (name + '.log')
    try:
        with path.open('w') as stream:
            result = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=420)
        passed = result.returncode == 0
    except subprocess.TimeoutExpired:
        passed = False
    record(name, passed, str(path.relative_to(ROOT)))
    return path


def inspect_ui(paths):
    cases = {}
    for path in paths:
        result = subprocess.run(['xcrun', 'xcresulttool', 'get', 'test-results', 'tests', '--path', str(path)], cwd=ROOT, capture_output=True, text=True)
        if result.returncode:
            record('read-ui-' + path.stem, False, result.stderr[-400:])
            continue
        def walk(value):
            if isinstance(value, dict):
                if value.get('nodeType') == 'Test Case':
                    cases[value.get('nodeIdentifier', '')] = dict(result=value.get('result'), bundle=str(path.relative_to(ROOT)))
                for child in value.values():
                    walk(child)
            elif isinstance(value, list):
                for child in value:
                    walk(child)
        walk(json.loads(result.stdout))
    names = re.findall(r'func (test\w+)\(', (ROOT / 'UITests/Phase04UITests.swift').read_text())
    found = {name: cases.get('Phase04UITests/' + name + '()') for name in names}
    record('five-phase04-ui-scenarios', len(found) == 5 and all(v and v['result'] == 'Passed' for v in found.values()), found)
    required = [
        'Phase02UITests/testSavedLinksCreateRestartEditDeleteWithCalendarDenied()',
        'Phase02UITests/testSearchDetailsHideRestoreAndMonthNavigation()',
        'Phase03UITests/testCancelAuthorizationKeepsEmptyAccountsAndStaysInPopover()',
        'Phase03UITests/testWrongAccountReconnectPreservesOriginalConnection()',
    ]
    regressions = {key: cases.get(key) for key in required}
    record('four-prior-phase-ui-regressions', all(v and v['result'] == 'Passed' for v in regressions.values()), regressions)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--ui-result', type=Path, action='append', required=True)
    parser.add_argument('--native-report', type=Path, required=True)
    parser.add_argument('--browser-report', type=Path, required=True)
    args = parser.parse_args()
    out = ROOT / 'build' / ('phase04-verification-' + datetime.now().strftime('%Y%m%d-%H%M%S'))
    out.mkdir(parents=True)
    status = json.loads((ROOT / 'docs/phase-status.json').read_text())
    record('phase-boundary', status['authorized_phase'] == '04' and all(p['status'] == 'not_started' for p in status['phases'] if int(p['id']) >= 5), 'Phase 05 through 12 remain not started')
    manifest = json.loads((ROOT / 'docs/phase-00/spec-manifest.json').read_text())['files']
    changed = [name for name, expected in manifest.items() if hashlib.sha256((ROOT / name).read_bytes()).hexdigest() != expected]
    record('approved-inputs-unchanged', not changed, changed or f'{len(manifest)} files unchanged')
    contract = json.loads((ROOT / 'docs/project-contract.json').read_text())
    record('google-meet-first-scope', contract['architecture']['initial_meeting_provider'] == 'Google Meet only', 'docs/phase-04/scope-and-architecture.md')
    coverage = (ROOT / 'Sources/Morrow/LocalViews/LocalScreenContent.swift').read_text() + (ROOT / 'Sources/Morrow/LocalViews/LocalSettingsView.swift').read_text()
    routes = ['.opening', '.linkChoices', '.routing', '.linkRules', '.shortcuts', '.shortcutConflict']
    record('six-phase04-routes', all(x in coverage for x in routes), routes)
    run('installed-skills', ['build/skill-install/venv/bin/python', 'scripts/verify_skills.py', '--inventory-only'], out)
    log = run('domain-tests', ['swift', 'test', '--package-path', 'Packages/MorrowCore', '--scratch-path', 'build/phase04-domain'], out)
    match = re.search(r'Test run with (\d+) tests in (\d+) suites passed', log.read_text(errors='replace'))
    record('phase04-behavior-coverage', bool(match and int(match[1]) >= 74), dict(tests=int(match[1]) if match else 0, suites=int(match[2]) if match else 0))
    for configuration in ['Debug', 'Release']:
        command = ['xcodebuild', '-project', 'Morrow.xcodeproj', '-scheme', 'Morrow', '-configuration', configuration, '-derivedDataPath', DERIVED, 'build']
        if configuration == 'Release':
            command += ['ARCHS=arm64 x86_64', 'ONLY_ACTIVE_ARCH=NO']
        run('native-' + configuration.lower(), command, out)
    app = ROOT / DERIVED / 'Build/Products/Release/Morrow.app'
    binary = app / 'Contents/MacOS/Morrow'
    if binary.exists():
        arches = subprocess.check_output(['lipo', '-archs', str(binary)], text=True).split()
        record('universal-release', set(arches) == {'arm64', 'x86_64'}, arches)
        info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
        record('menu-bar-and-baseline', bool(info.get('LSUIElement') and info.get('LSMinimumSystemVersion') == '14.0' and info.get('NSCalendarsFullAccessUsageDescription')), 'LSUIElement, macOS 14, Calendar usage description')
        strings = subprocess.check_output(['strings', str(binary)], text=True)
        excluded = ['--real-browser', '--meeting-flow-fixtures', '--meeting-probe', '--browser-route-probe', '--presentation-report', '--destination-missing', 'DevelopmentBrowserLauncher', 'NativeMeetingProbe', 'dispatchRegisteredEventForProbe', '--provider-test-backend', 'DevelopmentCredentialStore', 'VOLATILE PROVIDER FIXTURES']
        found = [value for value in excluded if value in strings]
        record('release-excludes-test-adapters', not found, found)
        run('release-signature', ['codesign', '--verify', '--strict', str(app)], out)
    else:
        record('release-artifact', False, 'Missing binary')
    inspect_ui([p.resolve() for p in args.ui_result])
    native = json.loads(args.native_report.read_text())
    record('native-shortcuts-url-safety-and-wake', native.get('probe') == 'phase04-native' and len(native.get('checks', {})) >= 11 and all(native['checks'].values()), native)
    browsers = json.loads(args.browser_report.read_text())
    expected = ['safari_current_session', 'chrome_application', 'chrome_profile', 'system_default']
    record('observed-native-browser-opening', all(browsers.get('checks', {}).get(key) is True for key in expected) and browsers.get('real_launcher') is True, browsers)
    record('prior-google-authorization', False, 'Phase 03 Keychain -34018 with ad-hoc signing. User deferred Apple account/signing. Real grant and restart reuse remain pending.', pending=True)
    record('manual-runtime-qualification', False, 'Physical sleep/wake, physical cross-app keys, VoiceOver, other displays/Spaces, Intel, and older macOS remain manual. Synthetic wake and Carbon handler dispatch are reported separately.', pending=True)
    source_files = [p for root in ['Sources', 'Packages/MorrowCore/Sources', 'Packages/MorrowCore/Tests', 'UITests'] for p in (ROOT / root).rglob('*.swift')]
    digest = hashlib.sha256(''.join(str(p.relative_to(ROOT)) + hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(source_files)).encode()).hexdigest()
    report = dict(phase='04', checked_at=datetime.now(timezone.utc).isoformat(), source_digest=digest,
                  implementation_checks_passed=all(c['status'] != 'failed' for c in checks),
                  phase_acceptance_complete=all(c['status'] == 'passed' for c in checks), checks=checks)
    target = ROOT / 'docs/phase-04/verification.json'
    target.write_text(json.dumps(report, indent=2) + '\n')
    print('Report: ' + str(target))
    return 0 if report['implementation_checks_passed'] else 1


if __name__ == '__main__':
    sys.exit(main())
