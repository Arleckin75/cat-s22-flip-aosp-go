#!/usr/bin/env bash
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Trial build: plain AOSP 17 (android-17.0.0_r1) aosp_arm64 system image.
# No patches, no device tree. Never flashed. Tree: ~/aosp17 (not ~/aosp16).
# Soong memory is capped (see patch_soong_aosp17.py); run via setsid so the guard can stop the group.
set -eo pipefail
exec 9>"$HOME/logs/aosp16/cycle.lock"   # never at the same time as another build
flock 9
export PATH="$HOME/bin:$PATH"
export GIT_PAGER=cat PAGER=cat
export USE_CCACHE=1 CCACHE_COMPRESS=1 CCACHE_MAXSIZE=50G
export ALLOW_MISSING_DEPENDENCIES=true
export CAT_S22_SOONG_GOMEMLIMIT=6GiB CAT_S22_SOONG_GOGC=20
logs="$HOME/logs/aosp17"; mkdir -p "$logs"; rm -f "$logs/build.exit"
echo $$ > "$logs/build.pid"
trap 'echo $? > "$HOME/logs/aosp17/build.exit"' EXIT
cd "$HOME/aosp17"
source build/envsetup.sh
echo configuring > "$logs/build.stage"
lunch aosp_arm64-cp2a-userdebug
echo compiling > "$logs/build.stage"
m systemimage -j3 > "$logs/build.log" 2>&1
test -s out/target/product/generic_arm64/system.img
sha256sum out/target/product/generic_arm64/system.img | tee "$logs/system-image.sha256"
echo built-not-device-tested > "$logs/build.stage"
