#
# Copyright (C) 2017-2022 The LineageOS Project
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
#
# SPDX-License-Identifier: Apache-2.0
#
# Product packages of the s22a64 vendor: Mi-Thorium's mithorium.mk
# (device/xiaomi/mithorium-common, LineageOS lineage-23.0 tree) adapted to the
# plain AOSP 16 tree. mithorium.mk expects a whole LineageOS tree; what it
# lists from LineageOS-only repositories and what the S22 does not need is
# left out here, each with a note "Not in AOSP:" or "S22:". Paths of its
# configuration files still point into the common tree.

LOCAL_PATH := device/xiaomi/mithorium-common

TARGET_USES_XIAOMI_MITHORIUM_COMMON_TREE := true

# Userspace Reboot
$(call inherit-product, $(SRC_TARGET_DIR)/product/userspace_reboot.mk)

# Add common definitions for Qualcomm
$(call inherit-product, hardware/qcom-caf/common/common.mk)

# S22: no LineageOS bootanimation in AOSP; the S22's own one is at the end.

# DebugFS
ifeq ($(TARGET_KERNEL_VERSION),4.19)
PRODUCT_SET_DEBUGFS_RESTRICTIONS ?= true
endif

# Kernel
TARGET_KERNEL_VERSION ?= 4.9

# Platform
TARGET_BOARD_PLATFORM ?= msm8937

ifeq ($(TARGET_BOARD_PLATFORM),msm8937)
PRODUCT_VENDOR_PROPERTIES += \
    vendor.usb.controller=msm_hsusb
else ifeq ($(TARGET_BOARD_PLATFORM),msm8953)
MITHORIUM_PRODUCT_PACKAGES += \
    vendor_lib_hw_sound_trigger.primary.msm8953.so_symlink

PRODUCT_VENDOR_PROPERTIES += \
    ro.hardware.activity_recognition=msm8937 \
    ro.hardware.sound_trigger=msm8937 \
    vendor.opengles.version=196610 \
    vendor.usb.controller=7000000.dwc3
endif

# UFFD GC
ifeq ($(TARGET_KERNEL_VERSION),4.19)
PRODUCT_ENABLE_UFFD_GC := true
else
OVERRIDE_ENABLE_UFFD_GC := false
endif

# Permissions
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.audio.low_latency.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.audio.low_latency.xml \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth_le.xml \
    frameworks/native/data/etc/android.hardware.camera.flash-autofocus.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.flash-autofocus.xml \
    frameworks/native/data/etc/android.hardware.camera.front.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.front.xml \
    frameworks/native/data/etc/android.hardware.camera.full.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.full.xml \
    frameworks/native/data/etc/android.hardware.camera.raw.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.raw.xml \
    frameworks/native/data/etc/android.hardware.location.gps.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.location.gps.xml \
    frameworks/native/data/etc/android.hardware.opengles.aep.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.opengles.aep.xml \
    frameworks/native/data/etc/android.hardware.sensor.accelerometer.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.accelerometer.xml \
    frameworks/native/data/etc/android.hardware.sensor.barometer.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.barometer.xml \
    frameworks/native/data/etc/android.hardware.sensor.light.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.light.xml \
    frameworks/native/data/etc/android.hardware.sensor.proximity.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.proximity.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepcounter.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepcounter.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepdetector.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepdetector.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.jazzhand.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.jazzhand.xml \
    frameworks/native/data/etc/android.hardware.usb.accessory.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.accessory.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.host.xml \
    frameworks/native/data/etc/android.hardware.vulkan.compute-0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.compute-0.xml \
    frameworks/native/data/etc/android.hardware.vulkan.level-0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.level-0.xml \
    frameworks/native/data/etc/android.hardware.vulkan.version-1_1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.version-1_1.xml \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/android.hardware.wifi.direct.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.direct.xml \
    frameworks/native/data/etc/android.hardware.wifi.passpoint.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.passpoint.xml \
    frameworks/native/data/etc/android.software.ipsec_tunnels.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.ipsec_tunnels.xml \
    frameworks/native/data/etc/android.software.ipsec_tunnel_migration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.ipsec_tunnel_migration.xml \
    frameworks/native/data/etc/android.software.midi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.midi.xml \
    frameworks/native/data/etc/android.software.print.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.print.xml

ifneq ($(TARGET_USES_Q_DISPLAY_STACK),true)
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.opengles.deqp.level-2020-03-01.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.opengles.deqp.level.xml \
    frameworks/native/data/etc/android.software.vulkan.deqp.level-2020-03-01.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.vulkan.deqp.level.xml
endif

ifneq ($(TARGET_HAS_NO_CONSUMERIR),true)
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.consumerir.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.consumerir.xml
endif

