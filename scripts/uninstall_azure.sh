#!/usr/bin/env bash
set -Eeuo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "Run this uninstaller as root (for example, sudo ./scripts/uninstall_azure.sh)." >&2
  exit 1
fi

CRON_FILE="/etc/cron.d/itemize-azure-backup"
ENV_FILE="/etc/itemize-azure-backup.env"
INSTALLED_BACKUP_SCRIPT="/usr/local/sbin/itemize-backup-azure"
LOG_FILE="/var/log/itemize-azure-backup.log"
BACKUP_TMP_DIR="/var/lib/itemize-azure-backup"

rm -f -- "$CRON_FILE" "$ENV_FILE" "$INSTALLED_BACKUP_SCRIPT"

echo "Itemize Azure backup scheduling and credentials were removed."
echo "The log and local failed-upload archives were preserved:"
echo "  ${LOG_FILE}"
echo "  ${BACKUP_TMP_DIR}"
echo "Azure blobs were not deleted."
