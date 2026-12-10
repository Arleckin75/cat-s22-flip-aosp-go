# Android 17 bring-up for s22a64

**English** | [Русский](AOSP17.ru.md)

This is the experimental Android 17 continuation of [s22a64](S22A64.md),
based on `android-17.0.0_r1` (`CP2A.260605.016`). The product is
`aosp_cat_s22a64-cp2a-userdebug`: arm64 applications, one `zygote64`, and
the Android Go memory settings. Some native vendor HALs remain 32-bit.
It uses the same project-built 4.19 kernel and assembled vendor as the A16
port, with AOSP Camera2. Kernel sources belong in
[cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel).

## Phone result, 2026-12-10

The second A17 candidate booted after restoring the working ION library.
The first candidate's `libion` had the A17 stub implementation: every
allocation/open request failed, and SurfaceFlinger restarted at EGL setup.
The fix restores the Apache-2.0 implementation and header from the tested
A16 input, plus its `liblog` dependency.

Observed on the phone:

- `sys.boot_completed=1` about 81 seconds after reboot, Android 17 / API 37,
  `arm64-v8a`, `zygote64`, and `/system/bin/app_process64`;
- user 0 `RUNNING_UNLOCKED`, stable SurfaceFlinger and system_server during
  the checks, and the working vendor `libion.so` loaded by SurfaceFlinger;
- the cover, keypad and keylight services and the cover app running;
- WebView present; removing and restoring Gallery did not restart
  system_server.

**The full smoke test failed.** SELinux is still Permissive and the legacy
test reported 14 AVC matches. `com.android.messaging` is absent, so there is
no SMS role holder or corresponding app permissions. The test's claim that
Messaging opened is invalid: it ignored the failed activity start. No new
SurfaceFlinger abort or Java fatal exception was observed; the pre-existing
`xtra-daemon` linker failures for missing `libjson.so` remain. The complete
crash log is not clean.

There was no SIM. Calls, SMS, IMS, camera operation, audio, Bluetooth,
Wi-Fi and manual cover/keypad behavior have not been retested on A17.
The A16 hardware results in S22A64.md do not establish A17 results.
The boot animation still says “16 Go”; it is an inherited graphic.
Post-boot screenshots were taken while the main screen was Dozing, so a
visual desktop check is still outstanding. The owner later confirmed that
the USB disappearance was a manual disconnection, not an observed crash.
Work on SELinux Enforcing was stopped before any changes were made.

The first A17 install used a data/metadata wipe with the owner's explicit
consent. The ION follow-up replaced only `super`. No general claim about
preserving data or rolling back to A16 is made: the OS/security-patch
version change can upgrade software KeyMint blobs.

## Offline validation and limits

- Unpacked `super` partitions match the input system/vendor images and
  both EROFS filesystems extract successfully.
- HAL-only VINTF, including the actual APEX manifest fragments, passes.
  **Full VINTF fails** with the real 4.19.325 kernel: vendor FCM level 7
  requires at least 5.10.107. The same failure was reproduced on the working
  A16 baseline. The check was not disabled and the target level was not
  reduced to obtain a pass.
- Three missing A16 compatibility inputs were restored: displayservice 1.0,
  the radio AM HIDL library, and protobuf vendorcompat 3.9.1. Checks covered
  125 strong symbol references across the camera, radio AM and Widevine/DRM
  interfaces. This is not a complete runtime linker-namespace ABI test.
- The requested-package review accounts for installed paths, overrides,
  build-only markers and explicit exceptions. It does not mean every
  requested package is installed, nor detect an app omitted from the
  requested list, such as Messaging.
- Old unresolved dependency groups (`libjson`, `libcurl`, PASR, ANT,
  `libstdc++_vendor`, WFD) remain limitations of untested features.
- Compared with the first candidate, the ION follow-up changes four
  system/vendor libion libraries and four rebuilt vendor dependencies.
  Those four dependencies have identical allocated ELF sections except
  `.note.gnu.build-id`. All other file contents and symlink targets,
  including apps and APEX archives, are unchanged. Boot/recovery are unchanged.

