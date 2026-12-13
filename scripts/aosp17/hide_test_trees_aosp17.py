# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Hide test-only trees from Soong in ~/aosp17 with .find-ignore, keeping the paths other modules need.
The keep list includes libraries/defaults used outside the hidden trees; cts/Android.bp stays visible.
`python3 this.py revert` removes its unchanged, tagged markers recorded in
~/logs/aosp17/find-ignore.list. Pre-existing and older untagged markers stay."""
import os, sys
from pathlib import Path

root = Path.home() / 'aosp17'
record = Path.home() / 'logs/aosp17/find-ignore.list'
marker_content = b'# Created by the CAT S22 A17 test-tree helper\n'
if record.exists():
    for line in record.read_text().splitlines():
        if not line:
            continue
        p = root / line / '.find-ignore'
        if not p.parent.resolve().is_relative_to(root.resolve()):
            raise ValueError('Marker path is outside the source tree: ' + line)
        # Older lists also included pre-existing markers. Their ownership
        # cannot be recovered; preserve them rather than unhide other work.
        if not p.is_symlink() and p.is_file() and p.read_bytes() == marker_content:
            p.unlink()
    record.unlink()
if len(sys.argv) > 1 and sys.argv[1] == 'revert':
    print('reverted')
    sys.exit(0)

keep = [
    'cts/libs/json',
    'cts/tests/tests/bionic',
    'cts/common/device-side/nativetesthelper',
    'platform_testing/utils/permissions',
    'platform_testing/tests/display/igt',
    'platform_testing/libraries/tradefed-error-prone',
    'platform_testing/libraries/motion',
    'platform_testing/libraries/rdroidtest',
]
# s22a64 uses the vendor Bluetooth HAL, not the 32-bit ROM's system sysbta modules.
# Its shared keypad, cover and overlay modules must remain visible.
hide_whole = [
    'device/cat/s22/bluetooth',
    # S22 uses HIDL graphics.composer@2.1, not this newer QTI Composer3 interface.
    'hardware/mithorium/display/LA.UM.9.6.4.r2-04300-89xx.QSSI13r2.0/display/aidl/composer3',
    'vendor/qcom/opensource/commonsys-intf/display/aidl/composer3',
]
hidden = []

def hide(rel):
    marker = root / rel / '.find-ignore'
    if not marker.parent.resolve().is_relative_to(root.resolve()):
        raise ValueError('Marker path is outside the source tree: ' + rel)
    try:
        with marker.open('xb') as stream:
            stream.write(marker_content)
    except FileExistsError:
        return  # Do not claim or modify somebody else's marker.
    hidden.append(rel)

def hide_siblings(base, keeps):
    """Hide every child directory of base except the first path component of each keep path below it."""
    firsts = {k.split('/')[0] for k in keeps}
    for child in sorted(os.listdir(root / base)):
        rel = f'{base}/{child}'
        if not (root / rel).is_dir() or child.startswith('.'):
            continue
        if child in firsts:
            sub = [k.split('/', 1)[1] for k in keeps if k.split('/')[0] == child and '/' in k]
            if sub:
                hide_siblings(rel, sub)
            continue
        hide(rel)

hide_siblings('cts', [k.split('/', 1)[1] for k in keep if k.startswith('cts/')])
hide_siblings('platform_testing', [k.split('/', 1)[1] for k in keep if k.startswith('platform_testing/')])
# The image/signing toolchain requires care_map_generator -> python-symbol.
# Its definition lives here even though neighbouring modules are host tests.
hide_siblings("development", ["sdk", "scripts", "samples/AconfigDemo", "samples/SceneTransitionLayoutDemo", "cmds/monkey"])
for d in hide_whole:
    if (root / d).is_dir():
        hide(d)
record.parent.mkdir(parents=True, exist_ok=True)
record.write_text('\n'.join(hidden) + '\n')
print('created', len(hidden), 'markers; pre-existing markers preserved')
