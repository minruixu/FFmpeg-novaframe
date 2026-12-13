# 001 cool 档：web 整个进程放到 background QoS

- 谱系 / 父提交: cool / 70424f9
- 状态: 保留（待 t2）

## 假设（改代码之前写）
机制：web 是 x264 的纯 CPU 任务。R0 已经测到这台机器对一个进程只有两个真正不同的工作点：默认 / utility
（三个簇 3.4–3.9 GHz，每 CPU 秒约 3.5–7 J）和 background（一个 Performance 簇 6 核约 1.47 GHz，每 CPU 秒约
0.37–0.39 J，同样的指令约 3.6 倍 CPU 时间）。整机"其余"功率跟着 CPU 功率走，所以慢不吃亏。web 在 normal 档
留在 utility 的唯一原因是 3 倍时间上限：background + `medium` + 硬解在 t1 上是 3.59 倍。cool 档的上限是 6 倍，
这个约束消失，web 可以整个搬到 background；计算量、画质档位（`medium`）、码率控制、输入的硬解都不变。
依据：enc 日志 005 的 BM（t1-0080-enc：above_J 22.0 J，rel 0.177，3.6 W，6.05 s = 3.59 倍，cpu_s 29.6，
tree_cpu_j 11.6 J，P0 5.10 核 @ 1458 MHz，体积 1.045x，vmaf +0.04）；enc 001（t1-0011/0013）；core 4.6（t1-0030-core）。
R0 的 normal 档 web：t1-0084-enc 60.3 J / rel 0.486 / 51.0 W / 1.18 s。

## 预测（改代码之前写）
只改 web 在 `NV_PROFILE=cool` 时的命令；normal 档的命令一字不动。变量只有一个：web 的调度档（utility → background）。
- web（t1，cool）：wall 5.8–6.4 s（3.45–3.8 倍），cpu_s 28–31，above_J 16–28 J（rel 0.13–0.23，中心 0.18），
  above_W 3–4.5 W（normal 档约 51 W），peak_W < 10 W；一个 P 簇约 5 个忙核 @ 约 1.46 GHz，S 簇空闲。
  体积 1.00–1.05x，vmaf 相对起点 −0.2…+0.2，p5 ±0.4（web 的 27 帧线程 + VBV 本来就有这么大的运行间差别）。
  hw_s 约 0.4 s。level 5.0（`dpb-size=5`）。
- 其余五个任务不变（本次不测）。折合到六任务 t1 得分：约 −0.2 × (0.486 − 0.18) ≈ −0.06。
- 变体：只有这一个。不测的东西及理由（R0 已有结论，不重复花测量）：`-b`（与 `-c background` 的 CPU 行为相同，
  多一个 I/O 节流）；x264 线程数 9（enc 005：cpu_s 不降、wall +14 %、ABR 体积 +10 %）；background 下软解
  （能量分辨不出，wall 长 19–24 %，而 cool 档里 wall 余量就是硬约束的余量）；更快的档位（画质越线）。
- 保留或撤销的判据：(1) cool 档 verdict 为 ok（时间 ≤ 6 倍、画质、体积）；(2) web 的 above_J 低于本轮参考
  t1-0119-ref1 的 web 行，且差值大于两者 ± 之和（`show --vs` 打印 resolved），折合得分差 ≥ 8 %（SMOKE.md 的线）；
  (3) t1 的 wall ≤ 4.5 倍——时间倍数随输入变长而变大（按 CPU 秒推算 t2 约 4.5 倍、整片约 4.7–5 倍），
  t1 上要留出这段。三条都满足则保留，然后必须用 t2 确认时间余量。
- 放弃标准：above_J 相对参考没有 resolved 的下降；或 t1 wall > 5 倍（t2 会贴近或越过 6 倍）；或画质 / 体积越线。

## 改动
`nova/recipes/web.sh`：在 `set -eu` 之后加一个 `NV_PROFILE=cool` 分支，命令与 normal 档相同，只把
`taskpolicy -c utility` 换成 `taskpolicy -c background`（`medium`、`dpb-size=5`、`-hwaccel videotoolbox`、
x264 线程自动都保留）。分支自成一体，以 `exec` 结束；normal 档的命令原样留在后面。

