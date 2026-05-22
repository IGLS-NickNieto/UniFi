@echo off
REM UniFi Docker Compose Maintenance Script
REM Handle updates and cleanup

setlocal enabledelayedexpansion

set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"

cls
echo.
echo ====================================================================
echo                   UniFi Docker Compose - MAINTENANCE
echo ====================================================================
echo.

docker ps > nul 2>&1
if errorlevel 1 (
    echo [ERROR] Docker daemon is not running
    echo.
    pause
    exit /b 1
)

:show_menu
cls
echo.
echo MAINTENANCE OPTIONS:
echo ====================================================================
echo.
echo 1. Check for updates (manual)
echo 2. Pull latest images
echo 3. Clean up old Docker images
echo 4. View system disk usage
echo 5. Return to menu
echo.
set /p choice="Select option (1-5): "

if "!choice!"=="1" goto :check_updates
if "!choice!"=="2" goto :pull_updates
if "!choice!"=="3" goto :cleanup_images
if "!choice!"=="4" goto :disk_usage
if "!choice!"=="5" exit /b 0
goto :invalid_choice

:check_updates
cls
echo.
echo Checking for available updates...
echo.
docker compose pull --dry-run
echo.
echo Note: Watchtower automatically checks for updates daily at 2 AM UTC.
echo Edit .env to change WATCHTOWER_SCHEDULE and WATCHTOWER_CLEANUP.
echo See docs\configuration.md for supported settings.
echo.
pause
goto :show_menu

:pull_updates
cls
echo.
echo Pulling latest images...
echo.
docker compose pull
if errorlevel 1 (
    echo.
    echo [ERROR] Failed to pull images
    echo.
) else (
    echo.
    echo [OK] Latest images pulled
    echo.
    set /p restart="Restart services with new images? (y/n): "
    if /i "!restart!"=="y" (
        echo.
        echo Restarting services...
        docker compose up -d
        echo [OK] Services restarted
    )
)
echo.
pause
goto :show_menu

:cleanup_images
cls
echo.
echo This will remove unused Docker images and volumes.
echo This frees up disk space but cannot be undone.
echo.
set /p confirm="Continue? (y/n): "
if /i not "!confirm!"=="y" (
    echo Cancelled.
    echo.
    pause
    goto :show_menu
)
echo.
echo Running cleanup...
docker system prune -f
if errorlevel 1 (
    echo.
    echo [ERROR] Cleanup had errors
    echo.
) else (
    echo.
    echo [OK] Cleanup completed
    echo.
)
pause
goto :show_menu

:disk_usage
cls
echo.
echo DOCKER SYSTEM DISK USAGE:
echo ====================================================================
echo.
docker system df
echo.
echo UniFi Data Directory:
docker compose exec -T unifi-controller du -sh /config 2> nul || echo (Unable to determine)
echo.
echo Backup Directory:
if exist "backups" (
    for /f %%a in ('powershell -NoProfile -Command "'{0:N2} MB' -f ((Get-ChildItem -Path ''backups'' -Recurse -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB)"') do (
        echo   %%a
    )
) else (
    echo   (No backup directory)
)
echo.
pause
goto :show_menu

:invalid_choice
echo.
echo [ERROR] Invalid option
echo.
pause
goto :show_menu
