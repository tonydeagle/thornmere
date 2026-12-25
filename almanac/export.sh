#!/usr/bin/env bash
# Copy the committed plugin into a clone of its own repository. Commits nothing.
set -euo pipefail
target=$(cd -- "${1:?Usage: export.sh <clone of omarchy-thornmere-almanac>}" && pwd)
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
plugin=almanac/tonydeagle.thornmere
[[ -d $target/.git ]] || { echo "$target is not a git repository" >&2; exit 1; }
[[ -z $(git -C "$target" status --porcelain) ]] || { echo "$target has uncommitted changes" >&2; exit 1; }
[[ -z $(git status --porcelain -- "$plugin") ]] || { echo "Commit $plugin first" >&2; exit 1; }
# The clone is clean, so git still has everything this replaces.
git -C "$target" ls-files -z | (cd -- "$target" && xargs -0r rm -f --)
git archive "HEAD:$plugin" | tar -x -C "$target"
git -C "$target" status --short
