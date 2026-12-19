#!/usr/bin/env python3
"""Record Phase 08 implementation, native acceptance, and qualification evidence."""
import argparse
import hashlib
import json
import plistlib
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ROUTES = {
    'schedule', 'conflict', 'timezones', 'recurrence', 'review', 'saved', 'editing',
    'series', 'delete', 'partial', 'quickAdd', 'savedDetails', 'writeError',
    'reminders', 'newReminder', 'reminderPermission',
}
GOOGLE_CHECKS = {
    'real_recurring_event_saved', 'invitation_request_accepted', 'real_meet_conference_ready',
    'real_event_uid_present', 'host_attendee_persisted', 'invited_calendar_copy_observed',
    'requested_future_window_does_not_replace_agenda', 'google_expands_three_dst_occurrences',
    'google_keeps_nine_am_across_dst', 'dst_changes_utc_offset', 'real_future_conflict_detected',
    'real_single_occurrence_edit', 'stale_version_refused', 'real_single_occurrence_cancellation',
    'single_cancellation_keeps_master', 'real_entire_series_edit', 'real_all_day_exclusive_end_and_no_meet',
    'real_all_day_edit', 'real_conference_added_to_existing_event', 'cleanup_all_day', 'cleanup_series',
    'previous_draft_restored',
}
EVENTKIT_CHECKS = {
    'real_eventkit_create', 'real_eventkit_reopen', 'real_eventkit_edit', 'real_eventkit_future_conflict',
    'real_eventkit_delete', 'real_eventkit_add_existing_meet', 'real_eventkit_remove_existing_meet',
    'real_eventkit_all_day_exclusive_end', 'real_eventkit_three_recurring_occurrences',
    'real_eventkit_only_occurrence_scope', 'real_eventkit_recurring_occurrence_edit',
    'real_eventkit_recurring_alias_roundtrip', 'real_eventkit_single_cancellation_keeps_siblings',
    'cleanup_all_day', 'cleanup_recurring_occurrences', 'prior_disposable_tests_cleaned',
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def path_name(path):
    try:
        return str(path.resolve().relative_to(ROOT))
    except ValueError:
        return str(path.resolve())


def run(command):
    try:
        result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=60)
        return result.returncode == 0, result.stdout, result.stderr
    except (OSError, subprocess.TimeoutExpired):
        return False, '', 'Command unavailable or timed out.'


def inspect_ui(paths):
    summaries, attempts, errors = [], {}, []
    for path in paths:
        ok, text, _ = run(['xcrun', 'xcresulttool', 'get', 'test-results', 'summary', '--path', str(path), '--compact'])
        if not ok:
            errors.append(path_name(path))
            continue
        summary = json.loads(text)
        summaries.append(dict(bundle=path_name(path), **{key: summary.get(key) for key in
                         ['result', 'startTime', 'finishTime', 'totalTestCount', 'passedTests', 'failedTests', 'skippedTests', 'expectedFailures']},
                         runtime_warning_count=len(summary.get('runtimeWarnings', []))))
        ok, text, _ = run(['xcrun', 'xcresulttool', 'get', 'test-results', 'tests', '--path', str(path), '--compact'])
        if not ok:
            errors.append(path_name(path))
            continue

        def walk(value):
            if isinstance(value, dict):
                if value.get('nodeType') == 'Test Case':
                    name = value.get('nodeIdentifier', '')
                    attempts.setdefault(name, []).append(dict(result=value.get('result'), bundle=path_name(path),
                                                              finished_at=summary.get('finishTime', 0)))
                for child in value.values():
                    walk(child)
            elif isinstance(value, list):
                for child in value:
                    walk(child)

        walk(json.loads(text))
    required = []
    for suite in ['Phase08SchedulingUITests', 'Phase08AppleUITests']:
        source = (ROOT / 'UITests' / (suite + '.swift')).read_text()
        required += [suite + '/' + name + '()' for name in re.findall(r'func (test\w+)\(', source)]
    latest = {name: max(attempts[name], key=lambda attempt: attempt['finished_at']) if attempts.get(name) else None
              for name in required}
    return dict(bundles=summaries, required_cases=latest, attempts=attempts, unreadable_bundles=errors)