ifeq ($(TARGET_HAS_NO_RADIO),true)
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/handheld_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/handheld_core_hardware.xml
else
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.telephony.cdma.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.telephony.cdma.xml \
    frameworks/native/data/etc/android.hardware.telephony.gsm.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.telephony.gsm.xml \
    frameworks/native/data/etc/android.hardware.telephony.ims.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.telephony.ims.xml
endif

ifeq ($(TARGET_IS_TABLET),true)
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.freeform_window_management.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.freeform_window_management.xml \
    frameworks/native/data/etc/android.software.picture_in_picture.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.picture_in_picture.xml
endif

# Audio
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.audio@7.0-impl \
    android.hardware.audio.effect@7.0-impl \
    android.hardware.audio.service \
    android.hardware.bluetooth.audio-impl

MITHORIUM_PRODUCT_PACKAGES += \
    audio.bluetooth.default \
    audio.r_submix.default \
    audio.usb.default

ifneq ($(TARGET_DISABLE_AUDIO),true)
MITHORIUM_PRODUCT_PACKAGES += \
    audio.primary.$(TARGET_BOARD_PLATFORM)

MITHORIUM_PRODUCT_PACKAGES += \
    libaudiopreprocessing \
    libaudioroute \
    libaacwrapper \
    libaudio-resampler \
    libqcomvisualizer \
    libqcomvoiceprocessing \
    libqcompostprocbundle \
    libvolumelistener \
    libtinycompress

MITHORIUM_PRODUCT_PACKAGES += \
    liba2dpoffload \
    libbatterylistener \
    libcirrusspkrprot \
    libcomprcapture \
    libexthwplugin \
    libhdmiedid \
    libhfp \
    libsndmonitor \
    libspkrprot
endif

# Audio configuration
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,$(LOCAL_PATH)/audio/,$(TARGET_COPY_OUT_VENDOR)/etc) \
    frameworks/av/services/audiopolicy/config/a2dp_in_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/a2dp_in_audio_policy_configuration_7_0.xml \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    frameworks/av/services/audiopolicy/config/bluetooth_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/bluetooth_audio_policy_configuration_7_0.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    frameworks/av/services/audiopolicy/config/r_submix_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/r_submix_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/usb_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/usb_audio_policy_configuration.xml

# S22: mixer_paths.xml and audio_platform_info_intcodec.xml are our own, in
# device/cat/s22a64/audio (made from the BSD-licensed Mi-Thorium ulysse files by
# scripts/s22a64/s22a64_gen_audio.py). No ACDB calibration: the HAL plays
# without it. Only the aw881xx speaker amplifier profile is still CAT's, from
# the builder's own stock V30 vendor (scripts/s22a64/s22a64_install_stock_audio.sh;
# not in the repository): the kernel driver does not start the amplifier
# without it.
S22A64_STOCK_AUDIO := device/cat/s22a64/audio-stock
PRODUCT_COPY_FILES += \
    device/cat/s22a64/audio/mixer_paths.xml:$(TARGET_COPY_OUT_VENDOR)/etc/mixer_paths.xml \
    device/cat/s22a64/audio/audio_platform_info_intcodec.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_platform_info_intcodec.xml \
    $(S22A64_STOCK_AUDIO)/firmware/aw881xx_acf.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aw881xx_acf.bin

# S22 camera: AOSP's 32-bit HIDL camera provider (camera/manifest.xml) with
# the stock V30 camera HAL, mm-camera stack and the S22's sensor libraries and
# tuning (gc5035 rear, gc02m2 front). These are CAT's and Qualcomm's files,
# copied from the builder's own V30 vendor by
# scripts/s22a64/s22a64_install_stock_camera.sh; not in the repository.
# Without them there is no camera (the common tree's Lineage provider is not
# used here).
PRODUCT_PACKAGES += \
    android.hardware.camera.provider@2.4-service \
    android.hardware.camera.provider@2.4-impl:32
-include device/cat/s22a64/camera-stock/camera-stock.mk

# Bluetooth
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.bluetooth@1.0.vendor \
    vendor.qti.hardware.btconfigstore@1.0.vendor \
    vendor.qti.hardware.btconfigstore@2.0.vendor

MITHORIUM_PRODUCT_PACKAGES += \
    vendor.qti.hardware.bluetooth_audio@2.1.vendor

