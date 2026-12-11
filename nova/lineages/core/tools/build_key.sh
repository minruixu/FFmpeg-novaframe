#!/bin/sh
# Print the evaluator's build key (first 16 hex digits of the tree hash without nova/lineages and nova/recipes)
# of a commit, or of the working tree when called with "worktree". Usage: build_key.sh [<commit>|worktree]
# Same computation as snapshot() in LAB/harness/eval.ts; touches only a temporary index file.
set -eu
WT="$(cd "$(dirname "$0")/../../../.." && pwd)"
IDX="$WT/nova/lineages/core/tmp/index-buildkey.$$"
export GIT_INDEX_FILE="$IDX"
if [ "${1:-worktree}" = "worktree" ]; then
  git -C "$WT" read-tree HEAD
  git -C "$WT" add -A .
else
  git -C "$WT" read-tree "$1"
fi
git -C "$WT" rm -r -q -f --cached --ignore-unmatch nova/lineages nova/recipes
git -C "$WT" write-tree | cut -c1-16
rm -f "$IDX"
