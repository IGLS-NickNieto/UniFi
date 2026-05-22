# Windows Workflow

This repo still supports running the stack from the repo root with Docker Desktop on Windows. This is the alternate workflow, not the recommended long-term server pattern.

## Start Here

- Start Docker Desktop.
- Run `menu.bat` for the guided workflow, or `start.bat` to start the stack directly.
- Wait 60-90 seconds for the controller to finish booting.
- Use `status.bat` to review service health, ports, and backup status.

## Batch Scripts

- `menu.bat`: central launcher for start, stop, status, logs, backup, maintenance, and docs.
- `start.bat`: starts UniFi and waits for the controller container to come up.
- `stop.bat`: stops the running UniFi services.
- `status.bat`: checks service health, Docker resource information, and recent backups.
- `logs.bat`: follows controller, backup, Watchtower, or combined logs.
- `backup.bat`: create a backup, list backups, restore the latest backup, restore a specific backup, or clean old backups using `BACKUP_RETENTION_DAYS`.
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
- AP adoption needs the controller to advertise a LAN-reachable host, not `localhost`.
- If the wrong LAN IP is detected, set `CONTROLLER_HOST` in `.env` and rerun the scripts.
- `backup.bat` and `maintenance.bat` require Docker Desktop to be running.
- The Hyper-V Debian or Ubuntu VM pattern in [`hyperv/README.md`](../hyperv/README.md) is the recommended VM-based deployment model on Windows Server and supported Windows Pro/Enterprise/Education hosts.
