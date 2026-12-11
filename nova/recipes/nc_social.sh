#!/bin/sh
# nc_social: a camera clip -> one 1080p segment of NovaCut's social profile (H.264 elementary stream).
# Starting design: what NovaCut's cli backend does for a clip with nothing composited on it:
# one process decodes and scales to raw NV12 on a pipe, a second process encodes the pipe.
set -eu
set -o pipefail
nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -threads 4 -hwaccel videotoolbox -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -copyts -vf scale=1920:1080:flags=bicubic \
    -frames:v "$NFRAMES" -f rawvideo -pix_fmt nv12 pipe:1 |
  nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -f rawvideo -pix_fmt nv12 -s 1920x1080 -r 25/1 -i pipe:0 -an \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
