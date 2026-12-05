#
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
#
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := $(call my-dir)

ifeq ($(TARGET_DEVICE),s22a64)

# Stands in for the ConfigStore HAL service, which AOSP adds for products
# that shipped with API 29 or lower (base_vendor.mk). On Android 16 it cannot
# register (no VINTF entry) and crash-looped every 5 s, each restart also
# running flags_health_check. AOSP's disable_configstore has the same override
# but is not installable, so make never sees it, and a Soong prebuilt_etc does
# not pass overrides to make here; hence this make ETC module.
include $(CLEAR_VARS)
LOCAL_MODULE := s22a64_no_configstore
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_STEM := s22a64-no-configstore.txt
LOCAL_SRC_FILES := configstore/README.txt
LOCAL_VENDOR_MODULE := true
LOCAL_LICENSE_KINDS := SPDX-license-identifier-Apache-2.0
LOCAL_LICENSE_CONDITIONS := notice
LOCAL_OVERRIDES_MODULES := android.hardware.configstore@1.1-service
include $(BUILD_PREBUILT)

endif
