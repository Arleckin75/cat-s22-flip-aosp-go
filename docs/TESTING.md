# Testing

What is checked on a real CAT S22 Flip before a build is called working, and
what has been checked so far. The README's "What works" table is the summary;
this file says how and on which build.

## After every flash

Automatic, over adb (about a minute):

- boot completes, SELinux enforcing;
- `cat_s22_outer`, `cat_s22_keypad`, `cat_s22_keylight` running, CatS22Cover
  app running;
- no FATAL entries in the crash log, no unexpected SELinux denials;
- AOSP WebView is the current provider;
- removing an app (Gallery for user 0, restored at once) does not restart
  `system_server`;
- Messaging holds the SMS role, has `RECEIVE_WAP_PUSH` and
  `READ_CELL_BROADCASTS`, and opens without crashing;
- with a SIM: SIM loaded, network type, and the cover app's telephony
  callback follows the SIM subscription.

Manual, when the change touches them:

| Area | Steps |
| --- | --- |
| Cover screen, lid | close the lid: clock shows and goes dark after the configured time |
| Cover screen, volume keys | lid closed, screen dark: a volume key lights it |
| Sleep | unplug USB, lid closed 5–10 min (the phone suspends), then a volume key or an incoming call must light the cover within a second |
| Offline charging | unplug USB, power off through the menu, reconnect with lid open; battery/percentage should appear after the stock boot screens, a short power press wakes the screen, holding power returns to Android. A full battery does not establish charge-level increase |
| Incoming call | caller's number or name on the cover; answer by opening the lid |
| Calls | outgoing and incoming, audio both ways, earpiece and Bluetooth headset |
| SMS | send (should leave within seconds) and receive; unread count on the cover |
| VoLTE / VoWiFi | `adb logcat` shows IMS registered; a call on LTE and one on Wi-Fi |
| Small screen | lock screen PIN pad, Settings pages, cover settings page readable at 170 dpi |

Logs: `adb logcat -d -s CatS22Cover CatS22CoverSvc` for the cover app and
service. The Go build keeps only minutes of logcat, so read it right after the
test.

## Results

On-device network tests use A1 Bulgaria (MCC 284, MNC 01) unless noted.

