#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf -- "$TEST_ROOT"' EXIT

MOCK_BIN="${TEST_ROOT}/bin"
MOCK_BLOB_DIR="${TEST_ROOT}/blobs"
MOCK_LOG="${TEST_ROOT}/calls.log"
FIXTURE_MEDIA="${TEST_ROOT}/media"
mkdir -p "$MOCK_BIN" "$MOCK_BLOB_DIR" "$FIXTURE_MEDIA/images"
printf 'photo bytes\n' >"${FIXTURE_MEDIA}/images/photo.jpg"

export MOCK_BLOB_DIR MOCK_LOG FIXTURE_MEDIA

cat >"${MOCK_BIN}/docker" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

printf 'docker %s\n' "$*" >>"$MOCK_LOG"

if [[ "$1" == volume && "$2" == inspect ]]; then
  exit 0
fi

if [[ "$1" == inspect && "$2" != --format ]]; then
  exit 0
fi

if [[ "$1" == inspect && "$2" == --format ]]; then
  format="$3"
  container="$4"
  case "$format:$container" in
    '{{.State.Running}}':itemize-postgres | '{{.State.Running}}':itemize-stack)
      echo true
      ;;
    '{{.Config.Image}}':itemize-postgres)
      echo postgres:16-alpine
      ;;
    '{{.Config.Image}}':itemize-stack)
      echo ghcr.io/bsteinig/itemize-stack:test
      ;;
    *)
      exit 1
      ;;
  esac
  exit 0
fi

if [[ "$1" == exec ]]; then
  container="$2"
  shift 2
  [[ "$container" == itemize-postgres ]] || exit 1

  if [[ "$1" == printenv && "$2" == POSTGRES_USER ]]; then
    echo itemize
  elif [[ "$1" == printenv && "$2" == POSTGRES_DB ]]; then
    echo itemize
  elif [[ "$1" == pg_dump && "$2" == --version ]]; then
    echo 'pg_dump (PostgreSQL) 16.4'
  elif [[ "$1" == pg_dump ]]; then
    printf 'custom database dump\n'
  else
    exit 1
  fi
  exit 0
fi

if [[ "$1" == start && "${FAIL_START:-false}" == true ]]; then
  exit 1
fi

if [[ "$1" == stop || "$1" == start ]]; then
  exit 0
fi

if [[ "$1" == run ]]; then
  backup_dir=''
  while (($# > 0)); do
    if [[ "$1" == --volume && "$2" == *:/backup ]]; then
      backup_dir="${2%:/backup}"
      break
    fi
    shift
  done
  [[ -n "$backup_dir" ]] || exit 1
  tar -cf "${backup_dir}/media.tar" -C "$FIXTURE_MEDIA" .
  exit 0
fi

exit 1
EOF

cat >"${MOCK_BIN}/az" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

printf 'az %s\n' "$*" >>"$MOCK_LOG"
operation="${1:-} ${2:-} ${3:-}"
shift 3

name=''
file=''
while (($# > 0)); do
  case "$1" in
    --name)
      name="$2"
      shift 2
      ;;
    --file)
      file="$2"
      shift 2
      ;;
    --account-name | --auth-mode | --container-name | --prefix | --query | --output)
      shift 2
      ;;
    --overwrite)
      shift 2
      ;;
    --only-show-errors)
      shift
      ;;
    *)
      shift
      ;;
  esac
done

case "$operation" in
  'storage blob upload')
    if [[ "${FAIL_UPLOAD:-false}" == true && "$name" == *.tar.gz ]]; then
      exit 1
    fi
    mkdir -p "$MOCK_BLOB_DIR/$(dirname "$name")"
    cp "$file" "$MOCK_BLOB_DIR/$name"
    ;;
  'storage blob list')
    (
      cd "$MOCK_BLOB_DIR"
      find . -type f | sed 's#^\./##' | sort
    )
    ;;
  'storage blob delete')
    rm -f -- "$MOCK_BLOB_DIR/$name"
    ;;
  *)
    exit 1
    ;;
esac
EOF

chmod +x "${MOCK_BIN}/docker" "${MOCK_BIN}/az"
cat >"${MOCK_BIN}/flock" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "${MOCK_BIN}/flock"

