#!/bin/sh
# web: the master -> the bitrate-limited version published on the site (H.264 + AAC in mp4).
# Starting design: the command the current pipeline runs.
set -eu
exec nice -n 10 "$FFMPEG" -v error -y -threads 4 -i "$SRC" -vf "scale=-2:'min(1080,ih)'" \
  -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -b:v 7M -maxrate 8M -bufsize 16M \
  -movflags +faststart -c:a aac -b:a 192k "$NV_OUT/web.mp4"
