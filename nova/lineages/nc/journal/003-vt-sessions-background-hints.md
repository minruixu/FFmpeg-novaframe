# 003 告诉 VideoToolbox“这不是实时播放”：解码会话与编码会话的后台 / 省电提示

- 谱系 / 父提交: nc / 61e694d（recipe 仍是起点设计；001、002 的评估此时还在队列里，本条与它们互不依赖）
- 状态: 撤销（未并入；补丁保留在 diag/）

## 假设（改代码之前写）
机制：FFmpeg 的 VideoToolbox 硬解（`libavcodec/videotoolbox.c`）创建 `VTDecompressionSession` 后不设置任何属性
（全文件没有一次 `VTSessionSetProperty`）。按 Apple 头文件 `VTDecompressionProperties.h` 的说明：
`kVTDecompressionPropertyKey_RealTime` 不设置时“VideoToolbox 把会话当作实时播放对待”，设为 false 表示“可以用比实时
解码更低的优先级跑这条解码流水线”；`kVTDecompressionPropertyKey_MaximizePowerEfficiency` 设为 true 表示“客户端在后台工作，
解码器可以采取措施把对功耗和其他系统活动的影响降到最低”。转码 / 入库正是这种情况，而 FFmpeg 从不告诉系统。
编码侧 `h264_videotoolbox` 已有 `-power_efficient`（`kVTCompressionPropertyKey_MaximizePowerEfficiency`，默认不设置）
和 `-realtime`（recipe 里已是 0）。
本机这两个任务的能量大头是 CPU（大半在进程树之外，即系统替编解码会话做的工作）而不是编解码硬件块
（`docs/meter.md` 5.E：12 次硬编里 AVE0 只有 1.5 J，CPU 31 J）；起点测量里 S 簇以 3.2–4.0 GHz 在跑。
如果这些提示让系统把会话的工作放到低优先级（低频、P 簇），同样的工作量应当花更少的能量，代价是时间变长。

依据：Apple SDK 头文件（MacOSX26.sdk，`VTDecompressionProperties.h:187-211`、`VTCompressionProperties.h:590-624`）；
t1-0003/0004/0005-start 的簇活动与 `soc_cpu_j`；`docs/ffmpeg-apple-map.md` 2.3（编码器不设 MaximizePowerEfficiency）。

## 预测（改代码之前写）
- 源码改动默认不生效（不给标志时行为与上游逐字节相同），所以其余四个任务不变；nc_ingest、nc_social 在给出标志时变化。
- 变体（都在起点 recipe 上，只加选项；同一个构建）：
  - V1 只给编码器 `-power_efficient 1`：above_J −0–10 %，wall +0–20 %；画质 / 体积可能有小变化（编码器换模式），预计在容差内。
  - V2 只给解码器 `-hwaccel_flags +power_efficient`（RealTime=false + MaximizePowerEfficiency=true）：above_J −3–10 %，
    wall +0–20 %；解码结果逐位不变，所以画质、体积不变。
  - V3 = V1 + V2：above_J −5–18 %，wall +5–40 %。
  - 备用（看到结果后才决定是否追加）：V4 只给 `+non_realtime`，把 RealTime 和 MaximizePowerEfficiency 分开。
- 保留或撤销的判据：两个任务都要看（nc_ingest 散布 2.8 %，nc_social 屏幕熄灭时约 1 %）。某个变体在两个任务上
  above_J 都下降、且两者按权重合计下降 ≥ 8 %（idle_w < 3 W、未标 noisy）→ 保留；合计 4–8 % → `--fresh` 再测一次，
  两次同向才保留；< 4 % → 撤销（不为不到分辨率的差别往 FFmpeg 里加公共标志）。above_W 也下降算加分。
  保留前按规定跑一次完整 t1（源码改动）。画质 / 体积 / 时间（3 倍）任何一项越界则该变体出局。
- 放弃标准：V1–V3 都在 ±4 % 以内，或能量反而上升（时间拉长而“其余”部分随时间增加）。

