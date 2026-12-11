#!/bin/sh
# seq: a window of a source clip -> a retimed, motion-interpolated 25 fps JPEG sequence for the engine.
# Starting design: the command the current pipeline runs.
set -eu
mkdir -p "$NV_OUT/seq"
VF="crop=$CROP,scale=$OW:$OH:flags=lanczos,setpts=$PTS_SCALE*(PTS-STARTPTS),minterpolate=fps=$INTERP:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1,fps=$INTERP,format=yuvj420p"
exec nice -n 10 "$FFMPEG" -v error -y -ss "$T_IN" -t "$T_SPAN" -i "$SRC" -an -vf "$VF" \
  -frames:v "$NFRAMES" -q:v 2 -threads 4 "$NV_OUT/seq/f%05d.jpg"
