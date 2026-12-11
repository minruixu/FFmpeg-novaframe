#!/bin/sh
# Wait until one of the given runs that is not yet marked as seen has finished, print its log, and exit.
# Usage: watch_runs.sh <max seconds> <run_id> [<run_id> ...]
# Seen runs are remembered in nova/lineages/core/tmp/seen-runs (not committed).
RUNS=/path/to/ffmpeg-nova-lab/data/runs
SEEN="$(cd "$(dirname "$0")/.." && pwd)/tmp/seen-runs"
touch "$SEEN"
MAX="$1"; shift
T=0
while [ "$T" -lt "$MAX" ]; do
  for r in "$@"; do
    grep -qx "$r" "$SEEN" && continue
    if grep -q '"done"' "$RUNS/$r/status.json" 2>/dev/null; then
      echo "$r" >> "$SEEN"
      echo "=== $r finished at $(date +%H:%M:%S)"
      grep -v "waiting for the shared queue" "$RUNS/$r/run.log" | grep -v "heavy\] "
      exit 0
    fi
  done
  T=$((T + 5))
  /bin/sleep 5
done
echo "no new run finished within $MAX s ($(date +%H:%M:%S))"
