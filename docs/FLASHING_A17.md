# Clean installation: stock V30, then signed A17 user

Private tester package **s22a17.20261222.02** is `.21.02` (`.19.03`: kernel #17 and the
December 19 audit fixes: MTP/PTP switching, the touch controller off with the
main screen, no lost quick key presses, call and message text kept off the
disk, an installer that requires 30% battery and resumes an interrupted
update, with the expressive Settings design turned off) plus the `policy_control`
immersive mode and a status bar page in Settings > Display > Custom screen.
Signed-build, signature/image/full-VINTF and packaged installer checks pass.
Its super was flashed on the owner's phone over `.22.01` with data kept. None
of the three modes of this package has been run on a phone, and clean
installation is untested.

One `install-clean.cmd` supports V30 restoration plus clean install, verification
of existing V30 plus clean install, and a data-preserving update from signed
project `.13.01`–`.13.05`, `.14.06`–`.14.08`, `.15.01`–`.15.03`,
`.16.01`–`.16.03`, `.17.01`, `.18.03`, `.19.02`–`.19.03`, `.21.02` and `.22.02`.
Reapplying `.22.02` is allowed. Existing signature/security, device identity and driver
gates remain enabled. V29/V30 OTAs are not bundled; only the selected V30
restoration mode invokes the existing downloader.

All images and links remain private. Calls, SMS, real-glove sensitivity,
complete SD adoption and battery life were not tested on this build.
The Android security patch level stays 2026-06-05. See the
[installer instructions](../scripts/aosp17/tester/README.md) and
[feature validation matrix](A17_STOCK_PARITY.md).

## Previously tested clean installation

Status: the signed production candidate passes offline signature, image and
full VINTF checks. The original signed candidate's clean installation is verified.
The stock V30 restoration and actual Android 11 boot were verified. Signed
A17 image writes and both filesystem formats completed successfully. Actual
A17 `user` boot and standard smoke passed: Enforcing, unlocked user, authorized
non-root ADB, F2FS data/ext4 metadata, matching signed core files and stable
system_server. Telephony was skipped without a SIM; earlier userdebug hardware
checks are not being claimed as repeated user-build tests.
This document describes that installation sequence; it is not a public image
release or a data-preserving installation procedure.

The sequence is **verify stock V30 (restore it if needed), then install
signed A17 from scratch**. Both restoration and A17 installation erase user data. Keep the bootloader
unlocked throughout. APK/APEX release signing does not enable boot-chain AVB.

