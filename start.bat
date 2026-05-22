@echo off
REM UniFi Docker Compose Start Script
REM Starts all services and waits for controller to be ready

setlocal enabledelayedexpansion

set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"
call :resolve_controller_host

cls
echo.
echo ====================================================================
echo                   UniFi Docker Compose - START
echo ====================================================================
echo.

echo Checking Docker daemon...
docker ps > nul 2>&1
if errorlevel 1 (
    echo.
    echo [ERROR] Docker daemon is not running
    echo Please start Docker Desktop and try again.
    echo.
    pause
    exit /b 1
)
echo [OK] Docker is running
echo.

echo [INFO] UniFi AP discovery works best with Docker Desktop host networking enabled.
echo [INFO] Docker Desktop: Settings ^> Resources ^> Network ^> Enable host networking
echo.

echo Starting UniFi services...
docker compose up -d
if errorlevel 1 (
    echo.
    echo [ERROR] Failed to start services
    echo.
    pause
    exit /b 1
)
echo [OK] Services started
echo.

echo Waiting for controller to start (up to 90 seconds)...
echo.
set /a count=0
:wait_loop
set /a count+=1

docker compose ps | findstr "unifi-controller" | findstr "Up" > nul 2>&1
if errorlevel 1 (
    if !count! lss 90 (
        echo   [!count!/90] Waiting for controller...
        timeout /t 1 /nobreak > nul
        goto :wait_loop
    )
    echo   [TIMEOUT] Controller did not report ready in time
) else (
    echo   Controller container is running
)

echo.
echo ====================================================================
echo                         STARTUP COMPLETE
echo ====================================================================
echo.
if defined CONTROLLER_HOST (
    echo Controller URL for AP adoption:
    echo   https://!CONTROLLER_HOST!:8443
    echo Inform URL:
    echo   http://!CONTROLLER_HOST!:8080/inform
    echo.
) else (
    echo [WARNING] Unable to determine a LAN controller host.
    if defined CONTROLLER_HOST_WARNING echo   !CONTROLLER_HOST_WARNING!
    echo   Set CONTROLLER_HOST in .env before adopting APs.
    echo.
)
echo Local browser-only fallback:
echo   https://localhost:8443
echo.
echo Windows Workflow:
echo   status.bat
echo   logs.bat
echo   backup.bat
echo   menu.bat
echo.
echo CLI Alternative:
echo   ./manage.sh status
echo   ./manage.sh health
echo   ./manage.sh logs
echo.
echo Note: The controller may still need 60-90 seconds to fully boot.
echo First-time setup: Accept the certificate warning and complete the wizard.
echo In UniFi, enable Override Inform Host and set it to the LAN controller host above.
echo See README.md for the streamlined project guide.
echo.
echo ====================================================================
echo.
pause
exit /b 0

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
