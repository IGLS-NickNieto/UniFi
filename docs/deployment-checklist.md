# Deployment Checklist

## Hyper-V Host Baseline

- [ ] Windows Server host has Hyper-V enabled.
- [ ] VM uses Generation 2 firmware.
- [ ] Ubuntu Server LTS guest is installed.
- [ ] VM uses an external vSwitch or equivalent LAN-connected network.
- [ ] VM has a stable LAN IP or DHCP reservation.
- [ ] VM sizing is at least 2 vCPU, 4 GB RAM, and 40 GB disk.

## Hyper-V Ubuntu Deployment

- [ ] Repo is available inside the Ubuntu VM.
- [ ] Run `sudo bash hyperv/setup-ubuntu-unifi.sh`.
- [ ] Confirm `/opt/unifi` contains `docker-compose.yml`, `.env`, `manage.sh`, `data/`, `backups/`, and `scripts/`.
- [ ] Confirm service status with `sudo systemctl status unifi-stack`.
- [ ] Confirm the backup timer is enabled with `sudo systemctl status unifi-backup.timer`.
- [ ] Wait 60-90 seconds for the controller to boot.
- [ ] Open `https://<vm-lan-ip>:8443`.
- [ ] Accept the certificate warning and finish the UniFi setup wizard.
- [ ] In UniFi, enable `Override Inform Host` and set it to the VM's LAN IP or hostname.
- [ ] Confirm the published UniFi ports are allowed through `ufw` and any upstream network controls.

## Windows Alternate Workflow

- [ ] Docker Desktop is installed and running.
- [ ] Required ports are available on the Windows host: `3478/udp`, `10001/udp`, `8080/tcp`, `8443/tcp`, `1900/udp`, `6789/tcp`.
- [ ] `.env` reflects the desired timezone, memory, retention, update settings, and optional `CONTROLLER_HOST` override.
- [ ] Run `start.bat` or `./manage.sh start`.
- [ ] Open the printed controller URL, not just `localhost`.

## Adoption Remediation For Existing Installs

- [ ] If this controller was originally set up through `https://localhost:8443`, sign in through the LAN URL now.
- [ ] Update the Inform Host override to the LAN-reachable controller host.
- [ ] Forget and re-adopt or `set-inform` any APs still pinned to `localhost`.

## Backup Verification

- [ ] Create a manual backup with `backup.bat` or `./manage.sh backup-now`.
- [ ] Confirm a timestamped file exists in `backups/` or `/opt/unifi/backups/`.
- [ ] Review the backup log if needed.

## Restore Test

- [ ] Confirm at least one known-good backup exists.
- [ ] In a safe test window, run `backup.bat` restore or `./manage.sh restore latest`.
- [ ] Confirm the controller starts cleanly after restore.
- [ ] Confirm the restored configuration matches expectations.
