#!/usr/bin/env bash
set -euo pipefail

# Go to repo root (stack/)
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

mkdir -p logs

VERBOSE=false
RESET_DB=false
RESET_DB_ONLY=false
SEED_DEV=false
LAN=false
LAN_IP=""
PROXY_ARGS=(start)

usage() {
  echo "Usage: $0 [-v|--verbose] [--lan [IPv4]] [--seed] [--reset-db|--reset-db-only]"
  echo "  -v, --verbose  Stream all output to terminal instead of log files"
  echo "  --lan [IPv4]   Allow other devices on your network (auto-detect IP if omitted)"
  echo "  --seed         Populate deterministic local UI development fixtures"
  echo "  --reset-db     Drop and recreate the dev database (destroys all data)"
  echo "  --reset-db-only  Reset and migrate Postgres, then exit without seeding or starting app services"
  exit 0
}

# Parse arguments
while [[ $# -gt 0 ]]; do
  case "$1" in
    -v|--verbose)
      VERBOSE=true
      shift
      ;;
    --reset-db)
      RESET_DB=true
      shift
      ;;
    --reset-db-only)
      RESET_DB=true
      RESET_DB_ONLY=true
      shift
      ;;
    --seed)
      SEED_DEV=true
      shift
      ;;
    --lan)
      LAN=true
      shift
      if [[ $# -gt 0 && "$1" != -* ]]; then
        LAN_IP="$1"
        shift
      fi
      ;;
    -h|--help)
      usage
      ;;
    *)
      echo "Unknown option: $1"
      usage
      ;;
  esac
done

if $SEED_DEV && $RESET_DB; then
  echo "Error: --seed cannot be combined with --reset-db or --reset-db-only."
  echo "Run the commands separately so destructive reset behavior remains explicit."
  exit 1
fi

pids=()

configure_network() {
  # Only the same-origin proxy needs to accept connections from other devices.
  export HOST=127.0.0.1
  if ! $LAN; then
    return
  fi

  LAN_IP="$(node --input-type=module - "$LAN_IP" <<'NODE'
import { networkInterfaces } from 'node:os';
const addresses = Object.values(networkInterfaces()).flat()
  .filter((entry) => entry && entry.family === 'IPv4' && !entry.internal)
  .map((entry) => entry.address);
const requested = process.argv[2];
const address = requested || addresses[0];
if (!address || !addresses.includes(address)) {
  console.error('Error: --lan requires an IPv4 address assigned to this computer.');
  console.error('Connect to your local network, then use --lan or --lan <local IPv4>.');
  process.exit(1);
}
console.log(address);
NODE
)"
  export BETTER_AUTH_URL="http://$LAN_IP:9090"
  export CORS_ORIGIN="$BETTER_AUTH_URL,http://localhost:9090,http://127.0.0.1:9090"
  export VITE_API_URL=""
  export VITE_GRAPHQL_URL=""
  PROXY_ARGS=(start --lan)
  echo "LAN access: $BETTER_AUTH_URL"
  echo "Native API: $BETTER_AUTH_URL/graphql (auth: $BETTER_AUTH_URL/api/auth)"
  echo "Warning: HTTP development access is exposed to your network. Use a trusted network only."
}

preflight_seed() {
  if ! $SEED_DEV; then
    return
  fi

  export DATABASE_URL="postgresql://itemize:itemize@localhost:5432/itemize"
  echo "Validating development fixture target..."
  NODE_ENV="${NODE_ENV:-development}" \
    pnpm --dir itemize-graphql db:seed:dev -- --preflight
}

# Reset the database by dropping and recreating the volume
reset_db() {
  echo "Resetting dev database..."

  # Compose owns the dev volume name, including any project-name override.
  docker compose -f docker-compose.dev-postgres.yml down --volumes

  echo "Database reset complete. It will be recreated on next start."
}