The [Windows tester installer](../scripts/aosp17/tester/README.md) is included in
the private archive with A17 images, tools and the existing V30 restore source.
Official V29/V30 packages are not bundled; the stock project downloads them
only after restoration is selected and its downloads are confirmed.
Run `install-clean.cmd`: choose full V30 restoration followed by clean A17, or
skip restoration if V30 is already installed. Both paths verify actual V30
Android 11 over authorized ADB before writing A17. V30 restoration delegates
to the unchanged [existing project](https://github.com/Arleckin75/cat-s22-flip-stock-restore),
including returning stock recovery and leaving the bootloader unlocked.
This is the only launch file. A17 installation is part of the same script;
there is no separate A17-only installer. Internal helpers are in `installer/`.
Russian/English interaction and a phone-free `-VerifyOnly` mode are available.
The earlier archive used `.06` with normal-boot kernel #12; OTG remains broken.
Boot/smoke passed on this combination. On December 14 the owner confirmed
that actual installation through `install-clean.cmd` was tested and works.
The installer also passed synthetic failures, launcher-flow tests and
checksum-only validation.

## Requirements

- Windows, a USB cable and an unlocked CAT S22 Flip.
- The existing [stock V30 restore project](https://github.com/Arleckin75/cat-s22-flip-stock-restore).
- Verified V30 recovery from the owner's own firmware if custom recovery is
  installed. The stock restore script writes nine stock images but does not
  replace a previously installed custom recovery.
- One matching, signed A17 set: boot, recovery, super, compatible DTBO and
  the intended disabled-vbmeta image. Compare sizes and full SHA-256 values
  with the private candidate manifest before writing anything.
- The locally tested fastboot 37.0.3 for explicit filesystem formatting.
  The project's 37.0.1 crashed after local mkfs, before sending userdata.

ADB and bootloader serials differ on this phone. Record both and specify the
correct serial with `-s` for every device command. Do not copy the project
owner's serial into another phone's instructions.

## Restore V30

If the phone has the project's 4.19 recovery, first return the verified V30
recovery in the bootloader. Stock recovery 4.9 and custom DTBO 4.19 must not
be mixed when trying to enter recovery/fastbootd.
If fastboot is missing its Windows driver, start the existing stock restore
script and let it set up WinUSB. Stop at `Type YES to continue`, write the
verified stock recovery from another terminal, then answer `YES` in the
existing script. Do not start a second restore instance.

Run the existing `restore-stock-v30.cmd` and choose the full flash option,
or use its `restore-stock-v30.ps1 -Flash -WorkDir <existing-cache>` command.
The existing cache is reused and its image hashes are verified. The script
writes stock boot, DTBO and its backup, vbmeta and its backup, vbmeta_system,
modem and DSP; in fastbootd it restores system, vendor and product. It erases
metadata and userdata. On the final bootloader-lock question, **press Enter
to leave it unlocked**.

Wait for actual Android 11 setup. Enable USB debugging and authorize the
computer on the phone. The restore script's final message alone does not
prove Android booted. Read these properties through authorized ADB:

| Property | Required value |
| --- | --- |
| `sys.boot_completed` | `1` |
| `ro.build.version.sdk` | `30` |
| `ro.build.version.incremental` | `LTE_S02113.11_N_S22Flip_0.030.03` |
| `ro.boot.flash.locked` | `0` |

Do not continue to A17 before the installed V30 boot is verified. Per the
owner's December 14 instruction, already installed verified V30 may be used
without another restoration.

## Install signed A17

Restart the verified V30 into the bootloader. Check the expected serial,
`product: msm8937`, `unlocked: yes`, and `is-userspace: no`.
Write the verified images in this order:

```text
fastboot -s <bootloader-serial> flash vbmeta vbmeta-disabled.img
fastboot -s <bootloader-serial> flash dtbo dtbo.img
fastboot -s <bootloader-serial> flash boot boot.img
fastboot -s <bootloader-serial> flash recovery recovery.img
fastboot -s <bootloader-serial> flash super super.img
```

Boot and recovery must come from the same signed production build and contain
the matching 4.19 kernel/DTB. Do not retain stock recovery with custom DTBO.
Using the verified fastboot 37.0.3, explicitly format both filesystems:

```text
fastboot -s <bootloader-serial> format:ext4 metadata
fastboot -s <bootloader-serial> format:f2fs userdata
```

Require successful `Sending` and `Writing` results for **both** partitions.
Local `Info: format successful` is insufficient. Erasing metadata without
formatting it is insufficient on the current Enforcing vendor: automatic
formatting is blocked, aconfig storage is unavailable, and system_server
fails during AdvancedProtectionService startup.

Reboot only after the image writes and both formats succeed.

## Verify the installed user build

Wait for Android setup, complete it on the phone, then enable and authorize
ADB if checks need it. Never treat the CAT logo as a successful Android boot.
Check boot completion, the expected build number, `user`, `release-keys`,
`ro.debuggable=0`, `ro.secure=1`, `ro.adb.secure=1`, SELinux Enforcing,
system_server operation and user-data access after setup.
Production `user` does not provide `adb root`.

Record the actual device results separately from offline checks and from
earlier userdebug tests. Keep proprietary stock inputs and full image sets
private. See [release preparation](RELEASE_A17.md) for signing and validation.
