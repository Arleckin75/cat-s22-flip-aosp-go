# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
param([string]$PackageRoot = $PSScriptRoot,
      [ValidateSet('en','ru')][string]$Language = 'en', [switch]$VerifyOnly)
$ErrorActionPreference = 'Stop'
$transcriptStarted = $false
try {
    . (Join-Path $PSScriptRoot 'installer-common.ps1')
    if (-not $VerifyOnly -and -not $PSBoundParameters.ContainsKey('Language')) {
        if ((Microsoft.PowerShell.Utility\Read-Host '1 - Русский / 2 - English') -eq '1') { $Language = 'ru' }
    }
    $PackageRoot = (Resolve-Path -LiteralPath $PackageRoot).Path
    $global:CatS22Installer = @{ Root = $PackageRoot; Language = $Language; V30Verified = $false
        Adb = (Join-Path $PackageRoot 'platform-tools/adb.exe')
        Fastboot = (Join-Path $PackageRoot 'platform-tools/fastboot.exe') }
    $manifest = Test-InstallerPackage $PackageRoot
    # Verify the full stock payload too, even if restoration will be skipped.
    $null = Test-ChecksumList $PackageRoot '__PAYLOAD_SHA256__'
    Write-InstallerMessage 'All payload hashes and Google tool signatures: PASS.' 'Хеши всех файлов прошивки и подписи инструментов Google: PASS.'
    if ($VerifyOnly) { Write-Host 'VERIFY ONLY PASS. No phone commands or downloads.'; exit 0 }
    $runId = [Guid]::NewGuid().ToString('N')
    $logs = Join-Path $PackageRoot 'installer-logs'
    [void](New-Item -ItemType Directory -Force -Path $logs)
    Start-Transcript -LiteralPath (Join-Path $logs "clean-$runId.txt") | Out-Null
    $transcriptStarted = $true
    Write-InstallerMessage 'CLEAN INSTALL: V30 -> A17. ALL INTERNAL USER DATA WILL BE ERASED. Keep the bootloader unlocked. Connect only one CAT.' 'ЧИСТАЯ УСТАНОВКА: V30 -> A17. ВСЕ ДАННЫЕ ВНУТРЕННЕЙ ПАМЯТИ БУДУТ СТЁРТЫ. Загрузчик должен быть открыт. Подключите только один CAT.'
    Write-Host 'V30: https://github.com/Arleckin75/cat-s22-flip-stock-restore'
    Write-InstallerMessage '1 - Restore complete V30, then install A17 (default)' '1 - Восстановить полную V30, затем установить A17 (по умолчанию)'
    Write-InstallerMessage '2 - V30 is already installed: verify it and skip restoration' '2 - V30 уже установлена: проверить её и пропустить восстановление'
    $choice = Read-InstallerInput 'Choose 1 or 2; Enter = 1; Q cancels' 'Выберите 1 или 2; Enter = 1; Q отменяет'
    $restore = Get-CleanInstallRestoreChoice $choice
    $expectedSerial = ''
    if ($restore) {
        Write-InstallerMessage 'V30 restoration downloads v29.zip (1,229,912,590 bytes) and v30.zip (73,419,178 bytes) from the official ota.googlezip.net server when not cached. They are NOT included in this archive. Stock progress messages are in English.' 'Восстановление V30 скачивает v29.zip (1 229 912 590 байт) и v30.zip (73 419 178 байт) с официального сервера ota.googlezip.net, если их ещё нет в кеше. Эти пакеты НЕ включены в архив. Сообщения stock-скрипта — на английском.'
        Confirm-InstallerAction 'START' 'Allow these downloads and start the existing V30 restore project. A further V30 confirmation precedes writes.' 'Разрешить эти загрузки и запустить существующий проект восстановления V30. Перед записью потребуется отдельное подтверждение V30.'
        $receiptPath = Join-Path $logs "stock-$runId.json"
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'restore-v30-phase.ps1') -PackageRoot $PackageRoot -Language $Language -RunId $runId -Receipt $receiptPath
        Assert-StockPhaseResult $LASTEXITCODE $receiptPath $runId $PackageRoot
        $receipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $expectedSerial = $receipt.bootloader_serial
    }
    # Both menu paths require a real, authorized Android 11 V30 boot.
    $stockAndroid = Wait-VerifiedAndroid 'V30'
    $global:CatS22Installer.V30Verified = $true
    foreach ($filename in @('vbmeta-disabled.img','dtbo.img','boot.img','recovery.img','super.img')) { Write-Host ($filename + '  ' + $manifest.images.$filename.sha256) }
    Confirm-InstallerAction 'A17' 'V30 boot verified. Write vbmeta/dtbo/boot/recovery/super, format metadata ext4 and userdata F2FS: ALL DATA WILL BE ERASED.' 'Загрузка V30 проверена. Запись vbmeta/dtbo/boot/recovery/super, metadata ext4 и userdata F2FS: ВСЕ ДАННЫЕ БУДУТ СТЁРТЫ.'
    [void](Invoke-CatTool $global:CatS22Installer.Adb @('-s', $stockAndroid.Serial, 'reboot', 'bootloader'))
    $deadline = [DateTime]::UtcNow.AddSeconds(120)
    $bootloaderSerial = ''
    do {
        $phones = @(Get-CatFastbootCandidates)
        if ($phones.Count -gt 1) { throw 'Multiple CAT bootloaders: stop and connect only one CAT' }
        if ($phones.Count -eq 1) { $bootloaderSerial = $phones[0] }
        if (-not $bootloaderSerial) { Start-Sleep -Seconds 1 }
    } while (-not $bootloaderSerial -and [DateTime]::UtcNow -lt $deadline)
    if (-not $bootloaderSerial) { throw 'CAT bootloader did not appear; no A17 images written' }
    if ($expectedSerial -and $bootloaderSerial -cne $expectedSerial) { throw 'The restored CAT was replaced; no A17 images written' }
    Invoke-A17ImageInstall $bootloaderSerial
    $userAndroid = Wait-VerifiedAndroid 'A17'
    @{ build = $manifest.build; v30_precondition = $stockAndroid.Snapshot; user_boot = $userAndroid.Snapshot
       v30_restored = $restore; a17_writes_and_both_formats = 'PASS'; full_hardware_tests = 'Not run by installer'
       utc = [DateTime]::UtcNow.ToString('o') } | ConvertTo-Json -Depth 6 |
        Set-Content -LiteralPath (Join-Path $logs "result-$runId.json") -Encoding UTF8
    Write-InstallerMessage 'Clean A17 installation and actual boot verified. Keep installer-logs private.' 'Чистая установка A17 и фактическая загрузка проверены. Журналы installer-logs храните частно.'
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
finally { if ($transcriptStarted) { Stop-Transcript | Out-Null } }
