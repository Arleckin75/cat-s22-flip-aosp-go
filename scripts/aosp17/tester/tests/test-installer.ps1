# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Synthetic transport only. No adb/fastboot or real stock restore is executed.
param([Parameter(Mandatory=$true)][string]$TestRoot)
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'installer-common.ps1')
$realTransport = (Get-Command Invoke-CatTool).ScriptBlock
$global:CatS22Installer = @{ Root = $TestRoot; Language = 'en'; Fastboot = 'FAKE-NOT-AN-EXECUTABLE'; V30Verified = $false; AndroidSerial = 'TEST-ANDROID' }
$global:CatS22TestCalls = New-Object 'System.Collections.Generic.List[object]'
$global:CatS22TestFailAt = ''
function Invoke-CatTool([string]$Tool, [string[]]$Arguments, [int]$Timeout = 30, [switch]$Quiet, [switch]$AllowFailure) {
    $global:CatS22TestCalls.Add(@{ Tool = $Tool; Args = @($Arguments) })
    if ($Arguments[0] -eq 'devices') { return [pscustomobject]@{ ExitCode = 0; Text = 'TEST-CAT device product:S22FLIP model:S22_FLIP' } }
    if ($Arguments[0] -ne '-s' -or $Arguments[1] -ne 'TEST-CAT') { throw 'Unpinned transport call in synthetic test' }
    if ($Arguments[2] -eq 'getvar') {
        $name = $Arguments[3]; $value = @{ product = 'msm8937'; unlocked = 'yes'; 'is-userspace' = 'no'; serialno = 'TEST-ANDROID' }[$name]
        return [pscustomobject]@{ ExitCode = 0; Text = "${name}: $value" }
    }
    if ($Arguments[2] -eq 'reboot') { return [pscustomobject]@{ ExitCode = 0; Text = 'OKAY' } }
    $partition = $Arguments[3]
    if ($partition -eq $global:CatS22TestFailAt) {
        return [pscustomobject]@{ ExitCode = 0; Text = 'Info: format successful' }
    }
    return [pscustomobject]@{ ExitCode = 0; Text = "Sending '$partition' (1 KB) OKAY`nWriting '$partition' OKAY" }
}
function Assert-Test([bool]$Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
function Expect-Error([scriptblock]$Body) {
    $caught = $false
    try { & $Body } catch { $caught = $true }
    Assert-Test $caught 'Expected a failure'
}

Expect-Error { Invoke-A17ImageInstall 'TEST-CAT' }
Assert-Test ($global:CatS22TestCalls.Count -eq 0) 'A17 ran before existing V30 boot'
Write-Host 'PASS: no writes before existing V30 verification'
$stock = @{ 'sys.boot_completed' = '1'; selinux = 'Enforcing'; 'ro.build.version.sdk' = '30'; 'ro.boot.flash.locked' = '0'; 'ro.build.version.incremental' = 'LTE_S02113.11_N_S22Flip_0.030.03' }
Assert-AndroidSnapshot $stock 'V30'
$stock['ro.build.version.sdk'] = '37'
Expect-Error { Assert-AndroidSnapshot $stock 'V30' }
Write-Host 'PASS: an A17/other Android cannot pass the V30 gate'
$global:CatS22V30Fixture = $stock.Clone(); $global:CatS22V30Fixture['ro.build.version.sdk'] = '30'
function Get-AndroidSnapshot([string]$Serial, [string]$Phase) { return $global:CatS22V30Fixture }
$checkedStock = Get-VerifiedV30
Assert-Test ($checkedStock.Serial -ceq 'TEST-CAT') 'Existing V30 identity check failed'
$global:CatS22V30Fixture['ro.build.version.sdk'] = '37'
Expect-Error { Get-VerifiedV30 }
Assert-Test (-not @($global:CatS22TestCalls | Where-Object { $_.Args[2] -eq 'flash' -or $_.Args[2] -eq 'reboot' }).Count) 'Wrong initial firmware caused phone writes'
$global:CatS22TestCalls.Clear()
Write-Host 'PASS: existing V30 accepted; wrong initial firmware stops without writes/restoration'
$global:CatS22Installer.V30Verified = $true
Invoke-A17ImageInstall 'TEST-CAT'
$writes = @($global:CatS22TestCalls | Where-Object { $_.Args[2] -ne 'getvar' } | ForEach-Object { $_.Args[2..($_.Args.Count - 1)] -join ' ' })
Assert-Test ($writes.Count -eq 8) 'Wrong A17 action count'
Assert-Test ($writes[0] -like 'flash vbmeta *') 'Wrong image order'
Assert-Test ($writes[4] -like 'flash super *') 'Super was not last image'
Assert-Test ($writes[5] -eq 'format:ext4 metadata' -and $writes[6] -eq 'format:f2fs userdata' -and $writes[7] -eq 'reboot') 'Wrong format/reboot order'
Write-Host 'PASS: five images, both formats and reboot, all pinned to TEST-CAT'
$global:CatS22TestCalls.Clear(); $global:CatS22TestFailAt = 'metadata'
Expect-Error { Invoke-A17ImageInstall 'TEST-CAT' }
Assert-Test (-not @($global:CatS22TestCalls | Where-Object { $_.Args[2] -eq 'reboot' -or ($_.Args.Count -gt 3 -and $_.Args[3] -eq 'userdata') }).Count) 'Continued after incomplete metadata format'
Write-Host 'PASS: local mkfs message without Sending/Writing stops before userdata/reboot'
$global:CatS22TestCalls.Clear(); $global:CatS22TestFailAt = 'super'
Expect-Error { Invoke-A17ImageInstall 'TEST-CAT' }
Assert-Test (-not @($global:CatS22TestCalls | Where-Object { $_.Args[2] -like 'format:*' -or $_.Args[2] -eq 'reboot' }).Count) 'Continued after bad super write'
Write-Host 'PASS: failed image write stops before formatting/reboot'
$global:CatS22TestCalls.Clear()
function Read-InstallerInput([string]$En, [string]$Ru) { return 'cancel' }
Expect-Error { Confirm-InstallerAction 'A17' 'confirm' 'confirm' }
Assert-Test ($global:CatS22TestCalls.Count -eq 0) 'Cancelled prompt ran a command'
Write-Host 'PASS: cancellation cannot start writes'
Assert-Test ((Quote-InstallerArgument 'a path\') -ceq '"a path\\"') 'Trailing backslash quoting'
Assert-Test ((Quote-InstallerArgument 'a"b') -ceq '"a\"b"') 'Embedded quote escaping'
Assert-Test ((Quote-InstallerArgument '') -ceq '""') 'Empty argument quoting'
Write-Host 'PASS: native Windows argument quoting'
$fixture = Join-Path $TestRoot ([Guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Force -Path $fixture)
[IO.File]::WriteAllText((Join-Path $fixture 'file.txt'), 'synthetic input')
$hash = (Get-FileHash -LiteralPath (Join-Path $fixture 'file.txt') -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText((Join-Path $fixture 'SHA256SUMS'), "$hash  file.txt`n")
$listHash = (Get-FileHash -LiteralPath (Join-Path $fixture 'SHA256SUMS') -Algorithm SHA256).Hash.ToLowerInvariant()
$checked = Test-ChecksumList $fixture $listHash
Assert-Test ($checked.Count -eq 1) 'Valid fixture checksum failed'
[IO.File]::WriteAllText((Join-Path $fixture 'SHA256SUMS'), "$hash  file.txt`n$hash  unused-stock-file.txt`n")
$listHash = (Get-FileHash -LiteralPath (Join-Path $fixture 'SHA256SUMS') -Algorithm SHA256).Hash.ToLowerInvariant()
$checked = Test-ChecksumList $fixture $listHash @('file.txt')
Assert-Test ($checked.Count -eq 1) 'Installer depends on unused stock restore files'
Write-Host 'PASS: unused stock files are not installation dependencies'
[IO.File]::WriteAllText((Join-Path $fixture 'file.txt'), 'changed')
Expect-Error { Test-ChecksumList $fixture $listHash }
[IO.File]::WriteAllText((Join-Path $fixture 'SHA256SUMS'), "$hash  ..\outside.txt`n")
$listHash = (Get-FileHash -LiteralPath (Join-Path $fixture 'SHA256SUMS') -Algorithm SHA256).Hash.ToLowerInvariant()
Expect-Error { Test-ChecksumList $fixture $listHash }
Write-Host 'PASS: altered input and escaping checksum paths rejected'
$tools = Join-Path $fixture 'platform-tools'
[void](New-Item -ItemType Directory -Force -Path $tools)
[IO.File]::WriteAllText((Join-Path $tools 'adb.exe'), 'synthetic tool')
[IO.File]::WriteAllText((Join-Path $fixture 'file.txt'), 'synthetic input')
$toolHash = (Get-FileHash -LiteralPath (Join-Path $tools 'adb.exe') -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText((Join-Path $fixture 'SHA256SUMS'), "$hash  file.txt`
$toolHash  platform-tools/adb.exe`
")
$listHash = (Get-FileHash -LiteralPath (Join-Path $fixture 'SHA256SUMS') -Algorithm SHA256).Hash.ToLowerInvariant()
[void](Test-ChecksumList $fixture $listHash)
[IO.File]::WriteAllText((Join-Path $tools 'readme.txt'), 'not executable')
[void](Test-ChecksumList $fixture $listHash)
[IO.File]::WriteAllText((Join-Path $tools 'version.dll'), 'planted')
Expect-Error { Test-ChecksumList $fixture $listHash }
[void](Test-ChecksumList $fixture $listHash @('file.txt'))
Write-Host 'PASS: unlisted executable beside the tools is rejected by the full payload check'
$codeRoot = Split-Path $PSScriptRoot -Parent
Assert-Test (Get-CleanInstallRestoreChoice '') 'Empty choice must restore V30'
Assert-Test (Get-CleanInstallRestoreChoice '1') 'Choice 1 must restore V30'
Assert-Test (-not (Get-CleanInstallRestoreChoice '2')) 'Choice 2 must skip only restoration'
Expect-Error { Get-CleanInstallRestoreChoice 'Q' }
Expect-Error { Get-CleanInstallRestoreChoice 'unexpected' }
Assert-Test ((Read-StockRestorePrompt 'Type LOCK to lock the bootloader now, or press Enter to leave it unlocked') -ceq '') 'Combined workflow must never lock the bootloader'
Expect-Error { Read-StockRestorePrompt 'unexpected prompt' }
Assert-Test ($global:CatS22TestCalls.Count -eq 0) 'Menu/locking/cancellation caused device calls'
$receiptPath = Join-Path $fixture 'stock-receipt.json'
$runId = [Guid]::NewGuid().ToString('N')
Expect-Error { Assert-StockPhaseResult 0 $receiptPath $runId $TestRoot }
@{run_id=$runId;package_root=$TestRoot;stock_writes_completed=$true;bootloader_serial='TEST-CAT'} | ConvertTo-Json | Set-Content -LiteralPath $receiptPath -Encoding UTF8
Assert-StockPhaseResult 0 $receiptPath $runId $TestRoot
Expect-Error { Assert-StockPhaseResult 1 $receiptPath $runId $TestRoot }
Expect-Error { Assert-StockPhaseResult 0 $receiptPath 'different-run' $TestRoot }
Expect-Error { Assert-StockPhaseResult 0 $receiptPath $runId 'different-root' }
$a17 = @{ 'sys.boot_completed'='1';selinux='Enforcing';'ro.build.version.sdk'='37';'ro.build.version.incremental'='s22a17.20261225.07';'ro.build.type'='user';'ro.build.tags'='release-keys';'ro.debuggable'='0';'ro.secure'='1';'ro.adb.secure'='1';user_state='RUNNING_UNLOCKED';kernel_version='#18 SMP PREEMPT Fri Dec 25 04:00:23 UTC 2026' }
Assert-AndroidSnapshot $a17 'A17'
$a17.kernel_version = '#11 old kernel'
Expect-Error { Assert-AndroidSnapshot $a17 'A17' }
Write-Host 'PASS: both menu choices, cancellation, unlocked stock phase, receipt binding and actual kernel gate'
$global:CatS22TestCalls.Clear(); $global:CatS22TestFailAt = ''
Expect-Error { Invoke-A17ImageUpdate 'TEST-CAT' }
Assert-Test ($global:CatS22TestCalls.Count -eq 0) 'Update without verified source touched transport'
$early = $a17.Clone()
$early['ro.boot.flash.locked']='0'; $early['ro.product.system.device']='s22a64'; $early['ro.product.system.name']='aosp_cat_s22a64'
$early['framework_sha256']='f78ebed3a0d77c658741207f76ef369e86b5c39ae2f524c2af005e856a4c55ec'
foreach ($build in @('s22a17.20261213.01','s22a17.20261213.02','s22a17.20261213.03','s22a17.20261213.04','s22a17.20261213.05','s22a17.20261214.06','s22a17.20261214.07','s22a17.20261214.08','s22a17.20261215.01','s22a17.20261215.02','s22a17.20261215.03','s22a17.20261216.01','s22a17.20261216.02','s22a17.20261216.03','s22a17.20261217.01','s22a17.20261218.03','s22a17.20261219.02','s22a17.20261219.03','s22a17.20261221.02','s22a17.20261222.02','s22a17.20261224.04','s22a17.20261225.02','s22a17.20261225.06','s22a17.20261225.07')) {
    $early['ro.build.version.incremental']=$build
    Assert-AndroidSnapshot $early 'UpdateSource'
}
foreach ($entry in @(@('ro.build.version.incremental','s22a17.20261219.04'),@('ro.build.version.incremental','s22a17.20261215.09'),@('ro.build.version.incremental','unknown'),
    @('ro.build.version.sdk','30'),@('ro.build.type','userdebug'),@('ro.build.tags','test-keys'),@('ro.debuggable','1'),
    @('ro.secure','0'),@('ro.adb.secure','0'),@('selinux','Permissive'),@('user_state','RUNNING_LOCKED'),
    @('ro.boot.flash.locked','1'),@('ro.product.system.device','other'),@('ro.product.system.name','other'),@('framework_sha256','bad'))) {
    $bad=$early.Clone(); $bad[$entry[0]]=$entry[1]
    Expect-Error { Assert-AndroidSnapshot $bad 'UpdateSource' }
}
$global:CatS22Installer.UpdateSource=$early
$legacy=$early.Clone(); $legacy['ro.boot.flash.locked']=''; $legacy['ro.boot.verifiedbootstate']='orange'
Assert-AndroidSnapshot $legacy 'UpdateSource'
foreach ($state in @('green','yellow','red','')) {
    $legacy['ro.boot.verifiedbootstate']=$state
    Expect-Error { Assert-AndroidSnapshot $legacy 'UpdateSource' }
}
Invoke-A17ImageUpdate 'TEST-CAT'
$writes=@($global:CatS22TestCalls | Where-Object { $_.Args[2] -ne 'getvar' } | ForEach-Object { $_.Args[2..($_.Args.Count-1)] -join ' ' })
Assert-Test ($writes.Count -eq 5 -and $writes[0] -like 'flash dtbo *' -and $writes[1] -like 'flash boot *' -and $writes[2] -like 'flash recovery *' -and $writes[3] -like 'flash super *' -and $writes[4] -eq 'reboot') 'Update wrote forbidden partitions/formats or wrong sequence'
foreach ($partition in @('dtbo','boot','recovery','super')) {
    $global:CatS22TestCalls.Clear(); $global:CatS22TestFailAt=$partition
    Expect-Error { Invoke-A17ImageUpdate 'TEST-CAT' }
    Assert-Test (-not @($global:CatS22TestCalls | Where-Object { $_.Args[2] -eq 'reboot' -or $_.Args[2] -like 'format:*' -or $_.Args[2] -eq 'erase' }).Count) 'Update failure rebooted or formatted'
    $flashes=@($global:CatS22TestCalls | Where-Object { $_.Args[2] -eq 'flash' })
    Assert-Test ($flashes[-1].Args[3] -eq $partition) 'Update continued after failed partition'
}
Write-Host 'PASS: ten exact signed sources through .15.02, incompatible-source rejection, update writes exactly four images with no formats/vbmeta, fail-stop at every partition'
$global:MarkerFixture='0123456789abcdef'
function Invoke-CatTool([string]$Tool, [string[]]$Arguments, [switch]$Quiet) {
    Assert-Test (($Arguments -join ' ') -ceq '-s TEST-CAT shell settings --user 0 get secure android_id') 'Unpinned/wrong user-data marker command'
    return @{Text=$global:MarkerFixture;ExitCode=0}
}
$marker=Get-UserDataMarker 'TEST-CAT'
Assert-Test ($marker -cmatch '^[0-9a-f]{64}$' -and $marker -cne $global:MarkerFixture) 'Raw user identifier leaked'
Assert-Test ((Get-UserDataMarker 'TEST-CAT') -ceq $marker) 'Unstable data marker'
$global:MarkerFixture='fedcba9876543210'
Assert-Test ((Get-UserDataMarker 'TEST-CAT') -cne $marker) 'Different data marker not detected'
foreach ($invalid in @('null','','0000000000000000','Permission denied','1234')) {
    $global:MarkerFixture=$invalid
    Expect-Error { Get-UserDataMarker 'TEST-CAT' }
}
Write-Host 'PASS: pinned user-0 marker, hashing, continuity, changed data and missing/invalid ID rejection'
$global:ConnectionMessages=''
function Write-InstallerMessage([string]$En,[string]$Ru) { $global:ConnectionMessages += $En + ' ' + $Ru }
foreach ($case in @(@('List of devices attached',0,'bootloader/fastboot'),
    @("List of devices attached`nTEST unauthorized",0,'authorization'),
    @("List of devices attached`nTEST offline",0,'offline'),
    @('two CAT devices',2,'More than one CAT'))) {
    $global:ConnectionMessages=''
    Write-AndroidConnectionHelp $case[0] $case[1]
    Assert-Test ($global:ConnectionMessages -match [regex]::Escape($case[2])) 'Wrong ADB connection guidance'
}
Write-Host 'PASS: empty ADB list explains Android/fastboot; unauthorized, offline and multiple CAT distinguished'
$native = & $realTransport 'powershell.exe' @('-NoProfile', '-Command', 'Write-Output "transport with spaces"') -Quiet
Assert-Test ($native.Text -eq 'transport with spaces') 'Real native transport quoting/output'
Expect-Error { & $realTransport 'powershell.exe' @('-NoProfile', '-Command', 'exit 7') -Quiet }
Expect-Error { & $realTransport 'powershell.exe' @('-NoProfile', '-Command', 'Start-Sleep -Seconds 10') -Quiet -Timeout 1 }
Write-Host 'PASS: real native transport output, nonzero exit and bounded timeout (no phone tools)'
Write-Host 'ALL SYNTHETIC INSTALLER TESTS PASSED; NO PHONE TOOLS WERE RUN'
