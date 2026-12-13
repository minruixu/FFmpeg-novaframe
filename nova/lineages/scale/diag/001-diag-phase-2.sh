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

# ---- diagnostic only (scale #001, second pass; not a candidate): two ways to make the hardware
# scaler's picture agree with swscale. Each case scales 5 frames twice, with scale_vt (variant
# options) and with swscale, and prints the PSNR of the three planes between the two results.
d() { # $1 label, $2 size, $3 scale_vt options, $4 filters before swscale (may be empty), $5 swscale flags
  echo "DIAG $1 | scale_vt=$2$3 | sw ${4}scale=$2:flags=$5"
  "$FFMPEG" -nostdin -hide_banner -v info -nostats -threads 4 -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" -an \
    -filter_complex "[0:v:0]split=2[h][s];[h]scale_vt=$2$3,hwdownload,format=nv12,format=yuv420p[hv];[s]hwdownload,format=nv12,${4}scale=$2:flags=$5,format=yuv420p[sv];[hv][sv]psnr" \
    -frames:v 5 -f null - 2>&1 | grep -E 'PSNR|rror|diag' || true
}
F=1920:1080
C="crop=iw-4:ih-4:2:2,"
O=":prop_on=UseOptimalMSRCoefficients"
# (a) the source window as the property SourceCropRectangle, whole and fractional origins
d "rect win 0"         $F ":crop_rect=1:shrink=2" "$C" bicubic
d "rect win 0.25"      $F ":crop_rect=1:shrink=2:sx=0.25:sy=0.25" "$C" bicubic
d "rect win 0.5"       $F ":crop_rect=1:shrink=2:sx=0.5:sy=0.5" "$C" bicubic
d "rect win 1"         $F ":crop_rect=1:shrink=2:sx=1:sy=1" "$C" bicubic
d "rect full 0.5"      $F ":crop_rect=1:sx=0.5:sy=0.5" "" bicubic
d "rect normal win 0"  $F ":crop_rect=1:normal=1:shrink=2" "$C" bicubic
d "rect normal win .5" $F ":crop_rect=1:normal=1:shrink=2:sx=0.5:sy=0.5" "$C" bicubic
d "rect normal full .5" $F ":crop_rect=1:normal=1:sx=0.5:sy=0.5" "" bicubic
# (b) the scaler's other coefficient set: which software kernel is it, and does it hold at other ratios?
d "opt 2:1 bicubic"    $F "$O" "" bicubic
d "opt 2:1 bilinear"   $F "$O" "" bilinear
d "opt 2:1 area"       $F "$O" "" area
d "opt 2:1 lanczos"    $F "$O" "" lanczos
d "opt 2:1 spline"     $F "$O" "" spline
d "opt 4:1 bicubic"    960:540 "$O" "" bicubic
d "opt 4:1 area"       960:540 "$O" "" area
d "opt 3:1 bicubic"    1280:720 "$O" "" bicubic
d "def 3:1 bicubic"    1280:720 "" "" bicubic
d "opt 1.5:1 bicubic"  2560:1440 "$O" "" bicubic
d "def 1.5:1 bicubic"  2560:1440 "" "" bicubic
d "opt 1:1"            3840:2160 "$O" "" bicubic
d "def 1:1"            3840:2160 "" "" bicubic
d "opt win 0"          $F "$O:shrink=2" "$C" bicubic
d "opt win 1"          $F "$O:shrink=2:sx=1:sy=1" "crop=iw-4:ih-4:3:3:exact=1," bicubic
d "def win 1 exact"    $F ":shrink=2:sx=1:sy=1" "crop=iw-4:ih-4:3:3:exact=1," bicubic
# (c) does the session report a property it does not know?
d "bogus property"     $F ":prop_on=NoSuchPropertyOfThisSession" "" bicubic
# ---- end of diagnostic
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
    -map 0:v:0 -an -sn -dn -fps_mode passthrough -vf scale=1920:1080:flags=bicubic,format=nv12 \
    -c:v h264_videotoolbox -profile:v high -level 4.0 -q:v 68 -bf 0 -g 50 -allow_sw 0 -realtime 0 \
    -force_key_frames "expr:eq(mod(n,50),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -bsf:v h264_metadata=aud=remove,filter_units=remove_types=6 -frames:v "$NFRAMES" -f h264 "$NV_OUT/seg.h264"
