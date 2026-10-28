#!/usr/bin/env bash
# Tag an Itemize release after preflight checks. Pushing the tag makes CI
# publish the image (moving `latest`) and create the GitHub Release.
# See docs/releasing.md.
#
# Usage: scripts/release.sh <version> [--dry-run]
#   e.g. scripts/release.sh 1.0.0-beta.2 --dry-run
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE

usage() { echo "Usage: scripts/release.sh <version> [--dry-run]" >&2; exit 2; }
fail() { echo "release: $*" >&2; exit 1; }

version=""
dry_run=false
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=true ;;
    -*) usage ;;
    *) [[ -z "$version" ]] || usage; version="${arg#v}" ;;
  esac
done
[[ -n "$version" ]] || usage
tag="v$version"
tag_pattern='v[0-9]*.[0-9]*.[0-9]*'

echo "Fetching origin..."
git fetch --quiet --tags origin main

branch="$(git symbolic-ref --quiet --short HEAD || true)"
[[ "$branch" == "main" ]] || fail "check out main (currently ${branch:-detached HEAD})"
[[ -z "$(git status --porcelain)" ]] || fail "working tree or submodules have uncommitted changes"
[[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] ||
  fail "main is not identical to origin/main; pull or push first"
if git rev-parse --quiet --verify "refs/tags/$tag" >/dev/null ||
  [[ -n "$(git ls-remote --tags origin "refs/tags/$tag")" ]]; then
  fail "tag $tag already exists"
fi

previous="$(git describe --tags --abbrev=0 --match "$tag_pattern" 2>/dev/null || true)"
node scripts/release-notes.mjs check "$version" ${previous:+--after "${previous#v}"} >/dev/null

# The image is built from the pinned submodule commits; they must be on each
# submodule's main so the release is reproducible.
for sub in itemize-graphql itemize-web; do
  sha="$(git rev-parse "HEAD:$sub")"
  git -C "$sub" fetch --quiet origin main ||
    fail "cannot fetch $sub; run 'git submodule update --init $sub'"
  git -C "$sub" merge-base --is-ancestor "$sha" FETCH_HEAD ||
    fail "$sub is pinned to ${sha:0:7}, which is not on its origin/main"
done

echo
echo "Release   $tag$([[ "$version" == *-* ]] && echo " (prerelease)")"
echo "Previous  ${previous:-none}"
echo "Notes     $(node scripts/release-notes.mjs title "$version")"
echo "Stack     $(git log -1 --format='%h %s')"
for sub in itemize-graphql itemize-web; do
  printf '%-9s %s\n' "${sub#itemize-}" "$(git -C "$sub" log -1 --format='%h %s' "$(git rev-parse "HEAD:$sub")")"
done
echo
echo "Changes since ${previous:-the beginning}:"
scripts/changes-since-release.sh | sed 's/^/  /' | head -40 || true
echo

if $dry_run; then
  echo "Dry run: all checks passed; no tag created."
  exit 0
fi

read -r -p "Create and push $tag? This publishes the image as 'latest'. [y/N] " answer
[[ "$answer" == "y" || "$answer" == "Y" ]] || fail "aborted"

git tag -a "$tag" -m "Itemize $version"
git push origin "refs/tags/$tag"
echo "Pushed $tag. Follow the build: gh run list --workflow ci-cd.yml --limit 1"
