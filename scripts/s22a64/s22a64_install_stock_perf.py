#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Validate/import the builder's own V30 performance HAL. No downloads or phone writes.

Default: validate only. --apply creates the git-ignored perf-stock input
directory in a prepared A17 tree; an existing different file is never replaced.
Drop the donor service definition with the A17 perf-prebuilt-overrides.txt
preparation list before building (see docs/AOSP17.md).
"""
import argparse
import hashlib
from pathlib import Path
import struct

FILES = {
    'bin/hw/vendor.qti.hardware.perf@2.2-service': '25a16ed98e473ac6184482d6b3d5d3c95062d68445ccdab0142195c82fc848e2',
    'etc/perf/commonresourceconfigs.xml': 'c4e280af022718a3910c0f357e68b9b25c16add51ea5134f368091773954cc0a',
    'etc/perf/commonsysnodesconfigs.xml': 'b61b46ac725ceb2bf445ae9a6ca38603b1134ecdc6ea48bf697d7ed34be36aa6',
    'etc/perf/perf-profile0.conf': '470e18c6a04434a4448b897a5b96142a424e45851ccbeb5b7f8b81a65a66bef8',
    'etc/perf/perf-profile1.conf': 'a9d81afb4161c5fe0fe672598cc2e2556eeef954ad7c236bda1e5893731098e8',
    'etc/perf/perfboostsconfig.xml': '090ca9d8a50ca595bd0d26344bff28d79c39552ed319d3b96c48d890946b67e3',
    'etc/perf/perfconfigstore.xml': '421696394f7c1c98cb73ead546ef1ec940511eb699efa345c2c48c99fa1a3957',
    'etc/perf/targetconfig.xml': 'c8067fef99564da37538ad8662ae98592893069144a1bef27bcc120c6e08b7bf',
    'etc/perf/targetresourceconfigs.xml': 'b5596d6540e1ca6cd1f6560ed49c4dd85311549744bd82665926f522552143ca',
    'lib/libperfconfig.so': '444b977551e46de8c08d566008bc8ab7258a203cccd2bbc66e2db85c0409573a',
    'lib/libperfgluelayer.so': '6e90c60e26fa02791a8820c5392e0d3d3f5224aa1b0bab1147b5caec2bd29d9a',
    'lib/libperfioctl.so': 'bc5457cae45f7f24bd8d3a95cf0ac70b8c29e9ab57cc0aaa5d947342a6d8ef19',
    'lib/libqti-perfd.so': '40a2aa604b59a26ddb964de5bebcf69c8a40fcca5f0cb82657f49389db6e4cf0',
    'lib/libqti-util.so': 'c14722bf77d2cfdbceeae0fd204ca1414c33233d08f088f89729369a83a9b789',
    'lib/vendor.qti.memory.pasrmanager@1.0.so': '0cd9bb124bf536bcddefd5c280f48f283e691bc6b3a5bb0e493f2ffaeba0682e',
    'lib/vendor.qti.memory.pasrmanager@1.1.so': '877348b4043308b74cbe5883f0af6b435bdc4badba21e97c5f5497b084a5dbd0',
}

RELATIVE_DEST = 'device/cat/s22a64/perf-stock'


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
        if rel.startswith(('lib/', 'bin/')):
            if data[:6] != b'\x7fELF\x01\x01' or struct.unpack_from('<H', data, 18)[0] != 40:
                raise RuntimeError('Expected little-endian ARM32 ELF: ' + rel)
        payloads[rel] = data
    lines = ['# Generated private V30 performance inputs; never publish this directory.',
             'PRODUCT_COPY_FILES += \\']
    for rel in FILES:
        if rel.startswith('bin/'):
            continue
        lines.append('    ' + RELATIVE_DEST + '/' + rel + ':$(TARGET_COPY_OUT_VENDOR)/' + rel + ' \\')
    payloads['perf-stock.mk'] = ('\n'.join(lines) + '\n\n').encode()
    # The donor's ARM32/ARM64 client libraries remain in place. HIDL is ABI-neutral.
    # A unique module overrides the donor service; its existing init rc and manifest
    # keep the same service identity, SELinux domain and IPerf instances.
    payloads['Android.bp'] = b'''// Generated private V30 service input; never publish this directory.
cc_prebuilt_binary {
    name: "cat_s22_perf_service",
    stem: "vendor.qti.hardware.perf@2.2-service",
    srcs: ["bin/hw/vendor.qti.hardware.perf@2.2-service"],
    compile_multilib: "32",
    vendor: true,
    relative_install_path: "hw",
    overrides: ["vendor.qti.hardware.perf@2.2-service"],
    check_elf_files: false,
    strip: { none: true },
}
'''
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
    print(('Imported' if args.apply else 'Validated'), len(FILES), 'pinned V30 performance files;',
          'applications remain arm64; no binaries are distributed by this script')


if __name__ == '__main__':
    main()
