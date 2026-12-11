# nc 谱系笔记

范围：任务 `nc_ingest`、`nc_social` 的 recipe，以及这两个任务依赖的 FFmpeg 源码 / 构建。R0（试点轮）已用完 5 个迭代。
只改这两个任务时：总分 = 0.75 + 0.10 × rel(nc_ingest) + 0.15 × rel(nc_social)（`--only` 打印的是子集内的加权分；其余四个任务没有重测）。
工具：`tools/rundetail.py <run_id>`（idle、簇活动、各硬件块时间、全部输出指标）；`tools/timeline.py <日志>`（`-loglevel time+debug` 日志的时间线）；
`tools/qwait.sh <run_id>`（安静地等一个 run）。各变体的 recipe 和两个源码补丁都在 `diag/`。

## 1. 当前最优（只改 recipe，构建与起点相同）
- 提交：recipe 定稿于 a1ee37d（之后的提交只改日志和笔记）。
  - nc_ingest：起点 recipe 原样，外面套 `taskpolicy -c background`。输出与起点逐字节相同。
  - nc_social：单进程（不再有 rawvideo 管道和第二个进程），硬解 → 拷回 → swscale 双三次 → 硬编，外面套 `taskpolicy -c background`。
    画面比起点更接近参考（psnr_y +2.8 dB）：起点在编码进程里多做了一次并非本意的色彩矩阵转换。
- 成绩（起点 = 1）：见第 1b 节的表。

## 1b. 成绩表（above_J，括号内 rel；t1 起点 nc_ingest 7.61 J、nc_social 10.45 J；t2 起点 12.26 J、10.52 J）
| 方案 | nc_ingest t1 | nc_ingest t2 | nc_social t1 | nc_social t2 | 画质风险 |
|---|---|---|---|---|---|
| **提交的候选**（起点 ingest + QoS；精确缩放 social + QoS） | 4.6（0.611，t1-0057） | 8.4（0.688，t2-0089） | 3.8（0.367，t1-0091） | 4.0（0.379，t2-0096） | 无：ingest 逐字节不变，social 各项不低于起点 |
| 选项 B：`scale_vt` 零拷贝 social + QoS | – | – | 3.7 / 3.5（0.356 / 0.336，t1-0057/0058） | 3.2（0.306，t2-0089） | vmaf_p5 余量 0.48（t1）/ 0.24（t2） |
| 选项 H/I1：半尺寸解码（补丁）+ QoS | 3.8（0.502，t1-0099） | 6.0（0.487，t2-0104） | 2.6（0.246，t1-0099） | 2.7（0.254，t2-0104） | social 同 B；ingest 代理 vmaf_p5 余量 0.66 |
| 选项 I2：`scale_vt` 2:1 + 下载 + QoS（不需补丁） | 4.6（0.608，t1-0090） | 7.0（0.575，t2-0098） | – | – | 代理 vmaf_p5 余量 0.56（t1）/ 0.93（t2） |
候选的同一提交重跑：t1-0102-nc（子集加权分 0.4693：nc_ingest 4.7 J / 0.623 重新测量，nc_social 3.8 J / 0.367 取自缓存）、t2-0103-nc（0.5028：8.4 J / 0.688、4.0 J / 0.379，均取自缓存），verdict 都是 OK。折合总分（其余任务按 1.0，未重测）：t1 ≈ 0.75 + 0.0623 + 0.0551 = 0.867；t2 ≈ 0.75 + 0.0688 + 0.0569 = 0.876。半尺寸解码选项的子集加权分：t1 0.3481（t1-0099）、t2 0.3471（t2-0104），折合总分约 0.837。

## 2. 已确认有效的机制
1. **后台 QoS 钳制**（004）：`taskpolicy -c background` 把进程的线程放到 P 簇约 1.5 GHz。同样的指令、同样的输出，进程树 CPU 能量降到约 1/3
   （nc_ingest 1.49 → 0.55 J），整机 above_J −39 %（起点 recipe），用时 ×1.25–1.4。`-c utility` 完全无效（线程仍在 S 簇）；`-b` 与 `-c background` 无法区分。
   这对任何 CPU 型负载都应成立（别的任务不在我的范围内，没测）。
2. **去掉搬运**（001）：起点 nc_social 的 rawvideo 管道 + 第二个进程 + 管道另一端自动插入的色彩转换占 28 %（10.45 → 7.5 J，不含 QoS）；
   再把缩放也留在 VideoToolbox 里 → 4.0 J。但在后台 QoS 之下，CPU 双三次（3.8 J）与硬件缩放（3.5–3.7 J）几乎一样省——
   **在哪种核、什么频率上做，比用不用硬件更重要**。
3. **半尺寸解码输出**（005，补丁未并入）：硬解每帧本来就过一遍缩放器（MSR）才交出 4K 表面；直接向解码会话要半尺寸缓冲，
   缩小就并进那一遍，`scale_vt` 和 4K 表面都省掉：零拷贝 social 4.0 → 3.4 J，加 QoS 2.6 J；ingest 加 QoS 3.8 J。画面与 `scale_vt` 相同。

