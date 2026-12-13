#!/bin/sh
# master: engine frames (JPEG sequence) plus the mix wav -> the film master (H.264 + AAC in mp4).
#
# The starting design's command with three changes (lineage enc, journal 001 and 002; lineage
# x264, journal 002). Colour handling, crf, audio and container options are untouched.
#
# 1. taskpolicy -c background
#    Caps the process at the "background" quality-of-service class. On this machine (M5 Max:
#    6 "Super" cores and two clusters of 6 "Performance" cores) macOS then keeps every thread of
#    the process on one Performance cluster at its lowest clock, about 1.5 GHz, instead of on the
#    Super cores at 4.3 GHz. The same instructions take about 3.6 times the CPU time and about a
#    fifth of the energy, and the machine draws about 3 W above idle instead of 27 W. Which core
#    runs x264 does not change its output.
#
# 2. -threads 9 (was 4)
#    x264 frame threads. Under the background class the process has six cores
#    (sysctl hw.perflevel1.cpusperl2); x264's own rule is 1.5 threads per core. With 4 threads
#    only 2.9 of the six cores were busy and the run took 3.6 times as long as the starting
#    design (the limit is 3); with 9 threads 5 cores are busy; 12 threads brought nothing more.
#
# 3. -preset veryfast (was slow) with three rate allocation settings put back to the values
#    the previous recipe ("fast") had
#    An x264 preset bundles two kinds of settings. Analysis effort (sub-pixel search, RD mode
#    decision, number of reference frames) decides how small the stream gets at a given quality
#    and costs the CPU time. Rate allocation decides which quantiser each block gets in crf
#    mode, i.e. where quality and size land, and costs next to nothing. At crf 15 (about
#    42 Mbit/s) analysis effort buys almost no compression, so the cheapest preset that still
#    has x264's look-ahead is used for it, and the three rate allocation settings that the
#    faster presets change along the way are put back:
#      chroma-qp-offset=-2  x264 lowers the chroma quantiser by 2 whenever its psy-RD is active,
#                           which is only from "fast" upwards ("slow" and "fast" both had it);
#                           without it chroma PSNR is 1.1 dB lower.
#      rc-lookahead=30      the value of "fast" ("slow" looks 50 frames ahead, "veryfast" 10);
#                           the distance decides how far macroblock-tree lowers the quantiser
#                           of blocks that later frames reference.
#      trellis=1            the value of "fast" ("slow" uses 2, "veryfast" none); without
#                           trellis quantisation x264 uses a dead zone that drops more small
#                           coefficients: 6 % fewer bits and 0.3 dB less luma PSNR.
#    Measured on the 5 s test input against "slow" (the starting design): 0.24 of the CPU time,
#    file size +2.7 %, VMAF -0.11, 5th percentile -0.28, luma PSNR +0.01 dB, chroma PSNR -0.06
#    and -0.08 dB. Against the previous recipe ("fast"): 0.57 of the CPU time and about half
#    the energy.
#    What this gives up, and what the readings cannot show: at veryfast's sub-pixel level
#    (subme 2) x264 chooses block modes without rate-distortion optimisation, and its
#    psycho-visual term (psy-rd, which prefers keeping texture and grain over a better PSNR)
#    is not in effect, although the stream's parameter list still prints it. VMAF and PSNR do
#    not measure that term. Nobody has compared the pictures by eye. The previous recipe keeps
#    both and differs in this one place:
#      -preset fast -x264-params dpb-size=5
#    -x264-params dpb-size=5: "veryfast" searches 1 reference frame where "slow" searched 5, and
#    x264 derives the stream's level from the decoder buffer that implies: it would signal level
#    4.0 (ceiling 25 Mbit/s, below this master's bitrate) instead of the starting design's 5.0.
#    dpb-size=5 declares the same 5-frame buffer as before, so the level stays what it was for
#    any frame size; it does not change how many frames are searched.
set -eu
exec nice -n 10 taskpolicy -c background "$FFMPEG" -y -loglevel error -framerate "$FPS" -start_number "$START" -i "$FRAMES" \
  -i "$AUDIO" -map 0:v -map 1:a -c:a aac -b:a 320k -shortest \
  -c:v libx264 -preset veryfast -x264-params dpb-size=5:chroma-qp-offset=-2:rc-lookahead=30:trellis=1 -crf 15 -pix_fmt yuv420p \
  -color_primaries bt709 -color_trc bt709 -colorspace bt709 -threads 9 \
  -movflags +faststart "$NV_OUT/master.mp4"
