#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Put the four Mi8937 device blobs s22a64 needs into ~/aosp16/vendor/xiaomi/Mi8937
# (host only, never published): gatekeeper.msm8937 and keystore.msm8937 (QSEE
# HAL modules, lib64) and the Adreno 308 microcode a300_pfp/pm4.fw. Source:
# ~/mithorium/deps3/Mi8937 (Mi-Thorium proprietary_vendor_xiaomi_Mi8937,
# a15_qpr2/master). The rest of that repo (Xiaomi cameras, Dirac, sensors) is
# not used.
set -eu
S=~/mithorium/deps3/Mi8937
T=~/aosp16/vendor/xiaomi/Mi8937
[ -f "$S/Android.bp" ] || { echo "no source"; exit 1; }
[ -e "$T" ] && { echo "exists $T"; exit 1; }
for f in vendor/lib64/hw/gatekeeper.msm8937.so vendor/lib64/hw/keystore.msm8937.so \
         vendor/firmware/a300_pfp.fw vendor/firmware/a300_pm4.fw; do
    mkdir -p "$T/proprietary/$(dirname $f)"
    cp -a "$S/proprietary/$f" "$T/proprietary/$f"
done
python3 - "$S/Android.bp" "$T/Android.bp" <<'PY'
import re, sys
text = open(sys.argv[1]).read()
want = {"gatekeeper.msm8937", "keystore.msm8937"}
keep = []
for m in re.finditer(r'^[a-z_0-9]+ \{\n(?:.*\n)*?^\}\n', text, re.M):
    n = re.search(r'^\s+name: "([^"]+)"', m.group(0), re.M)
    if n and n.group(1) in want:
        keep.append(m.group(0))
assert len(keep) == 2, len(keep)
hdr = ("// Part of Mi-Thorium proprietary_vendor_xiaomi_Mi8937 (a15_qpr2/master,\n"
       "// dda3785): only the gatekeeper and keystore HAL modules, for s22a64.\n\n")
open(sys.argv[2], "w").write(hdr + "\n".join(keep))
PY
cat "$T/Android.bp"
cd "$T" && find . -type f | sort && sha256sum proprietary/vendor/*/*.fw proprietary/vendor/lib64/hw/*.so
