#!/usr/bin/env bash
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Sync plain AOSP 17 (android-17.0.0_r1) for the trial GSI build; no TrebleDroid manifest.
export PATH="$HOME/bin:$PATH"
set -euo pipefail
root=$HOME/aosp17; logs=$HOME/logs/aosp17
mkdir -p "$root" "$logs"; cd "$root"
echo running > "$logs/sync.stage"
if [ ! -d .repo ]; then
  repo init -u https://android.googlesource.com/platform/manifest -b android-17.0.0_r1 --depth=1 --git-lfs
fi
ok=0
for i in 1 2 3; do
  if repo sync -c --force-sync --no-clone-bundle --no-tags -j8; then ok=1; break; fi
done
[ $ok = 1 ] && echo done > "$logs/sync.stage" || { echo failed > "$logs/sync.stage"; exit 1; }
