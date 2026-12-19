#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copy the stock V30 speaker amplifier profile of the S22 (aw881xx_acf.bin)
# from the builder's own V30 vendor tree into device/cat/s22a64/audio-stock in
# ~/aosp16 (device.mk installs it to /vendor/firmware, where the aw881xx
# driver of the kernel requests it; without it the amplifier stays off).
# A CAT file: host only, never in the repository.
#
# The mixer paths and platform info are our own (device/cat/s22a64/audio,
# scripts/s22a64/s22a64_gen_audio.py); no ACDB calibration is installed.
set -eu
V=~/stock/aosp16-package/vendor-tree
T=${CAT_S22_TREE:-$HOME/aosp16}/device/cat/s22a64/audio-stock
rm -rf "$T"
mkdir -p "$T/firmware"

copy() { # <source in V> <destination in T> <sha256 prefix>
    cp "$V/$1" "$T/$2"
    got=$(sha256sum "$V/$1" | cut -c1-8)
    [ "$got" = "$3" ] || { echo "hash $1 $got != $3"; exit 1; }
    echo "ok $1 $got"
}
copy firmware/aw881xx_acf.bin firmware/aw881xx_acf.bin 8251ebfd
find "$T" -type f -exec touch {} +
