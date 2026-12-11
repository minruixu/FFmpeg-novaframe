#!/bin/sh
# waitrun.sh <run_id> [max_seconds]: block until LAB/data/runs/<run_id>/result.json exists or the
# time is up, then print how many runs are still ahead of it in the queue. Reads only status files.
R=/path/to/ffmpeg-nova-lab/data/runs
id="$1"; max="${2:-165}"; t=0
while [ ! -f "$R/$id/result.json" ] && [ "$t" -lt "$max" ]; do /bin/sleep 5; t=$((t+5)); done
if [ -f "$R/$id/result.json" ]; then echo "$id finished"; else
  n=$(for d in "$R"/t*; do b=$(basename "$d"); num=$(echo "$b" | cut -d- -f2); me=$(echo "$id" | cut -d- -f2); if [ "$num" -lt "$me" ] && grep -q -E 'queued|running' "$d/status.json" 2>/dev/null; then echo x; fi; done | wc -l | tr -d ' ')
  echo "$id not finished; $n runs ahead ($(date +%H:%M:%S))"
fi
