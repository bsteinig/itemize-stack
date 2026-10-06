#!/usr/bin/env bash
# Verify that itemize-web's committed GraphQL artifacts match the itemize-graphql schema.
#
# Generates into a temporary directory and compares, so the working tree is never
# modified. Fails when the artifacts are stale or have uncommitted changes.
#
# Usage: scripts/check-schema-drift.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WEB_DIR="$ROOT_DIR/itemize-web"
API_DIR="$ROOT_DIR/itemize-graphql"

# An inherited GIT_DIR/GIT_INDEX_FILE (e.g. from a git hook or alias) would
# redirect the git commands below to the wrong repository.
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE

ARTIFACTS=(schema.graphql src/graphql)

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

pnpm --dir "$API_DIR" -s schema:print "$tmp/schema.in.graphql"
(
  cd "$WEB_DIR"
  CODEGEN_SCHEMA="$tmp/schema.in.graphql" CODEGEN_OUT_DIR="$tmp/out" \
    pnpm exec graphql-codegen --config codegen.ts >"$tmp/codegen.log" 2>&1
) || {
  cat "$tmp/codegen.log"
  echo "Schema drift check: graphql-codegen failed." >&2
  exit 1
}

stale=0
diff -r "$tmp/out/src/graphql" "$WEB_DIR/src/graphql" >"$tmp/diff" 2>&1 || stale=1
diff "$tmp/out/schema.graphql" "$WEB_DIR/schema.graphql" >>"$tmp/diff" 2>&1 || stale=1

if [ "$stale" -ne 0 ]; then
  head -50 "$tmp/diff"
  cat >&2 <<'EOF'

Schema drift check failed: itemize-web GraphQL artifacts do not match the backend schema.
Regenerate them (the ./dev.sh codegen watcher does this automatically), then commit
itemize-web/schema.graphql and itemize-web/src/graphql/.
EOF
  exit 1
fi

uncommitted="$(git -C "$WEB_DIR" status --porcelain -- "${ARTIFACTS[@]}")"
if [ -n "$uncommitted" ]; then
  echo "$uncommitted"
  echo "Schema drift check failed: regenerated itemize-web GraphQL artifacts are not committed." >&2
  exit 1
fi

echo "Schema drift check passed."
