# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Run the real launcher in isolated child PowerShell processes. All transports,
# package validators and child-phase invocations are replaced with mocks.
param([Parameter(Mandatory=$true)][string]$TestRoot)
$ErrorActionPreference = 'Stop'
$source = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path $TestRoot ([Guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Force -Path $fixture)
Copy-Item -LiteralPath (Join-Path $source 'installer-common.ps1') -Destination $fixture
$launcher = Get-Content -LiteralPath (Join-Path $source 'install-clean.ps1') -Raw -Encoding UTF8
$launcher = $launcher.Replace(". (Join-Path `$PSScriptRoot 'installer-common.ps1')", ". (Join-Path `$PSScriptRoot 'installer-common.ps1')`n    . (Join-Path `$PSScriptRoot 'overrides.ps1')")
Set-Content -LiteralPath (Join-Path $fixture 'install-clean.ps1') -Value $launcher -Encoding UTF8
@'
$global:Events = New-Object 'System.Collections.Generic.List[string]'
function Event([string]$Name) {
    $global:Events.Add($Name)
    $global:Events | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'events.json') -Encoding UTF8
}
function Test-InstallerPackage([string]$Root) { Event 'package'; return @{build='s22a17.20261219.03';package_revision='battery-vmbms';images=@{'super.img'=@{sha256='TEST-SUPER'}}} }
function Assert-AndroidSnapshot([hashtable]$Values, [string]$Phase) { if ($Values.phase -cne $Phase) { throw 'Saved snapshot lost' } }
function Test-ChecksumList([string]$Root, [string]$ExpectedListHash) { Event 'stock-payload'; return @{} }
function Start-Transcript { param([string]$LiteralPath) Event 'transcript' }
function Stop-Transcript { Event 'stop-transcript' }
function Confirm-InstallerAction([string]$Token, [string]$En, [string]$Ru) { Event ('confirm-'+$Token); if ($Token -eq 'UPDATE' -and $env:CAT_TEST_SCENARIO -eq 'update-cancel') { throw 'Cancelled update' } }
function Read-InstallerInput([string]$En,[string]$Ru) {
    Event 'choice'
    if ($En -like 'RESUME*') { return 'RESUME' }
    if ($env:CAT_TEST_SCENARIO -like 'update*') { return '3' }
    switch ($env:CAT_TEST_SCENARIO) {
        'skip' { return '2' }
        'skip-wrong-bootloader' { return '2' }
        'wrong-v30' { return '2' }
        'cancel' { return 'Q' }
        default { return '1' }
    }
}
function Wait-VerifiedAndroid([string]$Phase) {
    Event ('verify-'+$Phase)
    if ($env:CAT_TEST_SCENARIO -eq 'wrong-v30') { throw 'Synthetic wrong firmware' }
    if ($env:CAT_TEST_SCENARIO -like 'update-resume*' -and $Phase -ne 'A17') { throw 'Resume checked a source Android' }
    if ($Phase -eq 'UpdateSource' -and $env:CAT_TEST_SCENARIO -eq 'update-bad-source') { throw 'Bad update source' }
    $serial='TEST-ANDROID'
    if ($Phase -eq 'A17' -and $env:CAT_TEST_SCENARIO -eq 'update-wrong-phone') { $serial='OTHER' }
    return [pscustomobject]@{Serial=$serial;Snapshot=@{phase=$Phase}}
}
function Invoke-CatTool([string]$Tool, [string[]]$Arguments) {
    if ($Arguments.Count -eq 4 -and $Arguments[0] -ceq '-s' -and $Arguments[2] -ceq 'getvar' -and $Arguments[3] -ceq 'serialno') {
        if (-not $global:Events.Contains('reboot-bootloader') -and $env:CAT_TEST_SCENARIO -notlike 'update-resume*') { throw 'Identity check before bootloader transition' }
        Event 'identity'
        $identity = 'TEST-ANDROID'
        if ($env:CAT_TEST_SCENARIO -in @('skip-wrong-bootloader','update-wrong-bootloader')) { $identity = 'OTHER-ANDROID' }
        return @{ExitCode=0;Text=('serialno: '+$identity)}
    }
    if (($Arguments -join ' ') -cne '-s TEST-ANDROID reboot bootloader') { throw 'Unexpected mocked transport call' }
    if ($env:CAT_TEST_SCENARIO -like 'update*') {
        if ($env:CAT_TEST_SCENARIO -like 'update-resume*') { throw 'Resume must not reboot through ADB' }
        if (-not $global:Events.Contains('verify-UpdateSource') -or -not $global:Events.Contains('confirm-UPDATE')) { throw 'Reboot before source/UPDATE confirmation' }
    } elseif (-not $global:Events.Contains('verify-V30') -or -not $global:Events.Contains('confirm-A17')) { throw 'Reboot before V30/wipe confirmation' }
    Event 'reboot-bootloader'
    return @{ExitCode=0;Text='OKAY'}
}
function Get-CatFastbootCandidates {
    if ($env:CAT_TEST_SCENARIO -in @('wrong-bootloader','skip-wrong-bootloader','update-wrong-bootloader')) { return 'OTHER-CAT' }
    if ($env:CAT_TEST_SCENARIO -in @('update-driver','update-driver-cancel') -and -not $global:Events.Contains('repair-driver')) { return @() }
    return 'TEST-CAT'
}
function Repair-CatBootloaderDriver {
    if (-not $global:Events.Contains('confirm-UPDATE')) { throw 'Driver setup before UPDATE confirmation' }
    Event 'repair-driver'
    if ($env:CAT_TEST_SCENARIO -eq 'update-driver-cancel') { throw 'Windows administrator prompt cancelled' }
}
function Invoke-A17ImageInstall([string]$Serial) {
    if ($Serial -cne 'TEST-CAT' -or -not $global:CatS22Installer.V30Verified -or -not $global:Events.Contains('identity')) { throw 'A17 before verified V30 / wrong phone' }
    Event 'install-A17'
    if ($env:CAT_TEST_SCENARIO -eq 'a17-fail') { throw 'Synthetic A17 write failure' }
}
function Invoke-A17ImageUpdate([string]$Serial) {
    if ($Serial -cne 'TEST-CAT' -or -not $global:CatS22Installer.UpdateSource -or $global:CatS22Installer.V30Verified -or -not $global:Events.Contains('identity')) { throw 'Update gate error' }
    Event 'update-A17'
    if ($env:CAT_TEST_SCENARIO -eq 'update-fail') { throw 'Synthetic update failure' }
}
function Assert-CatBattery([string]$Serial) {
    Event 'battery'
    if ($env:CAT_TEST_SCENARIO -eq 'update-low-battery') { throw 'Synthetic low battery' }
}
function Get-UserDataMarker([string]$Serial) {
    Event 'marker'
    if ($env:CAT_TEST_SCENARIO -eq 'update-no-marker') { throw 'No data marker' }
    if ($env:CAT_TEST_SCENARIO -eq 'update-changed-data' -and $global:Events.Contains('verify-A17')) { return 'changed' }
    return 'same-marker'
}
function powershell.exe {
    $arguments = @($args)
    $fileIndex = [Array]::IndexOf($arguments, '-File')
    $phase = Split-Path $arguments[$fileIndex+1] -Leaf
    Event $phase
    $global:LASTEXITCODE = 0
    if ($phase -eq 'restore-v30-phase.ps1') {
        if ($env:CAT_TEST_SCENARIO -eq 'stock-fail') { $global:LASTEXITCODE = 1; return }
        $receiptIndex = [Array]::IndexOf($arguments,'-Receipt')
        $runIndex = [Array]::IndexOf($arguments,'-RunId')
        $rootIndex = [Array]::IndexOf($arguments,'-PackageRoot')
        $runId = $arguments[$runIndex+1]
        if ($env:CAT_TEST_SCENARIO -eq 'bad-receipt') { $runId = 'wrong-run' }
        @{run_id=$runId;package_root=$arguments[$rootIndex+1];bootloader_serial='TEST-CAT';stock_writes_completed=$true} |
            ConvertTo-Json | Set-Content -LiteralPath $arguments[$receiptIndex+1] -Encoding UTF8
    } else { throw 'Unexpected child tool' }
}
'@ | Set-Content -LiteralPath (Join-Path $fixture 'overrides.ps1') -Encoding UTF8
$executable = Join-Path $PSHOME 'powershell.exe'
try {
    foreach ($scenario in @('restore','skip','wrong-v30','stock-fail','bad-receipt','cancel','verify-only','a17-fail','wrong-bootloader','skip-wrong-bootloader','update-wrong-bootloader','update','update-bad-source','update-cancel','update-fail','update-no-marker','update-changed-data','update-wrong-phone','update-driver','update-driver-cancel','update-low-battery','update-resume','update-resume-wrong-phone')) {
        $env:CAT_TEST_SCENARIO = $scenario
        $pending = Join-Path $fixture 'installer-logs/update-pending.json'
        Remove-Item -LiteralPath $pending -Force -ErrorAction SilentlyContinue
        if ($scenario -eq 'restore') {
            [void](New-Item -ItemType Directory -Force -Path (Split-Path $pending))
            Set-Content -LiteralPath $pending -Value '{}' -Encoding UTF8
        }
        if ($scenario -like 'update-resume*') {
            [void](New-Item -ItemType Directory -Force -Path (Split-Path $pending))
            $serial = if ($scenario -eq 'update-resume') { 'TEST-ANDROID' } else { 'OTHER-SAVED' }
            @{ build='s22a17.20261219.03'; super_sha256='TEST-SUPER'; android_serial=$serial
               source_boot=@{phase='UpdateSource'}; data_marker='same-marker' } |
                ConvertTo-Json | Set-Content -LiteralPath $pending -Encoding UTF8
        }
        $arguments = @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $fixture 'install-clean.ps1'),'-Language','en')
        if ($scenario -eq 'verify-only') { $arguments += '-VerifyOnly' }
        & $executable @arguments *> (Join-Path $fixture ($scenario+'.log'))
        $code = $LASTEXITCODE
        $events = Get-Content -LiteralPath (Join-Path $fixture 'events.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        $success = $scenario -in @('restore','skip','verify-only','update','update-driver','update-resume')
        if (($code -eq 0) -ne $success) { throw "Unexpected exit $code in $scenario; see $fixture" }
        $stockCount = @($events | Where-Object { $_ -eq 'restore-v30-phase.ps1' }).Count
        $a17Count = @($events | Where-Object { $_ -eq 'install-A17' }).Count
        if ($stockCount -ne [int]($scenario -in @('restore','stock-fail','bad-receipt','a17-fail','wrong-bootloader'))) { throw "Stock path error: $scenario" }
        if ($a17Count -ne [int]($scenario -in @('restore','skip','a17-fail'))) { throw "A17 path error: $scenario" }
        $kept = Test-Path -LiteralPath $pending
        if ($scenario -in @('restore','update','update-driver','update-resume') -and $kept) { throw "Pending update not cleared: $scenario" }
        if ($scenario -in @('update-fail','update-wrong-phone') -and -not $kept) { throw "Pending update not kept: $scenario" }
        $bootCount = @($events | Where-Object { $_ -eq 'verify-A17' }).Count
        if ($bootCount -ne [int]($scenario -in @('restore','skip','update','update-changed-data','update-wrong-phone','update-driver','update-resume'))) { throw "User boot validation error: $scenario" }
        if ($scenario -eq 'verify-only' -and ($events -join ',') -cne 'package,stock-payload') { throw 'VerifyOnly reached phone or interaction' }
        if ($scenario -like 'update*') {
            if ($events -contains 'verify-V30' -or $events -contains 'install-A17' -or $events -contains 'restore-v30-phase.ps1' -or $events -contains 'confirm-A17' -or $events -contains 'confirm-START') { throw 'Update entered clean/stock/download path' }
            $updateCount=@($events | Where-Object { $_ -eq 'update-A17' }).Count
            if ($updateCount -ne [int]($scenario -in @('update','update-fail','update-changed-data','update-wrong-phone','update-driver','update-resume'))) { throw "Update gate failure: $scenario" }
        }
        Write-Host "PASS launcher: $scenario (mocked phases, no phone commands)"
    }
} finally { Remove-Item Env:CAT_TEST_SCENARIO -ErrorAction SilentlyContinue }
Write-Host 'ALL CLEAN LAUNCHER FLOW TESTS PASSED'
