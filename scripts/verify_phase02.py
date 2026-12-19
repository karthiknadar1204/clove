#!/usr/bin/env python3
"""Verify Phase 02; native Calendar permission and live proof are reported separately."""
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
STAMP = datetime.now().strftime('%Y%m%d-%H%M%S')
OUT = ROOT / 'build' / ('phase02-verification-' + STAMP)
DERIVED = 'build/Phase02DerivedData'
checks = []


def record(name, passed, evidence):
    checks.append(dict(name=name, passed=bool(passed), evidence=evidence))
    print(('PASS ' if passed else 'FAIL ') + name, flush=True)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(name, args, timeout=360):
    log = OUT / (name + '.log')
    try:
        with log.open('w') as stream:
            result = subprocess.run(args, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout)
        passed = result.returncode == 0
    except subprocess.TimeoutExpired:
        passed = False
    record(name, passed, str(log.relative_to(ROOT)))
    return log


def inspect_result(path):
    result = subprocess.run(['xcrun', 'xcresulttool', 'get', 'test-results', 'summary', '--path', str(path)], cwd=ROOT, capture_output=True, text=True)
    if result.returncode:
        record('native-ui-' + path.stem, False, result.stderr[-1000:]); return
    data = json.loads(result.stdout)
    record('native-ui-' + path.stem, data['result'] == 'Passed' and data['failedTests'] == 0,
           dict(bundle=str(path.relative_to(ROOT)), passed=data['passedTests'], failed=data['failedTests'], skipped=data['skippedTests'], failures=data.get('testFailures', [])))
    tree_result = subprocess.run(['xcrun', 'xcresulttool', 'get', 'test-results', 'tests', '--path', str(path)], cwd=ROOT, capture_output=True, text=True)
    if tree_result.returncode == 0:
        nodes = []
        def walk(value):
            if isinstance(value, dict):
                if value.get('nodeType') == 'Test Case': nodes.append(value)
                for child in value.values(): walk(child)
            elif isinstance(value, list):
                for child in value: walk(child)
        walk(json.loads(tree_result.stdout))
        phase02 = [n for n in nodes if n.get('nodeIdentifier', '').startswith('Phase02UITests/')]
        record('phase02-required-ui-scenarios', len(phase02) == 5 and all(n.get('result') == 'Passed' for n in phase02),
               [dict(test=n['nodeIdentifier'], result=n['result']) for n in phase02])



