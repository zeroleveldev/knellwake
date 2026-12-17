#!/usr/bin/env bash
# Publish the committed state of main to the public repo as one snapshot commit, leaving private notes out.
# Usage: tools/publish.sh "message"
set -euo pipefail
cd "$(dirname "$0")/.."
PRIVATE=(docs/MASTER_PROMPT.md)
git fetch -q public 2>/dev/null || true
export GIT_INDEX_FILE=$(mktemp -u)
trap 'rm -f "$GIT_INDEX_FILE"' EXIT
git read-tree HEAD
git rm -q --cached --ignore-unmatch "${PRIVATE[@]}"
tree=$(git write-tree)
parent=$(git rev-parse -q --verify refs/remotes/public/main || true)
commit=$(git commit-tree "$tree" ${parent:+-p "$parent"} -m "$1" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>")
if git ls-tree -r --name-only "$commit" | grep -qxF "${PRIVATE[0]}"; then echo "private file in snapshot" >&2; exit 1; fi
git push public "$commit:refs/heads/main"
