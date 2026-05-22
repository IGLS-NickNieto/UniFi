#!/usr/bin/env bash

#
# Bootstrap the repo's checked-in UniFi Docker Compose stack inside a
# Debian Hyper-V guest and stage it under /opt/unifi.
#

set -euo pipefail
umask 0027

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

APP_DIR="/opt/unifi"
DATA_DIR="${APP_DIR}/data"
BACKUPS_DIR="${APP_DIR}/backups"
SCRIPTS_DIR="${APP_DIR}/scripts"
ENV_FILE="${APP_DIR}/.env"
COMPOSE_FILE="${APP_DIR}/docker-compose.yml"
MANAGE_SCRIPT="${APP_DIR}/manage.sh"

SOURCE_COMPOSE_FILE="${REPO_ROOT}/docker-compose.yml"
SOURCE_ENV_FILE="${REPO_ROOT}/.env"
SOURCE_MANAGE_SCRIPT="${REPO_ROOT}/manage.sh"
SOURCE_SCRIPTS_DIR="${REPO_ROOT}/scripts"

DOCKER_KEYRING="/etc/apt/keyrings/docker.asc"
DOCKER_SOURCE_FILE="/etc/apt/sources.list.d/docker.sources"

STACK_UNIT="/etc/systemd/system/unifi-stack.service"
BACKUP_SERVICE_UNIT="/etc/systemd/system/unifi-backup.service"
BACKUP_TIMER_UNIT="/etc/systemd/system/unifi-backup.timer"
LEGACY_BIND_IP_REFRESH_SERVICE_UNIT="/etc/systemd/system/unifi-bind-ip-refresh.service"
LEGACY_BIND_IP_REFRESH_TIMER_UNIT="/etc/systemd/system/unifi-bind-ip-refresh.timer"

SUPPORTED_DEBIAN_MAJOR="13"
ENV_CREATED=0
ALLOW_DOCKER_GROUP=0
OWNER_USER_OVERRIDE=""
CONTROLLER_HOST_OVERRIDE=""

usage() {
    cat <<'EOF'
Usage: sudo bash hyperv/setup-debian-unifi.sh [options]

Options:
  --owner-user <name>      Explicitly set the Linux account that should own the
                           staged runtime data. Required for first-boot
                           automation when no sudo-invoking user is present.
  --controller-host <val>  Seed CONTROLLER_HOST in /opt/unifi/.env.
  --allow-docker-group     Add the owner user to the docker group. This is
                           optional and effectively grants root-equivalent
                           access on the host through Docker.
  -h, --help               Show this help text.
EOF
}

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

fail() {
    log "ERROR: $*"
    exit 1
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --owner-user)
                [[ $# -ge 2 ]] || fail "--owner-user requires a value."
                OWNER_USER_OVERRIDE="$2"
                shift
                ;;
            --controller-host)
                [[ $# -ge 2 ]] || fail "--controller-host requires a value."
                CONTROLLER_HOST_OVERRIDE="$2"
                shift
                ;;
            --allow-docker-group)
                ALLOW_DOCKER_GROUP=1
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                fail "Unknown argument: $1"
                ;;
        esac
        shift
    done
}

require_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        fail "Run this script as root: sudo bash hyperv/setup-debian-unifi.sh"
    fi
}

resolve_owner_user() {
    if [[ -n "${OWNER_USER_OVERRIDE}" ]]; then
        id "${OWNER_USER_OVERRIDE}" >/dev/null 2>&1 || fail "Unable to resolve owner user: ${OWNER_USER_OVERRIDE}"
        printf '%s\n' "${OWNER_USER_OVERRIDE}"
        return 0
    fi

    if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
        id "${SUDO_USER}" >/dev/null 2>&1 || fail "Unable to resolve invoking user: ${SUDO_USER}"
        printf '%s\n' "${SUDO_USER}"
        return 0
    fi

    fail "Provide --owner-user when running non-interactively as root, or invoke via sudo from a non-root account."
}

verify_debian() {
    [[ -r /etc/os-release ]] || fail "/etc/os-release is missing."
    # shellcheck disable=SC1091
    . /etc/os-release

    [[ "${ID:-}" == "debian" ]] || fail "This setup only supports Debian."

    if [[ -z "${VERSION_ID:-}" || "${VERSION_ID%%.*}" != "${SUPPORTED_DEBIAN_MAJOR}" ]]; then
        fail "This setup supports Debian ${SUPPORTED_DEBIAN_MAJOR}. Found ${VERSION_ID:-unknown}."
    fi
}

