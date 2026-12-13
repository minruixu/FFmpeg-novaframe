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
  -filter_complex "[0:v:0]split=2[a][b];[a]scale=1920:1080:flags=area,format=nv12[c2];[b]scale=960:540:flags=area,format=nv12[c4]" \
  -map "[c2]" -frames:v $N -f rawvideo "$D/cpu2.nv12" -map "[c4]" -frames:v $N -f rawvideo "$D/cpu4.nv12"
hw full    -          -                    -    - 1
hw a2_none 1920x1080  -                    -    - 1
hw a2_crop 1920x1080  3840:2160:0:0        crop - 1
hw a2_p25  1920x1080  3840:2160:0.25:0.25  crop - -
hw a2_p50  1920x1080  3840:2160:0.5:0.5    crop - -
hw a2_m50  1920x1080  3840:2160:-0.5:-0.5  crop - -
hw a2_p50r 1920x1080  3840:2160:0.5:0.5    crop 1 -
hw a2_i1   1920x1080  3839:2159:0.5:0.5    crop - -
hw a2_half 1920x1080  1920:1080:0:0        crop - 1
hw a4_none 960x540    -                    -    - -
hw a4_p75  960x540    3840:2160:0.75:0.75  crop - -
hw a4_p100 960x540    3840:2160:1:1        crop - -
hw a4_p150 960x540    3840:2160:1.5:1.5    crop - -
for t in a2_none a2_crop a2_p25 a2_p50 a2_m50 a2_p50r a2_i1 a2_half; do cmp_psnr $t cpu2 1920x1080; done
for t in a4_none a4_p75 a4_p100 a4_p150; do cmp_psnr $t cpu4 960x540; done
# ---- end of diagnostic ----
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
  -filter_complex "[0:v:0]split=3[p][t][l];[p]scale=960:540:flags=area,format=nv12[pv];[t]fps=1/1:round=up,scale=160:90:flags=area,format=rgb24[tv];[l]fps=12:round=up,scale=320:180:flags=area:out_color_matrix=bt709:out_range=pc,format=gray[lv]" \
  -map "[pv]" -map 0:a:0 -c:v h264_videotoolbox -profile:v high -b:v 3M -g 13 -bf 0 -allow_sw 1 \
    -force_key_frames "expr:eq(mod(n,13),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -c:a aac -b:a 128k -ac 2 -fps_mode passthrough -movflags +faststart "$NV_OUT/proxy.mp4" \
  -map "[tv]" -fps_mode passthrough -f rawvideo "$NV_OUT/tiles.rgb" \
  -map "[lv]" -fps_mode passthrough -f rawvideo "$NV_OUT/luma.y8" \
  -map 0:a:0 -vn -ac 2 -ar 48000 -c:a pcm_s16le "$NV_OUT/pcm-0.wav"
