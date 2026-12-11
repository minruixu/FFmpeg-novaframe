#!/bin/sh
# master: engine frames (JPEG sequence) plus the mix wav -> the film master (H.264 + AAC in mp4).
#
# The starting design's command with three changes (lineage enc, journal 001 and 002). Colour
# handling, crf, audio and container options are untouched.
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
# 3. -preset fast (was slow)
#    At crf 15 (about 42 Mbit/s) most of x264's work is spent on the residual, and the slower
#    presets' extra steps (trellis on every mode decision, RD refinement, 5 reference frames) buy
#    almost no compression there. Measured on the 5 s test input against slow: 0.40 of the CPU
#    time, file size +0.5 %, VMAF -0.06, luma PSNR +0.16 dB, chroma PSNR -0.06 dB. "faster" was
#    not taken: it turns off RD mode decision and loses 1.2 dB of chroma PSNR.
#    -x264-params dpb-size=5: "fast" searches 2 reference frames where "slow" searched 5, and
#    x264 derives the stream's level from the decoder buffer that implies: it would signal level
#    4.0 (ceiling 25 Mbit/s, below this master's bitrate) instead of the starting design's 5.0.
#    dpb-size=5 declares the same 5-frame buffer as before, so the level stays what it was for
#    any frame size; it does not change how many frames are searched.
set -eu
exec nice -n 10 taskpolicy -c background "$FFMPEG" -y -loglevel error -framerate "$FPS" -start_number "$START" -i "$FRAMES" \
  -i "$AUDIO" -map 0:v -map 1:a -c:a aac -b:a 320k -shortest \
  -c:v libx264 -preset fast -x264-params dpb-size=5 -crf 15 -pix_fmt yuv420p \
  -color_primaries bt709 -color_trc bt709 -colorspace bt709 -threads 9 \
  -movflags +faststart "$NV_OUT/master.mp4"
