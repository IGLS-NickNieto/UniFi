# UniFi Install Guide

## Recommended Path

Use the Hyper-V Debian deployment flow first.

1. Prepare a Windows host with Hyper-V enabled.
2. Reserve or plan the controller VM IP.
3. Run `../hyperv/New-HyperVDebianUniFi.ps1`.
4. Complete the Debian installer using the generated boot line.
5. Let first-boot automation stage the repo assets into `/opt/unifi`.
6. Open `https://<vm-lan-ip>:8443` and finish the controller setup.
7. Set `Override Inform Host` to the controller IP or hostname.

## Alternate Path

Use the Windows workflow only when a Linux guest is not practical.

- Start Docker Desktop.
- Run `../start.bat` or `../menu.bat`.
- Follow `windows.md` for Windows-specific steps and limits.

## Validation

- confirm UI access on port `8443`
- confirm inform reachability on port `8080`
- confirm backups are writing under `../backups/`
- run through `deployment-checklist.md` after first boot
