# cool 谱系笔记

范围：六个任务在 `NV_PROFILE=cool`（时间上限 6 倍）下的配方分支。normal 档的命令属于别的谱系，一字不动；
FFmpeg 源码和构建不在范围内。轮次 R1（harness h1），预算 5 个迭代，用了 2 个（001 保留，002 撤销）。
提交都用 `--profile cool`。本轮参考：t1-0119-ref1（未改动的 `nova`，normal 档，t1 0.2857 ± 0.0230）。
标记：【已测】= 评估器给出且没有标 noisy 的数；【noisy】= 评估器标了 noisy，不是证据；【推算】= 没有测量支持。

## 1. 当前最优
候选 = 提交 323feae 的配方（之后的提交只改日志、笔记、`diag/`）：`web.sh` 有 cool 分支，其余五个配方与 `nova` 相同
（master、seq、nc_ingest、nc_social、sheet 不认 `NV_PROFILE`，两档是同一条命令、同一次测量）。

| | run | 评估器打印 | web 行 |
|---|---|---|---|
| t1【已测】 | t1-0124-cool（`--only web`） | PARTIAL SCORE over web 0.1988 ± 0.0242，OK | 24.7 J，rel 0.199 ±12 %，3.9 W，peak 13.1 W，42 ℃，6.27 s（3.72 倍），体积 1.04x，vmaf 95.68 p5 91.17 |
| t2【noisy】 | t2-0130-cool（`--only web`） | PARTIAL SCORE over web 0.3849 ± 0.1426，OK | 104.4 J，rel 0.385 ±37 %（noisy，不是证据），8.4 W，12.74 s（3.95 倍），体积 1.01x，vmaf 95.08 p5 86.96 |

- 对参考：`show t1-0124-cool --vs t1-0119-ref1`：web 24.7 ± 3.0 J 对 60.6 ± 1.7 J，ratio 0.408，resolved。
- 六任务的 cool 得分评估器没有打印过。折合 t1【推算】：0.2857 − 0.2 × (0.488 − 0.199) ≈ 0.228。
  要评估器打印它，需要在安静机器上重测参考里 noisy 的两行（master、nc_ingest；noisy 的结果不进缓存），
  即一次 `t1 --profile cool`（2 个单位，其余走缓存）。
- **还缺的确认**：安静机器上的 `t2 --only web --profile cool`（时间倍数、p5、能量）。

## 2. 已确认有效的机制
- **web 整个进程进 background（001）【已测，t1】。** 命令与 normal 档相同，只把 `taskpolicy -c utility` 换成
  `-c background`。60.6 → 24.7 J，51.0 → 3.9 W，峰值温度 74 → 42 ℃，wall 1.19 → 6.27 s（起点的 3.72 倍），
  画质体积在运行间差别内。每 CPU 秒的整机能量：utility 5.5 J，background 0.80 J；CPU 秒是 2.8 倍。
  normal 档不能用它只是因为 3 倍上限。做完之后 cool 档里没有哪个任务的平均额外功率超过约 6 W（normal 档 web 是 51 W）。

## 3. 已确认无效或有害的做法
- **sheet 的硬解进程进 background（002，撤销）【noisy ×2】。** t1-0132-cool 2.9 J、t1-0144-cool 2.7 J，对参考 2.7 J
  （`show --vs`：tied，ratio 1.008）；wall 0.74–0.77 对 0.63 s；输出逐字节不变。两次都 noisy，不是证据，但没有任何
  迹象显示它省能，只看到变慢。分支在 `diag/002-sheet-cool-branch.patch`；安静机器上一次 t1 可以重判，我的预测是打平。
- 下面是**算过、认为不值得花测量**的（都没有测）：
  - background 下用软件替代硬件：4K HEVC 软解每帧 30–100 mJ，而现在整条 nc 流水线每帧才 28–37 mJ；x264 替代硬件
    编码器（540p 代理约 1.7–2.1 J，1080p 片段 2–4 J）不低于现在整任务的能量；web 输入改软解约省 3–4 J（web 的 13–16 %，
    在 ±12 % 的分辨率之下）却多 1.2 s 墙钟，把时间余量吃光。
  - 用两个 P 簇：background 的线程只落在一个 P 簇上，27 个可运行线程也不溢出（t1-0124-cool：P0 5.14、P1 0.00）。
  - 减线程降功率：background 下"其余"功率有随时间走的部分（web 1.7 W），同样的 CPU 秒摊得更长只会多花。
  - 配方里做占空比（`taskpolicy -B -p` 来回切）：需要定时，配方不许 `sleep`。

## 4. 对 FFmpeg / 负载行为的事实性观察
- **cool 档能买到的只有一样东西：把还没进 background 的纯 CPU 任务搬进去。** R0 之后只剩 web。master、seq、nc_* 在
  normal 档已经在 background，时间倍数 0.5–1.5，对它们 cool = normal；别的谱系在 normal 档的改进可以原样用于 cool。
  web 的 cool 分支 = normal 的 web 命令把 `-c utility` 换成 `-c background`；x264 谱系若改了 normal 的 web 命令，
  按同样的替换重做 cool 分支，再测一次时间倍数即可。
