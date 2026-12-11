#!/bin/sh
# waitany.sh <max_seconds> <run_id>...: block until one more of the listed runs has a result than
# at the start, or the time is up; then print the state of each. Reads status files only.
R=/path/to/ffmpeg-nova-lab/data/runs
max="$1"; shift
count() { n=0; for id in "$@"; do [ -f "$R/$id/result.json" ] && n=$((n+1)); done; echo "$n"; }
n0=$(count "$@"); t=0
while [ "$(count "$@")" = "$n0" ] && [ "$t" -lt "$max" ]; do /bin/sleep 5; t=$((t+5)); done
for id in "$@"; do
  if [ -f "$R/$id/result.json" ]; then s=done; else s=$(sed -n 's/.*"state": *"\([a-z]*\)".*/\1/p' "$R/$id/status.json"); fi
  printf '%s:%s ' "$(echo "$id" | cut -d- -f2)" "$s"
done; echo "($(date +%H:%M:%S))"