## 第一批结果与追加变体（看到 V1–V3 的结果之后、提交追加变体之前写）
- 说明：补丁是在写完上面的预测之前就起草好的（等队列时写在 `tmp/` 里），但所有评估都在本条计划提交之后才提交。
- 诊断 t0-0033-nc：补丁编译通过（58 s，改了 `avcodec.h` 所以是全量重编）；两个解码属性都被系统接受
  （`RealTime=false set (0)`、`MaximizePowerEfficiency=true set (0)`）。
- 第一批（起点 recipe + 选项，`--only nc_ingest,nc_social`；起点基线 7.61 / 10.45 J）：

  | 变体 | run | nc_ingest above_J / wall | nc_social above_J / wall | 子集加权分 | 硬件块（每次） |
  |---|---|---|---|---|---|
  | V1 编码器 | t1-0034-nc | 7.0（rel 0.921，**noisy**）/ 0.69 s | 10.1（0.967）/ 0.45 s | 0.9489 | AVE 0.53 → 0.016 s、0.26 → 0.015 s |
  | V2 解码器 | t1-0035-nc | 7.4（0.968）/ 0.69 s | 10.4（0.993）/ 0.45 s | 0.9828 | AVD 0.24 / 0.15 s → 0（不再离开最低电压档） |
  | V3 两者 | t1-0036-nc | 7.0（0.921）/ 0.90 s（×1.31） | 10.7（1.025）/ 0.46 s | 0.9832 | AVE、AVD 都留在最低档 |

  三个变体的输出与起点逐字节相同（proxy.mp4 2101362 字节、seg.h264 5020070 字节，指标一致）。
- 读法：提示确实改变了硬件块的工作点（编码器、解码器不再升压），不改变输出，单独使用时也不改变用时；
  但在起点 recipe 上能量的变化（−0.1 到 −0.6 J）与这两个任务单次测量的噪声（约 ±3 %）同量级，V3 的 nc_social 甚至是 +2.5 %。
  按判据，V2、V3 不到 4 %；V1 在 4–8 % 之间但 nc_ingest 那次被标了 noisy，不算证据。
  预测的方向大体对，幅度偏小的原因现在清楚了：起点 recipe 的能量大半是进程内的搬运（拷回、swscale、管道），提示碰不到那部分。
- 追加两个变体（上限），放到 001 保留下来的零拷贝 nc_social 上，因为那里只剩 4.0 J、几乎全是会话自身的开销，
  同样的绝对节省会是更大的比例；并且直接用 t2（三次测量取中位数）去比 t2-0059-nc（零拷贝本身的 t2），避开单次测量的噪声：
  - F1：零拷贝 recipe + 编码器 `-power_efficient 1`（只改 recipe，不需要补丁）。预测：above_J 比 t2-0059-nc 低 3–8 %，wall 不变，输出逐字节不变。
  - F2：F1 + 解码器 `-hwaccel_flags +power_efficient` + `scale_vt=…:realtime=0`（需要补丁）。预测：比 t2-0059-nc 低 3–12 %；
    wall 可能变长（V3 的 nc_ingest 变长了 31 %，原因不明），输出逐字节不变。
  - 判据：对 t2-0059-nc 的中位数低 ≥ 8 % → 保留；4–8 % → 保留并在最终候选的 t2 上复核；< 4 % → 撤销。
    F1 与 F2 相差 < 4 % 时取 F1（不需要改 FFmpeg）。nc_ingest 等 002 定下 recipe 后在合并候选上一起复核。

## 改动
源码（`nova/lineages/nc/diag/003-vt-hints.patch`，不给标志时行为与上游相同）：
- `libavcodec/avcodec.h` / `options_table.h`：`AV_HWACCEL_FLAG_NON_REALTIME`（`-hwaccel_flags +non_realtime`）、
  `AV_HWACCEL_FLAG_POWER_EFFICIENT`（`+power_efficient`，隐含前者）。
- `libavcodec/videotoolbox.c`：解码会话建好后按标志设置 `kVTDecompressionPropertyKey_RealTime=false`、
  `kVTDecompressionPropertyKey_MaximizePowerEfficiency=true`，结果以 verbose 级别写日志。
