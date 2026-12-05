# 64-bit AOSP 16 for the CAT S22 Flip (work in progress)

**English** | [Русский](README.ru.md)

This branch (`develop`) is the work on a 64-bit ROM for the CAT S22 Flip:
product `aosp_cat_s22a64` (`device/cat/s22a64`), the way to Android 17. The
32-bit Go ROM is in the branch
[`cat-s22-flip-aosp-go-32`](https://github.com/Arleckin75/cat-s22-flip-aosp-go/tree/cat-s22-flip-aosp-go-32).

> **Not for users yet.** A userdebug development build with SELinux
> permissive, tested on one phone. There are no release images.

| Part | 64-bit ROM |
| --- | --- |
| Android | AOSP 16 (`android-16.0.0_r2`), 64-bit (arm64 + arm), lunch `aosp_cat_s22a64-bp2a-userdebug` |
| Kernel | our 4.19, [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel) (branch `main`; the loudspeaker needs `d15040184` or later, the tag `s22a64-kernel-2026-12-05` is older) |
| `vendor` | built from the Mi-Thorium msm8937 trees (their Qualcomm/Xiaomi binaries), plus the AOSP software KeyMint and Gatekeeper, our own mixer paths and audio platform info (made from the BSD-licensed Mi-Thorium files), and one stock V30 file: the speaker amplifier profile `aw881xx_acf.bin` (Awinic DSP program and speaker tuning) |
| Images built | `boot`, `recovery`, `super` (`system` + `vendor`) |
| Left on the phone | bootloader, TrustZone, RPM, SBL, modem firmware, DSP, `persist` (stock V30) |

## State (2026-12-05)

Works on the phone: boot to the lock screen (about 67 s), display, touch,
adb, encrypted `/data` (FBE with the AOSP software KeyMint, keys not in TrustZone), Wi-Fi
(2.4 GHz WPA2), the radio stack and the Qualcomm telephony and IMS apps
(running, no crashes), loudspeaker, earpiece (mixer path checked by hand),
main microphone, Bluetooth audio (A2DP),
charging, the cover screen (clock, date, battery; lid and volume key wake it),
the lid turning the main screen off and on, the S22's own overlays and boot
and shutdown animations.

Not working or not tested yet: mobile network, calls and SMS (no SIM in the
test phone; calls run without ACDB calibration), calls and messages on the
cover screen, the lock screen PIN, camera (the app crashes), the keypad
services (speaker and programmable keys, key backlight: installed, not tested), sensors, SELinux enforcing. The S22 has no wired headset jack. Details: [docs/S22A64.md](docs/S22A64.md).

## How it is built

On a Linux build host, in an AOSP 16 tree synced from `manifest/` with
`patches/` applied:

1. the kernel is built from [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel)
   (`build_cats22.sh`) and put into `device/cat/s22a64/prebuilt/`;
2. the scripts in `scripts/s22a64/` put the Mi-Thorium and LineageOS
   dependencies and the builder's own stock V30 speaker amplifier profile into the
   tree (none of them is stored here; list and sources in
   [docs/S22A64.md](docs/S22A64.md));
3. `scripts/s22a64/build_s22a64_full.sh` builds `boot.img`, `recovery.img`
   and `super.img`.

## Repository layout (64-bit parts)

```
device/cat/s22a64/          the device tree (product, board, fstab, audio XMLs, radio VINTF)
vendor/cat/lineage-compat/  what the LineageOS-based trees need and AOSP lacks
scripts/s22a64/             build host scripts and their lists
docs/S22A64.md              state, dependencies, files (Russian: docs/S22A64.ru.md)
manifest/, patches/         the AOSP 16 tree the build runs in
```

## Licenses

Files written for this project are under the [Apache License 2.0](LICENSE)
(SPDX headers). `device/cat/s22a64/device.mk` and
`vendor/cat/lineage-compat/mkdir*` are adapted from LineageOS / Mi-Thorium
(Apache-2.0, their headers kept). `device/cat/s22a64/audio/` is made from
Mi-Thorium's ulysse audio files (BSD-3-Clause, The Linux Foundation; header
kept) by `scripts/s22a64/s22a64_gen_audio.py`. The kernel is GPL-2.0 and can be shared
(source: [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel)).

The `vendor` side needs Qualcomm/Xiaomi binaries from Mi-Thorium and the
stock V30 speaker amplifier profile (CAT/Awinic), which are never stored here; because of
them, the built `super.img` must not be shared publicly.
