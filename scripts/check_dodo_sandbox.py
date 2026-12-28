#!/usr/bin/env python3
"""Use the authenticated Dodo CLI without printing or writing license keys."""
import argparse
import ast
import json
import os
import shutil
import subprocess
import urllib.request
from pathlib import Path

root = Path(__file__).resolve().parents[1]
resources = json.loads((root / 'docs/phase-05/dodo-test-resources.json').read_text())


class SandboxError(ValueError):
    pass


def field(raw):
    try: return ast.literal_eval(raw.strip())
    except (ValueError, SyntaxError): return raw.strip()


def cli_table(executable, *args):
    result = subprocess.run([executable, *args], capture_output=True, text=True, check=True, timeout=30)
    return [[cell.strip() for cell in line.split('│')[1:-1]]
            for line in result.stdout.splitlines() if line.startswith('│')]


def sandbox_licenses():
    if (resources['environment'] != 'test_mode' or resources['business_name'] != 'meetpaw'
            or os.environ.get('DODO_PAYMENTS_API_KEY')
            or os.environ.get('DODO_PAYMENTS_ENVIRONMENT', 'test_mode') != 'test_mode'):
        raise SandboxError('Use the stored Meetpaw sandbox sign-in without environment overrides.')
    executable = shutil.which('dodo') or shutil.which(str(Path.home() / '.npm-global/bin/dodo'))
    if not executable:
        raise SandboxError('Dodo CLI is unavailable.')
    identity = cli_table(executable, 'whoami')
    active = [field(row[1]) for row in identity if len(row) == 2 and row[0] == 'Mode' and '(active)' in row[1]]
    if active != ['Test Mode (active)']:
        raise SandboxError('Select Test Mode in the Dodo CLI before running the sandbox check.')
    product = cli_table(executable, 'products', 'info', resources['product_id'])
    if not any(len(row) == 2 and row[0] == 'product id' and field(row[1]) == resources['product_id']
               for row in product):
        raise SandboxError('The active Dodo connection does not have the Meetpaw sandbox product.')
    lines = cli_table(executable, 'licences', 'list')
    if len(lines) < 2 or any(len(row) != len(lines[0]) for row in lines[1:]):
        raise SandboxError('No readable sandbox licenses returned.')
    rows = [dict(zip(lines[0], map(field, row))) for row in lines[1:]]
    records = [row for row in rows if row.get('business_id') == resources['business_id']
               and row.get('product_id') == resources['product_id']]
    if not records:
        raise SandboxError('No matching Meetpaw sandbox licenses returned.')
    return records


