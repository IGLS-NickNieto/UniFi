@echo off
REM UniFi Windows Batch Scripts - Quick Help Guide
REM Run this for help on using the batch scripts

setlocal enabledelayedexpansion

cls
echo.
echo ============================================================================
echo                  UniFi Windows Batch Scripts - HELP
echo ============================================================================
echo.
echo This folder contains the Windows controls for your UniFi stack.
echo You can double-click any .bat file from File Explorer.
echo The recommended long-term server pattern is Hyper-V ^> Ubuntu Server LTS ^> Docker Compose.
echo.
echo ============================================================================
echo                          AVAILABLE SCRIPTS
echo ============================================================================
echo.
echo START HERE:
echo   menu.bat              - Main menu for all operations
echo.
echo DAILY OPERATIONS:
echo   start.bat             - Start the stack
echo   stop.bat              - Stop the stack
echo   status.bat            - Check health and recent backups
echo   logs.bat              - Follow service logs
echo.
echo BACKUP AND MAINTENANCE:
echo   backup.bat            - Create, list, and restore backups
echo   maintenance.bat       - Update images and clean Docker resources
echo.
echo ============================================================================
echo                          QUICK START
echo ============================================================================
echo.
echo 1. Start Docker Desktop.
echo 2. Double-click start.bat or open menu.bat and choose 1.
echo 3. Wait 60-90 seconds.
echo 4. Open https://localhost:8443.
echo 5. Accept the certificate warning and finish the setup wizard.
echo.
echo ============================================================================
echo                          COMMON TASKS
echo ============================================================================
echo.
echo Start UniFi:            start.bat
echo Stop UniFi:             stop.bat
echo Check status:           status.bat
echo View logs:              logs.bat
echo Create backup:          backup.bat ^> 1
echo Restore latest backup:  backup.bat ^> 3
echo Restore specific file:  backup.bat ^> 4
echo Update images:          maintenance.bat ^> 2
echo.
echo ============================================================================
echo                          DOCUMENTATION
echo ============================================================================
echo.
echo   README.md                     - Main overview and quick start
echo   docs\windows.md              - Windows batch workflow
echo   docs\operations.md           - CLI operations and troubleshooting
echo   docs\configuration.md        - Supported .env settings
echo   docs\deployment-checklist.md - Deployment and restore checks
echo.
echo ============================================================================
echo                          TROUBLESHOOTING
echo ============================================================================
echo.
echo 1. Confirm Docker Desktop is running.
echo 2. Run status.bat to inspect service health.
echo 3. Run logs.bat to view controller or backup errors.
echo 4. See docs\operations.md for the CLI troubleshooting path.
echo.
echo ============================================================================
echo.
echo Press any key to close this window...
pause > nul
