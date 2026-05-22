# Windows Workflow

This project is optimized for running from File Explorer with the included batch files.

## Start Here

- Enable Docker Desktop host networking first: `Settings` -> `Resources` -> `Network` -> `Enable host networking`.
- `menu.bat` opens the main menu for the full workflow.
- `start.bat` starts the stack directly.
- `status.bat` shows service health, ports, and backup summary.

## Batch Scripts

- `menu.bat`: central launcher for start, stop, status, logs, backup, maintenance, and docs.
- `start.bat`: starts UniFi and waits for the controller container to come up.
- `stop.bat`: stops the running UniFi services.
- `status.bat`: checks service health, Docker resource information, and recent backups.
- `logs.bat`: follows controller, backup, Watchtower, or combined logs.
- `backup.bat`: create a backup, list backups, restore the latest backup, restore a specific backup, or clean old backups.
- `maintenance.bat`: dry-run pull checks, image pulls, cleanup, and disk usage review.
- `HELP.bat`: quick help and doc index.

## Typical Flow

1. Open `menu.bat` or run `start.bat`.
2. Wait 60-90 seconds.
3. Open the printed controller URL, or use `https://localhost:8443` only as a browser fallback.
4. Use `status.bat` if the controller is still warming up.
5. In UniFi, enable `Override Inform Host` and set it to the LAN-reachable controller host.
6. Use `backup.bat` after initial setup to create and verify a backup.

## Notes

- The first browser visit will show a certificate warning. That is expected.
- The root controller service uses Docker host networking so AP discovery sees the controller on the Windows host network directly.
- AP adoption needs the controller to advertise a LAN-reachable host, not `localhost`.
- If the wrong LAN IP is detected, set `CONTROLLER_HOST` in `.env` and rerun the scripts.
- `backup.bat` and `maintenance.bat` require Docker Desktop to be running.
- The batch workflow is the primary path; `manage.sh` remains available if you want CLI control.
