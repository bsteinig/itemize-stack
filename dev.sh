#!/usr/bin/env bash
set -euo pipefail

# Go to repo root (stack/)
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

mkdir -p logs

VERBOSE=false

usage() {
  echo "Usage: $0 [-v|--verbose]"
  echo "  -v, --verbose  Stream all output to terminal instead of log files"
  exit 0
}

# Parse arguments
while [[ $# -gt 0 ]]; do
  case "$1" in
    -v|--verbose)
      VERBOSE=true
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

pids=()

start_services() {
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

  echo "All dev processes stopped."
  exit 0
}

trap cleanup INT TERM

start_services

# Keep this terminal open as long as children are running
wait
