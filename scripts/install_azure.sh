#!/usr/bin/env bash
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "Please run this script as root (e.g. via sudo)."
  exit 1
fi

if ! command -v az >/dev/null 2>&1; then
  echo "Azure CLI 'az' is not installed. Install it first, then re-run this script."
  exit 1
fi

echo "=== Itemize Azure Blob backup installer ==="

# 1. Ask for paths and Azure details
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
DEFAULT_DATA_DIR="${PROJECT_ROOT}/data"
read -rp "Directory to back up [default: ${DEFAULT_DATA_DIR}]: " ITEMIZE_DATA_DIR
ITEMIZE_DATA_DIR="${ITEMIZE_DATA_DIR:-${DEFAULT_DATA_DIR}}"

read -rp "Azure Storage account name: " AZURE_STORAGE_ACCOUNT
if [[ -z "${AZURE_STORAGE_ACCOUNT}" ]]; then
  echo "Azure Storage account name is required."
  exit 1
fi

read -rp "Azure Storage container name [default: itemize-backups]: " AZURE_STORAGE_CONTAINER
AZURE_STORAGE_CONTAINER="${AZURE_STORAGE_CONTAINER:-itemize-backups}"

read -rsp "Azure Storage account key (input hidden): " AZURE_STORAGE_KEY
echo
if [[ -z "${AZURE_STORAGE_KEY}" ]]; then
  echo "Azure Storage account key is required."
  exit 1
fi

read -rp "Backup filename prefix [default: itemize-backup-]: " BACKUP_PREFIX
BACKUP_PREFIX="${BACKUP_PREFIX:-itemize-backup-}"

read -rp "How many backups to keep [default: 14]: " BACKUP_KEEP
BACKUP_KEEP="${BACKUP_KEEP:-14}"

read -rp "Temp directory for archives [default: /tmp/itemize-azure-backup]: " BACKUP_TMP_DIR
BACKUP_TMP_DIR="${BACKUP_TMP_DIR:-/tmp/itemize-azure-backup}"

ENV_FILE="/etc/itemize-azure-backup.env"
CRON_FILE="/etc/cron.d/itemize-azure-backup"

# 2. Write env file
cat > "${ENV_FILE}" <<EOF
# Environment for Itemize Azure Blob backups

export ITEMIZE_DATA_DIR="${ITEMIZE_DATA_DIR}"
export AZURE_STORAGE_ACCOUNT="${AZURE_STORAGE_ACCOUNT}"
export AZURE_STORAGE_KEY="${AZURE_STORAGE_KEY}"
export AZURE_STORAGE_CONTAINER="${AZURE_STORAGE_CONTAINER}"
export BACKUP_PREFIX="${BACKUP_PREFIX}"
export BACKUP_KEEP="${BACKUP_KEEP}"
export BACKUP_TMP_DIR="${BACKUP_TMP_DIR}"
EOF

chmod 600 "${ENV_FILE}"

echo "Wrote environment file to ${ENV_FILE}"

# 3. Ensure container exists (create if missing)
echo "Ensuring Azure Blob container '${AZURE_STORAGE_CONTAINER}' exists..."

az storage container create \
  --account-name "${AZURE_STORAGE_ACCOUNT}" \
  --account-key "${AZURE_STORAGE_KEY}" \
  --name "${AZURE_STORAGE_CONTAINER}" \
  --public-access off \
  --only-show-errors >/dev/null

echo "Container ready."

# 4. Install cron job (daily at 03:30)
# Adjust schedule here if needed.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

cat > "${CRON_FILE}" <<EOF
# Itemize Azure Blob backup (daily)
30 3 * * * root . ${ENV_FILE} && ${SCRIPT_DIR}/backup_azure.sh >> /var/log/itemize-azure-backup.log 2>&1
EOF

chmod 644 "${CRON_FILE}"

echo "Installed cron job in ${CRON_FILE}: runs daily at 03:30."

echo "=== Installation complete ==="
echo "You can test a manual backup with:"
echo "  sudo bash -c 'source ${ENV_FILE} && ${SCRIPT_DIR}/backup_azure.sh'"
