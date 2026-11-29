#!/system/bin/sh
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
#
# Boot-time adjustments that let the Android 16 system run on the stock V30
# vendor of the CAT S22 Flip. Replaces TrebleDroid's generic rw-system.sh and
# phh-on-boot.sh with only the steps this phone needs.
#
#   cat-s22-early.sh post-fs         from init at post-fs (before vendor HALs)
#   cat-s22-early.sh boot-completed  after sys.boot_completed=1

log() { echo "cat-s22-early: $*" > /dev/kmsg; }

work=/mnt/cat-s22

post_fs() {
    mkdir -p $work
    mount -t tmpfs -o rw,nodev,mode=755 none $work
    mkdir $work/empty_dir
    touch $work/empty
    [ -e /dev/block/bootdevice ] || ln -s /dev/block/platform/soc/7824900.sdhci /dev/block/bootdevice

    # Keymaster. The vendor keymaster 3 HAL binds keys to the OS version and
    # patch level it reads from ro.build.version.release/security_patch, which
    # now say Android 16. Give it the values of the stock boot image instead
    # (Android 11) through renamed properties. The new property names have the
    # same length as the old ones, so the library is patched byte for byte.
    # Names and values must stay as they are: keys of existing users were
    # created with them.
    setprop ro.keymaster.mod 'AOSP on ARM32'
    setprop ro.keymaster.brn Android
    boot_os_version
    setprop ro.keymaster.xxx.vbmeta_state unlocked
    setprop ro.keymaster.xxx.verifiedbootstate orange
    lib=/vendor/lib/hw/android.hardware.keymaster@3.0-impl-qti.so
    copy=$work/keymaster3-impl-qti.so
    if [ -f $lib ]; then
        cp -a $lib $copy
        sed -i \
            -e 's/ro.build.version.release/ro.keymaster.xxx.release/g' \
            -e 's/ro.build.version.security_patch/ro.keymaster.xxx.security_patch/g' \
            -e 's/ro.product.model/ro.keymaster.mod/g' \
            -e 's/ro.product.brand/ro.keymaster.brn/g' \
            $copy
        chcon u:object_r:vendor_file:s0 $copy
        mount -o bind $copy $lib && log "keymaster library redirected" || log "keymaster redirect FAILED"
    fi

    # The phone has no fingerprint sensor.
    mount -o bind $work/empty /system/etc/permissions/android.hardware.fingerprint.xml
    # V30 ships a lone audio_policy_configuration.xml in /vendor/etc/audio;
    # the complete one is /vendor/etc/audio_policy_configuration.xml.
    mount -o bind $work/empty_dir /vendor/etc/audio
    # Never let the vendor rewrite the recovery partition.
    mount -o bind $work/empty /vendor/bin/install-recovery.sh
    # Vendor services expect the persist partition at /persist as well.
    mount -o bind /mnt/vendor/persist /persist

    # Graphics: Adreno 308 with the 2021 vendor driver.
    setprop debug.hwui.renderer opengl
    setprop ro.skia.ignore_swizzle true
    setprop ro.surface_flinger.use_color_management false
    setprop vendor.display.res_switch_en 1
    # The composer service sees vendor values of the faked properties.
    setprop debug.phh.props.omposer-service vendor
    # USB (adb, MTP) on the msm_hsusb controller.
    setprop sys.usb.ffs.aio_compat true
    setprop persist.adb.nonblocking_ffs false
    setprop sys.usb.all_controllers msm_hsusb
    setprop ctl.stop console
}

# Android release and security patch level from the boot image header
# (os_version at offset 44: release a.b.c in bits 31-11, year-2000 in bits
# 10-4, month in bits 3-0).
# Falls back to the stock V30 values (11, 2022-06-01) if the header cannot be
# read: the keymaster must never see empty values.
boot_os_version() {
    release=11 spl=2022-06-01
    v=$(od -An -tu4 -j44 -N4 /dev/block/platform/soc/7824900.sdhci/by-name/boot 2>/dev/null | tr -d ' ')
    if [ -n "$v" ] && [ "$v" -ne 0 ]; then
        release=$(( (v >> 25) & 127 ))
        spl=$(printf '%d-%02d-01' $(( ((v >> 4) & 127) + 2000 )) $(( v & 15 )))
    else
        log "boot os_version unreadable, using V30 values"
    fi
    setprop ro.keymaster.xxx.release "$release"
    setprop ro.keymaster.xxx.security_patch "$spl"
    log "keymaster sees Android $release, patch level $spl"
}

boot_completed() {
    start media.swcodec
    stop storageproxyd
    # Wi-Fi needs supplicant configs in /data on a fresh install.
    for i in wpa p2p; do
        f=/data/misc/wifi/${i}_supplicant.conf
        [ -f $f ] || cp /vendor/etc/wifi/wpa_supplicant.conf $f
        chmod 0660 $f
        chown wifi:system $f
    done
}

case "$1" in
    post-fs) post_fs ;;
    boot-completed) boot_completed ;;
esac
