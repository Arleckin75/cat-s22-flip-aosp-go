#!/usr/bin/env bash
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Safety guard for the trial A17 build: stop the build's process group (by pid, no pkill/pgrep -f) when memory runs out.
# Runs on the host itself, so it works even if ssh stops answering. Ends when the build writes build.exit.
# Stops if MemAvailable < 2 GiB, or if swap use grew by more than 1.5 GiB since the guard started while
# MemAvailable < 4 GiB (old swap content from earlier runs is ignored).
logs="$HOME/logs/aosp17"
: > "$logs/guard.log"
swap_now() { awk '/SwapTotal/ {t=$2} /SwapFree/ {f=$2} END {print int((t-f)/1024)}' /proc/meminfo; }
base=$(swap_now)
echo "$(date +%T) guard start swap_base=${base}MiB" >> "$logs/guard.log"
while [ ! -f "$logs/build.exit" ]; do
  avail=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)
  swapused=$(swap_now)
  grew=$((swapused - base))
  echo "$(date +%T) avail=${avail}MiB swapused=${swapused}MiB grew=${grew}MiB load=$(cut -d' ' -f1 /proc/loadavg)" >> "$logs/guard.log"
  if [ "$avail" -lt 2048 ] || { [ "$grew" -gt 1536 ] && [ "$avail" -lt 4096 ]; }; then
    echo "$(date +%T) LIMIT HIT, stopping build group $(cat "$logs/build.pid")" >> "$logs/guard.log"
    kill -TERM -- "-$(cat "$logs/build.pid")" 2>> "$logs/guard.log"
    echo guard-stopped > "$logs/build.stage"
    exit 0
  fi
  sleep 10
done
