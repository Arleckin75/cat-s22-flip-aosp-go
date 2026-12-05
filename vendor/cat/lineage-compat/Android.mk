#
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
#
# SPDX-License-Identifier: Apache-2.0
#
# Make-based Qualcomm HALs (LineageOS / Mi-Thorium) include the kernel UAPI
# headers from $(TARGET_OUT_INTERMEDIATES)/KERNEL_OBJ/usr and depend on that
# directory; LineageOS makes it in vendor/lineage/build/tasks/kernel.mk from
# the kernel source. Here: a copy of the S22 kernel headers (kernel-headers/,
# see Android.bp), for the arm64 target only.

ifeq ($(TARGET_DEVICE),s22a64)

CAT_COMPAT_KERNEL_HEADERS_SRC := vendor/cat/lineage-compat/kernel-headers/usr
CAT_COMPAT_KERNEL_HEADERS_OUT := $(TARGET_OUT_INTERMEDIATES)/KERNEL_OBJ/usr

$(CAT_COMPAT_KERNEL_HEADERS_OUT): $(shell find $(CAT_COMPAT_KERNEL_HEADERS_SRC) -type f)
	$(hide) rm -rf $@
	$(hide) mkdir -p $(dir $@)
	$(hide) cp -a $(CAT_COMPAT_KERNEL_HEADERS_SRC) $@

endif
