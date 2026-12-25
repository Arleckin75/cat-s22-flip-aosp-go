# A17 release preparation

Private tester package **s22a17.20261225.02** is `.24.05` plus kernel #18 (CAT's
battery temperature table and the stock 45 °C warm limit), content kept below
the title bar, and the Cover cards 0.6 settings screen.
Signed-build, signature/image/full-VINTF and packaged installer checks pass.
This build has not been flashed on a phone: the kernel and the title-bar fix run
in `.25.01` on the owner's phone, and Cover cards 0.6 was installed there as an
app update. None of the three modes of this package has been run on a phone,
and clean installation is untested.

One `install-clean.cmd` supports V30 restoration plus clean install, verification
of existing V30 plus clean install, and a data-preserving update from signed
project `.13.01`–`.13.05`, `.14.06`–`.14.08`, `.15.01`–`.15.03`,
`.16.01`–`.16.03`, `.17.01`, `.18.03`, `.19.02`–`.19.03`, `.21.02`, `.22.02`, `.24.04`, `.24.05`, `.25.01` and `.25.02`.
Reapplying `.25.02` is allowed. Existing signature/security, device identity and driver
gates remain enabled. V29/V30 OTAs are not bundled; only the selected V30
restoration mode invokes the existing downloader.

All images and links remain private. Calls, SMS, real-glove sensitivity,
complete SD adoption and battery life were not tested on this build.
The Android security patch level stays 2026-06-05. See the
[installer instructions](../scripts/aosp17/tester/README.md) and
[feature validation matrix](A17_STOCK_PARITY.md).

Earlier December 14 private archive: signed `.08` with kernel #12 in both boot
and recovery, clean-install options 1/2 and data-preserving update option 3 in
one `install-clean.cmd`. The owner explicitly added update support, superseding
the earlier clean-only scope. The known `.01–.08` source signing metadata and
APK/APEX roles match `.08`. Offline build/signature/image/VINTF and simulated
installer checks pass; `.08` clean/update on a phone remain untested. See the
[installer](../scripts/aosp17/tester/README.md) for precise update gates and writes.

Earlier validation: signed `user` clean installation, actual boot and standard smoke passed;
no public image release yet.
The software KeyMint/Gatekeeper product is the release base. The failed
hardware-key experiment is excluded. No release files have been published.

Preparation on 2026-12-13: real `user` compilation and release signing passed.
The final archive passed independent signature verification for 152 APKs and
40 APEXes, with one whole PRESIGNED package unchanged. Signed images passed
super round-trip, packaged-file hash, user/security-property, SELinux,
kernel/DTB and full VINTF checks with all 40 APEXes extracted afresh.
Boot and recovery contain the same production kernel. After fresh full V30
restoration and verified Android 11 boot, clean signed A17 installation,
actual user boot and standard smoke passed. The phone confirms secure user
properties, Enforcing, unlocked user, non-root authorized ADB, F2FS data/ext4
metadata, no debugfs, and Framework/SystemUI/ART hashes matching the audited
images. Telephony was skipped without a SIM; publication remains pending.

Earlier December 14 tester packaging retained `.06` super/DTBO/recovery and installed the
separately boot/smoke-tested #12 normal-boot image. Recovery retains #11; the
same-kernel statement above describes the original December 13 set. The private
archive includes a common V30-to-A17 launcher and EN/RU instructions. Official
V29/V30 packages are downloaded by the existing stock project when needed,
not bundled. On December 14 the owner confirmed that actual installation
through the single `install-clean.cmd` was tested and works. Synthetic,
launcher-flow and checksum-only checks also passed.
OTG is still broken and its investigation is paused.

The diagnostic kernel failed the `user` requirement `CONFIG_DEBUG_FS=n`.
The production kernel profile disables debugfs and its dependent diagnostics;
the final check used the configuration extracted from its actual signed boot
image. No compatibility requirement was removed.

## Keys

`scripts/aosp17/release_keys.py` creates separate RSA-4096 release, platform,
shared, media, network-stack, SDK-sandbox, Bluetooth and NFC keys. It requires
an installed OpenSSL, never downloads one, and refuses to replace an existing
key. An audit compares the PEM, PKCS#8 and X.509 public keys and the saved
certificate fingerprints. Private material must remain outside this repo.

The owner's key set is stored in a restricted Windows profile directory,
with a restricted copy in the builder's `~/.android-certs/cat-s22-a17`.
Windows ACLs grant only the owner's SID access; the builder directory is
0700 and its files 0600. These keys are currently unencrypted files protected
by filesystem access control, not hardware-backed phone keys.

