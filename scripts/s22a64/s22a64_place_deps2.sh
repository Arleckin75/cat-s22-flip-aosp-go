#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Move the LineageOS checkouts of ~/mithorium/deps2 into ~/aosp16 at the same
# relative paths; refuses if a target already exists.
set -eu
S=~/mithorium/deps2
T=~/aosp16
for p in vendor/qcom/opensource/healthd-ext vendor/qcom/opensource/power hardware/lineage/compat; do
    [ -d "$S/$p" ] || { echo "no source $p"; exit 1; }
    [ -e "$T/$p" ] && { echo "exists $T/$p"; exit 1; }
done
for p in vendor/qcom/opensource/healthd-ext vendor/qcom/opensource/power hardware/lineage/compat; do
    mkdir -p "$(dirname "$T/$p")"
    cp -a "$S/$p" "$T/$p"
    echo "placed $p $(git -C "$T/$p" rev-parse --short=10 HEAD)"
done
