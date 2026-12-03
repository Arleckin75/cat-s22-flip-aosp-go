#!/system/bin/sh
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
#
# Wi-Fi needs the supplicant configs in /data on a fresh install. Started by
# init after boot as user wifi, group system, in its own SELinux domain
# (sepolicy/cat_s22_wifi_conf.te): new files are wifi:system.
for i in wpa p2p; do
    f=/data/misc/wifi/${i}_supplicant.conf
    [ -f $f ] || cp /vendor/etc/wifi/wpa_supplicant.conf $f
    chmod 0660 $f
done