ifeq ($(TARGET_IS_TABLET),true)
# Set the Bluetooth Class of Device
# Service Field: 0x5A -> 90
#    Bit 17: Networking
#    Bit 19: Capturing
#    Bit 20: Object Transfer
#    Bit 22: Telephony
# MAJOR_CLASS: 0x01 -> 1 (Computer)
# MINOR_CLASS: 0x10 -> 16 (Handheld PC/PDA clamshell)
PRODUCT_VENDOR_PROPERTIES += \
    bluetooth.device.class_of_device=90,1,16
else
# Set the Bluetooth Class of Device
# Service Field: 0x5A -> 90
#    Bit 17: Networking
#    Bit 19: Capturing
#    Bit 20: Object Transfer
#    Bit 22: Telephony
# MAJOR_CLASS: 0x02 -> 2 (Phone)
# MINOR_CLASS: 0x0C -> 12 (Smart Phone)
PRODUCT_VENDOR_PROPERTIES += \
    bluetooth.device.class_of_device=90,2,12
endif

# Camera
# Not in AOSP: android.hardware.camera.provider-service_32.lineage
# (LineageOS hardware/interfaces); the camera comes in a later stage.
MITHORIUM_PRODUCT_PACKAGES += \
    android.frameworks.sensorservice@1.0.vendor

MITHORIUM_PRODUCT_PACKAGES += \
    vendor.qti.hardware.camera.device@1.0.vendor

# Not in AOSP: libstdc++_vendor; only the Xiaomi face beautify camera
# libraries (libts_*_hal) need it.

# Charger
MITHORIUM_PRODUCT_PACKAGES += \
    charger_led \
    charger_led_recovery

# Configstore
ifeq ($(TARGET_KERNEL_VERSION),4.19)
MITHORIUM_PRODUCT_PACKAGES += \
    disable_configstore
endif

# S22: disable_configstore is not installable, so its overrides do not reach
# make; this module removes the crash-looping ConfigStore service instead
# (Android.mk).
PRODUCT_PACKAGES += s22a64_no_configstore

# Consumer IR
ifneq ($(TARGET_HAS_NO_CONSUMERIR),true)
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.ir-service.example
endif

# S22: no XiaomiParts (Xiaomi device settings)

# Display
ifeq ($(TARGET_USES_Q_DISPLAY_STACK),true)
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.graphics.allocator@2.0-impl \
    android.hardware.graphics.allocator@2.0-service \
    android.hardware.graphics.mapper@2.0-impl-2.1
PRODUCT_VENDOR_PROPERTIES += \
    ro.hardware.vulkan=$(TARGET_BOARD_PLATFORM)
else
MITHORIUM_PRODUCT_PACKAGES += \
    vendor.qti.hardware.display.allocator-service \
    vendor.qti.hardware.display.mapper@2.0.vendor \
    vendor.qti.hardware.display.mapper@3.0.vendor \
    vendor.qti.hardware.display.mapper@4.0.vendor \
    vendor.qti.hardware.display.mapperextensions@1.1.vendor \
    android.hardware.graphics.mapper@3.0-impl-qti-display \
    android.hardware.graphics.mapper@4.0-impl-qti-display \
    libgralloc.qti
PRODUCT_VENDOR_PROPERTIES += \
    ro.hardware.vulkan=adreno
endif

MITHORIUM_PRODUCT_PACKAGES += \
    gralloc.$(TARGET_BOARD_PLATFORM)

MITHORIUM_PRODUCT_PACKAGES += \
    android.frameworks.displayservice@1.0.vendor

MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.graphics.composer@2.1-service \
    hwcomposer.$(TARGET_BOARD_PLATFORM)

MITHORIUM_PRODUCT_PACKAGES += \
    vendor.qti.hardware.memtrack-service

# Not in AOSP: libtinyxml (AOSP 16 has only tinyxml2); no vendor file
# needs it.
MITHORIUM_PRODUCT_PACKAGES += \
    libdisplayconfig \
    libqdMetaData \
    vendor.display.config@1.11.vendor \
    vendor.display.config@2.0.vendor

MITHORIUM_PRODUCT_PACKAGES += \
    libEGL_adreno_libEGL_adreno_symlink32 \
    libGLESv2_adreno_libGLESv2_adreno_symlink32 \
    libq3dtools_adreno_libq3dtools_adreno_symlink32 \
    libEGL_adreno_libEGL_adreno_symlink64 \
    libGLESv2_adreno_libGLESv2_adreno_symlink64 \
    libq3dtools_adreno_libq3dtools_adreno_symlink64

# DRM
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.drm-service.clearkey \
    android.hardware.drm@1.4.vendor

# Dumpstate
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.dumpstate-service.mithorium

# Fastbootd
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.fastboot-service.xiaomi_mithorium_recovery \
    fastbootd

# Not in AOSP: FMRadio, libfmjni (LineageOS packages/apps/FMRadio)

