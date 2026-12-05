#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copy the stock V30 keymaster 4.0 / gatekeeper files (32-bit) from the
# builder's own V30 vendor tree next to device/cat/s22a64/keymaster/Android.bp
# in ~/aosp16. CAT/Qualcomm files: host only, never in the repository.
set -eu
V=~/stock/aosp16-package/vendor-tree
T=~/aosp16/device/cat/s22a64/keymaster
[ -f "$T/Android.bp" ] || { echo "no $T/Android.bp"; exit 1; }
while read -r src sum; do
    [ -n "$src" ] || continue
    cp "$V/$src" "$T/$(basename "$src")"
    got=$(sha256sum "$T/$(basename "$src")" | cut -c1-8)
    [ "$got" = "$sum" ] || { echo "hash $src $got != $sum"; exit 1; }
    echo "ok $src $got"
done <<'EOF'
bin/hw/android.hardware.keymaster@4.0-service-qti 3a0b48b2
bin/hw/android.hardware.gatekeeper@1.0-service-qti 373c59ef
lib/hw/android.hardware.gatekeeper@1.0-impl-qti.so 5cb01d05
lib/hw/gatekeeper.msm8937.so 49b0dfc9
lib/libqtikeymaster4.so e58138d6
lib/libkeymasterdeviceutils.so 7f8d614e
lib/libqcbor.so 89a668f1
lib/libkeymasterutils.so 294320b9
lib/libQSEEComAPI.so 7f86faa8
EOF
cp "$V/etc/init/android.hardware.keymaster@4.0-service-qti.rc" "$T/"
cp "$V/etc/init/android.hardware.gatekeeper@1.0-service-qti.rc" "$T/"
touch "$T"/*
ls -la "$T"
