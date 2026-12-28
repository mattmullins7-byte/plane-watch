@echo off
rem Runs a temporary copy of the uninstaller so this folder can be deleted.
copy /y "%~dp0uninstall.ps1" "%TEMP%\planewatch-uninstall.ps1" >nul
start "" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%TEMP%\planewatch-uninstall.ps1" -Target "%~dp0."
exit
