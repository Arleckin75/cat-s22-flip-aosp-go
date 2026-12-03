# Building

## Requirements

These were checked on the reference build host:

- Linux x86-64. The reference host is Ubuntu 22.04 in a Proxmox LXC.
- RAM: 24 GiB plus 4 GiB swap worked. Soong's graph analysis peaks near 20 GiB.
  Patches cap Soong's Go heap at 12 GiB (`GOMEMLIMIT`), see
  `patches/build/soong`.
- CPU: 8 cores or more. A full `scripts/run.sh` from a fresh clone (download,
  sync, build, package) took about 4 hours on 10 cores without ccache.
- Disk: about 190 GB for the tree after a build, plus about 7 GB for the
  stock work directory.
- Packages: the standard AOSP build dependencies, plus `repo`, `git-lfs`,
  `brotli`, `e2fsprogs` (for `debugfs`), `curl`, `python3` and OpenJDK 17.
  Pillow is only needed to regenerate the boot animations
  (`device/cat/s22/bootanimation/make_bootanimation.py`) or for the optional
  `scripts/make-bootanimation.py`.
- Android SDK at `$ANDROID_HOME` with `platforms;android-33` and
  `build-tools;33.0.2`. treble_app's Gradle build needs them.

## Settings

All paths come from [scripts/env.sh](../scripts/env.sh). To change one, export
it before running a script:

| Variable | Default | Meaning |
| --- | --- | --- |
| `CAT_S22_SOURCE` | `~/aosp16` | Android tree |
| `CAT_S22_STOCK` | `~/cat-s22-stock` | OTA downloads and rebuilt V30 images |
| `CAT_S22_OUT` | `$CAT_S22_SOURCE/out/cat-s22-package` | flashable output |
| `ANDROID_HOME` | `~/android-sdk` | SDK for treble_app |
| `CAT_S22_JOBS` | `nproc` | build parallelism |
| `CAT_S22_SYNC_JOBS` | `4` | `repo sync` parallelism |
| `CAT_S22_ADB_KEY` | unset | **private debugging only**: an adb public key to trust without a prompt |

## Steps

`scripts/run.sh` runs all steps. You can also name single steps, for example
`scripts/run.sh device build package`.

1. **stock**: downloads the official V29 (full) and V30 (incremental) OTA
   packages from Google's OTA CDN and checks their SHA-256 hashes. It extracts
   V29, then applies the V30 OTA with
   [imgpatchtools](https://github.com/erfanoabdi/imgpatchtools) at a pinned
   commit. Every source hash and every target write is verified against the
   OTA. The result goes to `$CAT_S22_STOCK/v30`.
2. **sync**: runs `repo init` on AOSP `android-16.0.0_r2`, then switches to
   the pinned manifest and runs `repo sync -c`.
3. **patch**: replays `patches/` with `git am`. Each project must be at its
   pinned revision. Finished projects are recorded in
   `$CAT_S22_SOURCE/.cat-s22-patches/`, so a re-run skips them.
4. **device**: copies `device/cat/s22` into the tree and copies the stock IMS
   app and its libraries from your V30 `system.img` and `product.img` into
   `device/cat/s22/ims/`. It also generates the VINTF matrices and the IMS
   privileged-permission allowlist from your V30 images. Nothing is downloaded
   from third-party repositories.
5. **build**: builds treble_app (Gradle), then `m systemimage` for
   `aosp_cat_s22-bp2a-userdebug`, plus the host tools that `package` and
   `vintf` use (`lpmake`, `lpdump`, `lpunpack`, `simg2img`, `checkvintf`).
6. **package**: copies `boot.img` and `vendor.img` from your V30 unchanged,
   generates `vbmeta-disabled.img` with AOSP's `avbtool` (nothing from CAT in
   it) and builds a sparse `super.img` (system plus vendor). It verifies each
   step and writes `manifest.json` with hashes.
7. **vintf**: offline `checkvintf --check-compat` against the packaged vendor
   and the real stock kernel config. It must print `COMPATIBLE`.

## Rebuilding after a change

- Changed something in `device/cat/s22`: run
  `scripts/run.sh device build package`.
- Changed a patch: re-sync that project (`repo sync -c <path>`), delete its
  stamp in `.cat-s22-patches/`, then run `scripts/run.sh patch build package`.

When updating an existing output tree from the generic TrebleDroid SELinux
policy, stale empty directories may remain at
`out/target/product/s22/root/sec_storage` and `out/target/product/s22/root/efs`.
The S22 no longer creates or labels these unused OEM paths. If `e2fsdroid`
reports a missing label for one of them, check that the paths are inside your
generated product output and empty, then remove only those two directories
with `rmdir`. A fresh output tree needs no cleanup. Do not remove `/persist`
or `/bt_firmware`.

## Checking the patch set

`tools/verify_patches.sh <tree>` replays every series in a temporary worktree
and compares the resulting git tree hash with a reference tree. The current
set reproduces the reference tree exactly for all 31 projects.

## TrebleDroid patches left out

38 of the 204 TrebleDroid patches are not used (2026-12-03). Their code only
runs on other phones: it looks for Samsung, Xiaomi, MediaTek, Asus, Meizu,
Motorola, Nubia, Huawei or Unihertz HALs, devices or properties that this
phone does not have, or it supports under-display fingerprint readers.

- frameworks/av: Asus ZF6 motor camera, Samsung camera IDs, multi-cameras,
  flash strength, AIDL IDs and camera modes, Unihertz Agold.
- frameworks/base: Samsung light HAL, touch proximity, Galaxy S9 backlight,
  sysinput, power HAL, full brightness, radio libraries; MediaTek power
  hints; Moto conditional features; under-display fingerprint (FOD, UDFPS).
- frameworks/native: Samsung sensors, sensor permission, miscpower HAL and
  FOD; MIUI vibrator; MediaTek GED KPI; Meizu 21 touch.
- frameworks/opt/net/ims: MTK Pie IMS method. frameworks/opt/telephony:
  Huawei USSD, Samsung ISehRadio(Network).
- hardware/interfaces: Xiaomi 13 and Samsung S23 sensor payloads.
  packages/modules/Bluetooth: Samsung SCO sample rate. system/core: Moto
  Razr firmware path, Nubia init properties.

Kept on purpose although titled for other phones: frameworks/base 0040 and
0045 (lid switch selection; this phone's headset jack declares
`SW_MACHINE_COVER`), frameworks/base 0014 (minimum brightness 0), the SMSC
fixes in frameworks/opt/telephony (on by default), system/netd 0001
(tethering rpfilter) and the external/selinux policy-conflict workarounds.

## Output

`boot.img` and `vendor.img` are the stock V30 images, byte for byte.
`vbmeta-disabled.img` is an unsigned AOSP vbmeta with flags 3 (verification
and hashtree off), reproducible byte for byte.

| File | Flash to |
| --- | --- |
| `vbmeta-disabled.img` | `vbmeta` (bootloader mode) |
| `boot.img` | `boot` (bootloader mode) |
| `super.img` | `super` (fastbootd) |

See [FLASHING.md](FLASHING.md).

## Checking your result

A full run from a fresh clone was compared file by file with the reference
image. `vendor`, the kernel, DTB and ramdisk, and every file in `system` are
the same, except:

- the build dates in the three `build.prop` files;
- `system/lib/libminikin.so`. Its CFI/LTO object code depends on the absolute
  path of the source tree, so it differs when the tree is not at the same
  path. The same tree path gives the same bytes.

`boot.img` may differ only in the 20-byte `id` field of its header; the
bootloader does not check it on an unlocked phone.