## 结果
- run id: t1-0124-cool（`--only web --profile cool`，单变体）；对比基准 t1-0119-ref1（未改动的 `nova`，normal 档）。
- 评估器打印：PARTIAL SCORE over web 0.1988 ± 0.0242，verdict OK（cool）。
- `show t1-0124-cool --vs t1-0119-ref1`：web 24.7 ± 3.0 J 对 60.6 ± 1.7 J，ratio 0.408，**resolved**；wall 6.27 对 1.19 s。

| web | above_J | rel | ±% | cpu_J / rest_J | above_W | peak_W | peak_C | wall_s (x) | cpu_s | hw_s | loops | 体积 | 画质 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 参考（normal，utility） | 60.6 | 0.488 | 3 | 41.1 / 19.5 | 51.0 | 70.1 | 74 | 1.19 (0.71) | 11.0 | 0.4 | 11 | 1.05x | vmaf 95.67 p5 91.38 psnr 39.71 |
| 001（cool，background） | 24.7 | 0.199 | 12 | 13.9 / 10.8 | 3.9 | 13.1 | 42 | 6.27 (3.72) | 30.8 | 0.4 | 6 | 1.04x | vmaf 95.68 p5 91.17 psnr 39.71 |

- 簇：P0 5.14 核 @ 1452 MHz，P1 0.00，S 0.16 @ 2736（参考：三个簇共 8.1 核 @ 约 3.5 GHz）。tree_cpu_j 11.99 J。
- 起点（t1）：124.3 J / 73.6 W / 1.68 s，vmaf 95.62、p5 91.25、psnr_y 39.60、体积 4.09 MB。相对起点：vmaf +0.06，
  p5 −0.08，psnr_y +0.11 dB，体积 1.04x（上限 1.15x）。
- 折合六任务 t1 得分（换算，不是评估器打印的）：参考 0.2857 − 0.2 × (0.488 − 0.199) ≈ 0.228。
- 只做测量的 run：无（probe-0125-cool、probe-0126-cool 是为后面 nc_* 的假设提交的，记在用到它们的条目里）。

## 分析
- 预测全部命中：wall 6.27 s（预测 5.8–6.4）、cpu_s 30.8（28–31）、above_J 24.7 J（16–28）、above_W 3.9 W（3–4.5）、
  一个 P 簇 5.14 核 @ 1452 MHz、体积 1.04x、画质在运行间差别内。唯一偏出的是 peak_W 13.1 W（预测 < 10 W）：
  这是 37.6 s 窗口（6 次重复）里 1 s 采样的最大值，平均只有 3.9 W；窗口里每次重复开头都有进程启动和硬解会话建立，
  我没有把它算进去。峰值温度 42 ℃（参考 74 ℃）。
- 与 R0 的 BM（t1-0080-enc：22.0 J、6.05 s、cpu_s 29.6）一致；多出的 4 % CPU 时间与 enc 记录的 `dpb-size=5`
  的代价（约 4 %）相符。h1 的 ±% 说这个数可信到 ±12 %（R0 估的是 ±40 %）——因为这次窗口里重复了 6 次。
- 能量构成：SoC CPU 13.9 J（tree 12.0 J），其余 10.8 J（1.7 W × 6.27 s）。"其余"在这个工作点上仍有约 1.7 W，
  比 R0 记的"P 簇 1.5 GHz 上 0.2–0.6 W"高，其中有硬件解码器和内存；这部分随时间走，所以在 background 里
  把 6 个核填满（现在 5.14）仍然是省能的方向，而不是减线程。
- 学到的：cool 档对纯 CPU 任务的全部好处就是"能进 background 的都进 background"。web 的每 CPU 秒整机能量
  从 5.5 J（utility）降到 0.80 J（background），CPU 秒是 2.8 倍，净得 0.41。

## 决定
保留（三条判据都满足：cool 档 OK；resolved 且折合得分差约 20 %；t1 wall 3.72 倍 ≤ 4.5 倍）。
下一步：`t2 --only web --profile cool` 确认时间余量（按 CPU 秒推算 4.5 倍左右），结果补在这里。

## external
无

