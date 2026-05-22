@echo off
REM UniFi Docker Compose Status Script
REM Displays current status and health of all services

setlocal enabledelayedexpansion

set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"

:start
call :resolve_controller_host
cls
echo.
echo ====================================================================
echo                   UniFi Docker Compose - STATUS
echo ====================================================================
echo.

docker ps > nul 2>&1
if errorlevel 1 (
    echo [ERROR] Docker daemon is not running
    echo.
    pause
    exit /b 1
)

echo SERVICE STATUS:
echo ====================================================================
docker compose ps
echo.

echo HEALTH CHECKS:
echo ====================================================================
echo.
echo Checking UniFi Controller...
docker compose exec -T unifi-controller curl -sf http://localhost:8080/status > nul 2>&1
if errorlevel 1 (
    echo   [UNHEALTHY] Controller is not responding
) else (
    echo   [HEALTHY] Controller is responding
)

docker compose ps unifi-backup | findstr "Up" > nul 2>&1
if errorlevel 1 (
    echo   [OFFLINE] Backup service is not running
) else (
    echo   [RUNNING] Backup service is operational
)

docker compose ps unifi-watchtower | findstr "Up" > nul 2>&1
if errorlevel 1 (
    echo   [OFFLINE] Watchtower is not running
) else (
    echo   [RUNNING] Watchtower is monitoring for updates
)
echo.

echo DISK USAGE:
echo ====================================================================
docker compose exec -T unifi-controller df -h / 2> nul | findstr "overlay" || echo   (Unable to determine)
echo.

echo RESOURCE USAGE (Services):
echo ====================================================================
for /f "tokens=*" %%a in ('docker stats --no-stream --format "table {{.Container}}\t{{.MemUsage}}" unifi-controller unifi-backup unifi-watchtower 2^>nul ^| findstr /v "CONTAINER"') do (
    echo   %%a
)
echo.

echo PORT MAPPINGS:
echo ====================================================================
echo   3478  UDP  - Device discovery (STUN)
echo   10001 UDP  - Device discovery protocol
echo   8080  TCP  - HTTP redirect
echo   8443  TCP  - HTTPS GUI/API
echo   1900  UDP  - UPnP discovery
echo   6789  TCP  - Throughput measurement
echo.

echo BACKUP STATUS:
echo ====================================================================
if exist "backups" (
    echo   Location: backups\
    for /f %%a in ('powershell -NoProfile -Command "(Get-ChildItem -Path ''backups'' -Filter ''unifi-backup-*.tar.gz'' -File -ErrorAction SilentlyContinue | Measure-Object).Count"') do (
        set backup_count=%%a
    )

    if "!backup_count!"=="0" (
        echo   [NO BACKUPS] Run backup.bat to create one
    ) else (
        echo   [!backup_count! BACKUPS FOUND]
        echo.
        echo   Recent backups:
        for /f "usebackq delims=" %%a in (`powershell -NoProfile -Command "Get-ChildItem -Path 'backups' -Filter 'unifi-backup-*.tar.gz' -File | Sort-Object LastWriteTime | Select-Object -Last 5 -ExpandProperty Name"`) do (
            echo     %%a
        )
    )
) else (
    echo   [NO BACKUP DIRECTORY]
)
echo.

echo ACCESS INFORMATION:
echo ====================================================================
if defined CONTROLLER_HOST (
    echo   Controller URL: https://!CONTROLLER_HOST!:8443
    echo   Inform URL:     http://!CONTROLLER_HOST!:8080/inform
) else (
    echo   [WARNING] No LAN controller host is configured.
    if defined CONTROLLER_HOST_WARNING echo   !CONTROLLER_HOST_WARNING!
    echo   Set CONTROLLER_HOST in .env before adopting APs.
)
echo   Local fallback:  https://localhost:8443
echo   HTTP Redirect:   http://localhost:8080
echo   Accept certificate warning on first access
echo.

echo QUICK COMMANDS:
echo ====================================================================
echo   start.bat              - Start all services
echo   stop.bat               - Stop all services
echo   status.bat             - Show this status
echo   logs.bat               - View logs
echo   backup.bat             - Backup and restore tasks
echo   maintenance.bat        - Updates and cleanup
echo   README.md              - Main project guide
echo.
echo CLI Alternative:
echo   ./manage.sh health
echo   ./manage.sh logs
echo   ./manage.sh backup-now
echo.

echo ====================================================================
echo.
echo Press any key to continue or press F5 to refresh...
pause > nul
cls
goto :start

:resolve_controller_host
set "CONTROLLER_HOST="
set "CONTROLLER_HOST_WARNING="
set "HOST_FILE=%TEMP%\unifi-controller-host-%RANDOM%-%RANDOM%.txt"
set "ERR_FILE=%TEMP%\unifi-controller-host-%RANDOM%-%RANDOM%.err"

powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%scripts\detect-controller-host.ps1" -EnvFile "%SCRIPT_DIR%.env" > "!HOST_FILE!" 2> "!ERR_FILE!"
if errorlevel 1 (
    if exist "!ERR_FILE!" set /p CONTROLLER_HOST_WARNING=<"!ERR_FILE!"
) else (
    if exist "!HOST_FILE!" set /p CONTROLLER_HOST=<"!HOST_FILE!"
)

if exist "!HOST_FILE!" del /q "!HOST_FILE!" > nul 2>&1
if exist "!ERR_FILE!" del /q "!ERR_FILE!" > nul 2>&1

if not defined CONTROLLER_HOST if not defined CONTROLLER_HOST_WARNING set "CONTROLLER_HOST_WARNING=Unable to detect a LAN controller host automatically."
exit /b 0