verify_connectivity() {
    log "Checking internet access to Docker's Debian repository..."
    getent ahostsv4 download.docker.com >/dev/null 2>&1 || fail "Unable to resolve download.docker.com."
    timeout 10 bash -c 'cat < /dev/null > /dev/tcp/download.docker.com/443' 2>/dev/null || fail "Unable to reach Docker's Debian repository over HTTPS."
}

verify_source_assets() {
    [[ -f "${SOURCE_COMPOSE_FILE}" ]] || fail "Missing source compose file: ${SOURCE_COMPOSE_FILE}"
    [[ -f "${SOURCE_ENV_FILE}" ]] || fail "Missing source env file: ${SOURCE_ENV_FILE}"
    [[ -f "${SOURCE_MANAGE_SCRIPT}" ]] || fail "Missing source manage script: ${SOURCE_MANAGE_SCRIPT}"
    [[ -d "${SOURCE_SCRIPTS_DIR}" ]] || fail "Missing source scripts directory: ${SOURCE_SCRIPTS_DIR}"
}

detect_timezone() {
    local tz

    tz="$(timedatectl show --property=Timezone --value 2>/dev/null || true)"
    if [[ -z "${tz}" || "${tz}" == "n/a" ]]; then
        tz="$(cat /etc/timezone 2>/dev/null || true)"
    fi
    if [[ -z "${tz}" ]]; then
        tz="UTC"
    fi
    printf '%s\n' "${tz}"
}

normalize_text_file() {
    local file_path="$1"
    sed -i 's/\r$//' "${file_path}"
}

set_env_value() {
    local key="$1"
    local value="$2"
    local overwrite="${3:-0}"
    local tmp_file

    if [[ -f "${ENV_FILE}" ]] && grep -Eq "^${key}=" "${ENV_FILE}"; then
        if [[ "${overwrite}" -eq 0 ]]; then
            return 0
        fi
    fi

    tmp_file="$(mktemp)"
    if [[ -f "${ENV_FILE}" ]]; then
        awk -F= -v wanted_key="${key}" -v new_value="${value}" -v overwrite="${overwrite}" '
            BEGIN { updated = 0 }
            $0 ~ "^" wanted_key "=" {
                if (overwrite == 1) {
                    print wanted_key "=" new_value
                    updated = 1
                } else {
                    print
                    updated = 1
                }
                next
            }
            { print }
            END {
                if (updated == 0) {
                    print wanted_key "=" new_value
                }
            }
        ' "${ENV_FILE}" > "${tmp_file}"
    else
        printf '%s=%s\n' "${key}" "${value}" > "${tmp_file}"
    fi

    install -o root -g "${ENV_GROUP_ID}" -m 0640 "${tmp_file}" "${ENV_FILE}"
    rm -f "${tmp_file}"
}

install_docker_repo() {
    local arch codename

    log "Installing Docker prerequisites..."
    apt-get update
    apt-get install -y ca-certificates curl tar ufw gnupg

    log "Removing conflicting Docker packages if present..."
    for package in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
        apt-get remove -y "${package}" >/dev/null 2>&1 || true
    done

    arch="$(dpkg --print-architecture)"
    codename="$(. /etc/os-release && printf '%s' "${VERSION_CODENAME}")"

    install -d -m 0755 /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/debian/gpg -o "${DOCKER_KEYRING}"
    chmod 0644 "${DOCKER_KEYRING}"

    cat > "${DOCKER_SOURCE_FILE}" <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: ${codename}
Components: stable
Architectures: ${arch}
Signed-By: ${DOCKER_KEYRING}
EOF
    chmod 0644 "${DOCKER_SOURCE_FILE}"

    log "Installing Docker Engine and Compose plugin..."
    apt-get update
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    systemctl enable --now docker

    docker --version >/dev/null
    docker compose version >/dev/null
}

configure_docker_access() {
    local user_name="$1"

    if [[ "${ALLOW_DOCKER_GROUP}" -eq 0 ]]; then
        log "Leaving Docker access root-only by default. Use sudo for Docker commands."
        return
    fi

    log "Opt-in requested: adding ${user_name} to the docker group."
    log "WARNING: Membership in the docker group is effectively root-equivalent on the host."
    usermod -aG docker "${user_name}"
}

