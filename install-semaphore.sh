#!/usr/bin/env bash
#
# Semaphore UI installer for Ubuntu 24.04 (MariaDB backend only)
#
# Usage:
#   sudo ./install-semaphore.sh --version 2.20.23 --port 3006
#   sudo ./install-semaphore.sh -v latest -p 3006
#   sudo SEM_VER=2.20.23 SEM_PORT=3006 ./install-semaphore.sh
#
# Inputs: version (X.Y.Z or "latest") and port. Everything else is automatic.
# Database: MariaDB only (installed if missing; database + user created).
# Re-running upgrades/reconfigures in place (DB, secrets, admin creds kept).
# If an older bolt-based install is found, it is switched to MariaDB
# (old bolt data is NOT migrated; it is left on disk untouched).

set -euo pipefail

SEM_VERSION="${SEM_VER:-latest}"
PORT="${SEM_PORT:-3000}"

DB_NAME="${SEM_DB_NAME:-semaphore}"
DB_USER="${SEM_DB_USER:-semaphore}"
DB_HOST="127.0.0.1"
DB_PORT="3306"

usage() {
  echo "Usage: sudo $0 [--version X.Y.Z|latest] [--port N]"
  echo "  -v, --version   Semaphore version (default: latest)"
  echo "  -p, --port      HTTP port to listen on (default: 3000)"
  exit "${1:-0}"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -v|--version) SEM_VERSION="${2:-}"; shift 2 ;;
    -p|--port)    PORT="${2:-}"; shift 2 ;;
    -h|--help)    usage 0 ;;
    *) echo "Unknown option: $1" >&2; usage 1 ;;
  esac
done

# ---- checks ---------------------------------------------------------------
[[ $EUID -eq 0 ]] || { echo "Run as root (use sudo)." >&2; exit 1; }

if [[ -r /etc/os-release ]]; then
  OS_ID="$(grep -E '^ID=' /etc/os-release | cut -d= -f2 | tr -d '"')"
  [[ "$OS_ID" == "ubuntu" ]] || \
    echo "Warning: this script targets Ubuntu 24.04 (found ID=${OS_ID:-unknown})." >&2
fi

[[ "$PORT" =~ ^[0-9]+$ ]] && (( PORT >= 1 && PORT <= 65535 )) \
  || { echo "Invalid port: $PORT" >&2; exit 1; }

[[ "$SEM_VERSION" == "latest" || "${SEM_VERSION#v}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
  || { echo "Invalid version: $SEM_VERSION (use X.Y.Z or latest)" >&2; exit 1; }

case "$(uname -m)" in
  x86_64)  ARCH="amd64" ;;
  aarch64) ARCH="arm64" ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

BIN=/usr/local/bin/semaphore
HOME_DIR=/var/lib/semaphore
ENV_FILE=/etc/semaphore.env
SERVICE=/etc/systemd/system/semaphore.service

# If the port is held by something other than our own service, stop early.
if ss -ltn "sport = :${PORT}" 2>/dev/null | grep -q LISTEN; then
  if ! systemctl is-active --quiet semaphore; then
    echo "Port ${PORT} is already in use by another process." >&2
    exit 1
  fi
fi

export DEBIAN_FRONTEND=noninteractive
#--- apt/dpkg health: wait for other installs, repair an interrupted dpkg ----------
apt_ready() {
  if command -v fuser >/dev/null 2>&1; then
    local n=0
    while fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock /var/lib/apt/lists/lock /var/cache/apt/archives/lock >/dev/null 2>&1; do
      (( n++ == 0 )) && echo "Another apt/dpkg process is running - waiting (up to 5 min)..."
      (( n > 60 )) && { echo "ERROR: apt/dpkg is still busy after 5 minutes." >&2; exit 1; }
      sleep 5
    done
  fi
  if ! DEBIAN_FRONTEND=noninteractive dpkg --configure -a --force-confdef --force-confold \
     || ! DEBIAN_FRONTEND=noninteractive apt-get -f install -y -qq; then
    echo "ERROR: dpkg is in a broken state and could not be repaired automatically." >&2
    echo "       Run:  dpkg --configure -a   and send the error it prints." >&2
    exit 1
  fi
}
apt_ready

