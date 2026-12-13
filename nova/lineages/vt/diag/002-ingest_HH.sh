#!/bin/sh
# nc_ingest: a camera clip -> what NovaCut keeps of it after import, in one decode pass:
# a 540p proxy (H.264 + AAC), a thumbnail strip (rgb24, one 160x90 frame per second),
# a luma strip (gray, 320x180 at 12 fps) and the audio as 16-bit PCM.
#
# Where the source is exactly 4 times the proxy (3840x2160 for 960x540), the picture is reduced by
# the hardware scaler in two halvings and no 4K picture is ever written out, copied to system memory
# or scaled by the CPU: the first halving happens in the output stage of the hardware decoder
# (-vt_downscale 2; that stage copies every picture through the scaler anyway), the second in scale_vt.
# The scaler's output is displaced by about a third of an input pixel; starting the first halving one
# source pixel in (-vt_downscale_start 1) makes the displacements of the two passes cancel, at the
# price of the last two columns and rows of the result (958x538). They are filled by repeating the
# last column and row (pad + fillborders smear), so the proxy and both strips keep their sizes.
# If that run fails (a source the hardware decoder does not take), or for any other source size, the
# starting design's route is used: full-size download and libswscale's area filter.
#
# The process runs under a background QoS clamp (taskpolicy -c background): its threads are placed on
# the efficiency-oriented cores at a low clock, which costs about a third of the energy for the same
# work and takes about a quarter longer.
set -eu
PW=960; PH=540
ingest() { # $1: decoder options; $2: filters from the decoded picture to [p][t][l] and the proxy picture [pv]
  # shellcheck disable=SC2086
  /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox $1 -i "$SRC" \
    -filter_complex "$2;[t]fps=1/1:round=up,scale=160:90:flags=area,format=rgb24[tv];[l]fps=12:round=up,scale=320:180:flags=area:out_color_matrix=bt709:out_range=pc,format=gray[lv]" \
    -map "[pv]" -map 0:a:0 -c:v h264_videotoolbox -profile:v high -b:v 3M -g 13 -bf 0 -allow_sw 1 \
      -force_key_frames "expr:eq(mod(n,13),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
      -c:a aac -b:a 128k -ac 2 -fps_mode passthrough -movflags +faststart "$NV_OUT/proxy.mp4" \
    -map "[tv]" -fps_mode passthrough -f rawvideo "$NV_OUT/tiles.rgb" \
    -map "[lv]" -fps_mode passthrough -f rawvideo "$NV_OUT/luma.y8" \
    -map 0:a:0 -vn -ac 2 -ar 48000 -c:a pcm_s16le "$NV_OUT/pcm-0.wav"
}
SIZE=$("$FFPROBE" -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0:s=x "$SRC" | sed -n 1p)
if [ "$SIZE" = "$((PW * 4))x$((PH * 4))" ]; then
  ingest "-hwaccel_output_format videotoolbox_vld -vt_downscale 2 -vt_downscale_start 1" "[0:v:0]crop=$((PW * 2 - 4)):$((PH * 2 - 4)):0:0,scale_vt=$((PW - 2)):$((PH - 2)),hwdownload,format=nv12,format=yuv420p,pad=$PW:$PH:0:0,fillborders=right=2:bottom=2:mode=smear,split=3[p][t][l];[p]format=nv12[pv]" && exit 0
  echo "nc_ingest: reduced hardware decode failed, taking the full-size route" >&2
fi
ingest "" "[0:v:0]split=3[p][t][l];[p]scale=$PW:$PH:flags=area,format=nv12[pv]"
