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

# ---- diagnostic only (scale #001, not a candidate): where does the hardware scaler put its samples?
# Each case scales 5 frames twice, with scale_vt (variant options) and with swscale, and prints the
# PSNR of the three planes between the two results.
d() { # $1 label, $2 size, $3 scale_vt options, $4 filters before swscale (may be empty), $5 swscale flags
  echo "DIAG $1 | scale_vt=$2$3 | sw ${4}scale=$2:flags=$5"
  "$FFMPEG" -nostdin -hide_banner -v info -nostats -threads 4 -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" -an \
    -filter_complex "[0:v:0]split=2[h][s];[h]scale_vt=$2$3,hwdownload,format=nv12,format=yuv420p[hv];[s]hwdownload,format=nv12,${4}scale=$2:flags=$5,format=yuv420p[sv];[hv][sv]psnr" \
    -frames:v 5 -f null - 2>&1 | if [ "$1" = "full 0" ]; then cat; else grep -E 'PSNR|rror|diag'; fi || true
}
F=1920:1080
C="crop=iw-4:ih-4:2:2,"
d "full 0"            $F ":dump=1:query=MostRecentConversionType+MostRecentChainDescription+HardwareSupportsFractionalDimensions" "" bicubic
d "full 0.5"          $F ":sx=0.5:sy=0.5:query=MostRecentConversionType" "" bicubic
d "full 0.25"         $F ":sx=0.25:sy=0.25" "" bicubic
d "full 0.375"        $F ":sx=0.375:sy=0.375" "" bicubic
d "win 0"             $F ":shrink=2" "$C" bicubic
d "win 0.25"          $F ":shrink=2:sx=0.25:sy=0.25" "$C" bicubic
d "win 0.375"         $F ":shrink=2:sx=0.375:sy=0.375" "$C" bicubic
d "win 0.5"           $F ":shrink=2:sx=0.5:sy=0.5" "$C" bicubic
d "win 0.75"          $F ":shrink=2:sx=0.75:sy=0.75" "$C" bicubic
d "win 1"             $F ":shrink=2:sx=1:sy=1" "$C" bicubic
d "win x0.5"          $F ":shrink=2:sx=0.5" "$C" bicubic
d "win y0.5"          $F ":shrink=2:sy=0.5" "$C" bicubic
d "win -0.5"          $F ":shrink=2:sx=-0.5:sy=-0.5" "$C" bicubic
d "win 0.5 bilinear"  $F ":shrink=2:sx=0.5:sy=0.5" "$C" bilinear
d "win 0.5 area"      $F ":shrink=2:sx=0.5:sy=0.5" "$C" area
d "win 0.5 lanczos"   $F ":shrink=2:sx=0.5:sy=0.5" "$C" lanczos
d "dst -0.25"         $F ":dx=-0.25:dy=-0.25" "" bicubic
d "dst +0.25"         $F ":dx=0.25:dy=0.25" "" bicubic
d "average"           $F ":downsampling=1" "" bicubic
d "optimal 0"         $F ":prop_on=UseOptimalMSRCoefficients" "" bicubic
d "optimal 0.5"       $F ":prop_on=UseOptimalMSRCoefficients:sx=0.5:sy=0.5" "" bicubic
d "fullprec 0.5"      $F ":prop_off=ReducedPrecisionFractionalOffsets:sx=0.5:sy=0.5" "" bicubic
d "redprec 0.5"       $F ":prop_on=ReducedPrecisionFractionalOffsets:sx=0.5:sy=0.5" "" bicubic
d "no hardware"       $F ":prop_off=EnableHardwareAcceleratedTransfer:query=MostRecentConversionType" "" bicubic
d "software only"     $F ":prop_off=EnableHardwareAcceleratedTransfer+EnableGPUAcceleratedTransfer:query=MostRecentConversionType" "" bicubic
d "4:1 0"             960:540 "" "" bicubic
d "4:1 1.0"           960:540 ":sx=1:sy=1" "" bicubic
d "4:1 1.5"           960:540 ":sx=1.5:sy=1.5" "" bicubic
# ---- end of diagnostic
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf scale=1920:1080:flags=bicubic,format=nv12 \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
