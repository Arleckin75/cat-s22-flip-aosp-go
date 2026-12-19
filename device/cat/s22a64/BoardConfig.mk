#
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
#
# SPDX-License-Identifier: Apache-2.0
#
# Experimental 64-bit target for the CAT S22 Flip on kernel 4.19 with an own
# arm64 vendor. The vendor side comes from the Mi-Thorium msm8937 common tree
# (device/xiaomi/mithorium-common, its 4.19 blobs and Qualcomm HALs), which
# is put into the source tree on the build host only (not part of this repo,
# see docs). Everything S22-specific is set here, after the common tree.
#

DEVICE_PATH := device/cat/s22a64

TARGET_KERNEL_VERSION := 4.19
TARGET_BOARD_PLATFORM := msm8937

# Partitions in super: system (with product and system_ext) and vendor
# (with odm), both EROFS, as the 32-bit ROM keeps only system and vendor.
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
TARGET_COPY_OUT_VENDOR := vendor

# S22 key backends (device.mk): the common tree leaves
# out its own keymaster 3.0 and gatekeeper manifest entries. Set before the
# include, which reads them.
TARGET_USES_DEVICE_SPECIFIC_KEYMASTER := true
TARGET_USES_DEVICE_SPECIFIC_GATEKEEPER := true

# Common tree: arm64 + arm, Qualcomm HALs, SELinux, Wi-Fi, audio flags
include device/xiaomi/mithorium-common/BoardConfigCommon.mk

# A17 legacy hardware contract: V30 shipped at device FCM 4; the 4.19 kernel
# uses Android 12 / kernel FCM 6 requirements. Replace only the donor level
# fragment; retain all HAL declarations from the common manifest and services.
ifeq ($(PLATFORM_VERSION),17)
DEVICE_MANIFEST_FILE := $(filter-out device/xiaomi/mithorium-common/manifest_k4.19.xml,$(DEVICE_MANIFEST_FILE))
DEVICE_MANIFEST_FILE += device/cat/s22a64/vintf/manifest.xml
endif

# A17 also has the standard Qualcomm WLAN Make configuration. The common
# tree selects hardware/qcom-caf/wlan; avoid installing its configuration twice.
TARGET_USES_HARDWARE_QCOM_WLAN := false

TARGET_BOOTLOADER_BOARD_NAME := QM215
TARGET_NO_BOOTLOADER := true

# Kernel 4.19 (Arleckin75/cat-s22-flip-kernel, branch main): Image.gz with
# the base DTB appended, as the CAT bootloader starts an arm64 Image.gz only
# with an appended DTB; the same DTB also goes into the v2 header section.
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/Image.gz-dtb
BOARD_INCLUDE_DTB_IN_BOOTIMG := true
BOARD_PREBUILT_DTBIMAGE_DIR := $(DEVICE_PATH)/prebuilt/dtb
BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/prebuilt/dtbo.img
BOARD_INCLUDE_RECOVERY_DTBO := true

# Header and load addresses of the stock V30 boot image
BOARD_BOOT_HEADER_VERSION := 2
BOARD_KERNEL_BASE := 0x80000000
BOARD_KERNEL_PAGESIZE := 2048
BOARD_MKBOOTIMG_ARGS := \
    --header_version $(BOARD_BOOT_HEADER_VERSION) \
    --kernel_offset 0x00008000 \
    --ramdisk_offset 0x01000000 \
    --tags_offset 0x00000100 \
    --dtb_offset 0x01f00000

# Stock V30 command line, plus: the boot device for first-stage init, the
# USB controller (the bootloader passes none; the common tree's recovery and
# USB scripts read it), kmsg writes from userspace, a fatal init error goes to
# recovery (where adb can read the log) instead of the bootloader, and
# normal SELinux enforcement with the A17 S22 policy.
# No androidboot.usbconfigfs=true: init.qcom.usb.rc would then configure the
# gadget next to the USB gadget HAL, and switching to MTP or PTP fails.
# Recovery sets sys.usb.configfs itself.
BOARD_KERNEL_CMDLINE := \
    console=ttyMSM0,115200,n8 androidboot.console=ttyMSM0 \
    androidboot.hardware=qcom androidboot.memcg=true user_debug=30 \
    msm_rtb.filter=0x237 ehci-hcd.park=3 \
    androidboot.bootdevice=7824900.sdhci \
    androidboot.boot_devices=soc/7824900.sdhci \
    androidboot.usbcontroller=msm_hsusb \
    lpm_levels.sleep_disabled=1 vmalloc=300M \
    cgroup.memory=nokmem,nosocket \
    loop.max_part=7 printk.devkmsg=on \
    androidboot.init_fatal_reboot_target=recovery

# Partitions (sizes read from the bootloader: fastboot getvar partition-size)
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 67108864
BOARD_DTBOIMG_PARTITION_SIZE := 8388608
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_CACHEIMAGE_PARTITION_SIZE := 268435456
BOARD_USES_METADATA_PARTITION := true

# Dynamic partitions: the stock super partition (0xa0000000)
BOARD_SUPER_PARTITION_SIZE := 2684354560
BOARD_SUPER_PARTITION_GROUPS := cat_dynpart
BOARD_CAT_DYNPART_SIZE := 2680160256
BOARD_CAT_DYNPART_PARTITION_LIST := system vendor

# No verified boot: the ROM flashes a disabled vbmeta
BOARD_AVB_ENABLE := false

# Recovery: non-A/B, own partition, full image (no patch from boot)
BOARD_USES_FULL_RECOVERY_IMAGE := true
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888

# Display: 480x640 inner panel (the ROM uses 170)
TARGET_SCREEN_DENSITY := 170

# The Mi-Thorium hwcomposer names the extra built-in displays
# (HWC_DISPLAY_BUILTIN_2..4) that only LineageOS' hardware/libhardware
# defines; with this flag it treats only the primary display as built-in in
# its DisplayConfig IsBuiltInDisplay(), its only use.
TARGET_EXCLUDES_MULTI_DISPLAY := true

# Legacy ION headers for the display and media HALs (see the file)
LIBION_HEADER_PATH_WRAPPER := vendor/cat/lineage-compat/libion_path.mk

# The backend radio config service of qcrild, for the radio config wrapper
# (device.mk); the common framework matrix already lists it as optional.
DEVICE_MANIFEST_FILE += device/cat/s22a64/radio/manifest.xml

# The 32-bit HIDL camera provider (device.mk)
DEVICE_MANIFEST_FILE += device/cat/s22a64/camera/manifest.xml

# The flag hides missing PRODUCT_PACKAGES: check them after each build (comm
# of product_packages.txt and all_modules.txt).
BUILD_BROKEN_MISSING_REQUIRED_MODULES := true

# The common tree adds the LineageOS policy (device/lineage/sepolicy), which
# builds on LineageOS' system/sepolicy; what it needs from there and this
# AOSP tree lacks is in vendor/cat/lineage-compat/sepolicy.
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += vendor/cat/lineage-compat/sepolicy/private

# Domains of the S22 services (cat-s22a64.rc): the cover service.
SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS += device/cat/s22a64/sepolicy-a17/public
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += device/cat/s22a64/sepolicy-a17/private
BOARD_VENDOR_SEPOLICY_DIRS += device/cat/s22a64/sepolicy-a17/vendor

# The A17 port must pass the platform neverallow checks.
SELINUX_IGNORE_NEVERALLOWS := false
