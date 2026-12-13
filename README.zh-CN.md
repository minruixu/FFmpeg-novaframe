<h1 align="center">FFmpeg-novaframe</h1>

<p align="center">
  <b>为 Apple 芯片调校的 FFmpeg 9.1：渲染视频，不再发烫。</b><br>
  由 <a href="https://novaframecreative.com/">NovaFrame</a> 为自己的渲染流程开发。
</p>

<p align="center">
  <a href="https://github.com/FFmpeg/FFmpeg/tree/n9.1"><img alt="基于 FFmpeg n9.1" src="https://img.shields.io/badge/base-FFmpeg%20n9.1-2370cd"></a>
  <img alt="平台：macOS，Apple 芯片" src="https://img.shields.io/badge/platform-macOS%20%C2%B7%20Apple%20silicon-555555">
  <a href="LICENSE.md"><img alt="许可：LGPL / GPL" src="https://img.shields.io/badge/license-LGPL%20%2F%20GPL-555555"></a>
  <a href="https://novaframecreative.com/"><img alt="NovaFrame 出品" src="https://img.shields.io/badge/by-NovaFrame-191919"></a>
</p>

<p align="center"><a href="README.md">English</a> · <b>简体中文</b></p>

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="nova/docs/img/headline-dark.svg">
  <img alt="总览：六项任务合计能耗 1,399 焦降到 132 焦（−91%）；平均额外功率 31.4 瓦降到 4.8 瓦（−85%）；最高功率峰值 107 瓦降到 29 瓦（−73%）；芯片最高温度 102 ℃ 降到 48 ℃。" src="nova/docs/img/headline-light.svg" width="100%">
</picture>
</p>

