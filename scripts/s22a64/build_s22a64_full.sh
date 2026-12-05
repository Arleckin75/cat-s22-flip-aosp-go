#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Build the full arm64 target aosp_cat_s22a64 (kernel 4.19, own vendor from
# the Mi-Thorium common tree): boot.img, recovery.img, super.img (system +
# vendor). Own OUT_DIR, so the ROM build in ~/aosp16/out is not touched.
# Usage: bash ~/scripts/build_s22a64_full.sh   (log: ~/logs/s22a64/full.log)
set -eo pipefail
exec 9>"$HOME/logs/aosp16/cycle.lock"   # never at the same time as a ROM build
flock 9
export PATH="$HOME/bin:$PATH"
export GIT_PAGER=cat PAGER=cat
export USE_CCACHE=1 CCACHE_COMPRESS=1 CCACHE_MAXSIZE=50G
export OUT_DIR=out-s22a64
logs="$HOME/logs/s22a64"; mkdir -p "$logs"; rm -f "$logs/full.exit"
trap 'echo $? > "$HOME/logs/s22a64/full.exit"' EXIT
cd "$HOME/aosp16"
for f in Image.gz-dtb dtb/qm215-cats22-base.dtb dtbo.img; do
	test -s "device/cat/s22a64/prebuilt/$f"
done
# stock V30 amplifier profile (s22a64_install_stock_audio.sh); without it the
# speaker stays silent. Mixer paths and platform info are our own (audio/).
test -s device/cat/s22a64/audio-stock/firmware/aw881xx_acf.bin
for f in mixer_paths.xml audio_platform_info_intcodec.xml; do
	test -s "device/cat/s22a64/audio/$f"
done
bash "$HOME/scripts/s22a64_deps_fixups.sh"
source build/envsetup.sh
echo configuring > "$logs/full.stage"
lunch aosp_cat_s22a64-bp2a-userdebug
echo compiling > "$logs/full.stage"
m bootimage recoveryimage superimage -j"$(nproc)" 2>&1 | tee "$logs/full.log" | grep -E "^(FAILED|error|#### )|error:" | head -60
p="$HOME/aosp16/$OUT_DIR/target/product/s22a64"
for i in boot.img recovery.img super.img; do test -s "$p/$i"; done
sha256sum "$p"/{boot,recovery,super}.img | tee "$logs/full.sha256"
ls -l "$p"/{system,vendor}.img
echo built-not-device-tested > "$logs/full.stage"
