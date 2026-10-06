#!/usr/bin/env bash
# Run every local quality gate for the stack: both packages' full checks
# (format, lint, typecheck, tests, PostgreSQL suites) and the schema drift check.
#
# Usage: scripts/check.sh [--quick]
#   --quick  format, lint, and typecheck only
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

target=verify
if [ "${1:-}" = "--quick" ]; then
  target=check
fi

for pkg in itemize-graphql itemize-web; do
  echo "==> $pkg: pnpm $target"
  pnpm --dir "$ROOT_DIR/$pkg" -s "$target"
done

echo "==> schema drift"
"$ROOT_DIR/scripts/check-schema-drift.sh"

echo "All checks passed."
