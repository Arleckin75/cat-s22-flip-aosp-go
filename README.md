# AOSP 16 for the CAT S22 Flip

**English** | [Русский](README.ru.md)

Android 16 (AOSP `android-16.0.0_r2`, `BP2A.250605.031.A3`) for the CAT S22
Flip. This repository holds two ROMs:

| | 32-bit Go ROM (`device/cat/s22`) | 64-bit ROM (`device/cat/s22a64`) |
| --- | --- | --- |
| State | in use; what the rest of this README describes | in progress, not for users yet ([docs/S22A64.md](docs/S22A64.md)) |
| Android | AOSP 16 with TrebleDroid patches and the Android Go profile, 32-bit | AOSP 16, 64-bit (arm64 + arm), no Go profile |
| Built here | the `system` partition (Android, device configuration, cover-screen software) | `boot`, `recovery` and `super` (`system` + `vendor`) |
| Kernel | stock V30 4.9, from CAT's V30 update package | our 4.19, [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel) |
| `vendor` | stock V30, from CAT's V30 update package | built here from the Mi-Thorium msm8937 trees: their Qualcomm/Xiaomi binaries, plus the stock V30 keymaster and gatekeeper (taken from the builder's own V30 images) |
| Modem, bootloader, TrustZone | stock V30, left on the phone | stock V30, left on the phone |

Neither ROM's repository contents include stock or Qualcomm/Xiaomi files:
each build takes them from the builder's own V30 package or the Mi-Thorium
sources. The 64-bit ROM is the way to Android 17. Branches:
`cat-s22-flip-aosp-go-32` (default) is the 32-bit Go ROM line (it was `main`
until 2026-12-05); `develop` is the work branch, with both.

> **Experimental.** A userdebug development build for people who can recover a
> phone over fastboot. Installing it needs an unlocked bootloader and erases
> all data. Read [docs/FLASHING.md](docs/FLASHING.md) first.

## What works

Checked on a real phone (Android 16, SELinux enforcing). Calls and mobile
data were tested only on A1 Bulgaria. Which build was checked when is in
[docs/TESTING.md](docs/TESTING.md); details and known issues are in
[docs/HARDWARE.md](docs/HARDWARE.md).

| Area | State |
| --- | --- |
| Boot, setup, launcher | works (Android Go launcher) |
| Touchscreen, keypad | works; key chatter is filtered; the speaker and programmable keys have actions (see HARDWARE.md) |
| Lid | main screen turns off and on with the lid; opening the lid answers a call; closing it can end the call (option) |
| Outer (cover) screen | clock, date, status, missed calls and SMS; incoming and active call screens with the caller's number; wakes on new events and, with the lid closed, on a volume key; settings in Settings → Display → Cover screen |
| Small-screen UI | 480×640 at 170 dpi, no on-screen navigation bar (hardware keys), 4×4 home grid |
| Calls, SMS | incoming and outgoing calls; a short vibration when the other side answers (option, as on stock); SMS sent and received (on A1 the usual way, not over IMS: it is faster) |
| SIM, mobile data, LTE | LTE by default, mobile data works |
| VoLTE, VoWiFi | VoLTE calls both ways with HD voice; VoWiFi while on the mobile network (not in airplane mode). Other carriers depend on the modem's profiles and on the carrier |
| Wi-Fi, Bluetooth | Wi-Fi works; Bluetooth pairing and stereo audio (tested with Pixel Buds 2a) |
| Camera | AOSP Camera2: photo (main and front camera), 1080p video with sound, flash |
| Browser | WebView shell works |
| Keypad backlight | on while the lid is open and the screen is on |
| GPS | receiver sees satellites; a position fix is not tested yet; the XTRA assistance download failed |

Not done or not tested yet:

- battery life, SIM functions after a clean install (a clean install was
  checked without a SIM), going back to stock V30, carriers other than A1;
- this is a development build (userdebug, `adb root` available); the device
  services run in their own SELinux domains without root, the build is signed with the public AOSP test keys, and the kernel is CAT's
  stock 4.9, which gets no security fixes;
- no Google apps; [microG](docs/MICROG.md) can be installed for push
  notifications.

## How a build is made

