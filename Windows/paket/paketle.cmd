@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0paketle.ps1" %*
endlocal
