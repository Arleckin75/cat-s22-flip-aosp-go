# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
#
# Board configuration of the CAT S22 Flip system image: 32-bit ARM userspace
# with 64-bit binder, as the stock QM215 vendor expects. Found by the build
# through PRODUCT_DEVICE := s22 (aosp_cat_s22.mk).

include build/make/target/board/generic/BoardConfig.mk

BOARD_SEPOLICY_DIRS += build/make/target/board/generic_arm64/sepolicy

ifeq ($(BOARD_SYSTEMIMAGE_PARTITION_RESERVED_SIZE),)
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1572864000
endif
TARGET_USES_64_BIT_BINDER := true

TARGET_SYSTEM_PROP := device/cat/s22/system.prop $(TARGET_SYSTEM_PROP)

# V30's firmware/persist mount points. Do not create the unused Huawei
# /sec_storage and Samsung /efs directories from the former generic board.
BOARD_ROOT_EXTRA_FOLDERS += bt_firmware persist
