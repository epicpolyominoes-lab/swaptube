@echo off
rem Wrapper so you do not have to fight PowerShell execution policy. Usage: go.bat MandelbrotDemo 1280 720 30
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0go.ps1" %*
