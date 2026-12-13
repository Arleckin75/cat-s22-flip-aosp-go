#
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
#
# SPDX-License-Identifier: Apache-2.0
#
# Experimental 64-bit target for the CAT S22 Flip on kernel 4.19, with an own
# arm64 vendor from the Mi-Thorium msm8937 common tree (stage 2: full Android
# boot). Stage 1 used this product for recovery.img only.
#
# device/cat/s22a64/prebuilt/ is filled on the build host (kernel, DTB, dtbo
# from the kernel repo); it is never committed. The Mi-Thorium trees and
# blobs are put into the source tree on the build host only.

# One 64-bit zygote: no app in the image is 32-bit only, and a second
# (32-bit) zygote costs about 170 MB on this 2 GB phone. Apps with only 32-bit
# native code cannot be installed; 32-bit native services and HALs still run.
# Read by core_64_bit.mk, so set before it.
ZYGOTE_FORCE_64 := true
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

# full_base_telephony.mk supplies the telephony stack, but not its SMS client.
PRODUCT_PACKAGES += messaging

# Java heap for a 2 GB phone, as the Mi8937 device tree. Without dalvik.vm.heap*
# ART caps every app at 16 MB and system_server dies of OutOfMemoryError
# after boot (black screen).
$(call inherit-product, frameworks/native/build/phone-xhdpi-2048-dalvik-heap.mk)

# Common tree settings read by device.mk
TARGET_KERNEL_VERSION := 4.19
TARGET_BOARD_PLATFORM := msm8937
TARGET_HAS_NO_CONSUMERIR := true
# S22 key backends instead of the common tree's HALs (device.mk).
# Software by default; the separate hwkeys product selects private V30 HALs.
TARGET_USES_DEVICE_SPECIFIC_KEYMASTER := true
TARGET_USES_DEVICE_SPECIFIC_GATEKEEPER := true
# Mi-Thorium's mithorium.mk adapted to AOSP 16 (see the file)
$(call inherit-product, device/cat/s22a64/device.mk)

# Set this in the leaf product: inherited default_art_config.mk otherwise
# wins over a later inherited device.mk value. This kernel has the required
# userfaultfd/MREMAP_DONTUNMAP backports (validated on the phone).
ifeq ($(PLATFORM_VERSION),17)
PRODUCT_ENABLE_UFFD_GC := true
endif

# One physical SIM slot, as in stock V30. The common radio property file uses
# optional defaults through the A17 patch series.
ifeq ($(PLATFORM_VERSION),17)
PRODUCT_VENDOR_PROPERTIES += \
    persist.radio.multisim.config=ssss \
    ro.telephony.default_network=33
endif

# Dynamic partitions (super: system, vendor)
PRODUCT_USE_DYNAMIC_PARTITIONS := true
PRODUCT_BUILD_SUPER_PARTITION := true

# Screen
TARGET_SCREEN_HEIGHT := 640
TARGET_SCREEN_WIDTH := 480

PRODUCT_SOONG_NAMESPACES += device/cat/s22a64

# AOSP's libwifi_hal asks for libwifi-hal-qcom (BOARD_WLAN_DEVICE qcwcn),
# which hardware/qcom-caf/wlan keeps in its namespace
PRODUCT_SOONG_NAMESPACES += hardware/qcom-caf/wlan

# Kernel, first-stage fstab
PRODUCT_COPY_FILES += \
    device/cat/s22a64/prebuilt/Image.gz-dtb:kernel \
    device/cat/s22a64/fstab.qcom:$(TARGET_COPY_OUT_RAMDISK)/fstab.qcom

PRODUCT_NAME := aosp_cat_s22a64
PRODUCT_DEVICE := s22a64
PRODUCT_BRAND := Cat
PRODUCT_MANUFACTURER := Cat
PRODUCT_MODEL := S22 FLIP

# As the Mi-Thorium products (product_launched_with_n_mr1): the vendor blobs
# and their property names predate the API 30 rules (e.g. the vendor
# property prefix check); the stock S22 launched with 30.
PRODUCT_SHIPPING_API_LEVEL := 25
