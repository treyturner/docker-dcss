#!/usr/bin/env bash
set -euo pipefail

ref=${1:-}
if [[ -z $ref ]]; then
  # A new patch on an older branch need not be the newest game version.
  ref=$(gh api --paginate 'repos/crawl/crawl/releases?per_page=100' \
    --jq '.[] | select(.draft == false and .prerelease == false) | .tag_name' |
    grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1)
fi

if ! [[ $ref =~ ^[a-zA-Z0-9_][a-zA-Z0-9_./-]*$ ]] ||
    ! git check-ref-format "refs/tags/$ref"; then
  echo 'Expected a DCSS tag, branch or full commit' >&2
  exit 1
fi

# Branches and commits are qualification-only, even at a released commit.
publish=false
if [[ $ref =~ ^[a-f0-9]{40}$ ]]; then
  source=$ref
elif [[ $ref == refs/heads/* ]]; then
  source=$ref
else
  source="refs/tags/$ref"
  if ! [[ $ref =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    refs=$(git ls-remote --refs https://github.com/crawl/crawl.git "$source" "refs/heads/$ref")
    if ! grep -Fq $'\t'"$source" <<< "$refs"; then source="refs/heads/$ref"; fi
  fi
fi
commit=$(gh api "repos/crawl/crawl/commits/$source" --jq .sha)
[[ $commit =~ ^[a-f0-9]{40}$ ]] || { echo 'Expected a full DCSS commit SHA' >&2; exit 1; }

if [[ $source == refs/tags/* ]]; then
  tag=$ref
  candidate="$tag-dev-$GITHUB_RUN_ID.$GITHUB_RUN_ATTEMPT"
  [[ $tag != */* && ${#candidate} -le 128 && ! $tag =~ ^ref-[0-9a-f]{40}$ ]] ||
    { echo 'Expected a registry-compatible DCSS tag' >&2; exit 1; }
  publish=true
else
  if [[ $source != refs/heads/* && $source != "$commit" ]]; then exit 1; fi
  tag=ref-$commit
fi

printf 'tag=%s\ncommit=%s\nattempt=%s\npublish=%s\n' \
  "$tag" "$commit" "$GITHUB_RUN_ATTEMPT" "$publish" >> "$GITHUB_OUTPUT"
