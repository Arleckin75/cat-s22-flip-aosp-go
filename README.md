# AOSP 17 for CAT S22 Flip

**English** | [Русский](README.ru.md)

A custom 64-bit Android 17 ROM for the CAT S22 Flip, with Android Go memory
settings, support for the keypad and flip cover, and a working outer display.
This repository contains the Android device tree, compatibility patches,
build scripts and documentation. Kernel sources are maintained
[separately](https://github.com/Arleckin75/cat-s22-flip-kernel).

## Current status

As of December 14, 2026, the tester package uses **`s22a17.20261214.06` with
kernel #12**. It is a signed `user` build with SELinux Enforcing. Boot,
basic system checks, release signatures and VINTF compatibility checks pass.
The owner confirmed that installation through the script was tested and works.

**Development branch: `develop`.** Ready-to-flash images are shared privately
with testers; there is no public image release yet.

## Installation

**Installation starts from stock V30.** Restoration uses the existing
[CAT S22 Flip stock restore project](https://github.com/Arleckin75/cat-s22-flip-stock-restore).

1. Extract the tester archive into a new folder and run **`install-clean.cmd`**.
   This is the only launch file; choose Russian or English in its menu.
2. Choose to restore complete V30, or skip restoration if V30 is already
   installed. The installer verifies the running V30 before continuing.
3. Follow the prompts to install A17 from scratch. Complete Android setup,
   enable USB debugging and authorize the computer when requested so the
   installer can verify actual Android boot.

**Installation erases internal user data. Keep the bootloader unlocked.**
V29/V30 packages are downloaded by the stock restore script only when needed
for restoration; they are not included in the archive. Skipping restoration
also skips those downloads. Internal scripts are in `installer/` and do not
need to be launched separately.

Detailed instructions: [installation guide](docs/FLASHING_A17.md).
The tester archive includes both English and Russian instructions.

## Tested functionality

| Area | Confirmed result |
| --- | --- |
| Main display and keypad | Display, touch, key backlight and lid handling work |
| Outer display | Clock, date, battery, lid/volume wake, timeout and on/off setting work |
| Programmable button and vibration | Short/long actions and physical vibration confirmed by the owner |
| Cameras | Front/rear photos and rear 1080p video with recorded sound and Gallery playback |
| Audio and wireless | Speaker/microphone checks, Wi-Fi connection/reconnection and Bluetooth A2DP playback |
| GPS and sensors | Autonomous outdoor GPS fixes and automatic rotation confirmed |
| Mobile network | Tester reports: data/VoLTE work on Airtel; Jio VoLTE concern under investigation (calls work on stock V30) |
| USB file transfer | MTP: 4 MiB copied PC → phone → PC with matching SHA-256 on `.06`; spacedesk USB capture had to be disabled |
| USB photo transfer | PTP: JPEG copied phone → PC, matching SHA-256 and valid 1920×1080 image on `.06`; spacedesk USB capture disabled during test |
| Charging | Power-off charging confirmed by the owner |

These results were collected across A17 builds, not all repeated on the
current `user` package. Detailed test coverage is recorded in
[the A17 development notes](docs/AOSP17.md).

## Known limitations

- **OTG does not work.** A USB drive is not detected; investigation is paused.
  The owner reported testing USB tethering; traffic was not independently
  verified. MTP/PTP results are listed above.
- **Keys use software protection.** Hardware-backed KeyMint/Gatekeeper is not
  restored on A17; the hardware-key experiment is paused.
- **Widevine L1 is not working.** The current port falls back to L3.
- **Outer-display brightness is fixed.** Ineffective brightness and night-mode
  controls were removed.
- Sleep, battery drain, alarm and hotspot acceptance checks remain outstanding;
  not every sensor has been physically tested.

## Development and sources

The active product is `aosp_cat_s22a64`, based on AOSP 17
(`android-17.0.0_r1`) with a custom 4.19 kernel. Apps are arm64; some hardware
services remain 32-bit. The older 32-bit Go ROM is on
[`cat-s22-flip-aosp-go-32`](https://github.com/Arleckin75/cat-s22-flip-aosp-go/tree/cat-s22-flip-aosp-go-32).

For A17 builds, follow the [preserved build workflow](docs/AOSP17.md#preserved-build-work)
and use `scripts/aosp17/`. The A16 baseline instructions are in
[the device documentation](docs/S22A64.md). These are development workflows,
not a complete installer for a fresh source checkout.

Source fixes now handle the flashlight tile on devices without adjustable
brightness and enable Jio's HD indication flag. The flashlight fix passed a
signed `.07` build and offline checks but is not phone-tested; the Jio flag
has resource checks only and is not included in `.07`. The tester package
remains `.06`. See [validation details](docs/AOSP17.md).

Production kernels require `CAT_S22_KERNEL_VARIANT=user` with debugfs disabled;
VINTF also requires FHANDLE disabled. Rebuild the kernel and refresh the private
`device/cat/s22a64/prebuilt/Image.gz-dtb` before building matching images.
Stock and donor binary dependencies are described in the device documentation.

| Path | Contents |
| --- | --- |
| `device/cat/s22a64/` | Device/product configuration and hardware integration |
| `vendor/cat/lineage-compat/` | Compatibility files for LineageOS-based dependencies |
| `scripts/aosp17/` | A17 build, signing, validation and installer source |
| `patches/aosp17/` | A17 compatibility patches and their application order |
| `manifest/`, `patches/SERIES` | AOSP 16 baseline |
| `docs/` | Build instructions, test results and technical history |

## Documentation

- [Installation](docs/FLASHING_A17.md) and [Windows installer](scripts/aosp17/tester/README.md).
- [A17 status and development history](docs/AOSP17.md).
- [Device configuration, dependencies and build details](docs/S22A64.md).
- [Release signing and validation](docs/RELEASE_A17.md).
- [Offline GPS/sensor test app](tools/field-check/README.md), a separate development tool.

## Licenses

Original project files use [Apache License 2.0](LICENSE). Adapted LineageOS /
Mi-Thorium files retain their license headers; the audio configuration includes
BSD-3-Clause material. The separate kernel repository uses GPL-2.0.

Proprietary CAT/Qualcomm/Xiaomi binaries are not stored in this repository.
Tester images contain proprietary dependencies and remain private. See
[the device documentation](docs/S22A64.md) for component origins.
