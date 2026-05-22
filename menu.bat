@echo off
REM UniFi Docker Compose Main Menu Script
REM Central hub for all operations

setlocal enabledelayedexpansion

set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"

:main_menu
call :resolve_controller_host
cls
echo.
echo ============================================================================
echo                    UniFi Docker Compose - MAIN MENU
echo ============================================================================
echo.
if defined CONTROLLER_HOST (
    echo   Controller URL: https://!CONTROLLER_HOST!:8443
) else (
    echo   Controller URL: Set CONTROLLER_HOST in .env for AP adoption
)
echo   Local Fallback: https://localhost:8443
echo.
echo ============================================================================
echo.
echo QUICK START:
echo   1. Start UniFi
echo   2. Stop UniFi
echo   3. Check Status / Health
echo.
echo OPERATIONS:
echo   4. View Logs
echo   5. Backup / Restore
echo   6. Maintenance / Update
echo.
echo MANAGEMENT:
echo   7. Open Web Interface
echo   8. Documentation
echo.
echo ADVANCED:
echo   9. Docker Compose Shell
echo   0. Exit
echo.
echo ============================================================================
echo.
set /p choice="Select option (0-9): "

if "!choice!"=="1" goto :start_unifi
if "!choice!"=="2" goto :stop_unifi
if "!choice!"=="3" goto :check_status
if "!choice!"=="4" goto :view_logs
if "!choice!"=="5" goto :backup_restore
if "!choice!"=="6" goto :maintenance
if "!choice!"=="7" goto :open_web
if "!choice!"=="8" goto :documentation
if "!choice!"=="9" goto :docker_shell
if "!choice!"=="0" exit /b 0
goto :invalid_choice

:start_unifi
call start.bat
goto :main_menu

:stop_unifi
call stop.bat
goto :main_menu

:check_status
call status.bat
goto :main_menu

:view_logs
call logs.bat
goto :main_menu

:backup_restore
call backup.bat
goto :main_menu

:maintenance
call maintenance.bat
goto :main_menu

:open_web
cls
echo.
call :resolve_controller_host
if defined CONTROLLER_HOST (
    echo Opening https://!CONTROLLER_HOST!:8443 in default browser...
) else (
    echo [WARNING] No LAN controller host is configured.
    if defined CONTROLLER_HOST_WARNING echo !CONTROLLER_HOST_WARNING!
    echo Opening browser-only fallback https://localhost:8443 instead...
)
echo.
timeout /t 2 /nobreak > nul
if defined CONTROLLER_HOST (
    start https://!CONTROLLER_HOST!:8443
) else (
    start https://localhost:8443
)
echo.
if defined CONTROLLER_HOST (
    echo If the browser did not open, navigate to https://!CONTROLLER_HOST!:8443 manually.
) else (
    echo If the browser did not open, navigate to https://localhost:8443 manually.
    echo Set CONTROLLER_HOST in .env before adopting APs.
)
echo Accept the certificate warning on first access.
echo.
pause
goto :main_menu

:documentation
cls
echo.
echo ============================================================================
echo                        DOCUMENTATION
echo ============================================================================
echo.
echo Available documentation files:
echo.
echo   README.md                     - Main overview and quick start
echo   docs\windows.md              - Windows batch workflow
echo   docs\operations.md           - CLI operations and troubleshooting
echo   docs\configuration.md        - Supported .env settings
echo   docs\deployment-checklist.md - Deployment and restore checks
echo.
echo Opening README.md...
echo.
if exist README.md (
    start notepad README.md
) else (
    echo [ERROR] README.md not found in %SCRIPT_DIR%
)
echo.
pause
goto :main_menu

:docker_shell
cls
echo.
echo ============================================================================
echo                   Docker Compose Shell - Commands
echo ============================================================================
echo.
echo Common commands:
echo   docker compose ps                    - List running containers
echo   docker compose logs -f               - View logs (all services)
echo   docker compose up -d                 - Start all services
echo   docker compose down                  - Stop and remove containers
echo   docker compose restart               - Restart all services
echo   docker compose pull                  - Pull latest images
echo   ./manage.sh help                     - Shell management commands
echo.
echo Press any key to return to menu...
pause > nul
goto :main_menu

:invalid_choice
cls
echo.
echo [ERROR] Invalid option. Please select 0-9.
echo.
timeout /t 2 /nobreak > nul
goto :main_menu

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
