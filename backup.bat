@echo off
REM UniFi Docker Compose Backup Script
REM Create, inspect, and restore backups

setlocal enabledelayedexpansion

set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"

:show_menu
cls
echo.
echo ====================================================================
echo                   UniFi Docker Compose - BACKUP
echo ====================================================================
echo.

docker ps > nul 2>&1
if errorlevel 1 (
    echo [ERROR] Docker daemon is not running
    echo.
    pause
    exit /b 1
)

echo BACKUP OPTIONS:
echo ====================================================================
echo.
echo 1. Create backup now
echo 2. List backups
echo 3. Restore latest backup
echo 4. Restore specific backup
echo 5. View backup log
echo 6. Clean old backups (uses BACKUP_RETENTION_DAYS from .env)
echo 7. Return to menu
echo.
set /p choice="Select option (1-7): "

if "!choice!"=="1" goto :create_backup
if "!choice!"=="2" goto :list_backups
if "!choice!"=="3" goto :restore_latest
if "!choice!"=="4" goto :restore_specific
if "!choice!"=="5" goto :view_log
if "!choice!"=="6" goto :cleanup_backups
if "!choice!"=="7" exit /b 0
goto :invalid_choice

:create_backup
cls
echo.
docker compose ps unifi-controller | findstr "Up" > nul 2>&1
if errorlevel 1 (
    echo [ERROR] UniFi Controller is not running
    echo Start it first with start.bat or menu.bat.
    echo.
    pause
    goto :show_menu
)

echo Creating backup...
echo.
docker compose exec -T unifi-backup /scripts/backup.sh
if errorlevel 1 (
    echo.
    echo [ERROR] Backup failed
) else (
    echo.
    echo [OK] Backup created successfully
)
echo.
pause
goto :show_menu

:list_backups
cls
echo.
echo AVAILABLE BACKUPS:
echo ====================================================================
echo.
if exist "backups" (
    for /f %%a in ('powershell -NoProfile -Command "(Get-ChildItem -Path ''backups'' -Filter ''unifi-backup-*.tar.gz'' -File -ErrorAction SilentlyContinue | Measure-Object).Count"') do (
        set backup_count=%%a
    )

    if "!backup_count!"=="0" (
        echo   [NO BACKUPS FOUND]
    ) else (
        powershell -NoProfile -Command "Get-ChildItem -Path 'backups' -Filter 'unifi-backup-*.tar.gz' -File | Sort-Object LastWriteTime -Descending | Select-Object LastWriteTime, Length, Name | Format-Table -AutoSize"
    )
) else (
    echo   [NO BACKUP DIRECTORY]
)
echo.
pause
goto :show_menu

:restore_latest
set "BACKUP_NAME="
for /f "usebackq delims=" %%a in (`powershell -NoProfile -Command "$item = Get-ChildItem -Path 'backups' -Filter 'unifi-backup-*.tar.gz' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1; if ($item) { $item.Name }"`) do (
    set "BACKUP_NAME=%%a"
)

if not defined BACKUP_NAME (
    cls
    echo.
    echo [ERROR] No backups are available to restore.
    echo.
    pause
    goto :show_menu
)

cls
echo.
echo Latest backup: !BACKUP_NAME!
goto :run_restore

:restore_specific
cls
echo.
echo AVAILABLE BACKUPS:
echo ====================================================================
echo.
powershell -NoProfile -Command "Get-ChildItem -Path 'backups' -Filter 'unifi-backup-*.tar.gz' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -ExpandProperty Name"
echo.
set /p BACKUP_NAME="Enter the backup filename to restore: "
if "!BACKUP_NAME!"=="" (
    echo.
    echo [CANCELLED] No backup selected
    echo.
    pause
    goto :show_menu
)

if not exist "backups\!BACKUP_NAME!" (
    echo.
    echo [ERROR] Backup not found: !BACKUP_NAME!
    echo.
    pause
    goto :show_menu
)

:run_restore
echo.
echo [WARNING] This will overwrite the current UniFi configuration.
set /p confirm="Continue? (y/n): "
if /i not "!confirm!"=="y" (
    echo.
    echo [CANCELLED] Restore skipped
    echo.
    pause
    goto :show_menu
)

echo.
echo Stopping controller services...
docker compose stop unifi-controller unifi-backup
if errorlevel 1 (
    echo [ERROR] Failed to stop services
    echo.
    pause
    goto :show_menu
)

echo Restoring !BACKUP_NAME!...
docker compose run --rm -T --no-deps -v "%SCRIPT_DIR%backups:/backups:ro" --entrypoint /bin/sh unifi-controller -c "rm -rf /config/* && tar -xzf \"/backups/!BACKUP_NAME!\" -C /config"
if errorlevel 1 (
    echo.
    echo [ERROR] Restore failed
    echo.
    pause
    goto :show_menu
)

echo Starting services...
docker compose up -d
if errorlevel 1 (
    echo.
    echo [ERROR] Restore completed, but services did not restart cleanly
    echo.
    pause
    goto :show_menu
)

echo.
echo [OK] Restore completed
echo Open https://localhost:8443 after the controller finishes booting.
echo.
pause
goto :show_menu

:view_log
cls
echo.
echo BACKUP LOG:
echo ====================================================================
echo.
if exist "backups\backup.log" (
    type "backups\backup.log"
) else (
    echo   [NO LOG FILE]
)
echo.
pause
goto :show_menu

:cleanup_backups
cls
echo.
call :resolve_retention_days
echo Backup files older than !BACKUP_RETENTION_DAYS! days will be deleted.
echo.
set /p confirm="Continue? (y/n): "
if /i not "!confirm!"=="y" (
    echo Cancelled.
    echo.
    pause
    goto :show_menu
)

echo.
echo Cleaning up old backups...
powershell -NoProfile -Command "$days = [int]'!BACKUP_RETENTION_DAYS!'; Get-ChildItem -Path 'backups' -Filter 'unifi-backup-*.tar.gz' -File -ErrorAction SilentlyContinue | Where-Object {$_.LastWriteTime -lt (Get-Date).AddDays(-$days)} | Remove-Item -Force"
if errorlevel 1 (
    echo [WARNING] Cleanup may have had issues
) else (
    echo [OK] Cleanup complete
)
echo.
pause
goto :show_menu

:resolve_retention_days
set "BACKUP_RETENTION_DAYS=30"
for /f "usebackq delims=" %%a in (`powershell -NoProfile -Command "$path = Join-Path '%SCRIPT_DIR%' '.env'; if (Test-Path $path) { $match = Get-Content $path | Where-Object { $_ -match '^[ ]*BACKUP_RETENTION_DAYS=' } | Select-Object -First 1; if ($match) { ($match -split '=', 2)[1].Trim() } }"`) do (
    if not "%%a"=="" set "BACKUP_RETENTION_DAYS=%%a"
)
exit /b 0

:invalid_choice
echo.
echo [ERROR] Invalid option
echo.
pause
goto :show_menu
