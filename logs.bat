@echo off
REM UniFi Docker Compose Logs Script
REM Displays logs from services in real-time

setlocal enabledelayedexpansion

REM Get the directory where this script is located
set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"

cls
echo.
echo ====================================================================
echo                   UniFi Docker Compose - LOGS
echo ====================================================================
echo.

REM Check if Docker is running
docker ps > nul 2>&1
if errorlevel 1 (
    echo [ERROR] Docker daemon is not running
    echo.
    pause
    exit /b 1
)

REM Show menu
:show_menu
cls
echo.
echo SELECT SERVICE TO VIEW:
echo ====================================================================
echo.
echo 1. UniFi Controller (main logs)
echo 2. Backup Service
echo 3. Watchtower (auto-update)
echo 4. All Services (combined)
echo 5. Return to menu
echo.
set /p choice="Select option (1-5): "

if "!choice!"=="1" goto :controller_logs
if "!choice!"=="2" goto :backup_logs
if "!choice!"=="3" goto :watchtower_logs
if "!choice!"=="4" goto :all_logs
if "!choice!"=="5" exit /b 0
goto :invalid_choice

:controller_logs
cls
echo.
echo UniFi Controller Logs (Press Ctrl+C to stop):
echo ====================================================================
echo.
docker compose logs -f unifi-controller
goto :show_menu

:backup_logs
cls
echo.
echo Backup Service Logs (Press Ctrl+C to stop):
echo ====================================================================
echo.
docker compose logs -f unifi-backup
goto :show_menu

:watchtower_logs
cls
echo.
echo Watchtower Logs (Press Ctrl+C to stop):
echo ====================================================================
echo.
docker compose logs -f unifi-watchtower
goto :show_menu

:all_logs
cls
echo.
echo All Services Logs (Press Ctrl+C to stop):
echo ====================================================================
echo.
docker compose logs -f
goto :show_menu

:invalid_choice
echo.
echo [ERROR] Invalid option
echo.
pause
goto :show_menu
