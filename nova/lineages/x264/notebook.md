# x264 谱系笔记

范围：`master`（权重 0.30）与 `web`（权重 0.20）在 `normal` 档（3 倍时间上限）下的配方，以及这两个任务依赖的
FFmpeg 源码 / 构建设置。x264 库本身是 `LAB/data/deps` 里预先编好的，改不了（要改写进 HARNESS_REQUESTS）。
R1 轮，harness h1。起点是 R0 之后的 `nova`（0c07201）。每次迭代后重写本文件。

## 1. 当前最优

提交 `x264 #001 keep`（源码选项 `-bg_share` / `-bg_period`，web 配方 `-bg_share 85`、不套 utility 上限）。
完整 t1：`t1-0171-x264`，SCORE 0.2828 ± 0.0110（参照 `t1-0119-ref1` 0.2857 ± 0.0230，并列；见下）。t2 尚未测。

| 任务 | run | above_J | rel | ±% | above_W | peak_W | wall_s (x) | cpu_s | 体积 / 画质 |
|---|---|---|---|---|---|---|---|---|---|
| web 参照 | t1-0119-ref1 | 60.6 | 0.488 | 3 | 51.0 | 70.1 | 1.19 (0.71) | 11.0 | 4.28 MB，vmaf 95.67 p5 91.38 |
| web 现在 | t1-0149-x264 | 44.2 | 0.355 | 5 | 13.3 | 21.3 | 3.33 (1.98) | 19.3 | 4.19 MB，vmaf 95.65 p5 91.27 |
| master 参照（`fast`） | t1-0171-x264 | 31.0 | 0.090 | 16 | 2.9 | 6.0 | 10.66 (0.82) | 50.4 | 26.48 MB，vmaf 98.60 p5 96.25 |
| master 现在（002） | t1-0173-x264 | 16.3 | 0.047 | 18 | 2.6 | 7.4 | 6.15 (0.48) | 28.9 | 27.06 MB，vmaf 98.55 p5 96.07 |

完整 t1 的总分与参照并列是因为 nc_social 那一行被打扰（5.3 J；同一构建上重测 t1-0183-x264 是 3.7 J ± 12 %，参照 3.9 J）。
002（master：`veryfast` + 三项码率分配设置固定）已保留，待 t2。003（web：`ref=2:mixed-refs=0`）已保留，待 t2；
它是在参照的 web 配方上测的（t1-0157-x264：54.6 J ± 1.5 对 60.6 J ± 1.7，cpu_s −17.3 %，vmaf −0.11），
和 001 合在一起的 web 配方（本提交里的样子）还没有整体测过，这是下一个迭代的第一件事。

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

## 5. 进行中的三个迭代（都还没有定论；机器不安静，测量被评估器按住）

工作区里有 001 的未提交改动：`fftools/ffmpeg.c`、`ffmpeg_opt.c`、`ffmpeg.h`、`doc/ffmpeg.texi`（选项 `-bg_share`、
`-bg_period`，默认关闭）和 `nova/recipes/web.sh`（当前是 FU2 的写法）。002、003 的变体是从干净的源码树提交的
（`git stash push -- doc fftools nova/recipes/web.sh`，改配方、提交、`git checkout` 配方、`git stash pop`）。

- **001（web，utility 与 background 按时间混合）**：第一批三个变体（t1-0140、0141、0142，都是 noisy）预测全错。
  在 `taskpolicy -c utility` 之下进程内切到 Darwin 后台状态，400 ms 周期里的"后台片"不是 enc 测到的 background 工作点：
  速度是 utility 的 0.42–0.57（真 background 是 0.2），两个 P 簇都在用，进程 CPU 能量没有降。
  两种解释待定：H1 = utility 上限与后台状态的组合是另一个稳态；H2 = 进入后台后降频和收拢到一个簇要几百毫秒。
  后续变体 FU1（t1-0149：不套 utility，85 %，400 ms）和 FU2（t1-0150：套 utility，85 %，周期 2000 ms）在队列里。
  判据：wall ≤ 2.2 倍且 web rel ≤ 0.43 且对参照 resolved 才保留，保留前要一次完整 t1；否则撤销源码改动。
- **002（master，分析力度降到 `fast` 以下，色度 QP 偏移和 mbtree 前瞻保持 `fast` 的取值）**：A1 = t1-0146
  （`faster` + `chroma-qp-offset=-2`），A2 = t1-0147（A1 + `trellis=0`），A3 = t1-0148（`veryfast` + `chroma-qp-offset=-2`
  + `rc-lookahead=30`）。判据在 journal/002：画质体积过线的变体里取 cpu_s 最低的，cpu_s 至少比参照低 20 %。
- **003（web，第三个参考帧和 B 帧 RD 判决各值多少）**：K1 = t1-0155（`ref=2`），K2 = t1-0156（`subme=6`），
  K3 = t1-0157（`ref=2:mixed-refs=0`），K4 = t1-0158（`ref=2:subme=6`）。判据在 journal/003。

三个迭代的结论合在一起以后，最后的候选要整体测一次 t1（有源码改动就测六个任务），再测 t2。

## 6. 还没有动的候选假设

1. 两个 background 进程会不会落到两个 P 簇（那样 background 的吞吐翻倍）：未测；即使成立，x264 一个进程也用不上，
   只有分段并行编码能用，那会改变码流结构，需要裁定。
2. x264 库的构建参数（见 HARNESS_REQUESTS 第 6 条）。
