# x264 谱系笔记

范围：`master`（权重 0.30）与 `web`（权重 0.20）在 `normal` 档（3 倍时间上限）下的配方，以及这两个任务依赖的
FFmpeg 源码 / 构建设置。x264 库本身是 `LAB/data/deps` 里预先编好的，改不了（要改写进 HARNESS_REQUESTS）。
R1 轮，harness h1。起点是 R0 之后的 `nova`（0c07201）；本轮参照 `t1-0119-ref1`（SCORE 0.2857 ± 0.0230）。
每次迭代后重写本文件。数字都是评估器打印的；探针（probe）的数只用来解释，不是评分。

## 1. 当前最优

候选 = 提交 `x264 #003 keep`（98abb80）之后的状态：001 + 002 + 003 都保留，都还**待 t2**。

| | 改动 | t1 证据 |
|---|---|---|
| 001 | 源码：`-bg_share` / `-bg_period`（默认关闭）；web：`-bg_share 85`，去掉 `taskpolicy -c utility` | t1-0149-x264：web 44.2 J ± 2.2 对参照 60.6 J ± 1.7（0.729，resolved），13.3 W 对 51.0 W，wall 3.33 s（1.98 倍） |
| 002 | master：`veryfast` + `chroma-qp-offset=-2:rc-lookahead=30:trellis=1`（`dpb-size=5` 不变） | t1-0173-x264：16.3 J ± 3.0 对 `fast` 的 31.0 J ± 4.9（0.526，resolved），cpu_s 28.9 对 50.4；相对起点体积 1.027x、vmaf −0.11、p5 −0.28 |
| 003 | web：`ref=2:mixed-refs=0` | t1-0157-x264（在参照的 web 配方上）：54.6 J ± 1.5 对 60.6 J ± 1.7（resolved），cpu_s −17.3 %，vmaf −0.11、p5 −0.21 |

- 完整 t1 只有 001 那一步的：`t1-0171-x264`，0.2828 ± 0.0110（与参照并列，因为 nc_social 那一行被打扰；
  重测 t1-0183-x264 是 3.7 J，参照 3.9 J）。
- 001 + 003 合在一起的 web 只测过一次且被打扰（t1-0190-x264，noisy：web 36.0 J、3.10 s（1.84 倍）、cpu_s 16.1；
  master 18.4 J、cpu_s 27.0）。干净的那一次是 004 的 B400（t1-0195-x264，在队列里）。
- 还缺：候选的完整 t1、t2、规则审计。

## 2. 已确认有效的机制

- **web 可以按时间在默认档和 background 之间混合（001）。** `-bg_share 85`：340 ms 后台片 + 60 ms 前台片。
  约一半的功在后台片里做（P 簇 1344 MHz，每条指令 0.098 nJ），一半在前台片里做（P 簇约 4.3 GHz、S 核平均
  3.5 GHz，每条指令约 0.3 nJ）。能量落在 U（utility 静态：1.19 s、60.6 J）与 B（background 静态：6.07 s、29.7 J，
  probe-0175）连线下方 6 %。平均额外功率 13 W，1 秒功率样本最高 21 W（参照 70 W），CPU 最高 45 ℃（参照 74 ℃）。
- **crf 15 的 master 上，x264 档位之间的画质 / 体积差别来自三项码率分配设置，不来自分析力度（002）。**
  色度 QP 偏移（psy-rd 只在 subme ≥ 6 时生效并把色度 QP 减 2）、mbtree 前瞻长度、trellis（关掉后死区量化多抹系数：
  体积 −6 %、亮度 −0.3 dB）。三项固定后 `veryfast` 的分析力度只让体积 +2.2 %。CPU 时间是 `slow` 的 0.24、`fast` 的 0.57。
  background 下 above_J ≈ 0.56–0.64 J × cpu_s。
- **7 Mbit/s 的 web 正相反：RD 判决值钱，参考帧数不值钱（003）。** `subme=6`（B 帧不做 RD 判决）：vmaf −0.48、
  p5 −1.34，这就是 `medium` 与 `fast` 的全部画质差别。`ref=2:mixed-refs=0`：CPU −17.3 %，vmaf −0.11。
  `ref=2` 单独只省 7.3 %：代价主要在 mixed-refs（每个 8x8 分块对每个参考帧各搜一遍）。

## 3. 已确认无效或有害的做法

- **`-bg_share` 套在 `taskpolicy -c utility` 之下（001 第一批、FU2）。** 进程在 utility 上限之下中途切进后台状态时，
  线程不落在 background 工作点上：两个 P 簇约 3 GHz，后台片速度是 utility 的 0.36–0.57，能量几乎不降
  （FU2，周期 2000 ms：53.7 J、2.63 s；周期 400 ms 的三次都是 noisy，59–68 J）。原因没查出来。
  而 `taskpolicy -c utility -b` 静态启动就是普通的 background（probe-0175）。
- **两个 background 进程并行（probe-0191）。** 仍然只用一个 P 簇（5.79 个忙核，另一个簇通电 0.8 %），两次编码一共
  10.35 s。background 的容量是整机 6 个核；分段并行编码没有意义。
