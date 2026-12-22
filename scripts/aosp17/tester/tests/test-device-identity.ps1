# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Real write entrypoints with a mocked fastboot transport. No device commands.
param([Parameter(Mandatory=$true)][string]$TestRoot)
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'installer-common.ps1')
$global:CatS22Installer = @{ Root=$TestRoot; Fastboot='FAKE'; Language='en'; V30Verified=$true; AndroidSerial='ANDROID-A' }
$global:IdentityReply = 'serialno: ANDROID-B'
$global:WriteCount = 0
function Invoke-CatTool([string]$Tool,[string[]]$Arguments,[switch]$Quiet,[int]$Timeout=30) {
    if ($Arguments[0] -cne '-s' -or $Arguments[1] -cne 'USB-B') { throw 'Unexpected mock target' }
    if ($Arguments[2] -ceq 'getvar') {
        if ($Arguments[3] -ceq 'serialno') { return @{Text=$global:IdentityReply;ExitCode=0} }
        $values=@{product='msm8937';unlocked='yes';'is-userspace'='no'}
        return @{Text=($Arguments[3]+': '+$values[$Arguments[3]]);ExitCode=0}
    }
    $global:WriteCount++
    throw 'A write/reboot reached the mock transport'
}
function Must-Fail([scriptblock]$Body) {
    $caught=$false
    try { & $Body } catch { $caught=$true }
    if (-not $caught) { throw 'Expected identity rejection' }
}
# A genuine supported source snapshot: only the attached bootloader is wrong.
$global:CatS22Installer.UpdateSource=@{
    'sys.boot_completed'='1';selinux='Enforcing';'ro.build.version.sdk'='37';
    'ro.build.version.incremental'='s22a17.20261222.02';'ro.build.type'='user';
    'ro.build.tags'='release-keys';'ro.debuggable'='0';'ro.secure'='1';'ro.adb.secure'='1';
    user_state='RUNNING_UNLOCKED';'ro.boot.flash.locked'='0';
    'ro.product.system.device'='s22a64';'ro.product.system.name'='aosp_cat_s22a64';
    framework_sha256='f78ebed3a0d77c658741207f76ef369e86b5c39ae2f524c2af005e856a4c55ec'
}
foreach ($reply in @('serialno: ANDROID-B','serialno: android-a','serialno:', 'unrelated: ANDROID-A',
    "serialno: ANDROID-A`nserialno: ANDROID-B", "serialno: ANDROID-A`nserialno: ANDROID-A")) {
    $global:IdentityReply=$reply
    Must-Fail { Invoke-A17ImageInstall 'USB-B' }
    Must-Fail { Invoke-A17ImageUpdate 'USB-B' }
}
if ($global:WriteCount -ne 0) { throw 'Wrong/missing/ambiguous identity reached writes' }
foreach ($reply in @('serialno: ANDROID-A', "(bootloader) serialno: ANDROID-A`r`nFinished. Total time: 0.001s")) {
    $global:IdentityReply=$reply
    Assert-CatBootloaderIdentity 'USB-B' 'ANDROID-A'
}
foreach ($identity in @('', 'ANDROID-A extra', '192.168.1.2:5555')) {
    Must-Fail { Assert-CatBootloaderIdentity 'USB-B' $identity }
}
$global:CatS22Installer.AndroidSerial=''
Must-Fail { Invoke-A17ImageInstall 'USB-B' }
Must-Fail { Invoke-A17ImageUpdate 'USB-B' }
if ($global:WriteCount -ne 0) { throw 'Unbound identity reached writes' }
Write-Host 'PASS: different USB/Android serials accepted only with matching LK identity; swapped/missing/duplicate/case-mismatched identities block clean and update BEFORE writes'
