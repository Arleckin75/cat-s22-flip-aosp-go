# Windows installer for Android 17

This folder contains the installer source for the private CAT S22 Flip tester
archive. To install the ROM, use the packaged **`install-clean.cmd`**; the
source checkout does not include firmware or the required Google tools.

The current target is `s22a17.20261225.07`, package revision `battery-vmbms`.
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

Mode 3 accepts these signed project builds, including reapplying `.25.07`:

- `s22a17.20261213.01` through `s22a17.20261213.05`;
- `s22a17.20261214.06` through `s22a17.20261214.08`;
- `s22a17.20261215.01` through `s22a17.20261215.03`;
- `s22a17.20261216.01` through `s22a17.20261216.03`;
- `s22a17.20261217.01`;
- `s22a17.20261218.03`;
- `s22a17.20261219.02` and `s22a17.20261219.03`;
- `s22a17.20261221.02` and `s22a17.20261222.02`;
- `s22a17.20261224.04` and `s22a17.20261224.05`;
- `s22a17.20261225.01`, `s22a17.20261225.02`, `s22a17.20261225.06` and
  `s22a17.20261225.07`.

Boot the installed Android, enable USB debugging, authorize the PC and unlock
the phone. The installer checks the build, signed framework and security
state. Type UPDATE to write dtbo/boot/recovery/super. It does not write vbmeta,
format data or restore V30. Unknown, later, stock and userdebug builds are
rejected. Do not select a clean mode to bypass an error unless you intend to wipe.

The phone needs at least 30% battery (all modes). If an update stops between
the first write and the first successful boot, run the same extracted package
again, choose mode 3, hold the phone in the bootloader and type RESUME: the
same four images are written again and data is kept. The saved state is in
`installer-logs/update-pending.json`.

## During installation

Keep USB connected. The installer checks that Android and the bootloader
belong to the same phone, even when their USB serials differ. Every partition
write must report Sending/Writing OKAY; an error stops the script.

If the bootloader driver is missing, Windows may ask for administrator
permission to configure its built-in Microsoft WinUSB driver. This step uses
the bundled stock helper, downloads nothing and stops on UAC refusal. The elevated
step re-checks the helper's SHA256 in memory and compiles exactly those bytes; it logs
under `%WINDIR%\Logs` (not writable by ordinary users) and the installer copies the
log to `installer-logs/winusb-install.log` afterwards.

After A17 boots, unlock it, authorize ADB if asked and press Enter. The script
checks the target build, `user`/`release-keys`, Enforcing, unlocked user and
kernel #17. Updates also compare the device and a hash of the user-0 Android
ID. This continuity check does not verify every app or file. Keep
`installer-logs` private.

## Verification

Signed `.25.07` (Lawnchair in place of Launcher3, Cover cards 0.7) passed
signature, image and full VINTF checks. This build and this package's three
modes were not run on a phone. An update loses the Launcher3 home layout.

Signed `.24.05` (kernel #17; fixes outer-screen colors and two Settings crashes,
adds the Cover cards app, disabled by default) passed signature, image and full
VINTF checks. Its `super` was flashed on the owner's phone over `.24.04` with
data kept; boot, Enforcing, the disabled state and the enable question were
checked. This package's three modes were not run on a phone.

Signed `.22.02` (kernel #17 and `.21.02`'s framework; adds the policy_control
immersive mode and a status bar page in Settings > Display > Custom screen)
passed signature, image and full VINTF checks. Its `super` was flashed on the
owner's phone over `.22.01` with data kept; boot, Enforcing, data and services
were checked and the new page was used on the phone. The cover display with
the lid closed was not checked. This package's three modes were not run on a
phone.

Signed `.21.02` (same kernel #17 and framework as `.19.03`; the expressive
Settings design is turned off) passed signature, image and full VINTF checks.
Its `super` was flashed on the owner's phone over a diagnostic `.21.01` with
data kept; boot, Enforcing, data and services were checked. The owner has not
yet judged how Settings looks and feels. This package's three modes were not
run on a phone.

Signed `.19.03` (kernel #17) passed signature, image, full VINTF and packaged
installer checks. Its `boot`, `recovery` and `super` were flashed on the
owner's phone over `.19.02` with data kept; MTP/PTP switching, file copying,
touch and keypad were checked. This package's three modes were not run on a
phone, and calls and SMS were not tested on this build (no SIM).

Signed `.17.01` restores the missing private V30 VM-BMS estimator. Build,
strict ARM32 ELF checks, signatures, image roundtrip, full VINTF and 18 phone
boot checks pass. The super-only update preserved the data marker and the
indicator rose from 73 to 77%, with owner confirmation on screen. VM-BMS and
system_server kept their PIDs. Powered-off charging was confirmed working by the
owner on 2026-12-18 (not measured); battery-life improvement remains untested. The full-package clean installation and
four-image update were not tested on that version.

Earlier `.16.03` passed the background Clock alarm and physical asleep-volume
checks; `.15.02` passed LTE/IMS, data, VoLTE and SMS with A1 BG. Those physical
tests were not repeated on `.17.01` or `.18.03`. Real-glove sensitivity, actual SD
adoption and every cover-status transition remain untested. No SD is
automatically formatted. Android security patch level is 2026-06-05; no new
security fixes are included. See the [feature matrix](../../../docs/A17_STOCK_PARITY.md).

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
