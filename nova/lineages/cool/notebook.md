# cool 谱系笔记

范围：六个任务在 `NV_PROFILE=cool`（时间上限 6 倍）下的配方分支。normal 档的命令属于别的谱系，一字不动；
FFmpeg 源码和构建不在范围内。轮次 R1（harness h1），预算 5 个迭代。提交都用 `--profile cool`。
本轮参考：t1-0119-ref1（未改动的 `nova`，normal 档，t1 0.2857 ± 0.0230）。
标记：【已测】= 评估器给出且没有标 noisy 的数；【noisy】= 评估器标了 noisy，不是证据；【推算】= 没有测量支持。

## 1. 当前最优
提交：`cool #001 keep`（323feae）的 `web.sh`；`sheet.sh` 的 cool 分支（002）在工作区里，尚未决定。
其余四个配方（master、seq、nc_ingest、nc_social）不认 `NV_PROFILE`，两档是同一条命令。

| 任务 | t1（cool） | run | t2（cool） |
|---|---|---|---|
| web【已测】 | 24.7 J，rel 0.199 ±12 %，3.9 W，peak 13.1 W，42 ℃，6.27 s（3.72 倍） | t1-0124-cool | t2-0130-cool【noisy】：104.4 J，rel 0.385 ±37 %，12.74 s（3.95 倍）；vmaf −0.10，p5 −0.71，体积 1.01x |
| sheet（002，未决定） | t1-0132-cool【noisy】：2.9 J，rel 0.215 ±37 %，0.77 s（2.51 倍），`=bytes` | | 未测 |
| 其余四个 | 参考：master 0.095（noisy）、seq 0.057、nc_ingest 0.683（noisy）、nc_social 0.372 | t1-0119-ref1 | 未测（h1 下没有可复用的 t2） |

折合六任务 t1 得分【推算】：0.2857 − 0.2 × (0.488 − 0.199) ≈ 0.228。评估器还没有打印过六任务的 cool 得分。

## 2. 已确认有效的机制
- **web 整个进程进 background（001）【已测】。** 命令与 normal 档相同，只把 `taskpolicy -c utility` 换成 `-c background`。
  60.6 ± 1.7 → 24.7 ± 3.0 J（ratio 0.408，resolved），51.0 → 3.9 W，峰值温度 74 → 42 ℃，wall 1.19 → 6.27 s
  （起点的 3.72 倍），画质体积在运行间差别内。normal 档不能用它只是因为 3 倍上限。
  每 CPU 秒的整机能量：utility 5.5 J，background 0.80 J；CPU 秒是 2.8 倍。

## 3. 已确认无效或有害的做法
本谱系没有测出来的负面结果。下面是**算过、认为不值得花测量**的（都没有测）：
- background 下用软件替代硬件：4K HEVC 软解按 background 的 0.65–0.8 J/CPU 秒算，每帧 30–100 mJ，
  而现在整条 nc 流水线每帧才 28–37 mJ；x264 替代硬件编码器（540p 代理约 1.7–2.1 J，1080p 片段 2–4 J）也不低于
  现在整任务的能量。web 输入的软解约 3.9 J，与硬解路径多出来的 rest（约 4–5 J）相当，R0 的测量也分不出（enc 003），
  而软解多 1.2 s 墙钟。
- 用两个 P 簇：background 的线程只落在一个 P 簇上，27 个可运行线程也不溢出到另一个（t1-0124-cool：P0 5.14、P1 0.00）。
- 减线程降功率：background 下"其余"功率有随时间走的部分（web 1.7 W），同样的 CPU 秒摊到更长时间只会多花。

## 4. 对 FFmpeg / 负载行为的事实性观察
- **cool 档能买到的只有一样东西：把还没进 background 的 CPU 任务搬进去。** R0 之后只剩 web（因 3 倍上限留在 utility）
  和 sheet 的 ffmpeg 一侧（默认档）。master、seq、nc_* 在 normal 档已经在 background，时间倍数 0.5–1.5，
  对它们来说 cool = normal；别的谱系在 normal 档找到的改进可以原样搬进 cool。
