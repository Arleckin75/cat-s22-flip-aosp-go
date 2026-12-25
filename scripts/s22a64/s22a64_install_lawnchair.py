#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Put your Lawnchair build into the device tree.

Build it first: check out LawnchairLauncher/lawnchair at v16.0.0-beta1.0 with
submodules, `git apply` patches/lawnchair/*.patch and run
`./gradlew assembleLawnWithQuickstepGithubRelease`. Nothing is downloaded here.
Usage: s22a64_install_lawnchair.py <apk> <aosp tree>
"""
from pathlib import Path
import sys
import zipfile


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    source = Path(sys.argv[1])
    with zipfile.ZipFile(source) as apk:
        libraries = {n.split('/')[1] for n in apk.namelist() if n.startswith('lib/')}
    if libraries != {'arm64-v8a'}:
        raise SystemExit('Not the patched arm64 build')
    target = Path(sys.argv[2]) / 'device/cat/s22a64/lawnchair/Lawnchair.apk'
    target.parent.mkdir(exist_ok=True)
    target.write_bytes(source.read_bytes())
    print('Imported:', target)


if __name__ == '__main__':
    main()
