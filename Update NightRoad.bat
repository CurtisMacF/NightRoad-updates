@echo off
title Updating NightRoad
cd /d "%~dp0"
rem Double-click this. It looks on Curtis's GitHub page for something newer, checks it, puts it in place and says when it is done. A zip dropped on it works too.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Updater\update.ps1" "%~1"
echo.
pause
