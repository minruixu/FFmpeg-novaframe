#!/bin/sh
# Diagnostic recipe for web (measurement-only, never a candidate): prints the CPU time of
# decoding the input in software and with VideoToolbox, and of the audio transcode, then runs
# the starting design's command with x264's own summary enabled. Output goes to stderr.
set -eu
B="-hide_banner -nostats -loglevel info -benchmark"
echo "== part 1: software h264 decode only (4 threads)" >&2
# shellcheck disable=SC2086
"$FFMPEG" $B -threads 4 -i "$SRC" -an -f null - 2>&1 | grep -E 'bench|frame=' >&2 || true
echo "== part 2: videotoolbox decode + download only" >&2
# shellcheck disable=SC2086
"$FFMPEG" $B -threads 4 -hwaccel videotoolbox -i "$SRC" -an -f null - 2>&1 | grep -E 'bench|frame=|Stream #0:0|hwaccel|videotoolbox' >&2 || true
echo "== part 3: audio decode + aac 192k only" >&2
# shellcheck disable=SC2086
"$FFMPEG" $B -i "$SRC" -vn -c:a aac -b:a 192k -f null - 2>&1 | grep -E 'bench' >&2 || true
echo "== part 4: the starting design's command, x264 summary on" >&2
# shellcheck disable=SC2086
exec nice -n 10 "$FFMPEG" $B -y -threads 4 -i "$SRC" -vf "scale=-2:'min(1080,ih)'" \
  -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -b:v 7M -maxrate 8M -bufsize 16M \
  -movflags +faststart -c:a aac -b:a 192k "$NV_OUT/web.mp4"
