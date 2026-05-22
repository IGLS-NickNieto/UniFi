# Configuration

Docker Compose reads values from `.env` in the working directory. The same settings apply when you run from the repo root or from `/opt/unifi` inside the Debian or Ubuntu VM.

## Core Settings

```dotenv
TZ=UTC
PUID=1000
PGID=1000
MEM_LIMIT=1024
MEM_STARTUP=1024
BACKUP_RETENTION_DAYS=30
CONTROLLER_HOST=
WATCHTOWER_SCHEDULE=0 0 2 * * *
WATCHTOWER_CLEANUP=true
```

- `TZ`: timezone used by the controller and backup container.
- `PUID` and `PGID`: file ownership used by the LinuxServer containers.
- `MEM_LIMIT` and `MEM_STARTUP`: Java memory settings for the UniFi controller, in MB.
- `BACKUP_RETENTION_DAYS`: local backup retention window used by the backup container and cleanup helpers.
- `CONTROLLER_HOST`: optional manual override for the LAN IP or hostname APs should use for adoption. Leave it unset to use platform-specific detection.
- `WATCHTOWER_SCHEDULE`: Watchtower cron schedule.
- `WATCHTOWER_CLEANUP`: set to `true` to remove old images after updates.

## Storage Layout

The shared `docker-compose.yml` uses bind mounts relative to the working directory:

```text
./data     -> /config
./backups  -> /backups
./scripts  -> /scripts
```

Recommended runtime layout:

- Hyper-V Debian or Ubuntu VM: `/opt/unifi/{docker-compose.yml,.env,manage.sh,data,backups,scripts}`
- Windows alternate workflow: repo root working copy

Backups remain local-only unless you configure optional cloud sync values.

## Networking

This stack publishes UniFi ports directly from the controller container:

- `3478/udp`
- `10001/udp`
- `8080/tcp`
- `8443/tcp`
- `1900/udp`
- `6789/tcp`

For Hyper-V deployments, allow those ports on the Debian or Ubuntu VM firewall and any upstream network controls. For Windows deployments, allow them through Windows Firewall or upstream LAN controls as needed.

Reverse proxy integration is out of scope for this repo right now. The stack expects direct access to the UniFi ports above.

## Optional Cloud Backup Settings

### AWS S3

```dotenv
# AWS_S3_BUCKET=my-unifi-backups
# AWS_REGION=us-east-1
# AWS_ACCESS_KEY_ID=your-access-key
# AWS_SECRET_ACCESS_KEY=your-secret-key
```

### Backblaze B2

```dotenv
# B2_BUCKET=unifi-backups
# B2_KEY_ID=your-key-id
# B2_APPLICATION_KEY=your-app-key
```

If these values stay commented out, backups remain local-only in `./backups/`.
