# Hyper-V Ubuntu UniFi Deployment

This is the recommended deployment path for this repo:

`Windows Server host -> Hyper-V -> Ubuntu Server LTS VM -> Docker Compose -> UniFi`

## Recommended Host Baseline

This pattern is intended to stay stable across Windows Server 2012 R2 through 2022+ and future Hyper-V-capable Windows Server releases.

- Hyper-V enabled on the Windows Server host
- Ubuntu Server 26.04 LTS preferred
- Ubuntu Server 24.04 LTS also supported
- Generation 2 VM
- 2 vCPU minimum
- 4 GB RAM minimum
- 40 GB disk minimum
- External vSwitch or equivalent LAN-connected network
- Static DHCP reservation or another stable LAN IP strongly preferred

## Why This Is The Recommended Standard

- Keeps Windows Server focused on virtualization only
- Avoids Windows container compatibility constraints
- Uses the largest container ecosystem: Linux containers
- Simplifies backup, migration, and troubleshooting
- Maps cleanly to future moves to Proxmox, VMware, cloud, or bare-metal Linux

## Ubuntu VM Deployment

Clone or copy this repo into the Ubuntu VM, then run:

```bash
sudo bash hyperv/setup-ubuntu-unifi.sh
```

If you explicitly want non-root Docker access for the invoking account:

```bash
sudo bash hyperv/setup-ubuntu-unifi.sh --allow-docker-group
```

The script:

- verifies Ubuntu 24.04 or 26.04, `sudo`, and internet access
- installs Docker Engine from Docker's official Ubuntu repository
- installs the Docker Compose plugin and required host utilities
- creates `/opt/unifi/{data,backups,scripts}`
- seeds `/opt/unifi/.env` from the repo defaults on first install
- stages the checked-in `docker-compose.yml`, `manage.sh`, and `scripts/` into `/opt/unifi`
- validates the staged Compose config
- installs `unifi-stack.service` and `unifi-backup.timer`
- starts the stack and waits for controller health

## Runtime Layout

After setup, the VM uses:

- `/opt/unifi/docker-compose.yml`
- `/opt/unifi/.env`
- `/opt/unifi/manage.sh`
- `/opt/unifi/data`
- `/opt/unifi/backups`
- `/opt/unifi/scripts`

The checked-in repo assets are the source of truth. Re-running the setup script refreshes the staged Compose, `manage.sh`, and `scripts/` files while preserving operator edits in `/opt/unifi/.env`.

## Firewall And Ports

The setup script configures `ufw` for:

- `22/tcp`
- `3478/udp`
- `10001/udp`
- `8080/tcp`
- `8443/tcp`
- `1900/udp`
- `6789/tcp`

If your network uses VLANs, upstream firewalls, or ACLs, allow the same ports to the VM there as well.

## Operations

Main service checks:

```bash
sudo systemctl status unifi-stack
sudo systemctl status unifi-backup.timer
```

Runtime commands:

```bash
cd /opt/unifi
sudo ./manage.sh status
sudo ./manage.sh backup-now
sudo ./manage.sh restore latest
sudo ./manage.sh update
```

## Notes

- Reverse proxy integration is intentionally out of scope here. The stack publishes UniFi ports directly.
- Watchtower remains part of the staged Compose stack, so image monitoring behavior matches the checked-in repo config.
- If you use `--allow-docker-group`, log out and back in before running Docker commands without `sudo`.
