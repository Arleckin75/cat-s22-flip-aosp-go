# Android 17 bring-up for s22a64

## Cover cards in Material 3 Expressive, 0.7, December 25

Grouped rows in rounded containers, custom Material switches, round tonal
arrows, a pill page indicator and `system_*` dynamic colours in both themes,
drawn with framework preferences and XML only; `minSdk` is now 34. A preview
copy under another package name ran on the owner's phone: dark and light
themes, keypad focus down the list and up to the arrows, no crash; then it was
removed. The release-signed 0.7 was then installed over 0.6 without flashing:
both services bound, settings kept, no crash. Not checked: the dialogs, the
cover display. Images from `.25.07` on include 0.7.

## Lawnchair replaces Launcher3, `.25.06`, December 25

Lawnchair v16.0.0-beta1.0 (`e4b88352`) is the only launcher and the recents
provider. `CatS22Lawnchair` is a platform-signed privileged app in
`system_ext` that overrides Launcher3; `privapp-permissions-lawnchair.xml`
lists its 14 privileged permissions (a missing one stops the boot), and the
`CatS22A64RecentsOverlay` RRO points `config_recentsComponentName` at it. The
former `CatS22A64LauncherOverlay` is gone, and Cover app no longer sets the
Launcher3 grid.

Build the APK yourself (JDK 21, Android SDK) and import it before the ROM:

```bash
git clone --recurse-submodules --branch v16.0.0-beta1.0 https://github.com/LawnchairLauncher/lawnchair
cd lawnchair && git apply <this repo>/patches/lawnchair/*.patch
./gradlew clean assembleLawnWithQuickstepGithubRelease --no-build-cache -Pksp.incremental=false -Pkotlin.incremental=false
python3 <this repo>/scripts/s22a64/s22a64_install_lawnchair.py <apk> <aosp tree>
```

Upstream asks for Android platform 37.2; this build used 37.1
(`minorApiLevel = 1` in `build.gradle`, not part of the patch). Build from
clean: an incremental rebuild gave an APK that crashed with
`NoSuchFieldError $stable`.

The patch sets the Go defaults (no dock search bar, At a Glance, live
information, suggestions or wide search; opaque drawer; four rows under 640 dp;
arm64 only) and stops the taskbar from drawing navigation buttons on a phone
without a navigation bar.

On the owner's phone, flashing only `super` kept the data. The smoke test
passed with no crash; SystemUI binds Lawnchair's recents service; the recents
key, quick switch, swipe to close and opening a card work over adb, and the
owner confirmed the hardware keys and closing the lid on the recents screen.
Lawnchair PSS: 52 MB idle, 65 MB in recents, 63 MB after use (Launcher3 alone
used about 57 MB). Not checked: a clean install, battery use, Clear all, and
the Android 16 desktop, bubble, split-screen and picture-in-picture interfaces
whose signatures differ in Android 17. An update from an older build loses the
Launcher3 home layout.

## Tester package `.25.07`, December 25

Signed `user` `.25.07` is built from the Lawnchair and Cover cards 0.7 sources;
boot and dtbo are those of `.25.02`. Signature, image and full VINTF checks, the
installer tests and the archive audit pass. Neither the build nor the package's
three modes was run on a phone. Updating from a Launcher3 build loses the home
screen layout.

## Tester package `.25.02`, December 25

Signed `user` `.25.02` contains Cover cards 0.6; boot and dtbo are those of
`.25.01`. Signature, image, full VINTF, installer tests and archive checks pass.
Neither the build nor the package's three modes has been run on a phone.

## Card order as one row in Cover cards, 0.6, December 25

The "Earlier" and "Later" rows looked like page navigation, next to the preview
arrows that do turn the pages. One "Card order" row replaces them: it shows the
card's position and opens a list to choose another.

The APK, signed with the release key of the ROM, was installed over 0.5 on the
owner's phone without flashing. The list opens, moving the timer to second place
and back works, no crash. Not checked: the keypad and the outer screen. No image
with 0.6 has been built.

## Cover cards screen in the Settings style, 0.5, December 25

The app built its screen from loose buttons, switches and spinners, unlike the
rest of the system. It now uses framework preferences, as the Custom screen page
does; the preview and its arrows stay as the list header. The functions are the
same. The Russian strings use the current page name, «Настраиваемый экран».

The APK, signed with the release key of the ROM, was installed over the
preinstalled 0.4 on the owner's `.25.01` phone: no flashing, permissions kept,
both services bound, no crash. A test copy was used to check the timer, weather
and all-cards pages, the duration dialog and reaching the arrows from the
keypad. Not checked: the city and app choice dialogs, notification cards. No
image with 0.5 has been built.

## Title bar and battery temperature, `.25.01`, December 25

Signed `user` `.25.01` with kernel #18 was installed on the owner's phone by
writing `boot`, `dtbo`, `recovery` and `super`; data was kept.

- The Android 16 framework fix for content hidden under a non-overlay action bar
  had not been carried over to Android 17. It is now
  `patches/aosp17/frameworks-base/0008`. Emergency information was checked after
  scrolling down and back; the Custom screen and Cover cards pages show no
  doubled gap.
