#!/usr/bin/env bash
set -euo pipefail

# Use GitHub's stable release selection, outside Docker's layer cache.
tag=$(gh api repos/crawl/crawl/releases/latest --jq '.tag_name')
[[ $tag =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
  { echo 'Expected a numeric DCSS release tag' >&2; exit 1; }

# Resolve the tag (including annotated tags), never a same-named branch.
commit=$(gh api "repos/crawl/crawl/commits/refs/tags/$tag" --jq .sha)
[[ $commit =~ ^[a-f0-9]{40}$ ]] ||
  { echo 'Expected a full DCSS commit SHA' >&2; exit 1; }

printf 'tag=%s\ncommit=%s\n' "$tag" "$commit" >> "$GITHUB_OUTPUT"
