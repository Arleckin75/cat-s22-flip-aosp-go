#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# For each module name in the list file, report which Android.bp/.mk in the
# Qualcomm/Mi-Thorium trees defines it, or NOT IN TREE.
cd ~/aosp16 || exit 1
while read -r m; do
    [ -z "$m" ] && continue
    base=${m%%:*}
    hit=$(grep -rlE --include=Android.bp --include=Android.mk \
        "(name: *\"|LOCAL_MODULE *:= *)${base//./\\.}(\"|\$| )" \
        hardware/qcom-caf hardware/mithorium vendor/qcom vendor/xiaomi \
        device/xiaomi frameworks/av frameworks/native system/core \
        hardware/interfaces hardware/libhardware external 2>/dev/null | head -2 | tr '\n' ' ')
    echo "$m => ${hit:-NOT IN TREE}"
done < "${1:-$HOME/logs/s22a64/missing-packages.txt}"
