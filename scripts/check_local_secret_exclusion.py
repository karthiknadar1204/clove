#!/usr/bin/env python3
"""Check known local development secrets without printing or copying their values."""
import argparse
import hashlib
import json
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'build/phase06/secret-scan.json'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', type=Path, default=OUTPUT)
    parser.add_argument('--google-client', type=Path, default=ROOT / 'build/phase03/google-desktop-client.json')
    parser.add_argument('--debug-app', type=Path, default=ROOT / 'build/Phase06Signed/Build/Products/Debug/Morrow.app')
    parser.add_argument('--release-app', type=Path, default=ROOT / 'build/Phase06Release/Build/Products/Release/Morrow.app')
    args = parser.parse_args()
    report = dict(passed=False, values_omitted=True, checked_at=datetime.now(timezone.utc).isoformat())
    try:
        configuration = json.loads(args.google_client.read_text())
        client = configuration.get('installed', {})
        secret = client.get('client_secret')
        if not isinstance(secret, str) or len(secret) < 12:
            raise ValueError('Missing local Desktop client input')
        # This CLI prints full keys even for some unsupported flags. Always capture its output.
        result = subprocess.run([str(Path.home() / '.npm-global/bin/dodo'), 'licences', 'list'],
                                capture_output=True, text=True, timeout=45, check=True)
        rows = [row for row in result.stdout.splitlines() if re.search(r'\blic_[A-Za-z0-9]+\b', row)
                and 'bus_0NscM8t9zLaOUIOTpG2vh' in row and 'pdt_0NscQ4OA1MLmPBb45MYKV' in row]
        if not rows:
            raise ValueError('Expected sandbox license was not found')
        licenses = set()
        for row in rows:
            matches = re.findall(r"'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}'", row)
            if len(matches) != 1:
                raise ValueError('Unrecognized CLI license format')
            licenses.add(matches[0].strip("'").encode())
        values = dict(google_desktop_client_secret={secret.encode()}, actual_sandbox_license_key=licenses)
        names = subprocess.check_output(['git', 'ls-files', '-co', '--exclude-standard', '-z'], cwd=ROOT)
        paths = {ROOT / name.decode() for name in names.split(b'\0') if name}
        binaries = [args.debug_app / 'Contents/MacOS/Morrow',
                    args.debug_app / 'Contents/MacOS/Morrow.debug.dylib',
                    args.release_app / 'Contents/MacOS/Morrow']
        binaries = [path.resolve() for path in binaries]
        if not all(path.is_file() for path in binaries):
            raise ValueError('A required build artifact is missing')
        paths.update(binaries)
        found = {name: [] for name in values}
        for path in sorted(paths):
            if path.is_file():
                contents = path.read_bytes()
                for name, needles in values.items():
                    if any(value in contents for value in needles):
                        found[name].append(str(path.relative_to(ROOT)))
        report.update(passed=not any(found.values()), candidate_and_binary_files_checked=len(paths),
                      matching_paths=found, scope='Known Desktop client secret and purchased sandbox license key in nonignored repository files and exact Debug/Release binaries.',
                      binary_sha256={str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest() for path in binaries})
        report.update({name + '_absent': not paths for name, paths in found.items()})
    except Exception as error:
        # Do not include CLI output, credential values, or raw exception arguments.
        report['error_type'] = type(error).__name__
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + '\n')
    print('Known-secret exclusion:', 'passed' if report['passed'] else 'failed; inspect the sanitized report')
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
