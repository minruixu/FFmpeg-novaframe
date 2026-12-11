#!/bin/sh
# nc_social: a camera clip -> one 1080p segment of NovaCut's social profile (H.264 elementary stream).
# One process, no frame ever copied to system memory: the hardware decoder's pixel buffers go to
# scale_vt (VTPixelTransferSession) and from there straight into the hardware encoder.
# The starting design decoded in one process, copied every 4K frame to memory, scaled it with
# swscale, wrote it to a pipe and had a second process copy it into the encoder.
# The process runs under a background QoS clamp (taskpolicy -c background): same work, same output,
# lower clock, less energy, about 30 % more time.
set -eu

# ---- diagnostic only (not a candidate): how does the hardware scaler's luma differ from swscale's?
# For each case the luma plane scaled by scale_vt is compared (PSNR) with the luma plane scaled by
# swscale from a source that is displaced by a whole number of source pixels.
diag() { # $1 label, $2 scale_vt size, $3 swscale arguments, $4 displacement filters (may be empty)
  echo "DIAG $1"
  "$FFMPEG" -nostdin -hide_banner -v info -nostats -threads 4 -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" -an \
    -filter_complex "[0:v:0]split=2[h][s];[h]scale_vt=$2,hwdownload,format=nv12,extractplanes=y[hv];[s]hwdownload,format=nv12,extractplanes=y,${4}scale=$3[sv];[hv][sv]psnr" \
    -f null - 2>&1 | grep -E 'PSNR|rror' || true
}
diag "2:1 vs bicubic, same position"            1920:1080 "1920:1080:flags=bicubic" ""
diag "2:1 vs bicubic, source moved 1 px up-left" 1920:1080 "1920:1080:flags=bicubic" "crop=iw-1:ih-1:1:1,pad=iw+1:ih+1:0:0,"
diag "2:1 vs bicubic, source moved 1 px down-right" 1920:1080 "1920:1080:flags=bicubic" "crop=iw-1:ih-1:0:0,pad=iw+1:ih+1:1:1,"
diag "2:1 vs area, same position"               1920:1080 "1920:1080:flags=area" ""
diag "2:1 vs bilinear, same position"           1920:1080 "1920:1080:flags=bilinear" ""
diag "4:1 vs area, same position"               960:540 "960:540:flags=area" ""
diag "4:1 vs area, source moved 1 px up-left"   960:540 "960:540:flags=area" "crop=iw-1:ih-1:1:1,pad=iw+1:ih+1:0:0,"
diag "4:1 vs area, source moved 2 px up-left"   960:540 "960:540:flags=area" "crop=iw-2:ih-2:2:2,pad=iw+2:ih+2:0:0,"
diag "4:1 vs area, source moved 1 px down-right" 960:540 "960:540:flags=area" "crop=iw-1:ih-1:0:0,pad=iw+1:ih+1:1:1,"
diag "4:1 vs area, source moved 2 px down-right" 960:540 "960:540:flags=area" "crop=iw-2:ih-2:0:0,pad=iw+2:ih+2:2:2,"
diag "4:1 vs bicubic, same position"            960:540 "960:540:flags=bicubic" ""
# ---- end of diagnostic
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 \
    -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf scale_vt=1920:1080 \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