```powershell
python repo/scripts/aosp17/release_keys.py --out "$env:USERPROFILE/.android-certs/cat-s22-a17"
```

Without `--create`, this audits the existing set. Additional key roles for
the actual APEX payloads/containers are derived from target-files metadata;
the initial eight keys alone are not proof that all release signatures exist.
The 39 selected APEXes now have 78 separate container/payload roles, making
86 audited roles including the base set. The actual archive inventory then
identified 15 additional APK roles: 101 roles are now audited on Windows and
the builder. The inventory covers 152 APKs and 40 APEXes, including one whole
PRESIGNED APEX. Uninstalled test-module keys have not been generated. Actual
signed output passed independent verification again after the kernel correction.
Public certificate hashes may be shared. Private keys and signing archives
must not be committed or published.

## User build

Import the Lawnchair APK first ([AOSP17.md](AOSP17.md), `.25.06`); the build
stops without `device/cat/s22a64/lawnchair/Lawnchair.apk`.

Use only the preserved A17 wrapper and its build lock/memory guard. Default
behavior remains the tested `userdebug` path. A production candidate requires
an explicit unique build number and the `user` variant:

```sh
CAT_S22_A17_BUILD_VARIANT=user \
CAT_S22_A17_BUILD_NUMBER=s22a17.20261213.01 \
CAT_S22_A17_CHECK_ONLY=1 bash ~/scripts/build_s22a64_aosp17.sh
```

This mode performs graph analysis only, not image compilation. To request
images, target-files and the standard signing tools, replace CHECK_ONLY with
`CAT_S22_A17_TARGET_FILES=1`. Do not launch a second wrapper while analysis
or compilation is active. The wrapper rejects the hardware-key experiment
for `user` and checks software key package selection and UFFD GC. The preserved
A17 BoardConfig patches select CAF WLAN and the tested A17 policy, remove the
old permissive command-line flag and enable neverallow checks. The wrapper
refuses an unpatched A16 base BoardConfig before starting Soong.

`CAT_S22_A17_POLICY_ONLY=1` checks `sepolicy_neverallows` and the compiled
policy before committing to the full image compilation. It is not an image
build and does not establish a successful user boot.

`CAT_S22_A17_SIGNING_METADATA_ONLY=1` collects `apkcerts-list` and
`apexkeys.txt` from the actual product so its additional key requirements
can be prepared before the full image compilation.

Keep `development/scripts` visible to Soong. Its `python-symbol` module is
required by `care_map_generator`, which is a dependency of the standard
image reconstruction/signing tools. The A17 test-tree helper keeps this path;
older pre-existing `.find-ignore` markers need review because the helper
deliberately preserves markers it does not own.

The user transition changes compilation settings; it must not be reported
as a tiny rebuild. Keep the existing known-good phone
images and inspect the planned work and available disk before compilation.
`CAT_S22_A17_DRY_RUN=1` with `CAT_S22_A17_TARGET_FILES=1` plans the complete
image/archive/tool targets using Ninja's `-n`, without executing their build
commands. Check modes cannot be combined with this image planning mode.

The inherited vendor-init rule for Qualcomm's sensor debug property is scoped
to `userdebug_or_eng`, matching its declaration. The A17 patch series includes
this fix so a `user` policy does not reference a debug-only type.

Build the kernel in the separate kernel repository with
`CAT_S22_KERNEL_VARIANT=user bash build_cats22.sh` and refresh the private
kernel prebuilt before building the production Android images. This disables
`CONFIG_DEBUG_FS` and dependent diagnostics; the default diagnostic kernel is
not suitable for the `user` VINTF requirements. Check the configuration from
the actual packaged boot image, not only the source defconfig.
The production profile is published in kernel commit
[`09838b7bc`](https://github.com/Arleckin75/cat-s22-flip-kernel/commit/09838b7bc495c6885b1713c320e51b8ab238d13b).

## Signing

Build tags alone do not establish release signing. `sign_release.py` reads
the real `META/apkcerts.txt`, `META/apexkeys.txt` and user build properties.
Its default operation creates a plan without signing:

```sh
export JAVA_HOME="$HOME/aosp17/prebuilts/jdk/jdk21/linux-x86"
export PATH="$JAVA_HOME/bin:$PATH"
python3 scripts/aosp17/sign_release.py unsigned-target-files.zip \
  --keys "$HOME/.android-certs/cat-s22-a17" --plan release-signing-plan.json \
  --source-root "$HOME/aosp17" \
  --host-tools "$HOME/aosp17/out/host/linux-x86/bin"
```

Standalone signing/auditing should use the tree's selected JDK (currently
JDK 21), rather than relying on the builder's system Java 17. This does not
require manually sourcing envsetup or changing the running build environment.

