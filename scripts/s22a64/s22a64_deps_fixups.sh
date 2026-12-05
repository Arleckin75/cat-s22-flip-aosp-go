#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Local fixups of the Mi-Thorium / LineageOS dependencies in ~/aosp16 for
# aosp_cat_s22a64 on plain AOSP 16 (host only, not published). Re-runnable.
set -eu
T=~/aosp16
V=LA.UM.9.6.4.r2-04300-89xx.QSSI13r2.0

# 1. Display guard: the Mi-Thorium one (linkfile of its manifest); it imports
#    vendor/qcom/opensource/display, which is in the tree since 2026-12-04
g=$T/hardware/mithorium/display/$V/Android.bp
rm -f $g
ln -s ../../common/guard-qcom-qssi-display-lineage-19.1.bp $g

# 2. Directories hidden from Soong (.find-ignore prunes them in its finder):
#    list in ~/scripts/s22a64_ignore.txt
grep -v '^#' ~/scripts/s22a64_ignore.txt | while read -r d; do
    [ -n "$d" ] || continue
    touch "$T/$d/.find-ignore"
    # all-makefiles-under in the parent still finds an Android.mk
    [ -f "$T/$d/Android.mk" ] && mv "$T/$d/Android.mk" "$T/$d/Android.mk.s22a64-disabled"
    echo "ignored $d"
done
# 3. Prebuilts that clash with modules built from source here:
#    list in ~/scripts/s22a64_drop_prebuilts.txt
python3 ~/scripts/s22a64_drop_prebuilts.py \
    $T/vendor/xiaomi/mithorium-common-4.19/Android.bp ~/scripts/s22a64_drop_prebuilts.txt
# 3b. The 64-bit IMS JNI libraries share their names with the 32-bit CAT ones
#     of the ROM (device/cat/s22/ims): give them s22a64_ names (stem kept)
python3 ~/scripts/s22a64_ims_jni.py \
    $T/vendor/xiaomi/mithorium-common-4.19/Android.bp \
    ~/mithorium/vendor-4.19-Android.bp.orig \
    $T/vendor/xiaomi/mithorium-common-4.19/mithorium-common-4.19-vendor.mk
# 4. mithorium.mk puts telephony-ext (CAF / LineageOS framework jar, absent
#    here) into PRODUCT_BOOT_JARS: the boot classpath then fails.
python3 - $T/device/xiaomi/mithorium-common/mithorium.mk <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
old = "PRODUCT_BOOT_JARS += \\\n    telephony-ext\n"
if old in s:
    s = s.replace(old, "# CAT S22: no telephony-ext in this tree\n#PRODUCT_BOOT_JARS += telephony-ext\n")
    open(p, "w").write(s); print("unset telephony-ext boot jar")
# 5. Vendor copies of the API 28 cgroup / task profiles: AOSP 16 has no
#    cgroups_28.json / task_profiles_28.json (LineageOS keeps them); the
#    system profiles are used instead.
for f in ("cgroups_28.json:$(TARGET_COPY_OUT_VENDOR)/etc/cgroups.json",
          "task_profiles_28.json:$(TARGET_COPY_OUT_VENDOR)/etc/task_profiles.json"):
    s = open(p).read()
    line = "    system/core/libprocessgroup/profiles/" + f
    for old in (line + " \\\n", line + "\n"):
        if old in s:
            s = s.replace(old, "")
            open(p, "w").write(s); print("dropped vendor", f.split(":")[0])
PY
echo FIXUPS-DONE
