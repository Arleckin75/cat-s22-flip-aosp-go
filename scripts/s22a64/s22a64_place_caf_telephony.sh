#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Put the CAF telephony libraries the Qualcomm telephony apps need
# (ims-ext-common, qti-telephony-utils, qti-telephony-hidl-wrapper) from
# LineageOS/android_vendor_codeaurora_telephony lineage-23.0 (BSD-3 Linux
# Foundation / Apache-2.0 file headers) into ~/aosp16/vendor/codeaurora/telephony.
#
# device/cat/s22/ims (the 32-bit ROM, parsed for every product) already
# defines modules of these names from the stock V30 jars, so the module names
# get an s22a64_caf_ prefix here; `stem` keeps the jar file names, which the
# permission XMLs point at.
set -eu
S=~/mithorium/deps5/codeaurora-telephony
T=~/aosp16/vendor/codeaurora/telephony
[ "$(cat $S/COMMIT)" = 522eeb16de339fb84e3e8326f686c80b4e8ace4b ] || { echo "wrong source commit"; exit 1; }
rm -rf "$T"
mkdir -p "$T"
(cd "$S" && tar cf - --exclude=COMMIT .) | tar xf - -C "$T"
for m in ims-ext-common qti-telephony-utils qti-telephony-hidl-wrapper; do
    f=$(grep -l "name: \"$m\"," "$T"/*/Android.bp "$T"/ims/*/Android.bp 2>/dev/null)
    [ -n "$f" ] || { echo "no module $m"; exit 1; }
    sed -i "s|^\(\s*\)name: \"$m\",|\1name: \"s22a64_caf_$m\",\n\1stem: \"$m\",|" "$f"
    grep -n -A1 "name: \"s22a64_caf_$m\"" "$f"
done
find "$T" -type f -exec touch {} +
find "$T" -name Android.bp | sort
