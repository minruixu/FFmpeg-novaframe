#!/bin/sh
# sheet: the master -> one check sheet of 12 evenly spaced frames (4x3 tiles, 480 px wide each).
#
# The master is decoded by the hardware decoder (VideoToolbox) instead of 16 software threads:
# H.264 decoding is bit-exact, so the sheet is byte-identical to the one the software decoder gives.
# The decoded frames stay on the hardware side (-hwaccel_output_format) until fps has dropped all
# but 12 of them; only those 12 are copied to system memory (hwdownload), scaled and tiled.
# -threads 1: with a hardware decoder the decoder's frame threads only take turns.
# -skip_nonref_fps (h264 decoder option of this fork): pictures nothing refers to are not decoded
# unless fps, at the same rate, could keep them; the 12 frames fps keeps are the same frames.
# Assumes what a film master is: H.264, 8-bit 4:2:0, constant frame rate, untouched timestamps.
# With irregular timestamps the decoder option could leave out a frame that fps would have kept.
set -eu
D=$("$FFPROBE" -v error -show_entries format=duration -of csv=p=0 "$SRC")
if "$FFMPEG" -v error -y -threads 1 -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld \
     -skip_nonref_fps "12/$D" -i "$SRC" \
     -vf "fps=12/$D,hwdownload,format=nv12,scale=480:-2,tile=4x3" -frames:v 1 "$NV_OUT/sheet.jpg"; then
  exit 0
fi
# A master the hardware decoder does not take: the starting design's software path.
echo "sheet: hardware decode path failed, using software decode" >&2
exec "$FFMPEG" -v error -y -skip_nonref_fps "12/$D" -i "$SRC" \
  -vf "fps=12/$D,scale=480:-2,tile=4x3" -frames:v 1 "$NV_OUT/sheet.jpg"
