# enc 谱系笔记

范围：`master`（权重 0.30）与 `web`（权重 0.20）的配方，以及它们依赖的 FFmpeg 源码 / 构建设置。
R0（试点轮）结束时的状态；每次迭代后重写。源码和构建没有改动，全部改动都在两个配方里。

## 1. 当前最优

候选 C2，即本文件所在提交（`enc #003 keep`）里的 `nova/recipes/master.sh` 与 `web.sh`。评估器只测了 master 和 web（`--only master,web`），打印的是 PARTIAL SCORE。

| | run | PARTIAL SCORE | master：above_J / rel / above_W / wall | web：above_J / rel / above_W / wall |
|---|---|---|---|---|
| t1 | t1-0084-enc | 0.2449（OK） | 29.2 J / 0.084 / 2.9 W / 10.15 s（0.78 倍） | 60.3 J / 0.486 / 51.0 W / 1.18 s（0.70 倍） |
| t2 | t2-0085-enc | 0.2204（OK） | 68.5 J / 0.083 / 3.3 W / 20.75 s（0.78 倍） | 115.5 J / 0.426 / 52.8 W / 2.18 s（0.68 倍） |

t2 上的画质与体积（相对起点）：master vmaf −0.06、p5 −0.13、psnr_y +0.17 dB、色度 −0.03 dB、体积 1.014x；
web vmaf −0.09、p5 −0.18、psnr_y +0.09 dB、体积 1.004x。规则审计写在 `journal/003-web-hwdec.md` 末尾。

起点：t1 master 345.2 J / 26.7 W / 12.94 s，web 124.3 J / 73.6 W / 1.68 s；t2 master 820.4 J / 30.7 W / 26.73 s，
web 271.2 J / 84.2 W / 3.22 s。其余四个任务本谱系没有动；若它们按 1.000 计，全任务得分是 0.5 + 0.5 × PARTIAL
（这是换算，不是评估器打印的数）。

配方相对起点的改动（每项的出处见第 2 节）：
- master：`taskpolicy -c background`；`-threads 9`（原 4）；`-preset fast`（原 slow）；`-x264-params dpb-size=5`。
- web：`taskpolicy -c utility`；`-hwaccel videotoolbox`；`-preset medium`（原 slow）；`-x264-params dpb-size=5`。

同一候选不带 `dpb-size=5` 的版本（C1）：t1-0078-enc 0.2493，t2-0079-enc 0.2077（master 0.065，三次 60.9 / 46.1 / 53.0 J；
web 0.422，三次 114.5 / 114.6 / 115.7 J）。

## 2. 已确认有效的机制

- **background QoS 上限 = 一个 P 簇的最低频点（001）。** `taskpolicy -c background` 让进程的全部线程只在一个
  P 簇（6 个核）上跑，约 1.47 GHz，S 簇和另一个 P 簇空闲。同样的指令要 3.58 倍 CPU 时间，但每 CPU 秒的
  CPU 能量从约 7 J 降到约 0.37 J，整机高于空闲的功率从 27 W 降到约 3 W，每单位功的整机能量约为五分之一。
  输出与在哪个核上算无关。`-b` 的 CPU 行为与它完全相同，只多一个 I/O 节流。
- **整机"其余"功率随 CPU 功率走，不是固定开销（001）。** 所以"慢而冷"在能量上不吃亏。
- **background 的吞吐上限是 6 核 × 1.47 GHz，约等于 1.7 个满频 S 核（001）。** 起点用不到 3 个核的任务（master）
  能整个搬过去并守住 3 倍时间；x264 帧线程要从 4 加到 9（4 线程只占 2.9 个核，wall 3.58 倍；9 线程占 5 个核，
  1.89 倍；12 线程没有更多好处）。
- **crf 15 的母版里，`slow` 多做的那些步骤几乎不产生压缩（002）。** background 下 cpu_s：slow 120.0 →
  medium 62.6 → fast 48.0 → faster 34.2 → veryfast 22.3。到 `fast` 为止画质和体积不变（vmaf −0.06，
  psnr_y +0.16 dB，色度 −0.06 dB，体积 +0.5 %）。`faster` 关掉 RD 判决后色度 PSNR 掉 1.2 dB（VMAF 看不出来）。
- **web（7 Mbit/s）上 `medium` 与 `slow` 画质相同，计算量 0.66（002）。** utility 下 above_J 100.6 → 68.2 J。
- **web 的输入用 VideoToolbox 硬解（003）。** 软解占 web CPU 时间的 9–26 %（档位越快占比越高）；
  utility + medium 下 above_J 68.2 → 59.7 J（−12.5 %，含硬件解码器自己的能量），cpu_s −18.6 %，画质不变。
- **utility QoS 上限只对占满多个簇的任务有用（001）。** web：三个簇各降 0.15–0.8 GHz，能量 0.810、时间
  1.17 倍；master（2.5 个忙核）没有变化。

## 3. 已确认无效或有害的做法

