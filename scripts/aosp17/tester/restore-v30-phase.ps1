# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
param([Parameter(Mandatory=$true)][string]$PackageRoot,
      [ValidateSet('en','ru')][string]$Language = 'en',
      [Parameter(Mandatory=$true)][string]$RunId,
      [Parameter(Mandatory=$true)][string]$Receipt)
$ErrorActionPreference = 'Stop'
try {
    . (Join-Path $PSScriptRoot 'installer-common.ps1')
    $PackageRoot = (Resolve-Path -LiteralPath $PackageRoot).Path
    $global:CatS22Installer = @{ Root = $PackageRoot; Language = $Language; StockSerial = ''
        Fastboot = (Join-Path $PackageRoot 'platform-tools/fastboot.exe') }
    $null = Test-InstallerPackage $PackageRoot
    $null = Test-ChecksumList $PackageRoot '__PAYLOAD_SHA256__'
    if ($RunId -notmatch '^[0-9a-f]{32}$' -or (Test-Path -LiteralPath $Receipt)) { throw 'Invalid stock-phase receipt' }
    # The upstream project downloads and verifies its official OTA packages
    # in this dedicated workspace; valid cached downloads are reused.
    $cache = Join-Path $PackageRoot 'stock-work'
    [void](New-Item -ItemType Directory -Force -Path $cache)
    Copy-Item -LiteralPath (Join-Path $PackageRoot 'platform-tools') -Destination $cache -Recurse -Force
    function Read-Host { param([string]$Prompt) Read-StockRestorePrompt $Prompt }
    # Execute the existing project unchanged, including its Windows driver setup.
    & (Join-Path $PackageRoot 'stock-restore/restore-stock-v30.ps1') -Flash -WorkDir $cache
    if ($LASTEXITCODE -ne 0 -or -not $global:CatS22Installer.StockSerial) { throw 'V30 restoration failed/stopped' }
    @{ run_id = $RunId; package_root = $PackageRoot; bootloader_serial = $global:CatS22Installer.StockSerial
       stock_writes_completed = $true; utc = [DateTime]::UtcNow.ToString('o') } |
        ConvertTo-Json | Set-Content -LiteralPath $Receipt -Encoding UTF8
    exit 0
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
