# UniFi Docker Compose

Recommended deployment path:

`Windows Server host -> Hyper-V -> Ubuntu Server LTS VM -> Docker Engine -> Docker Compose -> UniFi`

This repo keeps the checked-in Docker assets as the source of truth for both supported workflows:

- Primary: Hyper-V Ubuntu VM deployment staged into `/opt/unifi`
- Secondary: Windows Docker Desktop workflow from the repo root

The stack publishes UniFi ports directly, uses bind-mounted `data/` and `backups/`, and includes daily backups plus Watchtower-based image update monitoring.

## Recommended Hyper-V Workflow

1. Prepare a Windows Server host with Hyper-V enabled.
2. Create an Ubuntu Server LTS VM with a stable LAN address.
3. Clone or copy this repo into the VM.
4. Run:

```bash
sudo bash hyperv/setup-ubuntu-unifi.sh
```

5. Wait for the controller to finish booting.
6. Open `https://<vm-lan-ip>:8443` and complete the UniFi setup wizard.
7. In UniFi, enable `Override Inform Host` and set it to the VM's LAN IP or hostname.

The setup script installs Docker from Docker's official Ubuntu repository, stages the repo assets into `/opt/unifi`, enables boot startup, and configures the daily backup timer.

## Windows Alternate Workflow

If you want to keep everything on a Windows workstation or non-server host, the repo root still works with Docker Desktop:

1. Start Docker Desktop.
2. Run `start.bat` or `menu.bat`.
3. Wait 60-90 seconds for the controller to finish booting.
4. Open the printed controller URL or `https://localhost:8443` as a browser-only fallback.

Windows remains supported, but the Hyper-V Ubuntu VM pattern is the recommended long-term standard.

## Runtime Layout

The shared Compose layout uses:

```text
./docker-compose.yml
./.env
./data/
./backups/
./scripts/
```

Inside the Hyper-V VM deployment, those same assets are staged under:

```text
/opt/unifi/
├── docker-compose.yml
├── .env
├── manage.sh
├── data/
├── backups/
└── scripts/
```

## Documentation

- [`hyperv/README.md`](hyperv/README.md) for the recommended Hyper-V host and Ubuntu VM deployment flow
- [`docs/windows.md`](docs/windows.md) for the alternate Windows Docker Desktop workflow
- [`docs/operations.md`](docs/operations.md) for CLI operations, backup/restore, and troubleshooting
- [`docs/configuration.md`](docs/configuration.md) for supported `.env` settings and storage layout
- [`docs/deployment-checklist.md`](docs/deployment-checklist.md) for deployment and restore verification

## CLI Examples

From the repo root on Windows/Linux, or from `/opt/unifi` inside the Ubuntu VM:

```bash
./manage.sh start
./manage.sh status
./manage.sh backup-now
./manage.sh restore latest
```

## Access And Ports

- Controller UI/API: `https://<controller-host>:8443`
- Inform endpoint: `http://<controller-host>:8080/inform`
- Browser-only fallback on the local machine: `https://localhost:8443`
- Published ports: `3478/udp`, `10001/udp`, `8080/tcp`, `8443/tcp`, `1900/udp`, `6789/tcp`

The certificate warning on first access is expected for a local self-signed deployment.
