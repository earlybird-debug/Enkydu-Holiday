@echo off
setlocal
title Enkydu Holliday - Install
set "URL=https://raw.githubusercontent.com/earlybird-debug/Enkydu-Holiday/main/install/install.ps1"
if defined ENKYDU_INSTALL_URL set "URL=%ENKYDU_INSTALL_URL%"
set "SCRIPT=%TEMP%\enkydu-holliday-install.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $wc = New-Object System.Net.WebClient; $wc.Headers.Add('User-Agent', 'Enkydu-Holliday-Installer'); $wc.DownloadFile('%URL%', '%SCRIPT%'); $wc.Dispose() } catch { Write-Host ''; Write-Host ('[FAIL] Could not download the installer: ' + $_.Exception.Message) -ForegroundColor Red; Write-Host 'Check your internet connection and run Install.cmd again.'; Write-Host 'You can also download the files by hand from https://github.com/earlybird-debug/Enkydu-Holliday'; exit 1 }"
if errorlevel 1 goto failed
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" %*
set "RC=%ERRORLEVEL%"
goto done
:failed
set "RC=1"
:done
echo.
pause
exit /b %RC%
