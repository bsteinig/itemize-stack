#!/usr/bin/env bash
set -euo pipefail

# Go to repo root (stack/)
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

mkdir -p logs

pids=()

start_services() {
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
  ("$ROOT_DIR/scripts/dev-proxy.sh" start >"$ROOT_DIR/logs/dev-proxy.log" 2>&1) &
  pids+=($!)

  echo
  echo "Started processes: ${pids[*]}"
  echo "Logs in ./logs/*.log"
}

cleanup() {
  echo
  echo "Shutting down dev processes..."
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