- `libavfilter/vf_scale_vt.c`：选项 `realtime`（-1 不设置 / 0 / 1）→ `kVTPixelTransferPropertyKey_RealTime`。
recipe 侧：编码器 `-power_efficient 1`（FFmpeg 已有的选项）、解码器 `-hwaccel_flags +power_efficient`、`scale_vt=…:realtime=0`。

## 结果
- 第一批（起点 recipe 上，t1）见上表：V1 0.9489（nc_ingest 那次 noisy）、V2 0.9828、V3 0.9832（子集加权分）。
- 追加（零拷贝 nc_social，无 QoS 钳制，t2 三次测量；对照 t2-0059-nc：3.913 / 3.783 / 3.950，中位数 3.9 J，rel 0.372，wall 0.45 s，above_W 8.6）：
  - F1 = t2-0075-nc：3.868（noisy）/ 4.060 / 4.018，中位数 4.0 J（rel 0.382，标 noisy），wall 0.47 s。输出与对照逐字节相同。
  - F2 = t2-0076-nc：3.660 / 3.668 / 3.951，中位数 3.7 J（rel 0.349），wall 0.52 s（比对照长 15 %），above_W 7.1。输出与对照逐字节相同。
- 只做测量的 run：t0-0033-nc（补丁能否编译、属性是否被接受）。在新父 recipe 上的复核：t2-0100-nc（结果到后补在“决定”里）。

## 分析
- 编码器的 `-power_efficient 1`：硬件块确实不再升压（AVE 忙碌时间 0.28 → 0.016 s），但能量没有变（F1 对对照 +2.7 %，在噪声内）。
  与 `docs/meter.md` 5.E 一致：编码硬件块本身的能量只占很小一部分，换工作点省不出可测的量。预测（−3–8 %）错。
- 解码器的提示（F2 与 F1 之差）：−8.7 %，同时用时 +11 %、平均额外功率 8.6 → 7.1 W。解码块留在最低电压档、每帧解码变慢，
  整条流水线跟着慢下来，但总能量下降——这是本轮唯一一个“更慢但更省”的硬件侧旋钮。F2 相对对照 −6.3 %，落在 4–8 % 档。
- V3 在 nc_ingest 上用时 +31 % 的原因现在可以解释：解码器进入省电模式后每帧解码变慢，而起点 recipe 的用时正是由同步硬解决定的。
- 局限：F1/F2 是在没有 004 的 QoS 钳制、且用 `scale_vt` 的 recipe 上测的；最终候选的父 recipe 已经变了（后台 QoS，nc_social 可能改回精确缩放），
  绝对节省（约 0.25 J / 次）是否还在，要看 t2-0100-nc。

## 决定
撤销（源码补丁不并入，`diag/003-vt-hints.patch` 保留）。
- 在新的父 recipe 上的复核 t2-0100-nc（后台 QoS；nc_social = 精确缩放 A + 解码器 `+power_efficient`；nc_ingest = I2 + 解码器提示 + `scale_vt realtime=0`）：
  nc_social 3.8 J（rel 0.365；3.878 / 3.778 / 3.835），对照 t2-0096-nc 4.0 J（rel 0.379；3.991 / 3.770 / 4.001）：−3.9 %，三次测量互相重叠；
  nc_ingest 6.9 J（rel 0.562；6.887 / 5.969 / 6.953），对照 t2-0098-nc 7.0 J（rel 0.575）：−2 %。用时不变（0.63 s、1.35 s）。
- 按判据（< 4 % 撤销）：编码器提示无效；解码器提示在“无 QoS 钳制、用时由硬解决定”的流水线上有 −6 % 左右（F2），
  一旦进程被钳到后台 QoS（CPU 成为瓶颈、整体功率已经很低），剩下的效果不到 4 %，不足以为它往 FFmpeg 里加两个公共标志并重测全部任务。
- 留下的认识：(1) 这些提示改变的是硬件块的电压档位，而硬件块本身只占这类任务能量的一小部分；
  (2) FFmpeg 不设置任何解码会话属性这件事是真的，补丁可用，哪天流水线重新变成硬件受限（例如修好硬件缩放的取样偏移、
  不再需要 CPU 缩放）时值得重测。

## external
无（只读了本机 SDK 自带的 Apple 头文件）
