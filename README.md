# Android 17 for CAT S22 Flip

**English** · [Русский](README.ru.md)

A custom ROM for the CAT S22 Flip: 64-bit Android 17, Android Go memory
settings, keypad and flip-cover support, and a working outer display.

Development happens on **`develop`**. The owner's phone runs
**`s22a17.20261225.06`**, a signed `user` build with SELinux Enforcing and
kernel #18; its data was kept. The private tester package is `.25.07`.
Images are shared privately while testing continues; there is no
public binary release.

`.24.04` fixes swapped red and blue on the outer screen and two Settings
crashes caused by turning the expressive design off (Language & region, and the
notification category groups of an app). It also lets one installed app, chosen
by the user, draw cards on the outer screen.

`.24.05` preinstalls such an app, [Cover cards](device/cat/s22/CoverCards)
(timer, notifications, song, weather, face, clock). It is disabled until the
user enables it in Settings > Apps or confirms the question when choosing it on
the Custom screen page. Details are in the [test notes](docs/AOSP17.md).

`.25.01` keeps the first item of preinstalled apps below the title bar again
(Emergency information) and uses CAT's own battery temperature table with the
stock 45 °C warm limit for charging. Temperatures above 30 °C and charging have
not been checked on a phone yet.

Cover cards 0.5 on `develop` shows its screen as an ordinary settings list, in
the style of the rest of the system. 0.6 replaces its Earlier and Later rows
with one row that picks the card's position from a list. 0.6 is in the images
from `.25.02` on. 0.7 restyles the screen after Material 3 Expressive (rounded
grouped rows, round arrow buttons, pill page indicator, the phone's dynamic
colours) with framework widgets only; it is in the images from `.25.07` on, and
system Settings keeps the plain style.

