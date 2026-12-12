# 001 cool 档：web 整个进程放到 background QoS

- 谱系 / 父提交: cool / 70424f9
- 状态: 进行中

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
