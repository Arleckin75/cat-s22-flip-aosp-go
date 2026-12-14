# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
# Functions only. Dot-sourcing this file never accesses a phone.
function Write-InstallerMessage([string]$En, [string]$Ru) {
    if ($global:CatS22Installer.Language -eq 'ru') { Write-Host $Ru } else { Write-Host $En }
}
function Read-InstallerInput([string]$En, [string]$Ru) {
    $prompt = $En
    if ($global:CatS22Installer.Language -eq 'ru') { $prompt = $Ru }
    Microsoft.PowerShell.Utility\Read-Host $prompt
}
function Confirm-InstallerAction([string]$Token, [string]$En, [string]$Ru) {
    Write-InstallerMessage $En $Ru
    if ((Read-InstallerInput "Type $Token to continue; anything else cancels" "Введите $Token для продолжения; другой ответ отменяет действие") -cne $Token) {
        throw 'Cancelled / Отменено. No further writes / Дальнейших записей нет.'
    }
}
function Quote-InstallerArgument([string]$Value) {
    $escaped = [regex]::Replace($Value, '(\\*)"', '$1$1\"')
    $escaped = [regex]::Replace($escaped, '(\\+)$', '$1$1')
    '"' + $escaped + '"'
}
function Invoke-CatTool([string]$Tool, [string[]]$Arguments, [int]$Timeout = 30, [switch]$Quiet, [switch]$AllowFailure) {
    if (-not $Quiet) { Write-Host ((Split-Path $Tool -Leaf) + ' ' + ($Arguments -join ' ')) }
    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = $Tool
    $info.Arguments = (($Arguments | ForEach-Object { Quote-InstallerArgument $_ }) -join ' ')
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $info
    try {
        [void]$process.Start()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit($Timeout * 1000)) {
            $process.Kill()
            throw "Timeout: $Tool $($Arguments -join ' ')"
        }
        $text = $stdout.Result + $stderr.Result
        $code = $process.ExitCode
    } finally { $process.Dispose() }
    if (-not $Quiet) { Write-Host $text.TrimEnd() }
    if ($code -ne 0 -and -not $AllowFailure) { throw "Command failed ($code): $text" }
    [pscustomobject]@{ ExitCode = $code; Text = $text.Trim() }
}
function Test-ChecksumList([string]$Root, [string]$ExpectedListHash, [string[]]$RequiredPaths) {
    $rootPath = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/')
    if ((Get-Item -LiteralPath $rootPath).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Reparse package root' }
    $sums = Join-Path $rootPath 'SHA256SUMS'
    if ((Get-FileHash -LiteralPath $sums -Algorithm SHA256).Hash.ToLowerInvariant() -ne $ExpectedListHash) {
        throw 'Wrong/damaged ROM package: SHA256SUMS / Неверный или повреждённый архив прошивки.'
    }
    $seen = @{}
    $listed = @{}
    foreach ($line in Get-Content -LiteralPath $sums -Encoding UTF8) {
        if ($line -notmatch '^([0-9a-f]{64})  (.+)$') { throw 'Malformed SHA256SUMS' }
        $expected = $Matches[1]; $relative = $Matches[2]
        if ([IO.Path]::IsPathRooted($relative) -or $listed.ContainsKey($relative)) { throw 'Unsafe/duplicate checksum path' }
        $listed[$relative] = $true
        $path = [IO.Path]::GetFullPath((Join-Path $rootPath $relative))
        if (-not $path.StartsWith($rootPath + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Checksum path escapes package' }
        if ($RequiredPaths -and $relative -notin $RequiredPaths) { continue }
        $item = Get-Item -LiteralPath $path -ErrorAction Stop
        if ($item.PSIsContainer) { throw "Not a file: $relative" }
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Reparse point: $relative" }
        $cursor = $item.Directory
        while ($null -ne $cursor -and $cursor.FullName -ne $rootPath) {
            if ($cursor.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Reparse point: $relative" }
            $cursor = $cursor.Parent
        }
        if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected) { throw "Checksum mismatch: $relative" }
        $seen[$relative] = $expected
    }
    foreach ($requiredPath in $RequiredPaths) { if (-not $seen.ContainsKey($requiredPath)) { throw "Required file missing: $requiredPath" } }
    return ,$seen
}
function Test-InstallerPackage([string]$Root) {
    Write-InstallerMessage 'Checking A17 images and tools; no phone commands...' 'Проверка образов A17 и инструментов; без команд телефону...'
    $requiredPaths = @('boot.img','recovery.img','dtbo.img','super.img','vbmeta-disabled.img','manifest.json')
    $requiredPaths += @('adb.exe','AdbWinApi.dll','AdbWinUsbApi.dll','etc1tool.exe','fastboot.exe','hprof-conv.exe','make_f2fs.exe','make_f2fs_casefold.exe','mke2fs.conf','mke2fs.exe','NOTICE.txt','source.properties','sqlite3.exe') | ForEach-Object { 'platform-tools/' + $_ }
    # Packaging replaces this marker with the reviewed payload-list fingerprint.
    $seen = Test-ChecksumList $Root '__PAYLOAD_SHA256__' $requiredPaths
    if ($seen.Count -ne 19) { throw 'Unexpected A17 input count' }
    $manifest = Get-Content -LiteralPath (Join-Path $Root 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($manifest.build -ne 's22a17.20261214.06' -or $manifest.variant -ne 'user') { throw 'Unsupported ROM build' }
    foreach ($name in @('boot.img','recovery.img','dtbo.img','super.img','vbmeta-disabled.img')) {
        if ($manifest.images.$name.sha256 -cne $seen[$name]) { throw "Manifest image mismatch: $name" }
    }
    foreach ($name in @('adb.exe', 'fastboot.exe')) {
        $signature = Get-AuthenticodeSignature -LiteralPath (Join-Path $Root "platform-tools/$name")
        if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'O=Google LLC') { throw "Invalid Google signature: $name" }
    }
    if (-not (Select-String -LiteralPath (Join-Path $Root 'platform-tools/source.properties') -SimpleMatch 'Pkg.Revision=37.0.3')) { throw 'fastboot 37.0.3 required' }
    return $manifest
}
function Get-CatFastbootCandidates {
    $devices = Invoke-CatTool $global:CatS22Installer.Fastboot @('devices') -Quiet
    $result = @()
    foreach ($line in ($devices.Text -split '\r?\n')) {
        if ($line -notmatch '^(\S+)\s+fastboot\b') { continue }
        $serial = $Matches[1]
        $product = (Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $serial, 'getvar', 'product') -Quiet -AllowFailure).Text
        $version = (Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $serial, 'getvar', 'os-version') -Quiet -AllowFailure).Text
        if ($product -match 'product:\s*S22FLIP\b' -or $version -match '_S22Flip_') { $result += $serial }
    }
    return $result
}
function Assert-CatBootloader([string]$Serial) {
    foreach ($entry in @(@('product', 'msm8937'), @('unlocked', 'yes'), @('is-userspace', 'no'))) {
        $value = (Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $Serial, 'getvar', $entry[0]) -Quiet).Text
        if ($value -notmatch ('(?m)^(?:\(bootloader\) )?' + [regex]::Escape($entry[0]) + ':\s*' + [regex]::Escape($entry[1]) + '\s*$')) {
            throw "Wrong CAT bootloader state: $value"
        }
    }
}
function Assert-PartitionWrite([string]$Text, [string]$Partition) {
    $name = [regex]::Escape($Partition)
    if ($Text -notmatch ("Sending(?: sparse)?\s+'" + $name + "'[^\r\n]*OKAY") -or
        $Text -notmatch ("Writing\s+'" + $name + "'[^\r\n]*OKAY")) { throw "Sending/Writing OKAY missing: $Partition" }
}
function Get-AndroidSnapshot([string]$Serial, [string]$Phase) {
    $keys = @('sys.boot_completed', 'ro.build.version.sdk', 'ro.build.version.incremental', 'ro.boot.flash.locked')
    if ($Phase -eq 'A17') { $keys += @('ro.build.type', 'ro.build.tags', 'ro.debuggable', 'ro.secure', 'ro.adb.secure') }
    $values = @{}
    foreach ($key in $keys) { $values[$key] = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'getprop', $key) -Quiet).Text }
    $values['selinux'] = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'getenforce') -Quiet).Text
    if ($Phase -eq 'A17') {
        $values['user_state'] = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'am', 'get-started-user-state', '0') -Quiet).Text
        $values['kernel_version'] = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'uname', '-v') -Quiet).Text
    }
    return $values
}
function Assert-AndroidSnapshot([hashtable]$Values, [string]$Phase) {
    $required = @{ 'sys.boot_completed' = '1'; 'selinux' = 'Enforcing' }
    if ($Phase -eq 'V30') {
        $required['ro.build.version.sdk'] = '30'; $required['ro.boot.flash.locked'] = '0'
        $required['ro.build.version.incremental'] = 'LTE_S02113.11_N_S22Flip_0.030.03'
    } elseif ($Phase -eq 'A17') {
        $required['ro.build.version.sdk'] = '37'; $required['ro.build.version.incremental'] = 's22a17.20261214.06'
        $required['ro.build.type'] = 'user'; $required['ro.build.tags'] = 'release-keys'
        $required['ro.debuggable'] = '0'; $required['ro.secure'] = '1'; $required['ro.adb.secure'] = '1'
        $required['user_state'] = 'RUNNING_UNLOCKED'
        $required['kernel_version'] = '#12 SMP PREEMPT Mon Dec 14 04:18:38 UTC 2026'
    } else { throw 'Unknown Android phase' }
    foreach ($key in $required.Keys) { if ($Values[$key] -cne $required[$key]) { throw "$Phase check failed: $key=$($Values[$key]); expected $($required[$key])" } }
}
function Wait-VerifiedAndroid([string]$Phase) {
    while ($true) {
        Write-InstallerMessage "Wait for $Phase Android. Complete setup, enable USB debugging, authorize this computer and unlock the phone." "Дождитесь Android $Phase. Пройдите настройку, включите USB-отладку, разрешите компьютер и разблокируйте телефон."
        if ((Read-InstallerInput 'Enter when ready; Q cancels' 'Enter после готовности; Q отменяет') -match '^[Qq]$') { throw 'Cancelled / Отменено' }
        $devices = Invoke-CatTool $global:CatS22Installer.Adb @('devices', '-l') -Quiet
        $candidates = @()
        foreach ($line in ($devices.Text -split '\r?\n')) {
            if ($line -match '^(\S+)\s+device\s+.*\bmodel:S22_?Flip\b') { $candidates += $Matches[1] }
        }
        if ($candidates.Count -ne 1) {
            Write-InstallerMessage 'Exactly one authorized CAT is required. Check debugging/cable; other ADB devices will not be used.' 'Нужен ровно один авторизованный CAT. Проверьте отладку/кабель; другие ADB-устройства не используются.'
            continue
        }
        try {
            $snapshot = Get-AndroidSnapshot $candidates[0] $Phase
            Assert-AndroidSnapshot $snapshot $Phase
            return [pscustomobject]@{ Serial = $candidates[0]; Snapshot = $snapshot }
        } catch { Write-Host $_.Exception.Message }
    }
}
function Get-VerifiedV30 {
    try {
        $devices = Invoke-CatTool $global:CatS22Installer.Adb @('devices','-l') -Quiet
        $phones = @()
        foreach ($line in ($devices.Text -split '\r?\n')) {
            if ($line -match '^(\S+)\s+device\s+.*\bmodel:S22_?Flip\b') { $phones += $Matches[1] }
        }
        if ($phones.Count -ne 1) { throw 'Connect exactly one authorized CAT running V30 / Подключите один CAT с разрешённой отладкой на V30' }
        $snapshot = Get-AndroidSnapshot $phones[0] 'V30'
        Assert-AndroidSnapshot $snapshot 'V30'
        return [pscustomobject]@{ Serial = $phones[0]; Snapshot = $snapshot }
    } catch { throw ($_.Exception.Message + "`nRestore V30 separately / Восстановите V30 отдельно: https://github.com/Arleckin75/cat-s22-flip-stock-restore") }
}
function Invoke-A17ImageInstall([string]$Serial) {
    if (-not $global:CatS22Installer.V30Verified) { throw 'The existing V30 boot has not been verified' }
    Assert-CatBootloader $Serial
    foreach ($entry in @(@('vbmeta', 'vbmeta-disabled.img'), @('dtbo', 'dtbo.img'), @('boot', 'boot.img'), @('recovery', 'recovery.img'), @('super', 'super.img'))) {
        $result = Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $Serial, 'flash', $entry[0], (Join-Path $global:CatS22Installer.Root $entry[1])) -Timeout 300
        if ($result.ExitCode -ne 0) { throw "Flash failed: $($entry[0])" }
        Assert-PartitionWrite $result.Text $entry[0]
    }
    foreach ($entry in @(@('metadata', 'ext4'), @('userdata', 'f2fs'))) {
        $result = Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $Serial, ('format:' + $entry[1]), $entry[0]) -Timeout 180
        if ($result.ExitCode -ne 0) { throw "Format failed: $($entry[0])" }
        Assert-PartitionWrite $result.Text $entry[0]
    }
    [void](Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $Serial, 'reboot'))
}
function Get-CleanInstallRestoreChoice([string]$Choice) {
    switch ($Choice.Trim()) {
        '' { return $true }
        '1' { return $true }
        '2' { return $false }
        default { throw 'Cancelled / Отменено: choose 1 or 2' }
    }
}
function Read-StockRestorePrompt([string]$Prompt) {
    if ($Prompt -eq 'Type LOCK to lock the bootloader now, or press Enter to leave it unlocked') {
        Write-InstallerMessage 'Leaving the bootloader UNLOCKED for A17.' 'Загрузчик остаётся ОТКРЫТЫМ для A17.'
        return ''
    }
    if ($Prompt -ne 'Type YES to continue') { throw "Unexpected stock-script question: $Prompt. Connect only one CAT." }
    $phones = @(Get-CatFastbootCandidates)
    if ($phones.Count -ne 1) { throw 'Exactly one CAT bootloader is required' }
    Assert-CatBootloader $phones[0]
    Confirm-InstallerAction 'V30' "CAT $($phones[0]): write stock recovery and COMPLETE V30 firmware; ALL DATA WILL BE ERASED." "CAT $($phones[0]): запись stock recovery и ПОЛНОЙ V30; ВСЕ ДАННЫЕ БУДУТ СТЁРТЫ."
    $result = Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $phones[0], 'flash', 'recovery', (Join-Path $global:CatS22Installer.Root 'stock-recovery-v30.img')) -Timeout 120
    Assert-PartitionWrite $result.Text 'recovery'
    $global:CatS22Installer.StockSerial = $phones[0]
    return 'YES'
}
function Assert-StockPhaseResult([int]$ExitCode, [string]$ReceiptPath, [string]$RunId, [string]$PackageRoot) {
    if ($ExitCode -ne 0 -or -not (Test-Path -LiteralPath $ReceiptPath)) { throw 'V30 restore failed/stopped; no A17 will be written' }
    $receipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($receipt.run_id -cne $RunId -or $receipt.package_root -ine $PackageRoot -or
        -not $receipt.stock_writes_completed -or -not $receipt.bootloader_serial) { throw 'Invalid V30 result' }
}
