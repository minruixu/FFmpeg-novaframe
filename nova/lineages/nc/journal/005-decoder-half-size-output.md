# 005 让硬解的输出阶段直接交出半尺寸画面（省掉 `scale_vt` 那一遍和 4K 输出表面）

- 谱系 / 父提交: nc / e920b2d（nc_social = 001 的 B；源码在 003 的补丁之上再加本条的改动，003 的标志在本条的 recipe 里不使用）
- 状态: 撤销（未并入本轮候选；机制成立，补丁与 recipe 保留在 diag/，需要裁定）

## 假设（改代码之前写）
机制：VideoToolbox 硬解 4K HEVC 时，每一帧在交给调用方之前本来就要过一遍硬件缩放器：
- 起点 recipe 里没有任何硬件缩放滤镜，`hw_active_s` 的 MSR0 却是每帧 1.1 ms，两个任务相同（都解 4K）；
- 只做硬编的测量（`LAB/data/tmp-meter/run3/vtx12.json`，软件帧 → h264_videotoolbox）里 MSR 是 0，所以不是编码器用的；
- 001 B 加了一个 `scale_vt` 之后 MSR0 正好翻倍（0.088 → 0.172 s / 75 帧）。
也就是说现在的流水线是：解码 → [缩放器：写出 4K nv12 表面] → `scale_vt` [缩放器：读 4K，写 1080p] → 编码。
FFmpeg 在创建解码会话时把输出缓冲的宽高写死为码流尺寸（`libavcodec/videotoolbox.c:videotoolbox_start` 里的
`videotoolbox_buffer_attributes_create(avctx->width, avctx->height, …)`）。如果直接向会话要半尺寸的输出缓冲，
解码输出阶段那一遍就可以顺带完成缩小：每帧少一次缩放器调用、少写再少读一张 12.4 MB 的 4K 表面，`scale_vt` 整个不需要。
001 之后 nc_social 的能量几乎全在进程之外（系统替各个 VideoToolbox 会话做的工作 + 内存），每帧少一个会话操作应当直接反映在这部分上。
另一种可能：系统是在现有输出阶段之后再叠一次内部转换来满足尺寸要求——那样缩放器遍数不变，能量不变。两种结果都能从 MSR 时间上分辨。

依据：t1-0004-start、t1-0015-nc 的 `meter-1.json`；`LAB/data/tmp-meter/run3/vtx12.json`；
`libavcodec/videotoolbox.c:544-608`（解码器已经会按实际收到的缓冲尺寸重建帧上下文）。

## 预测（改代码之前写）
- 只有 nc_social 变（recipe 用新标志；别的任务不用硬解，默认行为不变）。nc_ingest 要等 002 的结论，本条先不动它。
- 变体只有一个：H = `-hwaccel_flags +half_size`，不再有 `-vf scale_vt`；recipe 先用 ffprobe 读画面尺寸，只有源恰好是目标的 2 倍
  （3840x2160 → 1920x1080）才走这条路，否则走 001 B 的 `scale_vt`（对输入不做假设）。
- 若机制成立：MSR0 回到约 0.09 s / 次（现在 0.172）；above_J 比 B 的 4.03 J 低 5–12 %（3.55–3.85 J），其中已含多跑一次 ffprobe
  的代价（估计 +0.05–0.1 J）；wall 持平或略短。画质与 B 基本相同（同一个硬件缩放器；vmaf ±0.1，psnr_y ±0.2 dB），体积 ±1 %。
- 若系统只是在后面叠一次内部转换：MSR0 仍约 0.17 s，above_J 持平或因 ffprobe 略升（+1–3 %）。
- 保留或撤销的判据：nc_social 比 B 低 ≥ 8 %（idle_w < 3 W，未标 noisy）→ 保留，随后按规定跑完整 t1；
  4–8 % → 对 H 和 B 各 `--fresh` 重测一次，两次都同向才保留；< 4 % → 撤销（不值得为它加一个公共标志）。画质 / 体积越界则撤销。
- 放弃标准：MSR 时间没有下降，或 T0 表明会话不接受缩小的输出尺寸（输出不是 1920x1080）。

### 预测的补充（03:35 追加；此时 005 的评估 t1-0068-nc、t0-0069-nc 都还在排队，没有任何结果）
002 的四个变体全部因代理画质撤销，原因看起来是硬件缩放的亮度采样相位与 swscale 不同（见 002 的分析）。由此给本条加两个 nc_ingest 变体，
机制仍是同一个——让画面在离开 VideoToolbox 之前就是半尺寸，最后一步 2:1（area）留给 swscale：
- I1：起点的 nc_ingest recipe 原样，只加 `-hwaccel_flags +half_size`。解码输出阶段给 1080p，fftools 拷回的是 3.1 MB 而不是 12.4 MB，
  三条支路的 swscale 都从 1080p 出发（像素数 1/4）。预测：cpu_s 0.56 → 0.25–0.32；above_J 7.61 → 5.6–6.4（rel 0.74–0.84）；
  代理 psnr_y 37.3–38.0（硬件那一步偏 0.5 个源像素，area 2:1 之后剩 0.125 个输出像素）、vmaf ≥ 97.5；两条带 psnr ≥ 45 dB；wall 0.6–0.7 s。
