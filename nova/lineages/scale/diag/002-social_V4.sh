#!/bin/sh
# nc_social: a camera clip -> one 1080p segment of NovaCut's social profile (H.264 elementary stream).
# VARIANT OF ITERATION 002 (not a candidate yet): one process, no frame copied to system memory.
# The hardware decoder's pixel buffers go to scale_vt (VTPixelTransferSession) and from there
# straight into the hardware encoder. The scale_vt options after the size choose the transfer
# session's coefficient set or engine through the diagnostic knobs of this build.
# The process runs under a background QoS clamp (taskpolicy -c background).
set -eu
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 \
    -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf scale_vt=1920:1080:prop_off=EnableHardwareAcceleratedTransfer+EnableGPUAcceleratedTransfer \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
