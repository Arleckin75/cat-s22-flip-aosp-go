# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Experimental hardware key backend. NOT an upgrade from software-backed /data.
# No automatic migration of PIN, FBE or application keys is provided.
CAT_S22_HARDWARE_KEYS := true
$(call inherit-product, device/cat/s22a64/aosp_cat_s22a64.mk)
PRODUCT_NAME := aosp_cat_s22a64_hwkeys
