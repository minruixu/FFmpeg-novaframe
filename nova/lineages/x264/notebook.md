# x264 谱系笔记

范围：`master`（权重 0.30）与 `web`（权重 0.20）在 `normal` 档（3 倍时间上限）下的配方，以及这两个任务依赖的
FFmpeg 源码 / 构建设置。x264 库本身是 `LAB/data/deps` 里预先编好的，改不了（要改写进 HARNESS_REQUESTS）。
R1 轮，harness h1。起点是 R0 之后的 `nova`（0c07201）。每次迭代后重写本文件。

## 1. 当前最优

尚无本谱系的候选。起点 = 本轮参照 `t1-0119-ref1`（未改动的 `nova`）：SCORE 0.2857 ± 0.0230。

| 任务 | above_J | rel | ±% | above_W | wall_s (x) | cpu_s | 簇（忙核 @ MHz） | 体积 / 画质 |
|---|---|---|---|---|---|---|---|---|
| master | 32.9 | 0.095 | 39（noisy） | 3.2 | 10.29 (0.80) | 50.3 | P1 4.30 @ 1420 | 26.48 MB (1.01x)，vmaf 98.60 p5 96.25 psnr 43.31 |
| web | 60.6 | 0.488 | 3 | 51.0 | 1.19 (0.71) | 11.0 | S 3.49 @ 3464，P0 2.38 @ 3517，P1 2.19 @ 3505 | 4.28 MB (1.05x)，vmaf 95.67 p5 91.38 psnr 39.71 |

两个任务占 t1 总分的 0.3×0.095 + 0.2×0.488 = 0.126（总分 0.2857 的 44 %），其中 web 0.098。

## 2. 已确认有效的机制

本谱系还没有。R0 的 `enc` 谱系确立的（本谱系直接沿用，不再重测）见 `nova/lineages/enc/notebook.md` 第 2 节：
background 工作点（一个 P 簇 6 核 @ 1.47 GHz，每单位功约五分之一的能量、3.6 倍 CPU 时间）；master 用 `fast`、
web 用 `medium` + 硬解 + utility。

## 3. 已确认无效或有害的做法

本谱系还没有。`enc` 的见其笔记第 3 节（web 整个搬进 background 超时；throughput tier 无效；background 下减 web
线程数无效；nv12 直通无效）。

## 4. 对 FFmpeg / 负载行为的事实性观察

- **web 现在的 CPU 时间去向（probe-0127-x264，带采样，只看份额）**：x264 线程池 94.6 %，lookahead 0.9 %，
  FFmpeg 自己的全部线程（解复用、硬解的软件侧、滤镜、AAC、封装）合计不到 3 %。按函数：运动估计 / 像素 / 运动补偿
  61.7 %（`me_search_ref` 10.2 %、`refine_subpel` 8.8 %、SATD 8.8 %、`get_ref` 6.6 %），分析 / 预测 14.8 %，
  变换量化 5.9 %，trellis 4.5 %，RD 计数 4.1 %，熵编码 3.2 %。即 web 的计算是运动搜索，不是残差。
- **master 现在的 CPU 时间去向（probe-0128-x264）**：x264 线程池 86.7 %，lookahead 5.2 %，MJPEG 解码 4.8 %，
  swscale 1.9 %。按函数：运动估计类 50.4 %，trellis 11.3 %，分析 10.5 %，熵编码 8.5 %，RD 计数 5.3 %，变换量化 4.9 %。
- **每条指令的 CPU 能量（probe-0127，线程计数器）**：S 核 @ 约 3.9 GHz 0.404 nJ，P 核 @ 约 3.9 GHz 0.261 nJ；
  background 下 P 核 @ 1.4 GHz 约 0.1 nJ（由 0.37 J / CPU 秒推算）。没有办法让一个非 background 的进程只用 P 簇。
- **`faster` 档色度 PSNR 掉 1.2 dB（enc 002）的原因在源码里**：x264 `encoder/encoder.c:1218-1227`，psy-rd 只在
  subme ≥ 6 时生效，生效时把色度 QP 偏移减 2；subme < 6 的档位没有这个 −2。用 `chroma-qp-offset=-2` 可以单独补回，
  与 RD 模式判决本身无关。（尚未测。）
- **subme 6 和 7 的亚像素搜索次数相同**（`encoder/me.c:38-50`），差别只在 B 帧是否做 RD 模式判决
  （`encoder/analyse.c:301`，B 帧的 subme 自动减 1）。
- **x264 的构建**（`LAB/data/deps-src/build-x264.log`）：`-O3 -ffast-math -fno-tree-vectorize`，没有 `-mcpu`，没有 LTO，
  `interlaced: yes`、`bit depth: all`、`chroma format: all`。trellis 和 CABAC 的 RD 计数在 AArch64 上是 C（x86 有汇编）。
- web 在 t1 上一次只跑 1.19 s，评估器在一个窗口里重复 11 次；master 一次 10.3 s，只比空闲高约 3 W，
  above_J 的 ±% 是 39，变体之间只能用 cpu_s、wall、tree_cpu_j 比较。
- 素材是带颗粒的实拍画面加字幕条（不是纯图形动画）。

## 5. 未解决的问题和下一步候选假设

1. web：在 utility 与 background 之间按时间分配（FFmpeg 里一个默认关闭的选项），用 3 倍时间上限里的余量换能量。
   线性模型：75 % 的时间在 background → web 约 0.37、用时约 1.8 倍。
2. master：比 `fast` 更快的档位，并把两个副作用补回去（色度 QP 偏移、码率）。background 下 above_J ≈ 0.6 J × cpu_s。
3. web：`medium` → `fast` 的四个差别（ref、subme、weightp、lookahead）里哪一个带来 enc 测到的 −0.6 VMAF；
   运动搜索占 62 %，ref 3 → 2 若不掉画质可省约一成。
4. 两个 background 进程会不会落到两个 P 簇（那样 background 的吞吐翻倍）：未测；即使成立，x264 一个进程也用不上，
   只有分段并行编码能用，那会改变码流结构，需要裁定。
