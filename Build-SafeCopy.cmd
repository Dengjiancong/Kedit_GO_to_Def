@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Build-SafeCopy.ps1"
if errorlevel 1 (
    echo Build failed.
    pause
    exit /b 1
)
echo Build complete.
pause
