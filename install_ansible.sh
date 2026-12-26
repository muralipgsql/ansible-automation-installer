#!/usr/bin/env bash
# Install Ansible on common Linux distributions.
# Usage: sudo ./install_ansible.sh         (distro packages, pip fallback)
#        sudo ./install_ansible.sh --pip   (force pip in a virtualenv)

set -uo pipefail

VENV_DIR="/opt/ansible-venv"

log() { echo "[INFO] $*"; }
err() { echo "[ERROR] $*" >&2; }

[ "$(id -u)" -eq 0 ] || { err "Run as root: sudo $0"; exit 1; }
[ -r /etc/os-release ] || { err "/etc/os-release not found"; exit 1; }
. /etc/os-release
FAMILY="${ID:-unknown} ${ID_LIKE:-}"

install_native() {
    case " $FAMILY " in
        *" debian "*|*" ubuntu "*)
            apt-get update && apt-get install -y ansible ;;
        *" amzn "*)
            if command -v dnf >/dev/null; then
                dnf install -y ansible-core          # Amazon Linux 2023
            else
                amazon-linux-extras install -y ansible2   # Amazon Linux 2
            fi ;;
        *" fedora "*|*" rhel "*|*" centos "*)
            if [ "${ID:-}" = "fedora" ]; then
                dnf install -y ansible
            elif command -v dnf >/dev/null; then
                dnf install -y ansible-core          # RHEL, Rocky, Alma, Oracle
            else
                yum install -y epel-release && yum install -y ansible  # EL7
            fi ;;
        *suse*|*" sles "*)
            zypper --non-interactive install ansible ;;
        *" arch "*)
            pacman -Syu --noconfirm --needed ansible ;;   # also upgrades the system
        *" alpine "*)
            apk update && apk add ansible ;;
        *" gentoo "*)
            emerge app-admin/ansible ;;
        *" void "*)
            xbps-install -Sy ansible ;;
        *)
            return 1 ;;
    esac
}

install_python() {
    if command -v apt-get >/dev/null; then
        apt-get update && apt-get install -y python3 python3-venv
    elif command -v dnf >/dev/null; then
        dnf install -y python3
    elif command -v yum >/dev/null; then
        yum install -y python3
    elif command -v zypper >/dev/null; then
        zypper --non-interactive install python3
    elif command -v apk >/dev/null; then
        apk add python3
    elif command -v pacman >/dev/null; then
        pacman -Syu --noconfirm --needed python
    else
        command -v python3 >/dev/null
    fi
}

install_pip() {
    log "Installing with pip into $VENV_DIR"
    install_python || return 1
    python3 -m venv "$VENV_DIR" || return 1
    "$VENV_DIR/bin/pip" install --upgrade pip || return 1
    "$VENV_DIR/bin/pip" install ansible || return 1
    mkdir -p /usr/local/bin
    for bin in "$VENV_DIR"/bin/ansible*; do
        ln -sf "$bin" /usr/local/bin/
    done
}

log "Detected: ${PRETTY_NAME:-$ID}"

if [ "${1:-}" = "--pip" ]; then
    install_pip || { err "pip installation failed"; exit 1; }
elif ! install_native; then
    log "Package install failed or distro not listed; trying pip"
    install_pip || { err "Installation failed"; exit 1; }
fi

hash -r
command -v ansible >/dev/null || { err "ansible not found in PATH"; exit 1; }
ansible --version
log "Ansible installed successfully"
