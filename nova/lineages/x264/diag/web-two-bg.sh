#!/bin/sh
# Diagnostic only, for `nv-eval probe --task web` (not a candidate; nothing is verified).
# Two complete web encodes at the same time, each in its own background process.
# Question: do two background processes share one efficiency cluster (then each takes twice
# as long as alone) or does each get a cluster of its own (then both take as long as one)?
set -eu
enc() {
  nice -n 10 taskpolicy -c background "$FFMPEG" -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" -vf "scale=-2:'min(1080,ih)'" \
    -c:v libx264 -preset medium -x264-params dpb-size=5:ref=2:mixed-refs=0 -profile:v high -pix_fmt yuv420p -b:v 7M -maxrate 8M -bufsize 16M \
    -movflags +faststart -c:a aac -b:a 192k "$1"
}
enc "$NV_OUT/web.mp4" &
p1=$!
enc "$NV_TMP/web2.mp4" &
p2=$!
wait "$p1"
wait "$p2"
