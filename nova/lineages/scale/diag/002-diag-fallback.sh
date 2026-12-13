#!/bin/sh
# nc_social: a camera clip -> one 1080p segment of NovaCut's social profile (H.264 elementary stream).
# One process, and no frame is copied to system memory: the hardware decoder's pixel buffers go
# to scale_vt (the hardware scaler, driven through VTPixelTransferSession) and from there
# straight into the hardware encoder. Compared with the recipe of round R0 this removes the copy
# of every 4K frame to memory (12 MB), swscale's bicubic scaling on the CPU, and the copy of the
# scaled frame into the encoder.
# The two scale_vt options were added by lineage scale (journal 002):
#   optimal_coefs=1  selects the hardware scaler's centre-aligned coefficient set. With its
#                    default set the picture sits a quarter of an output pixel up-left of the
#                    reference picture, which is why round R0 kept the software scaler here.
#                    With the option the picture is as close to the task's reference as the
#                    software scaler's was. It relies on a VideoToolbox session property that
#                    Apple does not document; where the system refuses it, ffmpeg stops with an
#                    error instead of delivering the displaced picture.
#   format=nv12      the scaler also delivers 8-bit frames when the clip is 10-bit (the software
#                    route had "format=nv12" for the same purpose). It does nothing for an
#                    8-bit clip.
# If that command fails (the system refuses the coefficient set, or the clip cannot be decoded in
# hardware, so that there are no hardware frames to scale), the recipe says so on stderr and runs
# round R0's command: frames copied back to memory and scaled by swscale (bicubic). Same picture
# to within the encoder's own error, more energy.
# The starting design's second process converted its untagged raw frames through RGB once more;
# as in round R0 that conversion does not happen here, and the stream carries the source's
# transfer and primaries tags instead of "unspecified".
# The process runs under a background QoS clamp (taskpolicy -c background): same work, same output,
# lower clock, less energy, more time.
set -eu
segment() { # arguments: decoder options, the input and the filter chain
    /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 "$@" \
        -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
        -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
        -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
}
if ! segment -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" \
        -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf scale_vt=1920:1080:optimal_coefs=1:format=nv12:no_such_option=1; then
    echo "nc_social: the zero-copy route failed; scaling in software instead" >&2
    segment -hwaccel videotoolbox -i "$SRC" \
        -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf scale=1920:1080:flags=bicubic,format=nv12
fi