- **硬件任务里 `taskpolicy` 钳不到的部分比钳得到的大（probe-0125-cool、probe-0126-cool）。** ffmpeg 在 background 时，
  `VTDecoderXPCService` / `VTEncoderXPCService`（launchd 的子进程，不在进程树里）仍在默认档跑在 S 簇 3.3–4 GHz，
  每 CPU 秒 2.2–4 J。nc_social 20 次重复：ffmpeg 22.8 CPU 秒只有 12.8 J，两个服务 3.2 CPU 秒就有 8.1 J；
  `Energy Model` 里 S 簇 27.5 J、P 簇 17.7 J。整机增量的构成：CPU 簇 34 %、内存侧 29 %、fabric 5 %、
  媒体引擎自身 2.5 %、不在任何通道里的 24.5 %。ffmpeg 自己的线程只占整机增量的约 10 %。
  （两次 probe 都在不安静的机器上跑，份额可信，绝对值不可信。）`taskpolicy -b` 也钳不到服务（nc 004）。
- nc_social 进程内 58 % 的 CPU 是 swscale 的 slice 线程（每进程约 35 个线程），nc_ingest 是 43 %（每进程约 130 个线程）。
- 参考 run 的簇占用（t1-0119-ref1）：master 4.30 核 @ 1420 MHz；seq 1.49 核；nc_* 的 S 簇 0.44–0.51 核 @ 约 3 GHz
  （master、seq 只有 0.09–0.13）；sheet（默认档）S 0.49 核 @ 3454。
- 能量构成（t1-0119-ref1 / t1-0124-cool）：nc_social cpu_J 1.0 / rest_J 2.9；nc_ingest 2.1 / 3.0；sheet 0.8 / 1.9；
  web（background）13.9 / 10.8。
- **web 的时间倍数随输入变长而变大**：t1 3.72 倍；t2 被打扰时 3.95 倍（簇频率 1778 MHz），折算到安静机器
  4.3–4.8 倍【推算】。机制：起点的 x264 能用上 10–13 个快核，background 只有 6 个慢核；起点越并行，倍数越大。
  按"起点 16 个忙核"算上界约 5.6 倍【推算】，离 6 倍不远。R0 的留出集上 normal 档 web 的倍数比开发集大 26 %。
- web 的 p5：t1 −0.08，t2（noisy 那次）−0.71（容差 1.5）。27 帧线程 + VBV 本来不可重复，样本只有一个。
- h1 的 ±%：窗口里重复多次的短任务 ±% 小（web 6 次重复 ±12 %）；只跑一次的长任务最差（master ±39 %）。
- **机器不安静时一切测量作废**：2026-12-13 `ApplicationsStorageExtension` / `StorageManagementService`
  （系统设置的"储存空间"面板开着，各累计约 4 小时 CPU）持续占 1–2 个核，空闲窗口 6–28 W，并把 background 用的 P 簇
  抬到约 2.6 GHz（安静时 1.45 GHz）——background 候选的能量和时间都变了样。提交前先看 `top`。
  12 月 12 日 t2-0130 被打扰的原因没有查。

## 5. 未解决的问题和下一步候选假设
1. sheet 的 cool 分支（002）：等机器安静后 `--only sheet --profile cool --fresh` 重测再决定。
2. web 的 t2 要在安静机器上重测（`--fresh`）：时间倍数和 p5 余量。
3. 之后做一次完整的 `t2 --profile cool`，拿评估器打印的六任务得分。
4. 没有别的 cool 专属假设了（见第 3 节）。值得别的谱系做、做成后 cool 档直接受益的：
   VT 的 XPC 服务跑在 S 簇这件事只能从 FFmpeg 源码或系统接口下手（vt 谱系）；nc_* 的内存流量（4K 帧的搬运）。
