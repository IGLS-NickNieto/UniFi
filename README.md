# UniFi Docker Compose

Recommended deployment path:

`Windows Server or Windows Pro/Enterprise/Education host -> Hyper-V -> Debian 13 or Ubuntu Server LTS VM -> Docker Engine -> Docker Compose -> UniFi`

This repo keeps the checked-in Docker assets as the source of truth for all supported workflows:

- Primary: Hyper-V Debian 13 automated deployment staged into `/opt/unifi`
- Also supported: Hyper-V Ubuntu LTS manual guest bootstrap staged into `/opt/unifi`
- Secondary: Windows Docker Desktop workflow from the repo root

The stack publishes UniFi ports directly, uses bind-mounted `data/` and `backups/`, and includes daily backups plus Watchtower-based image update monitoring.

## Recommended Hyper-V Workflow

1. Prepare a Windows Server host or Windows 10/11 Pro, Enterprise, or Education host with Hyper-V enabled.
2. Prefer a DHCP reservation for the future controller VM IP.
3. Run the Hyper-V host automation:

```powershell
.\hyperv\New-HyperVDebianUniFi.ps1 `
  -VMName unifi-01 `
  -SwitchName LAN `
  -IsoPath C:\path\debian-13.5.0-amd64-netinst.iso `
  -DhcpReservedIp 192.168.1.50 `
  -SshPublicKeyPath $HOME\.ssh\id_ed25519.pub
```

4. At the Debian installer boot screen, paste the single boot line printed by the script.
5. Wait for Debian install, first-boot automation, and the controller health check to finish.
6. Open `https://<vm-lan-ip>:8443` and complete the UniFi setup wizard.
7. In UniFi, enable `Override Inform Host` and set it to the VM's LAN IP or hostname.

The Debian automation creates the VM, serves the generated preseed bundle from the Hyper-V host, provisions SSH key access, installs Docker from Docker's official Debian repository, stages the repo assets into `/opt/unifi`, enables boot startup, and configures the daily backup timer.

If you prefer a manual Linux guest path, Ubuntu 26.04 LTS and 24.04 LTS remain supported through `hyperv/setup-ubuntu-unifi.sh`.

## Windows Alternate Workflow

If you want to keep everything on a Windows workstation or non-server host, the repo root still works with Docker Desktop:

1. Start Docker Desktop.
2. Run `start.bat` or `menu.bat`.
3. Wait 60-90 seconds for the controller to finish booting.
4. Open the printed controller URL or `https://localhost:8443` as a browser-only fallback.

Windows remains supported, but the Hyper-V Linux VM pattern is the recommended long-term standard.

On Windows Pro and other client editions, use an External Hyper-V vSwitch for this deployment. The Hyper-V `Default Switch` is NAT-based and is not suitable for a LAN-reachable UniFi controller VM.

## Runtime Layout

The shared Compose layout uses:

```text
./docker-compose.yml
./.env
./data/
./backups/
./scripts/
```

Inside the Hyper-V Linux VM deployment, those same assets are staged under:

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

- [`hyperv/README.md`](hyperv/README.md) for the recommended Hyper-V Debian automated deployment and Ubuntu manual guest bootstrap flow
- [`docs/windows.md`](docs/windows.md) for the alternate Windows Docker Desktop workflow
- [`docs/operations.md`](docs/operations.md) for CLI operations, backup/restore, and troubleshooting
- [`docs/configuration.md`](docs/configuration.md) for supported `.env` settings and storage layout
- [`docs/deployment-checklist.md`](docs/deployment-checklist.md) for deployment and restore verification

## CLI Examples

From the repo root on Windows/Linux, or from `/opt/unifi` inside the Debian or Ubuntu VM:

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
