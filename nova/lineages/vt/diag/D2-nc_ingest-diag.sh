#!/bin/sh
# nc_ingest: a camera clip -> what NovaCut keeps of it after import, in one decode pass:
# a 540p proxy (H.264 + AAC), a thumbnail strip (rgb24, one 160x90 frame per second),
# a luma strip (gray, 320x180 at 12 fps) and the audio as 16-bit PCM.
# Starting design: the arguments NovaCut's cli backend builds.
# The process runs under a background QoS clamp (taskpolicy -c background): its threads are placed on
# the efficiency-oriented cores at a low clock, which costs about a third of the energy for the same
# work and takes about a quarter longer.
set -eu
# ---- diagnostic only (lineage vt, D1; not a candidate) ----
# How does the output stage of the hardware decoder scale when it is asked for reduced-size buffers,
# and does a clean aperture on the format description move its sampling position?
# Each case: N frames delivered by the decoder at the reduced size are compared (PSNR) with the same
# frames scaled by swscale (area) from the full-size download, at the same position.
D="$NV_TMP/diag"; mkdir -p "$D"
N=4
hw() { # tag out(WxH or -) ca(w:h:ho:vo or -) mode(or -) rational(1 or -) diag(1 or -)
  ( [ "$2" = - ] || export NV_VT_OUT="$2"
    [ "$3" = - ] || export NV_VT_CA="$3"
    [ "$4" = - ] || export NV_VT_MODE="$4"
    [ "$5" = - ] || export NV_VT_CA_RAT=1
    [ "$6" = - ] || export NV_VT_DIAG=1
    echo "NVDIAG run $1 out=$2 ca=$3 mode=$4 rat=$5" >&2
    "$FFMPEG" -nostdin -hide_banner -v warning -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
      -map 0:v:0 -an -frames:v $N -f rawvideo -pix_fmt nv12 "$D/$1.nv12" ) || echo "NVDIAG run $1 FAILED" >&2
}
cmp_psnr() { # tag cpu-file WxH
  echo "NVDIAG psnr $1 vs $2" >&2
  "$FFMPEG" -nostdin -hide_banner -v info -nostats -f rawvideo -pixel_format nv12 -video_size "$3" -i "$D/$1.nv12" \
    -f rawvideo -pixel_format nv12 -video_size "$3" -i "$D/$2.nv12" -lavfi "[0:v][1:v]psnr" -f null - 2>&1 \
    | grep -E 'PSNR|rror' >&2 || echo "NVDIAG psnr $1 produced nothing" >&2
}
"$FFMPEG" -nostdin -hide_banner -v warning -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
  -filter_complex "[0:v:0]split=4[a][b][c][d];[a]scale=1920:1080:flags=area,format=nv12[c2];[b]scale=960:540:flags=area,format=nv12[c4];[c]scale=1920:1080:flags=area,crop=1918:1078:0:0,format=nv12[k2];[d]scale=960:540:flags=area,crop=958:538:0:0,format=nv12[k4]" \
  -map "[c2]" -frames:v $N -f rawvideo "$D/cpu2.nv12" -map "[c4]" -frames:v $N -f rawvideo "$D/cpu4.nv12" \
  -map "[k2]" -frames:v $N -f rawvideo "$D/crop2.nv12" -map "[k4]" -frames:v $N -f rawvideo "$D/crop4.nv12"
# exact 2:1 from a source rectangle that starts d pixels inside the picture (3836x2156 -> 1918x1078)
hw b2_d000  1918x1078 3836:2156:-2:-2          crop - -
hw b2_d025  1918x1078 3836:2156:-1.75:-1.75    crop - -
hw b2_d0375 1918x1078 3836:2156:-1.625:-1.625  crop - -
hw b2_d050  1918x1078 3836:2156:-1.5:-1.5      crop - -
hw b2_d075  1918x1078 3836:2156:-1.25:-1.25    crop - -
# exact 4:1 (3832x2152 -> 958x538)
hw b4_d000  958x538   3832:2152:-4:-4          crop - -
hw b4_d075  958x538   3832:2152:-3.25:-3.25    crop - -
hw b4_d100  958x538   3832:2152:-3:-3          crop - -
hw b4_d125  958x538   3832:2152:-2.75:-2.75    crop - -
hw b4_d150  958x538   3832:2152:-2.5:-2.5      crop - -
# is a clean aperture of fractional size accepted? rectangle [0.37, 3840) x [0.37, 2160) -> full 1920x1080
hw c2_frac  1920x1080 3839.63:2159.63:0.185:0.185 crop - -
hw c4_frac  960x540   3838.95:2158.95:0.525:0.525 crop - -
for t in b2_d000 b2_d025 b2_d0375 b2_d050 b2_d075; do cmp_psnr $t crop2 1918x1078; done
for t in b4_d000 b4_d075 b4_d100 b4_d125 b4_d150; do cmp_psnr $t crop4 958x538; done
cmp_psnr c2_frac cpu2 1920x1080
cmp_psnr c4_frac cpu4 960x540
# ---- end of diagnostic ----
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
  -filter_complex "[0:v:0]split=3[p][t][l];[p]scale=960:540:flags=area,format=nv12[pv];[t]fps=1/1:round=up,scale=160:90:flags=area,format=rgb24[tv];[l]fps=12:round=up,scale=320:180:flags=area:out_color_matrix=bt709:out_range=pc,format=gray[lv]" \
  -map "[pv]" -map 0:a:0 -c:v h264_videotoolbox -profile:v high -b:v 3M -g 13 -bf 0 -allow_sw 1 \
    -force_key_frames "expr:eq(mod(n,13),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -c:a aac -b:a 128k -ac 2 -fps_mode passthrough -movflags +faststart "$NV_OUT/proxy.mp4" \
  -map "[tv]" -fps_mode passthrough -f rawvideo "$NV_OUT/tiles.rgb" \
  -map "[lv]" -fps_mode passthrough -f rawvideo "$NV_OUT/luma.y8" \
  -map 0:a:0 -vn -ac 2 -ar 48000 -c:a pcm_s16le "$NV_OUT/pcm-0.wav"
