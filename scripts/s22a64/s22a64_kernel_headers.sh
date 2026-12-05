#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Kernel UAPI headers of the S22 kernel 4.19 (branch main) for the arm64
# vendor (aosp_cat_s22a64): headers_install, then the cleanup LineageOS does
# (vendor/lineage/tools/clean_headers.sh: bionic's clean_header.py -u on the
# signal headers, whose struct sigaction clashes with bionic), then copy to
# ~/aosp16/vendor/cat/lineage-compat/kernel-headers. Re-runnable.
set -euo pipefail
SRC=~/kernel/cat-s22-flip-kernel
OUT=~/kernel/out-develop
H=~/kernel/headers-develop
DST=~/aosp16/vendor/cat/lineage-compat/kernel-headers
export PATH=~/kernel/clang/bin:$PATH

rm -rf "$H"
make -s -C "$SRC" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 CC=clang \
    INSTALL_HDR_PATH="$H/usr" headers_install
find "$H" -name ".*install*" -delete
(cd ~/aosp16 && ANDROID_BUILD_TOP=$PWD python3 bionic/libc/kernel/tools/clean_header.py -u \
    "$H/usr/include/asm/signal.h" "$H/usr/include/asm-generic/signal.h")
# The 4.19 ION API has no handles, but libion's <ion/ion.h> still declares
# its legacy functions with ion_user_handle_t (int in the old ION uapi).
sed -i '/#include <linux\/types.h>/a typedef int ion_user_handle_t;' \
    "$H/usr/include/linux/ion.h"
grep -q 'typedef int ion_user_handle_t' "$H/usr/include/linux/ion.h"
rm -rf "$DST"
cp -a "$H" "$DST"
echo "kernel $(git -C "$SRC" rev-parse --short HEAD): $(find "$DST" -name '*.h' | wc -l) headers"
