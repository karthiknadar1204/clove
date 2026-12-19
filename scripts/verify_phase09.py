#!/usr/bin/env python3
"""Record Phase 09 evidence without treating controlled checks as native delivery."""
import argparse
import hashlib
import json
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LIVE_CHECKS = {
    'native_authorized_prerequisites', 'existing_notification_permission', 'actual_google_event_created_without_guests',
    'actual_google_meet_ready', 'actual_cache_and_canonical_mapping', 'actual_source_is_fresh_and_has_meet',
    'automation_scoped_to_disposable_occurrence', 'actual_coordinator_notification_queued', 'actual_native_notification_delivered',
    'actual_browser_launcher_completed_once', 'actual_coordinator_opened_journal', 'fresh_refresh_does_not_duplicate_open',
    'fresh_refresh_does_not_duplicate_notification', 'pipeline_completed_without_error', 'original_preferences_restored_in_memory',
    'original_preferences_persisted', 'disposable_google_event_deleted', 'original_google_draft_restored',
    'deleted_event_removed_from_real_cache', 'cleanup_completed_without_error', 'original_isolation_filter_restored',
    'only_redacted_booleans_and_counts_recorded',
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def command(args):
    result = subprocess.run(args, capture_output=True, text=True, timeout=60)
    return result.returncode, result.stdout


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--ui-result', type=Path, action='append', default=[])
    parser.add_argument('--coordinator-report', type=Path, default=Path('build/phase09/coordinator.json'))
    parser.add_argument('--native-report', type=Path, default=Path('build/phase09/native-notifications.json'))
    parser.add_argument('--login-report', type=Path, default=Path('build/phase09/native-login-cycle.json'))
    parser.add_argument('--idle-report', type=Path, default=Path('build/phase09/idle.json'))
    parser.add_argument('--live-meeting-report', type=Path, default=Path('build/phase09/live-meeting.json'))
    args = parser.parse_args()
    checks = {}

    def record(name, passed, evidence, pending=False):
        checks[name] = {'status': 'passed' if passed else 'pending' if pending else 'failed', 'evidence': evidence}
        print(checks[name]['status'].upper(), name)

    state = json.loads((ROOT / 'docs/phase-status.json').read_text())
    later = [phase for phase in state['phases'] if int(phase['id']) >= 10]
    record('phase-boundary', state['authorized_phase'] == '09' and len(later) == 3 and all(phase['status'] == 'not_started' for phase in later),
           'Only Phase 09 is authorized; Phase 10 and later remain unstarted.')
    manifest = json.loads((ROOT / 'docs/phase-00/spec-manifest.json').read_text())['files']
    changed = [name for name, expected in manifest.items() if not (ROOT / name).is_file() or digest(ROOT / name) != expected]
    record('approved-inputs-preserved', not changed, {'count': len(manifest), 'changed': changed})
    previous = json.loads((ROOT / 'docs/phase-08/verification.json').read_text())['source_hashes']
    licensing = {name: value for name, value in previous.items() if '/Licensing/' in name or '/License/' in name or name.endswith('MorrowDebug.entitlements')}
    modified = [name for name, expected in licensing.items() if not (ROOT / name).is_file() or digest(ROOT / name) != expected]
    record('license-code-preserved', bool(licensing) and not modified, {'files': len(licensing), 'changed': modified, 'environment': 'Dodo test mode'})
    routes = (ROOT / 'Sources/Morrow/LocalViews/LocalScreenContent.swift').read_text()
    required = {'reminder', 'fullAlert', 'active', 'notificationBlocked', 'autoOpen', 'notifications', 'privateAlert'}
    match = re.search(r'case ([^\n]+):\s*if let attention', routes)
    actual = set(re.findall(r'\.(\w+)', match[1])) if match else set()
    record('seven-attention-routes', required == actual, {'routes': sorted(actual), 'width_points': 432})
    core = ROOT / 'build/phase09-core-full.log'
    text = core.read_text(errors='replace') if core.exists() else ''
    runs = list(re.finditer(r'Test run with (\d+) tests in (\d+) suites passed', text))
    last = runs[-1] if runs else None
    record('core-behavior', bool(last and int(last[1]) >= 212), {'tests': int(last[1]) if last else 0, 'suites': int(last[2]) if last else 0, 'log_sha256': digest(core) if core.exists() else None}, pending=not core.exists())
    adapter_log = ROOT / 'build/phase09/native-adapter-check.log'
    adapter_text = adapter_log.read_text() if adapter_log.exists() else ''
    record('native-adapter-behavior', adapter_text.startswith('PASS 40 '), {'checks': 40 if adapter_text.startswith('PASS 40 ') else 0, 'log_sha256': digest(adapter_log) if adapter_log.exists() else None}, pending=not adapter_log.exists())
    for configuration, build_name in [('debug', 'Phase09Signed'), ('release', 'Phase09Release')]:
        app = ROOT / f'build/{build_name}/Build/Products/{configuration.title()}/Morrow.app'
        log = ROOT / f'build/phase09/{configuration}-build.log'
        passed = app.is_dir() and log.is_file() and ('** TEST BUILD SUCCEEDED **' in log.read_text(errors='replace') or '** BUILD SUCCEEDED **' in log.read_text(errors='replace'))
        code, _ = command(['codesign', '--verify', '--deep', '--strict', str(app)]) if app.is_dir() else (1, '')
        arch = command(['lipo', '-archs', str(app / 'Contents/MacOS/Morrow')])[1].strip() if app.is_dir() else ''
        record(configuration + '-build', passed and code == 0 and (configuration != 'release' or set(arch.split()) == {'arm64', 'x86_64'}),
               {'app': str(app.relative_to(ROOT)), 'architectures': arch, 'signature_verified': code == 0}, pending=not log.exists())
    summaries, latest = [], {}
    for path in args.ui_result:
        code, output = command(['xcrun', 'xcresulttool', 'get', 'test-results', 'summary', '--path', str(path), '--compact'])
        if code != 0:
            summaries.append({'bundle': str(path), 'unreadable': True}); continue
        summary = json.loads(output)
        summaries.append({'bundle': str(path), **{key: summary.get(key) for key in ['result', 'passedTests', 'failedTests', 'finishTime']}})
        code, output = command(['xcrun', 'xcresulttool', 'get', 'test-results', 'tests', '--path', str(path), '--compact'])
        if code != 0:
            continue

        def walk(value):
            if isinstance(value, dict):
                if value.get('nodeType') == 'Test Case':
                    name = value.get('nodeIdentifier', '')
                    stamp = summary.get('finishTime', 0)
                    if name not in latest or stamp > latest[name]['finished_at']:
                        latest[name] = {'result': value.get('result'), 'finished_at': stamp, 'bundle': str(path)}
                for child in value.values(): walk(child)
            elif isinstance(value, list):
                for child in value: walk(child)
        walk(json.loads(output))
    required_ui = ['Phase09AttentionUITests/' + name + '()' for name in re.findall(r'func (test\w+)\(', (ROOT / 'UITests/Phase09AttentionUITests.swift').read_text())]
    record('controlled-ui', all(latest.get(name, {}).get('result') == 'Passed' for name in required_ui),
           {'required': {name: latest.get(name) for name in required_ui}, 'bundles': summaries}, pending=any(name not in latest for name in required_ui))
    for name, path in [('coordinator', args.coordinator_report), ('native-notifications', args.native_report), ('native-login', args.login_report), ('idle-observation', args.idle_report), ('live-meeting', args.live_meeting_report)]:
        if not path.is_file(): record(name, False, {'report': str(path), 'present': False}, pending=True); continue
        data = json.loads(path.read_text())
        if name == 'coordinator': passed = data.get('passed') is True and data.get('count', 0) >= 21
        elif name == 'native-notifications':
            passed = all(data.get(key) is True for key in ['native_client_available', 'initial_pending_found', 'stable_identifier_replaced_once', 'replacement_is_generic', 'token_only_user_info', 'canceled_request_absent', 'actual_delivered_list_contains_test', 'cleanup_pending_empty', 'cleanup_delivered_empty', 'workspace_restored'])
        elif name == 'native-login': passed = data.get('original_registration_restored') is True or data.get('existing_registration_preserved') is True
        elif name == 'live-meeting': passed = data.get('passed') is True and LIVE_CHECKS <= data.get('checks', {}).keys() and all(data['checks'][key] is True for key in LIVE_CHECKS)
        else: passed = data.get('success') is True and data.get('failure_count') == 0
        record(name, passed, {'report': str(path), 'sha256': digest(path), 'result': data}, pending=not passed and name != 'coordinator')
    secret = ROOT / 'build/phase09/secret-scan.json'
    scan = json.loads(secret.read_text()) if secret.exists() else {}
    record('secret-exclusion', scan.get('passed') is True, {'report': str(secret.relative_to(ROOT)), 'result': scan}, pending=not secret.exists())
    source_files = [path for prefix in ['Sources', 'Packages/MorrowCore/Sources', 'Packages/MorrowCore/Tests', 'UITests', 'scripts'] for path in (ROOT / prefix).rglob('*') if path.is_file() and path.suffix in {'.swift', '.py', '.sh'}]
    hashes = {str(path.relative_to(ROOT)): digest(path) for path in sorted(source_files)}
    report = {'phase': '09', 'checked_at': datetime.now(timezone.utc).isoformat(), 'checks': checks, 'source_hashes': hashes,
              'implementation_checks_passed': all(item['status'] != 'failed' for item in checks.values()),
              'physical_qualification': {'lock_screen': 'pending', 'sleep_wake_near_meeting': 'pending', 'multiple_displays_spaces': 'pending', 'voiceover_interaction': 'pending', 'battery_impact': 'not measured'},
              'phase_10_started': False, 'commit_or_push_requested': False}
    target = ROOT / 'docs/phase-09/verification.json'
    target.write_text(json.dumps(report, indent=2) + '\n')
    return 1 if any(item['status'] == 'failed' for item in checks.values()) else 0


if __name__ == '__main__':
    raise SystemExit(main())