- The kernel used Qualcomm's QRD-215 battery thermistor table. The stock V30
  kernel contains a CAT table instead, as found by
  [axelwar716](https://github.com/axelwar716/cat-shit22-kernel); the Qualcomm one
  reads high above about 30 °C. The device tree's warm limit, 60 °C, is back to
  the stock 45 °C. The table is in `boot` and the limit in `dtbo`: flash them
  together, or charging is only reduced at a real 60 °C.
- Checked: boot, Enforcing, empty crash buffer, cover and keypad services.
  Not checked: readings above 30 °C, charging, the charging limit, the outer
  screen with the lid closed, recovery.

## Cover cards app, off by default, `.24.05`, December 24

Signed `user` `.24.05` (`super` only, data kept).

- [`CoverCards`](../device/cat/s22/CoverCards) is preinstalled: cards for the
  outer screen (timer, notifications, song title, weather, a face, a big
  clock). The card order, showing time, programmable-key trigger and "show
  once" or "continuous" playback are settable. The pictures are our own.
- It is **disabled by default**. The cover app disables it once as "disabled by
  the user", so Settings > Apps lists it and can enable it. Choosing it under
  Settings > Display > Custom screen > Cards from an app asks first and enables
  it only after a yes.
- Weather is off until the user enters a city and agrees; then only the city
  name and its coordinates go to [Open-Meteo](https://open-meteo.com/)
  (data under CC BY 4.0). The app has no analytics.

Checked on the phone: disabled after boot; the question appears, Cancel keeps
the app disabled, Enable enables it, opens it and the cover app binds to it; no
crashes. Not checked: enabling from Settings > Apps, the `.24.05` cards on the
outer screen, the timer alarm. Known: if the app was chosen earlier and then
disabled, the settings row still shows its name.

## Outer-screen colors, app cards and two Settings crashes, `.24.04`, December 24

Signed `user` `.24.04` (`super` only, data kept).

- The 4.19 `fb2` panel declares RGBA8888 (red in the low byte), while
  `cat_s22_cover` draws 0xAARRGGBB, so red and blue were swapped on the outer
  screen. The service now swaps them when the panel reports `red.offset` 0.
- With the expressive design off, two Settings screens used expressive layouts
  without their theme attributes. `frameworks-base/0006` gives the language
  list layout those styles (Language & region crashed). `frameworks-base/0007`
  makes `ExpandablePreference` use the plain row, for notification category
  groups; that crash was found in the code and not reproduced before the fix.
  Other kinds of expressive-design failures were not searched for.
- **App cards:** Settings > Display > Custom screen > App cards lets the user
  pick one app that offers `cats22.cover.action.CARD_CLIENT` to draw on the
  outer screen (see [hardware notes](HARDWARE.md#outer-cover-screen)). The
  programmable key has a matching **Card app** action.

Checked on the phone: boot, Enforcing, services, Language & region, the
notification groups of one app (opened and expanded), a song card from a
private test app and, by the owner, its colors. Not checked: the programmable
key action, notification cards, calls.

## Status bar hiding and the Custom screen page, `.22.02`, December 22

Signed `user` `.22.02` (`super` only, data kept) restores the old
`policy_control` immersive mode. Framework patch
`frameworks-base/0005-Restore-policy-control-immersive-mode.patch`, written by
Asher Rose, changes `DisplayPolicy` only: on the default display it adds the
types named by `immersive.full`, `immersive.status` and `immersive.navigation`
(same matching as AOSP 11: `*`, `apps`, package names, `-` exclusions, a later
pair replaces the earlier one for its bars) to the forcibly hidden bar types.
The keyguard, the notification shade and split-screen keep their bars, and an
edge swipe shows them for a moment. Android sees one display; the cover display
is driven by `cat_s22_cover`, so the patch cannot touch it.

The cover app's settings page is now called **Custom screen** (it also holds the
lid, glove mode and key settings). Its new **Status bar** group has a switch
and an **Apps** list of installed apps with icons and an **All apps** switch; it
writes `immersive.status=...` to `policy_control`. A value set by hand with adb
is never overwritten: the switch is disabled with a note.

Checked on the phone: the bar disappears in the chosen apps only, an edge swipe
shows it, `*` hides it everywhere, the shade and the home screen keep their
behaviour, the choice and the setting survive a reboot, a hand-written value is
left alone, no crashes. Not checked: the Russian text on the page (the phone
UI was English), apps installed or removed after choosing, the cover display and
the lid, the lock screen (none is set on the phone), split-screen and the
navigation bar (the screen has none). The private tester package `.22.02` contains this build; its three modes were not
run on a phone.

## Expressive Settings design off, `.21.02`, December 21

Signed `user` `.21.02` is `.19.03` with the expressive Settings design turned
off by the `build/release` patch (kernel #17, framework and `boot` are the
same). Its `super` was flashed over a diagnostic `.21.01` on the owner's phone
with data kept; boot, Enforcing, release keys, data and services were checked.
The owner has not yet judged how Settings looks and feels. The measurements are
in the [performance notes](#performance-investigation-20-21-december-2026).
The private tester package `.21.02` contains this build; its three modes have
not been run on a phone.

## Audit fixes and USB modes, `.19.03`, December 19

Signed `user` `.19.03` was installed on the owner's phone by writing `boot`,
`recovery` and `super`; data was kept.

- MTP/PTP could fail to switch: `androidboot.usbconfigfs=true` made the init
  scripts configure the gadget next to the USB gadget HAL. It is removed from
  the command line. Switching MTP, PTP and back, and copying a file, passed.
- The touch controller is held in reset while the main screen is off (kernel
  build #17); the keypad daemon no longer drops quick repeated presses.
- Recovery's fstab lists `/data`, `/metadata` and `/cache`.
- Call and message text is no longer written to disk. The cover wallpaper is
  in credential storage and appears after the first unlock.
- SELinux: the `vm_bms` denials are gone. Three wakeup sources are labelled,
  but 20 `system_suspend` denials remain on other nodes. `ims` denials on
  `diag_device` were seen; calls were not tested (no SIM).
- The tester installer requires 30% battery and resumes an interrupted
  update. The private `.19.03` tester package contains these fixes; its three
  modes have not been run on a phone.
- The 32-bit product was removed from `device/cat/s22`; the shared daemons,
  cover app and overlays remain.

The owner checked touch after screen off and lid close, the keypad and USB
file copying. Wallpaper before unlock, calls, SMS, tethering, MIDI, recovery
adb, powered-off charging and clean installation were not tested. The kernel
sources of build #17 are kernel repository commit [`e3824b6`](https://github.com/Arleckin75/cat-s22-flip-kernel/commit/e3824b6).

## USB suspend and `.18.03`, December 18

Signed `user` `.18.03` uses kernel #15 (kernel repository commit `8444b13`).
It asks runtime PM to suspend the USB PHY after a cable disconnect and drops
the host role when a WUSB3801 read fails. A tester's hang with the
`78db000.usb` wakeup source held was not reproduced. Signature, image and full
VINTF checks pass, and the data-preserving update with the private package
passed on the owner's phone. Clean installation was not run.

## VM-BMS charging restoration, December 17

`s22a17.20261217.01` restores the V30 userspace consumer required
by the Q2805/OCV mode. Without it, FIFO samples are not converted into fresh
OCV/current and SOC can remain stale. Hardware OCV updates after suspend and
end-of-charge events do not replace this consumer during ordinary operation.
The physical charging rate has not been established by the indicator diagnosis.

After deploying the public `device/cat/s22a64/battery` module into the prepared
tree, import only the builder-owned V30 input:

```sh
python3 scripts/s22a64/s22a64_install_stock_battery.py \
  --root ~/aosp17 --stock-vendor ~/repro/stock/v30/vendor.img --apply
```

The importer pins the original ARM32 ELF SHA256, rejects changed existing
inputs and symlinked destinations, and writes only the ignored
`battery/stock/vm_bms`. The A17 wrapper requires that hash before Soong.
The prebuilt module keeps ELF dependency checks enabled. A single
`vendor.vm_bms` uses the existing Qualcomm SELinux domain and V30 identity;
`on charger` starts that same service when class main is not started.
Kernel #13, calibration, DTBO and SELinux policy are unchanged. The signed
`user` build, strict checks against the seven actual ARM32 dependencies,
package signature audit, signed-image roundtrip and full VINTF checks pass.
The final EROFS image contains the exact V30 binary and one Android/charger
service. All 18 passive boot checks pass after the super-only update; the data marker
was preserved and SOC rose from 73 to 77%, with owner confirmation on screen.
Powered-off charging: the owner confirmed on 2026-12-18 that it works (no
current/SOC measurements); battery life was not measured. A
nonblocking denial reading the optional VM-BMS debug property remains; the
estimator stayed running. The private tester package uses these same images.

Earlier private tester package **s22a17.20261215.02**, revision `telephony`, includes
the LTE startup fixes and Q2805 2000mAh calibration in both DTB copies and
DTBO, preserving kernel executable #12. Signed `user` images passed signature,
image and full VINTF checks. With A1 BG, the system passed two automatic LTE/IMS
registrations, mobile internet with Wi-Fi off, incoming/outgoing VoLTE with
two-way audio and SMS in both directions over IMS after a super-only flash.
Full package installation, clean installation, four-image update and battery
behavior have **not** been tested on the phone.

Run the single `install-clean.cmd`: modes 1/2 perform a clean installation and
erase data; mode 3 preserves data and accepts exactly `s22a17.20261213.01`–`.05`,
`s22a17.20261214.06`–`.08`, `s22a17.20261215.01` and `.02`. The source signed
framework and security state are checked; unknown builds are refused without
a wipe fallback. Existing ADB/WinUSB and Android/bootloader identity checks
remain enabled. V29/V30 OTA packages are not bundled; the existing stock
downloader is used only when restoration is selected. Other operators and
VoWiFi remain untested. The archive is private.

**English** | [Русский](AOSP17.ru.md)

## LTE startup candidate, December 15

On `.08` with an A1 BG SIM, initial registration stayed on UMTS/HSPA+ with
IMS unavailable. A radio power cycle restored LTE and IMS; an incoming IMS
call then reached ACTIVE with two-way audio confirmed by the owner. Wi-Fi
was explicitly disabled for the final LTE checks. After a diagnostic reboot,
LTE and IMS registered automatically, but only about 66 seconds after the
initial-attach request. The request itself remained pending past the framework
wake-lock timeout. These observations establish a startup problem, not a
permanent fix or a failed audio path.

Patch `hardware-interfaces/0004-Use-legacy-initial-attach-on-S22.patch` selects
the original HIDL initial-attach request only when `ro.product.vendor.device`
is `s22a64` and HAL 1.6 is absent. The donor RIL has distinct original and
1.4/1.5 attach handlers. The candidate preserves the supplied APN, authentication,
both PDP protocols and persistence flag; it uses the existing legacy response
callback. It does not reset the radio or change IMS/carrier settings.

Value-conversion checks passed with native HIDL value stand-ins; compilation
against actual generated HIDL headers and the Android build also passed.
Candidate `s22a17.20261215.01` is built and signed. Independent checks of 152
APKs and 40 APEXes, the actual signed images, super roundtrip and full VINTF
passed. It was flashed super-only with the owner's explicit approval.
The relationship between the pending request and registration delay remains
a hypothesis at this first-candidate stage; the repeat-boot result follows below.

Phone result: the first `.15.01` boot completed the attach request after
64 seconds and registered LTE/IMS, with cellular ping succeeding and Wi-Fi off.
On the repeat boot, the attach request completed in 11 ms but LTE/IMS still
failed to register. Thus the transaction-completion fix does not resolve the
whole startup failure. LTE-only mode did not help; the exact original allowed
network mask was restored. A radio power cycle recovered service temporarily.

Candidate `.15.02` adds
`hardware-lineage-interfaces/0001-Scope-S22-data-selection-to-single-SIM.patch`.
The legacy config 1.0 wrapper normally disables data on every non-selected
advertised radio before enabling the chosen one. Both donor slots are
registered on S22 despite its explicit `ssss` configuration. The candidate
enumerates only the physical radio for `s22a64`/`ssss`, preserving other
products, DSDS and the real config 1.1 backend. Six fake-HAL tests of the
actual method passed; the device-level cross-slot race remains a hypothesis
until `.15.02` is tested. It is built and signed; signature, actual-image,
super roundtrip and full VINTF checks passed. The owner separately approved
its super-only flash, which completed successfully with data preserved.
The exhaustive comparison with `.15.01` found the changed config wrapper,
seven build-property files and the regenerated embedded recovery copy.
The legacy-attach compatibility library, IMS, APNs and SELinux are unchanged.

Phone validation of `.15.02` with A1 BG passed both the post-flash boot and
a subsequent diagnostic reboot, with Wi-Fi disabled throughout. Every logged
selection used modem 0 and radioCount 1. LTE registered 1.334 and 1.516 seconds
after the first data-modem selection; these are not total Android boot times.
The attach requests completed in 23 and 8 ms; IMS registered over WWAN on both
boots. Cellular DNS/ping succeeded 3/3 on each, without airplane mode, network
mode changes or forced radio reconnection after flashing.

The owner then completed an incoming VoLTE call with two-way audio. The
IMS call tracker reached ACTIVE for about 11.8 seconds; no CS fallback or
completed SRVCC was observed, LTE and IMS remained registered afterwards,
and the framework processes stayed running.

A follow-up on the same `.15.02` build confirmed an actual outgoing IMS call:
DIALING, ALERTING, ACTIVE for about 24.5 seconds, then normal disconnect.
The owner confirmed two-way audio. Outgoing SMS completed through
ImsSmsDispatcher with SEND_STATUS_OK (1), reason 0; the owner confirmed receipt
on the other phone. The reply arrived as UNSOL_INCOMING_IMS_SMS, reached the
Messaging app through SMS_DELIVER/SMS_RECEIVED, and was seen on the CAT.
LTE/IMS and the framework processes remained up, with Wi-Fi off. Phone
numbers and message bodies are kept out of public reports.

VoWiFi and other operators were not tested in this session. This validates
the observed A1 BG startup failure fix and the tested call/SMS paths. A private `.15.02` tester archive was subsequently prepared with the exact ten-source
update allowlist above. Full installation/update remain untested; no commit/push was performed.

The exhaustive super filesystem comparison with `.08` found one changed
radio compatibility shared library, seven build-property files (date, version,
fingerprint and UUID only), and the build's embedded `vendor/etc/recovery.img`.
The embedded recovery matches the signed recovery output; no install-recovery
script or flash_recovery init trigger is present. The radio service executable,
donor qcrild/RIL, IMS, APNs and SELinux policy are unchanged. The proposed
diagnostic flash selects only `super`, preserving the phone's boot, recovery,
DTBO and data partitions.

On December 13 the signed production `user` candidate was installed after a
fresh complete V30 restoration and verified Android 11 boot. Actual A17 boot
is confirmed: build `s22a17.20261213.01`, API 37, `user`/`release-keys`,
Enforcing, user unlocked, authenticated non-root ADB. Data is F2FS, metadata
is ext4, and debugfs is absent. Framework, SystemUI and ART hashes match the
independently audited signed images. Standard smoke passed: cover/keypad/keylight,
WebView, Messaging role/permissions/startup and Gallery removal/restore without
system_server restart. The captured crash buffer has no fatal entries; the
smoke's denial filter passed. Telephony was skipped because no SIM is present.
See [release preparation](RELEASE_A17.md) and [clean installation](FLASHING_A17.md).
The product keeps software KeyMint/Gatekeeper; the hardware-key experiment is paused.

Earlier December 14 tester packaging used `.06` with normal-boot kernel #12. The
[common Windows installer](../scripts/aosp17/tester/README.md) restores V30
through the existing stock-restore project, or skips restoration after verifying
already installed V30. It then installs A17 cleanly. English/Russian instructions
and tools are included privately; V29/V30 are downloaded by the existing stock
project only when restoration is selected and the downloads are confirmed. The installed system/kernel
passed boot/smoke. On December 14 the owner confirmed that actual installation
through `install-clean.cmd` was tested and works. OTG remains broken and its
investigation is paused.

## Combined candidate `.08` (2026-12-14, offline checks passed)

This section records the original `.08` system before the December 15 battery
revisions. The current `.15.02` package is described above.

The new private archive packages `.08` with kernel #12 in boot and recovery.
Its single `install-clean.cmd` adds option 3 for data-preserving updates from
known signed `.01–.08`. Source APK/security gates and UPDATE confirmation
precede dtbo/boot/recovery/super writes; no V30 download/restore, vbmeta write,
erase or format occurs. Post-boot checks include the same device and user-data
marker. APK/APEX signing roles and signing metadata match the supported sources.
Simulated failures and all three launcher paths passed. Actual `.08` clean
installation or update have not been tested on a phone.

Signed `user` build `s22a17.20261214.08` combines the binary-flashlight click fix
and Jio HD-indication flag from `develop` commit `124ebd6`. The build passed
in 8:37; signing, independent certificate audit, actual signed-image roundtrip
and full VINTF passed. Actual SystemUI DEX matches the reviewed `.07` fix.
The compiled CarrierConfig APK changes exactly 22 Jio HD flags to true;
all other vendor resource nodes, carrier Java code and assets are unchanged.
IMS, APN, radio, USB, vibrator and policy files checked against `.07` match.

Normal boot and recovery both contain the already tested kernel #12, with
unchanged kernel configuration and DTBO. The normal boot image is byte-identical
to the previously tested #12 boot. No kernel compilation or OTG retest was done.
At that build-preparation stage, the tester ZIP was still `.06`; subsequent
`.08` archives are recorded above. Installation/update acceptance remains
pending. HD indication does not establish IMS registration.

## Tester mobile-network reports (2026-12-13–14)

A tester reports working mobile data and VoLTE on Airtel. On the first boot,
the phone stayed on GSM without LTE registration; LTE appeared after a reboot,
and the tester then confirmed both mobile data and VoLTE. This is an external
report, not a local agent test. The exact build, country, network logs and
whether the first-boot registration issue recurs were not provided.

A second tester reports on December 14 that VoLTE does not seem to work on
Jio in India. No exact build, IMS registration state, network logs or separate
mobile-data result was supplied with this report. These reports establish
different observed results on Airtel and Jio; they do not establish the cause
or general compatibility with either carrier.

The owner subsequently confirmed that Jio calls worked with the same SIM in
the same phone on stock V30, and that this tester has rolled back to stock.
The stock result provides a working baseline. Whether the A17 complaint means
failed calls or a missing HD/VoLTE indicator has not yet been established.
No A17 bugreport has been supplied;
a report from working V30 would provide a comparison baseline. Reinstallation
of A17 has not been requested or authorized.

Static comparison of the builder's V30 images with actual signed `.07` images
found the following (these telephony files also match `.06`):

| Layer | V30 | A17 `.06`/`.07` |
| --- | --- | --- |
| IMS application and Qualcomm support apps | Stock APK code | Different donor APK code; DEX differences verified, beyond signing |
| Radio userspace | ARM32 qcrild/RIL | Different AArch64 qcrild/RIL, plus different IMS native daemons |
| Jio voice configuration | VoLTE enabled; `ims` APN with IPv4/IPv6 | VoLTE enabled; same IMS APN/protocol, with carrier ID matching added |
| Jio HD indication | `config_update_service_status=true` | `config_update_service_status=false` in vendor CarrierConfig for 405840/405854 |

Disassembly of both actual IMS APKs locates this last key in
`ImsServiceStateReceiver.shallShowHDIcon()`, which controls HD notification
display. It is not evidence that IMS registration is disabled. A missing
indicator therefore needs to be distinguished from an actual failed call.
The packaged MBN copy block exists in both init scripts; there is no evidence
yet that the Jio modem profile is missing or incorrectly selected. The A17
installer retains the V30 modem partition. The active profile, effective
carrier configuration and registration/call failure remain runtime questions.
No telephony change or new build was made from this static comparison.

After the comparison, the owner requested enabling the identified HD flag.
Patch `device-xiaomi-mithorium-common/0006` sets
`config_update_service_status=true` in all 22 existing Jio entries (405840,
405854–405874). The global default and other carriers are unchanged. This is
an HD-indication change, not an IMS-registration fix. Candidate `.08` now includes
the change and passed compiled-APK checks; existing `.06`/`.07` images retain
the old value. It has not been installed, and Jio phone behavior remains untested.

## MTP file transfer (2026-12-14, passed)

On installed `.06` with kernel #12, Windows detected the phone and its internal
storage over MTP. A random 4 MiB file was copied PC → phone → PC through
Windows Shell/WPD MTP, with identical SHA-256 on the source, phone and returned
file. ADB was used for state/hash checks and cleanup, not payload transfer.
Only the test-created file/folder was removed from the phone.

Initially spacedesk on the PC immediately requested Android accessory mode,
interrupting MTP. After the owner stopped spacedesk, MTP stayed active and
the roundtrip passed. After the test, spacedesk was restarted as agreed and
again requested accessory mode. This does not test large transfers, microSD, PTP, MIDI,
webcam or USB tethering. OTG remains a separate failed/paused task.

PTP was then tested separately on `.06`/kernel #12. With spacedesk temporarily
stopped, the phone reported `ptp` and Windows detected the pinned S22 as a WPD
camera device (PID 4EE6). A generated JPEG in its own DCIM test folder was
visible and copied phone → PC through Windows Shell/WPD PTP: 1,861,677 bytes,
matching source/phone/returned SHA-256, and successful JPEG decoding at
1920×1080. The Download folder was not exposed in PTP. ADB only staged the
fixture and performed checks/cleanup; that upload is not a PTP transfer test.
Only the fixture was removed, and spacedesk was restarted after the test.
This verifies one JPEG import from internal storage, not batch imports,
microSD or PC-to-phone PTP uploads. MIDI and webcam remain untested.
The owner subsequently reported testing USB tethering; the message did not
specify its result. USB tethering was not retested by the agent.

## Quick Settings flashlight (2026-12-14, candidate ready)

On `.06`, the owner reports that the programmable key turns the flashlight on,
but its Quick Settings tile does not. QSLog records the tile clicks without
new CameraService torch events. SystemUI reports `Binary(false)` with
`defaultLevel=maxLevel=1`. The A17 mapper exposes only `CLICK` for this state,
while the strength-enabled action handler handles `CLICK` only for `Level`.

Patch `frameworks-base/0002` toggles `Binary` on a primary click through the
flashlight repository without opening a strength dialog. The level-capable,
unavailable, monkey-guard and flag-off paths are preserved. Two existing click
tests now expect an on/off transition; another covers `default=max=1`.
An isolated JVM check compiled the actual Kotlin handler with fakes: the baseline
fails exactly the two binary primary-click cases (15 pass), while the fixed
handler passes all 17 cases, including level, unavailable, monkey and legacy
controls. The Android unit tests have not been run. Signed `user` candidate `.07`
passed the build (8:39), signature audit, signed-image roundtrip and full VINTF.
The actual SystemUI APK/DEX changed; services, the cover app/daemon, USB/vibrator
services, vendor policy, ueventd rules and 183 camera files match `.06`.
It has not been installed or tested on the phone. The proposed diagnostic
installation is super only, retaining the installed kernel #12 and user data.
OTG remains paused.

## Programmable key follow-up (2026-12-13, in progress)

The signed `.01` build does not execute the short/long actions selected under
Display > Cover screen. The settings dialog works, the receiver is registered
and its signature permissions are granted. Injected MACRO_1 leaves ringer mode
unchanged; MACRO_2 does not open the selected camera. A17 omitted the project's
working A16 framework patch 0056 and discarded both events. The same routing
is now ported in `patches/aosp17/frameworks-base/0001-*`; patch replay passes.
The build wrapper rejects a missing routing patch. Candidate `.02` has been
built and signed; independent signature audits and actual image/VINTF checks
passed. The packaged services DEX contains the routing action. It has not been
flashed or tested on the phone yet; the installed `.01` still has this defect.

The installed `.01` was also checked through all 15 Cover screen preferences:
all 14 individual values could be changed, survived reopening the activity,
and were restored. The master switch correctly disables display preferences
while leaving lid, call vibration and programmable-key settings available.
Screenshots were inspected after scrolling down and back to the top.
These are UI checks; they do not establish physical brightness changes,
notification rendering, call handling or execution of the broken key actions.

A subsequent physical test on `.01` confirmed cover illumination on lid close,
automatic blanking 10.055 seconds after closure with the 10-second setting,
volume-key wake, and blanking on opening. The owner confirmed the visible
behavior matches stock and the 32-bit A16 build. A second cycle with 5 seconds
blanked 5.047 seconds after closure, confirming that the timeout setting applies.
However, Day = Minimum did not visibly dim the panel. Brightness adjustment is
a known defect in the current A17 build; its cause has not yet been established.
GPIO on/off operations also exist in the exact stock V30 kernel and do not by
themselves explain the difference. The owner confirms that brightness levels
worked on A16_32 with stock V30; levels were not checked on A16_64/4.19.
Historical notes establish that stock rejected zero while the panel was on,
accepted a write/readback of 5, and needed FBIOBLANK POWERDOWN for full blanking.
That workaround remains in cover.c. It is not proof of the cause of the current
level regression. The `.02` framework-key fix does not address brightness.
Day = High and the 10-second timeout were restored after the test.
The master switch was also tested physically: when disabled, neither lid close
nor volume presses lit the cover. The owner confirmed it stayed dark; the switch
was then re-enabled. All original preference values were restored.

A diagnostic `.03` candidate has been built and signed. Independent signature
audits and actual image/VINTF checks passed. The diagnostic string is present
in the service extracted from the actual super image, and its bytes match the
signed target-files archive. The packaged kernel is unchanged. This candidate
was then installed on the project phone by flashing super only for diagnosis,
with data preserved and no V30 detour. Actual `.03` boot and standard smoke
passed: API 37, user/release-keys, Enforcing, user unlocked, all three native
cover/keypad/keylight services running. The installed services.jar matches
the audited programmable-key fix. Direct hashing of the native service is
blocked for the non-root shell; that on-phone hash check is unavailable.
Injected MACRO_1 now changes ringer mode and MACRO_2 starts Camera2. The owner
also confirmed both physical short/long actions. The original NORMAL ringer
mode was restored after testing. The ringer sequence skips vibration:
AudioService reports mHasVibrator=false and VibratorManager has no vibrator IDs.
This is a separate observed failure, not proof of a regression introduced in .03.
With Day = Minimum, the actual service logged requested=8, write_errno=0 and
readback=8; the owner confirmed no visible dimming. At timeout zero was also
written/read successfully. This excludes a failed sysfs write in that cycle,
but does not prove a controller command or physical brightness change.
Day = High was restored; the other original preferences remain in place.
The cover service now reports
the requested level, day/night selection, the result of the sysfs write and a
separate readback. This preserves the existing framebuffer blanking sequence
and does not change controller commands, kernel code or SELinux permissions.
It is diagnostic instrumentation, not a verified physical-brightness fix.

For the next candidate, the owner requested removal of the cover Brightness
section. Its four day/night/time preferences and resources are removed from
source. Saved values are ignored; the native service uses a fixed level of
192 and preserves POWERDOWN followed by zero when blanking. Eleven preferences
remain. This change is installed in `.04`; the top of the settings screen was
visually checked. A complete down/up screenshot sweep of `.04` is still pending.

The missing vibrator was traced to an explicit omission during the original
64-bit vendor bring-up: the Lineage vibrator service sources were unavailable.
The actual qpnp LED driver node and both AOSP vibrator.default libraries exist,
but there is no HAL service or VINTF instance in .03. A source candidate adds
an AIDL v1 bridge to that real AOSP hardware module, running as system in
hal_vibrator_default. Only on/off is advertised; advanced effects return
unsupported for framework fallbacks. Exact labels and ownership cover only
state/duration/activate. In installed `.04`, the service runs as
system/hal_vibrator_default, VibratorManager reports ID 0 and AudioService
reports mHasVibrator=true. The owner confirmed the physical button enters
vibration mode and the motor vibrates. NORMAL ringer mode was restored.

The owner also authorized work on USB port reporting. The next source
candidate selects AOSP's existing `android.hardware.usb@1.0-service`, whose
dual_role_usb backend matches the live WUSB3801 `otg_default` port. The driver
supports coupled host/source and device/sink roles. The intended permissions
allow writing mode while keeping data_role and power_role read-only, so the HAL
does not advertise unsupported independent role combinations.
The port subtree receives AOSP's sysfs_usb label; no role is forced at boot.
A small hardware/interfaces patch prevents an ERROR callback after SUCCESS.
Replay of both hardware/interfaces patches reproduces the full source tree.
Installed `.04` registers USB HAL V1_0, but its init permissions are overridden
by donor ueventd wildcard rules. A follow-up patch places exact canonical CAT
rules after those wildcards: data_role/power_role 0440 root:system, mode 0660
system:system. The ineffective init chmod block is removed. Patch replay and
rule-order checks pass; this follow-up is not installed yet.

USB tethering is separately configured for NCM; the overlay, kernel and
gadget init rules are present, but PC traffic was not tested. WifiDisplayAdapter
is present but off; a Miracast receiver session was not tested. Neither feature
can be inferred from the presence or absence of the USB port HAL. Wired video
output is unconfirmed; the packaged kernel has TYPEC_DP_ALTMODE disabled.

Candidate `s22a17.20261213.04` has now passed the production user build,
release signing, independent APK/APEX audits and validation of the actual
signed images including full VINTF. The three packaged native binaries match
their signed target-files entries; the installed APK resource has exactly
11 preference keys and no brightness/time controls. The unique vibrator
manifest and init script, USB declaration, coupled-role permissions and
SELinux entries are present. Signed boot is byte-identical to installed `.03`.
Super is 1,308,590,440 bytes, SHA256
`43235436aac28c56f5a929ad780a7b9e5fe6cb74a78a48a571918898053b3015`.
With explicit owner approval, `.04` super was flashed without wiping data or
changing boot. Actual boot and standard smoke passed: user/release-keys,
Enforcing, RUNNING_UNLOCKED, all cover services running. Physical vibration
passed as described above. USB roles still report none despite working ADB.
An OTG flash-drive test failed: host num_connects stayed 0, with no enumeration.
Another phone detects the same adapter/drive and offers formatting; formatting
is not required for diagnosing CAT's failure before enumeration.
WUSB3801 IRQ GPIO17 has zero interrupts. Kernel probe sets IRQ_NOAUTOEN but
never enables the registered IRQ on either successful exit. A minimal kernel
fix enables it after initialization on both exits, preserving the early-IRQ
guard. It is being built with the same production user configuration. Physical
verification remains pending. A new boot image requires separate approval;
the `.04` super-only approval does not authorize flashing the kernel.
USB tethering traffic and actual role switching remain untested.

Signed diagnostic `.05` was installed with explicit owner approval on December
14, flashing boot + super without a V30 restore or wipe. User build, independent
APK/APEX signature audit, signed-image roundtrip, full VINTF and feature checks
pass. The actual vendor image contains the exact ueventd rules after the generic
rules. Packaged kernel config, base DTB and overlay are unchanged; boot contains
the new IRQ-enabled kernel with byte-identical ramdisk/DTB and preserved boot
parameters. Actual `.05` boot and standard smoke pass: user/release-keys,
Enforcing, RUNNING_UNLOCKED, all cover services running; services.jar matches
the tested routing fix. Data F2FS and metadata ext4 remain mounted. WUSB IRQ
GPIO17 now counts 4 interrupts, versus 0 on `.04`. USB reports connected=true,
ufp/device/sink at the PC. Actual role permissions are 0440 root:system for
data_role/power_role and 0660 system:system for mode; the HAL correctly advertises
mode changes without independent data/power switching. Both intended changes
are active immediately after boot. The physical flash-drive retest failed:
WUSB IRQ increased 4 to 14 and real dfp/source/host transitions were logged,
but USB host num_connects remained 0 with no USB storage enumeration. Mounted
public:179,33 is the pre-existing mmcblk1 microSD and is not an OTG success.
Actual role permissions remain correct, but some event callbacks temporarily
advertise independent power/data switching and four role combinations. The
capability fix is therefore incomplete across reconnects. WUSB does not publish
the HOST extcon notification consumed by Qualcomm msm_otg; the existing charger
extcon publishes only peripheral USB events. Further integration is in progress.
The owner confirms USB OTG worked on this CAT under V30. No hardware prohibition
is inferred from source omissions or third-party reports. Tethering traffic
remains untested.

Candidate `.06` connects WUSB host attach/detach to the Qualcomm
PHY's separate ID extcon input while preserving the charger's VBUS source.
It also preserves probe deferral until that provider exists and reads the
initial host state from the correct provider. Kernel compilation and real
overlay application pass with unchanged kernel configuration/base DTB. A
CAT-only USB HAL guard reports coupled roles consistently across ueventd
updates and rejects independent role requests; actual-source host tests pass.
Signed `s22a17.20261214.06` was installed with explicit owner authorization
using boot + dtbo + super, without V30 restoration or wiping. Signature audits,
actual-image/full VINTF checks, actual boot and standard smoke pass. The user is
RUNNING_UNLOCKED with Enforcing and release-keys; all cover services run, the
framework hash is unchanged, and the USB service runs in hal_usb_default.
At the PC, roles are ufp/sink/device, mode changes are advertised and independent
power/data switching is not. IRQ count is 4. On-phone reading of the firmware DT
is denied to shell; no direct runtime DT hash is claimed. The physical retest
still failed: the owner saw no response, IRQ increased 4 to 10 and num_connects
stayed 0. Root hub /dev/bus/usb/001/001 removal events now appear on detach,
showing the host controller starts, while the external drive does not enumerate.
All captured role callbacks retained coupled-only capabilities. Further host /
VBUS diagnosis is needed. The owner's working V30 setup was a Lenovo USB-C hub
without external power. No microSD content is part of the USB test.

Android's standard bugreport provided the kernel log without changing shell
permissions. It confirms EHCI/root-hub registration, then warns that the host
parent is not active during runtime PM. The real V30 EHCI probe calls
pm_runtime_set_active; the imported 4.19 probe omitted it. A kernel-only
diagnostic restores this before publishing the host bus, with failure cleanup.
It builds with unchanged kernel configuration/base DTB/overlay. The actual
installed `.06` boot roundtrips byte-for-byte; the candidate replaces only its
kernel and passes full VINTF using the extracted candidate configuration.
With new explicit owner approval, only this boot was downloaded and flashed,
preserving data and the `.06` super/dtbo. Actual uname-v matches kernel #12
(December 14, 04:18:38 UTC); `.06` userspace remains user/release-keys,
Enforcing and RUNNING_UNLOCKED. Standard smoke passes. The physical Lenovo
hub/flash-drive retest still failed: no response/openable drive, num_connects 0,
IRQ 4 to 10. The pre-existing microSD is separate. At the owner's request, OTG
work is paused; the current system and kernel #12 are retained. USB snapshots
and a fresh kernel bugreport were already captured. Further kernel-warning
analysis is deferred until the owner resumes this task. A separate
warning reports dummy VBUS regulation; this is not a physical voltage
measurement or a reason to invent a GPIO/regulator mapping.

## Camera, video and recorded audio checks

Verified on the restored software-backed A17 on December 13, 2026:

- Rear camera: live frame counters advance, autofocus reports focused;
  saved JPEG 1944×2592, 1,017,133 bytes, decoded and visually inspected.
- Front camera: live preview inspected and frame counter advances;
  saved JPEG 1200×1600 decodes successfully.
- Rear video: MP4 finalized correctly, 1920×1080 H.264 Baseline,
  1,922 frames / 64.835 seconds (~29.64 fps), AAC 48 kHz stereo.
  Full local audio/video decode returned 0 with no decoder errors.
- The owner confirmed recorded sound was audible and the video played
  through Gallery. On-phone NuPlayer also reported an active Qualcomm AVC
  decoder with progressing frames; video output was visually observed.

The initial camera errors happened during locked-screen/activity transitions;
subsequent preview and captures worked. Early black playback screenshots did
not establish a decoder failure. The first WAV-preview launches actually
failed with EACCES when given an unindexed file URI; command `Status: ok`
did not establish playback. Scanning this test file into MediaStore and
opening its content URI with a read grant fixed access. Actual Music playback
was then verified: active track, speaker route, advancing written frames
(23,040→715,200), about 14.9 seconds active, followed by owner confirmation.
No global storage permission or media-volume setting was changed.

These are functional capture/playback results. Speech intelligibility and
audio fidelity were not independently graded. Existing mm-camera/OMX warning
messages remain; no camera/codec/policy/kernel fix was applied in these checks.
Private photos, voice, video and diagnostic artifacts stay outside git.

## Other current phone checks

Power-off charging: confirmed working by the owner on the current A17 build
on December 12, 2026. Charge rate, current and temperature were not measured.

The separate [field-check development app](../tools/field-check/README.md)
is installed for GNSS and sensor checks. The owner's returned GPS session
lasted 92.306 seconds: first position after 41.228 seconds, 52 positions,
maximum update interval 1.016 seconds, up to 27 satellites visible / 16 used.
Reported accuracy was 5.36–34.304 m (median 8.576 m); these are receiver
estimates, not comparison against a surveyed position. Eighteen heartbeat
records confirm disconnected power, including two with the screen off.
The session ended with an explicit stop/save event. The agreed GPS check is complete.
Stationary sensor subscriptions were also checked: all 23 accepted; 17 sent
events. Pressure delivered 60 samples per interface (about 1006.96 hPa), light
10 per interface (last about 8.03 lux), proximity one per interface (far).
Both step counters returned zero; step detectors and several gesture triggers
accepted subscriptions but had no events. AMD/RMD/Facing/Motion Accel/CMC
delivered events, without interpreting vendor-specific payloads as physical
verification. No sensor-domain AVC or app crash was found in the capture.
The previously documented frozen-listener callback error `-38` remains;
sensor event delivery still worked. Probe subscriptions were removed at exit.
On December 13 the owner's cover/uncover test confirmed two light-response
cycles, approximately 75→0→77 lux and 75→1→76 lux. Light response is verified.
The owner's proximity test also produced two far→near→far cycles
(5.000305→0→5.000305) through the non-wakeup interface. Proximity response
is verified; wake-on-proximity is not claimed. Following the owner's walking
test, the Step Counter log increased from 0 to 22 in 15 events. Step response
is verified; counting accuracy was not measured against a reported exact
number of steps. Vendor-specific gesture responses are not claimed. The
owner was instructed to disconnect USB before walking and reconnect afterward.

Full kernel VINTF now passes for the installed legacy device-FCM-4 / kernel-FCM-6 contract with the real 4.19.325 kernel. Boot `f4bdc830…` and super `b70fe978…` are flashed; full checks used actual phone XML/APEX metadata and `/proc/config.gz`. Smoke passed, user 0 was RUNNING_UNLOCKED, SELinux Enforcing. This is custom legacy support, not Android 17 certification.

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

The A17 policy is in `device/cat/s22a64/sepolicy-a17/`, selected by
`BoardConfig.mk`, which boots enforcing with `SELINUX_IGNORE_NEVERALLOWS=false`.
Both used to be an A17 patch layer on top of an A16 base; the base and its
`sepolicy/` directory were removed on 2026-12-19, so `develop` builds A17 only.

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

Launcher3 history: from `.25.06` only the navigation overlay below remains.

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
local AAPT2 compile/link checks pass. Both RROs are included in the
`6cd7127b…` image, now flashed. The built-in overlays are enabled and both
resource lookups return 0dp after reboot; the former fabricated shell
overlays are absent. Home and Settings screenshots were inspected with the
screen on/unlocked, and the owner confirmed the chosen spacing. No launcher
data or icon positions were reset.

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
The matching image is built, offline-validated and now flashed with owner
approval, super only and without a wipe. The prior temporary mounts are gone.
Smoke passes, user 0 is unlocked and SELinux is Enforcing. All 16 performance
hashes match, the ARM32 plugin is loaded from vendor, a native hint/release
probe succeeds and the packaged SystemUI OAT has compiler-filter=speed.
The phone boot hash remains `81fb3e49…`. The owner reconfirmed rotation,
smoothness and Bluetooth audio after the flash. SIM is absent.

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
changes. These measurements preceded the later full-image flash; they are
not a numerical comparison with A16 ARM32. The comparison includes the
SystemUI process restart; no restart-only control was run. No A16 numerical frame baseline
is claimed. Animation scales and kernel limits were not changed, GPU/bus
settings are original, and temporary USB stay-awake was restored to 0.

## Experimental hardware-key product

The separate product `aosp_cat_s22a64_hwkeys` selects the S22's V30 ARM32
Keymaster 4.0 and Gatekeeper 1.0 instead of the two AOSP software services.
A17 keystore2 still contains the legacy Keymaster compatibility bridge;
the HALs require the phone's stock trusted firmware. The ordinary
`aosp_cat_s22a64` product remains software-backed. No hardware protection,
attestation or A17 PIN/FBE migration has been demonstrated by this change.

Validation on December 12: build PASS (10:38 including the new product's
Soong graph), six importer tests PASS, all eleven private input hashes match,
and full offline VINTF returns 0/COMPATIBLE using the accepted 4.19.325 kernel
configuration. Super is 1,285,792,092 bytes, SHA-256
`a2554264522636c76f9625d3cdcdf7b468945450f7794d5c6c67b24050a0362b`.
The software KeyMint binary/manifests and nonsecure Gatekeeper APEX are absent.
ARM32 DT_NEEDED library names resolve in the image/platform/APEX inventory;
this does not prove runtime ABI compatibility. System APK/APEX/ART files,
kernel prebuilt and SELinux policy are unchanged; generated vendor RROs have
the new product name but equivalent manifest/resource dumps. The image is
archived privately, not downloaded or flashed. At that validation stage the
phone retained its tested software-backed build. It has since been restored
to V30 for the baseline below; the hardware-key A17 image is not installed yet.

Import from the builder's own extracted V30 vendor, never from a download:

```bash
python3 ~/scripts/s22a64_install_stock_keys.py --root ~/aosp17 \
  --stock-vendor ~/stock/aosp16-package/vendor-tree
# Add --apply after successful validation to populate keymaster-stock/.
```

The importer verifies full SHA-256 values for nine ARM32 ELF files and two
unchanged init files, then generates private build definitions and an own
VINTF fragment. It refuses differing existing files and symlinked destination
paths. `device/cat/s22a64/keymaster-stock/` is git-ignored; its CAT/Qualcomm
binaries and resulting images must not be published.

Build only with the preserved wrapper, selecting the separate product:

```bash
CAT_S22_A17_HARDWARE_KEYS=1 bash ~/scripts/build_s22a64_aosp17.sh
```

The wrapper checks that both hardware services are selected and that the
software KeyMint service and nonsecure Gatekeeper APEX are absent (and checks
the inverse for a normal build). It does not flash, migrate keys or wipe data.
Both products use the `s22a64` output directory: archive accepted images before
switching between them. The hardware candidate must not be installed over
existing software-backed userdata without a validated migration plan or
explicitly approved clean installation with a backup or an owner decision to
discard the data. The required stock V30 baseline below was recorded on
December 12 with the bootloader kept unlocked.

Required phone checks after a separately approved installation: real
`TRUSTED_ENVIRONMENT` key generation and signing, hardware-enforced key
characteristics, Gatekeeper/PIN unlock and FBE after reboot, service stability,
SELinux Enforcing and the normal smoke checks. A service name or VINTF PASS
alone does not prove hardware-backed keys. Hardware attestation needs its own
test; do not promise provisioned certificates or StrongBox.

## Security and kernel compatibility follow-up

After the performance image flash, Widevine still reports `securityLevel=L3`
through a standalone MediaDrm property query; no playback, provisioning,
license request or device identifier query was performed. A controlled
native loader probe used the original V30 ARM32 QSEECom library and the
installed ARM64 library against the same `widevine` firmware. Both failed:
user API return -1/errno 22, kernel APP_START returns -EBUSY after retry.
Replacing only the userspace library did not resolve this load failure.
Bounded TZ debug-log reads returned no data.

The kernel repository's existing opt-in SMC32 diagnostic candidate is
`boot-widevine-smc32.img`, 18,982,912 bytes, SHA256
`567fe61d913e8b1db329cdff76ddc239f7ade336d95a358695169f46a351a5ec`.
It changes the calling convention only for exact-name Widevine APP_START;
its source is kernel commit `4276c7594`, with 21 mocked host scenarios.
It preserves ramdisk/DTB, leaves other trusted-app calls on their current
transport. The phone test passed boot/smoke but did not restore L1:
SMC32 APP_START still returns -EBUSY and MediaDrm reports L3. The subsequent
VINTF boot preserves the diagnostic flags. Factory V30 DRM still needs to
be measured before the next clean installation.

History review found that V30 ARM32 Keymaster 4/Gatekeeper already booted
A16 ARM64 with this 4.19 port on December 5. Commit `ff5d5bb` then replaced
them with AOSP software implementations to remove CAT components, and
explicitly required a userdata wipe for the backend transition. This is
integration evidence on A16, not proof of A17 hardware attestation. The
current A17 FBE and keys use the software backend. Restoring hardware key
storage requires matched private V30 inputs, the legacy compatibility
bridge, actual hardware-level checks and a validated data-migration or
clean-install plan. The active KeyMint/Gatekeeper/PIN services are unchanged.
See [Android Keystore](https://source.android.com/docs/security/features/keystore).

The assembled donor manifest declares target FCM 7; V30 declares 4. A17
only packages matrices 7 and newer, so merely changing the target to 4–6
fails because the older matrices are absent. Tests on temporary copies
with preserved legacy matrices show additional real constraints: FCM 6
rejects radio 1.5 as deprecated, whereas FCM 4 passes HAL checks but the
current kernel fails `CONFIG_FHANDLE=y` (required n). A clearly hypothetical
copy with device FCM 4, explicit kernel FCM 6 and FHANDLE disabled passes the
full offline check. The real phone/source/configuration was not changed;
its original full check still fails. These diagnostic legacy XMLs include
an input imported from CAT's V30 image and are not publishable source inputs.

A proper legacy-support implementation must restore licensed AOSP matrix
sources, preserve their HAL/kernel requirements, build the actual kernel
configuration and validate the resulting image on hardware. The successful
hypothetical check is not a conformance claim or permission to bypass
checks. Device and kernel FCM levels describe different contracts; see
[the AOSP matching rules](https://source.android.com/docs/core/architecture/vintf/match-rules).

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

## Performance investigation (20-21 December 2026)

Report: the 32-bit A16 ROM feels fast, while A17 has visible freezes of about
half a second (opening Settings sub-pages, a touch in Telegram).

- Traces on `.19.03`: the Settings main thread spends 0.4-0.75 s creating a
  screen (inflate, measure, layout); Telegram spent 0.46 s on one touch. The
  CPU ran at 1.3 GHz, disk waits were small, memory was not short (swap about
  9 MiB, about 800 MiB available) and nothing was throttled.
- The userfaultfd concurrent mark-compact GC was suspected and rejected:
  `.20.01` with the copying GC was not faster and used no less GC CPU.
- Larger initial Java heap and free-heap headroom changed open times by about
  2 %: rejected. Full AOT compilation of Messaging, Dialer and Camera: no gain.
- A simpleperf profile on a diagnostic `userdebug` build showed no single hot
  spot on the Settings main thread: about 23 % interpreted Settings code, 21 %
  kernel (page faults), the rest framework, ART and resource/theme work.
  Settings ships only a 263 KiB odex, while SystemUI is speed-compiled
  (`PRODUCT_DEXPREOPT_SPEED_APPS`). Compiling Settings fully made sub-pages
  7-15 % faster and left the main screen unchanged; this was not adopted.
- The expressive Settings design
  (`com.android.settingslib.widget.theme.flags.is_expressive_design_enabled`,
  read-only) is now disabled by
  [patches/aosp17/build-release](../patches/aosp17/build-release/0001-Disable-expressive-Settings-design.patch).
  Compared with the same build with the flag on, under the same conditions:
  activity creation 20-30 % shorter, inflate 18-30 % shorter, and sub-page open
  time 6-14 % shorter. The half-second freezes are reduced, not removed.
- Signed `user` `.21.02` with this patch was flashed (`super` only) over the
  diagnostic build on the owner's phone: boot, Enforcing, release keys, data
  and services verified. The owner has not yet judged the look and smoothness.

Limits: few runs per case, so a difference of a few percent is noise. The
profiler itself used about a third of the CPU, so only the shares in its
profile are meaningful, not absolute times. There is no like-for-like number
for sub-pages on `.19.03`; its trace contains only two such events (488 and
671 ms).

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
   `device/cat/s22a64/BoardConfig.mk` is used as it is in the repository.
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
   dependency copy, not a pristine upstream tree. The `build/release` patch
   turns off the expressive Settings theme flag (see the performance notes).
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

## Boot and shutdown version label (2026-12-12)

`s22a64` now selects its own animation modules with “17 Go” frames, retaining
the approved colours, timing and 480×640 layout. The common generator accepts
`--version 17`; its default remains `16` for the separate A16 ARM32 product.
The regenerated default frames match the original files byte for byte. All
125 boot frames and 41 shutdown frames passed PNG and stored-ZIP checks;
the A17 preview was inspected. The updated animation has been flashed; the owner confirmed “17 Go” at boot.

The full build passed (125 execution steps after dependency analysis). An
independent extraction of `super.img` confirmed both stored ZIPs match the
source frames byte for byte. Compared with the tested performance image,
only the two animations, their NOTICE and build timestamps changed. Candidate
SHA256: `5a944491125d33a09f3bf586fdad13430f7f7b924073eafaae348892dadd9987`
(1,288,876,392 bytes). Downloaded with matching size/hash and flashed to
`super` only after explicit owner approval. Boot completed, user 0 was
RUNNING_UNLOCKED, SELinux Enforcing, and the standard smoke test passed
(telephony skipped: no SIM). Both installed animation archives match the
new source frames byte for byte. The phone boot partition hash is unchanged.
The owner confirmed the “17 Go” boot animation on the phone. Shutdown
animation playback was not separately checked.

## Widevine SMC32 phone test (2026-12-12)

With explicit owner approval, only boot image `567fe61d…` was flashed;
the animation/performance super `5a944491…` and userdata were preserved.
The phone booted, user 0 was RUNNING_UNLOCKED, SELinux Enforcing, and the
standard smoke test passed (no SIM; telephony skipped). Readback matched
the complete candidate boot hash and the opt-in flag was present.

**L1 is still not working.** MediaDrm reports L3. Both original V30 ARM32
and installed ARM64 QSEE loader probes return -1/errno 22; the kernel logs
actual SMC32 APP_START, raw SCM -12 and mapped -EBUSY, matching the prior
SMC64 failure. This experiment did not fix the load failure.

A private process-local ioctl trace captured only the Widevine firmware
load buffers. The V30 and donor buffers are identical (406,693 bytes,
SHA256 `8258f901ce3691c4f6757c990e158b8cc1843efb3be21ac1bfed0d16e5b8c923`),
with the same MDT length and ELF64 app architecture. This rules out a
32/64 userspace difference in those captured bytes; it does not prove
kernel cache coherency or firmware access to the mapped physical memory.
No provision/license operation was requested by the probes. The initial
ARM32 tracing helper recursed into itself and crashed its own process;
a corrected explicit-libc symbol lookup captured the buffer successfully.
The ROM processes stayed up, but the diagnostic crash remains in logs.

The 4.9 comparison tree is a community reference, not CAT-published source.
Its APP_START argument layout matches the existing path. The current kernel
uses dma-buf cache handling instead of the old ION cache ioctl; its role
in this failure is unproven. No follow-up kernel/config change was made.
Current phone boot is `567fe61d…`, not the previous `81fb3e49…` backup.

## Required V30 baseline before a future clean install

Completed on December 12 after explicit owner approval of the stock restore
and userdata/metadata wipe; the owner declined a data backup. The phone boots
stock `LTE_S02113.11_N_S22Flip_0.030.03`, Android 11/API 30, user/release-keys,
kernel 4.9.227 armv7l, SELinux Enforcing, user 0 RUNNING_UNLOCKED. The bootloader
remains unlocked: `verifiedbootstate=orange`, `flash.locked=0`,
`vbmeta.device_state=unlocked`. No lock command was issued.

The MediaDrm property probe returns `securityLevel=L3`, vendor Google,
version 16.0.0. Stock DRM startup logs report that `liboemcrypto.so` cannot be
loaded and fall back to L3; the file is absent from both vendor library paths
and the extracted stock V30 vendor. This establishes L3 in the tested stock,
unlocked configuration. It does not establish a factory result with a locked
bootloader. No sessions, licenses, provisioning or DRM identifiers were queried;
protected playback was not tested.

A separate disposable RSA-2048 Android Keystore check reports
`KeyInfo.isInsideSecureHardware()=true`, successfully signs and verifies a
SHA-256/RSA message, then deletes its own temporary alias. Keymaster 4 and
Gatekeeper services are running. Android 11 lacks `KeyInfo.getSecurityLevel()`,
so no value from that newer API is claimed. PIN-authenticated keys and hardware
attestation were not tested on V30. The stock hardware-key result is a baseline
for the pending A17 test, not proof that the A17 integration works.

The hardware-key clean-install attempt with super `a2554264…` stalled at the
CAT logo, without ADB; hardware protection on A17 was not validated. Restoring
stock vbmeta did not resolve that stall. The experiment is paused.

The owner then approved a full V30 restore followed by a clean installation
of the working software-backed A17: boot `f4bdc830…`, DTBO `80638157…`, super
`b70fe978…`, unsigned AOSP vbmeta `8f70c5b7…` and compatible 4.19 recovery
`868e9ff9…`. V30 boot was verified before installing A17. The generated
hardware-product boot `7cb3e5bf…` remains an untested archive artifact.

Clean-install findings (December 12): fastboot 37.0.1 crashes after local
mkfs without sending userdata; its local `format successful` message is not
proof of a phone write. The existing Google platform-tools 37.0.3 successfully
sent and wrote `format:f2fs userdata`. Metadata also needs explicit
`format:ext4 metadata`: erasing it alone left it unmounted because Enforcing
blocked automatic mke2fs. Missing aconfig storage then crashed system_server
in AdvancedProtectionService. After formatting metadata, A17 boot completed,
user 0 was RUNNING_UNLOCKED, FBE was encrypted/file, and SELinux was Enforcing.
These formatting steps belong only to an approved clean installation.

The restored image passed the functional smoke checks (services, WebView,
Gallery removal/restoration without system_server restart, Messaging role,
permissions and launch; no crashes). The unmodified smoke script returned
FAIL for two log entries from our own diagnostic `su` mount command
(`firmware_file:filesystem getattr`, `permissive=1`); this was not a blocked
product operation. No SIM was present, so telephony was skipped. Hardware-key
protection was not retested, and full VINTF was not rerun during restoration.

## Strict kernel VINTF implementation (2026-12-12)

A17 uses the original S22 device contract (FCM 4) and an explicit Android-12
kernel contract (FCM 6) for the real 4.19.325 kernel. Only the empty donor
level-7 fragment is replaced; all HAL declarations and newer matrices remain.
`device/cat/s22a64/vintf` provides unmodified Apache-2.0 AOSP matrices 4 and 6
from android-14.0.0_r1 and android-16.0.0_r2, with provenance in NOTICE.
No CAT matrix is imported. This is custom legacy support, not Android 17
certification. The kernel repository disables both inherited FHANDLE
assignments to meet the actual AOSP requirement; EXPORTFS is retained.

A17 enables `PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS`. Kernel-version
availability must not disable the accepted UFFD GC mode: this kernel includes
userfaultfd and MREMAP_DONTUNMAP backports, verified with a native feature
probe before and after flashing. `PRODUCT_ENABLE_UFFD_GC=true` is set in the
leaf product, where it overrides inherited default_art_config.mk. The build
wrapper rejects an unexpected effective GC value before compilation.

Validated and installed images:

- Boot: `f4bdc83026a69a9b416a1824d6f846905a554af3a2abe435dce5fbcff5927ca5`
  (18,987,008 bytes), preserving the tested ramdisk, DTB and command line.
- Super: `b70fe97834ea7252c1e48ee1043683b9beeec3e3cbdec065356f71c4be756fd4`
  (1,288,888,680 bytes). Besides matrix 4/6, the vendor manifest, generated
  NOTICE and build dates, all files/symlinks match the accepted animation
  image, including ART, APK/APEX, SystemUI speed AOT, perf, sensors and policy.

Unpacked partition hashes match; upstream HAL requirements match after
standard assemble_vintf normalization. Full checkvintf with config extracted
from the packaged kernel returns 0/COMPATIBLE. The old FHANDLE=y config is
rejected with 65 specifically for that requirement.

After flashing, installed VINTF XMLs and boot readback match the candidate.
Actual /proc/config.gz matches the packaged config (SHA256
`1ee8dc7edf12f32181913a4a496ba63ebdc995be08f2a17e864e5e0be879189a`).
The standard host checker with the phone's real XML/APEX metadata, properties
and config returns 0/COMPATIBLE; no checker binary was installed on the phone.
User 0 is RUNNING_UNLOCKED, SELinux Enforcing, and the standard smoke passes.
Data, key backend, vbmeta and recovery are preserved. Telephony was skipped
(no SIM). Full CTS/VTS, a new UI benchmark and a complete physical hardware
sweep were not run.
