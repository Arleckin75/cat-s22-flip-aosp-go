#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Validate/import the builder's own V30 SSC files. No downloads or phone writes.

Default: validate only. --apply creates the git-ignored sensors-stock input
directory in a prepared A17 tree; an existing different file is never replaced.
"""
import argparse
import hashlib
from pathlib import Path
import struct

FILES = {
    'lib/sensors.ssc.so': 'beeee5a3620d888af8eb27d9c487d06c6abe0116eef576b8c21740b9ba9211c0',
    'lib/libsensor_reg.so': '4c627607e14616a1d72cd855606ce3dc8fdfe4c6e50f2aab7043c7152ff4a928',
    'bin/sensors.qti': '09f4b2cf97a87cbafd815e1172941199ef9f036decd712ce1c638c1a6f33db09',
    'lib/libqmi_csi.so': 'd7c42da6fda959454360b9c74f256090061e2032f0ab655c07ba4eda7ae87326',
    'etc/sensors/sensor_def_qcomdev.conf': '1b42034e2c8d88670b6168837fc409ca5da589bca1ec47d2d91dbcd40abe237f',
}
RELATIVE_DEST = 'device/cat/s22a64/sensors-stock'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--stock-vendor', type=Path, required=True)
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    stock = args.stock_vendor.resolve(strict=True)
    dest = root / RELATIVE_DEST
    if not (root / 'device/cat/s22a64/aosp_cat_s22a64.mk').is_file():
        raise RuntimeError('Expected the prepared S22 source tree')
    payloads = {}
    for rel, expected in FILES.items():
        source = stock / rel
        data = source.read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise RuntimeError('Unexpected V30 input: ' + rel)
        if not rel.endswith('.conf'):
            if data[:6] != b'\x7fELF\x01\x01' or struct.unpack_from('<H', data, 18)[0] != 40:
                raise RuntimeError('Expected little-endian ARM32 ELF: ' + rel)
        payloads[rel] = data
    lines = ['# Generated private V30 sensor inputs; never publish this directory.',
             'PRODUCT_COPY_FILES += \\']
    for rel in FILES:
        lines.append('    ' + RELATIVE_DEST + '/' + rel + ':$(TARGET_COPY_OUT_VENDOR)/' + rel + ' \\')
    payloads['sensors-stock.mk'] = ('\n'.join(lines) + '\n\n').encode()
    # Validate every destination before creating any files; never follow an
    # unexpected destination symlink or replace a builder's local edits.
    for rel, data in payloads.items():
        target = dest / rel
        if not target.resolve().is_relative_to(root) or target.is_symlink():
            raise RuntimeError('Unsafe destination: ' + str(target))
        if target.exists() and target.read_bytes() != data:
            raise RuntimeError('Existing private input differs: ' + str(target))
    if args.apply:
        for rel, data in payloads.items():
            target = dest / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            if not target.exists():
                with target.open('xb') as stream:
                    stream.write(data)
                target.chmod(0o755 if rel.startswith('bin/') else 0o644)
    print(('Imported' if args.apply else 'Validated'), len(FILES), 'pinned V30 sensor files;',
          'applications remain arm64; no binaries are distributed by this script')


if __name__ == '__main__':
    main()
