@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0denetim.ps1" %*
endlocal
