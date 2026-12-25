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
    if (-not $RequiredPaths) {
        # Full-payload check: tools load code from their own folders, so an extra
        # executable/script that SHA256SUMS does not list must not slip in beside them.
        $executable = '\.(exe|dll|sys|ocx|scr|com|cmd|bat|ps1|psm1|psd1|cs|vbs|js|msi|lnk|inf|cat)$'
        foreach ($tree in @('platform-tools', 'stock-restore')) {
            $treePath = Join-Path $rootPath $tree
            if (-not (Test-Path -LiteralPath $treePath)) { continue }
            foreach ($file in Get-ChildItem -LiteralPath $treePath -Recurse -File -Force) {
                $relative = $file.FullName.Substring($rootPath.Length + 1).Replace('\', '/')
                if ($relative -match $executable -and -not $listed.ContainsKey($relative)) { throw "Unlisted executable file in package: $relative" }
            }
        }
    }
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
    if ($manifest.build -ne 's22a17.20261225.07' -or $manifest.variant -ne 'user') { throw 'Unsupported ROM build' }
    if ($manifest.package_revision -cne 'battery-vmbms') { throw 'VM-BMS package required' }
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
function Get-CatBootloaderUsbState {
    $devices = @(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object { $_.InstanceId -like 'USB\VID_18D1&PID_D00D\*' })
    if ($devices.Count -gt 1) { throw 'Multiple Android bootloader USB devices; disconnect extra phones' }
    foreach ($device in $devices) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($device.InstanceId)\Device Parameters"
        $guids = @((Get-ItemProperty -LiteralPath $key -Name DeviceInterfaceGUIDs -ErrorAction SilentlyContinue).DeviceInterfaceGUIDs)
        [pscustomobject]@{ InstanceId=$device.InstanceId; NeedsDriver=($device.Status -ne 'OK');
            NeedsInterface=($guids -notcontains '{F72FE0D4-CBCB-407d-8814-9ED673D0DD6B}') }
    }
}
function Invoke-CatDriverElevation([string]$EncodedCommand) {
    $process = Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -PassThru -WindowStyle Hidden `
        -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-EncodedCommand',$EncodedCommand)
    if ($process.ExitCode -ne 0) { throw 'Windows WinUSB setup failed; see installer-logs/winusb-install.log. No A17 images written.' }
}
function Repair-CatBootloaderDriver {
    $devices = @(Get-CatBootloaderUsbState | Where-Object { $_.NeedsDriver -or $_.NeedsInterface })
    if (-not $devices.Count) { return }
    if ($global:CatS22Installer.DriverTried) { throw 'Bootloader driver is still unavailable after setup; no images written' }
    $global:CatS22Installer.DriverTried = $true
    $id = $devices[0].InstanceId
    if ($id -notmatch '^USB\\VID_18D1&PID_D00D\\[A-Za-z0-9&_-]+$') { throw 'Unexpected bootloader USB instance' }
    $root = $global:CatS22Installer.Root
    # Reuse the unchanged stock project's helper only, never its restore workflow.
    $verified = Test-ChecksumList $root '__PAYLOAD_SHA256__' @('stock-restore/WinUsbDriver.cs')
    $helperHash = $verified['stock-restore/WinUsbDriver.cs']
    if ($helperHash -cnotmatch '^[0-9a-f]{64}$') { throw 'Missing verified WinUSB helper hash; no images written' }
    $helper = (Join-Path $root 'stock-restore/WinUsbDriver.cs').Replace("'", "''")
    $logs = Join-Path $root 'installer-logs'
    [void](New-Item -ItemType Directory -Force -Path $logs)
    # The elevated process must not write into the user-writable package folder (a
    # junction/symlink there would redirect an administrator write). Log under
    # %WINDIR%\Logs, where ordinary users cannot create or link files, and copy the
    # result back as the unprivileged user afterwards.
    $logName = 'CatS22-winusb-' + [Guid]::NewGuid().ToString('N') + '.log'
    $lines = @('$ErrorActionPreference = ''Stop''',
        ('$log = Join-Path ([Environment]::GetFolderPath(''Windows'')) ''Logs\' + $logName + ''''),
        'try {')
    if ($devices[0].NeedsDriver) {
        # The elevated process must not trust the user-writable package folder:
        # read the helper once, re-check its hash in memory, then compile those bytes.
        $lines += ('$bytes = [IO.File]::ReadAllBytes(''' + $helper + ''')')
        $lines += '$sha = [Security.Cryptography.SHA256]::Create()'
        $lines += '$actual = ([BitConverter]::ToString($sha.ComputeHash($bytes)) -replace ''-'', '''').ToLowerInvariant()'
        $lines += ('if ($actual -cne ''' + $helperHash + ''') { throw ''WinUSB helper changed after verification'' }')
        $lines += 'Add-Type -TypeDefinition ([Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF))'
        $lines += "[CatS22.WinUsbDriver]::Install('$id') | Out-File -LiteralPath `$log -Encoding UTF8"
    }
    $lines += "`$key = 'HKLM:\SYSTEM\CurrentControlSet\Enum\$id\Device Parameters'"
    $lines += "`$guids = @((Get-ItemProperty -LiteralPath `$key -Name DeviceInterfaceGUIDs -ErrorAction SilentlyContinue).DeviceInterfaceGUIDs)"
    $lines += "`$guids = @(`$guids | Where-Object { `$_ }) + '{F72FE0D4-CBCB-407d-8814-9ED673D0DD6B}'"
    $lines += 'New-ItemProperty -Force -LiteralPath $key -Name DeviceInterfaceGUIDs -PropertyType MultiString -Value @($guids | Select-Object -Unique) | Out-Null'
    $lines += "& pnputil.exe /restart-device '$id' | Out-File -LiteralPath `$log -Append -Encoding UTF8"
    $lines += 'if ($LASTEXITCODE -ne 0) { throw ''Windows device restart failed'' }; exit 0'
    $lines += "} catch { `$_ | Out-File -LiteralPath `$log -Append -Encoding UTF8; exit 1 }"
    Write-InstallerMessage 'Setting up Windows built-in WinUSB for the bootloader. Allow the Windows administrator prompt. No downloads or firmware writes in this step.' 'Настройка встроенного драйвера WinUSB для загрузчика. Разрешите запрос администратора Windows. На этом шаге нет загрузок и записи прошивки.'
    $adminLog = Join-Path ([Environment]::GetFolderPath('Windows')) ('Logs\' + $logName)
    try {
        Invoke-CatDriverElevation ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($lines -join "`n")))
    } finally {
        if (Test-Path -LiteralPath $adminLog) {
            Copy-Item -LiteralPath $adminLog -Destination (Join-Path $logs 'winusb-install.log') -Force
        }
    }
}
function Assert-CatBootloader([string]$Serial) {
    foreach ($entry in @(@('product', 'msm8937'), @('unlocked', 'yes'), @('is-userspace', 'no'))) {
        $value = (Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $Serial, 'getvar', $entry[0]) -Quiet).Text
        if ($value -notmatch ('(?m)^(?:\(bootloader\) )?' + [regex]::Escape($entry[0]) + ':\s*' + [regex]::Escape($entry[1]) + '\s*$')) {
            throw "Wrong CAT bootloader state: $value"
        }
    }
}
function Assert-CatBootloaderIdentity([string]$Serial, [string]$AndroidSerial) {
    # CAT's USB transport serial differs between ADB and fastboot. Its LK
    # getvar serialno returns the factory Android serial in both V30 and A17.
    if ($AndroidSerial -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{3,63}$') { throw 'Missing/invalid source Android identity; no images written' }
    $result = Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $Serial, 'getvar', 'serialno') -Quiet
    $matches = [regex]::Matches($result.Text, '(?m)^(?:\(bootloader\) )?serialno:[ \t]*([^\s]+)[ \t]*\r?$')
    if ($matches.Count -ne 1 -or $matches[0].Groups[1].Value -cne $AndroidSerial) {
        throw 'The CAT bootloader does not belong to the verified Android phone; no images written'
    }
}
function Assert-PartitionWrite([string]$Text, [string]$Partition) {
    $name = [regex]::Escape($Partition)
    if ($Text -notmatch ("Sending(?: sparse)?\s+'" + $name + "'[^\r\n]*OKAY") -or
        $Text -notmatch ("Writing\s+'" + $name + "'[^\r\n]*OKAY")) { throw "Sending/Writing OKAY missing: $Partition" }
}
function Get-AndroidSnapshot([string]$Serial, [string]$Phase) {
    $keys = @('sys.boot_completed', 'ro.build.version.sdk', 'ro.build.version.incremental', 'ro.boot.flash.locked')
    if ($Phase -in @('A17','UpdateSource')) { $keys += @('ro.build.type', 'ro.build.tags', 'ro.debuggable', 'ro.secure', 'ro.adb.secure') }
    if ($Phase -eq 'UpdateSource') { $keys += @('ro.product.system.device','ro.product.system.name','ro.boot.verifiedbootstate') }
    $values = @{}
    foreach ($key in $keys) { $values[$key] = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'getprop', $key) -Quiet).Text }
    $values['selinux'] = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'getenforce') -Quiet).Text
    if ($Phase -in @('A17','UpdateSource')) {
        $values['user_state'] = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'am', 'get-started-user-state', '0') -Quiet).Text
        $values['kernel_version'] = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'uname', '-v') -Quiet).Text
    }
    if ($Phase -eq 'UpdateSource') {
        $hash = (Invoke-CatTool $global:CatS22Installer.Adb @('-s', $Serial, 'shell', 'sha256sum', '/system/framework/framework-res.apk') -Quiet).Text
        if ($hash -notmatch '^([0-9a-f]{64})\s+/system/framework/framework-res\.apk$') { throw 'Cannot identify signed source framework' }
        $values['framework_sha256'] = $Matches[1]
    }
    return $values
}
function Assert-AndroidSnapshot([hashtable]$Values, [string]$Phase) {
    $required = @{ 'sys.boot_completed' = '1'; 'selinux' = 'Enforcing' }
    if ($Phase -eq 'V30') {
        $required['ro.build.version.sdk'] = '30'; $required['ro.boot.flash.locked'] = '0'
        $required['ro.build.version.incremental'] = 'LTE_S02113.11_N_S22Flip_0.030.03'
    } elseif ($Phase -in @('A17','UpdateSource')) {
        $required['ro.build.version.sdk'] = '37'
        $required['ro.build.type'] = 'user'; $required['ro.build.tags'] = 'release-keys'
        $required['ro.debuggable'] = '0'; $required['ro.secure'] = '1'; $required['ro.adb.secure'] = '1'
        $required['user_state'] = 'RUNNING_UNLOCKED'
        if ($Phase -eq 'A17') {
            $required['ro.build.version.incremental'] = 's22a17.20261225.07'
            $required['kernel_version'] = '#18 SMP PREEMPT Fri Dec 25 04:00:23 UTC 2026'
        } else {
            # Exact audited signed builds only; same-build reapplication is supported.
            $allowed = @('s22a17.20261213.01','s22a17.20261213.02','s22a17.20261213.03',
                's22a17.20261213.04','s22a17.20261213.05','s22a17.20261214.06','s22a17.20261214.07','s22a17.20261214.08',
                's22a17.20261215.01','s22a17.20261215.02','s22a17.20261215.03','s22a17.20261216.01','s22a17.20261216.02','s22a17.20261216.03','s22a17.20261217.01','s22a17.20261218.03',
                's22a17.20261219.02','s22a17.20261219.03','s22a17.20261221.02','s22a17.20261222.02','s22a17.20261224.04','s22a17.20261224.05','s22a17.20261225.01','s22a17.20261225.02','s22a17.20261225.06','s22a17.20261225.07')
            if ($Values['ro.build.version.incremental'] -cnotin $allowed) { throw 'Unsupported update source; no clean-install fallback' }
            if ([string]::IsNullOrEmpty($Values['ro.boot.flash.locked'])) {
                # This legacy bootloader exposes orange, but no flash.locked on A17.
                # Assert-CatBootloader also requires unlocked=yes before every write.
                $required['ro.boot.verifiedbootstate'] = 'orange'
            } else { $required['ro.boot.flash.locked'] = '0' }
            $required['ro.product.system.device'] = 's22a64'
            $required['ro.product.system.name'] = 'aosp_cat_s22a64'
            # Identical signed APK in the twenty-six audited sources; also binds the platform key.
            $required['framework_sha256'] = 'f78ebed3a0d77c658741207f76ef369e86b5c39ae2f524c2af005e856a4c55ec'
        }
    } else { throw 'Unknown Android phase' }
    foreach ($key in $required.Keys) { if ($Values[$key] -cne $required[$key]) { throw "$Phase check failed: $key=$($Values[$key]); expected $($required[$key])" } }
}
function Get-UserDataMarker([string]$Serial) {
    $value = (Invoke-CatTool $global:CatS22Installer.Adb @('-s',$Serial,'shell','settings','--user','0','get','secure','android_id') -Quiet).Text
    if ($value -notmatch '^[0-9a-f]{16}$' -or $value -eq '0000000000000000') { throw 'Cannot read user 0 data marker' }
    # Do not put the raw identifier into logs or result files.
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($algorithm.ComputeHash([Text.Encoding]::UTF8.GetBytes($value)))).Replace('-','').ToLowerInvariant() }
    finally { $algorithm.Dispose() }
}
function Invoke-A17ImageUpdate([string]$Serial) {
    if (-not $global:CatS22Installer.UpdateSource) { throw 'Earlier signed A17 has not been verified' }
    Assert-AndroidSnapshot $global:CatS22Installer.UpdateSource 'UpdateSource'
    Assert-CatBootloader $Serial
    Assert-CatBootloaderIdentity $Serial $global:CatS22Installer.AndroidSerial
    # Deliberately separate from clean installation: no vbmeta, erase or format.
    foreach ($partition in @('dtbo','boot','recovery','super')) {
        $result = Invoke-CatTool $global:CatS22Installer.Fastboot @('-s',$Serial,'flash',$partition,(Join-Path $global:CatS22Installer.Root ($partition+'.img'))) -Timeout 1800
        if ($result.ExitCode -ne 0) { throw "Update failed: $partition" }
        Assert-PartitionWrite $result.Text $partition
    }
    [void](Invoke-CatTool $global:CatS22Installer.Fastboot @('-s',$Serial,'reboot'))
}
function Assert-CatBattery([string]$Serial) {
    $text = (Invoke-CatTool $global:CatS22Installer.Adb @('-s',$Serial,'shell','dumpsys','battery') -Quiet).Text
    if ($text -notmatch '(?m)^\s*level:\s*(\d+)') { throw 'Cannot read the battery level; no images written / Не удалось прочитать заряд; образы не записаны' }
    if ([int]$Matches[1] -lt 30) { throw "Battery $($Matches[1])%: charge to at least 30% and run again / Заряд $($Matches[1])%: зарядите не меньше чем до 30% и запустите снова" }
}
function Wait-CatBootloaderSerial {
    $deadline = [DateTime]::UtcNow.AddSeconds(120)
    do {
        $phones = @(Get-CatFastbootCandidates)
        if ($phones.Count -gt 1) { throw 'Multiple CAT bootloaders: stop and connect only one CAT' }
        if ($phones.Count -eq 1) { return $phones[0] }
        Repair-CatBootloaderDriver; Start-Sleep -Seconds 1
    } while ([DateTime]::UtcNow -lt $deadline)
    throw 'CAT bootloader did not appear; no A17 images written'
}
# An interrupted update leaves a phone that may not boot Android, so what was
# verified before the first write is kept until the new system has booted.
function Get-PendingUpdate([string]$Path, $Manifest) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try { $saved = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { return $null }   # cut off while being written: nothing was flashed yet
    if ($saved.build -cne $Manifest.build -or $saved.super_sha256 -cne $Manifest.images.'super.img'.sha256) { return $null }
    $snapshot = @{}
    foreach ($property in $saved.source_boot.PSObject.Properties) { $snapshot[$property.Name] = [string]$property.Value }
    return @{ Serial = [string]$saved.android_serial; Snapshot = $snapshot; Marker = [string]$saved.data_marker }
}
function Save-PendingUpdate([string]$Path, $Manifest, $Source, [string]$Marker) {
    @{ build = $Manifest.build; super_sha256 = $Manifest.images.'super.img'.sha256
       android_serial = $Source.Serial; source_boot = $Source.Snapshot; data_marker = $Marker } |
        ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $Path -Encoding UTF8
}
function Write-AndroidConnectionHelp([string]$DeviceList, [int]$CandidateCount) {
    if ($CandidateCount -gt 1) {
        Write-InstallerMessage 'More than one CAT is connected. Disconnect the extra CAT.' 'Подключено несколько CAT. Отключите лишний телефон CAT.'
    } elseif ($DeviceList -match '(?m)^\S+\s+unauthorized\b') {
        Write-InstallerMessage 'ADB authorization is pending. Unlock the phone and allow USB debugging for this computer.' 'ADB ожидает разрешения. Разблокируйте телефон и разрешите USB-отладку для этого компьютера.'
    } elseif ($DeviceList -match '(?m)^\S+\s+offline\b') {
        Write-InstallerMessage 'ADB reports an offline device. Reconnect USB and wait for Android.' 'ADB видит устройство offline. Переподключите USB и дождитесь Android.'
    } else {
        Write-InstallerMessage 'No authorized CAT is visible in Android. If the phone is in bootloader/fastboot, select normal Android boot first. Update verification requires the installed Android; stay out of recovery/fastboot. If Android is already running, check USB debugging, cable and the Windows ADB driver.' 'CAT с разрешённой отладкой не виден в Android. Если на телефоне загрузчик/fastboot, сначала выберите обычную загрузку Android. Для проверки обновления нужна установленная Android, а не recovery/fastboot. Если Android уже работает, проверьте USB-отладку, кабель и драйвер ADB в Windows.'
    }
    Write-Host $DeviceList
}
function Wait-VerifiedAndroid([string]$Phase) {
    $phaseName = $Phase
    if ($Phase -eq 'UpdateSource') { $phaseName = 'A17 (known signed builds through 20261225.07)' }
    while ($true) {
        Write-InstallerMessage "Boot Android $phaseName on the phone. Enable USB debugging, authorize this computer and unlock the phone." "Загрузите Android $phaseName на телефоне. Включите USB-отладку, разрешите компьютер и разблокируйте телефон."
        if ((Read-InstallerInput 'Enter when ready; Q cancels' 'Enter после готовности; Q отменяет') -match '^[Qq]$') { throw 'Cancelled / Отменено' }
        $devices = Invoke-CatTool $global:CatS22Installer.Adb @('devices', '-l') -Quiet
        $candidates = @()
        foreach ($line in ($devices.Text -split '\r?\n')) {
            if ($line -match '^(\S+)\s+device\s+.*\bmodel:S22_?Flip\b') { $candidates += $Matches[1] }
        }
        if ($candidates.Count -ne 1) {
            Write-AndroidConnectionHelp $devices.Text $candidates.Count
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
    Assert-CatBootloaderIdentity $Serial $global:CatS22Installer.AndroidSerial
    foreach ($entry in @(@('vbmeta', 'vbmeta-disabled.img'), @('dtbo', 'dtbo.img'), @('boot', 'boot.img'), @('recovery', 'recovery.img'), @('super', 'super.img'))) {
        $result = Invoke-CatTool $global:CatS22Installer.Fastboot @('-s', $Serial, 'flash', $entry[0], (Join-Path $global:CatS22Installer.Root $entry[1])) -Timeout 1800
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