# Gatekeeper HAL
ifneq ($(TARGET_USES_DEVICE_SPECIFIC_GATEKEEPER),true)
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.gatekeeper@1.0-impl \
    android.hardware.gatekeeper@1.0-service \
    android.hardware.gatekeeper@1.0.vendor
endif

# GPS / Location
include $(LOCAL_PATH)/gps/gps_vendor_product.mk

MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.gnss@2.1.vendor

# Health
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.health-service.qti \
    android.hardware.health-service.qti_recovery \
    charger_res_images_vendor

# HIDL (android.hidl.base@1.0 and android.hidl.manager@1.0 are part of
# libhidlbase in AOSP 16; there are no such modules)
MITHORIUM_PRODUCT_PACKAGES += \
    libhidltransport \
    libhidltransport.vendor \
    libhwbinder \
    libhwbinder.vendor

# IMS
ifneq ($(TARGET_HAS_NO_RADIO),true)
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.camera.device@3.3 \
    android.hardware.camera.device@3.4 \
    android.hardware.camera.device@3.5 \
    android.hardware.camera.provider@2.4 \
    android.hardware.camera.provider@2.5 \
    android.hardware.camera.provider@2.6 \
    libshim_imscamera \
    vendor.qti.hardware.camera.device@1.0
endif

# Input
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,$(LOCAL_PATH)/keylayout/,$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/)

# IPACM (the modules are in the data-ipa-cfg-mgr Soong namespace)
ifneq ($(TARGET_HAS_NO_RADIO),true)
MITHORIUM_PRODUCT_PACKAGES += \
    ipacm \
    IPACM_cfg.xml
PRODUCT_SOONG_NAMESPACES += vendor/qcom/opensource/data-ipa-cfg-mgr
endif

# A17 must enforce the actual kernel requirements during OTA generation.
ifeq ($(PLATFORM_VERSION),17)
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := true
PRODUCT_PACKAGES += cat_s22a64_framework_matrix_4 cat_s22a64_framework_matrix_6
else
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false
endif

# Keymaster HAL
ifneq ($(TARGET_USES_DEVICE_SPECIFIC_KEYMASTER),true)
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.keymaster@3.0-impl \
    android.hardware.keymaster@3.0-service \
    android.hardware.keymaster@3.0.vendor
endif

# S22 default: KeyMint and Gatekeeper are the AOSP software implementations
# (hardware/interfaces, Apache-2.0): keys are kept by Android itself, not by
# the trusted OS. TARGET_USES_DEVICE_SPECIFIC_KEYMASTER and _GATEKEEPER
# (aosp_cat_s22a64.mk) leave out the keymaster 3.0 and gatekeeper above. The
# Mi8937 gatekeeper.msm8937 / keystore.msm8937 modules do not work with the
# S22 trusted OS (the keystore one rebooted the phone before adbd, the
# gatekeeper one failed with "Loading keymaster app failed"), and the stock
# V30 HALs that do are CAT files.
ifeq ($(CAT_S22_HARDWARE_KEYS),true)
ifneq ($(PLATFORM_VERSION),17)
$(error The experimental hardware-key product is supported only in the A17 tree)
endif
# Explicit separate product only. The import contains private, pinned V30
# ARM32 HALs; A17 keystore2 supplies the AOSP Keymaster compatibility layer.
# Never enable this on existing software-backed /data without a migration plan.
$(call inherit-product, device/cat/s22a64/keymaster-stock/keymaster-stock.mk)
else
PRODUCT_PACKAGES += \
    android.hardware.security.keymint-service \
    com.android.hardware.gatekeeper.nonsecure
endif

# S22: the Adreno 308 microcode, from Mi-Thorium's per-device blobs
# (proprietary_vendor_xiaomi_Mi8937, put into vendor/xiaomi/Mi8937 on the
# build host only); the same files as in the stock V30 vendor.
PRODUCT_COPY_FILES += \
    vendor/xiaomi/Mi8937/proprietary/vendor/firmware/a300_pfp.fw:$(TARGET_COPY_OUT_VENDOR)/firmware/a300_pfp.fw \
    vendor/xiaomi/Mi8937/proprietary/vendor/firmware/a300_pm4.fw:$(TARGET_COPY_OUT_VENDOR)/firmware/a300_pm4.fw

# Lights
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.lights-service.xiaomi_mithorium