FFmpeg-novaframe 是 [FFmpeg](https://ffmpeg.org/) n9.1 的一个分支，由新加坡的视频制作与动效设计工作室
[NovaFrame](https://novaframecreative.com/) 维护。它只有一个目的：让工作室日常的渲染工作在 MacBook
上跑得尽量省电、尽量不发热。目标是发热最低，所以它愿意用时间去换能耗；下面每一个结果，都是在输出与原流程的
输出核对通过之后才算数的。

同样的六项渲染任务，现在的能耗**不到原来的十分之一**（原来指官方 FFmpeg 加工作室原有的命令），
笔记本在运行它们时高出空闲的功率**不到 5 瓦**，原来是 31 瓦。

## 结果

整机能耗（高出空闲的部分），在 MacBook Pro（Apple M5 Max）上测得，原流程 → 本分支。
10 秒素材，每项任务测三次取中位数。图中文字为英文，数值与下表一致。

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="nova/docs/img/energy-dark.svg">
  <img alt="各任务能耗，原流程到本分支：母版编码 820 焦到 38.4 焦（−95%）；网站版编码 271 焦到 75.4 焦（−72%）；检查图 26.8 焦到 2.9 焦（−89%）；转帧 258 焦到 5.9 焦（−98%）；素材导入 12.3 焦到 6.8 焦（−44%）；分段编码 10.5 焦到 2.7 焦（−74%）。" src="nova/docs/img/energy-light.svg" width="100%">
</picture>
</p>

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="nova/docs/img/power-temperature-dark.svg">
  <img alt="各任务的平均额外功率和芯片最高温度，原流程对本分支。数值见下表。" src="nova/docs/img/power-temperature-light.svg" width="100%">
</picture>
</p>

| 任务 | 每次能耗 | 平均额外功率 | 芯片最高温度 | 输出核对 |
|---|---|---|---|---|
| **母版编码**（Film master encode）<br><sub>JPEG 帧序列 + 混音 → H.264 CRF 15</sub> | 820&nbsp;J&nbsp;→ **38.4&nbsp;J**（−95%） | 30.7&nbsp;W&nbsp;→ **3.1&nbsp;W** | 89&nbsp;℃&nbsp;→ **38&nbsp;℃** | VMAF / PSNR 在容差内 |
| **网站版编码**（Web delivery encode）<br><sub>母版 → H.264 7 Mbit/s</sub> | 271&nbsp;J&nbsp;→ **75.4&nbsp;J**（−72%） | 84.2&nbsp;W&nbsp;→ **13.0&nbsp;W** | 102&nbsp;℃&nbsp;→ **48&nbsp;℃** | VMAF / PSNR 在容差内 |
| **检查图**（Contact sheet）<br><sub>从母版里取 12 帧</sub> | 26.8&nbsp;J&nbsp;→ **2.9&nbsp;J**（−89%） | 58.1&nbsp;W&nbsp;→ **3.0&nbsp;W** | 93&nbsp;℃&nbsp;→ **41&nbsp;℃** | 逐字节相同 |
| **转帧**（Frame-rate conversion）<br><sub>裁切、缩放、运动插帧</sub> | 258&nbsp;J&nbsp;→ **5.9&nbsp;J**（−98%） | 20.4&nbsp;W&nbsp;→ **0.9&nbsp;W** | 61&nbsp;℃&nbsp;→ **36&nbsp;℃** | 逐字节相同 |
| **素材导入**（Ingest）<br><sub>4K HEVC → 代理、缩略图、音频</sub> | 12.3&nbsp;J&nbsp;→ **6.8&nbsp;J**（−44%） | 10.1&nbsp;W&nbsp;→ **6.3&nbsp;W** | 46&nbsp;℃&nbsp;→ **41&nbsp;℃** | 画质读数相同 |
| **分段编码**（Segment encode）<br><sub>4K HEVC → 1080p H.264，硬件</sub> | 10.5&nbsp;J&nbsp;→ **2.7&nbsp;J**（−74%） | 23.9&nbsp;W&nbsp;→ **5.5&nbsp;W** | 55&nbsp;℃&nbsp;→ **41&nbsp;℃** | 读数高于原流程 |
| **六项合计** | 1,399&nbsp;J&nbsp;→ **132&nbsp;J**（−91%） | 31.4&nbsp;W&nbsp;→ **4.8&nbsp;W** | | |

**在没有参与调校的素材上。** 同一个构建又在调校过程中始终没有用过的素材上测了一遍（一部竖版片子和另一段相机素材）：
1,036 J → **81 J**（−92%），平均额外功率 30.4 W → **3.7 W**，全部输出核对通过。

## 这些差别从哪里来

| 改动 | 位置 | 做了什么 | 实测效果 |
|---|---|---|---|
| **在最省电的频率上干活** | 配方；新选项 `-bg_share` | 让吃 CPU 的编码跑在能效核心簇的最低频率上：那里每条指令约 0.10 纳焦，全速时约 0.3 纳焦。`-bg_share N` 让任务把 N% 的运行时间放在那里、其余时间全速，赶时间的任务也能用。 | 网站版编码：平均额外功率 84 W → 13 W |
| **编码力度与码率相称** | 配方 | CRF 15 时，x264 的分析力度几乎换不来压缩率。母版保留决定画质的码率分配设置，去掉不起作用的分析。 | 母版：CPU 时间是 `slow` 预设的 0.24 倍 |
| **重写运动插帧** | `libavfilter/vf_minterpolate.c` | 双向补偿改为按块累加，不再建逐像素的记录表（原来占滤镜 92% 的时间）；运动搜索用上 NEON。输出逐位不变。 | 同样的画面，能耗约为原来的 15% |
| **硬件解码去掉暗藏的一遍拷贝** | `libavcodec/videotoolbox.c` | FFmpeg 向 VideoToolbox 要"兼容 OpenGL"的缓冲，系统因此把每一帧多拷一遍。本分支直接交出解码器自己的缓冲。 | 解码辅助进程指令数少 29%，输出不变 |
| **解码 → 缩放 → 编码零拷贝** | `libavfilter/vf_scale_vt.c` | `scale_vt` 的新选项（`optimal_coefs`、`format`）让画面从硬件解码器到硬件编码器全程留在显存里。 | 仅这一步：每段 4.3 J → 3.2 J |
| **没人看的帧不解码** | `libavcodec/h264dec.c` | `-skip_nonref_fps` 告诉 H.264 解码器调用方最终保留的帧率，会被丢掉的非参考帧就不再解码。 | 检查图：26.8 J → 2.9 J（与硬件解码合计） |

所有新选项默认关闭。每项改动背后的推理、测量和走不通的路，都记在 [`nova/lineages/`](nova/lineages/) 的日志里。

## 快速上手

```sh
git clone https://github.com/minruixu/FFmpeg-novaframe.git
cd FFmpeg-novaframe

# 需要 pkg-config 能找到 x264、x265、libvpx 和 zimg
# （用不到的可以从 nova/build.conf 里删掉）
nova/build.sh _build 8          # 源码树外构建，8 个并行任务
_build/ffmpeg -version
```

**编码时不让风扇转。** 85% 的运行时间放在能效核心簇上：

```sh
ffmpeg -bg_share 85 -hwaccel videotoolbox -i master.mp4 \
       -c:v libx264 -preset medium -b:v 7M -maxrate 8M -bufsize 16M \
       -c:a aac -b:a 192k -movflags +faststart web.mp4
```

**不赶时间？** 整个任务都放在那里：

```sh
taskpolicy -c background ffmpeg -framerate 25 -i frames/%05d.jpg -i mix.wav \
       -c:v libx264 -preset veryfast -crf 15 -pix_fmt yuv420p -threads 9 \
       -x264-params dpb-size=5:chroma-qp-offset=-2:rc-lookahead=30:trellis=1 \
       -c:a aac -b:a 320k -shortest -movflags +faststart master.mp4
```

**全程硬件。** 画面从解码器到编码器不离开显存：

```sh
ffmpeg -hwaccel videotoolbox -hwaccel_output_format videotoolbox_vld -i clip.mov \
       -vf scale_vt=1920:1080:optimal_coefs=1:format=nv12 \
       -c:v h264_videotoolbox -q:v 68 segment.mp4
```

**从长片里取几帧。** 只解码 `fps` 滤镜会保留的画面（这里是每 5 秒一帧）：

```sh
ffmpeg -hwaccel videotoolbox -skip_nonref_fps 0.2 -i master.mp4 \
       -vf "fps=0.2,scale=480:-2,tile=4x3" -frames:v 1 sheet.jpg
```

六项被测任务的完整命令和每个参数的来由，在 [`nova/recipes/`](nova/recipes/)。

## 数字是怎么测的

- **整机功率**，读自 Mac 的系统管理控制器。只有这个读数包含硬件编解码器、内存，以及替 FFmpeg 干活的系统进程。
  一项任务的能耗，是机器高出空闲水平的那一部分；空闲水平在每次运行前后各测一次。
- **每项任务测三次**，取中位数。测量时若有别的进程在忙，这次测量作废重测。
- **每个输出都要核对**：由固定的评测器检查容器、编码、档次、级别、帧数，并对照参考画面计算 VMAF、PSNR、SSIM。
  画质、体积、用时的限制事先定好，越过任何一条，结果作废。
- **留出素材。** 最终复核用的是调校过程中从未见过的素材。
- **机器：** MacBook Pro，Apple M5 Max（18 核），64 GB，macOS 27.2。

上面的图由 [`nova/docs/make_charts.py`](nova/docs/make_charts.py) 绘制。

## 仓库结构

| 路径 | 内容 |
|---|---|
| [`nova/recipes/`](nova/recipes/) | 六项被测任务，带注释的 shell 脚本 |
| [`nova/build.sh`](nova/build.sh)、[`nova/build.conf`](nova/build.conf) | 源码树外构建及其 configure 参数 |
| [`nova/lineages/`](nova/lineages/) | 每条工作线的日志和笔记：假设、预测、测量、结论 |
| [`nova/docs/`](nova/docs/) | 本页的图和绘图脚本 |
| 其余 | FFmpeg n9.1；上游自己的 README 保留为 [`README.FFmpeg.md`](README.FFmpeg.md) |

## 兼容性

本分支跟随 FFmpeg n9.1 发行版，构建方式与上游相同。`nova/` 之外改了 9 个源文件和 2 个文档文件，共约 640 行。
有一处默认行为与上游不同：经 VideoToolbox `hw_device_ctx` 接口解码得到的帧是解码器自己的缓冲，请当作只读
（用 `hwmap` 时写 `mode=read`）。

## 关于 NovaFrame

[NovaFrame](https://novaframecreative.com/) 是新加坡的视频制作与动效设计工作室，制作企业影片、产品发布、
3D 讲解片和社交媒体广告。这个分支源于一件事：让工作室自己的渲染流程，在剪辑用的笔记本上凉快地跑完。

## 许可

FFmpeg-novaframe 的发布条款与 FFmpeg 相同：LGPL v2.1 或更高版本，可选部分为 GPL。`nova/build.conf`
里的构建配置启用了 GPL 组件（x264、x265），由此得到的二进制为 GPL。见 [`LICENSE.md`](LICENSE.md)。

FFmpeg 是 Fabrice Bellard 的商标。本项目与 FFmpeg 项目没有隶属关系，也未获其背书。