run_backup() {
  PATH="${MOCK_BIN}:$PATH" \
    AZURE_STORAGE_ACCOUNT=testaccount \
    AZURE_STORAGE_KEY=testkey \
    AZURE_STORAGE_CONTAINER=itemize-backups \
    BACKUP_KEEP=1 \
    BACKUP_TMP_DIR="$1" \
    BACKUP_LOCK_FILE="$2" \
    BACKUP_PREFIX="${3:-itemize-backup-}" \
    FAIL_UPLOAD="${4:-false}" \
    FAIL_START="${5:-false}" \
    "$PROJECT_ROOT/scripts/backup_azure.sh"
}

mkdir -p "$MOCK_BLOB_DIR"
printf 'old\n' >"$MOCK_BLOB_DIR/itemize-backup-20200101T000000Z.tar.gz"
printf 'old checksum\n' >"$MOCK_BLOB_DIR/itemize-backup-20200101T000000Z.tar.gz.sha256"

SUCCESS_TMP="${TEST_ROOT}/success"
run_backup "$SUCCESS_TMP" "${TEST_ROOT}/success.lock"

ARCHIVES=()
while IFS= read -r archive; do
  [[ -n "$archive" ]] && ARCHIVES+=("$archive")
done < <(find "$MOCK_BLOB_DIR" -maxdepth 1 -name 'itemize-backup-*.tar.gz' | sort)
[[ "${#ARCHIVES[@]}" == 1 ]]
[[ ! -e "$MOCK_BLOB_DIR/itemize-backup-20200101T000000Z.tar.gz" ]]
[[ -e "${ARCHIVES[0]}.sha256" ]]
[[ -z "$(find "$SUCCESS_TMP" -maxdepth 1 -name '*.tar.gz' -print -quit)" ]]
(
  cd "$MOCK_BLOB_DIR"
  sha256sum -c "$(basename "${ARCHIVES[0]}").sha256"
)

EXTRACTED="${TEST_ROOT}/extracted"
mkdir "$EXTRACTED"
tar -xzf "${ARCHIVES[0]}" -C "$EXTRACTED"
[[ -s "$EXTRACTED/database.dump" ]]
[[ -s "$EXTRACTED/media.tar" ]]
grep -q '^archive_format=itemize-azure-backup-v1$' "$EXTRACTED/manifest.txt"
tar -tf "$EXTRACTED/media.tar" | grep -q './images/photo.jpg'

stop_line="$(grep -n 'docker stop' "$MOCK_LOG" | head -1 | cut -d: -f1)"
dump_line="$(grep -n 'docker exec itemize-postgres pg_dump --username' "$MOCK_LOG" | head -1 | cut -d: -f1)"
start_line="$(grep -n 'docker start' "$MOCK_LOG" | head -1 | cut -d: -f1)"
upload_line="$(grep -n 'az storage blob upload' "$MOCK_LOG" | head -1 | cut -d: -f1)"
((stop_line < dump_line))
((dump_line < start_line))
((start_line < upload_line))

: >"$MOCK_LOG"
FAILURE_TMP="${TEST_ROOT}/failure"
if run_backup "$FAILURE_TMP" "${TEST_ROOT}/failure.lock" failed-backup- true; then
  echo "Expected failed Azure upload to return a non-zero status" >&2
  exit 1
fi

grep -q 'docker stop' "$MOCK_LOG"
grep -q 'docker start' "$MOCK_LOG"
find "$FAILURE_TMP" -maxdepth 1 -name 'failed-backup-*.tar.gz' -print -quit |
  grep -q .

START_FAILURE_TMP="${TEST_ROOT}/start-failure"
if run_backup \
  "$START_FAILURE_TMP" \
  "${TEST_ROOT}/start-failure.lock" \
  start-failure- \
  false \
  true; then
  echo "Expected failed app restart to return a non-zero status" >&2
  exit 1
fi

[[ "$(grep -c 'docker start' "$MOCK_LOG")" -ge 2 ]]
find "$START_FAILURE_TMP" -maxdepth 1 -name 'start-failure-*.tar.gz' -print -quit |
  grep -q .

echo "Azure backup tests passed"
