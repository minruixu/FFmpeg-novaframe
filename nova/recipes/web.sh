#!/bin/sh
# web: the master -> the bitrate-limited version published on the site (H.264 + AAC in mp4).
#
# The starting design's command with three changes (lineage enc, journal 001 to 003). Bitrate,
# VBV, scaling, audio and container options are untouched; x264 still picks its own thread count.
#
# 1. taskpolicy -c utility
#    Caps the process at the "utility" quality-of-service class. This job keeps about ten cores
#    busy; under the cap macOS runs all three core clusters 0.3-0.8 GHz below their top clocks:
#    0.81 of the energy for 1.17 times the run time. The "background" class used for the master
#    would need a third of the energy but 6.4 times the run time (it allows six slow cores, this
#    job uses ten fast ones), which is over the 3x limit.
#
# 2. -hwaccel videotoolbox
#    The input is a 40 Mbit/s H.264 master; decoding it in software was 12-25 % of the job's CPU
#    time. The hardware decoder delivers the same pictures (H.264 decoding is exact), which are
#    copied back and handed to x264 as before. If the hardware decoder cannot be used ffmpeg
#    falls back to software decoding by itself.
#
# 3. -preset medium (was slow)
#    At 7 Mbit/s on the 5 s test input, medium needs 0.66 of slow's CPU time and scores the same
#    (VMAF +0.04, 5th percentile +0.14, PSNR +0.11 dB; file 3 % larger, inside the bitrate
#    control's own run-to-run variation). "fast" was not taken: VMAF -0.73, 5th percentile -1.49.
#    -x264-params dpb-size=5: medium searches 3 reference frames where slow searched 5; x264 would
#    then signal level 4.0 instead of the starting design's 5.0. dpb-size=5 declares the same
#    5-frame decoder buffer as before, so the published file keeps its level; it does not change
#    how many frames are searched. (Without it the file would be level 4.0, which more devices
#    accept; that is a choice for the owner, not made here.)
set -eu
exec nice -n 10 taskpolicy -c utility "$FFMPEG" -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" -vf "scale=-2:'min(1080,ih)'" \
  -c:v libx264 -preset medium -x264-params dpb-size=5 -profile:v high -pix_fmt yuv420p -b:v 7M -maxrate 8M -bufsize 16M \
  -movflags +faststart -c:a aac -b:a 192k "$NV_OUT/web.mp4"
