@echo off
chcp 65001 >nul 2>&1
cd /d "%~dp0.."

echo ========================================
echo   MiaoTie - One-Click Build Tool
echo ========================================
echo.

echo [1/2] Checking and installing Qt...
powershell.exe -ExecutionPolicy Bypass -NoProfile -File "scripts\install_qt.ps1"
if %ERRORLEVEL% NEQ 0 (
    echo Qt installation failed. Please check network and retry.
    pause
    exit /b 1
)

echo.
echo [2/2] Building MiaoTie.exe...
if "%~1"=="installer" (
    powershell.exe -ExecutionPolicy Bypass -NoProfile -File "scripts\build.ps1" -Installer
) else (
    powershell.exe -ExecutionPolicy Bypass -NoProfile -File "scripts\build.ps1"
)

if %ERRORLEVEL% NEQ 0 (
    echo Build failed.
    pause
    exit /b 1
)

echo.
echo SUCCESS! Output folder: out\MiaoTie\
echo.
pause
