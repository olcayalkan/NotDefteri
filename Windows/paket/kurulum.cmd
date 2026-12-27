@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0kurulum.ps1" %*
endlocal
