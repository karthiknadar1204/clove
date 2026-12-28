import argparse
import re
import tempfile
from pathlib import Path

from verify_phase11_artifact import ARCHS, Rejected, require, run, verify_binary, verify_resources


def check_rejection(binary, reason):
    try:
        verify_binary(binary)
    except Rejected as error:
        require(str(error) == reason, f'expected {reason}, got {error}')
        return
    raise AssertionError(f'Accepted an invalid executable: {reason}')


def check_architectures(binary, directory):
    slices = [directory / arch for arch in ARCHS]
    for arch, path in zip(ARCHS, slices):
        run('/usr/bin/lipo', binary, '-thin', arch, '-output', path)
        check_rejection(path, 'universal-binary')
    combined = directory / 'Morrow'
    support = b'https://meetmorrow.space/support'
    for path in slices:
        original = path.read_bytes()
        product = re.search(rb'pdt_[A-Za-z0-9]+', original).group()
        for source, replacement, reason in (
            (product, b'X' * len(product), 'meetpaw-only'),
            (product + b'\0', product + b'X', 'meetpaw-only'),
            (b'test.dodopayments.com', b'live.dodopayments.com', 'dodo-test-only'),
            (support, b'--fixed-test-anchor'.ljust(len(support), b'\0'), 'development-artifacts'),
            (b'https://meetmorrow.space/privacy', b'https://meetmorrow.space/invalid', 'release-links'),
        ):
            require(source in original and len(source) == len(replacement), 'binary-test-input')
            path.write_bytes(original.replace(source, replacement))
            run('/usr/bin/lipo', '-create', *slices, '-output', combined)
            check_rejection(combined, reason)
        path.write_bytes(original)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('app', type=Path)
    contents = parser.parse_args().app.resolve(strict=True) / 'Contents'
    executable = contents / 'MacOS/Morrow'
    verify_resources(contents)
    verify_binary(executable)
    with tempfile.TemporaryDirectory() as scratch:
        check_architectures(executable, Path(scratch))
    print('PASS release resources, both architectures and 12 invalid executable checks')