# Media
ifeq ($(TARGET_BOARD_PLATFORM),msm8953)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/media/msm8953/media_profiles_8953.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/media_profiles.xml \
    $(LOCAL_PATH)/media/msm8953/media_profiles_8953.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_profiles_vendor.xml \
    $(LOCAL_PATH)/media/msm8953/media_codecs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs.xml \
    $(LOCAL_PATH)/media/msm8953/media_codecs_vendor.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_vendor.xml \
    $(LOCAL_PATH)/media/msm8953/media_codecs_8953.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_8953.xml \
    $(LOCAL_PATH)/media/msm8953/media_codecs_performance_8953.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance.xml \
    $(LOCAL_PATH)/media/msm8953/media_codecs_performance_8953.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance_8953.xml \
    $(LOCAL_PATH)/media/msm8953/media_profiles_8953_v1.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/media_profiles_8953_v1.xml \
    $(LOCAL_PATH)/media/msm8953/media_profiles_8953_v1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_profiles_8953_v1.xml \
    $(LOCAL_PATH)/media/msm8953/media_codecs_8953_v1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_vendor_v1.xml \
    $(LOCAL_PATH)/media/msm8953/media_codecs_performance_8953_v1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance_v1.xml
else
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/media/msm8937/media_profiles_8937.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/media_profiles.xml \
    $(LOCAL_PATH)/media/msm8937/media_profiles_8937.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_profiles_vendor.xml \
    $(LOCAL_PATH)/media/msm8937/media_profiles_8956.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/media_profiles_8956.xml \
    $(LOCAL_PATH)/media/msm8937/media_profiles_8956.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_profiles_8956.xml \
    $(LOCAL_PATH)/media/msm8937/media_codecs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs.xml \
    $(LOCAL_PATH)/media/msm8937/media_codecs_vendor.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_vendor.xml \
    $(LOCAL_PATH)/media/msm8937/media_codecs_8937_v1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_8937_v1.xml \
    $(LOCAL_PATH)/media/msm8937/media_codecs_8956.xml::$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_8956.xml \
    $(LOCAL_PATH)/media/msm8937/media_codecs_performance_8937.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance.xml \
    $(LOCAL_PATH)/media/msm8937/media_codecs_performance_8937.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance_vendor.xml
endif

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/media/media_profiles.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_profiles.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_c2.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_c2.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_c2_audio.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_c2_audio.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_c2_video.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_c2_video.xml

MITHORIUM_PRODUCT_PACKAGES += libavservices_minijail.vendor

# MSM IRQ Balancer
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/msm_irqbalance.conf:$(TARGET_COPY_OUT_VENDOR)/etc/msm_irqbalance.conf \
    $(LOCAL_PATH)/configs/msm_irqbalance_little_big.conf:$(TARGET_COPY_OUT_VENDOR)/etc/msm_irqbalance_little_big.conf

# OMX
MITHORIUM_PRODUCT_PACKAGES += \
    libc2dcolorconvert \
    libmm-omxcore \
    libOmxAacEnc \
    libOmxAmrEnc \
    libOmxCore \
    libOmxEvrcEnc \
    libOmxG711Enc \
    libOmxQcelp13Enc \
    libOmxVdec \
    libOmxVenc \
    libstagefrighthw

# Network
ifneq ($(TARGET_HAS_NO_RADIO),true)
MITHORIUM_PRODUCT_PACKAGES += \
    android.system.net.netd@1.1.vendor
endif

# Overlays
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay-lineage
ifeq ($(TARGET_HAS_NO_RADIO),true)
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay-noradio
else
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay-radio
endif
ifeq ($(TARGET_IS_TABLET),true)
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay-tablet
endif

PRODUCT_ENFORCE_RRO_TARGETS := *
PRODUCT_ENFORCE_RRO_EXCLUDED_OVERLAYS += $(LOCAL_PATH)/overlay-radio/packages/apps/CarrierConfig

ifeq ($(TARGET_KERNEL_VERSION),4.19)
MITHORIUM_PRODUCT_PACKAGES += \
    NcmTetheringOverlay
endif

# Perf
MITHORIUM_PRODUCT_PACKAGES += \
    vendor.qti.hardware.perf@2.2 \
    vendor.qti.hardware.perf@2.2.vendor

# Power
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.power@1.2.vendor \
    android.hardware.power-service-qti

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/powerhint/system/powerhint.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/powerhint.xml \
    $(LOCAL_PATH)/configs/powerhint/vendor/powerhint.xml:$(TARGET_COPY_OUT_VENDOR)/etc/powerhint.xml
# Not in AOSP: cgroups_28.json / task_profiles_28.json (LineageOS
# system/core); the system profiles are used.

$(call soong_config_set,qtipower,interaction_boost,true)

