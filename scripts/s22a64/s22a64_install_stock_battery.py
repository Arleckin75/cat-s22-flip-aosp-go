#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Validate/import VM-BMS from the builder's own V30 vendor image.

Validation only unless --apply is given. No downloads or phone access.
The unchanged proprietary binary stays in a git-ignored input directory.
"""
import argparse
import hashlib
from pathlib import Path
import struct
import subprocess
import sys


EXPECTED_SHA256 = 'ef79e2df75b18a6054995e11264ce145f23ce949576df9e0ded3351729288b86'
DEST = Path('device/cat/s22a64/battery/stock/vm_bms')


def import_binary(root, data, apply=False):
    root = root.resolve(strict=True)
    if not (root / 'device/cat/s22a64/battery/Android.bp').is_file():
        raise ValueError('Expected the prepared S22 battery module')
    if hashlib.sha256(data).hexdigest() != EXPECTED_SHA256:
        raise ValueError('Unexpected V30 VM-BMS SHA256')
    if len(data) < 52 or data[:6] != b'\x7fELF\x01\x01' or struct.unpack_from('<H', data, 18)[0] != 40:
        raise ValueError('Expected little-endian ARM32 ELF')
    target = root / DEST
    if not target.resolve().is_relative_to(root):
        raise ValueError('Destination escapes the source tree')
    for parent in (target, *target.parents):
        if parent == root:
            break
        if parent.is_symlink():
            raise ValueError('Symlink in destination: ' + str(parent))
    if target.exists() and target.read_bytes() != data:
        raise ValueError('Existing private input differs: ' + str(target))
    if apply and not target.exists():
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open('xb') as output:
            output.write(data)
        target.chmod(0o755)
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--stock-vendor', type=Path, required=True,
                        help='The builder-owned V30 vendor.img (ext4)')
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    image = args.stock_vendor.resolve(strict=True)
    result = subprocess.run(['debugfs', '-R', 'cat /bin/vm_bms', str(image)],
                            check=True, stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE)
    data = result.stdout
    if not data:
        # debugfs exits 0 for a missing file or an unreadable (e.g. sparse) image.
        raise ValueError('Cannot read /bin/vm_bms from ' + str(image) + ': ' +
                         (result.stderr.decode(errors='replace').strip() or 'empty output; '
                          'expected a raw ext4 V30 vendor.img'))
    import_binary(args.root, data, args.apply)
    print(('Imported' if args.apply else 'Validated'), 'pinned V30 VM-BMS;',
          'no downloads, phone changes or redistributed binary')


if __name__ == '__main__':
    main()
