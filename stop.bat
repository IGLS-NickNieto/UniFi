@echo off
REM UniFi Docker Compose Stop Script
REM Gracefully stops all services

setlocal enabledelayedexpansion

set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"

cls
echo.
echo ====================================================================
echo                   UniFi Docker Compose - STOP
echo ====================================================================
echo.

echo Checking Docker daemon...
docker ps > nul 2>&1
if errorlevel 1 (
    echo.
    echo [ERROR] Docker daemon is not running
    echo.
    pause
    exit /b 1
)
echo [OK] Docker is running
echo.

echo Checking service status...
docker compose ps | findstr "unifi-controller" > nul 2>&1
if errorlevel 1 (
    echo.
    echo [INFO] No UniFi services are currently running
    echo.
    pause
    exit /b 0
)
echo [OK] Services are running
echo.

echo Current Services:
echo.
docker compose ps
echo.

set /p confirm="Stop all services? (y/n): "
if /i not "!confirm!"=="y" (
    echo.
    echo [CANCELLED] Services remain running
    echo.
    pause
    exit /b 0
)

echo.
echo Stopping services...
docker compose stop
if errorlevel 1 (
    echo.
    echo [ERROR] Failed to stop services
    echo.
    pause
    exit /b 1
)
echo [OK] Services stopped
echo.

echo Verifying services are stopped...
docker compose ps | findstr "Up" > nul 2>&1
if errorlevel 1 (
    echo [OK] All services are stopped
) else (
    echo [WARNING] Some services may still be running
)

echo.
echo ====================================================================
echo                         STOP COMPLETE
echo ====================================================================
echo.
echo All UniFi services have been stopped.
echo.
echo To restart: Run start.bat or menu.bat
echo CLI alternative: ./manage.sh start
echo.
echo ====================================================================
echo.
pause