# QMI
# No libjson in AOSP. A17's preparation script removes the pinned pdmapper
# binary's unused DT_NEEDED entry (fix_pdmapper_unused_json.py).
MITHORIUM_PRODUCT_PACKAGES += \
    libnetutils.vendor:64 \
    libsqlite.vendor:64 \
    libqti_vndfwk_detect \
    libqti_vndfwk_detect.vendor \
    libvndfwk_detect_jni.qti \
    libvndfwk_detect_jni.qti.vendor

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/sec_config:$(TARGET_COPY_OUT_VENDOR)/etc/sec_config

# Ramdisk
MITHORIUM_PRODUCT_PACKAGES += \
    init.qcom.rc \
    init.qcom.usb.rc \
    init.recovery.qcom.rc \
    init.target.rc \
    init.uclamp.rc \
    init.xiaomi.rc \
    ueventd.qcom.rc

MITHORIUM_PRODUCT_PACKAGES += \
    init.class_main.sh \
    init.dump_early_dmesg.sh \
    init.qcom.early_boot.sh \
    init.qcom.post_boot.sh \
    init.qcom.sensors.sh \
    init.qcom.sh \
    init.qcom.usb.sh \
    init.qti.qseecomd.sh

ifneq ($(MITHORIUM_BUILDING_SSI),true)
PRODUCT_PACKAGES += \
    fstab.qcom
endif

ifeq ($(TARGET_KERNEL_VERSION),4.19)
MITHORIUM_PRODUCT_PACKAGES += \
    init.qti.dcvs.sh
endif

# RIL
ifneq ($(TARGET_HAS_NO_RADIO),true)
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.radio@1.4.vendor \
    android.hardware.radio@1.5.vendor \
    android.hardware.radio.config@1.2.vendor \
    android.hardware.radio.deprecated@1.0.vendor \
    android.hardware.secure_element@1.0.vendor \
    android.hardware.secure_element@1.1.vendor \
    android.hardware.secure_element@1.2.vendor \
    librmnetctl

# The c_shim libraries come from LineageOS hardware/lineage/compat;
# libril-qc-hal-qmi needs them. With them qcrild registers
# lineage.hardware.radio.config@1.0::IRadioConfig, which the wrapper (LineageOS
# hardware/lineage/interfaces, put into the source tree on the build host
# only) serves as android.hardware.radio.config@1.1 for radio-service.compat.
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.radio-service.compat \
    android.hardware.radio.c_shim@1.0 \
    android.hardware.radio.c_shim@1.1 \
    android.hardware.radio.c_shim@1.2 \
    android.hardware.radio.config@1.1-service.wrapper

# S22: libril-qc-hal-qmi (qcrild) needs vendor.qti.hardware.radio.am@1.0 on
# vendor. packages/apps/QcRilAm defines a HAL module of that name (installed to
# system), so the build host setup drops the blob's module of the same name;
# the vendor variant of the QcRilAm HAL takes its place.
MITHORIUM_PRODUCT_PACKAGES += \
    vendor.qti.hardware.radio.am@1.0.vendor
endif

MITHORIUM_PRODUCT_PACKAGES += \
    libxml2

# Screen density
PRODUCT_AAPT_CONFIG := normal
PRODUCT_AAPT_PREF_CONFIG ?= xhdpi

# Sensors
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.sensors@1.0-impl \
    libpower.vendor:64 \
    libsensorndkbridge

ifeq ($(PLATFORM_VERSION),17)
# The V30 SSC sub-HAL and registry daemon are ARM32. The AOSP wrapper must
# use the same ABI to load them; application ABI/zygote selection is unchanged.
MITHORIUM_PRODUCT_PACKAGES += cat_s22_sensors_service cat_s22_sensor_features libpower.vendor:32
$(call inherit-product, device/cat/s22a64/sensors-stock/sensors-stock.mk)
else
MITHORIUM_PRODUCT_PACKAGES += android.hardware.sensors@1.0-service
endif

# Shims
PRODUCT_PACKAGES += \
    libcrypto-v33 \
    libprotobuf-cpp-full-3.9.1-vendorcompat

# Soong namespaces
PRODUCT_SOONG_NAMESPACES += \
    vendor/qcom/opensource/usb/etc \
    $(LOCAL_PATH)

# Subsystem state notifier
ifneq ($(TARGET_HAS_NO_RADIO),true)
MITHORIUM_PRODUCT_PACKAGES += \
    subsystem_state_notifier
endif

