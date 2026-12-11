# 005 seq：minterpolate 运动估计的 32×32 SAD 改用 libavutil 的 NEON 例程

- 谱系 / 父提交: dec / 提交本计划时的 HEAD（工作区带着 002 的 minterpolate 改写和 004 的 h264 选项，均未提交）
- 状态: 保留（待 t2）

## 假设（改代码之前写）
机制：002 之后 `seq` 的滤镜时间里运动估计占了将近一半，而它的代价函数 `get_sad_ob()` 是一段逐像素的 C 循环
（每次比较 32×32 = 1024 个像素，累加到 64 位）。`libavutil/pixelutils` 已经有同一个量（两块之间的绝对差之和）
的 NEON 实现（`ff_pixelutils_sad32_neon`，`libavutil/aarch64/pixelutils_neon.S`），整数结果与 C 循环完全相同，
所以搜索走过的每一步、得到的每个运动矢量都不变，输出逐位相同，只是每次比较更便宜。
依据：t1-0024-dec 的 `seq.err`（002 的计时行，8 次重复一致）：ME 21 帧 0.726–0.730 s（每输入帧 34.7 ms，
即 2×8040 次搜索、每次搜索约 2.2 µs），MC 53 帧 0.824–0.834 s（每输出帧 15.6 ms）；seq 墙钟 1.61 s。

## 预测（改代码之前写）
- 哪些任务会变、往哪个方向、大概多少（能耗、用时、画质、体积）：只有 `seq`。ME 0.73 s → 0.25–0.40 s（搜索本身
  的分支和预测器开销还在），墙钟 1.61 → 1.15–1.30 s，能量 26.8 → 19–22 J（rel 0.105–0.125），cpu_s 1.86 → 1.4–1.55。
  输出与起点逐字节相同（md5 46eb727c… / micro 6713c3dc…）。
- 变体（最多四个）及各自的预测：没有变体。
- 保留或撤销的判据（按 harness/SMOKE.md 的线）：seq 在总分里现在只占 0.015，这一步对总分的贡献预计 0.3–0.4 %，
  远低于 t1 总分的分辨率，所以按任务自身判断：seq 能量比 002（t1-0022-dec，26.8 J）低 10 % 以上（seq 标定极差
  2.3 % 的 4 倍）、输出逐字节相同、完整 t1 无规则违反，就保留。
- 放弃标准：输出与起点不同，或 seq 能量下降不到 5 %。

## 改动
- `libavfilter/motion_estimation.h`：`AVMotionEstContext` 多一个可选的函数指针 `sad_ob`（原型同
  `av_pixelutils_sad_fn`），为 NULL 时没有任何变化；`vf_mestimate` 不设置它。
- `libavfilter/vf_minterpolate.c`：`config_input()` 在 bidir 模式下用
  `av_pixelutils_get_sad_fn(log2_mb_size + 1, log2_mb_size + 1, 0, ctx)` 取“2×mb_size 见方”的 SAD 例程
  （mb_size 16 → 32×32，aarch64 上是 `ff_pixelutils_sad32_neon`）；`get_sad_ob()` 有例程时调用它，否则走原来的 C 循环。
  裁剪、窗口位置和 MV 代价项不变。NEON 例程用 16 位通道累加，32×32 时每通道最多 32×255×4 = 32640，不溢出，
  结果与 C 循环的整数和相同。用 `#if CONFIG_PIXELUTILS` 保护，没有改 `configure`（本构建里它是开的）。
没有改变任何默认行为或选项。

## 结果
- run id: t1-0067-dec（`--only seq`，起点的 seq 配方，不加 QoS；构建 fa6536ccf717d68b = 002 + 004 + 本改动）。
  对比基准：002 在不加 QoS 时的 seq，t1-0022-dec 26.8 J / 1.61 s / cpu_s 1.9（另两次 26.9、27.0 J）。
- seq：above_J 19.5，rel 0.109，above_W 19.9，peak_W 22.3，wall 0.98 s（0.11×），cpu_s 1.2，
  ssim 0.9917 psnr 41.35（`result.json`：0.991718 / 41.350529 / 2941612 字节）。
- 逐字节核对：dev-short 52 张 md5 46eb727c…、micro 12 张 md5 6713c3dc…，都与起点相同。
- `result.json`：SoC CPU 12.6 J，rest 6.9 J；S 簇 1.17 核 @4.47 GHz。增量构建 1 s。
- 与 003 的 QoS 配方合在一起的数：见完整 t1（t1-0074-dec）和 t2，写在“决定”里。

## 分析
- 预测成立：能量 19.5 J（预测 19–22 J），比 002 低 27 %；输出逐字节相同。墙钟 0.98 s 比预测（1.15–1.30 s）更短，
  cpu_s 1.23 比预测（1.4–1.55）更低——ME 的剩余开销比我估计的小。按 002 的计时（ME 0.73 s、MC 0.83 s）反推，
  ME 现在约 0.1 s，即每次搜索里 SAD 以外的部分很少；没有另做计时 run 确认。
- above_W 从 16.6 升到 19.9 W：同一个 S 核，计算更“密”（内存等待少了），功率略升而时间缩短 39 %，能量净降。
  在 003 的 background QoS 下这一点不重要（功率约 1 W）。
- 学到的：这个滤镜里“标量 C 的像素循环”是第二大成本；树里已有的 NEON 例程可以直接换上，不需要新写汇编。

## 决定
**保留。** seq 能量比 002 低 27 %（判据 ≥ 10 %），输出逐字节相同。
完整 t1：t1-0074-dec（构建 fa6536ccf717d68b = 002 + 004 + 本改动；配方 sheet = 004-V1，seq = 003-B）：SCORE 0.7728，
verdict OK；seq 5.3 J，rel 0.029，above_W 1.1，4.69 s（0.52×），cpu_s 5.6，输出 md5 与起点相同。同一配方（003-B）在
002 的构建上是 6.4 J / 6.87 s / cpu_s 7.7（t1-0026-dec）：NEON SAD 在 background QoS 下把墙钟和 CPU 时间各降了
约 30 %，能量 6.4 → 5.3 J（这个量级上单次测量的不确定度约 ±35 %，方向与不加 QoS 时的 −27 % 一致）。
这次完整 t1 同时覆盖 004 和 005（见 004 的“决定”）。

## external
无
