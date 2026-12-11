#!/bin/sh
# sheet: the master -> one check sheet of 12 evenly spaced frames (4x3 tiles, 480 px wide each).
# Starting design: the command the current pipeline runs.
set -eu
D=$("$FFPROBE" -v error -show_entries format=duration -of csv=p=0 "$SRC")
exec "$FFMPEG" -v error -y -i "$SRC" -vf "fps=12/$D,scale=480:-2,tile=4x3" -frames:v 1 "$NV_OUT/sheet.jpg"
