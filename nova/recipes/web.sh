#!/bin/sh
# web: the master -> the bitrate-limited version published on the site (H.264 + AAC in mp4).
#
# The starting design's command with three changes (lineages enc and x264; enc journal 001 to
# 003, x264 journal 001 and 003). Bitrate, VBV, scaling, audio and container options are untouched;
# x264 still picks its own thread count.
#
# 1. -bg_share 85 (an ffmpeg-nova option, off by default)
#    macOS offers this job two places to run. As started here (no scheduling class): about ten
#    cores of all three clusters near their top clocks; the starting design drew 74 W above
#    idle that way, 96 W at the peak. In the "background" state that the master recipe uses:
#    six efficiency-tier cores at their lowest clock, about half the energy for the same work,
#    but 3.7 to 4 times the starting design's run time, which is over the 3x limit. With
#    -bg_share 85 ffmpeg alternates between the two: planned slices of 340 ms in the
#    background state and 60 ms out of it (measured: about 420 and 80 ms, because timers of a
#    process in the background state fire late; the share is what is kept), 85 % of the run
#    time in the background state. About half of the work is then done in each state.
#    Measured on the 5 s test input against the previous recipe (taskpolicy -c utility, no
#    -bg_share), both still searching three reference frames (change 3 below came later):
#    0.73 of the energy; 13 W instead of 51 W above idle on average; the highest one-second
#    reading 21 W instead of 70 W; 2.8 times the run time (1.98 times the starting design's).
#    The pictures are not affected: the same instructions run, on other cores and at another
#    clock. In the background state macOS also throttles the process's disk I/O.
#    Why 85: the share is the one number that trades run time for energy, and at 85 the job
#    stays a third below the 3x limit on the test input.
#    Why no taskpolicy -c utility any more: a process under that cap that enters the
#    background state while it runs does not get the background state's cores and clock
#    (measured: both efficiency clusters stay near 3 GHz; the job took about twice as long
#    for at most a tenth less energy).
#
# 2. -hwaccel videotoolbox
#    The input is a 40 Mbit/s H.264 master; decoding it in software was 12-25 % of the job's CPU
#    time. The hardware decoder delivers the same pictures (H.264 decoding is exact), which are
#    copied back and handed to x264 as before. If the hardware decoder cannot be used ffmpeg
#    falls back to software decoding by itself.
#
# 3. -preset medium (was slow), searching 2 reference frames instead of 3
#    At 7 Mbit/s on the 5 s test input, medium needs 0.66 of slow's CPU time and scores the same
#    (VMAF +0.04, 5th percentile +0.14, PSNR +0.11 dB; file 3 % larger, inside the bitrate
#    control's own run-to-run variation). "fast" was not taken: VMAF -0.73, 5th percentile -1.49.
#    -x264-params ref=2:mixed-refs=0: 62 % of this job's CPU time is motion search, and the
#    search is repeated per reference frame (with mixed-refs: per reference frame for every
#    8x8 block). On this kind of picture the third frame finds almost nothing the first two do
#    not: against medium as it is, 0.83 of the CPU time for VMAF -0.11, 5th percentile -0.21
#    (run-to-run variation of this job: 0.05 and 0.2). What "fast" loses comes from its
#    other change, RD mode decision in B-frames (subme 6: VMAF -0.48, 5th percentile -1.34);
#    that one is kept.
#    -x264-params dpb-size=5: fewer reference frames are searched than slow's 5; x264 would
#    then signal level 4.0 instead of the starting design's 5.0. dpb-size=5 declares the same
#    5-frame decoder buffer as before, so the published file keeps its level; it does not change
#    how many frames are searched. (Without it the file would be level 4.0, which more devices
#    accept; that is a choice for the owner, not made here.)
#
# The "cool" profile (NV_PROFILE=cool: the job may take 6 times the starting design's run time
# instead of 3; lineage cool, journal 001). The same encode - same preset and x264 settings,
# bitrate control, hardware decode of the input, x264 thread count - with the whole process
# under the "background" class for the whole run instead of 85 % of it, and therefore without
# -bg_share. All threads then run on one Performance cluster (six cores) at its lowest clock,
# about 1.5 GHz: the machine draws 3-4 W above idle instead of about 13 W, for roughly 3.6
# times the starting design's run time on a 5 s master (measured before the search of the
# third reference frame was removed; that change shortens both profiles alike). The normal
# profile cannot use this only because of its 3x time limit. This branch is complete in itself
# and does not depend on the normal command below.
set -eu
if [ "${NV_PROFILE:-normal}" = cool ]; then
  exec nice -n 10 taskpolicy -c background "$FFMPEG" -v error -y -threads 4 -hwaccel videotoolbox -i "$SRC" \
    -vf "scale=-2:'min(1080,ih)'" \
    -c:v libx264 -preset medium -x264-params dpb-size=5:ref=2:mixed-refs=0 -profile:v high -pix_fmt yuv420p \
    -b:v 7M -maxrate 8M -bufsize 16M \
    -movflags +faststart -c:a aac -b:a 192k "$NV_OUT/web.mp4"
fi
exec nice -n 10 "$FFMPEG" -v error -y -bg_share 85 -threads 4 -hwaccel videotoolbox -i "$SRC" -vf "scale=-2:'min(1080,ih)'" \
  -c:v libx264 -preset medium -x264-params dpb-size=5:ref=2:mixed-refs=0 -profile:v high -pix_fmt yuv420p -b:v 7M -maxrate 8M -bufsize 16M \
  -movflags +faststart -c:a aac -b:a 192k "$NV_OUT/web.mp4"
