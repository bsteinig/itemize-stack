#!/usr/bin/env bash
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "Please run this script as root (e.g. via sudo)."
  exit 1
fi

CRON_FILE="/etc/cron.d/itemize-azure-backup"
ENV_FILE="/etc/itemize-azure-backup.env"
LOG_FILE="/var/log/itemize-azure-backup.log"
REPO_DIR="/opt/itemize-azure-backup"

echo "=== Itemize Azure Backup Uninstall ==="

# Remove cron job
if [[ -f "${CRON_FILE}" ]]; then
  echo "Removing cron file: ${CRON_FILE}"
  rm -f "${CRON_FILE}"
else
  echo "Cron file not found: ${CRON_FILE}"
fi

# Remove environment file
if [[ -f "${ENV_FILE}" ]]; then
  echo "Removing env file: ${ENV_FILE}"
  rm -f "${ENV_FILE}"
else
  echo "Env file not found: ${ENV_FILE}"
fi

# Remove log file (optional)
if [[ -f "${LOG_FILE}" ]]; then
  echo "Removing log file: ${LOG_FILE}"
  rm -f "${LOG_FILE}"
fi

echo "Uninstall complete."
echo "If needed, manually remove /opt/itemize-azure-backup and any Azure container data."
