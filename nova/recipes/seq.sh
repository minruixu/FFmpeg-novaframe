#!/bin/sh
# seq: a window of a source clip -> a retimed, motion-interpolated 25 fps JPEG sequence for the engine.
#
# The command is the starting design's. It runs under the background QoS class (taskpolicy -c
# background): the work of this task is one thread of minterpolate, and under that class the
# scheduler keeps it on the efficiency cluster at its lowest frequency instead of a performance
# core at full frequency. Measured on the same build: 4.3 times the run time for a quarter of the
# energy and about 1 W of extra power instead of 17 W (journal 003). The output is the same bytes.
set -eu
mkdir -p "$NV_OUT/seq"
VF="crop=$CROP,scale=$OW:$OH:flags=lanczos,setpts=$PTS_SCALE*(PTS-STARTPTS),minterpolate=fps=$INTERP:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1,fps=$INTERP,format=yuvj420p"
exec taskpolicy -c background nice -n 10 "$FFMPEG" -v error -y -ss "$T_IN" -t "$T_SPAN" -i "$SRC" -an -vf "$VF" \
  -frames:v "$NFRAMES" -q:v 2 -threads 4 "$NV_OUT/seq/f%05d.jpg"
