# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Driver and elevation mocks only; never alters Windows devices or the phone.
param([Parameter(Mandatory=$true)][string]$TestRoot)
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'installer-common.ps1')
$global:CatS22Installer=@{Root=$TestRoot;Language='en'}
$global:UsbState=@()
$global:DriverEvents=New-Object 'System.Collections.Generic.List[string]'
$global:BadHelper=$false
$global:CancelElevation=$false
$global:DriverProgram=''
function Get-CatBootloaderUsbState { return $global:UsbState }
function Test-ChecksumList([string]$Root,[string]$ExpectedListHash,[string[]]$RequiredPaths) {
    if ($RequiredPaths.Count -ne 1 -or $RequiredPaths[0] -cne 'stock-restore/WinUsbDriver.cs') { throw 'Unpinned driver dependency' }
    $global:DriverEvents.Add('checksum')
    if ($global:BadHelper) { throw 'Wrong helper hash' }
    return @{ 'stock-restore/WinUsbDriver.cs' = ('ab' * 32) }
}
function Invoke-CatDriverElevation([string]$EncodedCommand) {
    $global:DriverEvents.Add('elevate')
    $global:DriverProgram=[Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($EncodedCommand))
    $tokens=$null; $errors=$null
    $null=[Management.Automation.Language.Parser]::ParseInput($global:DriverProgram,[ref]$tokens,[ref]$errors)
    if ($errors.Count) { throw "Invalid elevated script: $errors" }
    if ($global:DriverProgram -match '(?i)fastboot|adb\.exe|https?://|restore-stock-v30\.ps1') { throw 'Driver setup reached firmware/download code' }
    if ($global:CancelElevation) { throw 'UAC cancelled' }
}
function Check([bool]$Condition,[string]$Message) { if (-not $Condition) { throw $Message } }
function Must-Fail([scriptblock]$Body) { $caught=$false; try { & $Body } catch { $caught=$true }; Check $caught 'Expected failure' }
Repair-CatBootloaderDriver
Check ($global:DriverEvents.Count -eq 0) 'No USB bootloader invoked driver setup'
$global:UsbState=@([pscustomobject]@{InstanceId='USB\VID_18D1&PID_D00D\TEST-CAT';NeedsDriver=$false;NeedsInterface=$false})
Repair-CatBootloaderDriver
Check ($global:DriverEvents.Count -eq 0) 'Healthy driver was modified'
$global:UsbState[0].NeedsDriver=$true
Repair-CatBootloaderDriver
Check (($global:DriverEvents -join ',') -ceq 'checksum,elevate') 'Elevation before helper validation'
Check ($global:DriverProgram -match 'Add-Type' -and $global:DriverProgram -match 'Select-Object -Unique') 'Missing helper or existing-interface preservation'
Check ($global:DriverProgram -match 'Add-Type -TypeDefinition' -and $global:DriverProgram -notmatch 'Add-Type -Path') 'Elevated helper is not compiled from verified bytes'
Check ($global:DriverProgram -match [regex]::Escape(('ab' * 32)) -and $global:DriverProgram -match 'changed after verification') 'Elevated process does not re-check the helper hash'
$writes = @($global:DriverProgram -split '\n' | Where-Object { $_ -match 'Out-File' })
Check ($writes.Count -ge 2 -and @($writes | Where-Object { $_ -notmatch 'Out-File -LiteralPath \$log ' }).Count -eq 0 -and $global:DriverProgram -notmatch 'installer-logs') 'Elevated script writes outside the protected log'
Check ($global:DriverProgram -match "GetFolderPath\('Windows'\)" -and $global:DriverProgram -match 'Logs\\CatS22-winusb-[0-9a-f]{32}\.log') 'Elevated log is not in the protected Windows Logs folder'
Must-Fail { Repair-CatBootloaderDriver }
Check ($global:DriverEvents.Count -eq 2) 'Repeated driver install was allowed'
$global:DriverEvents.Clear();$global:CatS22Installer.DriverTried=$false
$global:UsbState[0].NeedsDriver=$false;$global:UsbState[0].NeedsInterface=$true
Repair-CatBootloaderDriver
Check ($global:DriverProgram -notmatch 'Add-Type') 'Existing healthy driver was reinstalled for missing interface'
$global:DriverEvents.Clear();$global:CatS22Installer.DriverTried=$false;$global:BadHelper=$true
Must-Fail { Repair-CatBootloaderDriver }
Check (($global:DriverEvents -join ',') -ceq 'checksum') 'Unverified helper reached elevation'
$global:DriverEvents.Clear();$global:CatS22Installer.DriverTried=$false;$global:BadHelper=$false;$global:CancelElevation=$true
Must-Fail { Repair-CatBootloaderDriver }
Check (($global:DriverEvents -join ',') -ceq 'checksum,elevate') 'UAC failure path changed'
Write-Host 'PASS: no-op/healthy, pinned helper before UAC, interface-only repair, one attempt, tamper/UAC rejection, generated PS syntax; NO DEVICE CHANGES'
