#!/bin/sh
# master: engine frames (JPEG sequence) plus the mix wav -> the film master (H.264 + AAC in mp4).
# Starting design: the command the current pipeline runs.
set -eu
exec nice -n 10 "$FFMPEG" -y -loglevel error -framerate "$FPS" -start_number "$START" -i "$FRAMES" \
  -i "$AUDIO" -map 0:v -map 1:a -c:a aac -b:a 320k -shortest \
  -c:v libx264 -preset slow -crf 15 -pix_fmt yuv420p \
  -color_primaries bt709 -color_trc bt709 -colorspace bt709 -threads 4 \
  -movflags +faststart "$NV_OUT/master.mp4"
