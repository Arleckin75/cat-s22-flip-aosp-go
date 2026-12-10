#!/usr/bin/env bash
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Probe: can ~/aosp17 (android-17.0.0_r1) analyse the aosp_cat_s22a64 product (device/cat/s22a64 + the Mi-Thorium trees
# copied from ~/aosp16)? Soong analysis only (target "nothing"), no compile. Never flashed.
# Run via setsid; this script starts mem_guard_aosp17.sh itself.
set -eo pipefail
exec 9>"$HOME/logs/aosp16/cycle.lock"   # never at the same time as another build
flock -n 9 || { echo "Another build holds cycle.lock" >&2; exit 75; }
export PATH="$HOME/bin:$PATH"
export GIT_PAGER=cat PAGER=cat
export USE_CCACHE=1 CCACHE_COMPRESS=1 CCACHE_MAXSIZE=50G
# Match the plain A17 build's reduced source tree. Missing dependencies produce
# failing Ninja rules when a real image target selects the affected module;
# `nothing` alone does not prove that the image dependencies are complete.
export ALLOW_MISSING_DEPENDENCIES=true
export CAT_S22_SOONG_GOMEMLIMIT=6GiB CAT_S22_SOONG_GOGC=20
logs="$HOME/logs/aosp17"; mkdir -p "$logs"; rm -f "$logs/build.exit"
echo $$ > "$logs/build.pid"
finish_probe() {
    result=$?
    trap - EXIT
    if grep -q 'LIMIT HIT' "$logs/guard.log" 2>/dev/null; then
        result=143
        echo guard-stopped > "$logs/build.stage"
    elif [ "$result" -ne 0 ]; then
        echo probe-failed > "$logs/build.stage"
    fi
    echo "$result" > "$logs/build.exit"
    if [ -n "${guard_pid:-}" ]; then
        kill "$guard_pid" 2>/dev/null || true
        wait "$guard_pid" 2>/dev/null || true
    fi
    exit "$result"
}
trap finish_probe EXIT
trap 'exit 143' TERM
trap 'exit 130' INT
# The caller must start this script in its own session (setsid).
# Start the existing guard only after the current pid and exit marker are ready.
setsid bash "$HOME/scripts/mem_guard_aosp17.sh" 9>&- &
guard_pid=$!
cd "$HOME/aosp17"
source build/envsetup.sh
echo configuring > "$logs/build.stage"
lunch aosp_cat_s22a64-cp2a-userdebug
echo analysing > "$logs/build.stage"
m nothing -j3 > "$logs/probe.log" 2>&1
echo analysed-not-built > "$logs/build.stage"