prepare_directories() {
    local puid="$1"
    local pgid="$2"

    log "Preparing ${APP_DIR} runtime directories..."
    install -d -o root -g root -m 0755 "${APP_DIR}"
    install -d -o "${puid}" -g "${pgid}" -m 0750 "${DATA_DIR}" "${BACKUPS_DIR}"
    install -d -o root -g root -m 0755 "${SCRIPTS_DIR}"

    chown -R "${puid}:${pgid}" "${DATA_DIR}" "${BACKUPS_DIR}"
    chown -R root:root "${SCRIPTS_DIR}"
}

seed_env_file() {
    if [[ -f "${ENV_FILE}" ]]; then
        log "Preserving existing ${ENV_FILE}."
        chown root:"${ENV_GROUP_ID}" "${ENV_FILE}"
        chmod 0640 "${ENV_FILE}"
        normalize_text_file "${ENV_FILE}"
        return
    fi

    log "Seeding ${ENV_FILE} from the repo defaults..."
    install -o root -g "${ENV_GROUP_ID}" -m 0640 "${SOURCE_ENV_FILE}" "${ENV_FILE}"
    normalize_text_file "${ENV_FILE}"
    ENV_CREATED=1
}

configure_runtime_env() {
    local tz="$1"
    local puid="$2"
    local pgid="$3"

    set_env_value "TZ" "${tz}" "${ENV_CREATED}"
    set_env_value "PUID" "${puid}" "${ENV_CREATED}"
    set_env_value "PGID" "${pgid}" "${ENV_CREATED}"
    set_env_value "BACKUP_RETENTION_DAYS" "30" 0

    if [[ -n "${CONTROLLER_HOST_OVERRIDE}" ]]; then
        set_env_value "CONTROLLER_HOST" "${CONTROLLER_HOST_OVERRIDE}" 1
    fi
}

install_runtime_assets() {
    local source_file
    local relative_path
    local target_path
    local target_dir
    local mode

    log "Installing checked-in Compose assets into ${APP_DIR}..."
    install -o root -g root -m 0644 "${SOURCE_COMPOSE_FILE}" "${COMPOSE_FILE}"
    install -o root -g root -m 0755 "${SOURCE_MANAGE_SCRIPT}" "${MANAGE_SCRIPT}"
    normalize_text_file "${COMPOSE_FILE}"
    normalize_text_file "${MANAGE_SCRIPT}"

    while IFS= read -r -d '' source_file; do
        relative_path="${source_file#"${SOURCE_SCRIPTS_DIR}/"}"
        target_path="${SCRIPTS_DIR}/${relative_path}"
        target_dir="$(dirname "${target_path}")"

        install -d -o root -g root -m 0755 "${target_dir}"
        case "${source_file}" in
            *.sh)
                mode=0755
                ;;
            *)
                mode=0644
                ;;
        esac

        install -o root -g root -m "${mode}" "${source_file}" "${target_path}"
        normalize_text_file "${target_path}"
    done < <(find "${SOURCE_SCRIPTS_DIR}" -type f -print0)
}

remove_legacy_artifacts() {
    log "Removing obsolete generated Hyper-V artifacts from older installs..."

    systemctl disable --now unifi-bind-ip-refresh.timer >/dev/null 2>&1 || true
    systemctl disable --now unifi-bind-ip-refresh.service >/dev/null 2>&1 || true
    rm -f "${LEGACY_BIND_IP_REFRESH_TIMER_UNIT}" "${LEGACY_BIND_IP_REFRESH_SERVICE_UNIT}"

    rm -f \
        "${SCRIPTS_DIR}/backup-unifi.sh" \
        "${SCRIPTS_DIR}/restore-unifi.sh" \
        "${SCRIPTS_DIR}/update-unifi.sh" \
        "${SCRIPTS_DIR}/refresh-bind-ip.sh" \
        "${SCRIPTS_DIR}/status-unifi.sh"
}