Execution requires `--source-root` and runs AOSP signing from that matching
tree. Original certificates for installed APKs must exist there; otherwise
AOSP could silently skip certificate replacements in mac_permissions XML.
The helper also rejects aliases of one original certificate mapped to
different release identities.

Create the required additional keys before execution. The signing path uses
AOSP `sign_target_files_apks`: standard and nonstandard APK keys are mapped,
APEX containers and payloads use separate new key roles, and `-o` replaces the
recovery-verification certificate. Existing `PRESIGNED` vendor packages retain
their signatures. Signing refuses an existing output archive and refuses
to relabel a `userdebug` build as `user`.

Exact planning inventories both standalone APKs and APKs extracted from APEX
payloads with AOSP deapexer, including compressed APEX containers. Whole
PRESIGNED APEX payloads remain opaque and unchanged. An installed
package without metadata is rejected. Unused APK certificate groups in the
global metadata map to the existing release key without creating test-only
identities; a certificate shared with an installed package retains its own
role. Execution requires this inventory and infers the host bin directory
from `--signer`. A plan without host tools is an unfiltered metadata estimate.

After signing, independently verify actual APK/APEX signatures and APEX AVB
payload keys, release tags, `ro.build.type=user`, `ro.debuggable=0`,
`ro.secure=1`, authenticated ADB, absence of su/permissive domains, software
key selection, image hashes and full VINTF. Generate flashable images from
the signed archive; the unsigned build's super is not a signed release image.
The final production candidate passed these offline checks and subsequent
clean phone installation, actual boot and standard smoke. This is validation
on one project phone, not Android certification or a public distribution.

`audit_release.py` verifies actual APK certificates, including APKs inside
resigned APEX payloads, and both APEX container certificates and payload AVB
signatures/public keys. It compares PRESIGNED APKs and whole PRESIGNED APEXes
byte for byte with the unsigned source archive. It also checks user/security
properties, release tags, and absence of su or embedded ADB keys. It writes
a success report only after those checks pass. The final archive passed this
audit (152 APKs and 40 APEXes). Policy/image checks and full VINTF also passed
separately. Clean-install boot and standard phone smoke subsequently passed.

APK/APEX signing does not enable boot-chain AVB. The existing disabled
vbmeta/unlocked-bootloader setup is not a locked verified-boot configuration.
Never lock the CAT bootloader for these custom images.

## Clean installation validation

Build-host preparation (December 15): the private Image.gz-dtb, base DTB and
DTBO inputs now match battery2, retaining the tested #12 executable. Historical
`.08` manifests/reports stay frozen; a new prepared-source manifest records
the changed inputs. For kernel build and packaging, use the same exported
`CAT_S22_KERNEL_VARIANT=user` or explicitly select one `OUT` for both commands.
The shared path helper selects `out-<branch>-user`; the packer rejects missing
configuration or user configurations with DEBUG_FS/FHANDLE enabled.
These source/input checks did not build or install a new Android release.

Clean-install scope: signing, a real `user` build and clean installation.
Updates from known signed project A17 releases use option 3 without these
formats or V30 restoration; see the current installer rules above.
The installation procedure starts from a verified V30 firmware base and
uses an explicitly approved userdata/metadata wipe.
Per the owner's December 14 instruction, the common tester launcher offers
complete V30 restoration, or skips restoration if already installed V30 passes
actual Android 11 verification over authorized ADB. Both paths install A17
cleanly and format userdata/metadata with explicit confirmation.
Follow the [flashing instructions](FLASHING_A17.md), using the existing stock
restore project for the stock stage.

Every flash still needs a separate explicit owner approval, including images,
hashes, affected partitions and any wipe. No installation is performed by
the key/signing scripts.

1. First release-key installation: use a clean install from verified V30.
   Existing test-key package data must not be assumed compatible with the new
   platform certificates. Use the actual signed `user` boot/recovery/super
   set and compatible DTBO/vbmeta; do not silently mix in debug images.
2. With the owner's explicit wipe approval, format userdata as F2FS and
   metadata as ext4 using the locally verified fastboot 37.0.3. Version
   37.0.1 crashes after local mkfs without sending userdata; erase alone
   leaves metadata unformatted under the current Enforcing policy.
3. Check real Android boot, user-data unlock, Enforcing and basic functions.
   A production user build does not provide `adb root`. If ADB is needed,
   the owner enables and authorizes it normally; do not embed an ADB key.

Clean-install boot and standard smoke passed on the project phone. Proprietary vendor, camera
and other stock inputs remain private; the current full image set is not an
open-source-only distribution package.
