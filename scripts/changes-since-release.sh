#!/usr/bin/env bash
# List commits in the stack and its image submodules since a release, to help
# write the next release-notes entry. See docs/releasing.md.
#
# Usage: scripts/changes-since-release.sh [from-ref] [to-ref]
#   from-ref defaults to the latest v*.*.* tag reachable from to-ref.
#   to-ref defaults to HEAD.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE

to="${2:-HEAD}"
from="${1:-$(git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*' "$to" 2>/dev/null || true)}"
format='- %s (%h, %an)'

if [[ -z "$from" ]]; then
  echo "No release tag found; listing all history up to $to." >&2
fi
range="${from:+$from..}$to"

echo "## itemize-stack ($range)"
git log --no-merges --format="$format" "$range"

for sub in itemize-graphql itemize-web; do
  new="$(git rev-parse "$to:$sub")"
  old="$( [[ -n "$from" ]] && git rev-parse "$from:$sub" || true )"
  echo
  echo "## $sub (${old:+${old:0:7}..}${new:0:7})"
  if ! git -C "$sub" cat-file -e "$new^{commit}" 2>/dev/null ||
    { [[ -n "$old" ]] && ! git -C "$sub" cat-file -e "$old^{commit}" 2>/dev/null; }; then
    echo "Missing commits; run 'git submodule update --init $sub' and 'git -C $sub fetch origin'." >&2
    exit 1
  fi
  git -C "$sub" log --no-merges --format="$format" "${old:+$old..}$new"
done
