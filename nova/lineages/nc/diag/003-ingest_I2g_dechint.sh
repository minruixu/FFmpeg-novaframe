#!/bin/sh
# nc_ingest: a camera clip -> what NovaCut keeps of it after import, in one decode pass:
# a 540p proxy (H.264 + AAC), a thumbnail strip (rgb24, one 160x90 frame per second),
# a luma strip (gray, 320x180 at 12 fps) and the audio as 16-bit PCM.
# As the starting design (the arguments NovaCut's cli backend builds), with two changes.
# 1. Decoded frames stay in VideoToolbox until they have been halved there (scale_vt), and only
#    the half-size picture is copied to memory: a quarter of the pixels to copy and to scale.
#    Halving happens only for sources of at least 3840x2160, so that the last step down to the
#    proxy size is still a 2:1 (or larger) area scale in swscale, as in the starting design; the
#    hardware scaler alone does not reproduce that picture (see journal 002).
# 2. The process runs under a background QoS clamp (taskpolicy -c background): its threads are placed on
# the efficiency-oriented cores at a low clock, which costs about a third of the energy for the same
# work and takes about a quarter longer.
set -eu
exec /usr/sbin/taskpolicy -c background nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -hwaccel_flags +power_efficient -i "$SRC" \
  -filter_complex "[0:v:0]scale_vt=w='if(gte(iw,3840)*gte(ih,2160),iw/2,iw)':h='if(gte(iw,3840)*gte(ih,2160),ih/2,ih)':realtime=0,hwdownload,format=nv12,split=3[p][t][l];[p]scale=960:540:flags=area,format=nv12[pv];[t]fps=1/1:round=up,scale=160:90:flags=area,format=rgb24[tv];[l]fps=12:round=up,scale=320:180:flags=area:out_color_matrix=bt709:out_range=pc,format=gray[lv]" \
  -map "[pv]" -map 0:a:0 -c:v h264_videotoolbox -profile:v high -b:v 3M -g 13 -bf 0 -allow_sw 1 \
    -force_key_frames "expr:eq(mod(n,13),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -c:a aac -b:a 128k -ac 2 -fps_mode passthrough -movflags +faststart "$NV_OUT/proxy.mp4" \
  -map "[tv]" -fps_mode passthrough -f rawvideo "$NV_OUT/tiles.rgb" \
  -map "[lv]" -fps_mode passthrough -f rawvideo "$NV_OUT/luma.y8" \
  -map 0:a:0 -vn -ac 2 -ar 48000 -c:a pcm_s16le "$NV_OUT/pcm-0.wav"
