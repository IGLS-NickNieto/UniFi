#!/bin/bash

# UniFi Docker Compose Management Script
# Usage: ./manage.sh [command]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUPS_DIR="${SCRIPT_DIR}/backups"
SCRIPTS_DIR="${SCRIPT_DIR}/scripts"
ENV_FILE="${SCRIPT_DIR}/.env"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[OK]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

read_env_value() {
    local key="$1"

    [ -f "${ENV_FILE}" ] || return 0

    awk -F= -v wanted_key="${key}" '
        $0 !~ /^[[:space:]]*#/ && $0 ~ "=" {
            current_key=$1
            sub(/^[[:space:]]+/, "", current_key)
            sub(/[[:space:]]+$/, "", current_key)
            if (current_key == wanted_key) {
                value=substr($0, index($0, "=") + 1)
                sub(/^[[:space:]]+/, "", value)
                sub(/[[:space:]]+$/, "", value)
                print value
                exit
            }
        }
    ' "${ENV_FILE}"
}

to_windows_path() {
    local path="$1"

    if command -v cygpath >/dev/null 2>&1; then
        cygpath -w "${path}"
    elif command -v wslpath >/dev/null 2>&1; then
        wslpath -w "${path}"
    else
        printf '%s\n' "${path}"
    fi
}

CONTROLLER_HOST_VALUE=""
CONTROLLER_HOST_WARNING=""

detect_primary_ipv4() {
    ip -4 route get 1.1.1.1 2>/dev/null | awk '
        {
            for (i = 1; i <= NF; i++) {
                if ($i == "src") {
                    print $(i + 1)
                    exit
                }
            }
        }
    '
}

is_windows_shell() {
    case "$(uname -s 2>/dev/null || echo unknown)" in
        CYGWIN*|MINGW*|MSYS*)
            return 0
            ;;
    esac

    if command -v powershell.exe >/dev/null 2>&1; then
        return 0
    fi

    return 1
}

resolve_controller_host() {
    local configured_host
    local detected_host
    local powershell_bin
    local helper_script
    local helper_script_path
    local env_file_path

    CONTROLLER_HOST_VALUE=""
    CONTROLLER_HOST_WARNING=""

    configured_host="$(read_env_value "CONTROLLER_HOST")"
    if [ -n "${configured_host}" ]; then
        CONTROLLER_HOST_VALUE="${configured_host}"
        return 0
    fi

    helper_script="${SCRIPTS_DIR}/detect-controller-host.ps1"
    if is_windows_shell; then
        if [ ! -f "${helper_script}" ]; then
            CONTROLLER_HOST_WARNING="Detection helper not found at ${helper_script}. Set CONTROLLER_HOST in .env."
            return 1
        fi

        if command -v powershell.exe >/dev/null 2>&1; then
            powershell_bin="powershell.exe"
        elif command -v powershell >/dev/null 2>&1; then
            powershell_bin="powershell"
        else
            CONTROLLER_HOST_WARNING="Unable to auto-detect the Windows LAN host here. Set CONTROLLER_HOST in .env."
            return 1
        fi

        helper_script_path="$(to_windows_path "${helper_script}")"
        env_file_path="$(to_windows_path "${ENV_FILE}")"
        CONTROLLER_HOST_VALUE="$("${powershell_bin}" -NoProfile -ExecutionPolicy Bypass -File "${helper_script_path}" -EnvFile "${env_file_path}" 2>/dev/null || true)"

        if [ -z "${CONTROLLER_HOST_VALUE}" ]; then
            CONTROLLER_HOST_WARNING="Unable to auto-detect the Windows LAN host here. Set CONTROLLER_HOST in .env."
            return 1
        fi

        return 0
    fi

    detected_host="$(detect_primary_ipv4)"
    if [ -n "${detected_host}" ]; then
        CONTROLLER_HOST_VALUE="${detected_host}"
        return 0
    fi

    CONTROLLER_HOST_WARNING="Unable to auto-detect the Linux VM LAN host here. Set CONTROLLER_HOST in .env."
    return 1
}

print_access_info() {
    if resolve_controller_host; then
        log_info "Controller URL: https://${CONTROLLER_HOST_VALUE}:8443"
        log_info "Inform URL: http://${CONTROLLER_HOST_VALUE}:8080/inform"
    else
        log_warn "${CONTROLLER_HOST_WARNING}"
        log_warn "AP adoption needs a LAN-reachable controller host. Set CONTROLLER_HOST in .env if auto-detection is wrong."
    fi

    log_info "Local browser-only fallback: https://localhost:8443"
}

latest_backup_file() {
    if [ ! -d "${BACKUPS_DIR}" ]; then
        return 1
    fi

    local latest
    latest=$(ls -1t "${BACKUPS_DIR}"/unifi-backup-*.tar.gz 2>/dev/null | head -n 1 || true)

    if [ -z "${latest}" ]; then
        return 1
    fi

    printf '%s\n' "${latest}"
}

resolve_backup_file() {
    local requested="${1:-latest}"

    if [ "${requested}" = "latest" ]; then
        latest_backup_file
        return
    fi

    if [ -f "${requested}" ]; then
        printf '%s\n' "${requested}"
        return
    fi

    if [ -f "${BACKUPS_DIR}/${requested}" ]; then
        printf '%s\n' "${BACKUPS_DIR}/${requested}"
        return
    fi

    return 1
}

# Start the stack
start() {
    log_info "Starting UniFi stack..."
    docker compose up -d
    log_success "UniFi stack started"
    print_access_info
    log_info "Enable Override Inform Host in UniFi and point it to the controller host above."
    log_info "The controller may still need 60-90 seconds to fully boot."
}