`.25.06` replaces Launcher3 with [Lawnchair](https://github.com/LawnchairLauncher/lawnchair)
16.0.0 Beta 1, built with the [patch in this repository](patches/lawnchair). It
is the only launcher and also draws the recent apps screen. Against upstream
defaults it drops the dock search bar, At a Glance, suggestions and
announcements, uses four rows and an opaque app drawer, and ships arm64 code
only. On the owner's phone home, the app drawer, recent apps with the hardware
keys and closing the lid on that screen work. A clean install and battery use
have not been checked, and Android 17 is beyond the Android 16 code this
Lawnchair release is based on. See the [test notes](docs/AOSP17.md).

`.19.03` fixes switching to MTP/PTP, powers the touch controller down while the
main screen is off, keeps call and message text off the disk, shows the cover
wallpaper only after unlock and adds `/data` to recovery's fstab. Touch, keypad
and USB file copying were checked on the phone; calls were not (no SIM).
Details are in the [test notes](docs/AOSP17.md). `.21.02` is `.19.03` with the
expressive Settings design turned off.

`.22.02` adds `policy_control` immersive mode back (framework patch 0005, by
Asher Rose) and a status bar page in Settings > Display > Custom screen
(formerly Cover screen): a switch and a choice of installed apps, or all apps.
It was checked on the phone except the cover display with the lid closed.

Kernel #15 asks the USB PHY to suspend again after a cable is removed. One
tester reported the `78db000.usb` wakeup source held until a reboot; that hang
was not reproduced, so the fix is unconfirmed against it. This build also
reports an empty IMEI reply as an error and fixes a USB HAL role switch. It
keeps the V30 VM-BMS battery estimator restored in `.17.01`; powered-off
charging was confirmed by the owner (not measured) and battery life was not
measured.

The selected stock V30 features include lid-wake and keypad-light settings,
CHSC glove-mode control, outer-screen wallpaper, indicators and volume,
context-sensitive speaker-key handling, camera storage selection and
adoptable microSD support. On `.16.03`, an alarm from cached/frozen Clock
passed with the built-in power exemption: sound and 28 seconds of continuous
cover light. The physical asleep-volume check also passed. Boot, signatures,
VINTF, data continuity and SD sample hashes pass. See the
[feature matrix and remaining validation](docs/A17_STOCK_PARITY.md).

The private `.25.07` tester package (Lawnchair, Cover cards 0.7) uses one Windows launcher for V30 restore
and clean install, verified-V30 clean install, or a data-preserving update
from an exact supported signed A17. Neither this build nor any of the package's
three modes has been run on a phone. See the
[installer instructions](scripts/aosp17/tester/README.md).

## What works

- Main display, touch, keypad, key backlight and lid handling.
- Outer-screen clock, date, battery indicator and wake controls.
- Programmable button actions and vibration.
- Front and rear photos, rear 1080p video with sound.
- Speaker, microphone, Wi-Fi, Bluetooth music playback, GPS and rotation.
- MTP file transfer, PTP photo import and power-off charging.

With an A1 Bulgaria SIM, `.15.02` registered LTE and IMS automatically after
two boots. Mobile internet worked with Wi-Fi off; incoming and outgoing
VoLTE calls had sound in both directions, and SMS were delivered both ways
over IMS. Airtel data and VoLTE have also been reported by a tester on an
earlier build. Jio VoLTE remains under investigation.

Settings uses the previous (non-expressive) design: on this CPU the expressive
one made sub-pages open about 20-30 % slower in activity creation. Sub-pages
still take roughly half a second to open; see the
[performance notes](docs/AOSP17.md#performance-investigation-20-21-december-2026).

These checks span several A17 builds. The [test notes](docs/AOSP17.md)
record which version was used for each check.

## What still needs work

- **USB OTG:** a flash drive is not detected. Investigation is paused.
- **Hardware-backed keys:** KeyMint/Gatekeeper use software protection;
  the hardware-key experiment is paused.
- **DRM:** Widevine currently reports L3; L1 is not working.
- **Battery:** the Q2805 profile has been corrected to 2000 mAh, but charge
  reporting and battery life with that correction still need phone testing.
- Sleep drain, broader alarm scenarios and hotspot need acceptance testing. Not every sensor
  has been checked physically. Outer-screen brightness is fixed.

VoWiFi and operators other than A1 were not retested during the latest
LTE repair. The complete `.15.02` installer package has passed offline
checks, but its clean-install and data-preserving update paths have not yet
been run on a phone. The `.15.02` phone tests updated only `super`.

## Installation

Use the private tester archive, extract it into a new folder, then run
**`install-clean.cmd`** on Windows. The launcher offers Russian and English
and three choices:

| Choice | Use it when | Data |
| --- | --- | --- |
| 1 | Restore stock V30, then install A17 | Erased |
| 2 | Verify V30 already on the phone, then install A17 | Erased |
| 3 | Update a supported signed A17 build from this project | Preserved |

Back up important data and keep the bootloader unlocked. The updater checks
the installed build and signature before writing. Unsupported builds are
rejected; the installer does not switch them to a clean install.

V30 restoration uses the [stock restore project](https://github.com/Arleckin75/cat-s22-flip-stock-restore).
Its V29/V30 packages are downloaded only when restoration is selected; they
are not bundled in the tester archive. Updating A17 skips V30 entirely.

See the [installation guide](docs/FLASHING_A17.md) for supported source builds
and the [installer README](scripts/aosp17/tester/README.md) for Windows details.

## Building and contributing

The active target is `aosp_cat_s22a64`, based on `android-17.0.0_r1` with a
custom 4.19 kernel. Apps are arm64; some hardware services remain 32-bit.
Kernel sources live in [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel).
The older 32-bit ROM is kept on
[`cat-s22-flip-aosp-go-32`](https://github.com/Arleckin75/cat-s22-flip-aosp-go/tree/cat-s22-flip-aosp-go-32).

| Path | Contents |
| --- | --- |
| `device/cat/s22a64/` | Device configuration and hardware integration |
| `vendor/cat/lineage-compat/` | Compatibility files for LineageOS dependencies |
| `scripts/aosp17/` | Build, signing, validation and installer scripts |
| `patches/aosp17/` | A17 patches and their application order |
| `manifest/`, `patches/SERIES` | AOSP 16 baseline |
| `docs/` | Build instructions, test results and development notes |

Start with the [A17 build workflow](docs/AOSP17.md#preserved-build-work) and
[device documentation](docs/S22A64.md). The scripts describe the existing
build setup; a fresh checkout also needs the documented binary dependencies.
For release kernels, use `CAT_S22_KERNEL_VARIANT=user` for both build and
packaging. See the [release guide](docs/RELEASE_A17.md) for signing and validation.

## Licenses

Original project code is licensed under [Apache 2.0](LICENSE). Lawnchair is
licensed under Apache 2.0 by its authors; its APK is built by you and is not
stored here. Adapted
LineageOS and Mi-Thorium files retain their license notices; parts of the
audio configuration use BSD-3-Clause. The kernel is maintained separately
under GPL-2.0.

Proprietary CAT, Qualcomm and Xiaomi binaries are not stored here. Tester
images include proprietary dependencies and remain private. Their origins
are listed in the [device documentation](docs/S22A64.md).
