<h1 align="center">FFmpeg-novaframe</h1>

<p align="center">
  <b>FFmpeg 9.1, tuned to render video on Apple silicon without the heat.</b><br>
  Developed by <a href="https://novaframecreative.com/">NovaFrame</a> for its own rendering pipeline.
</p>

<p align="center">
  <a href="https://github.com/FFmpeg/FFmpeg/tree/n9.1"><img alt="Based on FFmpeg n9.1" src="https://img.shields.io/badge/base-FFmpeg%20n9.1-2370cd"></a>
  <img alt="Platform: macOS on Apple silicon" src="https://img.shields.io/badge/platform-macOS%20%C2%B7%20Apple%20silicon-555555">
  <a href="LICENSE.md"><img alt="License: LGPL / GPL" src="https://img.shields.io/badge/license-LGPL%20%2F%20GPL-555555"></a>
  <a href="https://novaframecreative.com/"><img alt="A NovaFrame project" src="https://img.shields.io/badge/by-NovaFrame-191919"></a>
</p>

<p align="center"><b>English</b> · <a href="README.zh-CN.md">简体中文</a></p>

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="nova/docs/img/headline-dark.svg">
  <img alt="Headline results: energy for the six-task workload 1,399 J to 132 J (−91%); mean extra power 31.4 W to 4.8 W (−85%); highest power peak 107 W to 29 W (−73%); hottest CPU temperature 102 °C to 48 °C." src="nova/docs/img/headline-light.svg" width="100%">
</picture>
</p>

