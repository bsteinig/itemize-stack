#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$(mktemp -d)"
export DEV_TEST_LOG="$TEST_DIR/commands.log"

cleanup() {
  rm -f "$TEST_DIR/bin/docker" "$TEST_DIR/bin/pnpm" "$TEST_DIR/bin/npx" \
    "$TEST_DIR/bin/nginx" "$TEST_DIR/bin/lsof" "$DEV_TEST_LOG" "$TEST_DIR/output.log" \
    "$TEST_DIR/dev.sh" "$TEST_DIR/scripts/dev-proxy.sh" "$TEST_DIR/gateway/nginx.dev.conf" \
    "$TEST_DIR/logs/nginx-dev.conf" "$TEST_DIR/logs/nginx-dev.pid" \
    "$TEST_DIR/logs/graphql.dev.log" "$TEST_DIR/logs/web.dev.log" \
    "$TEST_DIR/logs/codegen.log" "$TEST_DIR/logs/dev-proxy.log"
  rmdir "$TEST_DIR/bin" "$TEST_DIR/scripts" "$TEST_DIR/gateway" "$TEST_DIR/logs" \
    "$TEST_DIR/itemize-graphql" "$TEST_DIR/itemize-web" "$TEST_DIR"
}
trap cleanup EXIT

# Copy the orchestration into an isolated fixture so no live proxy or logs are touched.
mkdir -p "$TEST_DIR"/{bin,scripts,gateway,logs,itemize-graphql,itemize-web}
cp "$ROOT_DIR/dev.sh" "$TEST_DIR/dev.sh"
cp "$ROOT_DIR/scripts/dev-proxy.sh" "$TEST_DIR/scripts/dev-proxy.sh"
cp "$ROOT_DIR/gateway/nginx.dev.conf" "$TEST_DIR/gateway/nginx.dev.conf"

cat >"$TEST_DIR/bin/docker" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'docker %s\n' "$*" >>"$DEV_TEST_LOG"
[[ "$*" == "ps --format {{.Names}}" ]]
echo itemize-postgres-dev
MOCK

cat >"$TEST_DIR/bin/pnpm" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'pnpm %s %s host=%s auth=%s origins=%s api=%s graphql=%s\n' \
  "${PWD##*/}" "$*" "${HOST:-}" "${BETTER_AUTH_URL:-}" "${CORS_ORIGIN:-}" \
  "${VITE_API_URL-unset}" "${VITE_GRAPHQL_URL-unset}" >>"$DEV_TEST_LOG"
[[ "$*" == "dev" || "$*" == "db:migrate" ]]
MOCK

cat >"$TEST_DIR/bin/npx" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ "$*" == "graphql-codegen --config codegen.ts --watch" ]]
MOCK

cat >"$TEST_DIR/bin/nginx" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
while [[ $# -gt 0 ]]; do
  case "$1" in
    -c) config="$2"; shift 2 ;;
    -g) pid_file="${2#pid }"; pid_file="${pid_file%;}"; shift 2 ;;
    -p) shift 2 ;;
    *) exit 1 ;;
  esac
done
grep 'listen ' "$config" >>"$DEV_TEST_LOG"
# The caller is alive for its startup check; no server is launched.
echo "$PPID" >"$pid_file"
MOCK

cat >"$TEST_DIR/bin/lsof" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
chmod +x "$TEST_DIR"/bin/* "$TEST_DIR/scripts/dev-proxy.sh"
export PATH="$TEST_DIR/bin:$PATH"
export BETTER_AUTH_URL=http://localhost:9090 CORS_ORIGIN=http://localhost:9090
export VITE_API_URL=http://localhost:3000 VITE_GRAPHQL_URL=http://localhost:3000/graphql

run_dev() {
  local expected_status="$1"
  shift
  : >"$DEV_TEST_LOG"
  rm -f "$TEST_DIR/logs/nginx-dev.pid"
  local status=0
  bash "$TEST_DIR/dev.sh" "$@" >"$TEST_DIR/output.log" 2>&1 || status=$?
  if [[ "$status" -ne "$expected_status" ]]; then
    cat "$TEST_DIR/output.log" >&2
    cat "$TEST_DIR/logs/dev-proxy.log" >&2
    echo "Expected exit $expected_status, received $status for: $*" >&2
    exit 1
  fi
}

run_dev 0
grep -Fq 'listen 127.0.0.1:9090;' "$DEV_TEST_LOG"
grep -Fq 'pnpm itemize-graphql dev host=127.0.0.1 auth=http://localhost:9090' "$DEV_TEST_LOG"
grep -Fq 'api=http://localhost:3000 graphql=http://localhost:3000/graphql' "$DEV_TEST_LOG"

run_dev 1 --lan not-an-ip
[[ ! -s "$DEV_TEST_LOG" ]]
grep -Fq 'requires an IPv4 address assigned to this computer' "$TEST_DIR/output.log"

lan_ip="$(node --input-type=module -e '
import { networkInterfaces } from "node:os";
console.log(Object.values(networkInterfaces()).flat().find(
  (entry) => entry && entry.family === "IPv4" && !entry.internal
)?.address || "");
')"
if [[ -z "$lan_ip" ]]; then
  echo "LAN startup checks require a connected IPv4 interface." >&2
  exit 1
fi

for mode in auto explicit verbose; do
  case "$mode" in
    auto) run_dev 0 --lan ;;
    explicit) run_dev 0 --lan "$lan_ip" ;;
    verbose) run_dev 0 -v --lan "$lan_ip" ;;
  esac
  grep -Fq "LAN access: http://$lan_ip:9090" "$TEST_DIR/output.log"
  grep -Fq 'listen 0.0.0.0:9090;' "$DEV_TEST_LOG"
  for package in itemize-graphql itemize-web; do
    grep -Fxq "pnpm $package dev host=127.0.0.1 auth=http://$lan_ip:9090 origins=http://$lan_ip:9090,http://localhost:9090,http://127.0.0.1:9090 api= graphql=" "$DEV_TEST_LOG"
  done
  grep -Fq 'listen 127.0.0.1:9090;' "$TEST_DIR/gateway/nginx.dev.conf"
done

# An existing proxy must not be reported as successfully switched to LAN mode.
echo "$$" >"$TEST_DIR/logs/nginx-dev.pid"
status=0
bash "$TEST_DIR/scripts/dev-proxy.sh" start --lan >"$TEST_DIR/output.log" 2>&1 || status=$?
[[ "$status" -eq 1 ]]
grep -Fq 'Stop it before changing network mode.' "$TEST_DIR/output.log"

echo "Development network tests passed (isolated fixture; no services started)."
