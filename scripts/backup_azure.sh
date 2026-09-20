#!/usr/bin/env bash
set -Eeuo pipefail

umask 077

log() {
  printf '[%s] %s\n' "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" "$*"
}

fail() {
  log "ERROR: $*"
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "Required command not found: $1"
}

: "${AZURE_STORAGE_ACCOUNT:?AZURE_STORAGE_ACCOUNT is not set}"
: "${AZURE_STORAGE_KEY:?AZURE_STORAGE_KEY is not set}"
: "${AZURE_STORAGE_CONTAINER:?AZURE_STORAGE_CONTAINER is not set}"

ITEMIZE_APP_CONTAINER="${ITEMIZE_APP_CONTAINER:-itemize-stack}"
ITEMIZE_POSTGRES_CONTAINER="${ITEMIZE_POSTGRES_CONTAINER:-itemize-postgres}"
ITEMIZE_MEDIA_VOLUME="${ITEMIZE_MEDIA_VOLUME:-itemize-media}"
POSTGRES_HELPER_IMAGE="${POSTGRES_HELPER_IMAGE:-postgres:16-alpine}"
BACKUP_PREFIX="${BACKUP_PREFIX:-itemize-backup-}"
BACKUP_KEEP="${BACKUP_KEEP:-14}"
BACKUP_FREQUENCY="${BACKUP_FREQUENCY:-manual}"
BACKUP_TMP_DIR="${BACKUP_TMP_DIR:-/var/lib/itemize-azure-backup}"
BACKUP_LOCK_FILE="${BACKUP_LOCK_FILE:-/run/lock/itemize-azure-backup.lock}"
APP_STOP_TIMEOUT_SECONDS="${APP_STOP_TIMEOUT_SECONDS:-60}"

[[ "$BACKUP_KEEP" =~ ^[1-9][0-9]*$ ]] ||
  fail "BACKUP_KEEP must be a positive integer"
[[ "$APP_STOP_TIMEOUT_SECONDS" =~ ^[1-9][0-9]*$ ]] ||
  fail "APP_STOP_TIMEOUT_SECONDS must be a positive integer"
[[ "$BACKUP_PREFIX" =~ ^[A-Za-z0-9._/-]+$ ]] ||
  fail "BACKUP_PREFIX may only contain letters, numbers, '.', '_', '/', and '-'"
