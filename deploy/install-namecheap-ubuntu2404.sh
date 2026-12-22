#!/usr/bin/env bash
# Install the MOSTVPN Docker Compose stack on Ubuntu 24.04 LTS.
set -Eeuo pipefail
umask 077

log() { printf '[mostvpn] %s\n' "$*"; }
fail() { printf '[mostvpn] ERROR: %s\n' "$*" >&2; exit 1; }

[[ "${EUID}" -eq 0 ]] || fail "Run as root: sudo bash deploy/install-namecheap-ubuntu2404.sh"
[[ -f /etc/os-release ]] || fail "Cannot identify Linux distribution."
# shellcheck disable=SC1091
source /etc/os-release
[[ "${ID:-}" == "ubuntu" && "${VERSION_ID:-}" == "24.04" ]] || fail "Supported platform: Ubuntu 24.04 LTS only."
case "$(dpkg --print-architecture)" in
  amd64|arm64) ;;
  *) fail "Supported architectures: amd64 and arm64." ;;
esac

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
[[ -f "$REPO_DIR/compose.yaml" && -f "$REPO_DIR/apps/api/Dockerfile" ]] || fail "Run this installer from a complete MOSTVPN checkout."
command -v apt-get >/dev/null 2>&1 || fail "apt-get is required."

export DEBIAN_FRONTEND=noninteractive
log "Installing Docker Engine, Compose plugin and required utilities."
apt-get update
apt-get install -y docker.io docker-compose-v2 python3 ca-certificates
systemctl enable --now docker
command -v docker >/dev/null 2>&1 || fail "Docker executable was not installed."
docker compose version >/dev/null 2>&1 || fail "Docker Compose plugin is unavailable."
systemctl is-active --quiet docker || fail "Docker service is not active."

ENV_FILE="$REPO_DIR/.env"
if [[ ! -e "$ENV_FILE" ]]; then
  log "Creating a new private .env file. Existing configuration is never overwritten."
  python3 - <<'PY' > "$ENV_FILE"
import base64
import secrets

print("POSTGRES_PASSWORD=" + secrets.token_hex(32))
print("JWT_SECRET=" + secrets.token_hex(48))
print("CONFIG_ENCRYPTION_KEY=" + base64.urlsafe_b64encode(secrets.token_bytes(32)).decode())
print("ADMIN_EMAIL=")
print("ADMIN_PASSWORD=")
print("CORS_ORIGINS=")
PY
  chmod 600 "$ENV_FILE"
else
  log "Existing .env found; leaving it unchanged."
  chmod 600 "$ENV_FILE"
fi

for key in POSTGRES_PASSWORD JWT_SECRET CONFIG_ENCRYPTION_KEY; do
  grep -Eq "^${key}=.+$" "$ENV_FILE" || fail "$key is missing or empty in .env; edit it without deleting existing data."
done

SERVICE_FILE=/etc/systemd/system/mostvpn-compose.service
cat > "$SERVICE_FILE" <<EOF
[Unit]
Description=MOSTVPN API and PostgreSQL Docker Compose stack
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=$REPO_DIR
ExecStart=/usr/bin/docker compose up -d --build
ExecStop=/usr/bin/docker compose stop
TimeoutStartSec=0

[Install]
WantedBy=multi-user.target
EOF
chmod 644 "$SERVICE_FILE"
systemctl daemon-reload
systemctl enable --now mostvpn-compose.service
systemctl is-active --quiet mostvpn-compose.service || fail "MOSTVPN systemd unit did not become active."
docker compose -f "$REPO_DIR/compose.yaml" ps

log "Installation command completed. API is bound to 127.0.0.1:8000; configure an HTTPS reverse proxy before public access."
log "Admin bootstrap requires ADMIN_EMAIL and ADMIN_PASSWORD in .env; never commit that file."
