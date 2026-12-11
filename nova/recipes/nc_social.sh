#!/bin/sh
# nc_social: a camera clip -> one 1080p segment of NovaCut's social profile (H.264 elementary stream).
# One process: hardware decode, frames copied back to memory, scaled by swscale (bicubic, the
# scaler the starting design uses), handed to the hardware encoder. The raw-video pipe between a
# decoding and an encoding process of the starting design is gone.
# The delivered picture differs from the starting design's on purpose: there, the second process
# received untagged raw frames and converted them through RGB once more; here that conversion does
# not happen (the result is closer to the source), and the stream carries the source's transfer
# and primaries tags instead of "unspecified".
# The process runs under a background QoS clamp (taskpolicy -c background): same work, same output,
# lower clock, less energy, more time.
set -eu
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf scale=1920:1080:flags=bicubic,format=nv12 \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
