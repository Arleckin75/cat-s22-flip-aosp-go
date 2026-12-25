# Hardware notes

These notes were collected on the 32-bit ROM. That ROM now lives only in the
`cat-s22-flip-aosp-go-32` branch; `develop` builds `s22a64` and keeps the shared
services and cover app from `device/cat/s22`.

Facts found on the device with stock V30 kernel 4.9.227 and vendor V30.

## Platform

- 32-bit ARM userspace with 64-bit binder. This is a Treble `a64` target, not
  `arm64`.
- `ro.product.first_api_level=29`, VNDK 30, vendor declares FCM level 4.
- The stock fstab mounts `product` in first-stage mount. The TrebleDroid
  system image carries product inside `system` and ships AOSP's GSI
  `skip_mount.cfg`, which tells first-stage init to skip `/product`. So the
  stock V30 boot image and vendor are used unchanged and super has no
  product partition (tested 2026-11-29: boots, `/product` points to
  `/system/product`). Earlier builds removed the product line from both
  fstabs; that was not needed.
- `/data` is F2FS.

## Early boot steps

[cat-s22.rc](https://github.com/Arleckin75/cat-s22-flip-aosp-go/blob/cat-s22-flip-aosp-go-32/device/cat/s22/cat-s22.rc) replaces TrebleDroid's generic
`rw-system.sh` with the steps this phone needs (found by tracing
`rw-system.sh` on a real boot). Init does them itself; no script runs as
root:

- At `post-fs`: hides the lone `/vendor/etc/audio/audio_policy_configuration.xml`
  (the full one is `/vendor/etc/audio_policy_configuration.xml`) and
  `install-recovery.sh` behind empty tmpfs entries; binds `/persist`; sets
  graphics, composer and USB properties.
- After boot: starts `media.swcodec`, stops `storageproxyd`, and
  [cat-s22-wifi-conf.sh](https://github.com/Arleckin75/cat-s22-flip-aosp-go/blob/cat-s22-flip-aosp-go-32/device/cat/s22/cat-s22-wifi-conf.sh) creates the
  Wi-Fi supplicant configs if missing (user `wifi`, group `system`, domain
  `cat_s22_wifi_conf`).
- **Keymaster: nothing to do.** Earlier builds, like TrebleDroid, bind-mounted
  a copy of `android.hardware.keymaster@3.0-impl-qti.so` with
  `ro.build.version.release/security_patch` renamed to `ro.keymaster.xxx.*`
  and set those to the boot image's values (Android 11, 2022-06-01). On this
  phone that had no effect (checked 2026-12-03): only the keymaster 4.0 HAL
  is registered (`lshal`), no process loads the 3.0 library, and
  `libqtikeymaster4.so` reads `ro.build.version.*` itself; the bionic
  redirect to `ro.keymaster.*` applies only to processes named in a
  `debug.phh.props.*=keymaster` property, and none is set. The keymaster has
  always seen this build's own Android version and patch level, so dropping
  the step changes nothing for existing keys.

## Bluetooth audio

The stock V30 Bluetooth audio HAL expects Qualcomm's Bluetooth stack. With
the AOSP stack it pairs with Pixel Buds 2a but audio stays on the speaker
(tested 2026-11-29). `persist.bluetooth.system_audio_hal.enabled=true` selects
the system provider `IBluetoothAudioProviderFactory/sysbta` instead.

[bluetooth/](https://github.com/Arleckin75/cat-s22-flip-aosp-go/blob/cat-s22-flip-aosp-go-32/device/cat/s22/bluetooth) builds the provider and audio-session
libraries from `hardware/interfaces/bluetooth/audio`, the legacy audio module
from `packages/modules/Bluetooth/system/audio_bluetooth_hw`, and HIDL audio
wrappers from `hardware/interfaces/audio/core/all-versions/default`. Own
patches expose those original sources and select `/sysbta` and configuration
under `/system/etc` only for these modules. Vendor builds retain their
original instance and paths. The LE/HFP configuration data and generated
schemas also come from AOSP, not from TrebleDroid.
The replaced TrebleDroid audio-module, service and schema-install targets are
disabled by a small patch to avoid duplicate rules for the preserved filenames.

The project's service registers the AIDL provider and the HIDL audio factories
in one process: both sides must share the same audio-session library. Its
executable path and init service name stay unchanged for the existing SELinux
policy. Own policy XML retains the previous A2DP and hearing-aid ports,
sample rates and routes. Stock vendor and boot files are unchanged.

The replacement built on 2026-11-29 and passed the offline VINTF compatibility
check with stock V30; tested super SHA-256:
`2828c9c7f88e04e7cb6a5509f9f7d4401a8b4f6a3641ca318b79da259577392c`.
On the phone the smoke test passed, user data unlocked, and all `/sysbta`
factories and the new libraries loaded. The user confirmed A2DP playback with
Pixel Buds 2a (AAC, 44.1 kHz) and speaker playback after disconnecting them.
The audio log reports a successful stream start and AudioFlinger writes frames
to the A2DP output. Calls, the Bluetooth microphone and LE Audio were not tested.

An early boot audit entry denied `hal_audio_sysbta` a read of
`ro.hardware.audio.sysbta`. A service restart with continuous logging identified
the name. AOSP's `libhardware` probes it before loading the default audio module.
The platform property contexts label the general `ro.hardware.` prefix as
`vendor_default_prop`, with exact `exported_default_prop` exceptions for the
other audio modules, but no exception for sysbta.

The device's `sepolicy/property_contexts` adds the corresponding exact string
label for sysbta. It sets no value and adds no allow rules. The fix built and
passed offline VINTF compatibility; tested super SHA-256:
`36e0819bb7dae3f416cb200e654e692b91f6a83050de4d59884cd1f63cd67652`.
The ten Bluetooth binaries and four SELinux CIL files are byte-identical to
the previous image. After flashing, `getprop -Z` confirmed the exact label;
the early boot capture, root boot snapshot and playback capture contained no
`hal_audio_sysbta` denials or denied lookups of that property. The audio module
was loaded, the smoke test passed, user data unlocked, and the user confirmed
Pixel Buds A2DP playback again. The startup denial is fixed. Speaker playback
after disconnecting was tested on `2828c9c7…` and not repeated for this label
fix. Other domains can still have unrelated denials.

## Offline charging

[charger/](https://github.com/Arleckin75/cat-s22-flip-aosp-go/blob/cat-s22-flip-aosp-go-32/device/cat/s22/charger) replaces TrebleDroid's init file and
Pixel animation resources. The executable is AOSP's `/system/bin/charger`;
the battery and failure images are unchanged AOSP `system/core/healthd` assets.
Own animation configuration uses all six 120x186 frames with 750 ms timings,
three cycles and a percentage below the battery on the 480x640 main display.
The percentage atlas reuses this project's existing Roboto bitmap glyphs
(`cover/cover_font.h`, Apache-2.0), enlarged by two; its provenance is in
`charger/NOTICE`, also installed alongside the resources. It has no images
or font data from the TrebleDroid charger bundle.

The init service keeps the previous executable, UID, groups, capabilities and
SELinux domain. V30 has no `/vendor/etc/init/charger` fragment to import;
the unused MediaTek actions are omitted. A small patch disables the old
resource bundle for product device `s22` so its animation descriptor cannot
conflict with the project's own file. Other products retain the old bundle.

Before the change, a manual power-off with USB disconnected followed by cable
insertion showed the bootloader-unlocked warning and CAT logo, then 100% for
a short time. The battery level recorded before shutdown was also 100%.
A short power-key press brought the percentage/battery back. Adb/fastboot were
initially unavailable; a later read-only adb capture returned
`ro.bootmode=unknown` without root access, then adb became unavailable again.
The charging screen was observed visually, without a confirmed charger-mode
property. The warning and CAT logo precede the charger
UI; this system-only resource change does not replace the stock boot chain.

The replacement built on 2026-11-29 and passed packaging round-trip and offline
VINTF checks. Tested super SHA-256:
`8081a4bf0fcd35b28ec65785babc9580baf6cbf71f10febb435771dc279533eb`.
The packaged assets match the sources and the old TrebleDroid images are absent.
The regular Android smoke test and PIN unlock passed. The user powered off
manually with USB disconnected and reconnected it with the lid open. A photo
was inspected: the new AOSP battery and readable 99% below it fit the screen.
The user confirmed wake by a short power press and return to Android by holding
power; adb also confirmed Android booted again, with SELinux enforcing and no
crash entries. Battery level was 99% before and after this short test, with the
health service reporting CHARGING. Charge-level increase/rate, low-battery
frames and the failure image were not tested on the device. The kernel/vendor
charging controls are unchanged.

## Lid (hall sensor)

- On the stock V30 kernel the input device `hall_sensor` advertises `SW_LID`
  but **never reports it**. The ROM's 4.19 kernel has its own driver: the
  device is `s22_lid` and reports `SW_LID` on every change.
- The ROM's services read `/sys/devices/virtual/switch_hall/hall_switch/state`:
  `1` = open (`hall far` in dmesg), `0` = closed (`hall near`). Every change
  also comes with a kernel uevent.
- The kernel itself blanks and unblanks the main panel with the lid, so no
  userspace help is needed for that.
- The cover app answers a ringing call when the lid opens and, if enabled,
  ends the call when it closes (Settings → Display → Custom screen → Lid;
  answering is on by default, ending off). It listens to the same uevents
  through `UEventObserver`; [cat_cover.te](https://github.com/Arleckin75/cat-s22-flip-aosp-go/blob/cat-s22-flip-aosp-go-32/device/cat/s22/sepolicy/cat_cover.te)
  lets `platform_app` receive kernel uevents (receive only: app domains may
  never send them). Answering by opening the lid works on a real call
  (2026-11-13), and ending a call by closing the lid works on a tester's phone
  with a real SIM (builds de84ea5, 4b0949f and d251068); see
  [TESTING.md](TESTING.md).

## Outer (cover) screen

- 128×128 panel on `/dev/graphics/fb2` (SPI, 32 bpp, stride 512; the 4.19
  driver reports RGBA8888, red in the low byte, so `cat_s22_cover` swaps red
  and blue when `red.offset` is 0),
  backlight `/sys/class/leds/lcd-backlight2/brightness`.
- The mdss driver **ignores brightness 0 while the panel is unblanked**. The
  backlight only goes dark after `FBIOBLANK FB_BLANK_POWERDOWN` (or
  `echo 4 > /sys/class/graphics/fb2/blank`).
- Drawing over SPI needs the CPU awake: the service holds a self-expiring
  wakelock (`cat_s22_cover`, 3 s, renewed on every frame).
- `cat_s22_cover` ([cover/cover.c](../device/cat/s22/cover/cover.c)) is a
  small native service, no polling: it waits on hall uevents, on messages
  from the companion app and on the input devices that report the
  volume keys (`qpnp_pon` for down, `gpio_keys` for up). With the lid closed a
  volume key press lights the screen for the configured time, as on stock;
  the devices are read, not grabbed, so Android still gets the keys.
  - All of these are waited on with `epoll` and `EPOLLWAKEUP`. With plain
    `poll()` a call or key press that woke the phone from suspend could let it
    suspend again before the service ran, and the cover stayed dark. The lid
    state is also re-read on every pass.
  - The service logs to logcat under the tag `CatS22CoverSvc`
    (`adb logcat -s CatS22CoverSvc`): lid, volume key, call and screen on/off. It draws with Roboto glyphs baked in at build
  time ([tools/gen_cover_font.py](../tools/gen_cover_font.py)).
  - Lid closes: clock, date, signal/Wi-Fi/battery, missed calls and unread SMS
    (or the operator) for the configured time.
  - A new missed call or SMS while the lid is closed wakes the screen.
  - A ringing or active call keeps it on with the name or number and a timer.
  - Brightness follows a day/night schedule.
- `CatS22Cover` ([CoverApp](../device/cat/s22/CoverApp), package
  `cats22.cover`, system_ext, persistent) reads call state, the call log, SMS
  and contacts, and keeps `config.txt` and `state.txt` in
  `/data/user_de/0/cats22.cover/files` (the saved copy has no names, numbers or
  message text; the wallpaper is kept in `/data/user/0/cats22.cover/files` and
  appears only after the first unlock). It sends both to the service over
  the init socket `/dev/socket/cat_s22_cover` (`SOCK_SEQPACKET`, one message
  per update: first line `config` or `state`, then the key=value lines;
  [CoverLink.java](../device/cat/s22/CoverApp/src/cats22/cover/CoverLink.java)).
  The connection stays open; when the service restarts, the app reconnects
  within 2 s and sends both again. The service runs as `system` and cannot
  read the app's private files. It also provides the settings page
  under Settings → Display → Custom screen (on/off, duration, brightness,
  night hours, what to show). Its permissions are pre-granted through
  `default-permissions-cat-cover.xml`. Nothing leaves the phone.
- Notes found while testing:
  - CallLogProvider notifies `content://call_log`, not `.../calls`.
  - The SMS provider notifies when it creates a thread, before the message
    row exists, so the app re-counts 0.5 s after the last notification.
- **App cards.** One app chosen in the settings can draw on the panel. Its
  service handles `cats22.cover.action.CARD_CLIENT` and requires the signature
  permission `cats22.cover.permission.BIND_CARD`; its signing certificate is
  pinned when it is chosen.
  [CardHost.java](../device/cat/s22/CoverApp/src/cats22/cover/CardHost.java)
  binds to it, documents the `Messenger` messages (lid, key, a 128×128 RGB565
  picture with a lifetime) and forwards the picture as a `card` message. Calls
  and new missed calls or SMS take precedence.
- **Cover cards** ([CoverCards](../device/cat/s22/CoverCards)) is the
  preinstalled app of this kind, disabled until the user enables it. Its only
  network use is the optional weather card (city name and coordinates to
  Open-Meteo, after consent).
- Preview without the panel: `cat_s22_cover --dir DIR --preview out.raw`
  (reads `config.txt` and `state.txt` from DIR).
- Turn the service off completely with `setprop persist.cat.s22.outer 0`.

## Keypad

- `cat_s22_keypad` grabs `soc:matrix_keypad` (debounced by the kernel; the
  service adds no time filter) and re-emits the events
  through a virtual `Cat_Keypad_Clean` device. It uses AOSP's `Generic.kl`:
  the stock CAT layout names keycodes AOSP does not have (`PTT`, `MICMUTE`),
  so Android rejected it as a whole and fell back to `Generic.kl` anyway.
  Stopping it (`setprop persist.cat.s22.keypad 0`) gives back the raw device.
- Keypad backlight: LED `/sys/class/leds/keyboard_light` (0–255). The lights
  HAL (`lights-service.qti`) has no BUTTONS/KEYBOARD light, so the framework
  cannot drive it. `cat_s22_keylight`
  ([keylight.c](../device/cat/s22/keylight.c)) lights it only while the lid is
  open **and** the main panel is powered. The lid comes from `switch_hall`
  uevents and the panel from mdss `/sys/class/graphics/fb0/show_blank_event`
  (`panel_power_on = N`, sysfs-notified), so there is no polling.
  `--brightness N` sets the level (default 255). Toggle with
  `setprop persist.cat.s22.keylight 0|1`.
- The speaker key (`KEY_MICMUTE`) sends Tab on a short press and Menu on a
  long press (upstream behaviour).
- The programmable key (CAT "PTT", `KEY_NUMERIC_B`) has no Android keycode.
  `cat_s22_keypad` sends a short press as `KEY_MACRO1` and a press longer than
  0.5 s as `KEY_MACRO2`. A frameworks/base patch makes PhoneWindowManager
  broadcast both to the cover app (whatever has focus, also with the screen
  off), which runs the action picked in Settings → Display → Custom screen →
  Programmable key: sound/vibrate/silent cycle (default for a press),
  flashlight (default for press and hold), camera or nothing.

## IMS

- `org.codeaurora.ims` is the stock V30 app, unchanged and still signed by
  CAT, installed as a privileged app (`device/cat/s22/ims/Android.bp`).
  `scripts/install-device.py` copies it from your V30 `system.img` together
  with what it loads: `qti-telephony-hidl-wrapper` and `qti-telephony-utils`
  (system_ext), `ims-ext-common` (product, from V30 `product.img`), their
  library declarations, and the video-call JNI libraries
  `libimsmedia_jni.so` and `libimscamera_jni.so`.
- The app calls `com.mmax.common.OsLock.isTMobile()`, a class that exists only
  in CAT's modified framework. The frameworks/base patch
  `0058-Add-com.mmax.common.OsLock-...` adds this project's own stub that
  always returns `false`; it is marked `@UnsupportedAppUsage` so the hidden-API
  check lets the CAT-signed app call it. Without it the app crashes at start.
- Earlier builds used a modified copy from a third-party repository with no
  license (libraries merged in, the stub added inside the APK, re-signed). The
  stock app gives the same results (tested 2026-11-29).
- The privileged-permission allowlist is generated from the APK's requested
  permissions; without it, `system_server` aborts at boot.
- V30's vendor `seapp_contexts` labels it `vendor_qtelephony`. Android 15 and
  later reject that for an app on `system`, so
  [sepolicy/seapp_contexts](https://github.com/Arleckin75/cat-s22-flip-aosp-go/blob/cat-s22-flip-aosp-go-32/device/cat/s22/sepolicy/seapp_contexts) maps
  it to `priv_app`. The binder rules toward `rild` are kept narrow.
- Tested on A1 Bulgaria (2026-11-13, see [TESTING.md](TESTING.md)): IMS
  registers over LTE, VoLTE calls work both ways with HD voice, VoWiFi works
  while on the mobile network (not in airplane mode). SMS go over CS: over
  IMS the network does not answer for about a minute. Other carriers are not
  tested.

## Call answered vibration

- As on the stock firmware, the phone vibrates once briefly (80 ms) when the
  other side answers an outgoing call: the cover app
  ([AnswerVibration.java](../device/cat/s22/CoverApp/src/cats22/cover/AnswerVibration.java))
  watches the precise call state and vibrates when the foreground call goes
  from dialing or alerting to active. Incoming calls do not vibrate. A
  voicemail or answering machine also counts as an answer.
- Switch: Settings → Display → Custom screen → Calls → Vibrate when answered
  (on by default). `READ_PRECISE_PHONE_STATE` comes from the platform
  certificate; the listener is separate from the cover screen's call state,
  so if it fails only the vibration stops.
- Tested 2026-12-03 on A1 Bulgaria: one short vibration when an outgoing
  VoLTE call was answered.

## Camera

- The camera app is AOSP `Camera2` (open source). The stock CAT camera is no
  longer used: it could not be redistributed.
- Tested 2026-11-29 on the stock V30 camera HAL: photo with the main and the
  front camera, 1080p video with sound, flash (fires; it does not go through
  the `flashlight` LED class). The photo viewfinder fills the 480×640 screen;
  while recording video the 16:9 picture has bars at the sides.
- Photos are saved to `Pictures/`, videos to `Movies/`.

## Memory profile

- The phone is an Android Go device: the stock V30 vendor already sets
  `ro.config.low_ram=true`.
- [go_profile.mk](https://github.com/Arleckin75/cat-s22-flip-aosp-go/blob/cat-s22-flip-aosp-go-32/device/cat/s22/go_profile.mk) adds the rest of the AOSP Go
  profile that `go_defaults_common.mk` would put on vendor: Java heap
  256m/128m instead of V30's 512m/196m, Go LMK tuning, leaner debug info,
  the Go launcher (`Launcher3QuickStepGo`; Android 17 uses Lawnchair, see
  [AOSP17.md](AOSP17.md)) and the `android.hardware.ram.low` feature. It also removes unused preinstalled apps through
  [Android.mk](../device/cat/s22/Android.mk).
- system_server is compiled `speed-profile` either way. Soong uses that
  filter for system_server jars that ship a profile, so Go's
  `PRODUCT_SYSTEM_SERVER_COMPILER_FILTER` would change nothing and is left
  unset.
- lmkd uses PSI (`ro.lmk.use_psi=true`, overriding V30's `false`). The 4.9
  kernel provides `/proc/pressure/*`. lmkd's BPF memevent listener is not
  supported on 4.9 and logs an error, which is harmless.
- Android 15 and later honour `LOCAL_OVERRIDES_MODULES` only on EXECUTABLES,
  SHARED_LIBRARIES and ETC modules. After you change the list, run
  `m installclean`, or stale apps stay in the image.
- Memory test (reboot, wait 300 s, open camera, browser, Settings, Gallery,
  Contacts, Dialer, Messaging and Calendar one after another, after
  background dexopt), measured on the Android 15 base of this build: memory
  stalls 0.61/0.32 s, stalls during boot and the first 300 s 0.46 s, zram use
  52 MB, MemAvailable 957 MB, no kills, all apps survived. Not repeated on
  Android 16 yet. The CAT camera takes about 1.7 s to open.

## Small screen (480×640, 170 dpi)

- Density is 170 dpi (about 452×602 dp). Stock used 240 dpi with layouts
  made for it; Android 16 layouts squeezed at 200 dpi: the PIN pad clipped its
  digits and many menus overlapped.

- The phone has hardware Back/Home/Recents keys.
  - The on-screen bar is off: AOSP's default `config_showNavigationBar` is
    `false` and nothing overrides it. TrebleDroid's property handler that
    turned it on (`persist.sys.phh.mainkeys`) is no longer installed.
  - Launcher3 since Android 15 also draws the navigation buttons itself in its
    taskbar window (navbar unification, a read-only aconfig flag). The
    Launcher3 patch draws them only when the window manager reports a
    navigation bar. The Lawnchair patch does the same on Android 17.
- Own boot and shutdown animations, 480×640 at 25 fps
  ([bootanimation/](../device/cat/s22/bootanimation)): diagonal colour bands
  with an outlined "AOSP 16 Go", then a looping highlight; the shutdown
  animation fades to black. The frames (`boot/`, `shutdown/`) are drawn by
  [make_bootanimation.py](../device/cat/s22/bootanimation/make_bootanimation.py)
  (Pillow, Roboto); the build packs them into uncompressed zips with
  `soong_zip` (genrules in `Android.bp`) and installs them to
  `/product/media`. No zip is kept in the repository. AOSP's built-in
  "android" logo is 512 px wide, wider than this panel.
  [scripts/make-bootanimation.py](../scripts/make-bootanimation.py) can still
  rescale any other zip to 480×640.
- After every boot the CatS22Cover app
  ([DeviceDefaults.java](../device/cat/s22/CoverApp/src/cats22/cover/DeviceDefaults.java))
  sets the power key to end calls and, if Messaging is the SMS app, grants it
  `RECEIVE_WAP_PUSH` and `READ_CELL_BROADCASTS` when missing (issue #1). Once:
  single-line lock-screen clock; builds before 2026-12-03 recorded this in
  `persist.cat.s22.ui_defaults`, which the app still honours. The platform
  certificate gives it `WRITE_SECURE_SETTINGS` and
  `GRANT_RUNTIME_PERMISSIONS`. It no longer sets the Launcher3 home grid.

## WebView

- Since Android 15, `WebViewUpdateServiceImpl2` takes the first
  `availableByDefault` provider in `config_webview_packages.xml` as the
  default and, unless the user chose another, uses only that one (`isFallback`
  no longer matters). TrebleDroid's `HighPriorityMisc` overlay listed Google
  WebView first, so on an AOSP build without it no WebView loaded at all
  (`WebViewPackageMissingException`). This project's framework overlay
  (`device/cat/s22/overlay/framework`) lists only the AOSP WebView. On an older
  build, select it by hand:
  `cmd webviewupdate set-webview-implementation com.android.webview`.

## Development-build caveats

The product includes only `device/cat/s22/sepolicy`, without
`device/phh/treble/sepolicy`. The replacement passed offline checks and was
tested on the phone on 2026-11-29 (see below). Its rules describe the S22's
actual interfaces:

- the system Bluetooth audio HAL retains `hal_audio_sysbta`, its executable
  label and the `/sysbta` service label; HAL setup follows AOSP's public-domain
  `system/sepolicy/vendor/hal_audio_default.te` (see AOSP `system/sepolicy/NOTICE`);
- V30 Keymaster/TEE retain read access to `default_prop` (kept from the time
  of the `ro.keymaster.*` properties, which are no longer set);
  Keymaster/Gatekeeper retain legacy system-property reads;
- `system_app` (QcRilAm's actual domain on this phone) can reach the V30
  telephony HIDL service and exchange Binder callbacks with `rild`; existing
  IMS `priv_app` rules and `qti.ims.ext` labeling remain;
- the root Bluetooth-firmware mount keeps the V30 `bt_firmware_file` label;
  init can bind the system USB-audio policy onto its vendor path, with both
  files labeled `vendor_configs_file`; the sensor HAL can use framework FDs.

The separate `qcrilam_app` domain is unused because this QcRilAm build shares
the system UID. Rules for removed phh helpers and other vendors are omitted.
The empty `/sec_storage` and `/efs` root directories from the generic board
are no longer created: V30's init/fstab does not use them. The real S22
`/bt_firmware` and `/persist` mount points remain.
AOSP already supplies charger input/graphics/suspend permissions, and V30's
vendor policy supplies TEE RPMB access. Neither policy is copied into the
device directory. The existing cover-event and IMS rules are unchanged.

Candidate super SHA-256:
`5cc506de1aae1233608d6995e544b75667d370fa4ab62c3ab9d8c7345d135447`.
The branch package passed sparse round-trip and VINTF checks. The new policy
links with the actual V30 vendor CIL; 27 critical access paths remain allowed.
Only AOSP `su` is permissive in the combined policy (previously also phhsu,
tkcore and ueventd). The binaries, apps and early script are unchanged;
installed-file differences are six system_ext SELinux files and three build
timestamps. Packaged policy files and vendor CIL match the offline checks.

File-context compilation and the platform/system_ext/product app-context
checks pass against the combined policy. Standalone AOSP 16 `checkseapp`
rejects V30's unchanged `imshelper_app_data_file` declaration for lacking
`app_data_file_type`; the same rejection occurs with the previous tested
policy. Vendor is unchanged.

On the phone: boot and smoke test passed, PIN unlock worked, the Bluetooth
audio service ran in `hal_audio_sysbta` and Pixel Buds A2DP playback was
heard. The set of SELinux denials during boot (source, target, class) was the
same as with the previous policy; most are stock vendor services touching the
Qualcomm `diag` device. Not checked with this policy: cover screen by hand,
offline charging, calls and IMS (no SIM).

- The native services have their own domains and users (2026-12-03):
  `cat_s22_keypad` (user `input`, groups `input uhid`), `cat_s22_keylight`
  (`system`), `cat_s22_cover` (`system`, groups `graphics input wakelock`,
  `BLOCK_SUSPEND`) and `cat_s22_atel_ready` (`radio`). Types that exist only
  in the V30 vendor policy (`sysfs_kb_light`, `sysfs_battery_supply`,
  `sysfs_graphics`) are declared by the same name in `cat_vendor.te`. The
  cover backlight node gets its own label (`sysfs_cat_cover_backlight`) by
  `restorecon` on boot. Apps run with MLS categories, so the cover socket is
  an `mlstrustedobject` and the service an `mlstrustedsubject`.
- Nothing of this device runs in the `su` domain any more: the boot steps
  are init commands, the Wi-Fi config script has its own domain
  (`cat_s22_wifi_conf`, user `wifi`), and the settings defaults moved into
  the CatS22Cover app.
- `SELINUX_IGNORE_NEVERALLOWS` retains its existing development setting;
  removing it and auditing release-build constraints are separate work.
- There are no Google apps.
