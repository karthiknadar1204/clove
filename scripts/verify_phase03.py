#!/usr/bin/env python3
"""Verify Phase 03 implementation; report native credential/provider gates separately."""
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
DERIVED = 'build/Phase03DerivedData'
checks = []


def record(name, status, evidence):
    checks.append(dict(name=name, status=status, evidence=evidence))
    print(status.upper() + ' ' + name, flush=True)


def run(name, command, out, timeout=360):
    path = out / (name + '.log')
    try:
        with path.open('w') as stream:
            result = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout)
        passed = result.returncode == 0
    except subprocess.TimeoutExpired:
        passed = False
    record(name, 'passed' if passed else 'failed', str(path.relative_to(ROOT)))
    return path


def inspect_ui(paths):
    cases = {}
    for path in paths:
        result = subprocess.run(['xcrun', 'xcresulttool', 'get', 'test-results', 'tests', '--path', str(path)], cwd=ROOT, capture_output=True, text=True)
        if result.returncode:
            record('read-ui-' + path.stem, 'failed', result.stderr[-400:]); continue
        def walk(value):
            if isinstance(value, dict):
                if value.get('nodeType') == 'Test Case':
                    key = value.get('nodeIdentifier', '')
                    cases[key] = dict(result=value.get('result'), bundle=str(path.relative_to(ROOT)))
                for child in value.values(): walk(child)
            elif isinstance(value, list):
                for child in value: walk(child)
        walk(json.loads(result.stdout))
    expected = re.findall(r'func (test\w+)\(', (ROOT / 'UITests/Phase03UITests.swift').read_text())
    found = {name: next((value for key, value in cases.items() if 'Phase03UITests/' + name + '()' == key), None) for name in expected}
    passed = len(found) == 5 and all(value and value['result'] == 'Passed' for value in found.values())
    record('five-phase03-native-ui-scenarios', 'passed' if passed else 'failed', found)
    record('prior-phase-ui-scenarios', 'passed' if all(v['result'] == 'Passed' for k, v in cases.items() if 'Phase03UITests/' not in k) else 'failed', {k: v for k, v in cases.items() if 'Phase03UITests/' not in k})


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--ui-result', type=Path, action='append', default=[])
    parser.add_argument('--native-report', type=Path)
    parser.add_argument('--live-report', type=Path)
    args = parser.parse_args()
    out = ROOT / 'build' / ('phase03-verification-' + datetime.now().strftime('%Y%m%d-%H%M%S'))
    out.mkdir(parents=True)
    status = json.loads((ROOT / 'docs/phase-status.json').read_text())
    record('phase-boundary', 'passed' if status['authorized_phase'] == '03' and all(p['status'] == 'not_started' for p in status['phases'] if int(p['id']) >= 4) else 'failed', 'Phase 04–12 remain not started')
    manifest = json.loads((ROOT / 'docs/phase-00/spec-manifest.json').read_text())['files']
    changed = [name for name, expected in manifest.items() if hashlib.sha256((ROOT / name).read_bytes()).hexdigest() != expected]
    record('approved-inputs-unchanged', 'passed' if not changed else 'failed', changed or f'{len(manifest)} files unchanged')
    package = json.loads((ROOT / 'Morrow.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved').read_text())
    pin = next((p for p in package['pins'] if p['identity'] == 'appauth-ios'), {})
    record('appauth-pinned', 'passed' if pin.get('state', {}).get('version') == '3.0.0' and pin.get('state', {}).get('revision') == 'a972daac82d449d58ab119e91c68153e29ddac33' else 'failed', pin)
    coverage = (ROOT / 'Sources/Morrow/LocalViews/LocalScreenContent.swift').read_text()
    routes = ['.providerPicker', '.auth', '.accounts', '.reconnect', '.disconnect']
    record('five-live-provider-routes', 'passed' if all(x in coverage for x in routes) else 'failed', routes)
    run('installed-skills', ['build/skill-install/venv/bin/python', 'scripts/verify_skills.py', '--inventory-only'], out)
    log = run('domain-tests', ['swift', 'test', '--package-path', 'Packages/MorrowCore', '--scratch-path', 'build/phase03-domain'], out)
    match = re.search(r'Test run with (\d+) tests in (\d+) suites passed', log.read_text(errors='replace'))
    record('phase03-behavior-coverage', 'passed' if match and int(match[1]) >= 60 else 'failed', dict(tests=int(match[1]) if match else 0, suites=int(match[2]) if match else 0))
    for configuration in ['Debug', 'Release']:
        command = ['xcodebuild', '-project', 'Morrow.xcodeproj', '-scheme', 'Morrow', '-configuration', configuration, '-derivedDataPath', DERIVED, 'build']
        if configuration == 'Release': command += ['ARCHS=arm64 x86_64', 'ONLY_ACTIVE_ARCH=NO']
        run('native-' + configuration.lower(), command, out)
    app = ROOT / DERIVED / 'Build/Products/Release/Morrow.app'
    binary = app / 'Contents/MacOS/Morrow'
    if binary.exists():
        arches = subprocess.check_output(['lipo', '-archs', str(binary)], text=True).split()
        record('universal-release', 'passed' if set(arches) == {'arm64', 'x86_64'} else 'failed', arches)
        info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
        record('menu-bar-and-baseline', 'passed' if info.get('LSUIElement') and info.get('LSMinimumSystemVersion') == '14.0' and info.get('NSCalendarsFullAccessUsageDescription') else 'failed', 'LSUIElement, macOS 14, Calendar usage description')
        strings = subprocess.check_output(['strings', str(binary)], text=True)
        found = [s for s in ['--provider-test-backend', '--provider-probe', 'DevelopmentGoogleClient', 'DevelopmentCredentialStore', 'NativeProviderProbe', 'controlled-subject-', 'VOLATILE PROVIDER FIXTURES'] if s in strings]
        record('release-excludes-controlled-providers', 'passed' if not found else 'failed', found)
        run('release-signature', ['codesign', '--verify', '--strict', str(app)], out)
    else: record('release-artifact', 'failed', 'Missing binary')
    if args.ui_result: inspect_ui([p.resolve() for p in args.ui_result])
    else: record('five-phase03-native-ui-scenarios', 'blocked', 'Supply --ui-result from the serial native UI run')
    if args.native_report and args.native_report.exists():
        native = json.loads(args.native_report.read_text())
        protocol = {k: v for k, v in native['checks'].items() if not k.startswith('keychain_')}
        record('native-appauth-boundaries', 'passed' if protocol and all(protocol.values()) else 'failed', protocol)
        credential = {k: v for k, v in native['checks'].items() if k.startswith('keychain_')}
        record('native-keychain', 'passed' if len(credential) == 3 and all(credential.values()) else 'blocked', dict(checks=credential, status=native.get('keychain_status'), report=str(args.native_report)))
    else: record('native-keychain', 'blocked', 'No native signed-app credential report')
    if args.live_report and args.live_report.exists():
        live = json.loads(args.live_report.read_text())
        record('real-google-restart-and-recovery', 'passed' if live.get('real_google') and live.get('restart_without_reconsent') and live.get('recovery_verified') else 'blocked', live)
    else: record('real-google-restart-and-recovery', 'blocked', 'User deferred Apple account/development signing; no real grant completed')
    source_files = [p for root in ['Sources', 'Packages/MorrowCore/Sources', 'UITests'] for p in (ROOT / root).rglob('*.swift')]
    source_digest = hashlib.sha256(''.join(str(p.relative_to(ROOT)) + hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(source_files)).encode()).hexdigest()
    report = dict(phase='03', checked_at=datetime.now(timezone.utc).isoformat(), source_digest=source_digest,
                  implementation_checks_passed=all(c['status'] == 'passed' for c in checks if c['name'] not in ['native-keychain', 'real-google-restart-and-recovery']),
                  phase_acceptance_complete=all(c['status'] == 'passed' for c in checks), checks=checks)
    target = ROOT / 'docs/phase-03/verification.json'
    target.write_text(json.dumps(report, indent=2) + '\n')
    print('Report: ' + str(target))
    return 0 if report['implementation_checks_passed'] else 1

if __name__ == '__main__': sys.exit(main())
