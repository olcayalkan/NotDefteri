@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0calistir.ps1" %*
endlocal
