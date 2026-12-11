#!/bin/sh
# Diagnostic recipe for master (measurement-only, never a candidate): prints the CPU time
# of the parts of the pipeline that are not x264, then runs the starting design's command
# with x264's own summary enabled. Everything goes to stderr (saved as master.t0.err / master.err).
set -eu
B="-hide_banner -nostats -loglevel info -benchmark"
echo "== part 1: wav -> aac 320k only" >&2
# shellcheck disable=SC2086
"$FFMPEG" $B -i "$AUDIO" -c:a aac -b:a 320k -f null - 2>&1 | grep -E 'bench|aac' >&2 || true
echo "== part 2: jpeg decode only (no conversion)" >&2
# shellcheck disable=SC2086
"$FFMPEG" $B -framerate "$FPS" -start_number "$START" -i "$FRAMES" -f null - 2>&1 | grep -E 'bench|frame=' >&2 || true
echo "== part 3: jpeg decode + the bt601->bt709 conversion of the real command (4 filter threads)" >&2
# shellcheck disable=SC2086
"$FFMPEG" $B -framerate "$FPS" -start_number "$START" -i "$FRAMES" -pix_fmt yuv420p \
  -color_primaries bt709 -color_trc bt709 -colorspace bt709 -threads 4 -f null - 2>&1 | grep -E 'bench|frame=|swscaler|Stream #0:0' >&2 || true
echo "== part 4: the starting design's command, x264 summary on" >&2
# shellcheck disable=SC2086
exec nice -n 10 "$FFMPEG" -y $B -framerate "$FPS" -start_number "$START" -i "$FRAMES" \
  -i "$AUDIO" -map 0:v -map 1:a -c:a aac -b:a 320k -shortest \
  -c:v libx264 -preset slow -crf 15 -pix_fmt yuv420p \
  -color_primaries bt709 -color_trc bt709 -colorspace bt709 -threads 4 \
  -movflags +faststart "$NV_OUT/master.mp4"
