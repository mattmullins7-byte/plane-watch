@echo off
title Plane Watch - leave this window open
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0helper.ps1"
if errorlevel 1 pause
