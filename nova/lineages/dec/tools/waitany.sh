#!/bin/sh
# Blocks until one of the given runs is finished (or the time limit passes), then prints the
# result lines of every finished run that was not reported before (state kept in tmp/reported).
# usage: waitany.sh <seconds> <run_id>...
LAB=/path/to/ffmpeg-nova-lab
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SEEN="$HERE/tmp/reported"
mkdir -p "$HERE/tmp"; touch "$SEEN"
limit=$1; shift
t=0
while :; do
  found=0
  for r in "$@"; do
    grep -qx "$r" "$SEEN" && continue
    if grep -q '"done"' "$LAB/data/runs/$r/status.json" 2>/dev/null; then
      found=1
      echo "$r" >> "$SEEN"
      echo "===== $r"
      grep -v "waiting for the shared queue\|^\[heavy\]" "$LAB/data/runs/$r/run.log"
    fi
  done
  [ "$found" = 1 ] && break
  [ "$t" -ge "$limit" ] && { echo "(nothing finished in ${limit}s; $(date +%H:%M:%S))"; break; }
  /bin/sleep 5; t=$((t+5))
done
pending=""
for r in "$@"; do grep -qx "$r" "$SEEN" || pending="$pending $r"; done
echo "pending:$pending"
