# Windows tester installer: V30 → clean A17

The only launch file is `install-clean.cmd` in the archive root. Its PowerShell
implementation and internal helpers are in `installer/`; do not launch them
separately. Run the CMD from the extracted private tester archive. It offers
Russian/English interaction and two paths:

1. Restore complete V30 using the included, unchanged
   [stock restore project](https://github.com/Arleckin75/cat-s22-flip-stock-restore),
   verify its actual Android 11 boot, then install A17 from scratch.
2. If V30 is already installed, verify it over authorized ADB and skip restoration.
   A different firmware cannot pass this gate.

Both paths erase internal user data during the A17 installation. Full V30
restoration also erases it. Keep the bootloader unlocked. Connect only one CAT.
The stock phase returns stock recovery before entering its fastbootd; it never
locks the bootloader. Original stock progress messages remain English. Only
platform-tools 37.0.3 are included. V29/V30 are NOT included: the existing stock
project downloads v29.zip (1,229,912,590 bytes) and v30.zip (73,419,178 bytes)
from ota.googlezip.net after the user selects restoration and confirms START.
The names, source and sizes are shown before consent. `stock-work` holds its
validated download cache and generated images. Skipping V30 restoration never
invokes the downloader.

The private package contains `s22a17.20261214.06`, normal-boot kernel #12, `.06`
DTBO, super and recovery, and disabled vbmeta. Recovery retains the `.06`
kernel #11; normal Android boot uses the separately tested #12 kernel. OTG remains
broken and investigation is paused. Keys use AOSP software KeyMint/Gatekeeper.

Packaging embeds a pinned `SHA256SUMS` fingerprint in the scripts. The list covers
firmware, tools, stock source and the ROM manifest; downloaded V29/V30 are
verified by the existing stock project against its own pinned hashes.
`INSTALLER-SHA256SUMS` covers the launcher scripts and bilingual instructions;
the ZIP has an external SHA-256 file. Raw source templates require packaging
before use. `-VerifyOnly` checks files and tool signatures without phone commands
or downloads:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer/install-clean.ps1 -PackageRoot . -VerifyOnly
```

After the V30 gate the installer requests an explicit A17/wipe confirmation,
writes vbmeta/dtbo/boot/recovery/super, then formats metadata as ext4 and
userdata as F2FS. Sending/Writing OKAY is required for every image and format.
Actual A17 boot, production security properties, user unlock and kernel #12
are checked over ADB. Setup, USB authorization and unlocking are performed
manually on the phone. Logs are private.

The current system/kernel passed actual boot and standard smoke checks.
On December 14 the owner confirmed that actual installation through the single
`install-clean.cmd` was tested and works. Synthetic failure tests, launcher-flow
tests and checksum-only checks also passed. Installation confirmation does not
replace physical hardware testing.

There is no separate A17 installer: its image writes and boot verification are
part of the same script after the V30 gate.

Synthetic checks, without phone tools:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-installer.ps1 -TestRoot 'C:\temp\cat-installer-tests'
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-clean-launcher.ps1 -TestRoot 'C:\temp\cat-installer-tests'
```