# Start Postgres if not running
start_postgres() {
  if ! docker ps --format '{{.Names}}' | grep -q '^itemize-postgres-dev$'; then
    echo "Starting Postgres..."
    docker compose -f docker-compose.dev-postgres.yml up -d

    # Wait for healthy
    echo "Waiting for Postgres to be ready..."
    until docker exec itemize-postgres-dev pg_isready -U itemize >/dev/null 2>&1; do
      sleep 1
    done
    echo "Postgres is ready."
  else
    echo "Postgres is already running."
  fi

  # Migrations own search extensions and indexes for fresh and existing volumes.
  echo "Running database migrations..."
  export DATABASE_URL="postgresql://itemize:itemize@localhost:5432/itemize"
  (cd itemize-graphql && pnpm db:migrate)

  if $SEED_DEV; then
    echo "Seeding local UI development fixtures..."
    NODE_ENV="${NODE_ENV:-development}" \
      pnpm --dir itemize-graphql db:seed:dev
  fi
}

start_services() {
  # Ensure Postgres is running first
  start_postgres

  # Export DATABASE_URL for all services
  export DATABASE_URL="postgresql://itemize:itemize@localhost:5432/itemize"

  if $VERBOSE; then
    echo "Starting services (verbose mode - output streamed to terminal)..."
    echo

    (cd itemize-graphql && pnpm dev 2>&1 | sed 's/^/[graphql] /') &
    pids+=($!)

    (cd itemize-web && pnpm dev 2>&1 | sed 's/^/[web] /') &
    pids+=($!)

    (cd itemize-web && npx graphql-codegen --config codegen.ts --watch 2>&1 | sed 's/^/[codegen] /') &
    pids+=($!)

    "$ROOT_DIR/scripts/dev-proxy.sh" "${PROXY_ARGS[@]}" 2>&1 | sed 's/^/[proxy] /'
  else
    echo "Starting itemize-graphql dev..."
    (cd itemize-graphql && pnpm dev >"$ROOT_DIR/logs/graphql.dev.log" 2>&1) &
    pids+=($!)

    echo "Starting itemize-web dev..."
    (cd itemize-web && pnpm dev >"$ROOT_DIR/logs/web.dev.log" 2>&1) &
    pids+=($!)

    echo "Starting graphql-codegen watcher..."
    (cd itemize-web && npx graphql-codegen --config codegen.ts --watch >"$ROOT_DIR/logs/codegen.log" 2>&1) &
    pids+=($!)

    echo "Starting dev-proxy..."
    "$ROOT_DIR/scripts/dev-proxy.sh" "${PROXY_ARGS[@]}" >"$ROOT_DIR/logs/dev-proxy.log" 2>&1

    echo
    echo "Started processes: ${pids[*]}"
    echo "Logs in ./logs/*.log"
  fi
}

cleanup() {
  echo
  echo "Shutting down dev processes..."

  # Stop nginx proxy explicitly
  echo "  Stopping dev-proxy (nginx)..."
  "$ROOT_DIR/scripts/dev-proxy.sh" stop 2>/dev/null || true

  for pid in "${pids[@]}"; do
    if kill -0 "$pid" 2>/dev/null; then
      echo "  Killing PID $pid"
      kill "$pid" 2>/dev/null || true
    fi
  done

  # Wait for them to exit
  for pid in "${pids[@]}"; do
    wait "$pid" 2>/dev/null || true
  done

  # Note: We don't stop Postgres on cleanup - it's useful to keep running
  # for subsequent dev sessions. Stop manually with:
  #   docker compose -f docker-compose.postgres.yml down

  echo "All dev processes stopped."
  exit 0
}

trap cleanup INT TERM

preflight_seed

# Reset DB if requested
if $RESET_DB; then
  reset_db
fi

if $RESET_DB_ONLY; then
  start_postgres
  echo "Dev database reset and migrated. No fixtures seeded or app services started."
  exit 0
fi

configure_network
start_services

# Keep this terminal open as long as children are running
wait
