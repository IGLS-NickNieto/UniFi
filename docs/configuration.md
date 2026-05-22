# Configuration

Docker Compose automatically reads values from `.env` in the project root.

## Core Settings

```dotenv
TZ=UTC
PUID=1000
PGID=1000
MEM_LIMIT=1024
MEM_STARTUP=1024
CONTROLLER_HOST=
WATCHTOWER_SCHEDULE=0 0 2 * * *
WATCHTOWER_CLEANUP=true
```

- `TZ`: timezone used by the controller and backup container.
- `PUID` and `PGID`: file ownership values used by the LinuxServer containers.
- `MEM_LIMIT` and `MEM_STARTUP`: Java memory settings for the UniFi controller, in MB.
- `CONTROLLER_HOST`: optional manual override for the LAN IP or hostname APs should use for adoption. Leave it unset to auto-detect the Windows host LAN IPv4 that the host-networked controller should advertise.
- `WATCHTOWER_SCHEDULE`: Watchtower cron schedule.
- `WATCHTOWER_CLEANUP`: set to `true` to remove old images after updates.

## Networking Mode

The root `docker-compose.yml` runs `unifi-controller` with `network_mode: host` so AP discovery traffic reaches the controller as a host-level service instead of relying on bridged port publishing.

On Docker Desktop for Windows, enable `Settings` -> `Resources` -> `Network` -> `Enable host networking` before starting the stack.

## Optional Cloud Backup Settings

These values are only needed if you want the backup container to sync backup files to cloud storage.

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