def native_report(path, probe, expected):
    if not path.exists():
        return False, dict(report=path_name(path), report_present=False)
    value = json.loads(path.read_text())
    checks = {name: passed for name, passed in value.get('checks', {}).items() if isinstance(passed, bool)}
    errors = value.get('errors', []) + [value.get('error', '')]
    errors = [error for error in errors if error and re.fullmatch(r'[a-z_]+', error)]
    evidence = dict(report=path_name(path), sha256=digest(path), report_present=True,
                    checked_at=value.get('checked_at'), fixture=value.get('fixture'), reported_passed=value.get('passed'),
                    checks=checks, missing_checks=sorted(expected - checks.keys()), error_categories=errors,
                    email_delivery_asserted=False)
    if probe == 'phase08-live-google':
        evidence['invitation_observation'] = {name: item for name, item in value.get('invitation_observation', {}).items()
                                             if isinstance(item, (bool, int, float))}
    passed = value.get('probe') == probe and value.get('fixture') is False and value.get('passed') is True
    passed = passed and expected <= checks.keys() and all(checks.values()) and not errors
    return passed, evidence


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--ui-result', type=Path, action='append', default=[])
    parser.add_argument('--core-log', type=Path, default=Path('build/phase08/core-tests.log'))
    parser.add_argument('--debug-app', type=Path, default=Path('build/Phase08Views/Build/Products/Debug/Morrow.app'))
    parser.add_argument('--release-app', type=Path, default=Path('build/Phase08Release/Build/Products/Release/Morrow.app'))
    parser.add_argument('--google-report', type=Path, default=Path('build/phase08/native-google-ui.json'))
    parser.add_argument('--calendar-report', type=Path, default=Path('build/phase08/native-calendar-ui.json'))
    parser.add_argument('--reminders-report', type=Path, default=Path('build/phase08/native-reminders-ui-probe.json'))
    parser.add_argument('--isolation-report', type=Path, default=Path('build/phase08/native-scheduling-isolation.json'))
    parser.add_argument('--secret-scan', type=Path, default=Path('build/phase08/secret-scan.json'))
    args = parser.parse_args()
    for key, value in vars(args).items():
        if isinstance(value, Path):
            setattr(args, key, (ROOT / value).resolve())
    args.ui_result = [(ROOT / path).resolve() for path in args.ui_result]
    checks = []

    def record(name, passed, evidence, scope='implementation', pending=False):
        status = 'passed' if passed else 'pending' if pending else 'failed'
        checks.append(dict(name=name, scope=scope, status=status, evidence=evidence))
        print(status.upper(), name, flush=True)

    status = json.loads((ROOT / 'docs/phase-status.json').read_text())
    later = {phase['id']: phase['status'] for phase in status['phases'] if int(phase['id']) >= 9}
    record('phase-boundary', status['authorized_phase'] == '08' and len(later) == 4 and
           all(value == 'not_started' for value in later.values()), later)
    manifest = json.loads((ROOT / 'docs/phase-00/spec-manifest.json').read_text())['files']
    changed = [name for name, expected in manifest.items() if not (ROOT / name).is_file() or digest(ROOT / name) != expected]
    record('approved-inputs-unchanged', not changed, dict(files=len(manifest), changed=changed))
    contract = json.loads((ROOT / 'docs/project-contract.json').read_text())
    record('google-meet-only', contract['architecture']['initial_meeting_provider'] == 'Google Meet only' and
           any(phase['id'] == '07' and phase['status'] == 'deferred_for_google_meet_only' for phase in status['phases']),
           'Google Meet is the only conference provider; Zoom and Microsoft remain deferred.')
    commercial = contract['commercial']
    policy = dict(price_usd=9, billing='one-time', license_duration='No expiration', active_mac_limit=2,
                  network_offline_grace_days=30, current_environment='Dodo test mode only')
    previous = json.loads((ROOT / 'docs/phase-06/verification.json').read_text())['source_hashes']
    license_hashes = {name: expected for name, expected in previous.items() if '/Licensing/' in name}
    modified = [name for name, expected in license_hashes.items() if not (ROOT / name).is_file() or digest(ROOT / name) != expected]
    record('dodo-test-policy-preserved', bool(license_hashes) and not modified and
           all(commercial.get(name) == expected for name, expected in policy.items()),
           dict(policy=policy, unchanged_license_files=len(license_hashes), changed=modified, live_sales_asserted=False))

    identifiers = (ROOT / 'Packages/MorrowCore/Sources/MorrowCore/ScreenID.swift').read_text()
    owned = set(re.findall(r'\.(\w+)', re.search(r'case ([^\n]+): 8', identifiers)[1]))
    controller = (ROOT / 'Sources/Morrow/Presentation/MenuBarController.swift').read_text()
    compact = set(re.findall(r'\.(\w+)', re.search(r'quickScreens: Set<ScreenID> = \[(.*?)\]', controller, re.S)[1]))
    routing = (ROOT / 'Sources/Morrow/LocalViews/LocalScreenContent.swift').read_text()
    schedule = set(re.findall(r'\.(\w+)', re.search(r'case ([^\n]+):\s*if let scheduling', routing)[1]))
    reminders = set(re.findall(r'\.(\w+)', re.search(r'case ([^\n]+):\s*if let reminders', routing)[1]))
    record('sixteen-compact-phase08-routes', owned == ROUTES and ROUTES <= compact and schedule | reminders == ROUTES,
           dict(route_count=len(owned), screen_ids=sorted(owned), missing_compact_routes=sorted(ROUTES - compact),
                scheduling_routes=sorted(schedule), reminders_routes=sorted(reminders), reference_width_points=contract['design']['reference_width_points']))

    core = args.core_log.read_text(errors='replace') if args.core_log.exists() else ''
    matches = list(re.finditer(r'Test run with (\d+) tests in (\d+) suites passed', core))
    match = matches[-1] if matches else None
    passed = bool(match and int(match[1]) >= 182 and not re.search(r'Test run with .+ failed|error:|BUILD FAILED', core[match.end():]))
    record('core-tests', passed, dict(log=path_name(args.core_log), sha256=digest(args.core_log) if args.core_log.exists() else None,
           tests=int(match[1]) if match else 0, suites=int(match[2]) if match else 0,
           skipped=len(re.findall(r'Test .+ skipped\.', core)), dodo_live_acceptance=False), pending=not args.core_log.exists())
    ui = inspect_ui(args.ui_result)
    record('ui-results-readable', bool(args.ui_result) and not ui['unreadable_bundles'], ui['bundles'], pending=not args.ui_result)
    record('ten-controlled-phase08-ui-scenarios', len(ui['required_cases']) == 10 and
           all(value and value['result'] == 'Passed' for value in ui['required_cases'].values()), ui['required_cases'], pending=not args.ui_result)

    artifacts = {}
    for name, app in [('debug', args.debug_app), ('release', args.release_app)]:
        binary = app / 'Contents/MacOS/Morrow'
        info_path = app / 'Contents/Info.plist'
        present = binary.is_file() and info_path.is_file()
        record(name + '-artifact', present, path_name(app))
        if not present:
            continue
        for path in [binary, binary.parent / 'Morrow.debug.dylib', info_path]:
            if path.is_file():
                artifacts[path_name(path)] = digest(path)
        verified, _, _ = run(['codesign', '--verify', '--strict', str(app)])
        described, output, error = run(['codesign', '-dvv', str(app)])
        signature = output + error
        adhoc = 'Signature=adhoc' in signature
        team = re.search(r'^TeamIdentifier=(.+)$', signature, re.M)
        record(name + '-signature', verified and described and (name != 'debug' or bool(team and team[1] != 'not set' and not adhoc)),
               dict(verified=verified, ad_hoc=adhoc, team_present=bool(team and team[1] != 'not set'), release_distribution_qualified=False))
        info = plistlib.loads(info_path.read_bytes())
        record(name + '-menu-bar-baseline-permissions', info.get('LSUIElement') is True and
               info.get('LSMinimumSystemVersion') == '14.0' and bool(info.get('NSCalendarsFullAccessUsageDescription')) and
               bool(info.get('NSRemindersFullAccessUsageDescription')), 'Menu-bar app, macOS 14, separate Calendar and Reminders usage descriptions.')
        if name == 'release':
            ok, output, _ = run(['xcrun', 'lipo', '-archs', str(binary)])
            record('universal-release', ok and set(output.split()) == {'arm64', 'x86_64'}, output.strip())
            forbidden = ['--google-test-backend', '--provider-test-backend', '--local-test-backend', '--license-fixture',
                         '--phase08-provider-probe', '--phase08-calendar-probe', '--phase08-reminders-probe',
                         '--phase08-permission-report', 'NativeSchedulingAcceptanceProbe', 'GuestInvitationTransport',
                         'DevelopmentGoogleWorkspaceClient', 'DevelopmentCredentialStore', 'ControlledAppleReminders',
                         'NativePermissionProbe', 'runNativeCalendarTests', 'runNativeRemindersTests', 'runNativeGoogleTests',
                         'NativeSchedulingIsolationProbe', 'runNativeSchedulingIsolationCheck']
            content = binary.read_bytes()
            found = [item for item in forbidden if item.encode() in content]
            record('release-excludes-development-fixtures', not found, dict(forbidden_strings_found=found))

    for name, path, probe, expected in [
        ('native-google', args.google_report, 'phase08-live-google', GOOGLE_CHECKS),
        ('native-eventkit', args.calendar_report, 'phase08-live-eventkit', EVENTKIT_CHECKS),
        ('native-reminders', args.reminders_report, 'phase08-live-reminders', {'real_reminder_create', 'real_reminder_complete', 'real_reminder_undo', 'test_left_completed'}),
    ]:
        passed, evidence = native_report(path, probe, expected)
        record(name, passed, evidence, scope='native_acceptance', pending=not path.exists())
    isolation_expected = {'native_calendar_positive_control', 'exact_two_fixture_choices', 'expected_fixture_names_only',
                          'all_choices_are_google', 'no_native_calendar_choices', 'fixture_calendar_permission_denied',
                          'no_fixture_calendar_cache', 'no_provider_mutations', 'setup_completed', 'fixture_directory_removed'}
    if args.isolation_report.exists():
        value = json.loads(args.isolation_report.read_text())
        results = value.get('checks', {})
        counts = value.get('counts', {})
        passed = value.get('passed') is True and isolation_expected <= results.keys() and all(results.values())
        passed = passed and counts.get('real_writable_calendar_count', 0) > 0 and counts.get('fixture_choice_count') == 2 and counts.get('fixture_eventkit_choice_count') == 0
        passed = passed and all(value.get(name) is False for name in ['native_calendar_mutations_performed', 'real_google_requests_performed', 'merchant_requests_performed'])
        record('native-controlled-scheduling-isolation', passed,
               dict(report=path_name(args.isolation_report), sha256=digest(args.isolation_report), checks=results, counts=counts,
                    replaced_ui_attempts='Three additional isolation UI attempts failed before feature assertions in XCTest accessibility startup; original ten Phase08 UI scenarios are retained.'),
               scope='native_acceptance')
    else:
        record('native-controlled-scheduling-isolation', False, 'Real native Calendar positive control plus isolated scheduling workspace check.', scope='native_acceptance', pending=True)
    if args.secret_scan.exists():
        scan = json.loads(args.secret_scan.read_text())
        scanned = scan.get('binary_sha256', {})
        binaries = {name: expected for name, expected in artifacts.items() if '/Contents/MacOS/' in name}
        bound = len(binaries) >= 3 and all(scanned.get(name) == expected for name, expected in binaries.items())
        record('credential-exclusion', scan.get('passed') is True and scan.get('values_omitted') is True and bound,
               dict(report=path_name(args.secret_scan), sha256=digest(args.secret_scan),
                    reported_passed=scan.get('passed'), matches_reviewed_binaries=bound), scope='qualification')
    else:
        record('credential-exclusion', False, 'Root records the separate exact-artifact secret scan.', scope='qualification', pending=True)
    record('inherited-release-qualifications', False,
           'Live granular-scope denial, reviewer recording, public Google approval, physical displays and Spaces, VoiceOver, Intel runtime, and older macOS retain their separate status.',
           scope='qualification', pending=True)

    sources = [path for folder in ['Sources', 'Packages/MorrowCore/Sources', 'Packages/MorrowCore/Tests', 'UITests']
               for path in (ROOT / folder).rglob('*') if path.is_file()]
    sources += [Path(__file__), ROOT / 'Morrow.xcodeproj/project.pbxproj', ROOT / 'docs/phase-08/provider-operation-matrix.md']
    revision = subprocess.run(['git', 'rev-parse', '--verify', 'HEAD'], cwd=ROOT, capture_output=True, text=True)
    report = dict(phase='08', checked_at=datetime.now(timezone.utc).isoformat(),
                  git_revision=revision.stdout.strip() if revision.returncode == 0 else None,
                  source_state='Existing checkout; no commit or push requested.',
                  source_hashes={path_name(path): digest(path) for path in sorted(sources)}, build_artifacts=artifacts,
                  ui_evidence=ui, checks=checks,
                  implementation_checks_passed=all(item['status'] == 'passed' for item in checks if item['scope'] == 'implementation'),
                  native_acceptance_complete=all(item['status'] == 'passed' for item in checks if item['scope'] == 'native_acceptance'),
                  phase_acceptance_complete=all(item['status'] == 'passed' for item in checks
                      if item['scope'] != 'qualification' or item['name'] == 'credential-exclusion'),
                  release_qualifications_complete=all(item['status'] == 'passed' for item in checks if item['scope'] == 'qualification'))
    (ROOT / 'docs/phase-08/verification.json').write_text(json.dumps(report, indent=2) + '\n')
    return 0 if report['implementation_checks_passed'] and report['native_acceptance_complete'] and all(item['status'] != 'failed' for item in checks) else 1


if __name__ == '__main__':
    raise SystemExit(main())
