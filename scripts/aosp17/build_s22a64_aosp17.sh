#!/usr/bin/env bash
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Build S22 arm64 images in the existing A17 tree; never flashes or downloads.
# Run via setsid. Uses the same environment, output and guard as the A17 probe.
set -eo pipefail
variant=${CAT_S22_A17_BUILD_VARIANT:-userdebug}
case "$variant" in
    user|userdebug) ;;
    *) echo "CAT_S22_A17_BUILD_VARIANT must be user or userdebug" >&2; exit 64 ;;
esac
if [ "$variant" = user ] && [ "${CAT_S22_A17_HARDWARE_KEYS:-0}" != 0 ]; then
    echo "The unvalidated hardware-key experiment is not a release product" >&2
    exit 64
fi
if [ -n "${CAT_S22_A17_BUILD_NUMBER:-}" ]; then
    case "$CAT_S22_A17_BUILD_NUMBER" in
        *[!A-Za-z0-9._-]*) echo "Invalid build number" >&2; exit 64 ;;
    esac
    export BUILD_NUMBER="$CAT_S22_A17_BUILD_NUMBER"
elif [ "$variant" = user ]; then
    echo "Set a unique CAT_S22_A17_BUILD_NUMBER for a user build" >&2
    exit 64
fi
check_modes=0
for option in CAT_S22_A17_CHECK_ONLY CAT_S22_A17_HOST_TOOLS_ONLY CAT_S22_A17_POLICY_ONLY CAT_S22_A17_SIGNING_METADATA_ONLY CAT_S22_A17_TARGET_FILES CAT_S22_A17_DRY_RUN; do
    case "${!option:-0}" in
        0) ;;
        1) if [ "$option" != CAT_S22_A17_TARGET_FILES ] && [ "$option" != CAT_S22_A17_DRY_RUN ]; then check_modes=$((check_modes + 1)); fi ;;
        *) echo "$option must be 0 or 1" >&2; exit 64 ;;
    esac
done
if [ "$check_modes" -gt 1 ] || { [ "$check_modes" -gt 0 ] && { [ "${CAT_S22_A17_TARGET_FILES:-0}" = 1 ] || [ "${CAT_S22_A17_DRY_RUN:-0}" = 1 ]; }; }; then
    echo "Choose one check mode or an image build, not both" >&2
    exit 64
fi
exec 9>"$HOME/logs/aosp16/cycle.lock"
flock -n 9 || { echo "Another build holds cycle.lock" >&2; exit 75; }
export PATH="$HOME/bin:$PATH"
export GIT_PAGER=cat PAGER=cat
export USE_CCACHE=1 CCACHE_COMPRESS=1 CCACHE_MAXSIZE=50G
export ALLOW_MISSING_DEPENDENCIES=true
export CAT_S22_SOONG_GOMEMLIMIT=6GiB CAT_S22_SOONG_GOGC=20
# Keep explicitly marked memory-heavy jobs serial while using more CPU for
# ordinary compilation. UI renders this limit into combined Ninja highmem_pool.
export NINJA_HIGHMEM_NUM_JOBS=1
logs="$HOME/logs/aosp17"
mkdir -p "$logs"
rm -f "$logs/build.exit"
echo $$ > "$logs/build.pid"
finish_build() {
    result=$?
    trap - EXIT
    if grep -q 'LIMIT HIT' "$logs/guard.log" 2>/dev/null; then
        result=143
        echo guard-stopped > "$logs/build.stage"
    elif [ "$result" -ne 0 ]; then
        if [ "${CAT_S22_A17_HOST_TOOLS_ONLY:-0}" = 1 ]; then
            echo s22a64-audit-tools-failed > "$logs/build.stage"
        else
            echo s22a64-build-failed > "$logs/build.stage"
        fi
    fi
    echo "$result" > "$logs/build.exit"
    if [ -n "${guard_pid:-}" ]; then
        kill "$guard_pid" 2>/dev/null || true
        wait "$guard_pid" 2>/dev/null || true
    fi
    exit "$result"
}
trap finish_build EXIT
trap 'exit 143' TERM
trap 'exit 130' INT
setsid bash "$HOME/scripts/mem_guard_aosp17.sh" 9>&- &
guard_pid=$!
cd "$HOME/aosp17"
# The repository keeps an A16 base BoardConfig plus the published A17 patch
# layer. Copying that base alone drops the working WLAN/policy configuration.
# Refuse before Soong, rather than rediscovering duplicate modules or booting
# the wrong SELinux policy. Apply patches/aosp17/device-cat-s22a64 first.
python3 - <<'PY'
from pathlib import Path
text = Path('device/cat/s22a64/BoardConfig.mk').read_text()
required = [
    'TARGET_USES_HARDWARE_QCOM_WLAN := false',
    'SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS += device/cat/s22a64/sepolicy-a17/public',
    'SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += device/cat/s22a64/sepolicy-a17/private',
    'BOARD_VENDOR_SEPOLICY_DIRS += device/cat/s22a64/sepolicy-a17/vendor',
    'SELINUX_IGNORE_NEVERALLOWS := false',
]
if any(line not in text for line in required) or 'androidboot.selinux=permissive' in text:
    raise SystemExit('Missing preserved A17 BoardConfig patch layer; apply patches/aosp17/device-cat-s22a64 before building')