apt-get update -qq
# git/python/ansible are what Semaphore needs to run playbooks.
apt-get install -y -qq curl ca-certificates tar openssl git python3 python3-pip \
  python3-venv ansible sshpass >/dev/null

# ---- MariaDB ---------------------------------------------------------------
# Install only if no MariaDB/MySQL server is present; otherwise reuse it.
if ! command -v mariadb >/dev/null 2>&1 && ! command -v mysql >/dev/null 2>&1; then
  echo "==> Installing MariaDB server"
  apt-get install -y -qq mariadb-server mariadb-client >/dev/null
fi
MYSQL_CLI="$(command -v mariadb || command -v mysql)"

MARIADB_UNIT=""
for u in mariadb mysql; do
  if systemctl list-unit-files "${u}.service" 2>/dev/null | grep -q "^${u}.service"; then
    MARIADB_UNIT="$u"; break
  fi
done
[[ -n "$MARIADB_UNIT" ]] || { echo "MariaDB service not found." >&2; exit 1; }
systemctl enable --now "$MARIADB_UNIT"

echo -n "==> Waiting for MariaDB"
for _ in $(seq 1 30); do
  "$MYSQL_CLI" -e 'SELECT 1' >/dev/null 2>&1 && { echo " ... up"; break; }
  echo -n "."; sleep 1
done
"$MYSQL_CLI" -e 'SELECT 1' >/dev/null 2>&1 \
  || { echo; echo "Cannot connect to MariaDB as root via socket." >&2; exit 1; }

# DB password: reuse existing one on re-run, otherwise generate (alnum only).
DB_PASS=""
if [[ -f "$ENV_FILE" ]]; then
  DB_PASS="$(grep -E '^SEMAPHORE_DB_PASS=' "$ENV_FILE" | head -n1 | cut -d= -f2- || true)"
fi
[[ -n "$DB_PASS" ]] || DB_PASS="$(openssl rand -base64 36 | tr -dc 'A-Za-z0-9' | cut -c1-24)"

"$MYSQL_CLI" <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
CREATE USER IF NOT EXISTS '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
ALTER USER '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL

# ---- resolve version -------------------------------------------------------
if [[ "$SEM_VERSION" == "latest" ]]; then
  SEM_VERSION="$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
    https://github.com/semaphoreui/semaphore/releases/latest | sed 's#.*/tag/v##')"
  [[ -n "$SEM_VERSION" ]] || { echo "Could not resolve latest version." >&2; exit 1; }
fi
SEM_VERSION="${SEM_VERSION#v}"

echo "==> Installing Semaphore v${SEM_VERSION} (${ARCH}) on port ${PORT}"

# ---- download & install binary --------------------------------------------
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
URL="https://github.com/semaphoreui/semaphore/releases/download/v${SEM_VERSION}/semaphore_${SEM_VERSION}_linux_${ARCH}.tar.gz"

curl -fSL --retry 3 -o "$TMP/sem.tar.gz" "$URL" \
  || { echo "Download failed. Check that version v${SEM_VERSION} exists: $URL" >&2; exit 1; }
tar -xzf "$TMP/sem.tar.gz" -C "$TMP"
SEM_SRC="$(find "$TMP" -maxdepth 3 -type f -name semaphore | head -n1)"
[[ -n "$SEM_SRC" ]] || { echo "Archive did not contain a 'semaphore' binary." >&2; exit 1; }

systemctl stop semaphore 2>/dev/null || true
install -m 0755 "$SEM_SRC" "$BIN"

# ---- user & directories ----------------------------------------------------
id semaphore &>/dev/null || \
  useradd --system --home-dir "$HOME_DIR" --shell /usr/sbin/nologin semaphore
mkdir -p "$HOME_DIR/tmp"
chown -R semaphore:semaphore "$HOME_DIR"
chmod 750 "$HOME_DIR"

# ---- config (secrets generated once, kept on re-run) -----------------------
GENERATED_PASS=""
DB_LINES="SEMAPHORE_DB_DIALECT=mysql
SEMAPHORE_DB_HOST=${DB_HOST}
SEMAPHORE_DB_PORT=${DB_PORT}
SEMAPHORE_DB_USER=${DB_USER}
SEMAPHORE_DB_PASS=${DB_PASS}
SEMAPHORE_DB=${DB_NAME}"

