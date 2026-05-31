#!/usr/bin/env bash
#
# Ubuntu server setup for School Arts Management System.
# Installs MongoDB, Node.js, builds the app, and enables a systemd service.
#
# Usage (on your Ubuntu instance, from the project root):
#   chmod +x scripts/ubuntu-deploy.sh
#   sudo ./scripts/ubuntu-deploy.sh
#
# Optional environment variables:
#   INSTALL_DIR   — where to install the app (default: /opt/school-arts-management-system)
#   APP_PORT      — HTTP port (default: 9000)
#   NODE_MAJOR    — Node.js major version (default: 18)
#   SKIP_MONGODB  — set to 1 if MongoDB is already installed externally
#   SERVICE_USER  — Linux user for the app (default: artsapp)

set -euo pipefail

INSTALL_DIR="${INSTALL_DIR:-/opt/school-arts-management-system}"
APP_PORT="${APP_PORT:-9000}"
NODE_MAJOR="${NODE_MAJOR:-18}"
SERVICE_USER="${SERVICE_USER:-artsapp}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "Run this script with sudo: sudo $0"
  exit 1
fi

if ! grep -qi ubuntu /etc/os-release 2>/dev/null; then
  echo "Warning: This script is intended for Ubuntu. Continuing anyway..."
fi

echo "==> Updating apt packages..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq curl ca-certificates gnupg lsb-release build-essential git rsync

# --- MongoDB ---
if [[ "${SKIP_MONGODB:-0}" != "1" ]]; then
  echo "==> Installing MongoDB..."
  if ! command -v mongod &>/dev/null; then
    UBUNTU_CODENAME="$(. /etc/os-release && echo "${VERSION_CODENAME:-jammy}")"
    curl -fsSL https://www.mongodb.org/static/pgp/server-7.0.asc \
      | gpg -o /usr/share/keyrings/mongodb-server-7.0.gpg --dearmor
    echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-7.0.gpg ] https://repo.mongodb.org/apt/ubuntu ${UBUNTU_CODENAME}/mongodb-org/7.0 multiverse" \
      > /etc/apt/sources.list.d/mongodb-org-7.0.list
    apt-get update -qq
    apt-get install -y -qq mongodb-org
  else
    echo "    mongod already installed, skipping package install."
  fi
  systemctl enable mongod
  systemctl start mongod
  echo "    MongoDB is running on port 27017."
else
  echo "==> Skipping MongoDB install (SKIP_MONGODB=1)."
fi

# --- Node.js ---
echo "==> Installing Node.js ${NODE_MAJOR}.x..."
if ! command -v node &>/dev/null || [[ "$(node -v | cut -d. -f1 | tr -d v)" -lt "${NODE_MAJOR}" ]]; then
  curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash -
  apt-get install -y -qq nodejs
fi
echo "    Node $(node -v), npm $(npm -v)"

# --- App user ---
if ! id "${SERVICE_USER}" &>/dev/null; then
  echo "==> Creating system user: ${SERVICE_USER}"
  useradd --system --home-dir "${INSTALL_DIR}" --shell /usr/sbin/nologin "${SERVICE_USER}"
fi

# --- Copy project ---
echo "==> Installing application to ${INSTALL_DIR}..."
mkdir -p "${INSTALL_DIR}"
rsync -a --delete \
  --exclude node_modules \
  --exclude frontend/build \
  --exclude .git \
  --exclude 'Arts Vcs.zip' \
  "${PROJECT_ROOT}/" "${INSTALL_DIR}/"

chown -R "${SERVICE_USER}:${SERVICE_USER}" "${INSTALL_DIR}"

# --- Backend env ---
ENV_FILE="${INSTALL_DIR}/backend/.env"
if [[ ! -f "${ENV_FILE}" ]]; then
  echo "==> Creating ${ENV_FILE}"
  cat > "${ENV_FILE}" <<EOF
MONGODB_URL=mongodb://127.0.0.1:27017
MONGODB_DB=VcsArts
PORT=${APP_PORT}
NODE_ENV=production
EOF
  chown "${SERVICE_USER}:${SERVICE_USER}" "${ENV_FILE}"
  chmod 600 "${ENV_FILE}"
else
  echo "==> Using existing ${ENV_FILE}"
fi

# --- npm install & build ---
echo "==> Installing backend dependencies..."
sudo -u "${SERVICE_USER}" bash -c "cd '${INSTALL_DIR}/backend' && npm install --omit=dev"

echo "==> Installing frontend dependencies and building..."
sudo -u "${SERVICE_USER}" bash -c "
  set -e
  cd '${INSTALL_DIR}/frontend'
  npm install
  export NODE_OPTIONS=\${NODE_OPTIONS:---openssl-legacy-provider}
  npm run build
"

# Use relative image URLs in production build (same host as API)
echo "==> Patching frontend build for production image URLs..."
find "${INSTALL_DIR}/frontend/build" -type f \( -name '*.js' -o -name '*.html' \) -print0 \
  | xargs -0 sed -i 's|http://localhost:9000||g' || true

mkdir -p "${INSTALL_DIR}/backend/public/image"
chown -R "${SERVICE_USER}:${SERVICE_USER}" "${INSTALL_DIR}/backend/public/image"

# --- systemd ---
echo "==> Installing systemd service..."
sed \
  -e "s|/opt/school-arts-management-system|${INSTALL_DIR}|g" \
  -e "s|User=artsapp|User=${SERVICE_USER}|g" \
  -e "s|Group=artsapp|Group=${SERVICE_USER}|g" \
  "${SCRIPT_DIR}/arts-backend.service" > /etc/systemd/system/arts-backend.service

systemctl daemon-reload
systemctl enable arts-backend
systemctl restart arts-backend

# --- Firewall hint (optional) ---
if command -v ufw &>/dev/null && ufw status 2>/dev/null | grep -q inactive; then
  :
elif command -v ufw &>/dev/null; then
  echo "==> If UFW is enabled, allow port ${APP_PORT}: sudo ufw allow ${APP_PORT}/tcp"
fi

PUBLIC_IP="$(curl -fsSL --max-time 3 http://169.254.169.254/latest/meta-data/public-ipv4 2>/dev/null || hostname -I | awk '{print $1}')"

echo ""
echo "=============================================="
echo "  Deployment complete"
echo "=============================================="
echo "  App URL:  http://${PUBLIC_IP}:${APP_PORT}"
echo "  Admin:    admin@vcs / admin"
echo ""
echo "  Service:  sudo systemctl status arts-backend"
echo "  Logs:     sudo journalctl -u arts-backend -f"
echo "  Restart:  sudo systemctl restart arts-backend"
echo "=============================================="