# S22: the CAF telephony libraries the Qualcomm IMS, QtiTelephonyService and
# qcrilmsgtunnel apps load (LineageOS vendor/codeaurora/telephony, put into
# the source tree on the build host only; module names prefixed there, as
# device/cat/s22/ims defines the same names from the stock V30 jars).
# telephony-ext (a boot jar in Mi-Thorium) is left out: none of these apps
# uses it.
ifneq ($(TARGET_HAS_NO_RADIO),true)
MITHORIUM_PRODUCT_PACKAGES += \
    s22a64_caf_ims-ext-common \
    ims_ext_common.xml \
    s22a64_caf_qti-telephony-hidl-wrapper \
    qti_telephony_hidl_wrapper.xml \
    s22a64_caf_qti-telephony-utils \
    qti_telephony_utils.xml
endif

# Thermal
ifneq ($(TARGET_DISABLE_QTI_THERMAL_HAL),true)
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.thermal@2.0-service.qti.xiaomi_mithorium
endif

# USB
MITHORIUM_PRODUCT_PACKAGES += \
    usb_compositions.conf \
    android.hardware.usb.gadget-service.qti
# The WUSB3801 exposes the legacy dual_role_usb ABI used by this real AOSP
# port HAL. The Lineage 1.3-basic service only reports fixed device/sink roles.
ifeq ($(PLATFORM_VERSION),17)
MITHORIUM_PRODUCT_PACKAGES += android.hardware.usb@1.0-service
endif

# A17: own AIDL bridge to AOSP's real qpnp LED vibrator module. The absent
# Lineage vendor.qti.hardware.vibrator.service used to leave no HAL at all.
ifeq ($(PLATFORM_VERSION),17)
MITHORIUM_PRODUCT_PACKAGES += cat_s22_vibrator_service vibrator.default
endif

# Whitelisted app
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/qti_whitelist.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/sysconfig/qti_whitelist.xml \
    $(LOCAL_PATH)/configs/privapp-permissions-google-product-hotwordenrollment.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/permissions/privapp-permissions-google-product-hotwordenrollment.xml \
    $(LOCAL_PATH)/configs/privapp-permissions-qti.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/permissions/privapp-permissions-qti.xml \
    $(LOCAL_PATH)/configs/telephony_product_privapp-permissions-qti.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/permissions/telephony_product_privapp-permissions-qti.xml \
    $(LOCAL_PATH)/configs/telephony_system-ext_privapp-permissions-qti.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/permissions/telephony_system-ext_privapp-permissions-qti.xml

# Wifi
MITHORIUM_PRODUCT_PACKAGES += \
    android.hardware.wifi-service \
    libcld80211 \
    libwifi-hal-ctrl \
    libwpa_client \
    hostapd \
    wcnss_service \
    wificond \
    WifiOverlay \
    wpa_supplicant \
    wpa_supplicant.conf

ifeq ($(TARGET_BOARD_PLATFORM),msm8953)
MITHORIUM_PRODUCT_PACKAGES += WifiOverlay_5GHz
endif

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/wifi/p2p_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/p2p_supplicant_overlay.conf \
    $(LOCAL_PATH)/wifi/wpa_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant_overlay.conf

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/wifi/WCNSS_cfg.dat:$(TARGET_COPY_OUT_VENDOR)/firmware/wlan/prima/WCNSS_cfg.dat

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/wifi/WCNSS_qcom_cfg_$(TARGET_BOARD_PLATFORM).ini:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/WCNSS_qcom_cfg.ini

$(call soong_config_set_bool,wcnss_service,uses_qcom_wcnss_qmi,true)
$(call soong_config_set,wcnss_service,wcnss_qmi_include_dir,$(LOCAL_PATH)/wifi/include)

# Build MITHORIUM_PRODUCT_PACKAGES
PRODUCT_PACKAGES += $(MITHORIUM_PRODUCT_PACKAGES)

# Inherit MiThorium AOSP stuff
$(call inherit-product, hardware/mithorium/aosp/product.mk)

# Inherit MiThorium HALs
$(call inherit-product-if-exists, hardware/mithorium/mithorium_qcom_hals.mk)

# Wifi firmware symlinks
ifneq ($(TARGET_EXCLUDE_DEFAULT_WIFI_FIRMWARE_SYMLINKS),true)
PRODUCT_PACKAGES += \
    firmware_wlan_mac.bin_symlink \
    firmware_WCNSS_qcom_cfg.ini_symlink \
    firmware_WCNSS_qcom_wlan_nv.bin_symlink \
    firmware_WCNSS_wlan_dictionary.dat_symlink
endif

# Inherit the proprietary files
ifeq ($(TARGET_KERNEL_VERSION),4.9)
$(call inherit-product, vendor/xiaomi/mithorium-common/mithorium-common-vendor.mk)
else ifeq ($(TARGET_KERNEL_VERSION),4.19)
$(call inherit-product, vendor/xiaomi/mithorium-common-4.19/mithorium-common-4.19-vendor.mk)
endif

