# Operations

Use `manage.sh` from the repo root on Windows/Linux, or from `/opt/unifi` inside the Debian or Ubuntu VM after running the Hyper-V bootstrap script.

## Core Commands

```bash
./manage.sh start
./manage.sh stop
./manage.sh status
./manage.sh health
./manage.sh logs
./manage.sh logs unifi-backup
```

## Backups

```bash
./manage.sh backup-now
./manage.sh backups
./manage.sh restore latest
./manage.sh restore ./backups/unifi-backup-YYYYMMDD_HHMMSS.tar.gz
```

- Backups are stored in `./backups/`.
- `restore latest` selects the newest timestamped backup file on the host.
- Restore overwrites the current UniFi configuration, so take a fresh backup first if you want a rollback point.

## Updates And Cleanup

```bash
./manage.sh update
./manage.sh cleanup
```

- `update` pulls newer images and restarts the stack.
- `cleanup` prunes unused Docker resources and removes local backups older than `BACKUP_RETENTION_DAYS`.
- Watchtower also watches the controller image using the schedule defined in `.env`.

## Hyper-V Linux VM Workflow

After `sudo bash hyperv/setup-debian-unifi.sh` or `sudo bash hyperv/setup-ubuntu-unifi.sh`, the runtime lives in `/opt/unifi`:

```bash
cd /opt/unifi
sudo ./manage.sh status
sudo systemctl status unifi-stack
sudo systemctl status unifi-backup.timer
```

Startup survives reboot through `unifi-stack.service`, and the daily backup timer calls the same checked-in backup script that the Compose stack uses everywhere else.

## Startup And Access

Start the stack and wait 60-90 seconds:

```bash
./manage.sh start
```

Then open:

- the controller URL printed by the script
- `https://localhost:8443` only as a browser fallback on the same machine
- `http://<controller-host>:8080/inform` for AP inform traffic

## Troubleshooting

If the controller does not come up cleanly:

```bash
docker compose ps
./manage.sh health
./manage.sh logs
./manage.sh logs unifi-backup
docker compose config
```

Common checks:

- Confirm Docker is running.
- Confirm ports `3478/udp`, `10001/udp`, `8080/tcp`, `8443/tcp`, `1900/udp`, and `6789/tcp` are available on the deployment host.
- Confirm your `.env` values match the deployment you expect.
- If AP adoption should use a specific LAN IP or hostname, set `CONTROLLER_HOST` in `.env`.
- Confirm at least one successful backup exists before testing restore.

## Firewall And LAN Checks

- Hyper-V Debian or Ubuntu VM: verify `ufw`, upstream firewall rules, and VLAN policy allow the published UniFi ports to the VM.
- Windows alternate workflow: verify Windows Firewall and any upstream network policy allow the same ports to the Windows host.
- Use a LAN-reachable hostname or IP for the controller, not `localhost`, when you want APs or other devices on the network to adopt and reconnect reliably.

Quick verification:

```bash
docker compose ps
./manage.sh health
```

Then test the LAN path from another machine:

```powershell
Test-NetConnection -ComputerName <controller-host> -Port 8443
Test-NetConnection -ComputerName <controller-host> -Port 8080
```

## AP Adoption

- In UniFi, enable `Override Inform Host` and set it to the LAN-reachable controller host shown by `manage.sh`.
- Keep device communication on `8080`; do not remap that port for adoption.
- If a current install was initialized through `https://localhost:8443`, sign in again through the LAN URL, update the Inform Host override, then forget and re-adopt or re-run `set-inform` on any APs still pinned to the old address.

## Adoption Troubleshooting

- Same VLAN but AP will not adopt often means the controller is advertising `localhost` instead of a LAN-reachable host.
- Manual recovery from an AP shell:

```text
set-inform http://<controller-host>:8080/inform
```

- After the AP reaches pending adoption, repeat the same `set-inform` command once more if the adoption does not complete on the first try.
