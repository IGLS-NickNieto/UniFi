# UniFi Docker Compose

Windows-first Docker Compose setup for a self-hosted UniFi Network Controller with daily backups, optional cloud sync, and simple helper scripts.

The active controller service uses Docker host networking so UniFi AP discovery and adoption can reach it as a host-level service instead of through bridged port publishing.

## Quick Start

1. Start Docker Desktop.
2. In Docker Desktop, enable `Settings` -> `Resources` -> `Network` -> `Enable host networking`.
3. Double-click `menu.bat` for the main menu, or run `start.bat` for a direct start.
4. Wait 60-90 seconds for the controller to finish booting.
5. Open the controller URL printed by the scripts, or use `https://localhost:8443` as a browser-only fallback.
6. Accept the self-signed certificate warning, complete the UniFi setup wizard, then enable `Override Inform Host` and set it to the LAN-reachable controller host.

## What This Project Includes

- `docker-compose.yml` for the controller, backup service, and Watchtower.
- Windows batch helpers for start, stop, status, logs, backup, and maintenance.
- `manage.sh` for CLI-driven management from PowerShell, Git Bash, WSL, or Linux.
- Local backups in `backups/`, with `restore latest` resolving to the newest real backup file.

## Documentation

- [`docs/windows.md`](docs/windows.md) for the Windows menu and batch script workflow.
- [`docs/operations.md`](docs/operations.md) for CLI commands, backup/restore, and troubleshooting.
- [`docs/configuration.md`](docs/configuration.md) for supported `.env` settings.
- [`docs/deployment-checklist.md`](docs/deployment-checklist.md) for deployment and restore verification.

Archived legacy docs are preserved in `docs/archive/pre-streamline/`.
The May 21, 2026 troubleshooting and report bundle is archived in `docs/archive/2026-05-21-root-troubleshooting/`; see that folder's `00_MANIFEST.md` for context and file inventory.

## CLI Fallback

If you prefer the shell workflow:

```bash
./manage.sh start
./manage.sh status
./manage.sh backup-now
./manage.sh restore latest
```

## Access

- Primary controller URL: `https://<controller-host>:8443`
- Inform endpoint: `http://<controller-host>:8080/inform`
- Browser-only fallback: `https://localhost:8443`
- HTTP redirect: `http://localhost:8080`

The certificate warning on first access is expected for a local self-signed install. Set `CONTROLLER_HOST` in `.env` if the auto-detected LAN address is not the right one for your APs.
