#!/usr/bin/env bash
# Print the version and commit to bake into the unified image, as GitHub Actions
# outputs (`version=...` and `commit=...`). See docs/releasing.md.
#
#   Release tag v1.0.0-beta.1          -> 1.0.0-beta.1
#   3 commits after v1.0.0-beta.1      -> 1.0.0-beta.1+3.gabc1234
#   No release tag in history          -> 0.0.0+gabc1234
#
# Requires full history and tags (actions/checkout with fetch-depth: 0).
# Usage: scripts/ci/image-version.sh >> "$GITHUB_OUTPUT"
set -euo pipefail

commit="$(git rev-parse HEAD)"
short="$(git rev-parse --short=7 HEAD)"
tag_pattern='v[0-9]*.[0-9]*.[0-9]*'

if [[ "${GITHUB_REF_TYPE:-}" == "tag" && "${GITHUB_REF_NAME:-}" == v[0-9]* ]]; then
  version="${GITHUB_REF_NAME#v}"
elif described="$(git describe --tags --long --abbrev=7 --match "$tag_pattern" 2>/dev/null)"; then
  # v1.0.0-beta.1-3-gabc1234: split off the trailing -<count>-g<sha>.
  rest="${described%-*}"
  count="${rest##*-}"
  tag="${rest%-*}"
  if [[ "$count" == "0" ]]; then
    version="${tag#v}"
  else
    version="${tag#v}+${count}.g${short}"
  fi
else
  version="0.0.0+g${short}"
fi

echo "version=$version"
echo "commit=$commit"