- **master 关 trellis（002 A2）、`veryfast` 不补 trellis（A3）。** 码率点下移：vmaf −0.39 / −0.46。
- **web `subme=6`（003 K2、K4）。** 画质超出我给的界。
- `enc` 的见其笔记第 3 节（web 整个搬进 background 超时；throughput tier 无效；nv12 直通无效）。

## 4. 对 FFmpeg / 负载行为的事实性观察

- **CPU 时间去向。** web（probe-0127）：x264 线程池 94.6 %；运动估计 / 像素 / 运动补偿 61.7 %，分析 14.8 %，
  变换量化 5.9 %，trellis 4.5 %，RD 计数 4.1 %，熵编码 3.2 %。master `fast`（probe-0128）：x264 线程池 86.7 %，
  lookahead 5.2 %，MJPEG 解码 4.8 %；运动估计类 50.4 %，trellis 11.3 %，分析 10.5 %，熵编码 8.5 %。
  FFmpeg 自己的代码在两个任务里都不到 8 %。
- **每条指令的 CPU 能量（线程计数器）。** S 核 @ 3.9 GHz 0.404 nJ，@ 3.5 GHz 0.325 nJ；P 核 @ 3.9 GHz 0.261 nJ；
  P 核 @ 1.5–1.7 GHz（background，其中三分之一时间在 2.0–2.65 GHz）0.098–0.104 nJ。P 核到 2.6 GHz 为止几乎一样省。
- **簇的升频。** 从 1344 MHz 到 4.3 GHz 约 20 ms（probe-0174：60 ms 前台片里 P 簇约三分之二的时间在最高频）。
- **background 的频率不是死的**：簇被占满时（5.79 个忙核）会升到 1.6–2.65 GHz（平均 1744 MHz）；一个 web 进程
  （5.43 个忙核）79 % 的时间在 1344 MHz。没有看到高于 2652 MHz 的状态。
- **utility 工作点上 web 的能量跟 wall 和 S 簇走，不跟 cpu_s 走**：`subme=6` 少 17.8 % 的 cpu_s，above_J 只少 5 %
  （省掉的是 P 簇上的时间）。
- **x264 的构建**：`-O3 -ffast-math -fno-tree-vectorize`，没有 `-mcpu`、LTO；`interlaced: yes`、`bit depth: all`、
  `chroma format: all`。trellis、CABAC 的 RD 计数、`me_search_ref`、`refine_subpel` 的自身时间是 C。
- **测量**：web 在 t1 上被重复 6–12 次，±3–5 %；master 在 background 下 ±15–18 %，变体之间主要靠 cpu_s（master 的
  输出在线程数相同时逐位可重复，cpu_s 重复到 2 %）。`hw_s` 在不用硬件编解码器的任务上大于零、background 任务的
  簇频率高于 1.5 GHz，都是"被别的进程打扰"的标志，评估器不一定标 noisy。
- 评估器的快照是 git 提交对象：`git diff <snapshot> -- fftools doc` 可以核对"被测的源码"和"要提交的源码"是否一致；
  源码里改一个注释也会换构建键。
- `nova/lineages/enc/tools/tab.py <run_id>…` 打印 tree_cpu_j、簇、相对起点的画质差。

## 5. 进行中：004（web，前台片比升频时间短时是否更便宜）

计划在 journal/004。工作区里有未提交的源码改动：`fftools/ffmpeg.c` 里 `-bg_share` 结束时打印一行统计
（verbose 级别：实际的时间片长度）。队列里：t0-0192 / 0193 / 0194（只做诊断，周期 400 / 100 / 50 的实际片长），
t1-0195（B400 = 候选配方的干净测量）、t1-0196（V100）、t1-0197（V50）、t1-0198（V50b = 75 % / 50 ms）。
判据：wall ≤ 2.2 倍（3.70 s）的变体里 above_J 最低且对 B400 resolved 才换周期，否则维持 400 ms。

## 6. 还没有动的候选假设

1. web 的 φ：线性模型说 003 省下的时间可以把 φ 从 85 提到 88–90（每 +0.1 倍用时约换总分的 0.6 %）。φ 越大，
   用时对"background 比默认档慢多少"越敏感（留出集上这个比值未知），所以我没有往上加。
2. 让 x264 的线程在 background 里把 6 个核占满（现在 5.1–5.4 个）：占满时簇会自己升到 1.6–2.65 GHz 而每条指令
   几乎不变贵。x264 的帧线程数加到 27 以上是否能做到，没有测。
3. x264 库的构建参数（HARNESS_REQUESTS 第 6 条）；给 x264 的线程池加一个线程启动回调，就能按线程设 QoS
   （现在线程级 QoS 管不到 x264 自己建的线程）。
4. master 再往下一档（`superfast` + 补回 mbtree、前瞻、trellis、色度）：估计再省三成 CPU，体积还会再涨，
   只值总分的 1–2 %。
