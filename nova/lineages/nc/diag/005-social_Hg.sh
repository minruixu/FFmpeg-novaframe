#!/bin/sh
# nc_social: a camera clip -> one 1080p segment of NovaCut's social profile (H.264 elementary stream).
# One process, no frame ever copied to system memory. When the clip is exactly twice the target
# size (the 4K camera case), the hardware decoder is asked to deliver half-size pictures from its
# own output stage (-hwaccel_flags +half_size) and they go straight into the hardware encoder.
# Any other size takes the general route: full-size pictures, scale_vt, encoder.
# The starting design decoded in one process, copied every 4K frame to memory, scaled it with
# swscale, wrote it to a pipe and had a second process copy it into the encoder.
set -eu
OW=1920
OH=1080
WH=$("$FFPROBE" -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0:s=x "$SRC")
if [ "$WH" = "$((OW * 2))x$((OH * 2))" ]; then
  exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 \
      -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -hwaccel_flags +half_size -i "$SRC" \
      -map 0:v:0 -an -sn -dn -fps_mode passthrough \
      -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
      -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
      -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
fi
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 \
    -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf "scale_vt=$OW:$OH" \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
