# Windows installer for Android 17

This folder contains the installer source for the private CAT S22 Flip tester
archive. To install the ROM, use the packaged **`install-clean.cmd`**; the
source checkout does not include firmware or the required Google tools.

The current target is `s22a17.20261215.02`, package revision `telephony`.
The archive contains CAT/vendor files and must remain private.

## Before starting

Use Windows 10/11 with Windows PowerShell 5.1. Extract the whole archive into
a new short path such as `C:\CAT-A17`. Back up important data, charge the phone
to at least 50%, and connect only one CAT. Its bootloader must be unlocked.

Run `install-clean.cmd` and choose Russian or English, then select a mode:

| Mode | Procedure | Internal data |
| --- | --- | --- |
| 1 / Enter | Restore V30, verify Android boots, install A17 | Erased |
| 2 | Verify existing V30, install A17 | Erased |
| 3 | Update a supported signed project A17 | Preserved |

Modes 1/2 require an actual V30 Android boot: build
`LTE_S02113.11_N_S22Flip_0.030.03`, API 30, Enforcing, unlocked bootloader.
Complete setup, enable USB debugging and authorize the PC when prompted.
The A17 confirmation writes vbmeta/dtbo/boot/recovery/super and formats
metadata as ext4 and userdata as F2FS. Keep the bootloader unlocked.

Mode 1 uses the existing
[stock restore project](https://github.com/Arleckin75/cat-s22-flip-stock-restore).
After START it downloads official `v29.zip` (1,229,912,590 bytes) and
`v30.zip` (73,419,178 bytes) from `ota.googlezip.net` unless cached and verified.
They are not bundled. Type V30 before stock writes; stock recovery is returned
first. Allow 12 GiB free working space. Modes 2/3 skip those downloads.

## Updating without erasing data

Mode 3 accepts these signed project builds, including reapplying `.15.02`:

- `s22a17.20261213.01` through `s22a17.20261213.05`;
- `s22a17.20261214.06` through `s22a17.20261214.08`;
- `s22a17.20261215.01` and `s22a17.20261215.02`.

Boot the installed Android, enable USB debugging, authorize the PC and unlock
the phone. The installer checks the build, signed framework and security
state. Type UPDATE to write dtbo/boot/recovery/super. It does not write vbmeta,
format data or restore V30. Unknown, later, stock and userdebug builds are
rejected. Do not select a clean mode to bypass an error unless you intend to wipe.

## During installation

Keep USB connected. The installer checks that Android and the bootloader
belong to the same phone, even when their USB serials differ. Every partition
write must report Sending/Writing OKAY; an error stops the script.

If the bootloader driver is missing, Windows may ask for administrator
permission to configure its built-in Microsoft WinUSB driver. This step uses
the bundled stock helper, downloads nothing and stops on UAC refusal.

After A17 boots, unlock it, authorize ADB if asked and press Enter. The script
checks the target build, `user`/`release-keys`, Enforcing, unlocked user and
kernel #12. Updates also compare the device and a hash of the user-0 Android
ID. This continuity check does not verify every app or file. Keep
`installer-logs` private.

## Verification

The `.15.02` system passed two automatic LTE/IMS registrations with A1 BG,
mobile internet with Wi-Fi off, both VoLTE call directions with two-way audio,
and both SMS directions over IMS. Those phone tests flashed **super only**.
Full-package clean installation and the four-image update remain untested.

Installer tests use mocked transport. Signed-image, APK/APEX and VINTF checks
passed. The package retains the Q2805 2000 mAh battery correction and kernel
executable #12; corrected charge reporting and battery life still need phone
testing. Other operators and VoWiFi were not tested in this cycle. See the
[ROM README](../../../README.md) for other limitations.

The package includes Google platform-tools 37.0.3. `SHA256SUMS` covers the
payload, `INSTALLER-SHA256SUMS` covers scripts and instructions, and the adjacent
`.zip.sha256` covers the archive. Run `install-clean.cmd -VerifyOnly` to check
packaged files and Google signatures without phone commands or downloads.

## Working on the installer

Source templates must be packaged first: the packager embeds the SHA256SUMS
fingerprint instead of __PAYLOAD_SHA256__. Installer scripts belong in installer/;
only install-clean.cmd belongs in the archive root.

Synthetic checks (mocked transport; no phone commands or Windows device changes):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-installer.ps1 -TestRoot C:\temp\cat-installer-tests
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-clean-launcher.ps1 -TestRoot C:\temp\cat-installer-tests
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-bootloader-driver.ps1 -TestRoot C:\temp\cat-installer-tests
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-device-identity.ps1 -TestRoot C:\temp\cat-installer-tests
```
