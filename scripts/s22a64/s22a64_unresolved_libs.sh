#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# List NEEDED libraries of the built s22a64 vendor/system ELF files that are not
# installed anywhere in the image (lib, lib64, apex libs), with who needs them.
P=~/aosp16/out-s22a64/target/product/s22a64
RE=$(ls -d ~/aosp16/prebuilts/clang/host/linux-x86/clang-r*/bin/llvm-readelf | tail -1)
cd "$P" || exit 1
find system vendor -name '*.so' -printf '%f\n' | sort -u > /tmp/have.txt
# APEX-provided and linker-provided libs
for l in libc.so libm.so libdl.so ld-android.so libdl_android.so libandroid_runtime_lazy.so; do echo $l; done >> /tmp/have.txt
find ~/aosp16/out-s22a64/soong/.intermediates -path '*apex*' -name '*.so' -printf '%f\n' 2>/dev/null | sort -u >> /tmp/have.txt
sort -u -o /tmp/have.txt /tmp/have.txt
find vendor system -type f \( -name '*.so' -o -path '*/bin/*' \) | while read -r f; do
  "$RE" -d "$f" 2>/dev/null | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p' | while read -r n; do
    grep -qxF "$n" /tmp/have.txt || echo "$n <- $f"
  done
done | sort > ~/logs/s22a64/unresolved-libs.txt
cut -d' ' -f1 ~/logs/s22a64/unresolved-libs.txt | sort | uniq -c | sort -rn