policy = Path('frameworks/base/services/core/java/com/android/server/policy/PhoneWindowManager.java').read_text()
if 'cats22.cover.action.PROGRAMMABLE_KEY' not in policy:
    raise SystemExit('Missing A17 programmable-key routing patch; apply patches/aosp17/frameworks-base before building')
PY
for path in \
    device/cat/s22a64/prebuilt/Image.gz-dtb \
    device/cat/s22a64/prebuilt/dtb/qm215-cats22-base.dtb \
    device/cat/s22a64/prebuilt/dtbo.img \
    device/cat/s22a64/audio-stock/firmware/aw881xx_acf.bin \
    device/cat/s22a64/audio/mixer_paths.xml \
    device/cat/s22a64/audio/audio_platform_info_intcodec.xml \
    device/cat/s22a64/sensors-stock/lib/sensors.ssc.so \
    device/cat/s22a64/sensors-stock/lib/libsensor_reg.so \
    device/cat/s22a64/sensors-stock/lib/libqmi_csi.so \
    device/cat/s22a64/sensors-stock/bin/sensors.qti \
    device/cat/s22a64/sensors-stock/etc/sensors/sensor_def_qcomdev.conf \
    device/cat/s22a64/sensors-stock/sensors-stock.mk \
    device/cat/s22a64/perf-stock/bin/hw/vendor.qti.hardware.perf@2.2-service \
    device/cat/s22a64/perf-stock/lib/libqti-perfd.so \
    device/cat/s22a64/perf-stock/etc/perf/targetconfig.xml \
    device/cat/s22a64/perf-stock/perf-stock.mk \
    device/cat/s22a64/perf-stock/Android.bp \
    device/cat/s22a64/battery/Android.bp \
    device/cat/s22a64/battery/cat-s22-vm-bms.rc \
    device/cat/s22a64/battery/stock/vm_bms; do
    test -s "$path" || { echo "Missing required input: $path" >&2; exit 1; }
done
python3 - <<'PY'
import hashlib
from pathlib import Path
binary = Path('device/cat/s22a64/battery/stock/vm_bms')
if hashlib.sha256(binary.read_bytes()).hexdigest() != 'ef79e2df75b18a6054995e11264ce145f23ce949576df9e0ded3351729288b86':
    raise SystemExit('Import the pinned private V30 VM-BMS before building')
PY
# overrides removes the donor from product packages, but Soong still emits
# its symbols-install edge unless the duplicate prebuilt definition is dropped.
if grep -q 'name: "vendor.qti.hardware.perf@2.2-service"' \
    vendor/xiaomi/mithorium-common-4.19/Android.bp; then
    echo "Drop the donor perf service definition with scripts/aosp17/perf-prebuilt-overrides.txt" >&2
    exit 1
fi
source build/envsetup.sh
echo configuring-s22a64 > "$logs/build.stage"
case "${CAT_S22_A17_HARDWARE_KEYS:-0}" in
    0) lunch "aosp_cat_s22a64-cp2a-$variant" ;;
    1)
        test -s device/cat/s22a64/keymaster-stock/keymaster-stock.mk || {
            echo "Import pinned private V30 key HALs before selecting hardware keys" >&2
            exit 1
        }
        lunch aosp_cat_s22a64_hwkeys-cp2a-userdebug
        ;;
    *) echo "CAT_S22_A17_HARDWARE_KEYS must be 0 or 1" >&2; exit 1 ;;
esac
# A hardware candidate must not silently retain the software /default services.
get_build_var PRODUCT_PACKAGES > "$logs/s22a64-product-packages.txt"
python3 - "$logs/s22a64-product-packages.txt" "${CAT_S22_A17_HARDWARE_KEYS:-0}" <<'PY'
import sys
from pathlib import Path
packages = set(Path(sys.argv[1]).read_text().split())
software = {'android.hardware.security.keymint-service',
            'com.android.hardware.gatekeeper.nonsecure'}
