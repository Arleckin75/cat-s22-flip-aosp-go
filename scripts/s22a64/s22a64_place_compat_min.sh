#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Replace ~/aosp16/hardware/lineage/compat (a full copy of the LineageOS repo,
# whose other shims need LineageOS-only modules such as libgui_vendor) by the
# two parts s22a64 needs: the radio config c_shim libraries (libril-qc-hal-qmi)
# and the libcrypto-v33 prebuilt (Widevine). Source: ~/mithorium/deps2 copy.
set -eu
S=~/mithorium/deps2/hardware/lineage/compat
T=~/aosp16/hardware/lineage/compat
[ -f "$S/Android.bp" ] || { echo "no source"; exit 1; }
rm -rf "$T"
mkdir -p "$T/interfaces/_backend/radio" "$T/vndk/v33/arm" "$T/vndk/v33/arm64"
cp -a "$S/interfaces/_backend/radio/config" "$T/interfaces/_backend/radio/"
cp -a "$S/vndk/v33/arm/libcrypto-v33.so" "$T/vndk/v33/arm/"
cp -a "$S/vndk/v33/arm64/libcrypto-v33.so" "$T/vndk/v33/arm64/"
for f in NOTICE LICENSE COPYING; do [ -f "$S/$f" ] && cp -a "$S/$f" "$T/"; done
python3 - "$S/Android.bp" "$T/Android.bp" <<'PY'
import re, sys
text = open(sys.argv[1]).read()
keep = []
for m in re.finditer(r'^[a-z_0-9]+ \{\n(?:.*\n)*?^\}\n', text, re.M):
    if re.search(r'^\s+name: "libcrypto-v33"', m.group(0), re.M):
        keep.append(m.group(0))
assert len(keep) == 1, len(keep)
hdr = ("// Part of LineageOS hardware/lineage/compat (lineage-23.0, b7992333fe):\n"
       "// only the libcrypto-v33 prebuilt, for the Widevine blobs of s22a64.\n\n")
open(sys.argv[2], "w").write(hdr + keep[0])
PY
find "$T" -type f | sort
