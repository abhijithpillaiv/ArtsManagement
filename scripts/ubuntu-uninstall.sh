#!/usr/bin/env bash
# Remove systemd service (keeps MongoDB and app files unless REMOVE_APP=1).
# Usage: sudo ./scripts/ubuntu-uninstall.sh

set -euo pipefail

INSTALL_DIR="${INSTALL_DIR:-/opt/school-arts-management-system}"

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "Run with sudo."
  exit 1
fi

systemctl stop arts-backend 2>/dev/null || true
systemctl disable arts-backend 2>/dev/null || true
rm -f /etc/systemd/system/arts-backend.service
systemctl daemon-reload

if [[ "${REMOVE_APP:-0}" == "1" ]]; then
  rm -rf "${INSTALL_DIR}"
  echo "Removed ${INSTALL_DIR}"
fi

echo "arts-backend service removed."
