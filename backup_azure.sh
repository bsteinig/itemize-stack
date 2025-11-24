#!/usr/bin/env bash
set -euo pipefail

# Expects environment from /etc/itemize-azure-backup.env (or similar):
#
#   ITEMIZE_DATA_DIR          - directory to back up (e.g. /data)
#   AZURE_STORAGE_ACCOUNT     - Azure Storage account name
#   AZURE_STORAGE_KEY         - Azure Storage account key
#   AZURE_STORAGE_CONTAINER   - Blob container name (e.g. itemize-backups)
#   BACKUP_PREFIX             - filename prefix for blobs (default: itemize-backup-)
#   BACKUP_KEEP               - how many backups to keep (default: 14)
#   BACKUP_TMP_DIR            - where to put temporary archives (default: /tmp/itemize-azure-backup)

: "${ITEMIZE_DATA_DIR:?ITEMIZE_DATA_DIR is not set}"
: "${AZURE_STORAGE_ACCOUNT:?AZURE_STORAGE_ACCOUNT is not set}"
: "${AZURE_STORAGE_KEY:?AZURE_STORAGE_KEY is not set}"
: "${AZURE_STORAGE_CONTAINER:?AZURE_STORAGE_CONTAINER is not set}"

BACKUP_PREFIX="${BACKUP_PREFIX:-itemize-backup-}"
BACKUP_KEEP="${BACKUP_KEEP:-14}"
BACKUP_TMP_DIR="${BACKUP_TMP_DIR:-/tmp/itemize-azure-backup}"

mkdir -p "${BACKUP_TMP_DIR}"

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
ARCHIVE_NAME="${BACKUP_PREFIX}${TIMESTAMP}.tar.gz"
ARCHIVE_PATH="${BACKUP_TMP_DIR}/${ARCHIVE_NAME}"

echo "[${TIMESTAMP}] Creating archive: ${ARCHIVE_PATH}"

# Create tar.gz of the data directory
tar czf "${ARCHIVE_PATH}" -C "${ITEMIZE_DATA_DIR}" .

echo "[${TIMESTAMP}] Uploading to Azure Blob Storage: ${ARCHIVE_NAME}"

# Upload to Azure blob
az storage blob upload \
  --account-name "${AZURE_STORAGE_ACCOUNT}" \
  --account-key "${AZURE_STORAGE_KEY}" \
  --container-name "${AZURE_STORAGE_CONTAINER}" \
  --name "${ARCHIVE_NAME}" \
  --file "${ARCHIVE_PATH}" \
  --overwrite false \
  --only-show-errors

echo "[${TIMESTAMP}] Upload complete."

# Prune old backups
echo "[${TIMESTAMP}] Pruning old backups (keeping latest ${BACKUP_KEEP})..."

# Get all blob names with this prefix, one per line, sorted lexicographically
# Names are like: itemize-backup-YYYYMMDD-HHMMSS.tar.gz
mapfile -t BLOBS < <(
  az storage blob list \
    --account-name "${AZURE_STORAGE_ACCOUNT}" \
    --account-key "${AZURE_STORAGE_KEY}" \
    --container-name "${AZURE_STORAGE_CONTAINER}" \
    --prefix "${BACKUP_PREFIX}" \
    --output tsv \
    --query "[].name" | sort
)

TOTAL="${#BLOBS[@]}"
echo "[${TIMESTAMP}] Found ${TOTAL} backup blobs."

if (( TOTAL > BACKUP_KEEP )); then
  TO_DELETE=$((TOTAL - BACKUP_KEEP))
  echo "[${TIMESTAMP}] Deleting ${TO_DELETE} oldest backup(s)."

  for ((i=0; i<TO_DELETE; i++)); do
    OLD_BLOB="${BLOBS[$i]}"
    echo "[${TIMESTAMP}] Deleting ${OLD_BLOB}"
    az storage blob delete \
      --account-name "${AZURE_STORAGE_ACCOUNT}" \
      --account-key "${AZURE_STORAGE_KEY}" \
      --container-name "${AZURE_STORAGE_CONTAINER}" \
      --name "${OLD_BLOB}" \
      --only-show-errors
  done
else
  echo "[${TIMESTAMP}] Nothing to prune; backups <= ${BACKUP_KEEP}."
fi

echo "[${TIMESTAMP}] Azure backup run completed."