[[ "$BACKUP_TMP_DIR" == /* ]] || fail "BACKUP_TMP_DIR must be an absolute path"
[[ "$BACKUP_LOCK_FILE" == /* ]] || fail "BACKUP_LOCK_FILE must be an absolute path"

for command_name in az docker flock sha256sum tar; do
  require_command "$command_name"
done

mkdir -p "$BACKUP_TMP_DIR" "$(dirname "$BACKUP_LOCK_FILE")"
chmod 700 "$BACKUP_TMP_DIR"

exec 9>"$BACKUP_LOCK_FILE"
flock -n 9 || fail "Another Itemize backup is already running"

TIMESTAMP="$(date -u +'%Y%m%dT%H%M%SZ')"
ARCHIVE_NAME="${BACKUP_PREFIX}${TIMESTAMP}.tar.gz"
CHECKSUM_NAME="${ARCHIVE_NAME}.sha256"
ARCHIVE_PATH="${BACKUP_TMP_DIR}/${ARCHIVE_NAME}"
CHECKSUM_PATH="${BACKUP_TMP_DIR}/${CHECKSUM_NAME}"
RUN_DIR="$(mktemp -d "${BACKUP_TMP_DIR}/run.XXXXXX")"

APP_WAS_RUNNING=false
APP_STOPPED=false
ARCHIVE_COMPLETE=false
UPLOAD_COMPLETE=false

restart_app() {
  if [[ "$APP_STOPPED" == true ]]; then
    log "Restarting ${ITEMIZE_APP_CONTAINER}"
    if ! docker start "$ITEMIZE_APP_CONTAINER" >/dev/null; then
      return 1
    fi
    APP_STOPPED=false
  fi
}

cleanup() {
  local status=$?
  trap - EXIT

  if [[ "$APP_STOPPED" == true ]] && ! restart_app; then
    log "ERROR: Failed to restart ${ITEMIZE_APP_CONTAINER}; start it manually"
    status=1
  fi

  rm -rf -- "$RUN_DIR"

  if [[ "$UPLOAD_COMPLETE" == true ]]; then
    rm -f -- "$ARCHIVE_PATH" "$CHECKSUM_PATH"
  elif [[ "$ARCHIVE_COMPLETE" == true ]]; then
    log "Upload did not complete; local backup retained at ${ARCHIVE_PATH}"
  else
    rm -f -- "$ARCHIVE_PATH" "$CHECKSUM_PATH"
  fi

  exit "$status"
}
trap cleanup EXIT

docker inspect "$ITEMIZE_APP_CONTAINER" >/dev/null
docker inspect "$ITEMIZE_POSTGRES_CONTAINER" >/dev/null
docker volume inspect "$ITEMIZE_MEDIA_VOLUME" >/dev/null

POSTGRES_RUNNING="$(
  docker inspect --format '{{.State.Running}}' "$ITEMIZE_POSTGRES_CONTAINER"
)"
[[ "$POSTGRES_RUNNING" == true ]] ||
  fail "PostgreSQL container ${ITEMIZE_POSTGRES_CONTAINER} is not running"

APP_WAS_RUNNING="$(
  docker inspect --format '{{.State.Running}}' "$ITEMIZE_APP_CONTAINER"
)"
[[ "$APP_WAS_RUNNING" == true || "$APP_WAS_RUNNING" == false ]] ||
  fail "Could not determine whether ${ITEMIZE_APP_CONTAINER} is running"

POSTGRES_USER="$(
  docker exec "$ITEMIZE_POSTGRES_CONTAINER" printenv POSTGRES_USER
)"
POSTGRES_DB="$(
  docker exec "$ITEMIZE_POSTGRES_CONTAINER" printenv POSTGRES_DB
)"
[[ -n "$POSTGRES_USER" ]] || fail "POSTGRES_USER is empty in the PostgreSQL container"
[[ -n "$POSTGRES_DB" ]] || fail "POSTGRES_DB is empty in the PostgreSQL container"

if [[ "$APP_WAS_RUNNING" == true ]]; then
  log "Stopping ${ITEMIZE_APP_CONTAINER} to create a consistent snapshot"
  docker stop --time "$APP_STOP_TIMEOUT_SECONDS" "$ITEMIZE_APP_CONTAINER" >/dev/null
  APP_STOPPED=true
else
  log "${ITEMIZE_APP_CONTAINER} is already stopped; it will remain stopped"
fi

log "Dumping PostgreSQL database ${POSTGRES_DB}"
docker exec "$ITEMIZE_POSTGRES_CONTAINER" \
  pg_dump \
  --username "$POSTGRES_USER" \
  --dbname "$POSTGRES_DB" \
  --format custom \
  --no-owner \
  --no-privileges \
  >"${RUN_DIR}/database.dump"
[[ -s "${RUN_DIR}/database.dump" ]] || fail "PostgreSQL dump is empty"

log "Archiving media volume ${ITEMIZE_MEDIA_VOLUME}"
docker run --rm \
  --entrypoint /bin/sh \
  --volume "${ITEMIZE_MEDIA_VOLUME}:/source:ro" \
  --volume "${RUN_DIR}:/backup" \
  "$POSTGRES_HELPER_IMAGE" \
  -c 'set -eu; tar -cf /backup/media.tar -C /source .'
[[ -s "${RUN_DIR}/media.tar" ]] || fail "Media archive is empty"

APP_IMAGE="$(
  docker inspect --format '{{.Config.Image}}' "$ITEMIZE_APP_CONTAINER"
)"
POSTGRES_IMAGE="$(
  docker inspect --format '{{.Config.Image}}' "$ITEMIZE_POSTGRES_CONTAINER"
)"
POSTGRES_VERSION="$(
  docker exec "$ITEMIZE_POSTGRES_CONTAINER" pg_dump --version
)"

cat >"${RUN_DIR}/manifest.txt" <<EOF
created_at_utc=${TIMESTAMP}
backup_frequency=${BACKUP_FREQUENCY}
app_container=${ITEMIZE_APP_CONTAINER}
app_image=${APP_IMAGE}
postgres_container=${ITEMIZE_POSTGRES_CONTAINER}
postgres_image=${POSTGRES_IMAGE}
postgres_version=${POSTGRES_VERSION}
postgres_database=${POSTGRES_DB}
postgres_user=${POSTGRES_USER}
media_volume=${ITEMIZE_MEDIA_VOLUME}
archive_format=itemize-azure-backup-v1
EOF

log "Packaging ${ARCHIVE_PATH}"
tar -czf "$ARCHIVE_PATH" \
  -C "$RUN_DIR" \
  manifest.txt database.dump media.tar
[[ -s "$ARCHIVE_PATH" ]] || fail "Backup archive is empty"

(
  cd "$BACKUP_TMP_DIR"
  sha256sum "$ARCHIVE_NAME" >"$CHECKSUM_NAME"
)
ARCHIVE_COMPLETE=true

# The consistent local snapshot is complete. Resume service before the slower
# network upload so normal downtime is limited to dump and archive creation.
restart_app

AZURE_ARGS=(
  --account-name "$AZURE_STORAGE_ACCOUNT"
  --auth-mode key
  --container-name "$AZURE_STORAGE_CONTAINER"
  --only-show-errors
)

log "Uploading ${ARCHIVE_NAME} to Azure Blob Storage"
az storage blob upload \
  "${AZURE_ARGS[@]}" \
  --name "$ARCHIVE_NAME" \
  --file "$ARCHIVE_PATH" \
  --overwrite false \
  >/dev/null

if ! az storage blob upload \
  "${AZURE_ARGS[@]}" \
  --name "$CHECKSUM_NAME" \
  --file "$CHECKSUM_PATH" \
  --overwrite false \
  >/dev/null; then
  log "Checksum upload failed; removing the incomplete remote backup"
  if ! az storage blob delete \
    "${AZURE_ARGS[@]}" \
    --name "$ARCHIVE_NAME" \
    >/dev/null; then
    log "ERROR: Could not remove incomplete remote blob ${ARCHIVE_NAME}"
  fi
  fail "Azure upload did not complete"
fi
UPLOAD_COMPLETE=true

log "Pruning remote backups to the newest ${BACKUP_KEEP}"
BLOB_OUTPUT="$(
  az storage blob list \
    "${AZURE_ARGS[@]}" \
    --prefix "$BACKUP_PREFIX" \
    --query '[].name' \
    --output tsv
)"

BACKUPS=()
while IFS= read -r blob_name; do
  if [[ "$blob_name" == "${BACKUP_PREFIX}"*.tar.gz ]]; then
    BACKUPS+=("$blob_name")
  fi
done <<<"$BLOB_OUTPUT"

if ((${#BACKUPS[@]} > 0)); then
  SORTED_BACKUPS=()
  while IFS= read -r blob_name; do
    [[ -n "$blob_name" ]] && SORTED_BACKUPS+=("$blob_name")
  done < <(printf '%s\n' "${BACKUPS[@]}" | sort)
  BACKUPS=("${SORTED_BACKUPS[@]}")
fi

DELETE_COUNT=$((${#BACKUPS[@]} - BACKUP_KEEP))
if ((DELETE_COUNT > 0)); then
  for ((index = 0; index < DELETE_COUNT; index++)); do
    old_archive="${BACKUPS[$index]}"
    log "Deleting expired backup ${old_archive}"
    az storage blob delete \
      "${AZURE_ARGS[@]}" \
      --name "${old_archive}.sha256" \
      >/dev/null
    az storage blob delete \
      "${AZURE_ARGS[@]}" \
      --name "$old_archive" \
      >/dev/null
  done
fi

log "Backup completed successfully: ${ARCHIVE_NAME}"