- I2（对照：半尺寸画面由单独的传输会话而不是解码输出阶段产生，不需要源码改动）：
  `-hwaccel_output_format videotoolbox_vld` + `[0:v:0]scale_vt=1920:1080,hwdownload,format=nv12,split=3…`，后面与起点相同。
  预测：画质与 I1 相同；above_J 5.9–6.7（多一遍缩放器和一次滤镜级下载）。
- 判据：代理和两条带合规、above_J 比起点 7.61 J 低 ≥ 10 % 才保留；I1 与 I2 相差 < 4 % 时取 I2（不需要改 FFmpeg）；
  两条带的 psnr 要求离 38 dB 下限有 4 dB 以上余量。I1 只有在 H（nc_social）也成立时才有意义保留（同一个标志）。

## 改动
源码（在 003 的补丁之上；全文 `nova/lineages/nc/diag/005-stacked-003-plus-half-size.patch`）：
- `libavcodec/avcodec.h`：新增 `AV_HWACCEL_FLAG_HALF_SIZE`（1 << 6）；`libavcodec/options_table.h`：`-hwaccel_flags` 的常量 `half_size`。
- `libavcodec/videotoolbox.c`：`videotoolbox_start()` 在该标志下把解码会话的目标缓冲宽高设为码流尺寸的一半（向上取偶）；
  `videotoolbox_postproc_frame()` 在该标志下把输出帧的 width / height 改成实际收到的缓冲尺寸（帧上下文本来就会按缓冲尺寸重建）。
  不给标志时行为与上游相同，不改任何默认值。
recipe：nc_social 的 H（`diag/005-social_H.sh`）先用 ffprobe 读尺寸，源恰好是 3840x2160 时走
`-hwaccel_flags +half_size`（不再有 `-vf`），否则走 001 的 `scale_vt`。nc_ingest 的 I1 / I2 见 `diag/005-ingest_I1.sh`、`005-ingest_I2.sh`、`005-ingest_I2g.sh`。

## 结果
- H：t1-0068-nc（`--only nc_social`，父 recipe 无 QoS 钳制的 B 是 4.03 / 4.06 J，t1-0015 / 0056-nc）。T0 通过（输出 1920x1080），增量构建 17 s。
  above_J 3.4（rel 0.327；3.421），above_W 7.6，peak 9.6 W，wall 0.45 s（×1.01），cpu_s 0.1（0.076，含 ffprobe），
  vmaf 99.72 / p5 98.98 / psnr_y 40.74，体积 5.20 MB（×1.04），verdict OK；idle_w 1.6 W，未标 noisy。
  MSR0 忙碌 0.172 → 0.090 s / 次（回到起点的水平），SoC CPU 1.73 → 1.35 J，其余 2.3 → 2.07 J。
  诊断 t0-0069-nc：日志 `asking for 1920x1080 output instead of 3840x2160`，滤镜图输入即 1920x1080 的硬件帧；1 s 输入上全程 212 ms（B 是 242 ms）。

- I1 = t1-0086-nc（起点 nc_ingest recipe + `+half_size`，无 QoS）：above_J 5.7（rel 0.744；5.657），cpu_s 0.4（0.374），wall 0.66 s，
  代理 vmaf 98.24 / p5 92.59 / psnr_y 37.58（起点 98.93 / 94.93 / 38.21），tiles 48.74 dB、luma 47.51 dB，verdict OK。MSR0 0.142 s（与起点相同：一遍）。
- I2 = t1-0087-nc（`scale_vt` 2:1 + `hwdownload`，无 QoS）：above_J 6.4（rel 0.841；6.397），代理 vmaf 98.24 / p5 92.49 / psnr_y 37.58，
  tiles 46.78、luma 47.22 dB，verdict OK。MSR0 0.279 s（两遍）。
- 在 004 保留的后台 QoS 之下重测（同一变体，新的父 recipe）：
  - H + QoS、I1 + QoS = t1-0099-nc（`--only nc_ingest,nc_social`）：nc_ingest 3.8（rel 0.502），wall 0.81 s（×1.17），above_W 4.7；
    nc_social 2.6（rel 0.246），wall 0.56 s（×1.24），above_W 4.6；画质数字与无 QoS 时相同；子集加权分 0.3481，verdict OK。
  - I2 + QoS（recipe 里把“只对 3840x2160 及以上的源减半”写成了表达式）= t1-0090-nc：4.6（rel 0.608）；t2-0098-nc：7.0（rel 0.575），
    代理 vmaf 97.72 / p5 89.33 / psnr_y 37.08（t2 起点 98.46 / 91.40 / 37.75），verdict OK。
  - 对照（004 的候选）：nc_ingest 起点 recipe + QoS 4.6（rel 0.611，t1-0057-nc）、t2 8.4（rel 0.688，t2-0089-nc）；
    nc_social B + QoS 3.7 / 3.5（t1-0057 / 0058-nc）、t2 3.2（rel 0.306）；精确缩放 A + QoS 3.8（t1-0091-nc）、t2 4.0（rel 0.379，t2-0096-nc）。
  - H + QoS、I1 + QoS 的 t2 = t2-0104-nc：nc_ingest 6.0（rel 0.487），代理 vmaf 97.72 / p5 89.80 / psnr_y 37.08（t2 起点 98.46 / 91.40 / 37.75）；
    nc_social 2.7（rel 0.254），vmaf 99.71 / p5 98.74 / psnr_y 40.99；子集加权分 0.3471，verdict OK。
