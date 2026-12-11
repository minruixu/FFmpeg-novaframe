#!/bin/sh
# Wait (at most $2 seconds, default 170) until run $1 is done; print one status line.
# Reads only status files; does no work on the machine.
R=/path/to/ffmpeg-nova-lab/data/runs
id="$1"; lim="${2:-170}"; t=0
while [ "$t" -lt "$lim" ]; do
  case "$(cat "$R/$id/status.json" 2>/dev/null)" in *done*) break;; esac
  /bin/sleep 5; t=$((t+5))
done
ahead=0; state=queued
for r in $(ls "$R" | sort -t- -k2 -n); do
  s="$(cat "$R/$r/status.json" 2>/dev/null)"
  if [ "$r" = "$id" ]; then case "$s" in *done*) state=done;; *running*) state=running;; esac; break; fi
  case "$s" in *done*) ;; *) ahead=$((ahead+1));; esac
done
echo "$id: $state, $ahead runs ahead, $(date +%H:%M:%S)"
