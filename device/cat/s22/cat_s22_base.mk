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

# --- System Bluetooth audio (AOSP sources, own build and service) -----------
PRODUCT_PACKAGES += \
    cat_s22_audio_sysbta \
    cat_s22_bluetooth_audio_service
PRODUCT_COPY_FILES += \
    device/cat/s22/bluetooth/sysbta_audio_policy_configuration.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/sysbta_audio_policy_configuration.xml \
    device/cat/s22/bluetooth/sysbta_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/sysbta_audio_policy_configuration_7_0.xml

# Device SELinux policy is included by adaptation.mk. Keep the existing
# development-build setting; enforcing neverallow checks is a separate task.
SELINUX_IGNORE_NEVERALLOWS := true
# Offline charging: AOSP executable/images, own init and animation description.
PRODUCT_PACKAGES += charger charger_res_images
PRODUCT_COPY_FILES += \
    device/cat/s22/charger/charger.rc:system/etc/init/charger.rc \
    device/cat/s22/charger/animation.txt:$(TARGET_COPY_OUT_PRODUCT)/etc/res/values/charger/animation.txt \
    system/core/healthd/images/battery_scale.png:$(TARGET_COPY_OUT_PRODUCT)/etc/res/images/cat_s22_charger/battery_scale.png \
    system/core/healthd/images/battery_fail.png:$(TARGET_COPY_OUT_PRODUCT)/etc/res/images/cat_s22_charger/battery_fail.png \
    device/cat/s22/charger/percent_font.png:$(TARGET_COPY_OUT_PRODUCT)/etc/res/images/cat_s22_charger/percent_font.png \
    device/cat/s22/charger/NOTICE:$(TARGET_COPY_OUT_PRODUCT)/etc/res/images/cat_s22_charger/NOTICE
# Own 480x640 boot and shutdown animations (bootanimation/make_bootanimation.py),
# zipped at build time from the frames (Android.bp). AOSP's built-in "android"
# logo is 512 px wide, wider than this 480 px panel.
PRODUCT_PACKAGES += cat_s22_bootanimation cat_s22_shutdownanimation
PRODUCT_COPY_FILES += \
    device/cat/s22/bootanimation/NOTICE:$(TARGET_COPY_OUT_PRODUCT)/media/NOTICE.bootanimation
# Volume curves the patched audio policy falls back to.
PRODUCT_COPY_FILES += device/cat/s22/fake_audio_policy_volume.xml:system/etc/fake_audio_policy_volume.xml
# Qualcomm telephony "ATEL ready" signal to qcril (own, atel_ready.cpp).
PRODUCT_PACKAGES += cat_s22_atel_ready
# TrebleDroid (QcRilAm, step D): in-call audio app and the HIDL Java
# interfaces it uses, declared in interfaces.xml.
PRODUCT_PACKAGES += \
    QcRilAm \
    android.hidl.manager-V1.0-java \
    vendor.qti.hardware.radio.am-V1.0-java \
    vendor.qti.qcril.am-V1.0-java
PRODUCT_COPY_FILES += device/cat/s22/cat-s22-hidl-libraries.xml:system/etc/permissions/cat-s22-hidl-libraries.xml
# TrebleDroid (LineageOS, Apache-2.0): keep the clock app's alarms in Doze.
PRODUCT_COPY_FILES += device/phh/treble/files/com.android.deskclock_whitelist.xml:system/etc/sysconfig/com.android.deskclock_whitelist.xml
# Device controls feature (AOSP file).
PRODUCT_COPY_FILES += frameworks/native/data/etc/android.software.controls.xml:system/etc/permissions/android.software.controls.xml