def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ui', action='store_true', help='Drive controlled local flows and the approved gallery on the available Mac desktop.')
    parser.add_argument('--ui-result', action='append', default=[])
    parser.add_argument('--native-report', type=Path, help='Read a redacted report from the actual EventKit app probe.')
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((ROOT / 'docs/phase-00/spec-manifest.json').read_text())['files']
    changed = [p for p, sha in manifest.items() if not (ROOT / p).is_file() or digest(ROOT / p) != sha]
    record('approved-input-unchanged', not changed, dict(files=len(manifest), changed=changed))
    status = json.loads((ROOT / 'docs/phase-status.json').read_text())
    record('phase-boundary', status['authorized_phase'] == '02' and all(p['status'] == 'not_started' for p in status['phases'][3:]), 'Phase 03–12 not started; Phase 01 pending checks remain recorded')
    lock = json.loads((ROOT / '.agents/skills.lock.json').read_text())
    skill_files = dict(lock['support_files'])
    for skill in lock['skills']: skill_files.update(skill['files'])
    modified = [p for p, sha in skill_files.items() if not (ROOT / p).exists() or digest(ROOT / p) != sha]
    record('installed-skills-unchanged', not modified, dict(files=len(skill_files), changed=modified))
    ids = dict(re.findall(r'case (\w+) = "([^"]+)"', (ROOT / 'Packages/MorrowCore/Sources/MorrowCore/ScreenID.swift').read_text()))
    plan = json.loads((ROOT / 'docs/spec/references/plan.json').read_text())
    required = set(next(p['screens'] for p in plan['phases'] if p['number'] == 2))
    content = (ROOT / 'Sources/Morrow/LocalViews/LocalScreenContent.swift').read_text()
    covered = {ids[key] for key in re.findall(r'\.(\w+)', ''.join(re.findall(r'case ([.\w,\s]+):', content))) if key in ids}
    record('phase02-native-screen-coverage', required <= covered and len(ids) == 79, dict(required=len(required), covered=sorted(required & covered), missing=sorted(required - covered), approved=64, proposed_license=15))
    run('script-syntax', ['bash', '-n', 'scripts/build.sh', 'scripts/run.sh'])
    unit_log = run('domain-and-storage-tests', ['swift', 'test', '--package-path', 'Packages/MorrowCore', '--scratch-path', 'build/phase02-domain'])
    unit_summary = re.search(r'Test run with (\d+) tests in (\d+) suites passed', unit_log.read_text(errors='replace'))
    record('phase02-behavior-tests-present', bool(unit_summary) and int(unit_summary[1]) >= 40, dict(tests=int(unit_summary[1]) if unit_summary else 0, suites=int(unit_summary[2]) if unit_summary else 0))
    for config in ['Debug', 'Release']:
        command = ['xcodebuild', '-project', 'Morrow.xcodeproj', '-scheme', 'Morrow', '-configuration', config, '-derivedDataPath', DERIVED, 'build']
        if config == 'Release': command += ['ARCHS=arm64 x86_64', 'ONLY_ACTIVE_ARCH=NO']
        run('native-' + config.lower(), command)
    app = ROOT / DERIVED / 'Build/Products/Release/Morrow.app'
    binary = app / 'Contents/MacOS/Morrow'
    if binary.exists():
        arches = subprocess.check_output(['lipo', '-archs', str(binary)], text=True).split()
        record('universal-release', set(arches) == {'arm64', 'x86_64'}, arches)
        info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
        record('calendar-usage-and-bundle', info.get('LSUIElement') is True and info.get('LSMinimumSystemVersion') == '14.0' and bool(info.get('NSCalendarsFullAccessUsageDescription')), {k: info.get(k) for k in ['LSUIElement', 'LSMinimumSystemVersion', 'NSCalendarsFullAccessUsageDescription']})
        strings = subprocess.check_output(['strings', str(binary)], text=True)
        fixture_terms = ['TEST Same title', 'TEST Future meeting', '--local-test-backend', '--fixtures', 'DevelopmentCalendarSource', 'DevelopmentFixtures', 'ScreenCatalog', 'Design sync']
        found = [term for term in fixture_terms if term in strings]
        record('release-has-no-test-backend-or-fixtures', not found, found)
        run('release-signature', ['codesign', '--verify', '--strict', str(app)])
    else: record('release-artifact', False, 'Missing app binary')
    run('compile-ui-tests', ['xcodebuild', '-project', 'Morrow.xcodeproj', '-scheme', 'Morrow', '-configuration', 'Debug', '-derivedDataPath', DERIVED, '-destination', 'platform=macOS', 'build-for-testing'])
    if args.ui:
        path = OUT / 'UI.xcresult'
        run('ui-execution', ['xcodebuild', '-project', 'Morrow.xcodeproj', '-scheme', 'Morrow', '-configuration', 'Debug', '-derivedDataPath', DERIVED,
                            '-destination', 'platform=macOS', '-parallel-testing-enabled', 'NO', '-test-timeouts-enabled', 'YES', '-maximum-test-execution-time-allowance', '150',
                            '-resultBundlePath', str(path), '-only-testing:MorrowUITests/Phase02UITests', '-only-testing:MorrowUITests/ScreenGalleryUITests',
                            '-only-testing:MorrowUITests/MorrowShellUITests/testTabsPinningAndEscape', 'test'], timeout=600)
        inspect_result(path)
    for result in args.ui_result: inspect_result((ROOT / result).resolve())
    native = dict(status='pending', reason='A real Calendar grant and native read must be verified separately from controlled consent.')
    if args.native_report:
        native = json.loads(args.native_report.read_text())
        native['status'] = 'verified' if native.get('backend') == 'native_EventKit' and native.get('native_read_completed') is True else 'pending'
        record('native-eventkit-read', native['status'] == 'verified', native)
    files = [p for folder in ['Sources', 'Packages', 'UITests', 'Morrow.xcodeproj', 'scripts'] for p in (ROOT / folder).rglob('*') if p.is_file() and not any(part in ['.build', '__pycache__', 'xcuserdata'] for part in p.parts)]
    report = dict(recorded_at=datetime.now(timezone.utc).isoformat(), phase='02', phase_status=status['phases'][2]['status'],
                  automated_checks_passed=all(c['passed'] for c in checks), checks=checks, native_eventkit=native,
                  source_hashes={str(p.relative_to(ROOT)): digest(p) for p in sorted(files)},
                  release_binary_sha256=digest(binary) if binary.exists() else None,
                  limitations=['Controlled permission tests do not prove macOS Allow/Deny/restore.', 'Physical multi-monitor/Spaces and VoiceOver checks carried from Phase 01 remain pending.', 'Intel and macOS 14 runtime qualification, signing/notarization, and live sales belong to release work.'])
    destination = ROOT / 'docs/phase-02/verification.json'
    destination.write_text(json.dumps(report, indent=2) + '\n')
    print('Report: docs/phase-02/verification.json')
    return 0 if report['automated_checks_passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