if [[ -f "$ENV_FILE" ]]; then
  # Keep secrets/admin; update port and force MariaDB settings (drops bolt).
  if grep -q '^SEMAPHORE_DB_DIALECT=bolt' "$ENV_FILE"; then
    echo "Note: previous install used bolt. Switching to MariaDB (old data not migrated)." >&2
  fi
  sed -i -E '/^SEMAPHORE_DB(_[A-Z]+)?=/d' "$ENV_FILE"
  sed -i "s|^SEMAPHORE_PORT=.*|SEMAPHORE_PORT=:${PORT}|" "$ENV_FILE"
  printf '%s\n' "$DB_LINES" >> "$ENV_FILE"
else
  ADMIN_PASS="$(openssl rand -base64 24 | tr -d '=+/' | cut -c1-20)"
  GENERATED_PASS="$ADMIN_PASS"
  cat > "$ENV_FILE" <<EOF
${DB_LINES}
SEMAPHORE_PORT=:${PORT}
SEMAPHORE_TMP_PATH=${HOME_DIR}/tmp
SEMAPHORE_COOKIE_HASH=$(openssl rand -base64 32)
SEMAPHORE_COOKIE_ENCRYPTION=$(openssl rand -base64 32)
SEMAPHORE_ACCESS_KEY_ENCRYPTION=$(openssl rand -base64 32)
SEMAPHORE_ADMIN=admin
SEMAPHORE_ADMIN_NAME=Admin
SEMAPHORE_ADMIN_EMAIL=admin@localhost
SEMAPHORE_ADMIN_PASSWORD=${ADMIN_PASS}
EOF
fi
chown root:semaphore "$ENV_FILE"
chmod 640 "$ENV_FILE"

# ---- systemd ---------------------------------------------------------------
cat > "$SERVICE" <<EOF
[Unit]
Description=Semaphore UI
After=network-online.target ${MARIADB_UNIT}.service
Wants=network-online.target
Requires=${MARIADB_UNIT}.service

[Service]
User=semaphore
Group=semaphore
EnvironmentFile=${ENV_FILE}
Environment=HOME=${HOME_DIR}
ExecStart=${BIN} server --no-config
Restart=on-failure
RestartSec=5
WorkingDirectory=${HOME_DIR}

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable semaphore
systemctl restart semaphore

# ---- verify ----------------------------------------------------------------
echo -n "==> Waiting for Semaphore"
OK=""
for _ in $(seq 1 60); do
  if curl -fs "http://127.0.0.1:${PORT}/api/ping" >/dev/null 2>&1; then
    echo " ... up"
    OK=1; break
  fi
  echo -n "."; sleep 1
done
if [[ -z "$OK" ]]; then
  echo
  echo "Service did not become healthy. Check: journalctl -u semaphore -e" >&2
  exit 1
fi

# ---- ensure admin user exists (server mode does not create it from env) -----
echo "==> Ensuring admin user"
(
  set -a; . "$ENV_FILE"; set +a
  runuser -u semaphore -- "$BIN" user add --admin \
    --login "$SEMAPHORE_ADMIN" --name "$SEMAPHORE_ADMIN_NAME" \
    --email "$SEMAPHORE_ADMIN_EMAIL" --password "$SEMAPHORE_ADMIN_PASSWORD" \
    --no-config >/dev/null 2>&1 \
  || runuser -u semaphore -- "$BIN" user change-by-login \
    --login "$SEMAPHORE_ADMIN" --password "$SEMAPHORE_ADMIN_PASSWORD" \
    --no-config >/dev/null 2>&1 \
  || echo "Warning: could not create/reset admin user; see: semaphore user --help" >&2
)

echo
echo "Semaphore v${SEM_VERSION} installed (MariaDB backend)."
echo "  URL:      http://<server-ip>:${PORT}"
echo "  Admin:    admin"
if [[ -n "$GENERATED_PASS" ]]; then
  echo "  Password: ${GENERATED_PASS}   (also in ${ENV_FILE})"
else
  echo "  Password: unchanged (see ${ENV_FILE})"
fi
echo "  Database: MariaDB  ${DB_NAME} @ ${DB_HOST}:${DB_PORT} (user ${DB_USER})"
echo "  Logs:     journalctl -u semaphore -f"
