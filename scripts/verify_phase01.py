#!/usr/bin/env python3
"""Verify the Phase 01 artifact; optionally drive its native UI on this Mac."""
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
BUILD = ROOT / 'build' / 'phase-01-verification'
REPORT = ROOT / 'docs' / 'phase-01' / 'verification.json'
checks = []


def record(name, passed, detail):
    checks.append(dict(name=name, passed=bool(passed), detail=detail))
    print(('PASS ' if passed else 'FAIL ') + name, flush=True)


def run(name, args, timeout=300):
    log = BUILD / (name + '.log')
    with log.open('w') as output:
        try:
            result = subprocess.run(args, cwd=ROOT, stdout=output, stderr=subprocess.STDOUT, timeout=timeout)
            passed = result.returncode == 0
        except subprocess.TimeoutExpired:
            passed = False
    record(name, passed, str(log.relative_to(ROOT)))
    return passed, log.read_text(errors='replace')


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_locked_files(name, files):
    changed = [path for path, sha in files.items() if not (ROOT / path).is_file() or digest(ROOT / path) != sha]
    record(name, not changed, dict(files=len(files), changed=changed))


def inspect_ui(path):
    result = subprocess.run(['xcrun', 'xcresulttool', 'get', 'test-results', 'summary', '--path', str(path)],
                            cwd=ROOT, capture_output=True, text=True)
    if result.returncode:
        record('ui-results-' + path.stem, False, result.stderr[-1500:])
        return
    summary = json.loads(result.stdout)
    record('ui-results-' + path.stem, summary['result'] == 'Passed' and summary['failedTests'] == 0,
           dict(path=str(path.relative_to(ROOT)), result=summary['result'], passed=summary['passedTests'],
                failed=summary['failedTests'], skipped=summary['skippedTests'], failures=summary.get('testFailures', [])))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ui', action='store_true', help='Run all XCUITests. Requires an available unlocked Mac desktop.')
    parser.add_argument('--ui-result', action='append', default=[], help='Also inspect an existing xcresult bundle; does not prove a newer revision.')
    args = parser.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    check_locked_files('approved-spec-unchanged', json.loads((ROOT / 'docs/phase-00/spec-manifest.json').read_text())['files'])
    lock = json.loads((ROOT / '.agents/skills.lock.json').read_text())
    files = dict(lock['support_files'])
    for skill in lock['skills']:
        files.update(skill['files'])
    check_locked_files('installed-skills-unchanged', files)
    status = json.loads((ROOT / 'docs/phase-status.json').read_text())
    record('phase-boundary', status['authorized_phase'] == '01' and status['phases'][0]['status'] == 'complete'
           and all(p['status'] == 'not_started' for p in status['phases'][2:]), 'Phase 02–12 remain not started')
    generated = [ROOT / 'Packages/MorrowCore/Sources/MorrowCore/ScreenID.swift', ROOT / 'Sources/Morrow/Development/ScreenCatalog.swift']
    before = [digest(p) for p in generated]
    ran, _ = run('screen-catalog-generation', [sys.executable, 'scripts/generate_screen_catalog.py'])
    record('screen-catalog-deterministic', ran and before == [digest(p) for p in generated], '64 approved IDs + 15 proposed IDs, from pinned inputs')
    swift_sources = list((ROOT / 'Sources').rglob('*.swift'))
    forbidden = re.compile(r'\b(import EventKit|URLSession|EKEventStore|SecItemAdd|sqlite3_open|UNUserNotificationCenter)\b')
    violations = [str(p.relative_to(ROOT)) for p in swift_sources if forbidden.search(p.read_text())]
    record('no-later-phase-integrations', not violations, violations)
    run('shell-script-syntax', ['bash', '-n', 'scripts/build.sh', 'scripts/run.sh'])
    run('domain-tests', ['swift', 'test', '--package-path', 'Packages/MorrowCore', '--scratch-path', str(BUILD / 'domain-tests')])
    for config in ['Debug', 'Release']:
        cmd = ['xcodebuild', '-project', 'Morrow.xcodeproj', '-scheme', 'Morrow', '-configuration', config,
               '-derivedDataPath', 'build/DerivedData', 'build']
        if config == 'Release':
            cmd += ['ARCHS=arm64 x86_64', 'ONLY_ACTIVE_ARCH=NO']
        run('native-' + config.lower(), cmd)
    app = ROOT / 'build/DerivedData/Build/Products/Release/Morrow.app'
    binary = app / 'Contents/MacOS/Morrow'
    if binary.exists():
        arches = subprocess.check_output(['lipo', '-archs', str(binary)], text=True).strip().split()
        record('release-universal', set(arches) == {'arm64', 'x86_64'}, arches)
        info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
        record('bundle-contract', info.get('LSUIElement') is True and info.get('LSMinimumSystemVersion') == '14.0'
               and info['CFBundleIdentifier'] == 'com.karthiknadar.clove.dev',
               {k: info.get(k) for k in ['LSUIElement', 'LSMinimumSystemVersion', 'CFBundleIdentifier']})
        strings = subprocess.check_output(['strings', str(binary)], text=True)
        leaks = [s for s in ['Design sync', 'meet.google.com/design-team', 'sample-design-room', 'DEVELOPMENT PREVIEW', 'ScreenCatalog', 'DevelopmentFixtures', 'Design previews…'] if s in strings]
        record('release-excludes-development-fixtures', not leaks, leaks)
        run('adhoc-signature', ['codesign', '--verify', '--strict', str(app)])
    else:
        record('release-artifact', False, 'Missing release binary')
    if args.ui:
        result_path = BUILD / ('UI-' + datetime.now().strftime('%Y%m%d-%H%M%S') + '.xcresult')
        run('native-ui-' + result_path.stem, ['xcodebuild', '-project', 'Morrow.xcodeproj', '-scheme', 'Morrow', '-configuration', 'Debug',
                         '-derivedDataPath', 'build/DerivedData', '-destination', 'platform=macOS', '-parallel-testing-enabled', 'NO',
                         '-test-timeouts-enabled', 'YES', '-maximum-test-execution-time-allowance', '120',
                         '-resultBundlePath', str(result_path), 'test'], timeout=900)
        if result_path.exists():
            inspect_ui(result_path)
    else:
        run('ui-test-compilation', ['xcodebuild', '-project', 'Morrow.xcodeproj', '-scheme', 'Morrow',
                                  '-configuration', 'Debug', '-derivedDataPath', 'build/DerivedData',
                                  '-destination', 'platform=macOS', 'build-for-testing'])
    for path in args.ui_result:
        inspect_ui((ROOT / path).resolve())
    sources = [p for directory in ['Sources', 'Packages', 'UITests', 'Morrow.xcodeproj'] for p in (ROOT / directory).rglob('*')
               if p.is_file() and '.build' not in p.parts and 'xcuserdata' not in p.parts]
    report = dict(recorded_at=datetime.now(timezone.utc).isoformat(), phase='01',
                  acceptance_status=status['phases'][1]['status'],
                  acceptance_gate=status['phases'][1].get('acceptance_gate'),
                  automated_checks_passed=all(c['passed'] for c in checks), checks=checks,
                  source_hashes={str(p.relative_to(ROOT)): digest(p) for p in sorted(sources)},
                  release_binary_sha256=digest(binary) if binary.exists() else None,
                  ui_executed_in_this_run=args.ui,
                  limitations=['Physical multi-monitor / Spaces / crowded-bar qualification is separate.',
                               'Intel and macOS 14 runtime qualification has not been performed.',
                               'Ad-hoc signing is development-only; no notarization or public distribution.'])
    REPORT.write_text(json.dumps(report, indent=2) + '\n')
    print('Report: docs/phase-01/verification.json')
    return 0 if report['automated_checks_passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