- **web 搬到 background（001、002、003、005）。** 画质不降的最快档位是 `medium`；background + medium + 硬解
  是 6.05 s（3.59 倍），超过 3 倍上限；能进 3 倍的档位（`faster` 以下）画质超出容差（vmaf −1.02，p5 −1.72）。
  这是规则上的约束，不是物理上的：放宽到 4 倍以上，web 的能量约 0.18、功率 3.6 W（见第 5 节第 1 条）。
- **`taskpolicy -t 5`（throughput tier）（004）。** 簇、频率、时间、能量与起点完全相同。用 `taskpolicy` 能到的
  工作点只有默认、utility、background 三个，中间没有。
- **background 下把 web 的 x264 线程从自动（27）减到 9（005）。** cpu_s 不降，只占到 4.6 个核（27 线程 5.1 个），
  wall 长 14 %；ABR 在短片段上多给了 10 % 的码率。线程数不要动。
- **`-pix_fmt nv12` 直通给 x264（003）。** 没有可测的好处，多一条没在 9:16 输入上测过的格式路径。
- **`veryfast` / `faster` 用于 master（002）。** 画质或色度损失超过我给自己留的一半容差，能量上只值总分的 1 %。

## 4. 对 FFmpeg / 负载行为的事实性观察

- 两条管线里 FFmpeg 自己的代码只占 CPU 时间的 3–9 %，其余是 x264（t0-0047-enc，`diag/`）。master（slow）：
  JPEG 解码每帧 6.1 ms（2.3 %），BT.601→709 转换每帧约 2.5 ms（1 %），AAC 0.15 %；web（slow）：H.264 软解
  每帧 13.4 ms（9 %），音频 0.2 %。master 换 `fast` 后非 x264 部分约 8 %。
- master 确实做 BT.601→709 矩阵转换：输出端的 `-colorspace bt709` 进入滤镜图的输出约束
  （`fftools/ffmpeg_mux_init.c:972` → `fftools/ffmpeg_filter.c:975-976`），swscale 走 yuvj420p → BGR24 → yuv420p
  的级联（`libswscale/utils.c:933-1001`）。1920 宽时两步都有 NEON；1080 宽（9:16）时第一步回落到 C
  （`libswscale/aarch64/swscale_unscaled.c:139-148`），本谱系没有 9:16 输入可测。
- `-color_primaries` / `-color_trc` 在起点的输出里并没有写进去（ffprobe：`color_transfer=unknown`、
  `color_primaries=unknown`），只有矩阵 bt709 和全范围；候选保持同样的结果。
- x264 按解码缓冲帧数推 level（`encoder/set.c:150-152`）：`slow`（ref 5）在 1080p 下标 5.0，`fast` / `medium`
  标 4.0（对 42 Mbit/s 的母版不合规范）。`-x264-params dpb-size=5` 让 level 与起点相同且不增加搜索。
  评估器的输出检查不看 level。
- web 的 `-threads 4` 写在 `-i` 前，只限制解码器；x264 自动开 27 个帧线程（`encoder/encoder.c:559-565`）。
  27 线程 + VBV 使 web 的输出不可重复：体积 ±3 %、vmaf ±0.2 的运行间差别。master（crf）线程数相同时逐位相同。
- 机器拓扑：6 个 Super 核 + 12 个 Performance 核（两簇各 6 个，`hw.perflevel1.cpusperl2 = 6`）。
- **测量的限制**：above_W 低于约 5 W 时 above_J 的误差约 ±40 %（同一计算两次 73.7 与 38.3 J；t2 里 master 的
  三次是 60.9 / 46.1 / 53.0 J）。这类变体之间用 wall、cpu_s、tree_cpu_j 比较。`tools/tab.py <run_id>…` 把这些量、
  簇数据和色度 PSNR 打成一行；`tools/waitany.sh` 等队列。
- x264 是 LAB 提供的外部库，explorer 改不了；`slow` 只比 `medium` 多 subme 8、ref 5、trellis 2、direct auto、
  lookahead 50。

## 5. 未解决的问题和下一步候选假设

1. **需要主人裁定：web 的时间上限。** background + medium + 硬解（t1-0080-enc）：above_J 22.0 J（0.177，
   误差约 ±40 %）、3.6 W、6.05 s（3.59 倍）、画质与起点相同。在 3 倍上限内 web 只能停在 0.42–0.48。
2. background 这个工作点对别的 CPU 任务同样适用，但 3.58 倍的减速意味着：起点单线程的任务（seq 的
   minterpolate）要先在源码里并行化才搬得过去；起点用满多核的任务要先减少计算量。
3. 把 QoS 做进 ffmpeg-nova 自身（例如一个全局选项，在 `main()` 里调 `setpriority(PRIO_DARWIN_PROCESS, 0,
   PRIO_DARWIN_BG)`），给不方便套 `taskpolicy` 的调用方（NovaCut 的 `cli` 后端）用。能量上与 `taskpolicy` 等价，
   需要一次完整 t1。
4. master 在 9:16 输入上色彩转换的 C 回落路径：等 harness 提供 9:16 的开发输入后再测它占多少。
5. 没做的：硬件编码。有了 background 之后 master 只剩 0.065–0.095，换编码器最多再省总分的 1–2 %，
   而且要另行裁定"是否算同样的结果"。