- 只做测量的 run：t0-0069-nc（H 的时间线）；t0-0094-nc（硬件缩放与 swscale 的亮度 PSNR，源整像素位移；回答“差别是不是采样位置偏移”）：

  | 硬件缩放 对 swscale | 同位置 | 源向右下移 1 px | 右下 2 px | 左上 1 px | 左上 2 px |
  |---|---|---|---|---|---|
  | 2:1（对 bicubic） | 42.86 dB | 39.02 | – | 32.78 | – |
  | 4:1（对 area） | 36.60 dB | 41.86 | 37.33 | 32.01 | 29.40 |

  2:1 对 area 同位置 42.67、对 bilinear 42.56；4:1 对 bicubic 同位置 36.59。

## 分析
- 机制成立，且比预测的强：解码会话被要求交出半尺寸缓冲后，缩放器只走一遍（MSR0 0.172 → 0.090 s），`scale_vt` 和 4K 输出表面消失。
  H 比 B 低 15 %（预测 5–12 %）；I1 比 I2 低 12 %；在后台 QoS 之下差距更大（H 2.6 对 B 3.5–3.7 J；I1 3.8 对 I2 4.6 J）。
  所以“解码输出阶段本来就过一遍缩放器”不是我的猜测，系统确实把缩小合并进了那一遍。画面与 `scale_vt` 的结果几乎相同（指标到小数点后三位一致）。
- 预测 I1 的画质（psnr_y 37.3–38.0，两条带 ≥ 45 dB）成立：37.58，47.5 / 48.7 dB。
- 但“硬件缩放的画面”本身有一个系统性的问题，t0-0094-nc 给出了直接证据：硬件缩放结果与“源向右下移动后再用 swscale 缩放”的结果更接近——
  4:1 时移 1 px 最好（41.86 对同位置 36.60 dB），2:1 时最佳位置在 0 与 1 px 之间（按三点抛物线估计约 0.37 px；4:1 约 1.06 px，比例正好是 (4−1):(2−1)）。
  即硬件缩放的取样位置相对 swscale 的中心对齐向左上偏了约 (倍数−1)/2 个源像素的量级：2:1 时约 0.25 个输出像素，4:1 时约 0.3–0.4 个输出像素。
  这解释了 002 的全部现象（一步 4:1 与两步 2:1 一样差；继续平均也消不掉；色度基本不受影响），也解释了 001 B 相对双三次只有 43 dB。
- 这个偏移带来的画质代价在本轮的素材上被 vmaf 的饱和遮住了（绝大多数帧 100 分），只在零运动的第 0 帧显形（起点 89.95，硬件缩放 86.85）。
  对静止镜头，硬件缩放的路线很可能越过 nc_social 的 vmaf 容差；nc_ingest 代理的 vmaf_p5 余量也只有 0.66（t1）/ 0.93（t2，I2）。
- 另一个没料到的结果：在后台 QoS 之下，I2（硬件减半 + 下载）在 t1 上相对“起点 recipe + QoS”没有优势（4.6 对 4.6 J），在 t2 上有（7.0 对 8.4 J）；
  I1 则两边都有（3.8 对 4.6 J）。差别在缩放器遍数和 4K 表面：I2 多出来的那一遍把省下的 CPU 抵消了大半。

## 决定
不并入本轮候选（仓库状态 = 撤销；补丁 `diag/005-stacked-003-plus-half-size.patch`，recipe `diag/005-social_Hg.sh`、`diag/005-ingest_I1g.sh`）。
按事先写的判据，H（比 B 低 15 %）和 I1（比起点低 26 %、代理合规、两条带余量 9 dB 以上）字面上都达到了保留线；不并入的原因不在 005 的数据，
而在它所依赖的硬件缩放画面：001 的最终决定是让 nc_social 回到精确缩放，nc_ingest 的代理 vmaf_p5 余量不足 1 分，
而且已经知道硬件缩放有约四分之一像素的取样偏移。这是一个需要所有者 / 编排者裁定的取舍：
t1 上“半尺寸解码 + QoS”的子集加权分是 0.3481（t1-0099-nc），本轮提交的候选是 0.46 左右——折合总分相差约 0.03。
下一步最值得做的是修正取样位置（见 notebook 第 5 节）：修好之后这条路线应当可以带着充足的画质余量并入。

## external
无（只读了本机 SDK 头文件）