def sandbox_license(payment_id):
    records = sandbox_licenses()
    if payment_id is not None:
        records = [record for record in records if record.get('payment_id') == payment_id]
    if len(records) != 1:
        raise SystemExit('Select exactly one Meetpaw sandbox license with --payment-id.')
    record = records[0]
    if record['status'] not in ('active', 'disabled'):
        raise SystemExit('Unrecognized sandbox license status. No activations attempted.')
    if record['activations_limit'] != 2 or record['expires_at'] not in ('null', 'undefined', None):
        raise SystemExit('Expected the two-Mac license with no expiration.')
    if type(record['instances_count']) is not int or not 0 <= record['instances_count'] <= 2:
        raise SystemExit('Invalid sandbox activation count. No activations attempted.')
    return record


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--payment-id')
    action = parser.add_mutually_exclusive_group()
    action.add_argument('--prepare-revocation', action='store_true')
    action.add_argument('--scan-artifacts', action='store_true')
    args = parser.parse_args()
    record = sandbox_license(args.payment_id)
    (root / 'build/phase05').mkdir(parents=True, exist_ok=True)
    safe = {key: record[key] for key in ('id', 'business_id', 'product_id', 'status', 'activations_limit', 'instances_count', 'expires_at')}
    print(json.dumps(safe, indent=2))
    probe = root / 'build/phase05/revocation-probe.json'
    if args.prepare_revocation:
        if record['status'] != 'active' or record['instances_count'] != 0:
            raise SystemExit('Revocation requires an unused active sandbox key. Existing activations were left intact.')
        body = json.dumps({'license_key': record['key'], 'name': 'Morrow revocation probe'}).encode()
        request = urllib.request.Request('https://test.dodopayments.com/licenses/activate', data=body, headers={'Content-Type': 'application/json'})
        with urllib.request.urlopen(request, timeout=20) as response:
            activation = json.load(response)
        evidence = {'license_id': record['id'], 'instance_id': activation['id'], 'valid_before_revocation': False}
        probe.write_text(json.dumps(evidence, indent=2))
        validation = urllib.request.Request('https://test.dodopayments.com/licenses/validate', data=json.dumps({'license_key': record['key'], 'license_key_instance_id': activation['id']}).encode(), headers={'Content-Type': 'application/json'})
        with urllib.request.urlopen(validation, timeout=20) as response: valid = json.load(response)['valid']
        if valid is not True:
            raise SystemExit('Sandbox activation did not validate. Its reference is preserved for recovery.')
        evidence['valid_before_revocation'] = True
        probe.write_text(json.dumps(evidence, indent=2))
        print('Created one sandbox instance for the revocation check; its reference is preserved.')
        raise SystemExit(0)
    if args.scan_artifacts:
        needle = record['key'].encode()
        candidates = [p for folder in ['Sources', 'UITests', 'docs', 'scripts', 'Packages/MorrowCore/Sources', 'Packages/MorrowCore/Tests'] for p in (root/folder).rglob('*') if p.is_file() and p.suffix in {'.swift','.json','.md','.py','.plist'}]
        candidates += list((root/'build').glob('**/Build/Products/*/Morrow.app/Contents/MacOS/Morrow'))
        candidates += [p for folder in ['build/phase05', 'build/pre10/followup'] for p in (root/folder).rglob('*') if p.is_file() and p.suffix in {'.log','.txt','.json','.sqlite'} and '.xcresult' not in str(p)]
        found = [str(p.relative_to(root)) for p in candidates if needle in p.read_bytes()]
        safe = {'actual_sandbox_key_absent': not found, 'files_checked': len(candidates), 'matching_paths': found, 'key_value_omitted': True}
        (root/'build/phase05/secret-scan.json').write_text(json.dumps(safe,indent=2))
        print(json.dumps(safe,indent=2))
        raise SystemExit(1 if found else 0)
    environment = os.environ.copy()
    if record['status'] == 'disabled':
        evidence = json.loads(probe.read_text()) if probe.exists() else {}
        if evidence.get('license_id') != record['id'] or evidence.get('valid_before_revocation') is not True:
            raise SystemExit('A validated probe for this sandbox license is required to test revocation.')
        environment['MORROW_SANDBOX_INSTANCE_ID'] = evidence['instance_id']
    environment['MORROW_SANDBOX_LICENSE'] = record['key']
    environment['MORROW_SANDBOX_EXPECT_REVOKED'] = '1' if record['status'] != 'active' else '0'
    if record['status'] == 'active' and record['instances_count'] >= record['activations_limit']:
        raise SystemExit('The sandbox key has no free slot. Existing activations were left intact.')
    environment['MORROW_SANDBOX_OCCUPIED_SLOTS'] = str(record['instances_count'])
    log = root / ('build/phase05/sandbox-api-' + str(record['status']) + '.log')
    test = subprocess.run(['swift', 'test', '--package-path', 'Packages/MorrowCore', '--scratch-path', 'build/phase05-domain', '--filter', 'DodoSandboxAcceptanceTests'], cwd=root, env=environment, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    log.write_text(test.stdout.replace(record['key'], '[redacted]'))
    after = sandbox_license(record['payment_id'])
    if any(after[k] != record[k] for k in ('id', 'status', 'key', 'instances_count')):
        raise SystemExit('Dodo activation count or license changed. Check the sandbox before repeating.')
    print('Original sandbox slot count confirmed:', after['instances_count'])
    if test.returncode or 'realSandboxActivationLimitValidationAndSlotRelease() passed' not in test.stdout:
        raise SystemExit(f'Sandbox API check failed. Inspect the redacted {log.name}.')
    print('Sandbox API assertions passed. No license key was printed or written to disk.')
    (root / 'build/phase05/sandbox-api.log').write_text(log.read_text())


if __name__ == '__main__':
    try:
        main()
    except SandboxError as error:
        raise SystemExit(str(error)) from None
