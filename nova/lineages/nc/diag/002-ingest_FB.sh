#!/bin/sh
# nc_ingest: a camera clip -> what NovaCut keeps of it after import, in one decode pass:
# a 540p proxy (H.264 + AAC), a thumbnail strip (rgb24, one 160x90 frame per second),
# a luma strip (gray, 320x180 at 12 fps) and the audio as 16-bit PCM.
# Decoded frames stay in VideoToolbox and are scaled to 960x540 by scale_vt in two 2:1 steps (one
# 4:1 step aliases). That picture
# goes into the hardware encoder without a copy; the two strips drop the frames they do not need
# (fps only passes or drops frames), copy the remaining 540p frames to memory and scale them
# down with swscale. No 4K frame is ever copied to system memory.
set -eu
exec nice -n 10 "$FFMPEG" -nostdin -hide_banner -v error -y -threads 4 \
  -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i "$SRC" \
  -filter_complex "[0:v:0]scale_vt=1920:1080,scale_vt=960:540,split=3[pv][t][l];[t]fps=1/1:round=up,hwdownload,format=nv12,scale=160:90:flags=area,format=rgb24[tv];[l]fps=12:round=up,hwdownload,format=nv12,scale=320:180:flags=area:out_color_matrix=bt709:out_range=pc,format=gray[lv]" \
  -map "[pv]" -map 0:a:0 -c:v h264_videotoolbox -profile:v high -b:v 3M -g 13 -bf 0 -allow_sw 1 \
    -force_key_frames "expr:eq(mod(n,13),0)" -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv \
    -c:a aac -b:a 128k -ac 2 -fps_mode passthrough -movflags +faststart "$NV_OUT/proxy.mp4" \
  -map "[tv]" -fps_mode passthrough -f rawvideo "$NV_OUT/tiles.rgb" \
  -map "[lv]" -fps_mode passthrough -f rawvideo "$NV_OUT/luma.y8" \
  -map 0:a:0 -vn -ac 2 -ar 48000 -c:a pcm_s16le "$NV_OUT/pcm-0.wav"
