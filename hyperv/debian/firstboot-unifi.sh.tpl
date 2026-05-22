#!/usr/bin/env bash

set -euo pipefail

REPO_URL="__REPO_URL__"
REPO_REF="__REPO_REF__"
REPO_HOST="__REPO_HOST__"
REPO_PORT="__REPO_PORT__"
GUEST_USER="__GUEST_USER__"
CONTROLLER_HOST="__CONTROLLER_HOST__"
ALLOW_DOCKER_GROUP="__ALLOW_DOCKER_GROUP__"
BOOTSTRAP_ROOT="/usr/local/src/unifi-bootstrap"
SSH_HARDENING_FILE="/etc/ssh/sshd_config.d/99-unifi-hardening.conf"

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

fail() {
    log "ERROR: $*"
    exit 1
}

wait_for_network() {
    local attempt

    for attempt in $(seq 1 60); do
        if getent ahostsv4 "${REPO_HOST}" >/dev/null 2>&1; then
            if timeout 5 bash -c "cat < /dev/null > /dev/tcp/${REPO_HOST}/${REPO_PORT}" 2>/dev/null; then
                return 0
            fi
        fi

        log "Waiting for network access to ${REPO_HOST}:${REPO_PORT} (${attempt}/60)..."
        sleep 5
    done

    fail "Timed out waiting for network access to ${REPO_HOST}:${REPO_PORT}."
}

configure_ssh_for_keys_only() {
    install -d -m 0755 /etc/ssh/sshd_config.d
    cat > "${SSH_HARDENING_FILE}" <<'EOF'
PasswordAuthentication no
KbdInteractiveAuthentication no
ChallengeResponseAuthentication no
PubkeyAuthentication yes
EOF

    systemctl restart ssh >/dev/null 2>&1 || systemctl restart sshd >/dev/null 2>&1 || true
}

checkout_requested_ref() {
    if [[ -z "${REPO_REF}" ]]; then
        return 0
    fi

    if git -C "${BOOTSTRAP_ROOT}" fetch --depth 1 origin "${REPO_REF}" >/dev/null 2>&1; then
        git -C "${BOOTSTRAP_ROOT}" checkout --force FETCH_HEAD >/dev/null 2>&1
        return 0
    fi

    git -C "${BOOTSTRAP_ROOT}" checkout --force "${REPO_REF}" >/dev/null 2>&1 || fail "Unable to checkout repo ref: ${REPO_REF}"
}

run_bootstrap() {
    local -a bootstrap_cmd

    bootstrap_cmd=(
        bash
        "${BOOTSTRAP_ROOT}/hyperv/setup-debian-unifi.sh"
        --owner-user "${GUEST_USER}"
    )

    if [[ "${ALLOW_DOCKER_GROUP}" == "1" ]]; then
        bootstrap_cmd+=(--allow-docker-group)
    fi

    if [[ -n "${CONTROLLER_HOST}" ]]; then
        bootstrap_cmd+=(--controller-host "${CONTROLLER_HOST}")
    fi

    "${bootstrap_cmd[@]}"
}

cleanup_service() {
    systemctl disable unifi-firstboot.service >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/multi-user.target.wants/unifi-firstboot.service
    systemctl daemon-reload >/dev/null 2>&1 || true
}

main() {
    wait_for_network
    configure_ssh_for_keys_only

    rm -rf "${BOOTSTRAP_ROOT}"
    git clone --depth 1 "${REPO_URL}" "${BOOTSTRAP_ROOT}"
    checkout_requested_ref
    run_bootstrap
    cleanup_service
    log "UniFi first-boot automation completed."
}

main "$@"
