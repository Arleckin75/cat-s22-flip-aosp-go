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

**Single-SIM/IMEI follow-up tested, 2026-12-10:** the image now uses stock
V30's `ssss` configuration and one default-network entry. The HIDL adapter
translates the newer `getImei` request to legacy `getDeviceIdentity` only for
explicit single-SIM `ssss`, tracks its request serials separately, preserves
ACK/final/error behavior, and returns the modem's unchanged IMEI/SVN as its
single primary identity. It does not write or generate any modem identifier.

The owner-approved update flashed super only, preserving userdata and the
existing arm64 boot. Its saved `persist.radio.multisim.config` was migrated
once from `dsds` to `ssss`; the new default alone would not replace the old
value in existing userdata. Android now reports only Phone Id 0, returns a
nonempty 15-digit primary IMEI and no secondary IMEI. The owner confirmed
that the IMEI is visible and the second SIM slot is gone in Settings/*#06#.
Identifier values are not published.

Host bridge/context tests, native compilation, package comparison and strict
policy checks passed. Only two radio adapter binaries, the SIM/network
defaults and build dates changed; APK/APEX contents and SELinux policy are
unchanged. The required smoke, separate real Messaging launch and three
connected/validated Wi-Fi observations passed with Enforcing and unlocked
user 0. No Java/native crashes were captured; other vendor/diagnostic AVCs
remain. Real calls, SMS and IMS remain untested without a SIM. The prepared
Widevine SMC32 boot is a separate, unflashed kernel experiment; L1 is not fixed.

The earlier Messaging follow-up boots in Enforcing in about 57 seconds with
user 0 unlocked. The required smoke test passes. Messaging's SMS role and
both permissions were assigned automatically; a separate real activity-start
check confirms its arm64 process stays running. Wi-Fi reconnects to a saved
network and Android reports it validated. Messaging's visual UI check is
pending the owner's screen wake; no SIM is present for real SMS delivery.
Known xtra-daemon/libjson failures and other vendor/diagnostic AVCs remain.
These are limited bring-up checks, not a complete hardware qualification.

The second A17 candidate booted after restoring the working ION library.
The first candidate's `libion` had the A17 stub implementation: every
allocation/open request failed, and SurfaceFlinger restarted at EGL setup.
The fix restores the Apache-2.0 implementation and header from the tested
A16 input, plus its `liblog` dependency.

Observed on the earlier ION-only image:

- `sys.boot_completed=1` about 81 seconds after reboot, Android 17 / API 37,
  `arm64-v8a`, `zygote64`, and `/system/bin/app_process64`;
- user 0 `RUNNING_UNLOCKED`, stable SurfaceFlinger and system_server during
  the checks, and the working vendor `libion.so` loaded by SurfaceFlinger;
- the cover, keypad and keylight services and the cover app running;
- WebView present; removing and restoring Gallery did not restart
  system_server.

**The ION image's full smoke test failed.** SELinux was Permissive and the legacy
test reported 14 AVC matches. The later Enforcing result is below. `com.android.messaging` is absent, so there is
no SMS role holder or corresponding app permissions. The test's claim that
Messaging opened is invalid: it ignored the failed activity start. No new
SurfaceFlinger abort or Java fatal exception was observed; the pre-existing
`xtra-daemon` linker failures for missing `libjson.so` remain. The complete
crash log is not clean.

There was no SIM. Calls, SMS, IMS, camera operation, audio and Bluetooth
have not been retested on A17. The later manual cover/keypad result is below. Wi-Fi startup
was tested on the Enforcing image and failed as described below.
The A16 hardware results in S22A64.md do not establish A17 results.
The boot animation still says “16 Go”; it is an inherited graphic.
Post-boot screenshots were taken while the main screen was Dozing, so a
visual desktop check is still outstanding. The owner later confirmed that
the USB disappearance was a manual disconnection, not an observed crash.
Work on SELinux Enforcing was initially stopped before changes and resumed
after preserving the booted port; the first Enforcing image has now booted.

## SELinux Enforcing work

The A17-only policy is in `device/cat/s22a64/sepolicy-a17/`, selected by
the second A17 BoardConfig patch. The A16 policy is kept separately because
A17 removed ION policy that remains in A16. The candidate removes the
permissive boot argument and sets `SELINUX_IGNORE_NEVERALLOWS=false`.

The policy restores the exact `/dev/ion` label and access for the legacy
graphics/media clients; exports the cover/keylight domains so vendor policy
can grant access to vendor battery/display labels; and labels the software
Gatekeeper shared-secret instance for keystore. It also covers early-boot
device creation with a block-device type transition, thermal uevents,
eMMC metadata reads and the SecureElement app's own data label. WCNSS dynamic
NV bookkeeping moves to a vendor property and vendor Wi-Fi directory;
its configuration properties receive exact vendor-owned labels and grants.
Diagnostic property probes do not receive blanket
property access.

An isolated strict compilation of the previous policy found three inherited
neverallow violations. The dependency patches remove `CAP_SYS_ADMIN` from
untrusted fsck, remove vold's context-mount grant to `sdcard_posix`, and scope
the Qualcomm ICMP grant to non-core domains. Three Qualcomm test domains and
the inherited recovery domain no longer have permissive exceptions. Recovery's
old vsock, mknod and rootfs-file-write grants are removed as well. External ext4/f2fs context-mount behavior
is not validated by these changes. The debug `su` domain remains a separate
userdebug exception; this is not a production `user` build.

The full source neverallow checks pass for both Android and recovery in
isolated output directories with the real M4 inputs/flags. The initial candidate was
rejected for kernel block-node creation with the generic `device` label;
the corrected policy assigns `block_device` through a type transition.
The complete image build passed. Boot has the unchanged kernel and no
permissive argument; the packaged policy equals a fresh strict CIL link.
All ten input CIL files match the packaged files, and the three precompiled
policy hash stamps agree with system/system_ext/product. Android and recovery
policy have only the debug `su` permissive exception. APK/APEX contents are
unchanged; other changes are policy metadata, WCNSS and build dates. HAL-only
VINTF passes; the previously documented strict kernel failure remains.
With explicit approval, boot and super were flashed without a wipe. The phone
booted in about 59 seconds with `Enforcing`, `/sys/fs/selinux/enforce=1` and
user 0 `RUNNING_UNLOCKED`. SurfaceFlinger and system_server stayed running;
S22 services ran, SecureElement's data label was corrected automatically,
and keystore shared-secret negotiation succeeded. Decompiling the runtime
and packaged binary policies gives identical policy statements; only debug
`su` is permissive. No runtime `setenforce` was used.

The first Enforcing image's required smoke test failed: two charger-extcon read denials and
the previously absent Messaging app. Existing xtra-daemon linker failures
remain. A Wi-Fi enable test exposed a supplicant startup regression: SELinux
blocks its initial UID/GID drop, after which it retains only NET_ADMIN/RAW
and cannot access its own wifi-owned configuration. The test requested Wi-Fi
disabled again, matching its initial state; no configuration was replaced.

The follow-up grants only SETUID/SETGID to the supplicant domain (the daemon
drops these Linux capabilities after initialization), labels the PM8916
charger extcon with `sysfs_extcon`, and allows the USB HAL to read `sysfs_udc`.
Both full source neverallow checks pass for these changes. The follow-up
image built successfully in 2:17 and was flashed, super only, with fresh
explicit approval and no wipe. Compared with the first Enforcing image,
only five policy/CIL/hash-stamp files changed;
boot, apps and libraries are unchanged. Strict relinking matches the packaged
policy, all ten packaged CIL inputs and three hash stamps match, and HAL-only
VINTF passes. The existing strict kernel VINTF failure remains.

The follow-up booted in about 56 seconds in Enforcing with user 0 unlocked.
Wi-Fi reached enabled and stayed enabled for the ten-second observation;
supplicant ran as UID/GID 1010 with NET_ADMIN/RAW only (`CapEff=0x3000`).
Wi-Fi was then returned to its initial disabled state. The earlier configuration
access errors are absent. Captured boot and post-test logs contain no supplicant,
USB-HAL or system_server AVC denials. Charger cable nodes have `sysfs_extcon`.
SurfaceFlinger and system_server kept the same PIDs across smoke and Wi-Fi tests.

The full smoke test still fails for two SystemUI LE Audio property-read audit
events and the absent Messaging app; the known xtra-daemon linker failures remain.
No new Java fatal exception or native fatal signal was found in the capture.
Network association, traffic, Bluetooth/LE Audio and calls are not established
by this test. The owner subsequently confirmed the requested desktop,
keypad/backlight and outer-screen checks. Any further flash needs fresh approval.

The remaining SystemUI denial is traced to SettingsLib's
`BluetoothUtils.isAudioSharingSupported()`, which reads
`BluetoothProperties.le_audio_dynamic_switcher_mode()` even with Bluetooth off.
SystemUI's `android.uid.systemui` uses the normal `platform_app` domain.
The additional A17 `system/sepolicy` patch grants that domain read-only access
to the existing private `bluetooth_lea_prop` type; it does not change the
property values or permit writes. Patch replay and both full source neverallow
checks pass. The follow-up image built in 2:26 and was flashed super-only
with fresh approval and no wipe.
Unpacking it and comparing effective binary policies confirms exactly one
added rule: `platform_app` may `read/getattr/map/open` `bluetooth_lea_prop`.
Only four policy/CIL/hash-stamp files changed from the tested Wi-Fi follow-up;
boot, kernel, apps, libraries and build properties are unchanged. Strict
relinking, all ten packaged CIL inputs and all three policy stamps pass;
HAL-only VINTF passes, with the same existing strict kernel VINTF failure.

It booted in about 57 seconds in Enforcing with user 0 unlocked. Boot and
post-test captures have no SystemUI/platform_app, system_server, supplicant
or USB-HAL AVC denials. SurfaceFlinger and system_server kept the same PIDs
through the required smoke and Wi-Fi checks. Wi-Fi was already enabled and
reconnected to a saved network; three read-only observations over ten seconds
confirmed connection, supplicant COMPLETED and Android network VALIDATED.
The supplicant uses UID/GID 1010 with `CapEff=0x3000`. Wi-Fi settings were
left unchanged; no separate web or throughput test was performed.

The full smoke test now fails only its absent-Messaging role/permission
checks. Its unexpected-AVC filter passes. This does not mean all logs are
clean: other diagnostic AVCs and the six known xtra-daemon/libjson linker
failures remain. No new Java fatal exception or native fatal signal was
found. SIM was absent. The owner's manual desktop/keypad/outer-screen check
was on the previous policy follow-up and was not repeated for this rule-only
change. Camera/audio/Bluetooth/calls remain untested on A17.

The first A17 install used a data/metadata wipe with the owner's explicit
consent. The ION follow-up replaced only `super`. No general claim about
preserving data or rolling back to A16 is made: the OS/security-patch
version change can upgrade software KeyMint blobs.

## SMS client packaging work

The missing SMS app is a product-selection omission: the s22a64 product
inherits `full_base_telephony.mk`, which supplies the stack without the
`messaging` client. The shared s22a64 product now selects the existing AOSP
`messaging` module explicitly. This also corrects the A16 product source,
but no new A16 image has been built or tested for it.

A17 SERIES reuses the existing A16 Messaging manifest patch, rather than
copying it: the two requested permissions, RECEIVE_WAP_PUSH and
READ_CELL_BROADCASTS, back the default SMS app ops. Patch replay against
the recorded A17 Messaging HEAD passes; both permissions occur once.
The platform already names `com.android.messaging` as the default SMS app.
No role selection or permission grant has been forced over ADB.
The image with Messaging built successfully in 10:31, including 7:25 of
Soong graph analysis. The packaged APK is `com.android.messaging`, with its
launcher activity, both permissions and a valid APK v3 signature matching
the platform certificate. Its preoptimized code is arm64. Both required JNI
libraries have arm64 builds; AOSP also installs their arm32 variants and a
byte-identical copy of the already installed arm32 C++ runtime. This does not
add a second zygote or a 32-bit app.

Unpacked-image comparison confirms that all existing APK/APEX contents and
the entire SELinux policy are unchanged. Other changes are the new Messaging
files, its native dependencies, seven NOTICE filename mappings (license texts
unchanged), and build dates. Boot and kernel are unchanged. HAL-only VINTF
passes; the existing strict kernel failure remains.

The owner approved a super-only flash without a wipe. It booted in about
57 seconds in Enforcing. The SMS role and both permissions were assigned
automatically (`GRANTED_BY_ROLE`), without ADB role or permission commands.
The required smoke test passes. A separate `am start -W` returned `Status: ok`,
and the live app process uses `app_process64`; no Messaging crash or system
process restart was observed. Wi-Fi connection and Android VALIDATED remain
stable. Visual Messaging UI verification awaits screen wake; actual SMS
delivery is untested without a SIM. The latest boot also exposed a Widevine
ION read denial; DRM playback remains untested and no fix is claimed.

## Widevine ION and location-loader work

The legacy Widevine QSEE client still opens `/dev/ion`, while A17 removed
the old platform `hal_drm` ION grant. The follow-up grants read access only
to the existing vendor `hal_drm_widevine` domain, without control-device
write access. Full Android and recovery neverallow checks pass. The stock
Widevine firmware is present on the phone's firmware mount; this policy
change alone does not establish L1 or protected playback support.

The xtra-daemon linker failure comes from an unused `libjson.so` DT_NEEDED
entry in the pinned arm64 `libpdmapper.so`. That binary imports only five
non-JSON symbols, with no dynamic symbol lookup. No other installed vendor
ELF needs libjson. The source-only
[`fix_pdmapper_unused_json.py`](../scripts/aosp17/fix_pdmapper_unused_json.py)
removes just that entry, validates the input/output SHA256, preserves all
other dynamic entries and all bytes outside the dynamic table, and checks
unchanged imports/exports with readelf. It defaults to a dry run and needs
`--apply --backup <private-path>` to write. No vendor binary is published.

Run it on the prepared source tree before the normal build:

```sh
python3 ~/scripts/fix_pdmapper_unused_json.py --root ~/aosp17 \
  --apply --backup ~/logs/aosp17/widevine-xtra-work/libpdmapper.original.so
```

Re-running it recognizes the checked output without rewriting it. This
fix needs no JSON compatibility library or new source download.

The final candidate built in 8:33, including a fresh Soong analysis. Its
effective policy adds exactly one rule for Widevine ION
`getattr/open/read/ioctl/lock/map`; no write or filesystem-watch permissions
are added. A prior candidate's standard read macro included watch rights,
so it was narrowed before any flash. Strict relinking matches the packaged
policy, with only debug `su` permissive; all ten CIL files and three policy
hash stamps match. Compared with the tested Messaging image, only vendor
policy CIL, its compiled policy and libpdmapper contents changed. Existing
system files, APK/APEX, boot and kernel are unchanged. HAL-only VINTF passes;
the existing strict kernel failure remains.

A static xtra dependency walk covers 42 ELF files, including its Connectivity
APEX dependency, with no absent libraries or unresolved strong symbol names.
This static check alone does not validate runtime namespace/version binding.

With explicit approval, super was flashed without a wipe. It booted in about
57 seconds in Enforcing, and the required smoke test passes. The packaged
libpdmapper hash is confirmed on the phone. Xtra-daemon and loc_launcher
stay running with a stable xtra PID across the checks; the former libjson
linker failures are absent. The captured crash buffer is empty, with no new
Java fatal exception or native fatal signal. Messaging's role/permissions,
real arm64 activity start, and a stable validated Wi-Fi connection pass.

The saved early boot capture exercises Widevine CDM initialization and the
L1 attempt. There is no ION permission/allocation error or Widevine AVC.
The operation now reaches secure-app loading, where SCM call `0x72000101`
returns `-12`; QSEECom reports load ioctl `-22` / userspace errno 22.
L1 initialization fails and falls back to L3. The old plugin also does not
support RKPD's `provisioningModel` property. No L1 playback, protected-video
playback or GNSS assistance/fix result is claimed. Other vendor/diagnostic
AVCs remain. Messaging's visual check still requires the owner to unlock
the screen; no PIN or password was entered.

## Sensors and automatic rotation

On 2026-12-12 the owner confirmed Bluetooth headphone audio on A17. This does
not establish the Bluetooth microphone, call audio, codec or LE Audio behavior.
The owner also reported that rotation failed in all applications. Initial
read-only ADB checks found `No Sensors on the device`, a null orientation sensor and a
running HIDL 1.0 wrapper. Framework auto-rotation support is enabled; the
initial user setting was locked, but enabling it alone cannot supply the
missing sensors. No user setting has been changed by the agent.

The previous image contained `hals.conf` naming `sensors.ssc.so`, but lacked
the sub-HAL and `sensors.qti` registry daemon. The kernel exposes
the SSC `/dev/sensors` interface. The builder's V30 SSC sub-HAL and daemon are
ARM32. The A17 configuration selects an ARM32 AOSP passthrough wrapper and an ARM32
AOSP libpower, with the standard `.multihal` executable suffix covered by
the existing HAL exec label, original service identity and privileges. Its
registry daemon keeps the stock system/system identity in the existing
`init.target.rc`; the wrapper's init file does not register it a second time.
The existing AOSP multi-HAL loads the SSC library directly; no stock multi-HAL
loader is copied. Apps remain arm64 with one zygote64. A16 product selection,
kernel and SELinux source are unchanged.

The source-only importer validates five pinned inputs from the builder's own
V30 vendor tree: `sensors.ssc.so`, `libsensor_reg.so`, `sensors.qti`,
`libqmi_csi.so` and `sensor_def_qcomdev.conf`. The generated input directory
`device/cat/s22a64/sensors-stock/` is git-ignored; never publish its contents
or images containing them. No calibration/registry data from persist is copied
or overwritten by the importer. It defaults to validation and refuses an
existing different destination:

```sh
python3 ~/scripts/s22a64_install_stock_sensors.py --root ~/aosp17 \
  --stock-vendor ~/stock/aosp16-package/vendor-tree --apply
```

The saved V30 Android 11 bugreport contains 23 SensorService entries. These
are logical APIs, including wake-up duplicates and DSP algorithms, not 23
physical chips. Before the correction A17 reported zero; flashed super
`d5885116…` now reports all 23, matching V30 names/vendors/versions/types/flags:

| V30 function | Provider/model | Logical entries | Current A17 |
| --- | --- | ---: | --- |
| Acceleration, calibrated/uncalibrated, normal/wake-up | Sensortek STK8BA53 | 4 | Enumerated |
| Proximity, wake-up/non-wake-up | Sensortek STK3X1X | 2 | Enumerated |
| Ambient light, normal/wake-up | Sensortek STK3X1X | 2 | Enumerated |
| Barometric pressure, normal/wake-up | InvenSense ICP-10100 | 2 | Enumerated |
| Step detector and step counter, normal/wake-up | QTI algorithms | 4 | Enumerated |
| Significant motion and tilt detection | QTI algorithms | 2 | Enumerated |
| AMD, RMD, Basic Gestures, Facing, Pedometer, Motion Accel, Coarse Motion Classifier | QTI algorithms | 7 | Enumerated |

V30 reports no gyroscope, magnetic-field/compass, rotation-vector, orientation,
gravity or linear-acceleration API in this dump. This establishes what V30
exposes, not a physical teardown. Its ambient-light events and automatic
brightness clients are recorded; the other listed sensor readings were not
individually exercised by this analysis. The old fusion-state headings in
SensorService and generic factory-test activities do not establish a gyro.

V30 PackageManager declares six sensor features: accelerometer, barometer,
light, proximity, step detector and step counter. The previous A17 image
advertised seven, adding gyroscope and compass while omitting barometer. These inherited Mi-Thorium declarations do not
match the V30 inventory. The correction removes compass/gyroscope declarations
and adds barometer, leaving the other five features intact. Full sensor parity
still requires the restored HAL's observed list and readings on the phone.
The generic `handheld_core_hardware.xml` also declares compass, so removing
the standalone XML is insufficient. The A17-only `cat_s22_sensor_features`
prebuilt installs `cat-s22-sensors.xml` with explicit compass/gyroscope
`unavailable-feature` entries. SystemConfig applies these removals after all
feature declarations have been read.
Lid/Hall input and the touchscreen use separate input drivers and are outside
this SensorService list.

Super `d5885116…` was flashed with explicit owner approval on 2026-12-12,
without wiping data or changing boot/recovery/vbmeta. Offline checks passed:
six effective features, unique init services, source-matching rc/XML, ARM32
link dependencies, strict CIL and HAL-only VINTF. Apps/APEX, radio/IMEI binaries
and policy match the previous image. Full kernel VINTF retains known status65.
Recovery is outside this super-only update and is not certified byte-identical.

Phone smoke passes, SELinux is Enforcing, user0 is RUNNING_UNLOCKED, and the
actual phone boot readback remains `81fb3e49…`. Both sensor services run as
system in their original domains with unchanged PIDs884/949 between captures.
All five private inputs and own rc/XML hashes match; the loaded HAL and daemon
are ARM32, with sensors.ssc.so present in the HAL's maps. The phone advertises
exactly the six expected sensor features. No sensor-domain AVC was found in
the boot/post-test captures; this is not a claim about all other domains.

Calibrated accelerometer events are recorded. The owner enabled automatic
rotation and confirmed landscape and portrait; the live input viewport trace
independently records0→1→0, with USER_ROTATION_FREE and the STK8BA53 selected
by WindowOrientationListener. The capture has been stopped. The old kernel's
frozen-listener -38 messages remain, while event delivery and rotation work.
Individual pressure/step/gesture responses, calibration accuracy, suspend and
energy use remain untested. Importer dry-run/idempotence/changed-file rejection
passed earlier. Bluetooth playback was confirmed before this sensor update;
its microphone/call audio/LE Audio were not established by that confirmation.

Changing feature XML inputs also invalidates the generated `RoSystemFeatures`
Java source and may schedule framework/R8 work. The six-job sensor correction
build hit the existing memory guard; resume with the same wrapper and
`CAT_S22_A17_JOBS=2`, keeping `NINJA_HIGHMEM_NUM_JOBS=1` and the guard enabled.
This changes scheduling only, not the product, output tree or compiler flags.

## Home-screen bottom spacing

The owner-approved layout is active on the phone through two fabricated
resource overlays: framework `navigation_bar_height=0dp` and Launcher3
`qsb_widget_height=0dp`. Although the navigation bar was already disabled,
Launcher3 synthesized a48dp bottom inset and reserved63dp for a zero-width
hotseat search widget. The trial changes DeviceProfile's bottom inset51→0px
and QSB height67→0px; the visible gap below the icons shrank from roughly113
to37px. Home screenshots were inspected, and the owner chose this spacing.
The app drawer was also inspected with the screen on; it fits all11 visible
apps without bottom clipping, and returning home retains the chosen layout.

Equivalent A17-only product RRO sources are `CatS22A64NavigationOverlay` and
`CatS22A64LauncherOverlay` under `device/cat/s22a64/overlay/`. Their XML and
local AAPT2 compile/link checks pass. Both RROs are now included and checked
in the `6cd7127b…` performance image, not flashed: the current base image is
still `d5885116…` plus the two data-backed trial overlays. Reboot persistence
has not been tested. Disable `com.android.shell:cats22_navbar_height_test`
and `com.android.shell:cats22_qsb_height_test` to undo the phone trial.
No launcher data or icon positions were reset.

## Review fixes

The 2026-12-10 read-only audit found `vendor.perfservice` exiting with SIGSYS
about every five seconds: minijail rejects `lseek`. The additional A17 vendor
patch permits only that syscall in the existing perfservice seccomp policy;
the service binary and the existing mapping/socket restrictions stay unchanged.
The patch replays against the recorded vendor base and the prepared tree.
A phone test after an approved flash must establish that the service stays
running and that no further syscall is rejected. An empty crash buffer alone
misses this restart loop; check init state, kernel SIGSYS records and minijail.

The shared cover app now starts its conversation timer at precise `ACTIVE`,
not coarse `OFFHOOK` (which includes dialing and alerting). It preserves the
start through repeated ACTIVE/hold-resume events, handles ACTIVE arriving before
OFFHOOK, and clears it when the call ends. Timing is independent of the answer
vibration setting. The separate precise-state registration remains optional:
without its permission/events the basic call screen works without an invented
timer. Host checks exercise 17 timing/vibration cases using the changed Java
methods; they do not establish real modem/call behavior.

`hide_test_trees_aosp17.py` now exclusively creates tagged `.find-ignore` files
and removes only recorded markers whose contents still match. Pre-existing,
user-modified and old untagged markers are preserved, including entries in an
older helper list: that list cannot establish who originally created them.
Existing marker lists are therefore not a promise that `revert` unhides all
previously pruned paths. The helper is a preparation step; do not rerun it
during an incremental build. Regression checks run without an Android tree:

```sh
python3 -B -m unittest discover -s tests -v
```

The image builds successfully. Unpacking super confirms exactly four system
file changes: CatS22Cover.apk, its arm64 odex/vdex and perfservice.policy. All
other apps/APEXes, vendor, boot and recovery are unchanged. The APK keeps its
manifest/resources and verifies with the platform certificate; the seccomp
policy differs only by `lseek: 1`. Strict SELinux relinking equals the packaged
baseline policy; all ten CIL files and three policy hash stamps match. Only
debug `su` is permissive. HAL-only VINTF passes; the existing strict kernel
VINTF failure remains.

With fresh owner approval, super was flashed without a wipe. The current
phone boot was preserved byte for byte. Android booted in about 57 seconds,
Enforcing with user 0 RUNNING_UNLOCKED. The required smoke test and separate
Messaging activity/arm64-process, single-SIM/IMEI and connected/validated
Wi-Fi checks pass. Installed cover APK and perfservice policy hashes match
the audited candidate. Across smoke and more than two minutes of observation,
perfservice keeps the same PID, has one startup and no SIGSYS or blocked
syscall records. SurfaceFlinger and system_server keep their PIDs.
The restart loop is fixed in this observation; this does not establish
performance or battery-life improvements. Separate QTI PowerHAL boost errors
and diagnostic/vendor AVCs remain; the logs are not universally clean.
SIM is absent: real call timing, calls, SMS delivery and IMS remain untested.
The marker helper passes its isolated host tests and was not rerun in the
active build tree. Widevine L1 remains unresolved.

## Performance work

The donor QTI performance HAL registered HIDL 2.2 but did not provide working
boosts. Two faults were reproduced on 2026-12-12: `/vendor/etc/perf` was
missing, so `libperfconfig` did not recognize QM215 SoC ID 386; after supplying
the target configuration, `libqti-perfd.so` still failed to load because its
ARM64 `vendor.qti.memory.pasrmanager@1.1.so` dependency was absent. This is
separate from the previously fixed system_ext `perfservice` seccomp problem.

The matched V30 ARM32 native service and its seven required libraries, plus
eight performance configuration files, work with the existing donor ARM32
and ARM64 HIDL clients. Applications and the single zygote remain ARM64.
The init service name/path, root identity, SELinux domain and IPerf instances
are preserved; no PASR hardware service or SELinux allow rule is invented.
Private files remain outside Git. To import the builder's own V30 inputs:

```sh
python3 scripts/s22a64/s22a64_install_stock_perf.py \
  --root ~/aosp17 --stock-vendor ~/stock/aosp16-package/vendor-tree
# Add --apply after validation; writes only the ignored perf-stock inputs.
python3 scripts/s22a64/s22a64_drop_prebuilts.py \
  vendor/xiaomi/mithorium-common-4.19/Android.bp \
  scripts/aosp17/perf-prebuilt-overrides.txt
```

The importer pins all 16 source SHA256 values, checks ARM32 ELF identity,
rejects changed existing destinations and generates the A17 prebuilt override
and copy list. It keeps both donor client libraries. The build wrapper checks
the mandatory private inputs and rejects an undropped donor service definition.
Dropping the donor definition is required even with `overrides`: otherwise
Soong emits two rules for the executable's symbols-install path. The candidate
also selects `PRODUCT_DEXPREOPT_SPEED_APPS += SystemUI`; this produces
fully compiled SystemUI code without changing its APK or animation scales.
The matching image is built and offline-validated, not flashed. The running
phone uses temporary read-only-partition overlays/bind mounts; a reboot
removes them.

The successful build took 10:22 with two jobs. The private candidate on the
build host is `~/logs/aosp17/perf-work/candidate-6cd7127b/super.img`,
1,288,929,640 bytes, SHA256
`6cd7127b0282c71b84151dd255b718f6148f079a141a5df7a0713ae1eb0c6314`.
The unpacked-image audit verifies all 16 V30 hashes, both unchanged donor
clients, the same sensor/radio binaries, unchanged existing APKs/APEX,
SystemUI OAT `compiler-filter=speed`, and both new zero-dimension home RROs.
Besides dates, the system delta is limited to SystemUI.odex and the two RROs;
vendor changes are the pinned performance files. Strict CIL relinking matches
the unchanged packaged policy; HAL-only VINTF passes. Full kernel VINTF
retains the known exit 65. The host boot image is unchanged; the phone's
separate current boot is preserved and is outside this candidate's flash scope.

An ARM64 client probe reproduced error `-3` with the donor server and a positive
handle with the V30 server; release returned 0. During the request, CPU minimum
frequency rose from 960 to 1305.6 MHz, then returned; the maximum stayed at
1305.6 MHz. `sched_boost` changed 0 → 1 → 0. The module is loaded and the
server remains in Enforcing. This establishes working bounded CPU boosts,
not an overall UI or battery-life improvement.

All accepted UI tests check the screen on/unlocked state. The initial
screen-off capture is excluded. Matched Settings/launcher runs did not
establish a consistent frame-rate gain from full AOT compilation or the
restored CPU boost service. Holding GPU minimum at its supported 400 MHz
improved completion-time percentiles but did not reduce skipped frames;
the original 270 MHz minimum and bus settings were restored.

Notification-shade animation does reproduce the reported slowdown: 247
frames, 36.84% jank, p50 38 ms and p95 77 ms, while GPU p95 was 11 ms.
The trace points to Compose measurement/layout, animation callbacks and
allocation/GC work on the SystemUI main thread. Full `speed` compilation
of SystemUI succeeded. After the owner unlocked the phone, three matched
runs (eight shade swipes/BACK cycles each, screen-on/unlocked guards and two
warm-up cycles) gave:

| Metric | Before | After full compilation and restart |
| --- | --- | --- |
| Frames with jank | 36.84% | 12.15% / 12.04% / 12.38% |
| Frame time p50 | 38 ms | 28 / 27 / 25 ms |
| Frame time p95 | 77 ms | 48 / 53 / 42 ms |
| NotificationShade main-thread p95, last 120 frames | 50.85 ms | 24.79 / 24.00 / 24.97 ms |

The improvement repeats; counters still report some late frames. The owner
subsequently confirmed that the interface looks smooth after the runtime
changes. This is owner confirmation on the running phone, not a flash test
of the prepared image or a numerical comparison with A16 ARM32.
This comparison includes the SystemUI process restart; no restart-only control was run. It tests the
runtime change, not the unflashed full image. No A16 numerical frame baseline
is claimed. Animation scales and kernel limits were not changed, GPU/bus
settings are original, and temporary USB stay-awake was restored to 0.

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
5. Apply the pinned `fix_pdmapper_unused_json.py` prebuilt fixup described
   above to the private A17 vendor copy, retaining its original-file backup
   outside the source tree. No vendor binary belongs in this repository.
6. `patch_soong_aosp17.py` supplies the two Go memory environment variables.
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
