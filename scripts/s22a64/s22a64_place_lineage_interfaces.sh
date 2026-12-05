#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Put the LineageOS radio config wrapper and its backend interfaces
# (LineageOS/android_hardware_lineage_interfaces, lineage-23.0, Apache-2.0;
# only _backend/{Android.bp,current.txt,radio/config/1.0,1.1} and
# radio/config/1.1-wrapper) into ~/aosp16/hardware/lineage/interfaces.
# The hidl_package_root lineage.hardware points at that path.
set -eu
S=~/mithorium/deps4/lineage-interfaces
T=~/aosp16/hardware/lineage/interfaces
[ "$(cat $S/COMMIT)" = 16960713e9caf855910d4cea79a57bda917ef8ad ] || { echo "wrong source commit"; exit 1; }
rm -rf "$T"
mkdir -p "$T"
(cd "$S" && tar cf - --exclude=COMMIT .) | tar xf - -C "$T"
# Fresh mtimes, so ninja does not skip the copied files
find "$T" -type f -exec touch {} +
find "$T" -type f | sort
