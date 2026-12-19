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
    Write-InstallerMessage 'Package: A17 .18.03. Includes a kernel USB sleep fix (not confirmed against the reported hang). The data-preserving update passed on the owner''s phone; clean installation has not been tested.' 'Пакет: A17 .18.03. Добавлено исправление засыпания USB в ядре (на зависании тестера не подтверждено). Обновление с сохранением данных проверено на телефоне владельца; чистая установка не проверялась.'
    if ($VerifyOnly) { Write-Host 'VERIFY ONLY PASS. No phone commands or downloads.'; exit 0 }
    $runId = [Guid]::NewGuid().ToString('N')
    $logs = Join-Path $PackageRoot 'installer-logs'
    [void](New-Item -ItemType Directory -Force -Path $logs)
    Start-Transcript -LiteralPath (Join-Path $logs "clean-$runId.txt") | Out-Null
    $transcriptStarted = $true
    Write-InstallerMessage 'A17: clean installation erases data; updating an earlier signed A17 keeps data. Keep the bootloader unlocked. Connect only one CAT.' 'A17: чистая установка стирает данные, обновление ранней подписанной A17 сохраняет данные. Загрузчик должен быть открыт. Подключите только один CAT.'
    Write-Host 'V30: https://github.com/Arleckin75/cat-s22-flip-stock-restore'
    Write-InstallerMessage '1 - Restore complete V30, then install A17 (default)' '1 - Восстановить полную V30, затем установить A17 (по умолчанию)'
    Write-InstallerMessage '2 - V30 is already installed: verify it and skip restoration' '2 - V30 уже установлена: проверить её и пропустить восстановление'
    Write-InstallerMessage '3 - Update an earlier signed project A17; KEEP DATA' '3 - Обновить раннюю подписанную A17 нашего проекта; СОХРАНИТЬ ДАННЫЕ'
    $choice = Read-InstallerInput 'Choose 1, 2 or 3; Enter = 1; Q cancels' 'Выберите 1, 2 или 3; Enter = 1; Q отменяет'
    $update = $choice.Trim() -eq '3'
    $restore = $false
    if (-not $update) { $restore = Get-CleanInstallRestoreChoice $choice }
    $expectedSerial = ''
    $pendingPath = Join-Path $logs 'update-pending.json'
    $resume = $null
    if ($update) {
        $pending = Get-PendingUpdate $pendingPath $manifest
        if ($pending) {
            Write-InstallerMessage 'An earlier update of this phone did not finish. If it no longer boots Android, hold it in the bootloader and type RESUME to write the same four images again; data is kept.' 'Прошлое обновление этого телефона не завершилось. Если Android не загружается, переведите телефон в загрузчик и введите RESUME: те же четыре образа будут записаны снова, данные сохранятся.'
            if ((Read-InstallerInput 'RESUME, or Enter to check the running Android as usual' 'RESUME или Enter для обычной проверки Android') -ceq 'RESUME') { $resume = $pending }
        }
    }
    if ($restore) {
        Write-InstallerMessage 'V30 restoration downloads v29.zip (1,229,912,590 bytes) and v30.zip (73,419,178 bytes) from the official ota.googlezip.net server when not cached. They are NOT included in this archive. Stock progress messages are in English.' 'Восстановление V30 скачивает v29.zip (1 229 912 590 байт) и v30.zip (73 419 178 байт) с официального сервера ota.googlezip.net, если их ещё нет в кеше. Эти пакеты НЕ включены в архив. Сообщения stock-скрипта — на английском.'
        Confirm-InstallerAction 'START' 'Allow these downloads and start the existing V30 restore project. A further V30 confirmation precedes writes.' 'Разрешить эти загрузки и запустить существующий проект восстановления V30. Перед записью потребуется отдельное подтверждение V30.'
        $receiptPath = Join-Path $logs "stock-$runId.json"
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'restore-v30-phase.ps1') -PackageRoot $PackageRoot -Language $Language -RunId $runId -Receipt $receiptPath
        Assert-StockPhaseResult $LASTEXITCODE $receiptPath $runId $PackageRoot
        $receipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $expectedSerial = $receipt.bootloader_serial
    }
    if ($resume) {
        Assert-AndroidSnapshot $resume.Snapshot 'UpdateSource'
        $sourceAndroid = [pscustomobject]@{ Serial = $resume.Serial; Snapshot = $resume.Snapshot }
        $dataMarker = $resume.Marker
        $global:CatS22Installer.UpdateSource = $resume.Snapshot
    } elseif ($update) {
        Write-InstallerMessage 'Back up important data first. Only the signed project A17 builds listed in README are accepted. Stock, test-keys and unknown builds are rejected.' 'Сначала сохраните резервную копию важных данных. Принимаются только подписанные A17 проекта, перечисленные в README. Стоковые, test-keys и неизвестные сборки не принимаются.'
        $sourceAndroid = Wait-VerifiedAndroid 'UpdateSource'
        Assert-CatBattery $sourceAndroid.Serial
        $dataMarker = Get-UserDataMarker $sourceAndroid.Serial
        $global:CatS22Installer.UpdateSource = $sourceAndroid.Snapshot
        foreach ($filename in @('dtbo.img','boot.img','recovery.img','super.img')) { Write-Host ($filename + '  ' + $manifest.images.$filename.sha256) }
        Write-Host ($sourceAndroid.Snapshot['ro.build.version.incremental'] + ' -> ' + $manifest.build + ' / ' + $manifest.package_revision)
        Confirm-InstallerAction 'UPDATE' 'Update dtbo/boot/recovery/super and keep internal data. No V30 restoration or downloads. Keep the USB cable connected.' 'Обновить dtbo/boot/recovery/super с сохранением внутренних данных. Без восстановления и загрузки V30. Не отключайте USB-кабель.'
    } else {
        # Both clean-install paths require a real, authorized Android 11 V30 boot.
        $sourceAndroid = Wait-VerifiedAndroid 'V30'
        $global:CatS22Installer.V30Verified = $true
        Assert-CatBattery $sourceAndroid.Serial
        foreach ($filename in @('vbmeta-disabled.img','dtbo.img','boot.img','recovery.img','super.img')) { Write-Host ($filename + '  ' + $manifest.images.$filename.sha256) }
        Confirm-InstallerAction 'A17' 'V30 boot verified. Write vbmeta/dtbo/boot/recovery/super, format metadata ext4 and userdata F2FS: ALL DATA WILL BE ERASED.' 'Загрузка V30 проверена. Запись vbmeta/dtbo/boot/recovery/super, metadata ext4 и userdata F2FS: ВСЕ ДАННЫЕ БУДУТ СТЁРТЫ.'
    }
    $global:CatS22Installer.AndroidSerial = $sourceAndroid.Serial
    if (-not $resume) {
        [void](Invoke-CatTool $global:CatS22Installer.Adb @('-s', $sourceAndroid.Serial, 'reboot', 'bootloader'))
    }
    $bootloaderSerial = Wait-CatBootloaderSerial
    if ($expectedSerial -and $bootloaderSerial -cne $expectedSerial) { throw 'The restored CAT was replaced; no A17 images written' }
    Assert-CatBootloaderIdentity $bootloaderSerial $sourceAndroid.Serial
    if ($update) { Save-PendingUpdate $pendingPath $manifest $sourceAndroid $dataMarker }
    if ($update) { Invoke-A17ImageUpdate $bootloaderSerial } else { Invoke-A17ImageInstall $bootloaderSerial }
    $userAndroid = Wait-VerifiedAndroid 'A17'
    if ($userAndroid.Serial -cne $sourceAndroid.Serial) { throw 'A different CAT booted; result not verified' }
    if ($update -and (Get-UserDataMarker $userAndroid.Serial) -cne $dataMarker) { throw 'User data marker changed; preservation NOT verified' }
    # A clean install also ends any unfinished update: its data marker is gone.
    Remove-Item -LiteralPath $pendingPath -Force -ErrorAction SilentlyContinue
    @{ build = $manifest.build; package_revision = $manifest.package_revision
       package_images = $manifest.images
       source_boot = $sourceAndroid.Snapshot; user_boot = $userAndroid.Snapshot
       v30_restored = $restore; mode = $(if ($update) {'update-keep-data'} else {'clean'})
       image_writes = 'PASS'; userdata_and_metadata_formatted = (-not $update)
       user_data_marker_unchanged = $(if ($update) {$true} else {$null})
       full_hardware_tests = 'Not run by installer'
       utc = [DateTime]::UtcNow.ToString('o') } | ConvertTo-Json -Depth 6 |
        Set-Content -LiteralPath (Join-Path $logs "result-$runId.json") -Encoding UTF8
    Write-InstallerMessage 'A17 installation and actual boot verified. Keep installer-logs private.' 'Установка A17 и фактическая загрузка проверены. Журналы installer-logs храните частно.'
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
finally { if ($transcriptStarted) { Stop-Transcript | Out-Null } }