- **硬件任务里 `taskpolicy` 钳不到的部分比钳得到的大（probe-0125-cool、probe-0126-cool）。** ffmpeg 在 background 时，
  `VTDecoderXPCService` / `VTEncoderXPCService`（launchd 的子进程，不在进程树里）仍在默认档跑在 S 簇 3.3–4 GHz，
  每 CPU 秒 2.2–4 J。nc_social 20 次重复：ffmpeg 22.8 CPU 秒只有 12.8 J，两个服务 3.2 CPU 秒就有 8.1 J；
  `Energy Model` 里 S 簇 27.5 J、P 簇 17.7 J。整机增量的构成：CPU 簇 34 %、内存侧 29 %、fabric 5 %、
  媒体引擎自身 2.5 %、不在任何通道里的 24.5 %。ffmpeg 自己的线程只占整机增量的约 10 %。
  （两次 probe 都在不安静的机器上跑：份额可参考，绝对值不可信。）`taskpolicy -b` 同样钳不到服务（nc 004）。
- nc_social 进程内 58 % 的 CPU 是 swscale 的 slice 线程（每进程约 35 个线程），nc_ingest 是 43 %（每进程约 130 个线程）。
- 参考 run 的簇占用（t1-0119-ref1）：master 4.30 核 @ 1420 MHz；seq 1.49 核；nc_* 的 S 簇 0.44–0.51 核 @ 约 3 GHz
  （master、seq 只有 0.09–0.13）；sheet（默认档）S 0.49 核 @ 3454。
- 能量构成（cpu_J / rest_J）：nc_social 1.0 / 2.9；nc_ingest 2.1 / 3.0；sheet 0.8 / 1.9；web（background）13.9 / 10.8。
- **web 在 cool 档的时间倍数随输入而变**：t1 3.72 倍【已测】；t2 3.95 倍【noisy：那次 background 簇被别的负载抬到
  1778 MHz，安静时是 1452 MHz】，折算约 4.05–4.8 倍【推算】。机制：起点的 x264 能用上 10–13 个快核，background 只有
  6 个慢核；起点越并行倍数越大，起点 16 个忙核时约 5.6 倍【推算】。R0 的留出集上 normal 档 web 的倍数比开发集大 26 %，
  同比例推到 cool 是 4.5–5.4 倍【推算】。utility 和 background 之间没有别的工作点，越线时的退路只有 cool = normal。
- web 的 p5：t1 −0.08；t2（noisy 那次，画质读数不受打扰影响）−0.71（容差 1.5）。27 帧线程 + VBV 的输出不可重复
  （utility 与 background 两次的字节数不同），样本只有一个。
- h1 的 ±%：窗口里重复多次的短任务 ±% 小（web 6 次重复 ±12 %）；只跑一次的长任务最差（master ±39 %）。
- **机器不安静时 background 候选的测量作废**：2026-12-13 `ApplicationsStorageExtension` / `StorageManagementService`
  （系统设置的"储存空间"面板开着，已运行 17 小时、各累计约 4 小时 CPU）持续占 1–2 个核，空闲窗口 6–28 W，并把
  background 用的 P 簇抬到约 2.6 GHz——background 候选的能量和时间都变了样。提交前先看 `ps -Ao %cpu,comm -r | head`。
  12 月 12 日 t2-0130 被打扰的原因没有查（那两个进程当时还没启动）。评估器不缓存 noisy 的结果。

## 5. 未解决的问题和下一步候选假设
1. 安静机器上重测 `t2 --only web --profile cool`：时间倍数（预计 4.05–4.8）、p5 余量、能量（预计 rel 0.17–0.21）。
2. 安静机器上一次 `t1 --profile cool`（全任务）：拿评估器打印的六任务 cool 得分（预计约 0.23）。
3. sheet 的 cool 分支（`diag/` 里的补丁）在安静机器上重判一次；预测打平，不值得更多。
4. 没有别的 cool 专属假设（见第 3 节）。做成后 cool 档直接受益、但不在配方范围内的两件事：
   (a) VT 的 XPC 服务跑在 S 簇默认档——只能从 FFmpeg 源码 / VideoToolbox 的会话属性下手（vt 谱系）；
   (b) nc_* 的内存流量（4K 帧的搬运占整机增量近三成）——半尺寸解码输出或修正后的硬件缩放（nc 005、nc 第 5 节）。
5. 若主人愿意放宽规则 6 对"定时切换调度档"的限制到配方层（现在只对 FFmpeg 内部的定时线程放行），
   web 可以在 utility 和 background 之间取任意时间倍数，时间余量就不再是问题。