hardware = {'cat_s22_stock_keymaster_service', 'cat_s22_stock_gatekeeper_service'}
wanted, forbidden = (hardware, software) if sys.argv[2] == '1' else (software, hardware)
if not wanted <= packages or forbidden & packages:
    raise SystemExit('Key backend package selection mismatch; refusing to build')
PY
# Kernel metadata must not change the accepted GC profile through inheritance
# or a version-only heuristic: this 4.19 kernel has the required backports.
gc_mode=$(get_build_var ENABLE_UFFD_GC)
printf '%s\n' "$gc_mode" > "$logs/s22a64-uffd-gc.txt"
if [ "$gc_mode" != true ]; then
    echo "Expected UFFD GC=true for the S22 backported kernel; got $gc_mode" >&2
    exit 1
fi
if [ "$variant" = user ]; then
    test "$(get_build_var TARGET_BUILD_VARIANT)" = user
    test "$(get_build_var SELINUX_IGNORE_NEVERALLOWS)" != true
    case " $(get_build_var BOARD_KERNEL_CMDLINE) " in
        *" androidboot.selinux=permissive "*) echo "Refusing permissive user boot" >&2; exit 1 ;;
    esac
fi
if [ "${CAT_S22_A17_CHECK_ONLY:-0}" = 1 ]; then
    echo analysing-s22a64-"$variant" > "$logs/build.stage"
    m nothing -j"${CAT_S22_A17_JOBS:-6}" > "$logs/s22a64-analysis.log" 2>&1
    for variable in TARGET_BUILD_VARIANT BUILD_NUMBER SELINUX_IGNORE_NEVERALLOWS BOARD_KERNEL_CMDLINE; do
        printf '%s=%s\n' "$variable" "$(get_build_var "$variable")"
    done > "$logs/s22a64-analysis-variables.txt"
    cat "$logs/s22a64-analysis-variables.txt"
    echo analysed-s22a64-"$variant"-not-built > "$logs/build.stage"
    exit 0
fi
if [ "${CAT_S22_A17_HOST_TOOLS_ONLY:-0}" = 1 ]; then
    echo building-s22a64-audit-tools > "$logs/build.stage"
    m checkvintf module-info -j"${CAT_S22_A17_JOBS:-6}" > "$logs/s22a64-host-tools.log" 2>&1
    get_build_var PRODUCT_PACKAGES > "$logs/s22a64-product-packages.txt"
    get_build_var PRODUCT_PACKAGES_DEBUG > "$logs/s22a64-product-packages-debug.txt"
    echo s22a64-audit-tools-built > "$logs/build.stage"
    exit 0
fi
if [ "${CAT_S22_A17_POLICY_ONLY:-0}" = 1 ]; then
    echo checking-s22a64-"$variant"-policy > "$logs/build.stage"
    m sepolicy_neverallows precompiled_sepolicy -j"${CAT_S22_A17_JOBS:-6}" > "$logs/s22a64-policy.log" 2>&1
    echo checked-s22a64-"$variant"-policy-not-images > "$logs/build.stage"
    exit 0
fi
if [ "${CAT_S22_A17_SIGNING_METADATA_ONLY:-0}" = 1 ]; then
    echo collecting-s22a64-signing-metadata > "$logs/build.stage"
    m apkcerts-list apexkeys.txt -j"${CAT_S22_A17_JOBS:-6}" > "$logs/s22a64-signing-metadata.log" 2>&1
    echo collected-s22a64-signing-metadata-not-images > "$logs/build.stage"
    exit 0
fi
echo compiling-s22a64 > "$logs/build.stage"
targets=(bootimage recoveryimage superimage)
if [ "${CAT_S22_A17_TARGET_FILES:-0}" = 1 ]; then
    targets+=(target-files-package otatools)
fi
if [ "${CAT_S22_A17_DRY_RUN:-0}" = 1 ]; then
    echo planning-s22a64-"$variant"-images > "$logs/build.stage"
    NINJA_ARGS="-n ${NINJA_ARGS:-}" m "${targets[@]}" -j"${CAT_S22_A17_JOBS:-6}" > "$logs/s22a64-plan.log" 2>&1
    echo planned-s22a64-"$variant"-not-built > "$logs/build.stage"
    exit 0
fi
m "${targets[@]}" -j"${CAT_S22_A17_JOBS:-6}" > "$logs/s22a64-build.log" 2>&1
product_out=out/target/product/s22a64
for name in boot recovery super system vendor; do
    test -s "$product_out/$name.img"
done
sha256sum "$product_out"/{boot,recovery,super,system,vendor}.img > "$logs/s22a64-images.sha256"
cat "$logs/s22a64-images.sha256"
echo s22a64-built-not-device-tested > "$logs/build.stage"
