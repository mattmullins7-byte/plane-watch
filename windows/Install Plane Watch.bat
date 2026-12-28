@echo off
title Install Plane Watch
if not exist "%~dp0files\install.ps1" (
  echo.
  echo  Please unzip Plane Watch first.
  echo.
  echo  Right-click the PlaneWatch zip file, choose "Extract All", then open
  echo  the new PlaneWatch folder and double-click "Install Plane Watch" again.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\install.ps1"
