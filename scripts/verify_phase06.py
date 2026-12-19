#!/usr/bin/env python3
"""Verify Phase 06 artifacts while keeping real Google acceptance explicit."""
import argparse
import hashlib
import json
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--ui-result', type=Path, action='append', required=True)
    args = parser.parse_args()
    checks = []

    def record(name, passed, evidence, pending=False):
        status = 'passed' if passed else 'pending' if pending else 'failed'
        checks.append(dict(name=name, status=status, evidence=evidence))
        print(status.upper(), name)

    def read_log(name):
        path = ROOT / 'build/phase06' / name
        return path.read_text(errors='replace') if path.exists() else ''

    status = json.loads((ROOT / 'docs/phase-status.json').read_text())
    record('phase-boundary', status['authorized_phase'] == '06' and all(
        p['status'] == 'not_started' for p in status['phases'] if int(p['id']) >= 7),
        'Phase 07 through 12 remain not started; Google Meet only.')
    manifest = json.loads((ROOT / 'docs/phase-00/spec-manifest.json').read_text())['files']
    changed = [p for p, h in manifest.items() if digest(ROOT / p) != h]
    record('approved-inputs-unchanged', not changed, changed or f'{len(manifest)} original hashes unchanged')
    previous = json.loads((ROOT / 'docs/phase-05/verification.json').read_text())['source_hashes']
    license_sources = {p: h for p, h in previous.items() if '/Licensing/' in p}
    modified = [p for p, h in license_sources.items() if digest(ROOT / p) != h]
    record('dodo-licensing-preserved', bool(license_sources) and not modified,
           modified or f'{len(license_sources)} licensing source hashes unchanged from Phase 05')
    match = re.search(r'Test run with (\d+) tests in (\d+) suites passed', read_log('core-tests.log'))
    record('core-tests', bool(match and int(match[1]) >= 128), dict(
        log='build/phase06/core-tests.log', tests=int(match[1]) if match else 0,
        suites=int(match[2]) if match else 0,
        skipped=len(re.findall(r'Test .+ skipped\.', read_log('core-tests.log'))), dodo_live_acceptance=False))

    cases = {}
    for path in args.ui_result:
        result = subprocess.run(['xcrun', 'xcresulttool', 'get', 'test-results', 'tests', '--path', str(path)],
                                cwd=ROOT, capture_output=True, text=True, timeout=60)
        if result.returncode:
            record('read-ui-result', False, str(path))
            continue

        def walk(value):
            if isinstance(value, dict):
                if value.get('nodeType') == 'Test Case':
                    cases[value.get('nodeIdentifier')] = dict(result=value.get('result'), bundle=str(path))
                for child in value.values():
                    walk(child)
            elif isinstance(value, list):
                for child in value:
                    walk(child)

        walk(json.loads(result.stdout))
    names = re.findall(r'func (test\w+)\(', (ROOT / 'UITests/Phase06UITests.swift').read_text())
    found = {name: cases.get('Phase06UITests/' + name + '()') for name in names}
    record('seven-google-ui-scenarios', len(found) == 7 and all(v and v['result'] == 'Passed' for v in found.values()), found)
    regressions = [
        'Phase02UITests/testSavedLinksCreateRestartEditDeleteWithCalendarDenied()',
        'Phase03UITests/testCancelAuthorizationKeepsEmptyAccountsAndStaysInPopover()',
        'Phase04UITests/testMultipleLinksChooseAndRememberAcrossRestart()',
        'Phase05UITests/testPurchaseCheckoutCancelAndFailureStayCompact()',
    ]
    found = {name: cases.get(name) for name in regressions}
    record('four-prior-phase-regressions', all(v and v['result'] == 'Passed' for v in found.values()), found)

    debug = ROOT / 'build/Phase06Signed/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow'
    release = ROOT / 'build/Phase06Release/Build/Products/Release/Morrow.app/Contents/MacOS/Morrow'
    record('debug-build', debug.exists() and '** BUILD SUCCEEDED **' in read_log('signed-acceptance-build.log'), str(debug.relative_to(ROOT)))
    record('release-build', release.exists() and '** BUILD SUCCEEDED **' in read_log('release-final.log'), 'build/phase06/release-final.log')
    if release.exists():
        arch = subprocess.check_output(['xcrun', 'lipo', '-archs', str(release)], text=True).strip()
        record('universal-release', set(arch.split()) == {'arm64', 'x86_64'}, arch)
        content = release.read_bytes()
        forbidden = [s for s in ['--google-test-backend', 'DevelopmentGoogleWorkspaceClient', '--google-event-timeout', '--google-fixture-readonly', '--google-read-report', '--google-force-refresh', '--google-timeout-report', 'NativeReadAcceptanceProbe', 'NativeGoogleTimeoutProbe', 'LostInsertResponseClient', 'verifyNativeRefresh'] if s.encode() in content]
        record('release-excludes-google-fixtures', not forbidden, forbidden or 'Debug fixture selectors and server excluded')
    enabled = read_log('enabled-services-after.txt')
    record('google-api-enablement', all(s in enabled for s in ['meet.googleapis.com', 'calendar-json.googleapis.com']),
           'build/phase06/enabled-services-after.txt; this is service enablement, not user consent.')
    console = json.loads((ROOT / 'docs/phase-06/google-console-configuration.json').read_text())
    screenshot = ROOT / console['evidence_screenshot']
    expected = {'openid', 'https://www.googleapis.com/auth/userinfo.email',
                'https://www.googleapis.com/auth/calendar.calendarlist.readonly',
                'https://www.googleapis.com/auth/calendar.events.readonly',
                'https://www.googleapis.com/auth/calendar.events.owned',
                'https://www.googleapis.com/auth/meetings.space.created'}
    declared = set(console['non_sensitive_scopes'] + console['sensitive_scopes'])
    record('observed-development-consent-configuration', declared == expected and
           console['publishing_status'] == 'Testing' and not console['restricted_scopes'] and
           screenshot.exists() and digest(screenshot) == console['evidence_sha256'],
           'Observed development-scope save; docs/phase-06/google-console-configuration.json and its screenshot hash. A later native read grant is recorded separately; no public submission.')

    probe_path = ROOT / 'build/phase06/native-provider-probe-signed.json'
    probe = json.loads(probe_path.read_text()) if probe_path.exists() else {}
    protocol = {k: v for k, v in probe.get('checks', {}).items() if not k.startswith('keychain_')}
    record('native-appauth-boundaries', bool(protocol) and all(protocol.values()), protocol)
    storage = {k: v for k, v in probe.get('checks', {}).items() if k.startswith('keychain_')}
    record('native-data-protection-keychain', len(storage) == 3 and all(storage.values()),
           dict(checks=storage, final_delete_lookup_status=probe.get('keychain_status'), report=str(probe_path.relative_to(ROOT))))
    native_path = ROOT / 'build/phase06/native-read-restart.json'
    native = json.loads(native_path.read_text()) if native_path.exists() else {}
    record('real-google-read-and-keychain-restart', native.get('google_fixture') is False and
           native.get('ready_accounts', 0) >= 2 and native.get('read_permissions_present') is True and
           native.get('direct_calendar_snapshots', 0) >= 4,
           dict(report=str(native_path.relative_to(ROOT)), accounts=native.get('connected_accounts'),
                calendars=native.get('direct_calendar_snapshots'), read_only=True))
    record('native-dodo-test-activation-restart', native.get('license_fixture') is False and
           native.get('license_environment') == 'test_mode' and native.get('license_status') == 'active' and
           native.get('license_usable') is True, 'Actual purchased sandbox key, native Keychain, and real Dodo validation; no bypass.')
    record('real-google-multi-account-create-edit-invite',
           native.get('google_fixture') is False and native.get('connected_accounts', 0) >= 2 and
           native.get('meet_creation_granted') is True and native.get('owned_events_granted') is True and
           native.get('real_standalone_meet_receipts', 0) >= 1 and native.get('real_test_calendar_create_receipts', 0) >= 1 and
           native.get('real_test_calendar_edit_receipts', 0) >= 1 and native.get('test_invitation_request_accepted') is True and
           native.get('test_event_reconciled_from_google') is True and native.get('test_edit_preserved_event_identity') is True and
           native.get('test_edit_preserved_meet_link') is True and native.get('test_event_visible_in_account_count', 0) >= 2,
           'Native UI create/edit, real Google GET after restart, and invited Calendar copy in the second account. Email delivery is not asserted.')
    acceptance = json.loads((ROOT / 'docs/phase-06/native-acceptance.json').read_text())
    recovery = ['build/phase06/secondary-google-revoked.png', 'build/phase06/secondary-google-restored.png']
    record('real-google-expiry-and-revocation-recovery', native.get('forced_real_google_refresh_passed') is True and
           acceptance.get('real_google_revocation_and_reconnect_observed') is True and all((ROOT / p).exists() for p in recovery),
           dict(refresh_report=str(native_path.relative_to(ROOT)), human_observed_recovery_screenshots=recovery))
    record('native-read-preserves-retained-draft', native.get('retained_draft_unchanged') is True,
           'build/phase06/native-read-restart.json; both new draft-preservation regression cases fail before the store fix and pass after it.')
    timeout_path = ROOT / 'build/phase06/native-timeout-reconciliation.json'
    timeout = json.loads(timeout_path.read_text()) if timeout_path.exists() else {}
    record('real-google-insert-response-loss-reconciliation', timeout.get('passed') is True and
           timeout.get('fixture') is False and timeout.get('insert_call_count') == 1 and
           timeout.get('same_event_identity') is True and timeout.get('retry_refused_existing_event') is True and
           timeout.get('previous_test_draft_restored') is True,
           dict(report=str(timeout_path.relative_to(ROOT)), failure_injection='The real insert succeeds, then its response is discarded locally.'))
    record('live-granular-scope-denial', False,
           'Controlled denial tests pass. Native cancellation and wrong-account rejection are observed; a live granular-scope denial is not asserted.', pending=True)
    record('real-oauth-review-demonstration', False, 'Recording requires the signed native client and real eligible test accounts.', pending=True)
    record('public-google-approval', False, 'Phase 10; no public submission made.', pending=True)

    scan_path = ROOT / 'build/phase06/secret-scan.json'
    scan = json.loads(scan_path.read_text()) if scan_path.exists() else {}
    scanned_binaries = scan.get('binary_sha256', {})
    record('credential-exclusion', scan.get('passed') is True and len(scanned_binaries) == 3 and
           all((ROOT / path).is_file() and digest(ROOT / path) == expected for path, expected in scanned_binaries.items()), scan)
    sources = [p for prefix in ['Sources', 'Packages/MorrowCore/Sources', 'Packages/MorrowCore/Tests', 'UITests']
               for p in (ROOT / prefix).rglob('*') if p.is_file()]
    sources += [ROOT / 'Morrow.xcodeproj/project.pbxproj', ROOT / 'MorrowDebug.entitlements', ROOT / 'scripts/verify_phase06.py', ROOT / 'scripts/check_local_secret_exclusion.py']
    artifacts = [debug, debug.parent / 'Morrow.debug.dylib', release]
    revision = subprocess.run(['git', 'rev-parse', '--verify', 'HEAD'], cwd=ROOT, capture_output=True, text=True)
    report = dict(
        phase='06', checked_at=datetime.now(timezone.utc).isoformat(),
        git_revision=revision.stdout.strip() if revision.returncode == 0 else None,
        source_state='Existing checkout; no commit or push requested.',
        source_hashes={str(p.relative_to(ROOT)): digest(p) for p in sorted(sources)},
        build_artifacts={str(p.relative_to(ROOT)): digest(p) for p in artifacts if p.exists()},
        ui_bundles=[str(p) for p in args.ui_result], checks=checks,
        implementation_checks_passed=all(c['status'] != 'failed' for c in checks),
        phase_acceptance_complete=all(c['status'] == 'passed' for c in checks),
    )
    (ROOT / 'docs/phase-06/verification.json').write_text(json.dumps(report, indent=2) + '\n')
    return 0 if report['implementation_checks_passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
