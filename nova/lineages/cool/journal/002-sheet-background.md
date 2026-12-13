# 002 cool 档：sheet 的硬解进程放到 background QoS

- 谱系 / 父提交: cool / 323feae
- 状态: 撤销

## 假设（改代码之前写）
机制：sheet 在 normal 档是"硬解 + 跳过抽帧选不中的非参考帧"，ffmpeg 自己在默认档。参考 run 里它的能量是
cpu_J 0.8 + rest_J 1.9（共 2.7 J，0.63 s），簇占用 S 0.49 核 @ 3454 MHz、P1 0.56 核 @ 1534 MHz。S 簇上那 0.49 核
有两个来源：ffmpeg 自己（cpu_s 0.2：进程启动、每帧送包 / 等待、12 帧的拷回、缩放、JPEG 编码，再加一次 ffprobe），
和不属于进程树的 `VTDecoderXPCService`（probe-0125-cool：它在默认档跑在 S 簇 3.3 GHz，每帧约 1.3 ms，
每 CPU 秒 2.2–2.9 J，`taskpolicy` 钳不到它）。把 ffprobe 和 ffmpeg 放进 background，只能把第一部分搬到
P 簇 1.5 GHz（每 CPU 秒约 0.5 J，CPU 时间约 3 倍），第二部分和硬件解码块不变。
不确定的一环：墙钟会变长（ffmpeg 侧每帧的往返变慢），而 rest_J（解码块、内存、被抬高的 SoC 电压下限）如果
主要按时间计，变长的那段会把省下的 CPU 能量吃回去。nc 的 004 在 nc_ingest 上看到 rest 随功率走而不是随时间走，
但那个进程里有大量自己的 CPU 工作；sheet 的 ffmpeg 几乎不干活，这一点不能直接搬过来。
依据：t1-0119-ref1 的 sheet 行；probe-0125-cool（XPC 服务的线程在 S 簇、默认档）；dec 001（硬解每帧硬件活跃
3.6–4.2 ms，CPU 侧 2.2–2.5 ms）；nc 004。

## 预测（改代码之前写）
只改 sheet 在 `NV_PROFILE=cool` 时的命令；变量只有一个：ffprobe 和硬解那条 ffmpeg 命令的调度档。
- sheet（t1，cool）：wall 0.85–1.00 s（2.8–3.2 倍；参考 0.63 s = 2.04 倍），cpu_s 0.45–0.6（参考 0.2），
  hw_s 不变（0.3），S 簇忙核从 0.49 降到 0.25–0.35，above_W 2.5–3.5 W（参考 4.3 W），
  above_J 2.2–3.2 J（rel 0.16–0.23）。**我预测与参考打平**（差值小于两者 ± 之和，约 0.6 J），点估计略低（约 2.5 J）；
  方向没有把握：CPU 部分少 0.3–0.4 J，rest 部分多 0–0.8 J。输出与起点逐字节相同（`=bytes`）。
- 变体：只有这一个。硬解失败时的软解回落留在默认档不动：软解在 background 下的时间倍数没有上界
  （起点软解用得上 16 个线程，background 只有 6 个慢核），而回落路径评估器测不到。
- 保留或撤销的判据（参考 sheet 2.7 J ± 11 %）：
  (1) above_J resolved 地低于参考，且 t1 wall ≤ 3.6 倍（R0：sheet 的倍数 t2 比 t1 大 1.22 倍、整片再大 8 %，
      3.6 倍对应整片约 4.8 倍）→ 保留；
  (2) 没有 resolved，但点估计 ≤ 参考的 0.92（≤ 2.5 J）且 above_W 更低、wall ≤ 3.6 倍 → 保留（待 t2）；
  (3) 其余情况（打平且点估计高于 2.5 J，或更高）→ 撤销：能量没降的变慢只是把同样的热摊开，还吃掉时间余量。
- 放弃标准：above_J 点估计高于参考，或 t1 wall > 3.6 倍。结论同时回答一个对 nc_* 也有用的问题：
  硬件解码的客户端自己不怎么用 CPU 时，把它放进 background 还有没有好处。

## 改动
`nova/recipes/sheet.sh`：在 `set -eu` 之后加 `NV_PROFILE=cool` 分支。分支里 ffprobe 和硬解的 ffmpeg 命令前加
`/usr/sbin/taskpolicy -c background`，参数与 normal 档相同；软解回落不加。normal 档的命令原样留在后面。

## 结果
- 第一次测量 t1-0132-cool（`--only sheet --profile cool`）：评估器打印 PARTIAL SCORE over sheet 0.2149 ± 0.0796，
  verdict OK，但 sheet 行标了 **(noisy)**：2.9 J，rel 0.215，±37 %，cpu_J −0.0 / rest_J 3.0，3.8 W，peak 15.3 W，
  0.77 s（2.51 倍），cpu_s 0.3，hw_s 0.3，33 次重复，`=bytes`。空闲窗口 10.5–27.9 W，别的进程 3.5–4.2 个核。
  **按 SMOKE.md 不是证据，不据此决定。** 能读的只有：输出与起点逐字节相同；wall 0.77 s（被打扰时的值）。