| Input | Where it comes from |
| --- | --- |
| Android source | [manifest/cat-s22-aosp16.xml](manifest/cat-s22-aosp16.xml): AOSP plus QcRilAm (in-call audio), every project pinned to an exact commit |
| Changes to the source | [patches/](patches): 176 patches in 29 projects, applied with `git am`. 165 are TrebleDroid patches as collected in [ponces/treble_aosp](https://github.com/ponces/treble_aosp), without the 38 that only act on other phones' hardware (see [BUILDING.md](docs/BUILDING.md#trebledroid-patches-left-out)); 11 are for this phone |
| Device configuration | [device/cat/s22](device/cat/s22): product and board makefiles (product device `s22`), system properties, init configuration, SELinux rules, resource overlays, keypad and backlight services, cover-screen service and app, Qualcomm RIL "ATEL ready" helper, own boot and shutdown animations |
| IMS app (needed for VoLTE and Wi-Fi calling) | the stock V30 IMS app and five libraries it loads, copied unchanged from your own V30 images at build time (see [docs/HARDWARE.md](docs/HARDWARE.md#ims)) |
| Stock V30 parts | downloaded by each builder from CAT's official update packages and extracted locally |

The device policy in `device/cat/s22/sepolicy` replaces the generic TrebleDroid
SELinux directory. It covers the system Bluetooth audio HAL, V30 Keymaster
compatibility properties, radio IPC, USB-audio policy bind and cover events.
It passed offline policy/VINTF checks and was tested on the phone (boot, PIN
unlock, Bluetooth headphone audio, no new SELinux denials compared with the
previous build; see [docs/TESTING.md](docs/TESTING.md)). Development services
(keypad, keypad backlight, cover screen, "ATEL ready", Wi-Fi config) run
without root in their own domains (`cat_s22_*.te`); the other boot steps are
init commands. Release hardening (neverallow checks, a user build) is still
pending.

The result (see [docs/FLASHING.md](docs/FLASHING.md)):

| File | Contents |
| --- | --- |
| `super.img` | the new `system` plus the stock V30 `vendor`, unchanged (no `product` partition: first-stage init skips it, see HARDWARE.md) |
| `boot.img` | the stock V30 boot image, unchanged |
| `vbmeta-disabled.img` | turns off verified boot, which the new `system` needs |

## Quick start

You need Linux x86-64 with about 24 GiB of RAM and 200 GB of disk; see
[docs/BUILDING.md](docs/BUILDING.md).

```bash
git clone https://github.com/Arleckin75/cat-s22-flip-aosp-go.git
cd cat-s22-flip-aosp-go
scripts/run.sh
```

`run.sh` runs these steps in order: `stock` (download and unpack V30),
`sync`, `patch`, `device`, `build`, `package`, `vintf` (compatibility check
against the stock vendor). The files to flash end up in `$CAT_S22_OUT`, by
default `~/aosp16/out/cat-s22-package`. A first build takes about four hours
on 10 cores.

## Repository layout

```
manifest/   pinned repo manifest
patches/    per-project patch series (SERIES lists projects and counts)
device/     device/cat/s22, copied into the tree by install-device.py;
            device/cat/s22a64, the 64-bit ROM in progress
vendor/     vendor/cat/lineage-compat (s22a64 only)
config/     stock V30 kernel config, used for the offline compatibility check
scripts/    build steps (run.sh is the entry point); scripts/s22a64: s22a64 build host scripts
tools/      maintainer tools (export_patches.py, verify_patches.sh)
docs/       building, flashing, hardware notes, testing, maintenance
```

## Licenses

Files written for this project (`device/`, `vendor/cat/`, `scripts/`,
`tools/`, `docs/` and the 11 patches for this phone) are under the
[Apache License 2.0](LICENSE). `device/cat/s22a64/device.mk` and
`vendor/cat/lineage-compat/mkdir*` are adapted from LineageOS / Mi-Thorium
(Apache-2.0, their headers kept).

s22a64 needs further parts that are never stored here (Mi-Thorium
Qualcomm/Xiaomi `vendor` blobs, LineageOS libraries, the stock V30 keymaster;
listed in [docs/S22A64.md](docs/S22A64.md)), so its images must not be shared
publicly either. Its kernel is GPL-2.0 and can be shared: [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel).

Third-party parts:

| Part | License | Notes |
| --- | --- | --- |
| AOSP | Apache-2.0 and others, per project | |
| TrebleDroid patches (via ponces/treble_aosp) | Apache-2.0 | |
| `QcRilAm` (in-call audio, by Andy Yan after phh) | **no license file**; only its two Kotlin source files carry an Apache-2.0 header, the other 18 files (build files, manifest, HAL interface descriptions) carry none | fetched, not copied here, but built into the system image |
| Stock V30 IMS app and libraries | CAT / Qualcomm (the two `qti-telephony` library declarations carry a CodeAurora BSD notice) | taken from each builder's own V30 images, never stored here; a small framework patch (this project's code) provides the one CAT framework class the app calls |
| Stock V30 kernel and vendor | CAT / Qualcomm; the kernel is GPL-2.0, but CAT did not publish its source | never stored in this repository; `config/stock-v30-kernel.config` is the configuration of that kernel |

Because of the parts marked in bold and the stock V30 files, built images
should not be shared publicly. Removing these dependencies is work in progress.

### Replaced TrebleDroid parts

No TrebleDroid project is fetched any more; only TrebleDroid patches (Apache-2.0)
remain. The DeskClock power-whitelist file (LineageOS, Apache-2.0 header) is
kept in `device/cat/s22`, and the SELinux rules were replaced by this
project's policy in `device/cat/s22/sepolicy`.

Offline charging uses the AOSP charger and battery images, this project's
init/animation configuration, and Roboto percentage glyphs reused from the
cover-display font (Apache-2.0). The charging screen, percentage, power-key wake
and return to Android were checked on the phone. See
[HARDWARE.md](docs/HARDWARE.md#offline-charging) for test limits.

The system Bluetooth audio HAL (`sysbta`) is built from the pinned AOSP
sources with this project's build files, service and configuration. The
replacement passed playback with Pixel Buds 2a and speaker playback after
disconnecting them; see [HARDWARE.md](docs/HARDWARE.md) for the tested startup
SELinux property-label fix and test limits.