write_systemd_units() {
    cat > "${STACK_UNIT}" <<EOF
[Unit]
Description=UniFi Docker Compose Stack
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=${APP_DIR}
UMask=0027
NoNewPrivileges=true
ExecStart=/usr/bin/docker compose --env-file ${ENV_FILE} -f ${COMPOSE_FILE} up -d
ExecStop=/usr/bin/docker compose --env-file ${ENV_FILE} -f ${COMPOSE_FILE} down
TimeoutStartSec=0

[Install]
WantedBy=multi-user.target
EOF

    cat > "${BACKUP_SERVICE_UNIT}" <<EOF
[Unit]
Description=UniFi Backup Job
Requires=docker.service unifi-stack.service
After=docker.service unifi-stack.service

[Service]
Type=oneshot
WorkingDirectory=${APP_DIR}
UMask=0027
NoNewPrivileges=true
ExecStart=/usr/bin/docker compose --env-file ${ENV_FILE} -f ${COMPOSE_FILE} exec -T unifi-backup /scripts/backup.sh
EOF

    cat > "${BACKUP_TIMER_UNIT}" <<'EOF'
[Unit]
Description=Daily UniFi Backup Timer

[Timer]
OnCalendar=*-*-* 02:15:00
Persistent=true
Unit=unifi-backup.service

[Install]
WantedBy=timers.target
EOF

    chown root:root "${STACK_UNIT}" "${BACKUP_SERVICE_UNIT}" "${BACKUP_TIMER_UNIT}"
    chmod 0644 "${STACK_UNIT}" "${BACKUP_SERVICE_UNIT}" "${BACKUP_TIMER_UNIT}"
}

validate_compose_config() {
    log "Validating staged Compose configuration..."
    docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" config >/dev/null
}

configure_ufw() {
    log "Configuring ufw for SSH and published UniFi ports..."
    ufw allow OpenSSH >/dev/null 2>&1 || ufw allow 22/tcp >/dev/null 2>&1 || true
    ufw allow 3478/udp >/dev/null 2>&1 || true
    ufw allow 10001/udp >/dev/null 2>&1 || true
    ufw allow 8080/tcp >/dev/null 2>&1 || true
    ufw allow 8443/tcp >/dev/null 2>&1 || true
    ufw allow 1900/udp >/dev/null 2>&1 || true
    ufw allow 6789/tcp >/dev/null 2>&1 || true

    if ufw status | grep -q inactive; then
        ufw --force enable >/dev/null
    fi
}

enable_services() {
    log "Installing and enabling systemd units..."
    systemctl daemon-reload
    systemctl enable --now unifi-stack.service
    systemctl enable --now unifi-backup.timer
}

wait_for_controller() {
    local container_id=""
    local health=""

    log "Waiting for UniFi controller health..."
    for _ in $(seq 1 36); do
        container_id="$(docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" ps -q unifi-controller 2>/dev/null || true)"
        if [[ -n "${container_id}" ]]; then
            health="$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "${container_id}" 2>/dev/null || true)"
            if [[ "${health}" == "healthy" ]]; then
                log "UniFi controller is healthy."
                return 0
            fi
        fi
        sleep 5
    done

    log "WARNING: UniFi controller did not report healthy within 180 seconds."
    docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" ps || true
    return 0
}

main() {
    local owner_user
    local puid
    local pgid
    local tz

    parse_args "$@"
    require_root
    verify_debian
    verify_connectivity
    verify_source_assets

    owner_user="$(resolve_owner_user)"
    puid="$(id -u "${owner_user}")"
    pgid="$(id -g "${owner_user}")"
    ENV_GROUP_ID="${pgid}"
    tz="$(detect_timezone)"

    install_docker_repo
    configure_docker_access "${owner_user}"
    prepare_directories "${puid}" "${pgid}"
    seed_env_file
    configure_runtime_env "${tz}" "${puid}" "${pgid}"
    install_runtime_assets
    remove_legacy_artifacts
    write_systemd_units
    validate_compose_config
    configure_ufw
    enable_services
    wait_for_controller

    log "Setup complete."
    log "Runtime directory: ${APP_DIR}"
    log "Controller URL: https://$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i = 1; i <= NF; i++) if ($i == \"src\") { print $(i + 1); exit }}'):8443"
    log "Manage commands: sudo ${MANAGE_SCRIPT} status"
    log "Service status: sudo systemctl status unifi-stack"
    log "Backup timer: sudo systemctl status unifi-backup.timer"
    if [[ "${ALLOW_DOCKER_GROUP}" -eq 1 ]]; then
        log "Open a new shell session before using Docker without sudo as ${owner_user}."
    else
        log "Docker remains root-only by default. Use sudo for Docker and manage.sh commands."
    fi
}

main "$@"
