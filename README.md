# 64-bit AOSP 17 for the CAT S22 Flip (work in progress)

**English** | [Русский](README.ru.md)

The VINTF contract requires kernel commit [`fd9f42615`](https://github.com/Arleckin75/cat-s22-flip-kernel/commit/fd9f4261536c9df0c970596a3533f9d5d4c18393)
or later with FHANDLE disabled. Rebuild the kernel and refresh the private
`device/cat/s22a64/prebuilt/Image.gz-dtb` before building this A17 product.
Production `user` also requires the kernel's `CAT_S22_KERNEL_VARIANT=user`
profile, which disables debugfs; the default kernel profile is diagnostic.
That profile is available in kernel commit
[`09838b7bc`](https://github.com/Arleckin75/cat-s22-flip-kernel/commit/09838b7bc495c6885b1713c320e51b8ab238d13b).

This branch (`develop`) is the work on a 64-bit ROM for the CAT S22 Flip:
product `aosp_cat_s22a64` (`device/cat/s22a64`), with an A16 baseline and an
experimental A17 port that booted on 2026-12-10. The
32-bit Go ROM is in the branch
[`cat-s22-flip-aosp-go-32`](https://github.com/Arleckin75/cat-s22-flip-aosp-go/tree/cat-s22-flip-aosp-go-32).

> **No public image release yet.** The signed production `user` candidate
> boots after a fresh V30 restoration and clean installation on the project phone.

Production `user` and release signing are implemented. See
[release preparation](docs/RELEASE_A17.md) for key custody, signing and the
clean-install validation. Actual A17 boot, `user`/`release-keys`, Enforcing,
unlocked user and non-root authorized ADB are verified; standard smoke passed.
The production candidate now passes compilation, APK/APEX signature audits
and full offline image/VINTF checks with debugfs disabled.
Installation follows [full V30 restoration, then clean signed A17](docs/FLASHING_A17.md).

Hardware-key restoration is prepared as the separate A17 product
`aosp_cat_s22a64_hwkeys`. It uses private V30 Keymaster/Gatekeeper inputs;
the normal product keeps software-backed keys. The hardware product is not
an upgrade for existing software-backed data. Its build and offline VINTF checks
pass; its clean-install attempt stalled at the CAT logo and did not validate
hardware protection on A17. The experiment is paused. The phone was restored
through stock V30 to software-backed A17 (`b70fe978…`), booted and unlocked.
See [the hardware-key work](docs/AOSP17.md#experimental-hardware-key-product).

For owner-operated outdoor GNSS and sensor checks, the separately installed
[offline field-check app](tools/field-check/README.md) records on the phone
without USB. It is a development tool, not part of the ROM.

| Part | 64-bit ROM |
| --- | --- |
| Android | AOSP 17 (`android-17.0.0_r1`), lunch `aosp_cat_s22a64-cp2a-userdebug`; A16 baseline `aosp_cat_s22a64-bp2a-userdebug`. Apps use arm64 only; some native HALs remain arm32. |
| Kernel | our 4.19, [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel) (branch `main`; the loudspeaker needs `d15040184` or later, CPU frequency scaling, GPU bus scaling and the camera flash `75c12069b` or later; the tag `s22a64-kernel-2026-12-05` is older) |
| `vendor` | built from the Mi-Thorium msm8937 trees (their Qualcomm/Xiaomi binaries), plus the AOSP software KeyMint and Gatekeeper, our own mixer paths and audio platform info (made from the BSD-licensed Mi-Thorium files), the AOSP 32-bit HIDL camera provider, and stock V30 files: the speaker amplifier profile `aw881xx_acf.bin` (Awinic DSP program and speaker tuning), the 32-bit camera stack (camera HAL, mm-camera, the S22 sensor libraries and tuning), and the private V30 SSC sensor and performance stacks in A17 |
| Images built | `boot`, `recovery`, `super` (`system` + `vendor`) |
| Left on the phone | bootloader, TrustZone, RPM, SBL, modem firmware, DSP, `persist` (stock V30) |

## A17 state (2026-12-12)

Full kernel VINTF now passes for the installed legacy device-FCM-4 / kernel-FCM-6 contract with the real 4.19.325 kernel. Boot `f4bdc830…` and super `b70fe978…` are flashed; full checks used actual phone XML/APEX metadata and `/proc/config.gz`. Smoke passed, user 0 was RUNNING_UNLOCKED, SELinux Enforcing. This is custom legacy support, not Android 17 certification.

QTI CPU boosts and SystemUI speed AOT are installed in the A17 image.
The original performance image `6cd7127b…` was flashed and smoke-tested;
the current VINTF image retains its performance files and compiled ART
outputs byte for byte. Temporary service/configuration mounts are no longer used. The owner reconfirmed
rotation, smoothness and Bluetooth audio after reboot.
This fixes rejected boost requests; parity with the smooth A16 ARM32 UI is
not established. Three matched shade runs after full SystemUI compilation
and restart reduced jank from 36.84% to 12.04–12.38%; some late frames
remain in the counters. The owner confirmed visually smooth operation
after the runtime change. See [performance work](docs/AOSP17.md#performance-work).

The A17 single-SIM/IMEI follow-up is flashed and tested. Android sees one
active phone, returns a nonempty 15-digit IMEI, and exposes no second IMEI.
The owner confirmed both Settings and *#06#. Smoke, real Messaging launch
and connected Wi-Fi checks pass in Enforcing. Calls/SMS/IMS remain untested
without a SIM; details are in [AOSP17.md](docs/AOSP17.md).

A17 boots after restoring working ION support: Android 17 / API 37,
`zygote64`, `arm64-v8a`, user 0 unlocked, stable SurfaceFlinger and
system_server during checks. Cover/keypad/keylight services, the cover app,
WebView and the Gallery removal/restore check pass. **The full smoke test
passes on the Messaging follow-up:** the AOSP SMS client, automatic SMS role,
both permissions and its 64-bit process/launch are verified. Visual Messaging
UI verification is pending; actual SMS delivery is untested without a SIM.
SystemUI's LE Audio property denials are fixed.
SELinux is now Enforcing; Wi-Fi enable/disable and the supplicant's UID/GID
drop pass; Wi-Fi reconnects to a saved network and Android reports it validated. HAL-only and full kernel VINTF now pass on A17 with the real 4.19.325
kernel and restored device-FCM-4 / kernel-FCM-6 contract. The owner confirmed the desktop, keypad/backlight
and outer-screen checks on the previous policy follow-up. On December 13,
both cameras saved JPEGs, rear 1080p video recorded and decoded successfully,
and the owner confirmed recorded sound and Gallery video playback. There was
no SIM. The matching “17 Go” boot and shutdown animations have been flashed;
post-flash smoke and installed archive checks passed. The owner confirmed the “17 Go” boot animation visually; shutdown playback was not separately checked. See [A17 build work and validation](docs/AOSP17.md).
The Enforcing follow-ups fixed Wi-Fi startup and charger/USB/SystemUI policy denials.
See [SELinux work](docs/AOSP17.md#selinux-enforcing-work).
The missing Messaging client is now selected in the product and phone-tested.
See [SMS packaging](docs/AOSP17.md#sms-client-packaging-work).
The Widevine/xtra follow-up is flashed and the smoke test passes. Xtra-daemon
stays running, its libjson linker failures are gone, and the captured crash
buffer is empty. Widevine's ION denial is fixed; L1 initialization still fails
at the SCM secure-app load and falls back to L3. Protected playback and GNSS
fix are untested; other diagnostic/vendor AVCs remain. See
[the follow-up](docs/AOSP17.md#widevine-ion-and-location-loader-work).

The review fixes are built and offline-checked: a narrow perfservice seccomp correction,
cover call timing from precise ACTIVE, and preservation of pre-existing
Soong ignore markers. The image is flashed; smoke and perfservice stability
checks pass. Real call timing remains untested without a SIM; see
[review fixes](docs/AOSP17.md#review-fixes).

The owner confirmed Bluetooth headphone audio before the sensor update.
The sensor correction is flashed (super `d5885116…`, 2026-12-12): all 23 V30
sensor entries match, smoke passes, and the owner and live display trace confirm
automatic rotation in both directions. Individual pressure/step responses,
calibration and suspend remain untested. See [sensor work](docs/AOSP17.md#sensors-and-automatic-rotation).

The owner-approved smaller home-screen bottom gap is active through runtime
resource overlays. Equivalent A17 product RRO sources are added and locally
AAPT2-checked and active in the flashed `6cd7127b…` image.
See [home spacing](docs/AOSP17.md#home-screen-bottom-spacing).

## A16 baseline state (2026-12-05)

Works on the phone: boot to the lock screen (about 67 s), display, touch,
adb, encrypted `/data` (FBE with the AOSP software KeyMint, keys not in TrustZone), Wi-Fi
(2.4 GHz WPA2), the radio stack and the Qualcomm telephony and IMS apps
(running, no crashes), loudspeaker, earpiece (mixer path checked by hand),
main microphone, Bluetooth audio (A2DP),
charging, both cameras (photos, flash and torch), CPU frequency scaling
(960–1305.6 MHz) and the Android Go memory settings (low-RAM mode, lmkd on
PSI, one 64-bit zygote), the cover screen (clock, date, battery; lid and volume key wake it),
the lid turning the main screen off and on, the keypad (speaker and
programmable keys, key backlight), the lock screen PIN, the S22's own overlays and boot
and shutdown animations.

Not working or not tested yet: mobile network, calls and SMS (no SIM in the
test phone; calls run without ACDB calibration), calls and messages on the
cover screen, video recording and autofocus, sensors, SELinux enforcing. The S22 has no wired headset jack. Details: [docs/S22A64.md](docs/S22A64.md).

## How the A16 baseline is built

For A17, use the separate [preserved host workflow](docs/AOSP17.md#preserved-build-work)
and `scripts/aosp17/`. It is not a complete clean-tree installer.

On a Linux build host, in an AOSP 16 tree synced from `manifest/` with
`patches/` applied:

1. the kernel is built from [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel)
   (`build_cats22.sh`) and put into `device/cat/s22a64/prebuilt/`;
2. the scripts in `scripts/s22a64/` put the Mi-Thorium and LineageOS
   dependencies and the builder's own stock V30 speaker amplifier profile and
   camera stack into the tree (none of them is stored here; list and sources in
   [docs/S22A64.md](docs/S22A64.md));
3. `scripts/s22a64/build_s22a64_full.sh` builds `boot.img`, `recovery.img`
   and `super.img`.

The Android 17 development plan includes an A16-to-A17 audit with `adevtool`
and a separate V30 configuration cross-check with `aospdtgen`. Tool selection,
limitations and completion criteria are in
[Development checks](docs/S22A64.md#development-checks). These checks are
planned; neither tool has been run on this project's images yet.

## Repository layout (64-bit parts)

```
device/cat/s22a64/          the device tree (product, board, fstab, audio XMLs, radio VINTF)
vendor/cat/lineage-compat/  what the LineageOS-based trees need and AOSP lacks
scripts/s22a64/             build host scripts and their lists
scripts/aosp17/             A17 build/probe scripts and source provenance
patches/aosp17/             additional A17 port patches, separate SERIES
docs/S22A64.md              state, dependencies, files (Russian: docs/S22A64.ru.md)
docs/AOSP17.md              A17 validation, limitations and host setup
manifest/, patches/SERIES   the AOSP 16 baseline
```

## Licenses

Files written for this project are under the [Apache License 2.0](LICENSE)
(SPDX headers). `device/cat/s22a64/device.mk` and
`vendor/cat/lineage-compat/mkdir*` are adapted from LineageOS / Mi-Thorium
(Apache-2.0, their headers kept). `device/cat/s22a64/audio/` is made from
Mi-Thorium's ulysse audio files (BSD-3-Clause, The Linux Foundation; header
kept) by `scripts/s22a64/s22a64_gen_audio.py`. The kernel is GPL-2.0 and can be shared
(source: [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel)).

The `vendor` side needs Qualcomm/Xiaomi binaries from Mi-Thorium, the stock
V30 speaker amplifier profile (CAT/Awinic) and the stock V30 camera stack
(CAT/Qualcomm), which are never stored here; because of
them, the built `super.img` must not be shared publicly.

Widevine follow-up (2026-12-12): diagnostic boot `567fe61d…` was flashed
and passed smoke, but L1 is still broken (L3, SCM APP_START EBUSY with both
SMC32 and SMC64). Super `5a944491…` and data are preserved.