## 3. 已确认无效或有害的做法
- **硬件缩放器的画面不能直接顶替 swscale**（002、005 的 t0-0094-nc）：它的亮度取样位置相对 swscale 的中心对齐向左上偏约 (倍数−1)/2 个源像素量级
  （2:1 ≈ 0.25 个输出像素，4:1 ≈ 0.3–0.4 个）。4:1 直接出 540p 代理 → vmaf 98.9 → 88.7，违规；分两步 2:1 也一样（偏移相加）。
  2:1 后再由 swscale area 缩一次可以过线，但 vmaf_p5 余量不到 1 分。vmaf 在测试素材上大多饱和在 100，只有零运动的第 0 帧显出差别
  （起点 89.95、硬件缩放 86.85、精确缩放 91.36）——静止镜头上硬件缩放路线很可能越线。
- **VideoToolbox 会话提示**（003）：编码器 `-power_efficient 1` 只改变硬件块的电压档位，能量不变；解码器
  `MaximizePowerEfficiency` / `RealTime=false`（补丁）在无 QoS、硬件受限的流水线上 −6 %，加了后台 QoS 之后 < 4 %。未并入。
- `hwmap`（不拷回，直接读解码表面）相对拷回没有可分辨的收益（3.85 对 3.83 J）。
- ffmpeg 可执行文件的启动成本（4400 万条指令）不值得优化；`-threads 1` 之类进程内的调整也不值得（零拷贝后进程自己只有 0.25 J）。

## 4. 对 FFmpeg / 负载行为的事实性观察
- 这两个“硬件任务”的能量大头是 CPU（多数在进程树之外）和内存，不是编解码硬件块。
- 用时由同步硬解（约 3.5 ms/帧）和每次调用的固定开销决定：约 150 ms 是解码会话（55–70 ms）、第一帧（22 ms）、编码会话（30–70 ms）
  串行建立的时间（t0-0029 / 0046 / 0069-nc 的时间线）。nc_ingest 的固定部分约 0.18 s / 3 J（t1 的 39 %）。
  fftools 强制给 mp4 加 global header，`h264_videotoolbox` 因此多建一个临时编码会话（约 30–40 ms），命令行关不掉。
- **起点 nc_social 的色彩误差**：编码进程从管道读到无色彩标记的 nv12，输出要求 bt709/tv，滤镜图自动插入 `auto_scale_0`，
  swscale “using intermediate RGB to convert”。NovaCut 的 C6 编码参数应当在输入侧写明 `-colorspace/-color_range`（见 `docs/workloads.md` R23 一带）。
  起点的码流里 color_transfer / color_primaries 是 unknown，候选的是 bt709（recipe 的选项本来就这样要求）。
- 单次 t1 测量的噪声约 ±3 %，偶尔有别的进程的尖峰（看 peak_W）；nc_ingest 的 t2 三次测量可以差 18 %。小于 8 % 的效果要看 t2 中位数。
- `-threads 4` 写在 `-i` 前只管解码器；滤镜图线程数自动（16），每个 `scale` 另有 16 线程的 swscale 池。

## 5. 未解决的问题和下一步候选假设
1. **修正硬件缩放的取样位置**（最值得做）。证据：t0-0094-nc。做法候选：`scale_vt` 已经给源设置 clean aperture；把它的中心偏移设成
   (倍数−1)/2 个源像素（可以是小数），或经 `kVTDecompressionPropertyKey_PixelTransferProperties` 对解码器内部的转换做同样的事。
   用 `diag/diag-scaler-phase.sh` 验证：2:1 对 bicubic 的同位置 PSNR 应从 42.9 升到 48 dB 左右。修好后“半尺寸解码 + QoS”
   （子集加权分 0.348，对候选的 0.46）就能带着画质余量并入，补丁现成（`diag/005-stacked-003-plus-half-size.patch`，其中 half_size 部分）。
2. **半尺寸解码的接口**：现在只有“减半”这一档，recipe 靠 ffprobe 判断源是否恰为目标的 2 倍。更通用的是让调用方给出目标尺寸。
3. **`h264_videotoolbox` 的临时编码会话**（mp4 输出时为取参数集多建一个会话并编一帧）：让 mov 复用器从第一个包取参数集
   （`movenc.c` 已有这条路）即可省掉，约占 nc_ingest 固定开销的 1/5。需要同时改编码器和 fftools 强加 global header 的地方。
4. 精确缩放路线上还剩什么：进程树 CPU 0.54 J，SoC CPU 1.3 J，其余 2.5 J。若不修硬件缩放，下一步是减少 swscale 的工作量
   （双三次 4K → 1080p 的 16 线程池在 P 簇上是否过多、是否有更省的等价实现）。
5. 需要所有者 / 编排者裁定的事见 004 日志末尾的规则审计。