FFmpeg-novaframe is a fork of [FFmpeg](https://ffmpeg.org/) n9.1 maintained by
[NovaFrame](https://novaframecreative.com/), a video production and motion design studio in
Singapore. It has one purpose: do a studio's everyday render work on a MacBook with as little
energy and heat as possible. The goal is low heat first, so the fork spends time where that
buys energy, and every result below was accepted only after the output had been checked
against the original pipeline's.

The same six render tasks now need **less than a tenth of the energy** they needed with stock
FFmpeg and the studio's original commands, and the laptop runs them at **under 5 W** above idle
instead of 31 W.

## Results

Whole-machine energy above idle on a MacBook Pro (Apple M5 Max), original pipeline → this fork.
Ten-second inputs, median of three measurements per task.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="nova/docs/img/energy-dark.svg">
  <img alt="Energy per task, original pipeline to this fork: film master encode 820 J to 38.4 J (−95%); web delivery encode 271 J to 75.4 J (−72%); contact sheet 26.8 J to 2.9 J (−89%); frame-rate conversion 258 J to 5.9 J (−98%); ingest 12.3 J to 6.8 J (−44%); segment encode 10.5 J to 2.7 J (−74%)." src="nova/docs/img/energy-light.svg" width="100%">
</picture>
</p>

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="nova/docs/img/power-temperature-dark.svg">
  <img alt="Mean extra power and peak CPU temperature per task, original pipeline against this fork. The values are in the table below." src="nova/docs/img/power-temperature-light.svg" width="100%">
</picture>
</p>

| Task | Energy per run | Mean extra power | Peak CPU temperature | Output check |
|---|---|---|---|---|
| **Film master encode**<br><sub>JPEG frames + mix → H.264 CRF 15</sub> | 820&nbsp;J&nbsp;→ **38.4&nbsp;J** (−95%) | 30.7&nbsp;W&nbsp;→ **3.1&nbsp;W** | 89&nbsp;°C&nbsp;→ **38&nbsp;°C** | passes the VMAF / PSNR tolerance |
| **Web delivery encode**<br><sub>master → H.264 at 7 Mbit/s</sub> | 271&nbsp;J&nbsp;→ **75.4&nbsp;J** (−72%) | 84.2&nbsp;W&nbsp;→ **13.0&nbsp;W** | 102&nbsp;°C&nbsp;→ **48&nbsp;°C** | passes the VMAF / PSNR tolerance |
| **Contact sheet**<br><sub>12 frames picked from the master</sub> | 26.8&nbsp;J&nbsp;→ **2.9&nbsp;J** (−89%) | 58.1&nbsp;W&nbsp;→ **3.0&nbsp;W** | 93&nbsp;°C&nbsp;→ **41&nbsp;°C** | byte-identical |
| **Frame-rate conversion**<br><sub>crop, scale, motion interpolation</sub> | 258&nbsp;J&nbsp;→ **5.9&nbsp;J** (−98%) | 20.4&nbsp;W&nbsp;→ **0.9&nbsp;W** | 61&nbsp;°C&nbsp;→ **36&nbsp;°C** | byte-identical |
| **Ingest**<br><sub>4K HEVC → proxy, thumbnails, audio</sub> | 12.3&nbsp;J&nbsp;→ **6.8&nbsp;J** (−44%) | 10.1&nbsp;W&nbsp;→ **6.3&nbsp;W** | 46&nbsp;°C&nbsp;→ **41&nbsp;°C** | same quality readings |
| **Segment encode**<br><sub>4K HEVC → 1080p H.264, hardware</sub> | 10.5&nbsp;J&nbsp;→ **2.7&nbsp;J** (−74%) | 23.9&nbsp;W&nbsp;→ **5.5&nbsp;W** | 55&nbsp;°C&nbsp;→ **41&nbsp;°C** | scores above the original |
| **All six tasks** | 1,399&nbsp;J&nbsp;→ **132&nbsp;J** (−91%) | 31.4&nbsp;W&nbsp;→ **4.8&nbsp;W** | | |

**On material it was never tuned on.** The same build was then measured on a vertical film and
a different camera clip that were kept out of the tuning work: 1,036 J → **81 J** (−92%), and
30.4 W → **3.7 W** of mean extra power, with every output check passed.

## What makes the difference

| Change | Where | What it does | Measured effect |
|---|---|---|---|
| **Work at the cheapest clock** | recipes; new option `-bg_share` | Runs CPU-bound encodes on the efficiency-tier cluster at its lowest clock, where an instruction costs about 0.10 nJ instead of about 0.3 nJ. `-bg_share N` lets a job spend N% of its run time there and the rest at full speed, so jobs with a deadline can use it too. | Web encode: 84 W → 13 W of mean extra power |
| **Encoder effort matched to the bitrate** | recipes | At CRF 15, x264's analysis effort buys almost no compression. The master keeps the rate-allocation settings that decide quality and drops the analysis that does not. | Master: 0.24× the CPU time of preset `slow` |
| **Motion interpolation rewritten** | `libavfilter/vf_minterpolate.c` | Bidirectional compensation accumulates per block instead of building a per-pixel table (formerly 92% of the filter's time); the motion search uses NEON. The output is bit-exact. | The same frames for about 15% of the energy |
| **Hardware decode without the hidden copy** | `libavcodec/videotoolbox.c` | FFmpeg asked VideoToolbox for OpenGL-compatible buffers, which made the system copy every decoded frame once more. The fork hands out the decoder's own buffers. | 29% fewer instructions in the decode helper; identical output |
| **Zero-copy decode → scale → encode** | `libavfilter/vf_scale_vt.c` | New `scale_vt` options (`optimal_coefs`, `format`) keep frames in GPU memory from the hardware decoder to the hardware encoder. | 4.3 J → 3.2 J per segment for this step alone |
| **Skip frames nobody will see** | `libavcodec/h264dec.c` | `-skip_nonref_fps` tells the H.264 decoder which frame rate the caller will keep, so non-reference pictures that would be dropped are never decoded. | Contact sheet: 26.8 J → 2.9 J, together with hardware decode |

Every new option is off by default. The reasoning, the measurements and the dead ends behind
each change are in the journals under [`nova/lineages/`](nova/lineages/).

## Quick start

```sh
git clone https://github.com/minruixu/FFmpeg-novaframe.git
cd FFmpeg-novaframe

# x264, x265, libvpx and zimg must be visible to pkg-config
# (remove the ones you do not need from nova/build.conf)
nova/build.sh _build 8          # out-of-tree build with 8 jobs
_build/ffmpeg -version
```

**Encode without the fans.** Spend 85% of the run on the efficiency cluster:

```sh
ffmpeg -bg_share 85 -hwaccel videotoolbox -i master.mp4 \
       -c:v libx264 -preset medium -b:v 7M -maxrate 8M -bufsize 16M \
       -c:a aac -b:a 192k -movflags +faststart web.mp4
```

**Not in a hurry?** Keep the whole job there:

```sh
taskpolicy -c background ffmpeg -framerate 25 -i frames/%05d.jpg -i mix.wav \
       -c:v libx264 -preset veryfast -crf 15 -pix_fmt yuv420p -threads 9 \
       -x264-params dpb-size=5:chroma-qp-offset=-2:rc-lookahead=30:trellis=1 \
       -c:a aac -b:a 320k -shortest -movflags +faststart master.mp4
```

**Hardware end to end.** Frames stay in GPU memory from decoder to encoder:

```sh
ffmpeg -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i clip.mov \
       -vf scale_vt=1920:1080:optimal_coefs=1:format=nv12 \
       -c:v h264_videotoolbox -q:v 68 segment.mp4
```

**Grab a few frames from a long file.** Decode only what the `fps` filter will keep (here one
frame every five seconds):

```sh
ffmpeg -hwaccel videotoolbox -skip_nonref_fps 0.2 -i master.mp4 \
       -vf "fps=0.2,scale=480:-2,tile=4x3" -frames:v 1 sheet.jpg
```

The complete commands for the six measured tasks, with the reason for every parameter, are in
[`nova/recipes/`](nova/recipes/).

## How the numbers were measured

- **Whole-machine power**, read from the Mac's system management controller. It is the only
  reading that includes the hardware codecs, memory and the system processes that work on
  FFmpeg's behalf. A task's energy is what the machine drew above its idle level, which is
  measured before and after every run.
- **Three measurements per task**, median reported. A measurement taken while other processes
  were busy is discarded and repeated.
- **Every output is verified** by a fixed evaluator before a number counts: container, codec,
  profile, level, frame count, and VMAF, PSNR and SSIM against a reference. Limits on quality,
  file size and run time are fixed in advance, and a result that breaks one is void.
- **Held-out inputs.** The final check uses material that was never seen during tuning.
- **Machine:** MacBook Pro, Apple M5 Max (18 cores), 64 GB, macOS 27.2.

The figures above are drawn by [`nova/docs/make_charts.py`](nova/docs/make_charts.py).

## Repository layout

| Path | Contents |
|---|---|
| [`nova/recipes/`](nova/recipes/) | The six measured tasks as commented shell scripts |
| [`nova/build.sh`](nova/build.sh), [`nova/build.conf`](nova/build.conf) | Out-of-tree build and its configure flags |
| [`nova/lineages/`](nova/lineages/) | Journal and notebook of every line of work: hypothesis, prediction, measurement, verdict |
| [`nova/docs/`](nova/docs/) | Figures of this page and the script that draws them |
| everything else | FFmpeg n9.1; upstream's own README is kept as [`README.FFmpeg.md`](README.FFmpeg.md) |

## Compatibility

The fork tracks the FFmpeg n9.1 release and builds like upstream. Outside `nova/`, it changes
nine source files and two documentation files, about 640 lines in all. One default differs from
upstream: frames decoded
through the VideoToolbox `hw_device_ctx` API are the decoder's own buffers, so treat them as
read-only (with `hwmap`, use `mode=read`).

## About NovaFrame

[NovaFrame](https://novaframecreative.com/) is a video production and motion design studio in
Singapore: corporate films, product launches, 3D explainers and social ads. This fork came out
of making the studio's own render pipeline run cool on the laptops it is edited on.

## License

FFmpeg-novaframe is distributed under the same terms as FFmpeg: LGPL v2.1 or later, with
optional parts under the GPL. The build configuration in `nova/build.conf` enables GPL
components (x264, x265), which makes the resulting binaries GPL. See [`LICENSE.md`](LICENSE.md).

FFmpeg is a trademark of Fabrice Bellard. This project is not affiliated with or endorsed by
the FFmpeg project.