| Date | Repo commit | Checked |
| --- | --- | --- |
| 2026-12-03 | call-answered vibration in the cover app, super `d8f664d7…` | Smoke passed; `READ_PRECISE_PHONE_STATE` granted to the cover app. With the A1 SIM: one short vibration when an outgoing VoLTE call was answered (felt by the user, logged by the app). CS calls and the off switch not tested |
| 2026-12-03 | bbe9e0e with the stock V30 IMS app, super `1cf97929…` | Smoke passed. With the A1 SIM: `org.codeaurora.ims` bound as the MmTel service, VoLTE available; an incoming and an outgoing call both over IMS (VoLTE), each hung up from the phone; no IMS data drops during the test. Audio, SMS, Wi-Fi calling and the cover screen not repeated on this build |
| 2026-12-03 | 38 TrebleDroid patches for other phones' hardware removed, super `1941b68f…` | Offline: build, package, policy links with the stock V30 CIL; no Samsung libraries in the framework. Smoke: passed with no unexpected denials; no probes of other vendors' HALs. By hand: rotation, brightness and auto-brightness, camera and flash, speaker and Bluetooth audio, lid and cover screen, keys and backlight work. Wi-Fi, tethering, calls, SMS and the in-call proximity sensor not tested (no SIM) |
| 2026-12-03 | boot scripts without su (init commands, Wi-Fi config domain, settings in CatS22Cover), super `f245e393…` | Offline: build, package, policy links with the stock V30 CIL. On the phone: early mounts (`/persist`, hidden `/vendor/etc/audio` and `install-recovery.sh`), properties and Wi-Fi configs in place, no SELinux denials for init on them; only `adbd` (adb root) in the su domain; settings applied, the old grid marker honoured. Smoke: one denial, a TrebleDroid Xiaomi HAL probe by system_server. By hand: Wi-Fi, audio, keys and backlight, cover screen, home grid work. Power key ending a call not tested (no SIM) |
| 2026-12-03 | services without root, own boot animation, super `0d92c3ed…` | Offline: build, package, VINTF passed; policy links with the stock V30 CIL. On the phone: keylight, keypad and cover run in their own domains as system/input/system; no SELinux denials for them; the cover app connected to the service socket. Smoke: one denial outside these services counted once, not seen on a re-check. By hand: keys, keypad backlight, cover screen with the lid closed, volume keys, boot and shutdown animations work. Calls (no SIM) and offline charging not tested |
| 2026-11-30 | first install on a wiped phone: test build with the open-source PhhIms in place of the stock IMS app (not in this repository), super `d6245e81…` | Bootloader unlock (wipes data), then vbmeta-disabled, stock boot and super flashed and userdata erased in fastbootd, as in FLASHING.md. First boot formatted `/data`; smoke passed (SELinux enforcing, services, cover app, no crashes or denials, WebView); Messaging was the default SMS app with `RECEIVE_WAP_PUSH` and `READ_CELL_BROADCASTS` granted by the SMS role, no manual grant. Later builds were installed over it as updates. Not tested: anything with a SIM (LTE, IMS, SMS, calls on the cover), and a first install with the stock IMS app |
| 2026-11-29 | stock V30 IMS app + OsLock stub, super `264a541b…` | Smoke passed, PIN unlock, no crashes, IMS registered over LTE and Wi-Fi. The same app and libraries in a test build (super `d809d538…`): VoLTE and Wi-Fi calls both ways with audio, IMS moved between Wi-Fi and LTE, SMS sent and received. Before (old third-party IMS app, super `5cc506de…`): the same calls and SMS passed |
| 2026-11-29 | own SELinux policy, super `5cc506de…` | Offline: build, package round-trip and VINTF passed; policy links with actual stock V30 CIL, 27 critical access paths preserved, only AOSP su permissive. Strict checkseapp rejects an unchanged V30 IMS-helper declaration with both old and new policies; see HARDWARE.md. On the phone: smoke passed, PIN unlock, Bluetooth service in its own domain, Pixel Buds A2DP playback heard; boot SELinux denials same set as the previous build. Cover screen by hand, offline charging, calls/IMS not tested |
| 2026-11-29 | charger replacement, super `8081a4bf…` | Android smoke and PIN unlock passed; after manual power-off and cable insertion, new AOSP battery and 99% shown (photo inspected); user confirmed short-power wake and long-power return to Android, also confirmed by adb. No crashes. Level remained 99%; charge rate, low-battery and failure screens not tested |
| 2026-11-29 | sysbta property label, super `36e0819b…` | Exact label for ro.hardware.audio.sysbta: smoke passed, user data unlocked, correct property context confirmed; zero sysbta denials or denied property lookups in early boot, root snapshot and playback logs. Pixel Buds A2DP playback confirmed again. Bluetooth binaries and SELinux CIL unchanged; speaker return not repeated |
| 2026-11-29 | sysbta AOSP replacement, super `2828c9c7…` | sysbta built from AOSP originals: smoke passed, user data unlocked, AIDL and all six HIDL factories registered, new libraries loaded; Pixel Buds 2a A2DP playback (AAC) and speaker playback after disconnecting confirmed by the user. One early sysbta vendor-property read denial recorded (fixed in `36e0819b…`); see HARDWARE.md. No SIM, Bluetooth calls/microphone or LE Audio test |
| 2026-11-13 | 27584d7 | LTE by default; IMS registers over LTE; VoLTE calls both ways with HD voice, earpiece and Bluetooth; answering by opening the lid; Bluetooth A2DP stereo (Pixel Buds 2a) |
| 2026-11-13 | 9119bbb | SMS sent over CS within a second and received; VoWiFi calls both ways (IMS over IWLAN while on the mobile network; airplane mode + Wi-Fi did not register) |
| 2026-11-17 | e565d8f | removing and installing apps no longer restarts `system_server`; F-Droid installs; volume keys light the cover with the lid closed |
| 2026-11-18 | b3be0ee | cover settings page: first switch visible below the title; 170 dpi chosen on the phone |
| 2026-11-20 | ab8a60e | after 5 and 11 minutes of suspend, a volume key lights the cover within 0.5 s |
| 2026-11-21 | a43030d | after 7 minutes of suspend, an incoming call lights the cover within 0.5 s and shows the caller's number |
| 2026-11-26 | de84ea5 | tester's phone, real SIM: after visiting the cover settings and closing the lid, two incoming calls showed the call screen with the caller's number (#5) |
| 2026-11-29 | de84ea5, 4b0949f, d251068 | tester's phone, real SIM: with "end the call when the lid closes" enabled, closing the lid ends the call |
| 2026-11-26 | 4b0949f | all Settings pages and Emergency Info opened, scrolled down and back to the top: nothing under the title bar, checked on the screenshots |

Not tested yet: SIM functions after a first install on a wiped phone (the
2026-11-30 first install was checked without a SIM), rollback to stock V30,
battery life, carriers other than A1.
