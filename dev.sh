#!/usr/bin/env bash
set -euo pipefail

# Go to repo root (stack/)
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

mkdir -p logs

VERBOSE=false
RESET_DB=false
SEED_DEV=false

usage() {
  echo "Usage: $0 [-v|--verbose] [--seed] [--reset-db]"
  echo "  -v, --verbose  Stream all output to terminal instead of log files"
  echo "  --seed         Populate deterministic local UI development fixtures"
  echo "  --reset-db     Drop and recreate the dev database (destroys all data)"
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
    --seed)
      SEED_DEV=true
      shift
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
  echo "Error: --seed cannot be combined with --reset-db."
  echo "Run the commands separately so destructive reset behavior remains explicit."
  exit 1
fi

pids=()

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
  
  # Stop postgres if running
  if docker ps --format '{{.Names}}' | grep -q '^itemize-postgres-dev$'; then
    echo "Stopping Postgres container..."
    docker compose -f docker-compose.dev-postgres.yml down
  fi
  
  # Remove the volume
  if docker volume ls --format '{{.Name}}' | grep -q '^itemize-stack_postgres-dev-data$'; then
    echo "Removing database volume..."
    docker volume rm itemize-stack_postgres-dev-data
  fi
  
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

  # Ensure search extensions & indexes exist (idempotent)
  # The Docker entrypoint only runs init scripts on first volume creation,
  # so we always apply this to cover existing volumes.
  echo "Ensuring Postgres extensions and search infrastructure..."
  docker exec itemize-postgres-dev psql -U itemize -d itemize \
    -f /docker-entrypoint-initdb.d/init-extensions.sql >/dev/null 2>&1 || {
    echo "Warning: init-extensions.sql had errors (pg_textsearch unavailable is expected on PG < 17)"
  }

  # Run migrations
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

    "$ROOT_DIR/scripts/dev-proxy.sh" start 2>&1 | sed 's/^/[proxy] /'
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
    "$ROOT_DIR/scripts/dev-proxy.sh" start >"$ROOT_DIR/logs/dev-proxy.log" 2>&1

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

start_services

# Keep this terminal open as long as children are running
wait