$(call inherit-product, vendor/xiaomi/mithorium-common-graphics/mithorium-common-graphics-vendor.mk)

# Extra
EXTRA_DEVICE_BRACKET := low-end

# S22: the keypad and keypad light services, the cover screen, overlays and
# boot animation of the 32-bit ROM's device/cat/s22 (its modules are parsed
# for every product). The keypad service turns the speaker and programmable
# keys into Tab/Menu and MACRO1/MACRO2 (cat-s22a64.rc). The cover service draws on fb2 (cover/cover.c, 32-bit); CatS22Cover is its
# settings and data app (clock, missed calls and SMS, call screens) and
# sets the device defaults on first boot. The telephony, Wi-Fi and
# tethering overlays of device/cat/s22 are for the stock V30 vendor and
# its IMS app, so they are not used here.
PRODUCT_PACKAGES += \
    cat_s22_keypad \
    cat_s22_keylight \
    cat_s22_cover \
    CatS22Cover \
    CatS22CoverCards \
    CatS22FrameworkOverlay \
    CatS22SystemUIOverlay \
    cat_s22a64_bootanimation \
    cat_s22a64_shutdownanimation

PRODUCT_COPY_FILES += \
    device/cat/s22a64/cat-s22a64.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/cat-s22a64.rc \
    device/cat/s22/com.android.deskclock_whitelist.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/sysconfig/com.android.deskclock_whitelist.xml \
    device/cat/s22/default-permissions-cat-cover.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/default-permissions/default-permissions-cat-cover.xml \
    device/cat/s22/bootanimation/NOTICE:$(TARGET_COPY_OUT_PRODUCT)/media/NOTICE.bootanimation

PRODUCT_SYSTEM_PROPERTIES += \
    persist.cat.s22.keypad=1 \
    persist.cat.s22.keylight=1 \
    persist.cat.s22.outer=1

# S22: the memory settings of the 32-bit ROM's Go profile
# (device/cat/s22/go_profile.mk) for this 1.9 GB phone: low-RAM mode (fewer
# cached processes, smaller caches, no picture in picture or secondary-display
# activities), lmkd on pressure-stall information (PSI is in the 4.19
# kernel), lighter dexopt for shared and inactive code, the Go launcher and
# the removal of apps a flip phone does not use (CatS22RemovePackages). The
# Java heap stays as set in aosp_cat_s22a64.mk. The Go build flags that only
# make the image smaller (PRODUCT_MINIMIZE_JAVA_DEBUG_INFO, no debug ART) are
# left out: they would rebuild every Java module.
PRODUCT_VENDOR_PROPERTIES += \
    ro.config.low_ram=true \
    ro.lmk.use_psi=true \
    ro.lmk.critical_upgrade=true \
    ro.lmk.upgrade_pressure=40 \
    ro.lmk.downgrade_pressure=60 \
    ro.lmk.kill_heaviest_task=false

PRODUCT_PRODUCT_PROPERTIES += \
    dalvik.vm.madvise-random=true \
    pm.dexopt.downgrade_after_inactive_days=10 \
    pm.dexopt.shared=verify

PRODUCT_PACKAGES += CatS22RemovePackages

ifeq ($(PLATFORM_VERSION),17)
# Home screen and Recents. It overrides Launcher3.
PRODUCT_PACKAGES += CatS22Lawnchair
else
PRODUCT_PACKAGES += Launcher3QuickStepGo
endif

PRODUCT_COPY_FILES += \
    device/cat/s22/cat-s22-low-ram.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/permissions/cat-s22-low-ram.xml

ifeq ($(PLATFORM_VERSION),17)
# No 48dp navigation inset (hardware buttons); Recents comes from Lawnchair.
PRODUCT_PACKAGES += CatS22A64NavigationOverlay CatS22A64RecentsOverlay
endif

ifeq ($(PLATFORM_VERSION),17)
# The donor perf daemon cannot load its missing ARM64 PASR dependency and has
# no QM215 target configuration. Use the matched V30 native service/config;
# apps and zygote remain ARM64 and the donor HIDL clients stay unchanged.
$(call inherit-product, device/cat/s22a64/perf-stock/perf-stock.mk)
PRODUCT_PACKAGES += cat_s22_perf_service
# The restored VM-BMS profile/OCV mode requires its V30 FIFO consumer, both
# during Android operation and offline charging. Only the importer is public.
PRODUCT_PACKAGES += cat_s22_vm_bms
# The shade trace is CPU-bound in Compose layout/recomposition. Compile
# SystemUI fully at build time instead of waiting for runtime/JIT profiles.
PRODUCT_DEXPREOPT_SPEED_APPS += SystemUI
endif
