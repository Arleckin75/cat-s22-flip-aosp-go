#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copy the stock V30 audio files of the S22 from the builder's own V30 vendor
# tree into device/cat/s22a64/audio-stock in ~/aosp16 (device.mk installs
# them to /vendor). CAT/Qualcomm files: host only, never in the repository.
#
# - mixer_paths_mtp.xml becomes mixer_paths.xml, the name the Mi-Thorium
#   audio HAL (msm8974 platform code) looks up for msm8952-snd-card-mtp;
#   controls that the 4.19 kernel does not have are removed, one is renamed.
# - audio_platform_info_intcodec.xml: read by that HAL for internal codecs.
# - acdbdata/MTP: calibration, read by libacdbloader from /vendor/etc/acdbdata.
# - aw881xx_acf.bin: speaker amplifier profiles, requested by the aw881xx
#   driver of the kernel from /vendor/firmware.
set -eu
V=~/stock/aosp16-package/vendor-tree
T=~/aosp16/device/cat/s22a64/audio-stock
rm -rf "$T"
mkdir -p "$T/etc/acdbdata/MTP" "$T/firmware"

copy() { # <source in V> <destination in T> <sha256 prefix>
    cp "$V/$1" "$T/$2"
    got=$(sha256sum "$V/$1" | cut -c1-8)
    [ "$got" = "$3" ] || { echo "hash $1 $got != $3"; exit 1; }
    echo "ok $1 $got"
}
copy etc/mixer_paths_mtp.xml etc/mixer_paths.xml 4ae32fc9
copy etc/audio_platform_info_intcodec.xml etc/audio_platform_info_intcodec.xml c321fde4
copy firmware/aw881xx_acf.bin firmware/aw881xx_acf.bin 8251ebfd
while read -r name sum; do
    [ -n "$name" ] || continue
    copy "etc/acdbdata/MTP/$name" "etc/acdbdata/MTP/$name" "$sum"
done <<'EOF'
MTP_Bluetooth_cal.acdb 9bfffa27
MTP_General_cal.acdb 015369c2
MTP_Global_cal.acdb a09eff13
MTP_Handset_cal.acdb 8288cb25
MTP_Hdmi_cal.acdb 93ae54c0
MTP_Headset_cal.acdb de64e760
MTP_Speaker_cal.acdb 3adbd172
EOF

# Controls of the stock 4.9 kernel that the 4.19 one does not have (checked
# with tinymix on the phone, 2026-12-05). aw881xx_mode_switch belongs to the
# stock amplifier driver; the 4.19 aw881xx driver takes its profile from
# aw881xx_acf.bin (only "Music" in the stock file).
M="$T/etc/mixer_paths.xml"
while read -r ctl; do
    [ -n "$ctl" ] || continue
    grep -qF "<ctl name=\"$ctl\"" "$M" || { echo "not in mixer_paths: $ctl"; exit 1; }
    grep -vF "<ctl name=\"$ctl\"" "$M" > "$M.new"
    mv "$M.new" "$M"
done <<'EOF'
aw881xx_mode_switch
HPHL Volume
HPHR Volume
MI2S_DL_HL Switch
MultiMedia8 Mixer TERT_MI2S_TX
PRI_MI2S_RX Port Mixer INT_BT_SCO_TX
QUIN_MI2S_RX Port Mixer INTERNAL_BT_SCO_TX
QUIN_MI2S_RX Port Mixer INTERNAL_FM_TX
RX1 MIX2 INP2
RX2 MIX2 INP2
SpkrMono BOOST Switch
SpkrMono VISENSE Switch
SpkrMono WSA_RDAC
EOF
sed -i 's/"INTERNAL_BT_SCO_RX Audio Mixer Multimedia6"/"INTERNAL_BT_SCO_RX Audio Mixer MultiMedia6"/' "$M"
python3 -c 'import sys, xml.dom.minidom as m; m.parse(sys.argv[1])' "$M"
echo "ok $M $(grep -c '<ctl name=' "$M") controls"
find "$T" -type f -exec touch {} +