- 机器不安静的原因（`top`，不是实验室的进程，我没有动）：`ApplicationsStorageExtension` 约 70 % CPU、
  `StorageManagementService` 约 67 %（各累计约 4 小时 CPU）、`XProtectRemediator` 约 48 %；load average 5.7–7.0。
  已告知总调度；等机器安静后用 `--fresh` 重测，这仍是同一个变体的同一次测量，不算新变体。
- 第二次测量 t1-0144-cool（同一变体，`--fresh`）：评估器打印 PARTIAL SCORE over sheet 0.2002 ± 0.0256，verdict OK，
  sheet 行仍标 **(noisy)**：2.7 J，rel 0.200，±13 %，cpu_J 1.2 / rest_J 1.6，3.7 W，peak 22.3 W，0.74 s（2.40 倍），
  cpu_s 0.2，hw_s 0.3，33 次重复，`=bytes`。空闲 5.9 W，别的进程 2.3–2.5 个核；簇：P1 2.91 核 @ 2615 MHz、S 0.53 @ 3091
  （P 簇被"储存空间"那两个系统进程占着，频率是安静时的 1.8 倍）。
- `show t1-0144-cool --vs t1-0119-ref1`：sheet 2.7 ± 0.4 J 对 2.7 ± 0.3 J，ratio 1.008，**tied**；wall 0.74 对 0.63 s（1.17 倍）。

| sheet | above_J | rel | ±% | cpu_J / rest_J | above_W | wall_s (x) | cpu_s | S 簇忙核 | 标记 |
|---|---|---|---|---|---|---|---|---|---|
| 参考（normal，默认档） | 2.7 | 0.199 | 11 | 0.8 / 1.9 | 4.3 | 0.63 (2.04) | 0.2 | 0.49 @ 3454 | 干净 |
| 002 第一次（cool，background） | 2.9 | 0.215 | 37 | −0.0 / 3.0 | 3.8 | 0.77 (2.51) | 0.3 | 0.36 @ 2433 | noisy |
| 002 第二次（同上） | 2.7 | 0.200 | 13 | 1.2 / 1.6 | 3.7 | 0.74 (2.40) | 0.2 | 0.53 @ 3091 | noisy |

- 只做测量的 run：probe-0125-cool（nc_social，本条"机制"里关于 XPC 服务跑在 S 簇的依据）。

## 分析
- 两次测量都 noisy，按 SMOKE.md 都不是证据；我没有得到一次干净的测量。能说的只有：
  (1) 输出逐字节不变（`=bytes`，两次）；(2) 两次的点估计（2.9、2.7 J）都不低于参考的 2.7 J，没有一次落到我写的
  "≤ 2.5 J"那条线以下；(3) 墙钟确实变长（0.74–0.77 对 0.63 s），而且这是 background 簇被别的负载抬到 2.6 GHz 时的值，
  安静机器上（1.45 GHz）只会更长；(4) above_W 低了约 0.5 W（3.7–3.8 对 4.3 W），幅度与墙钟变长的比例相当——
  也就是同样的能量摊在更长的时间上。
- 预测对照：above_J"与参考打平"命中（预测 2.2–3.2 J，实测 2.7–2.9 J，noisy）；wall 预测 0.85–1.00 s，实测
  0.74–0.77 s（偏短，原因见 (3)）；S 簇忙核预测降到 0.25–0.35，实测 0.36 / 0.53——没有降下来，这与机制里
  "S 簇上主要是钳不到的 XPC 服务和内核"一致，也可能只是别的进程；noisy 的数据分不开。
- 学到的（待干净测量证实）：硬件解码的客户端自己几乎不用 CPU 时，把它放进 background 没有可见的好处：
  可搬走的只有每次调用 0.2 CPU 秒，其余（解码块、XPC 服务、内存）不受 QoS 钳制影响，而墙钟变长。
  nc_* 在 background 里得到的好处来自它们进程内的 swscale，不来自"硬件任务进 background"本身。

## 决定
**撤销。** 判据 (1)(2) 都不满足（没有 resolved 的下降；点估计不低于 2.5 J），而且两次测量都不是证据：
没有任何测量支持保留一个让 sheet 变慢 17–22 % 的分支。`sheet.sh` 恢复为 `nova` 的原样（cool = normal）。
分支留在 `diag/002-sheet-cool-branch.patch`，机器安静时可以用一次 `t1 --only sheet --profile cool` 重判；
我的预测仍是打平。

## external
无
