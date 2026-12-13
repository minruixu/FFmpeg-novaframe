#!/bin/sh
# nc_ingest: a camera clip -> what NovaCut keeps of it after import, in one decode pass:
# a 540p proxy (H.264 + AAC), a thumbnail strip (rgb24, one 160x90 frame per second),
# a luma strip (gray, 320x180 at 12 fps) and the audio as 16-bit PCM.
# Starting design: the arguments NovaCut's cli backend builds.
# The process runs under a background QoS clamp (taskpolicy -c background): its threads are placed on
# the efficiency-oriented cores at a low clock, which costs about a third of the energy for the same
# work and takes about a quarter longer.
set -eu
# ---- diagnostic only (lineage vt, D3; not a candidate) ----
# Which of the buffer attributes FFmpeg asks for keeps the decompression session from sharing the
# decoder's own pixel buffer pool (PixelBufferPoolIsShared = false means: one transfer pass per frame)?
# And what does the decoder deliver when it is left to choose?
d3() { # tag [VAR=value ...]
  ( tag=$1; shift
    export NV_VT_DIAG=1
    for a in "$@"; do export "$a"; done
    echo "NVDIAG run $tag $*" >&2
    "$FFMPEG" -nostdin -hide_banner -v warning -y -threads 1 -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" \
      -map 0:v:0 -an -frames:v 2 -f null - 2>&1 | grep -v 'supported key' >&2 ) || echo "NVDIAG run $1 FAILED" >&2
}
d3 s0
d3 s1 NV_VT_NOGL=1
d3 s2 NV_VT_NOSIZE=1
d3 s3 NV_VT_NOGL=1 NV_VT_NOSIZE=1
d3 s4 NV_VT_NOFMT=1
d3 s5 NV_VT_NOFMT=1 NV_VT_NOGL=1 NV_VT_NOSIZE=1
d3 s6 NV_VT_NOATTR=1
d3 s7 NV_VT_FMT=420f
d3 s8 NV_VT_NOGL=1 NV_VT_NOSIZE=1 NV_VT_NOIOSURF=1
d3 s9 NV_VT_NOFMT=1 NV_VT_NOGL=1 NV_VT_NOSIZE=1 NV_VT_NOIOSURF=1
# ---- end of diagnostic ----
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
  -filter_complex "[0:v:0]split=3[p][t][l];[p]scale=960:540:flags=area,format=nv12[pv];[t]fps=1/1:round=up,scale=160:90:flags=area,format=rgb24[tv];[l]fps=12:round=up,scale=320:180:flags=area:out_color_matrix=bt709:out_range=pc,format=gray[lv]" \
  -map "[pv]" -map 0:a:0 -c:v h264_videotoolbox -profile:v high -b:v 3M -g 13 -bf 0 -allow_sw 1 \
    -force_key_frames "expr:eq(mod(n,13),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -c:a aac -b:a 128k -ac 2 -fps_mode passthrough -movflags +faststart "$NV_OUT/proxy.mp4" \
  -map "[tv]" -fps_mode passthrough -f rawvideo "$NV_OUT/tiles.rgb" \
  -map "[lv]" -fps_mode passthrough -f rawvideo "$NV_OUT/luma.y8" \
  -map 0:a:0 -vn -ac 2 -ar 48000 -c:a pcm_s16le "$NV_OUT/pcm-0.wav"
