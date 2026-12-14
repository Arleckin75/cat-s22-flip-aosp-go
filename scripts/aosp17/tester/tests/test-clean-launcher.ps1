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
function Test-InstallerPackage([string]$Root) { Event 'package'; return @{build='s22a17.20261214.06';images=@{}} }
function Test-ChecksumList([string]$Root, [string]$ExpectedListHash) { Event 'stock-payload'; return @{} }
function Start-Transcript { param([string]$LiteralPath) Event 'transcript' }
function Stop-Transcript { Event 'stop-transcript' }
function Confirm-InstallerAction([string]$Token, [string]$En, [string]$Ru) { Event ('confirm-'+$Token) }
function Read-InstallerInput([string]$En,[string]$Ru) {
    Event 'choice'
    switch ($env:CAT_TEST_SCENARIO) {
        'skip' { return '2' }
        'wrong-v30' { return '2' }
        'cancel' { return 'Q' }
        default { return '1' }
    }
}
function Wait-VerifiedAndroid([string]$Phase) {
    Event ('verify-'+$Phase)
    if ($env:CAT_TEST_SCENARIO -eq 'wrong-v30') { throw 'Synthetic wrong firmware' }
    return [pscustomobject]@{Serial='TEST-ANDROID';Snapshot=@{phase=$Phase}}
}
function Invoke-CatTool([string]$Tool, [string[]]$Arguments) {
    if (($Arguments -join ' ') -cne '-s TEST-ANDROID reboot bootloader') { throw 'Unexpected mocked transport call' }
    if (-not $global:Events.Contains('verify-V30') -or -not $global:Events.Contains('confirm-A17')) { throw 'Reboot before V30/wipe confirmation' }
    Event 'reboot-bootloader'
    return @{ExitCode=0;Text='OKAY'}
}
function Get-CatFastbootCandidates {
    if ($env:CAT_TEST_SCENARIO -eq 'wrong-bootloader') { return 'OTHER-CAT' }
    return 'TEST-CAT'
}
function Invoke-A17ImageInstall([string]$Serial) {
    if ($Serial -cne 'TEST-CAT' -or -not $global:CatS22Installer.V30Verified) { throw 'A17 before verified V30 / wrong phone' }
    Event 'install-A17'
    if ($env:CAT_TEST_SCENARIO -eq 'a17-fail') { throw 'Synthetic A17 write failure' }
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
    foreach ($scenario in @('restore','skip','wrong-v30','stock-fail','bad-receipt','cancel','verify-only','a17-fail','wrong-bootloader')) {
        $env:CAT_TEST_SCENARIO = $scenario
        $arguments = @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $fixture 'install-clean.ps1'),'-Language','en')
        if ($scenario -eq 'verify-only') { $arguments += '-VerifyOnly' }
        & $executable @arguments *> (Join-Path $fixture ($scenario+'.log'))
        $code = $LASTEXITCODE
        $events = Get-Content -LiteralPath (Join-Path $fixture 'events.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        $success = $scenario -in @('restore','skip','verify-only')
        if (($code -eq 0) -ne $success) { throw "Unexpected exit $code in $scenario; see $fixture" }
        $stockCount = @($events | Where-Object { $_ -eq 'restore-v30-phase.ps1' }).Count
        $a17Count = @($events | Where-Object { $_ -eq 'install-A17' }).Count
        if ($stockCount -ne [int]($scenario -in @('restore','stock-fail','bad-receipt','a17-fail','wrong-bootloader'))) { throw "Stock path error: $scenario" }
        if ($a17Count -ne [int]($scenario -in @('restore','skip','a17-fail'))) { throw "A17 path error: $scenario" }
        $bootCount = @($events | Where-Object { $_ -eq 'verify-A17' }).Count
        if ($bootCount -ne [int]($scenario -in @('restore','skip'))) { throw "User boot validation error: $scenario" }
        if ($scenario -eq 'verify-only' -and ($events -join ',') -cne 'package,stock-payload') { throw 'VerifyOnly reached phone or interaction' }
        Write-Host "PASS launcher: $scenario (mocked phases, no phone commands)"
    }
} finally { Remove-Item Env:CAT_TEST_SCENARIO -ErrorAction SilentlyContinue }
Write-Host 'ALL CLEAN LAUNCHER FLOW TESTS PASSED'
