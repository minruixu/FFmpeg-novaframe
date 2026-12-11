#!/bin/sh
# nc_social: a camera clip -> one 1080p segment of NovaCut's social profile (H.264 elementary stream).
# One process: hardware decode; the decoded surface is mapped into memory (hwmap, no copy) and
# read directly by swscale (bicubic, the scaler the starting design uses); the 1080p result goes
# to the hardware encoder. No raw-video pipe, no second process, no copy of the 4K frame.
# The process runs under a background QoS clamp (taskpolicy -c background): same work, same output,
# lower clock, less energy, more time.
set -eu
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 \
    -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf hwmap=mode=read,format=nv12,scale=1920:1080:flags=bicubic,format=nv12 \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
