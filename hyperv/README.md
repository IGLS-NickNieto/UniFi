# Hyper-V Linux VM UniFi Deployment

This is the recommended deployment path for this repo:

`Windows Server or Windows Pro/Enterprise/Education host -> Hyper-V -> Debian 13 or Ubuntu Server LTS VM -> Docker Compose -> UniFi`

## Recommended Host Baseline

This pattern is intended to stay stable across current Hyper-V-capable Windows Server releases and supported Windows client editions that include Hyper-V.

- Hyper-V enabled on the Windows host
- Supported host editions: Windows Server, Windows 10 Pro/Enterprise/Education, Windows 11 Pro/Enterprise/Education
- Debian 13.5 `amd64` netinst preferred for the automated host-driven flow
- Debian 13.x DVD-1 also supported if you already have it locally
- Ubuntu Server 26.04 LTS supported for the manual guest bootstrap flow
- Ubuntu Server 24.04 LTS also supported for the manual guest bootstrap flow
- Generation 2 VM
- 2 vCPU minimum
- 4 GB RAM minimum
- 40 GB disk minimum
- External vSwitch or equivalent LAN-connected network
- DHCP reservation or another stable LAN IP strongly preferred

## Why This Is The Recommended Standard

- Keeps the Windows host focused on virtualization only
- Avoids Windows container compatibility constraints
- Uses the largest container ecosystem: Linux containers
- Simplifies backup, migration, and troubleshooting
- Maps cleanly to future moves to Proxmox, VMware, cloud, or bare-metal Linux

## Debian 13 Automated Hyper-V Deployment

Run the host-side provisioning workflow from an elevated PowerShell session on the Hyper-V host:

```powershell
.\hyperv\New-HyperVDebianUniFi.ps1 `
  -VMName unifi-01 `
  -SwitchName LAN `
  -IsoPath C:\path\debian-13.5.0-amd64-netinst.iso `
  -DhcpReservedIp 192.168.1.50 `
  -SshPublicKeyPath $HOME\.ssh\id_ed25519.pub
```

The script:

- verifies elevation, Hyper-V cmdlets, the vSwitch, the ISO path, and the SSH public key path
- verifies the host is Windows Server or a supported Windows client edition with Hyper-V available
- generates a per-VM Debian preseed bundle in a temporary host workspace
- starts a lightweight HTTP server on the Hyper-V host for the generated provisioning files
- creates a Generation 2 VM with 2 vCPU, 4 GB startup RAM, and a 60 GB VHDX by default
- enables Secure Boot with the `MicrosoftUEFICertificateAuthority` template
- prints the one-time Debian installer boot line you must paste at the installer screen
- flips the next boot device back to the VM disk after the initial install boot

For Windows Pro and other client Hyper-V hosts:

- use an External vSwitch, not the Hyper-V `Default Switch`
- run the PowerShell host script from an elevated session
- keep the host awake until Debian install and first-boot automation complete

At the Debian installer boot menu, paste the exact boot line printed by the script:

```text
auto=true priority=critical url=http://<hyperv-host-ip>:8085/preseed.cfg
```

After that single manual installer step, the flow stays automated:

- Debian installs a minimal `standard` + `ssh-server` guest over DHCP
- the guest enables SSH key access for `unifiadmin`
- the first-boot systemd unit clones this repo from GitHub
- `hyperv/setup-debian-unifi.sh` stages `/opt/unifi`, installs Docker, configures `ufw`, and starts the UniFi stack

If Debian does not boot with Secure Boot enabled, disable Secure Boot for that VM and retry. Microsoft currently documents Debian 12, 11, and 10 in their Hyper-V support matrix, so Debian 13 should be treated as viable but slightly more self-supported.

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

## Debian Bootstrap Script

The Debian guest automation eventually runs:

```bash
sudo bash hyperv/setup-debian-unifi.sh --owner-user unifiadmin
```

Optional flags:

- `--controller-host <ip-or-hostname>` to seed `CONTROLLER_HOST` into `/opt/unifi/.env`
- `--allow-docker-group` if you explicitly want non-root Docker access for the owner user

## Runtime Layout

After setup, the VM uses:

- `/opt/unifi/docker-compose.yml`
- `/opt/unifi/.env`
- `/opt/unifi/manage.sh`
- `/opt/unifi/data`
- `/opt/unifi/backups`
- `/opt/unifi/scripts`

The checked-in repo assets are the source of truth. Re-running either Linux guest setup script refreshes the staged Compose, `manage.sh`, and `scripts/` files while preserving operator edits in `/opt/unifi/.env`.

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
- The Debian host automation leaves the temporary provisioning server running until you stop it. The script prints the `Stop-Process` and `Remove-NetFirewallRule` cleanup commands.
- DHCP reservation is the recommended stable-address strategy for Debian on Hyper-V here. This workflow does not rely on Hyper-V static IP injection.
- The host automation now rejects non-External switches so the controller VM does not end up behind the client Hyper-V NAT-only `Default Switch`.
- If you use `--allow-docker-group`, log out and back in before running Docker commands without `sudo`.