## t2（note，补记）
- t2-0130-cool（`--only web --profile cool`）：评估器打印 PARTIAL SCORE over web 0.3849 ± 0.1426，verdict OK，
  但 web 行标了 **(noisy)**：三次测量都在被打扰后重测，空闲功率 5.8–13.1 W（安静时 1.2–3.7 W），别的进程占 1.2–1.75 个核，
  S 簇 1.26 核 @ 3495 MHz。web 104.4 J，rel 0.385，±37 %（三次 104.4 / 116.3 / 87.0 J），8.4 W，peak 67.5 W。
  **按 SMOKE.md，noisy 的行不是证据：这个能量数不采用，也不能说明 t2 上 web 是 0.385。**
- 能读的只有时间和画质：wall 12.74 s（三次 12.42 / 12.83 / 12.74），**3.95 倍**；cpu_s 57.8；体积 1.01x；
  vmaf 95.08（起点 95.18，−0.10），p5 86.96（起点 87.67，**−0.71**，容差 1.5），psnr_y 40.23（+0.10）。
- 时间倍数要打折看：这次 background 簇跑在 1778 MHz（别的负载把簇频率抬高了），t1 的安静测量是 1452 MHz。
  按周期数折算到 1452 MHz，cpu_s 约 70.8、wall 约 13.9–15.6 s，即 **4.3–4.8 倍**；离 6 倍还有 20–28 %。
  安静机器上的 t2 留到最后一次完整 t2 里用 `--fresh` 重测。
- p5 的 −0.71 比 normal 档在 R0 的 −0.18 大。web 的 27 个帧线程加 VBV 本来就不可重复（enc 记的运行间差别是
  vmaf ±0.2、体积 ±3 %），一次测量分不清这是 background 的时序造成的系统性变化还是抽样；最后的 t2 再看一次。

## 规则审计（`skills/rules-audit.md`，针对提交 323feae 的 `web.sh` cool 分支；其余五个配方与 `nova` 相同）
1. 输出：cool 分支的 ffmpeg 参数与 normal 档逐项相同，只有 `taskpolicy -c` 的档位不同，所以交付的流结构就是 R0 审过的
   那一个（High、level 5.0、yuvj420p / pc / bt709、25 fps、AAC LC 48 kHz 立体声、faststart）。配方里没有帧数、尺寸、
   时长、文件名的常数。验证看不到而与起点不同的地方与 normal 档相同（`medium`、输入硬解），没有新增。
2. 上限：
   - t1（干净，t1-0124-cool）：时间 3.72 倍（上限 6），体积 1.04x（上限 1.15），vmaf +0.06，p5 −0.08。
   - t2：**只有一次 noisy 的测量（t2-0130-cool）**。时间 3.95 倍，但那次 background 簇被别的负载抬到 1778 MHz，
     折算到安静机器约 4.05–4.8 倍【推算】；体积 1.01x；vmaf −0.10；p5 −0.71（容差 1.5，余量 0.79，用掉近一半）。
     t2 的能量没有可用的数。**"t2 上各项上限成立"这一条因此没有被干净的测量证实。**
   - 余量：时间倍数取决于起点在该输入上用了多少个核。background 只有 6 个 1.45 GHz 的核；起点用到 16 个忙核时
     约 5.6 倍【推算】；R0 的留出集上 normal 档 web 的倍数比开发集大 26 %，按同样的比例 cool 档在留出集上约
     4.5–5.4 倍【推算】。离 6 倍有 10–25 % 的余量，不宽；要由 t3 判定。若越线，退路只有让 web 在 cool 档也用
     normal 的命令（utility 和 background 之间没有别的工作点）。
3. 只用候选自己的构建：`nice`、`taskpolicy`、`$FFMPEG`。没有 `sleep`、网络、别的媒体工具、跨运行保留的文件。
4. 没有针对输入的行为：分支只看 `NV_PROFILE`。
5. 源码：没有改动。
需要人裁定：(a) web 在 cool 档的时间余量（见 2）；(b) background 的线程会给任何别的负载让路，机器忙的时候
用时没有保证——评估只在安静机器上算数；(c) t2 需要在安静机器上重测一次（`t2 --only web --profile cool`）。