The [development checks](S22A64.md#development-checks) remain in the plan.
`adevtool` and `aospdtgen` have not been installed or run. The independent
package/ELF/VINTF checks above are completed; the proposed tool trials are not.

## Preserved build work

[`scripts/aosp17/`](../scripts/aosp17/) contains the scripts used on the
existing Linux build host. [`patches/aosp17/`](../patches/aosp17/) contains
the additional A17 port patches, with their project roots and application
order in [SERIES](../patches/aosp17/SERIES). These are separate from the
A16 `patches/SERIES` and its `scripts/apply-patches.sh` workflow.

This preserves the tested host workflow; it is **not a complete clean-tree
installer or a new pinned A17 manifest**. The build used an existing A16
device/dependency setup, copied into a separate A17 checkout, with the
reviewed s22a64 fixups already present. Do not copy A16 output directories
or apply the entire A16 patch series blindly to A17.

Inputs to that setup:

1. A plain `android-17.0.0_r1` checkout, the project's device trees and
   `vendor/cat/lineage-compat`, and the A16 Mi-Thorium/LineageOS dependency
   setup described in [S22A64.md](S22A64.md#what-the-build-needs-besides-this-repository).
   A17's copy of `device/cat/s22a64/BoardConfig.mk` additionally applies the
   WLAN-selection patch in A17 SERIES; the shared A16 source is unchanged.
2. The builder's kernel, DTB, DTBO, V30 amplifier profile and camera stack
   in the same private input locations as A16. They are not stored here.
3. Restored source inputs from the existing A16 tree:

   | Destination in A17 | A16 project commit / contents |
   | --- | --- |
   | `frameworks/hardware/interfaces/displayservice` | `1fbcd8ad465856725dd004a282d5be142fe8fccc`, displayservice subdirectory only (Apache-2.0); keep the other A17 interfaces |
   | `packages/apps/QcRilAm` | `dc599b67cc1e7e9a62ca15eef605e3b2546d0d42`, A16 source tree including HIDL AM (existing license headers); the app is not added to the image |
   | `prebuilts/misc/protobuf_vendorcompat_3_9_1` | `6e84ee6ddafe39d475876c511a516dbc9f2f19a6`, old protobuf vendorcompat directory including its BSD license and arm/arm64 libraries |

   In the copied protobuf `Android.bp`, the license module name and its
   reference are renamed to `cat_s22_protobuf_3_9_1_vendorcompat_license`;
   module/library names remain unchanged. Keep A17's own protobuf directory.
   [restored-a16-dependencies.json](../scripts/aosp17/restored-a16-dependencies.json)
   records file sizes, source/final hashes and transformations. It contains
   metadata only, not the prebuilt files.
4. The additional patches in A17 SERIES, applied at their listed roots.
   [patch-bases.json](../scripts/aosp17/patch-bases.json) records the affected
   project HEADs. Some dependency patches apply on the already adjusted A16
   dependency copy, not a pristine upstream tree.
5. `patch_soong_aosp17.py` supplies the two Go memory environment variables.
   `hide_test_trees_aosp17.py` prunes unused test bundles and incompatible
   Composer3/system-Bluetooth paths from Soong; it keeps the libraries the
   ROM needs. Its marker list is tracked under `~/logs/aosp17/`.

Copy the host scripts to `~/scripts/` and keep the existing `~/aosp17` root,
`out` directory, product, CPU and build environment between runs. Create
`~/logs/aosp16` and `~/logs/aosp17` before the first run; the A16-named lock
is shared deliberately to prevent simultaneous builds.

For the prepared tree, use only the preserved wrapper:

```sh
setsid bash ~/scripts/build_s22a64_aosp17.sh > ~/logs/aosp17/build-wrapper.log 2>&1 < /dev/null &
```

It builds boot, recovery and super with six jobs and a serial high-memory
pool, starts its own memory guard, checks mandatory inputs and records
image hashes and an exit marker. The guard stops the build process group
if memory headroom falls below its recorded thresholds. It does not flash.
The first dependency analysis can take several minutes; monitor the wrapper
exit and build log until completion or failure rather than leave a stopped
build unattended.

Optional `CAT_S22_A17_HOST_TOOLS_ONLY=1` uses the same wrapper/environment
to build `checkvintf` and `module-info` and capture requested package lists.
That mode is not an image build and must not be reported as one.
`probe_s22a64_aosp17.sh` performs analysis only; `build_aosp17_plain.sh`
is the earlier generic-arm64 experiment, not the phone target. Re-syncing,
test-tree pruning, dependency setup and patch application are preparation
steps, not commands to repeat during an incremental build.

`ALLOW_MISSING_DEPENDENCIES` and `BUILD_BROKEN_MISSING_REQUIRED_MODULES`
remain enabled. An image build is therefore followed by the independent
package/ELF/VINTF review and device checks, not treated as sufficient proof
that the port is complete.

No images, proprietary files, ADB keys or raw device logs are published.
The source build still needs private vendor inputs; its images must not be
distributed as an open-source-only release.