# Stop the stack
stop() {
    log_info "Stopping UniFi stack..."
    docker compose down
    log_success "UniFi stack stopped"
}

# View logs
logs() {
    SERVICE=${1:-unifi-controller}
    docker compose logs -f "$SERVICE"
}

# List backups
list_backups() {
    if [ ! -d "${BACKUPS_DIR}" ]; then
        log_warn "No backups directory found"
        return
    fi

    log_info "Available backups:"
    ls -lht "${BACKUPS_DIR}"/unifi-backup-*.tar.gz 2>/dev/null | \
        awk '{print "  " $9 " (" $5 ")"}' || \
        log_warn "No backups found"
}

# Backup now
backup_now() {
    log_info "Running backup immediately..."
    docker compose exec -T unifi-backup /scripts/backup.sh
    log_success "Backup completed"
}

# Restore from backup
restore_backup() {
    REQUESTED_BACKUP=${1:-latest}
    log_warn "This will overwrite all UniFi configuration"
    read -p "Continue? (yes/no): " confirm
    if [ "${confirm}" != "yes" ]; then
        log_info "Restore cancelled"
        return
    fi

    BACKUP_FILE=$(resolve_backup_file "${REQUESTED_BACKUP}") || {
        log_error "Backup file not found: ${REQUESTED_BACKUP}"
        return 1
    }

    log_info "Stopping services..."
    docker compose stop unifi-controller unifi-backup
    BACKUP_NAME=$(basename "${BACKUP_FILE}")
    RESTORE_SOURCE_DIR=$(cd "$(dirname "${BACKUP_FILE}")" && pwd)

    log_info "Restoring from ${BACKUP_FILE}..."
    docker compose run --rm -T --no-deps \
        -v "${RESTORE_SOURCE_DIR}:/backups:ro" \
        --entrypoint /bin/sh \
        unifi-controller \
        -c "rm -rf /config/* && tar -xzf \"/backups/${BACKUP_NAME}\" -C /config"

    log_info "Starting services..."
    docker compose up -d
    log_success "Restore completed. UniFi will be available in 60-90 seconds"
}

# Check stack status
status() {
    log_info "UniFi Stack Status:"
    docker compose ps

    echo
    print_access_info

    log_info "\nDisk Usage:"
    docker compose exec -T unifi-controller du -sh /config 2>/dev/null || echo "  (unable to determine)"

    log_info "\nMemory Usage:"
    docker stats --no-stream --format "table {{.Container}}\t{{.MemUsage}}" unifi-controller unifi-backup unifi-watchtower 2>/dev/null || echo "  (unable to determine)"
}

# Health check
health() {
    log_info "Running health checks..."

    if docker compose exec -T unifi-controller curl -sf http://localhost:8080/status > /dev/null 2>&1; then
        log_success "UniFi Controller: Healthy"
    else
        log_error "UniFi Controller: Unhealthy"
    fi

    if docker compose ps unifi-backup | grep -q "Up"; then
        log_success "Backup Service: Running"
    else
        log_warn "Backup Service: Not Running"
    fi

    if docker compose ps unifi-watchtower | grep -q "Up"; then
        log_success "Watchtower: Running (auto-updates enabled)"
    else
        log_warn "Watchtower: Not Running"
    fi
}

# Update images
update() {
    log_info "Checking for updates..."
    docker compose pull
    log_info "Restarting services with latest images..."
    docker compose up -d
    log_success "Update completed"
}

# Clean up old images and backups
cleanup() {
    local retention_days

    log_info "Cleaning up Docker resources..."
    docker system prune -f
    log_success "Docker cleanup completed"

    retention_days="$(read_env_value "BACKUP_RETENTION_DAYS")"
    retention_days="${retention_days:-30}"

    log_info "Rotating old backups (keeping last ${retention_days} days)..."
    find "${BACKUPS_DIR}" -name "unifi-backup-*.tar.gz" -type f -mtime +"${retention_days}" -delete 2>/dev/null || true
    log_success "Backup rotation completed"
}

# Show help
show_help() {
    cat << EOF
${BLUE}UniFi Docker Compose Manager${NC}

${GREEN}Usage:${NC} ./manage.sh [command]

${GREEN}Commands:${NC}
  start              Start the UniFi stack
  stop               Stop the UniFi stack
  status             Show stack status and resource usage
  health             Run health checks
  logs [service]     View logs (default: unifi-controller)

  backup-now         Run backup immediately
  backups            List available backups
  restore [file]     Restore from backup (default: latest)

  update             Check and pull latest images
  cleanup            Clean up old Docker images and backups

  help               Show this help message

${GREEN}Examples:${NC}
  ./manage.sh start
  ./manage.sh logs unifi-controller
  ./manage.sh backup-now
  ./manage.sh restore /path/to/backup-file.tar.gz
  ./manage.sh restore latest
  ./manage.sh restore unifi-backup-20260518_020000.tar.gz

${GREEN}Controller Host:${NC}
  Set CONTROLLER_HOST in .env to override auto-detection when AP adoption
  should use a specific LAN IP or hostname.
EOF
}

# Main command handler
case "${1:-help}" in
    start)
        start
        ;;
    stop)
        stop
        ;;
    status)
        status
        ;;
    health)
        health
        ;;
    logs)
        logs "$2"
        ;;
    backup-now)
        backup_now
        ;;
    backups)
        list_backups
        ;;
    restore)
        restore_backup "$2"
        ;;
    update)
        update
        ;;
    cleanup)
        cleanup
        ;;
    help)
        show_help
        ;;
    *)
        log_error "Unknown command: $1"
        show_help
        exit 1
        ;;
esac
