#!/bin/sh

# UniFi Controller Backup Script
# Backs up UniFi data with rotation and optional cloud sync

set -e

BACKUP_DIR="/backups"
CONFIG_DIR="/config"
BACKUP_RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-30}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="${BACKUP_DIR}/unifi-backup-${TIMESTAMP}.tar.gz"

# Create backup directory if needed
mkdir -p "${BACKUP_DIR}"

# Log function
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "${BACKUP_DIR}/backup.log"
}

log "Starting UniFi backup..."

# Wait for UniFi config directory to be initialized (with timeout)
WAIT_TIMEOUT=300  # 5 minutes
WAIT_ELAPSED=0
while [ ! -f "${CONFIG_DIR}/data/system.properties" ] && [ ${WAIT_ELAPSED} -lt ${WAIT_TIMEOUT} ]; do
    log "Waiting for UniFi to initialize (${WAIT_ELAPSED}s)..."
    sleep 10
    WAIT_ELAPSED=$((WAIT_ELAPSED + 10))
done

# Verify UniFi is running
if [ ! -f "${CONFIG_DIR}/data/system.properties" ]; then
    log "ERROR: UniFi config directory not found at ${CONFIG_DIR}/data/system.properties after ${WAIT_TIMEOUT}s timeout"
    exit 1
fi

log "Backing up UniFi data to ${BACKUP_FILE}..."
tar -czf "${BACKUP_FILE}" -C "${CONFIG_DIR}" . 2>/dev/null || {
    log "ERROR: Backup failed"
    exit 1
}

BACKUP_SIZE=$(du -sh "${BACKUP_FILE}" | cut -f1)
log "Backup completed successfully. Size: ${BACKUP_SIZE}"

# Cleanup old backups (keep last 30 days)
log "Cleaning up backups older than ${BACKUP_RETENTION_DAYS} days..."
DELETED_COUNT=$(find "${BACKUP_DIR}" -name "unifi-backup-*.tar.gz" -type f -mtime +${BACKUP_RETENTION_DAYS} | wc -l)
find "${BACKUP_DIR}" -name "unifi-backup-*.tar.gz" -type f -mtime +${BACKUP_RETENTION_DAYS} -delete
log "Deleted ${DELETED_COUNT} old backup files"

# Optional: Sync to S3 (requires AWS CLI and credentials)
if command -v aws &> /dev/null; then
    if [ -n "${AWS_S3_BUCKET}" ]; then
        log "Syncing backups to S3: ${AWS_S3_BUCKET}..."
        aws s3 sync "${BACKUP_DIR}" "s3://${AWS_S3_BUCKET}/unifi-backups/" \
            --exclude "*" \
            --include "unifi-backup-*.tar.gz" \
            --region "${AWS_REGION:-us-east-1}" \
            --delete 2>/dev/null && \
            log "S3 sync completed" || \
            log "WARNING: S3 sync failed"
    fi
fi

# Optional: Sync to B2 (requires B2 CLI and credentials)
if command -v b2 &> /dev/null; then
    if [ -n "${B2_BUCKET}" ]; then
        log "Syncing backups to Backblaze B2: ${B2_BUCKET}..."
        b2 sync --keepDays 30 "${BACKUP_DIR}" "b2://${B2_BUCKET}/unifi-backups/" \
            2>/dev/null && \
            log "B2 sync completed" || \
            log "WARNING: B2 sync failed"
    fi
fi

log "Backup process finished"
