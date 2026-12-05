#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Dependency closure of the stock V30 keymaster 4.0 / gatekeeper services
# (32-bit) against what the s22a64 image already has.
V=~/stock/aosp16-package/vendor-tree
P=~/aosp16/out-s22a64/target/product/s22a64
RE=$(ls -d ~/aosp16/prebuilts/clang/host/linux-x86/clang-r*/bin/llvm-readelf | tail -1)
queue="bin/hw/android.hardware.keymaster@4.0-service-qti bin/hw/android.hardware.gatekeeper@1.0-service-qti lib/hw/android.hardware.gatekeeper@1.0-impl-qti.so lib/hw/gatekeeper.msm8937.so"
seen=" "
stock_files=""
while [ -n "$queue" ]; do
  set -- $queue; f=$1; shift; queue="$*"
  case "$seen" in *" $f "*) continue;; esac
  seen="$seen$f "
  stock_files="$stock_files $f"
  for n in $($RE -d $V/$f | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p'); do
    case $n in libc.so|libm.so|libdl.so) continue;; esac
    if [ -e $P/vendor/lib/$n ] || [ -e $P/system/lib/$n ]; then continue; fi
    if [ -e $V/lib/$n ]; then queue="$queue lib/$n"; else echo "NOT IN IMAGE OR STOCK VENDOR: $n (needed by $f)"; fi
  done
done
echo "== stock files to install:"
for f in $stock_files; do echo "  $f $(sha256sum $V/$f | cut -c1-8)"; done
echo "== dlopen names in stock libs:"
for f in $stock_files; do strings $V/$f | grep -E '^lib[A-Za-z0-9_@.-]+\.so$' ; done | sort -u | while read n; do
  [ -e $P/vendor/lib/$n ] || [ -e $P/system/lib/$n ] || echo "  $n $( [ -e $V/lib/$n ] && echo stock || echo none)"
done
echo "== stock manifest entries:"
grep -n -B2 -A6 -E "keymaster|gatekeeper" $V/etc/vintf/manifest.xml | head -40
echo "== our manifest entries:"
grep -rn -l -E "keymaster|gatekeeper" $P/vendor/etc/vintf/ 2>/dev/null
echo "== our file_contexts:"
grep -E "keymaster|gatekeeper" $P/vendor/etc/selinux/vendor_file_contexts
