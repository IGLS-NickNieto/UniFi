# Deployment Checklist

## Before First Start

- [ ] Docker Desktop is installed and running.
- [ ] Required ports are available: `3478/udp`, `10001/udp`, `8080`, `8443`, `1900/udp`, `6789`.
- [ ] `.env` reflects the desired timezone, memory, update settings, and optional `CONTROLLER_HOST` override.

## Initial Deployment

- [ ] Run `start.bat` or `./manage.sh start`.
- [ ] Wait 60-90 seconds for the controller to boot.
- [ ] Confirm service status with `status.bat` or `./manage.sh health`.
- [ ] Open the printed controller URL, not just `localhost`.
- [ ] Accept the certificate warning and finish the UniFi setup wizard.
- [ ] In UniFi, enable `Override Inform Host` and set it to the LAN-reachable controller host.
- [ ] Confirm AP communication still uses `8080`.

## Adoption Remediation For Existing Installs

- [ ] If this controller was originally set up through `https://localhost:8443`, sign in through the LAN URL now.
- [ ] Update the Inform Host override to the LAN-reachable controller host.
- [ ] Forget and re-adopt or `set-inform` any APs still pinned to `localhost`.

## Backup Verification

- [ ] Create a manual backup with `backup.bat` or `./manage.sh backup-now`.
- [ ] Confirm a timestamped file exists in `backups/`.
- [ ] Review the backup log if needed.

## Restore Test

- [ ] Confirm at least one known-good backup exists.
- [ ] In a safe test window, run `backup.bat` restore or `./manage.sh restore latest`.
- [ ] Confirm the controller starts cleanly after restore.
- [ ] Confirm the restored configuration matches expectations.
