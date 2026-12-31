#!/usr/bin/env bash
# Proposes the next release tag for the current commit of this fork:
#   v.<upstream_version>+<upstream_short_sha>-fw-<fieldwire_patch_version>
# Changes no branches, tags or files. Expects tags to be fetched already.
set -euo pipefail

UPSTREAM="https://github.com/zeux/meshoptimizer.git"

last=$(git tag --list 'v.*-fw-*' --merged HEAD --sort=-creatordate | head -n 1)
[[ -n "$last" ]] || { echo "ERROR: no previous v.*-fw-* tag found" >&2; exit 1; }

# Upstream base = the newest upstream commit this branch contains, and the
# version its header declares, e.g. "210 /* 0.21 */".
sha=""; version=""
# --no-tags keeps upstream's own tags out of this clone
if git fetch --quiet --no-tags "$UPSTREAM" master 2>/dev/null; then
  if base=$(git merge-base HEAD FETCH_HEAD); then
    sha="${base:0:7}"
    version=$(git show "$base:src/meshoptimizer.h" \
      | sed -nE 's/^#define MESHOPTIMIZER_VERSION .*\/\* *([0-9.]+) *\*\/.*/\1/p')
  fi
fi

if [[ -n "$sha" && -n "$version" ]]; then
  source="detected from upstream"
  prefix="v.${version}+${sha}-fw-"
else
  source="upstream not detected, reusing the last tag's"
  prefix="${last%-fw-*}-fw-"
fi

# Next minor for this base (1.4 -> 1.5, 1.9 -> 1.10), or 1.0 for a new base
newest=$(git tag --list "${prefix}*" --sort=-v:refname | head -n 1)
if [[ -n "$newest" ]]; then
  IFS=. read -r major minor _ <<< "${newest#"$prefix"}"
  patch="${major}.$((minor + 1))"
else
  patch="1.0"
fi

echo "LAST_TAG: $last"
echo "UPSTREAM_BASE: ${prefix%-fw-} ($source)"
echo "PROPOSED_TAG: ${prefix}${patch}"
echo "COMMITS_SINCE_LAST_TAG: $(git rev-list --count "$last..HEAD")"
git log --no-merges --format='  %h %s' "$last..HEAD"
