#!/usr/bin/env bash
set -euo pipefail

# Blank input selects GitHub's latest stable release outside Docker's cache.
tag=${1:-}
if [[ -z $tag ]]; then
  tag=$(gh api repos/crawl/crawl/releases/latest --jq '.tag_name')
  [[ $tag =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
    { echo 'Expected a numeric DCSS release tag' >&2; exit 1; }
fi

# Explicit tags may include prereleases. They must fit both Git and the registry.
candidate="$tag-dev-$GITHUB_RUN_ID.$GITHUB_RUN_ATTEMPT"
if ! [[ $tag =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ && ${#candidate} -le 128 ]] ||
    ! git check-ref-format "refs/tags/$tag"; then
  echo 'Expected a registry-compatible DCSS tag' >&2
  exit 1
fi

# Resolve the tag (including annotated tags), never a same-named branch.
commit=$(gh api "repos/crawl/crawl/commits/refs/tags/$tag" --jq .sha)
[[ $commit =~ ^[a-f0-9]{40}$ ]] ||
  { echo 'Expected a full DCSS commit SHA' >&2; exit 1; }

printf 'tag=%s\ncommit=%s\nattempt=%s\n' "$tag" "$commit" "$GITHUB_RUN_ATTEMPT" >> "$GITHUB_OUTPUT"
