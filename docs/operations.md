# Operations

Use the batch files for the Windows-first workflow, or use `manage.sh` if you prefer the shell.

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
- `cleanup` prunes unused Docker resources and removes local backups older than 30 days.

## Startup And Access

```bash
./manage.sh start
```

Before you start the stack on Docker Desktop for Windows, enable `Settings` -> `Resources` -> `Network` -> `Enable host networking`.

Then wait 60-90 seconds and open:

- the controller URL printed by the script
- `https://localhost:8443` only as a browser fallback
- `http://localhost:8080` for the redirect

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

- Confirm Docker Desktop is running.
- Confirm Docker Desktop host networking is enabled.
- Confirm ports `3478/udp`, `10001/udp`, `8080`, `8443`, `1900/udp`, and `6789` are available on the Windows host.
- Confirm your `.env` values match the deployment you expect.
- If AP adoption should use a specific LAN IP or hostname, set `CONTROLLER_HOST` in `.env`.
- Confirm at least one successful backup exists before testing restore.

## Windows Network And Firewall Checks

- Docker Desktop host networking must be enabled before the controller can bind as a host-level Windows service.
- `https://localhost:8443` can work while LAN clients still fail if Windows Firewall or an upstream LAN firewall allows local loopback but blocks inbound traffic from other devices.
- Browser access and AP adoption checks usually depend on these Windows-host ports being reachable: `8443/tcp`, `8080/tcp`, `3478/udp`, `10001/udp`, `1900/udp`, and `6789/tcp`.
- Use a LAN-reachable hostname or IP for the controller, not `localhost`, when you want APs or other devices on the network to adopt and reconnect reliably.

Recommended verification flow on Windows:

```bash
docker compose ps
./manage.sh health
```

Then validate the controller host and LAN path:

```powershell
Test-NetConnection -ComputerName <controller-host> -Port 8443
Test-NetConnection -ComputerName <controller-host> -Port 8080
```

- If local access works but LAN tests fail, review inbound Windows Firewall rules for the ports above.
- If Windows looks correct and same-LAN devices still cannot connect, check upstream controls such as OPNsense or VLAN firewall rules before changing the Docker stack.

## AP Adoption

- The active controller runs with Docker host networking so AP traffic reaches the controller through the Windows host directly instead of through bridged port publishing.
- In UniFi, enable `Override Inform Host` and set it to the LAN-reachable controller host shown by `start.bat`, `status.bat`, or `./manage.sh start`.
- Keep device communication on `8080`; do not remap that port for adoption.
- If a current install was initialized through `https://localhost:8443`, sign in again through the LAN URL, update the Inform Host override, then forget and re-adopt or re-run `set-inform` on any APs still pinned to the old address.

## Adoption Troubleshooting

- Same VLAN but AP will not adopt often means the controller is advertising `localhost` instead of a LAN-reachable host.
- Manual recovery from an AP shell:

```text
set-inform http://<controller-host>:8080/inform
```

- After the AP reaches pending adoption, repeat the same `set-inform` command once more if the adoption does not complete on the first try.
- Factory reset the AP only as a last-resort recovery step after fixing the controller host and Inform Host override.
