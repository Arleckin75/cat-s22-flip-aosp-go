@echo off
rem Copyright (C) 2026 The CAT S22 Flip AOSP Go project
rem SPDX-License-Identifier: Apache-2.0
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0installer\install-clean.ps1" -PackageRoot "%~dp0." %*
set "installerExit=%errorlevel%"
echo.
pause
exit /b %installerExit%
