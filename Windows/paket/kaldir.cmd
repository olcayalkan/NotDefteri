@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0kaldir.ps1" %*
endlocal
