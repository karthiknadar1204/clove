#!/usr/bin/env python3
"""Check Phase 05 evidence without treating fixtures as durable native activation."""
import argparse
import hashlib
import json
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
checks = []
def record(name, passed, evidence, pending=False):
    state = 'passed' if passed else 'pending' if pending else 'failed'
    checks.append({'name': name, 'status': state, 'evidence': evidence})
    print(state.upper(), name)
def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--ui-result', type=Path, action='append', default=[])
    args = parser.parse_args()
    status = json.loads((ROOT/'docs/phase-status.json').read_text())
    record('phase-boundary', status['authorized_phase'] == '05' and all(p['status'] == 'not_started' for p in status['phases'] if int(p['id']) >= 6), 'Phase 06 through 12 remain not started')
    manifest = json.loads((ROOT/'docs/phase-00/spec-manifest.json').read_text())['files']
    changed = [p for p,h in manifest.items() if hashlib.sha256((ROOT/p).read_bytes()).hexdigest() != h]
    record('approved-inputs-unchanged', not changed, changed or f'{len(manifest)} hashes unchanged')
    log = (ROOT/'build/phase05/core-final.log').read_text()
    match = re.search(r'Test run with (\d+) tests in (\d+) suites passed', log)
    record('domain-tests', bool(match and int(match[1]) >= 103), {'log': 'build/phase05/core-final.log', 'count': int(match[1]) if match else 0})
    record('debug-build', '** BUILD SUCCEEDED **' in (ROOT/'build/phase05/debug-final.log').read_text(), 'build/phase05/debug-final.log')
    record('universal-release-build', '** BUILD SUCCEEDED **' in (ROOT/'build/phase05/release-final.log').read_text(), 'build/phase05/release-final.log')
    binary = ROOT/'build/Phase05Release/Build/Products/Release/Morrow.app/Contents/MacOS/Morrow'
    arch = subprocess.run(['lipo', '-archs', str(binary)], capture_output=True, text=True).stdout.strip()
    record('release-architectures', all(a in arch.split() for a in ['arm64','x86_64']), arch)
    payload = binary.read_bytes()
    forbidden = [b'--license-unlocked-fixture', b'--license-test-backend', b'fixture-valid', b'--license-storage-probe']
    record('release-excludes-license-fixtures', not any(item in payload for item in forbidden), 'No Debug license bypass or fixture key in the universal Release executable')
    secret = json.loads((ROOT/'build/phase05/secret-scan.json').read_text())
    record('actual-key-excluded-from-artifacts', secret['actual_sandbox_key_absent'], secret)
    skills = json.loads((ROOT/'build/phase05/skills.log').read_text())
    record('installed-skills', not skills.get('errors'), 'build/phase05/skills.log')
    keychain = json.loads((ROOT/'build/phase05/keychain-probe.json').read_text())
    record('native-data-protection-keychain', keychain['round_trip'] == 'passed', keychain, pending=keychain['round_trip'] == 'blocked')
    record('native-durable-activation-restart', False, 'Requires Apple Development signing. No legacy or plaintext fallback was added.', pending=True)
    resource = json.loads((ROOT/'docs/phase-05/dodo-test-resources.json').read_text())
    required = ['checkout_success','receipt_and_license_email_received','correct_business_and_product_response','two_instances_accepted','third_instance_rejected','repeated_instance_validation','confirmed_deactivation_frees_slot','replacement_activation_succeeds']
    record('observed-dodo-sandbox-acceptance', all(resource['observed_acceptance'][key] for key in required), {'record': 'docs/phase-05/dodo-test-resources.json', 'source': 'Observed CLI/API checks and hosted checkout. The active-key API run passed before the same log was replaced by the disabled-key rerun.'})
    probe = json.loads((ROOT/'build/phase05/revocation-probe.json').read_text())
    revoked = (ROOT/'build/phase05/revocation-result.txt').read_text()
    record('real-sandbox-revocation', probe.get('valid_before_revocation') is True and 'Sandbox API assertions passed' in revoked and '"status": "disabled"' in revoked, 'build/phase05/revocation-result.txt and sandbox-api.log')
    cases = {}
    for path in args.ui_result:
        result = subprocess.run(['xcrun','xcresulttool','get','test-results','tests','--path',str(path)], cwd=ROOT, capture_output=True, text=True)
        if result.returncode: record('read-ui-result',False,str(path)); continue
        def walk(value):
            if isinstance(value,dict):
                if value.get('nodeType') == 'Test Case': cases[value.get('nodeIdentifier')] = value.get('result')
                for child in value.values(): walk(child)
            elif isinstance(value,list):
                for child in value: walk(child)
        walk(json.loads(result.stdout))
    names = re.findall(r'func (test\w+)\(', (ROOT/'UITests/Phase05UITests.swift').read_text())
    found = {name: cases.get('Phase05UITests/'+name+'()') for name in names}
    record('eight-license-ui-scenarios', len(found)==8 and all(v=='Passed' for v in found.values()), found, pending=not args.ui_result)
    regressions = ['Phase02UITests/testSavedLinksCreateRestartEditDeleteWithCalendarDenied()', 'Phase03UITests/testCancelAuthorizationKeepsEmptyAccountsAndStaysInPopover()', 'Phase04UITests/testMultipleLinksChooseAndRememberAcrossRestart()']
    found = {name: cases.get(name) for name in regressions}
    record('three-prior-phase-regressions', all(v=='Passed' for v in found.values()), found, pending=not all(found.values()))
    record('separate-expired-sandbox-key', False, 'No separately expired Dodo key was created. Explicit invalid and disabled results fail closed; expiry remains an acceptance check.', pending=True)
    record('physical-accessibility-and-sleep', False, 'Physical sleep/wake, VoiceOver, and multi-display checks remain pending; unit clock checks are separate.', pending=True)
    paths = [p for d in ['Sources','UITests','Packages/MorrowCore/Sources','Packages/MorrowCore/Tests'] for p in (ROOT/d).rglob('*.swift')]
    hashes = {str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(paths)}
    artifacts = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in [binary, ROOT/'build/Phase05DerivedData/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow', ROOT/'build/Phase05DerivedData/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow.debug.dylib'] if p.exists()}
    output={'build_artifacts':artifacts, 'ui_bundles':[str(p) for p in args.ui_result], 'checked_at':datetime.now(timezone.utc).isoformat(),'phase':'05','git_revision':None,'source_state':'Unborn repository; all project files remain untracked','source_hashes':hashes,'checks':checks}
    (ROOT/'docs/phase-05/verification.json').write_text(json.dumps(output,indent=2)+'\n')
    raise SystemExit(1 if any(c['status']=='failed' for c in checks) else 0)
if __name__ == '__main__': main()
