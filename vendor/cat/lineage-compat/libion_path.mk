#
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
#
# SPDX-License-Identifier: Apache-2.0
#
# $(LIBION_HEADER_PATH_WRAPPER) for the Mi-Thorium display and media HALs
# (LA.UM.9.6.4), which the CAF/LineageOS build provides: they use the
# pre-4.12 ION API (ion_allocation_data.handle, ION_IOC_CUSTOM), served by
# the S22 4.19 kernel through CONFIG_ION_LEGACY. AOSP libion keeps that
# legacy uapi in kernel-headers/; these paths come before the 4.19 kernel
# headers in those modules' include lists.
#

LIBION_HEADER_PATHS := \
    system/memory/libion/include \
    system/memory/libion/kernel-headers
