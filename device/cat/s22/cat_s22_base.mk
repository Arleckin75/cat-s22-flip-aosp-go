# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
#
# Product base for the CAT S22 Flip, in place of TrebleDroid's generic
# device/phh/treble/base.mk (which serves hundreds of phones). It keeps only
# what this phone uses. Items still taken from device/phh/treble are marked
# "TrebleDroid:"; they are to be replaced or kept with their own license
# headers (AOSP/LineageOS code under Apache-2.0).

# --- AOSP products -----------------------------------------------------------
$(call inherit-product, $(SRC_TARGET_DIR)/product/aosp_base_telephony.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/window_extensions.mk)
# GSI release settings (skip_mount.cfg, VNDK, GSI overlays).
include build/make/target/product/gsi_release.mk
PRODUCT_EXTRA_VNDK_VERSIONS += 28 29

# --- Hardware features (AOSP permission files) ----------------------------
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.telephony.gsm.xml:system/etc/permissions/android.hardware.telephony.gsm.xml \
    frameworks/native/data/etc/android.hardware.telephony.ims.xml:system/etc/permissions/android.hardware.telephony.ims.xml \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:system/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:system/etc/permissions/android.hardware.bluetooth_le.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:system/etc/permissions/android.hardware.usb.host.xml \
    frameworks/native/data/etc/android.software.secure_lock_screen.xml:system/etc/permissions/android.software.secure_lock_screen.xml

# --- Audio (AOSP configs) ---------------------------------------------------
PRODUCT_COPY_FILES += \
    frameworks/av/services/audiopolicy/config/usb_audio_policy_configuration.xml:system/etc/usb_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/a2dp_audio_policy_configuration_7_0.xml:system/etc/a2dp_audio_policy_configuration_7_0.xml \
    frameworks/av/services/audiopolicy/config/a2dp_audio_policy_configuration.xml:system/etc/a2dp_audio_policy_configuration.xml

# --- Apps and tools (AOSP) --------------------------------------------------
PRODUCT_PACKAGES += \
    Stk \
    Iwlan \
    QualifiedNetworksService \
    bootctl \
    vintf \
    NavigationBarMode2ButtonOverlay
ifneq (,$(wildcard external/exfat))
PRODUCT_PACKAGES += mkfs.exfat fsck.exfat
endif

# --- Properties -------------------------------------------------------------
PRODUCT_SYSTEM_DEFAULT_PROPERTIES += \
    ro.build.version.sdk=$(PLATFORM_SDK_VERSION) \
    ro.build.version.codename=$(PLATFORM_VERSION_CODENAME) \
    ro.build.version.all_codenames=$(PLATFORM_VERSION_ALL_CODENAMES) \
    ro.build.version.release=$(PLATFORM_VERSION) \
    ro.build.version.security_patch=$(PLATFORM_SECURITY_PATCH) \
    ro.logd.auditd=true \
    ro.logd.kernel=true \
    persist.sys.usb.config=adb \
    ro.cust.cdrom=/dev/null \
    debug.fdsan=warn_once \
    persist.sys.fflag.override.settings_provider_model=false \
    ro.setupwizard.mode=OPTIONAL
PRODUCT_PRODUCT_PROPERTIES += \
    ro.setupwizard.mode=OPTIONAL \
    persist.settings.large_screen_opt.enabled=true

# --- Still from TrebleDroid (device/phh/treble) ----------------------------
# TrebleDroid: SELinux rules and resource overlays.
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += device/phh/treble/sepolicy
PRODUCT_PACKAGE_OVERLAYS += device/phh/treble/overlay
SELINUX_IGNORE_NEVERALLOWS := true
# TrebleDroid (AOSP code, Apache-2.0 headers): system-side Bluetooth audio
# HAL ("sysbta"), used for A2DP on this phone.
PRODUCT_PACKAGES += \
    audio.sysbta.default \
    android.hardware.bluetooth.audio-service-system
PRODUCT_COPY_FILES += \
    device/phh/treble/bluetooth/audio/config/sysbta_audio_policy_configuration.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/sysbta_audio_policy_configuration.xml \
    device/phh/treble/bluetooth/audio/config/sysbta_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/sysbta_audio_policy_configuration_7_0.xml
# TrebleDroid: VNDK detection, vendor property glue (vndk.rc) and the
# property handler it calls.
PRODUCT_COPY_FILES += \
    device/phh/treble/vndk-detect:system/bin/vndk-detect \
    device/phh/treble/vndk.rc:system/etc/init/vndk.rc \
    device/phh/treble/phh-prop-handler.sh:system/bin/phh-prop-handler.sh
# TrebleDroid: offline charging screen.
PRODUCT_COPY_FILES += device/phh/treble/charger.rc:system/etc/init/charger.rc
PRODUCT_PACKAGES += product_charger_res_images
# TrebleDroid: boot class path for old vendor init.
PRODUCT_PACKAGES += treble-environ-rc
# TrebleDroid: audio volume curves the patched audio policy falls back to.
PRODUCT_COPY_FILES += device/phh/treble/files/fake_audio_policy_volume.xml:system/etc/fake_audio_policy_volume.xml
# TrebleDroid: adbd init script.
PRODUCT_COPY_FILES += device/phh/treble/files/adbd.rc:system/etc/init/adbd.rc
# TrebleDroid: Qualcomm telephony "ATEL ready" signal to qcril.
PRODUCT_PACKAGES += qcom-atel-ready
# TrebleDroid (QcRilAm, step D): in-call audio app and the HIDL Java
# interfaces it uses, declared in interfaces.xml.
PRODUCT_PACKAGES += \
    QcRilAm \
    android.hidl.manager-V1.0-java \
    vendor.qti.hardware.radio.am-V1.0-java \
    vendor.qti.qcril.am-V1.0-java
PRODUCT_COPY_FILES += device/phh/treble/interfaces.xml:system/etc/permissions/interfaces.xml
# TrebleDroid (LineageOS, Apache-2.0): keep the clock app's alarms in Doze.
PRODUCT_COPY_FILES += device/phh/treble/files/com.android.deskclock_whitelist.xml:system/etc/sysconfig/com.android.deskclock_whitelist.xml
# TrebleDroid: android.software.controls feature.
PRODUCT_COPY_FILES += device/phh/treble/files/android.software.controls.xml:system/etc/permissions/android.software.controls.xml
