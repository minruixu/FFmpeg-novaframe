#!/bin/sh
# nc_social: a camera clip -> one 1080p segment of NovaCut's social profile (H.264 elementary stream).
# One process, and no frame is copied to system memory: the hardware decoder's pixel buffers go
# to scale_vt (the hardware scaler, driven through VTPixelTransferSession) and from there
# straight into the hardware encoder. Compared with the recipe of round R0 this removes the copy
# of every 4K frame to memory (12 MB), swscale's bicubic scaling on the CPU, and the copy of the
# scaled frame into the encoder.
# scale_vt's option optimal_coefs=1 (added by lineage scale, journal 002) selects the hardware
# scaler's centre-aligned coefficient set. With its default set the picture sits a quarter of an
# output pixel up-left of the reference picture, which is why round R0 kept the software scaler.
# With the option the picture is as close to the task's reference as the software scaler's was.
# The option relies on a VideoToolbox session property that Apple does not document; where the
# system refuses it, ffmpeg stops with an error instead of delivering the displaced picture.
# The starting design's second process converted its untagged raw frames through RGB once more;
# as in round R0 that conversion does not happen here, and the stream carries the source's
# transfer and primaries tags instead of "unspecified".
# The process runs under a background QoS clamp (taskpolicy -c background): same work, same output,
# lower clock, less energy, more time.
set -eu

# ---- diagnostic only (scale #002, not a candidate): a 10-bit source through the zero-copy route.
T="$NV_TMP/ten.mov"
"$FFMPEG" -nostdin -hide_banner -v error -y -i "$SRC" -frames:v 8 -an -vf format=yuv420p10le \
    -c:v libx265 -preset ultrafast -x265-params log-level=error -tag:v hvc1 "$T" || echo "DIAG could not make the 10-bit clip"
echo "DIAG source: $("$FFPROBE" -v error -select_streams v:0 -show_entries stream=codec_name,profile,pix_fmt,width,height -of csv=p=0 "$T")"
enc() { # $1 label, $2 input, $3 filter chain, $4 extra input options
  echo "DIAG $1 | $3"
  "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox $4 -i "$2" \
      -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf "$3" \
      -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
      -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
      -frames:v 8 -f h264 "$NV_TMP/$1.h264" 2>&1 | cut -c1-300 || echo "DIAG $1: ffmpeg failed"
  echo "DIAG $1 result: $("$FFPROBE" -v error -count_frames -select_streams v:0 -show_entries stream=codec_name,profile,pix_fmt,width,height,nb_read_frames -of csv=p=0 "$NV_TMP/$1.h264" 2>&1 | cut -c1-200)"
}
Z="-hwaccel_output_format videotoolbox_vld"
enc ten_plain   "$T"   "scale_vt=1920:1080:optimal_coefs=1" "$Z"
enc ten_nv12    "$T"   "scale_vt=1920:1080:optimal_coefs=1:format=nv12" "$Z"
enc ten_sw      "$T"   "scale=1920:1080:flags=bicubic,format=nv12" ""
enc eight_plain "$SRC" "scale_vt=1920:1080:optimal_coefs=1" "$Z"
enc eight_nv12  "$SRC" "scale_vt=1920:1080:optimal_coefs=1:format=nv12" "$Z"
if cmp -s "$NV_TMP/eight_plain.h264" "$NV_TMP/eight_nv12.h264"; then echo "DIAG 8-bit: format=nv12 output is byte-identical to the output without it"; else echo "DIAG 8-bit: outputs DIFFER"; fi
p() { # $1 label, $2 input, $3 scale_vt options, $4 download format
  echo "DIAG psnr $1"
  "$FFMPEG" -nostdin -hide_banner -v info -nostats -threads 4 -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$2" -an \
    -filter_complex "[0:v:0]split=2[h][s];[h]scale_vt=1920:1080$3,hwdownload,format=nv12,format=yuv420p[hv];[s]hwdownload,format=$4,scale=1920:1080:flags=bicubic,format=yuv420p[sv];[hv][sv]psnr" \
    -frames:v 5 -f null - 2>&1 | grep -E 'PSNR|rror' | cut -c1-300 || true
}
p "10-bit, optimal + format=nv12 against copy-back + swscale" "$T"   ":optimal_coefs=1:format=nv12" p010le
p "8-bit, optimal + format=nv12 against copy-back + swscale"  "$SRC" ":optimal_coefs=1:format=nv12" nv12
p "8-bit, optimal against copy-back + swscale"                "$SRC" ":optimal_coefs=1" nv12
# ---- end of diagnostic
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 \
    -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf scale_vt=1920:1080:optimal_coefs=1 \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
