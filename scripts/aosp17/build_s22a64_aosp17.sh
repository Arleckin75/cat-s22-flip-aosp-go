#!/usr/bin/env bash
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Build S22 arm64 images in the existing A17 tree; never flashes or downloads.
# Run via setsid. Uses the same environment, output and guard as the A17 probe.
set -eo pipefail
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
    device/cat/s22a64/perf-stock/Android.bp; do
    test -s "$path" || { echo "Missing required input: $path" >&2; exit 1; }
done
# overrides removes the donor from product packages, but Soong still emits
# its symbols-install edge unless the duplicate prebuilt definition is dropped.
if grep -q 'name: "vendor.qti.hardware.perf@2.2-service"' \
    vendor/xiaomi/mithorium-common-4.19/Android.bp; then
    echo "Drop the donor perf service definition with scripts/aosp17/perf-prebuilt-overrides.txt" >&2
    exit 1
fi
source build/envsetup.sh
echo configuring-s22a64 > "$logs/build.stage"
lunch aosp_cat_s22a64-cp2a-userdebug
# Kernel metadata must not change the accepted GC profile through inheritance
# or a version-only heuristic: this 4.19 kernel has the required backports.
gc_mode=$(get_build_var ENABLE_UFFD_GC)
printf '%s\n' "$gc_mode" > "$logs/s22a64-uffd-gc.txt"
if [ "$gc_mode" != true ]; then
    echo "Expected UFFD GC=true for the S22 backported kernel; got $gc_mode" >&2
    exit 1
fi
if [ "${CAT_S22_A17_HOST_TOOLS_ONLY:-0}" = 1 ]; then
    echo building-s22a64-audit-tools > "$logs/build.stage"
    m checkvintf module-info -j"${CAT_S22_A17_JOBS:-6}" > "$logs/s22a64-host-tools.log" 2>&1
    get_build_var PRODUCT_PACKAGES > "$logs/s22a64-product-packages.txt"
    get_build_var PRODUCT_PACKAGES_DEBUG > "$logs/s22a64-product-packages-debug.txt"
    echo s22a64-audit-tools-built > "$logs/build.stage"
    exit 0
fi
echo compiling-s22a64 > "$logs/build.stage"
m bootimage recoveryimage superimage -j"${CAT_S22_A17_JOBS:-6}" > "$logs/s22a64-build.log" 2>&1
product_out=out/target/product/s22a64
for name in boot recovery super system vendor; do
    test -s "$product_out/$name.img"
done
sha256sum "$product_out"/{boot,recovery,super,system,vendor}.img > "$logs/s22a64-images.sha256"
cat "$logs/s22a64-images.sha256"
echo s22a64-built-not-device-tested > "$logs/build.stage"
