# Selected stock V30 behaviour for A17

Work in progress, December 18, 2026. The owner now runs signed `user` `.19.03`
(boot, recovery and super flashed with data kept; the feature checks below were
not repeated on it).
The `.17.01` build was installed
after approved super-only updates over clean `.15.03`. The data marker and
18 passive boot checks pass. The restored VM-BMS estimator kept running and
SOC rose from 73 to 77%, with owner confirmation on screen. Powered-off
charging and battery life were not tested. Prior SD hashes and physical
feature results below belong to their explicitly named earlier builds.

Diagnostic `.16.01` was installed super-only with the owner's explicit approval.
Data marker, portable SD test-file hashes, 18 boot checks and the camera menu
fix pass. Its first closed-lid volume correction failed the physical asleep
test: musicOnly=false reached AudioService, but SHOW_UI still suppressed
adjustment while the main VolumeDialog was invisible. Installed `.16.02` uses
adjustment without the main UI and a protected post-key level snapshot
for the cover, including presses at volume limits. The owner confirmed the
physical volume bar with main display asleep, including both limits; captured
state confirms the main display stayed asleep. Original music level 3/15 restored.
Independent signature checks, 172 file comparisons, 40 fresh APEX extractions
and full VINTF pass.

A later `.16.02` alarm exposed a separate background-service restriction:
Clock notification permission was granted, but AlarmService was denied.
The existing licensed DeskClock power whitelist from the earlier product had
not been copied into A17. A temporary Clock-only user allowlist enabled an
audible alarm and cover wake with SYSTEM_ALLOW_LISTED logged as the reason.
The same XML is included in installed, signed `.16.03`. Its system entry was
verified before removing the temporary user entry. A new alarm passed after
Clock entered CACHED_EMPTY and was frozen: FGS start logged SYSTEM_ALLOW_LISTED,
the owner confirmed sound and continuous cover light, and driver readback
remained nonzero for 28.072 seconds until the lid opened. The test alarm was
dismissed and its capture stopped. All 18 boot checks, five system hashes and
three preserved portable-SD sample hashes pass on `.16.03`.

| Area | Implementation | Phone validation still needed |
| --- | --- | --- |
| Speaker key | Short press remains Tab; hold800ms switches speakerphone during Telecom/VoIP communication and sends Menu outside calls through a protected framework event. On `.16.02`, the owner confirmed physical hold/release opened Files' menu; screenshot inspected | Calls, VoIP, wired/BT routing; short Tab not repeated |
| Lid and None lock | Clean `.15.03`: actual None confirmed by UI/API; real lid cycles return directly to Launcher with keyguard hidden, captured without injected wake/input. No forced dismissal or credential changes were added | Cause of the older reported swipe requirement remains unknown; secure lock regression tests |
| Wake on opening | Companion preference writes a per-user secure setting checked by lid policy. Owner confirmed Off and On after real lid cycles; corresponding screen-asleep/awake states captured with LID_OPEN and setting=0/1 | Power-button wake, calls, reboot |
| Key backlight | Init hands the kernel fallback to the existing Android service; Off disables fallback, stops the service and clears the LED. Owner confirmed dark/lit keys after Off/On lid cycles; corresponding service stopped/running | Reboot persistence |
| Gloves | CHSC mailbox command with checksum and ACK, root-owned sysfs attribute and init bridge. On/readback passed on `.15.03`; `.16.01` retained On across reboot, then Off/readback passed through UI. Original Off restored; no gloves available for physical sensitivity testing | Real gloves and broader touch testing |
| Cover events | `.16.02` volume bar and min/max passed with main display asleep. `.16.03` physical bar recheck passed after confirming sleep; pretrial music 13/15 restored. Audible alarm and continuous cover light passed on `.16.03` from cached/frozen Clock, with the system power whitelist and no temporary user entry; driver readback stayed on for 28.072s until lid opening | Fresh-install notification grant, broader dismissal/suspend testing |
| Additional indicators | Bluetooth enabled icon physically appeared and disappeared after Off on `.16.01`; no device paired. Sources also cover connected BT, wired/USB headset, hotspot, location setting, ringer, voicemail, network generation, WLAN IMS registration | Other transitions with accessories/SIM; location means enabled, not a GPS fix |
| Cover background | Image picker/cancel passed on `.15.03`. On `.16.01`, selecting an owned 128×128 RGB test PNG showed all three bands behind the physical clock; reset restored black (owner confirmed). Original black restored | Larger/EXIF images, broader readability, reboot/reconnect |
| Camera storage | `.15.03`: photo/video on removable SD pass complete JPEG/video decodes. `.16.01` menu layout fixed. `.16.02`: safe Eject produced unavailable-card summary and a JPEG on phone; Mount restored automatic SD capture without changing the saved preference. Both new JPEGs verified, original three SD hashes unchanged | Low space, caller output URI, separate video fallback |
| Camera declarations | Four FULL/manual/RAW features are present on the phone. Actual `.16.02` camera-service static metadata reports LEVEL_3 (a superset of FULL), RAW and both manual capabilities for both cameras; RAW sizes 2592×1944 and 1600×1200 | Actual manual/RAW captures and querying app |
| Adoptable microSD | Only the SD vold source is adoptable; no `noemulatedsd` forcing primary. `sm has-adoptable=true`; on `.16.02` the actual Settings wizard offers internal storage. Preview exited without the wizard's Format/confirmation actions; original portable volume/UUID and hashes preserved | Explicitly approved blank-card format, encryption, reboot, migration |

No card is automatically formatted or migrated. Enabling adoptable support is
not itself a successful encrypted-storage test.

The built-in platform-signed companion receives notification access once for
alarm detection. Later user revocation is respected. Only alarm activity is
sent to the renderer, without notification text. Existing calls/SMS remain
provider-based. Ordinary status updates do not wake a dark cover by themselves.

The driver change belongs to `cat-s22-flip-kernel`; this repository contains
its Android integration. Super-only cannot add it to an older boot image;
installing boot needs separate approval.

Validation: companion and modified Camera2 Java compile against existing A17
framework/app jars, using temporary resource symbol stubs (not an APK build).
Native keypad syntax passes. Cover scenarios pass ASan/UBSan: volume
clamping/expiry, a full64KiB wallpaper through the real seqpacket reader,
corrupt update rejection and reset. Both patches apply to the inspected host
sources; original device files were checked/backed up and existing flashlight
work preserved. Complete build/policy results are recorded as they finish.
The production-profile kernel and `user` `.15.03` target-files build have
also completed. Neverallow, recovery policy and APEX policy tests pass.
The final Java/resources follow-up completed in a separate incremental build.
Release signing, independent APK/APEX verification, signed-image roundtrip and
full VINTF checks now pass. All40 APEXes were extracted afresh;172 packaged
files match the signed archive. The private candidate installer passed its
four test suites and real CMD VerifyOnly without phone commands. Phone
installation has passed: exact release/kernel, secure ADB, Enforcing,
RUNNING_UNLOCKED, service startup, four camera feature declarations and
`sm has-adoptable=true`. These do not prove camera captures or encrypted SD
operation. SIM is absent; calls and IMS transitions remain untested.
No commit or push is implied by these checks.

Not included: programmable-key expansion, T9, speed dial, RCS, FM,
charge limiting, OTG fixes or hardware-backed key storage.
