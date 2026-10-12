#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$(mktemp -d)"
export DEV_TEST_LOG="$TEST_DIR/commands.log"

cleanup() {
  rm -f "$TEST_DIR/docker" "$TEST_DIR/pnpm" "$DEV_TEST_LOG" "$TEST_DIR/output.log"
  rmdir "$TEST_DIR"
}
trap cleanup EXIT

# Mock every external command the database-only path may run.
cat >"$TEST_DIR/docker" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'docker %s\n' "$*" >>"$DEV_TEST_LOG"
case "$*" in
  "compose -f docker-compose.dev-postgres.yml down --volumes")
    exit "${DEV_TEST_RESET_STATUS:-0}"
    ;;
  "ps --format {{.Names}}")
    exit 0
    ;;
  "compose -f docker-compose.dev-postgres.yml up -d" | \
  "exec itemize-postgres-dev pg_isready -U itemize")
    exit 0
    ;;
  *)
    echo "Unexpected Docker invocation: $*" >&2
    exit 1
    ;;
esac
MOCK

cat >"$TEST_DIR/pnpm" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'pnpm %s\n' "$*" >>"$DEV_TEST_LOG"
if [[ "$*" != "db:migrate" ]]; then
  echo "Unexpected pnpm invocation: $*" >&2
  exit 1
fi
exit "${DEV_TEST_MIGRATE_STATUS:-0}"
MOCK
chmod +x "$TEST_DIR/docker" "$TEST_DIR/pnpm"
export PATH="$TEST_DIR:$PATH"

run_dev() {
  local expected_status="$1"
  shift
  : >"$DEV_TEST_LOG"
  local status=0
  bash "$ROOT_DIR/dev.sh" "$@" >"$TEST_DIR/output.log" 2>&1 || status=$?
  if [[ "$status" -ne "$expected_status" ]]; then
    cat "$TEST_DIR/output.log" >&2
    echo "Expected exit $expected_status, received $status for: $*" >&2
    exit 1
  fi
}

assert_command() {
  if ! grep -Fxq "$1" "$DEV_TEST_LOG"; then
    echo "Missing command: $1" >&2
    cat "$DEV_TEST_LOG" >&2
    exit 1
  fi
}

assert_no_command() {
  if grep -Fq "$1" "$DEV_TEST_LOG"; then
    echo "Unexpected command matching: $1" >&2
    cat "$DEV_TEST_LOG" >&2
    exit 1
  fi
}

run_dev 0 --reset-db-only
expected_commands="$(printf '%s\n' \
  'docker compose -f docker-compose.dev-postgres.yml down --volumes' \
  'docker ps --format {{.Names}}' \
  'docker compose -f docker-compose.dev-postgres.yml up -d' \
  'docker exec itemize-postgres-dev pg_isready -U itemize' \
  'pnpm db:migrate')"
if [[ "$(cat "$DEV_TEST_LOG")" != "$expected_commands" ]]; then
  echo "Reset-only must wipe, recreate, check readiness, and migrate in that order only." >&2
  cat "$DEV_TEST_LOG" >&2
  exit 1
fi
grep -Fq 'No fixtures seeded or app services started.' "$TEST_DIR/output.log"

run_dev 0 -v --reset-db-only
assert_command 'pnpm db:migrate'
assert_no_command 'db:seed'

for reset_flag in --reset-db --reset-db-only; do
  run_dev 1 "$reset_flag" --seed
  [[ ! -s "$DEV_TEST_LOG" ]]
done

export DEV_TEST_RESET_STATUS=43
run_dev 43 --reset-db-only
assert_no_command 'up -d'
assert_no_command 'pnpm'
unset DEV_TEST_RESET_STATUS

export DEV_TEST_MIGRATE_STATUS=42
run_dev 42 --reset-db-only
assert_command 'pnpm db:migrate'
if grep -Fq 'Dev database reset and migrated.' "$TEST_DIR/output.log"; then
  echo "Failed migrations must not report success." >&2
  exit 1
fi

# Stop at migrations so the normal startup path never launches real app services.
run_dev 42
assert_no_command 'down'
assert_no_command 'volume'
assert_command 'pnpm db:migrate'

run_dev 42 --reset-db
assert_command 'docker compose -f docker-compose.dev-postgres.yml down --volumes'
assert_command 'pnpm db:migrate'

echo "dev.sh database reset tests passed (mock commands only)."
