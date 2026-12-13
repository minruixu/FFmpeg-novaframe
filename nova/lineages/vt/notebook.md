# vt 谱系笔记

范围（R1）：任务 `nc_ingest` 在 `normal` 档的 recipe，以及它用到的 FFmpeg VideoToolbox 路径（硬解胶水 `libavcodec/videotoolbox.c`、
硬编 `videotoolboxenc.c`、硬件帧传输 `libavutil/hwcontext_videotoolbox.c`、`ffmpeg` 程序驱动它们的方式）。这些源码也被 `sheet`、`web`、
`nc_social` 用到：源码改动保留前必须跑完整 t1。预算五个迭代。标记：【已测】= 评估器 / 探针给出的数；【推断】= 没有测量支持。

## 1. 当前最优
尚无保留的改动（起点 = `nova` 0c07201）。参考：t1-0119-ref1（总分 0.2857 ± 0.0230；nc_ingest 5.2 J，rel 0.683，±28 %，noisy）；
nc_ingest 单独重测 t1-0133-vt：5.1 J，rel 0.668，±8 %，仍标 noisy（机器主人在用机器，idle 约 6 W）。R0 的安静测量是 4.6 / 4.7 J。

## 2. 已确认有效的机制
（暂无）

## 3. 已确认无效或有害的做法
（暂无；R0 已确立而不必重测的见 `nova/lineages/nc/notebook.md` 第 3 节：编码器 / 解码器的省电提示在后台 QoS 下 < 4 %，
`hwmap` 代替拷回无收益，硬件缩放直接出代理因取样位置偏移而违规。）

## 4. 对 FFmpeg / 负载行为的事实性观察
### 4.1 nc_ingest 一次执行的能量去向（probe-0121-vt，15 次循环 13.14 s，每次循环 0.876 s，整机高于空闲 4.75 J）【已测】
| 块 | 每次循环 J | 份额 | 说明 |
|---|---|---|---|
| 内存侧（DCS0 + DRAM0 + AMCC0） | 1.73 | 36.5 % | 最大的一块；DRAM 频率档 F2 占 56 %，F5–F8 合计 26 %（空闲时 F1 98 %） |
| S 簇（Super） | 1.00 | 21 % | 其中记到线程上的只有 0.41 J，几乎全是两个 VT 辅助进程；簇有 63.5 % 的时间开着，平均只有 0.49 核在忙、2.9 GHz |
| P 簇 | 0.66 | 14 % | ffmpeg 自己（后台 QoS，1.4 GHz）：19.8 CPU 秒 / 8.1 J，即每次循环 1.32 CPU 秒只花 0.54 J |
| 不在任何 Energy Model 通道 | 0.74 | 15.5 % | |
| fabric | 0.41 | 8.7 % | |
| 媒体引擎 AVE0 + MSR0 | 0.21 | 4.3 % | 硬件块本身很便宜 |
- **ffmpeg 进程自己的 CPU 能量只占整机增量的 11 %**。进程内再怎么省（swscale 占其 CPU 的 56 %，拷回 memmove 12 %，AAC 编码 6 %），上限就是这 0.5 J。
- **两个辅助进程** `VTDecoderXPCService`（每次循环 0.130 CPU 秒 / 0.20 J）和 `VTEncoderXPCService`（0.077 CPU 秒 / 0.21 J）由 launchd 拉起，
  不在进程树里，**不受 `taskpolicy -c background` 钳制**：线程是固定优先级（`sharedRootQueue.47` = 47，`AVDFrameReceiver` = 53，`AVE_UCRecv` = 97），
  跑在 S 簇 2.7–3.9 GHz，每 CPU 秒 2–4 J（ffmpeg 在 P 簇是 0.41 J）。它们用 16 % 的 CPU 秒花掉了与整个 ffmpeg 进程相当的 CPU 能量，
  并且把 S 簇和 DRAM 频率档一起拉起来。每个 ffmpeg 进程各带一对新的辅助进程（进程启动本身：解码侧主线程约 27 ms、编码侧 19 ms，都在 S 簇）。
- 硬件块活跃份额：AVE0/1 69 %，AVD 27 %，MSR0/1 16 % / 13.5 %；中断：scaler0/1 各 3750（每帧 2 次），avd0 1905 + 3795。

### 4.2 解码一帧在客户端是怎么走的（probe-0122-vt 的调用栈，采样使时间膨胀，只取份额）【已测】
- `ff_videotoolbox_common_end_frame` → `VTDecompressionSessionDecodeFrame`（decodeFlags = 0）→ `RemoteVideoDecoder_DecodeFrameWithOptions`：
  (a) 把样本序列化进 XPC 消息，(b) `xpc_connection_send_message_with_reply_sync`（同步提交，878 个样本），(c) 在信号量上等这一帧被交回（1095 个样本）；
  然后 FFmpeg 再调 `VTDecompressionSessionWaitForAsynchronousFrames` → `RemoteVideoDecoder_FinishDelayedFrames` → 又一次同步 XPC（81 个样本）。
- 解码占 ffmpeg 进程墙钟样本的约 65 %：**解码是这条流水线的节拍**，每帧约 4.5 ms = 提交约 1.9 ms + 等出帧约 2.4 ms + 多余的往返约 0.2 ms。
- 硬解不是 async-safe 的 hwaccel（`libavcodec/pthread_frame.c` 的 `async_lock`）：工作线程只有在调用方线程停在解码器里面时才能做硬解；
  调用方（fftools 的 `dec0:0:hevc` 线程）在外面做拷回（每帧约 0.75 ms，1.4 GHz）时，下一帧的硬解不能开始。所以每帧周期 = 解码 + 拷回，串行。
  `-threads 4` 的四个帧线程被互斥锁串行化，只增加线程间交接。
- `libavutil/hwcontext.c` 的拷回缓冲已经走缓冲池（`transfer_buffer_alloc`），不是每帧新分配（`docs/ffmpeg-apple-map.md` 1.2 的那一条在 9.1 不成立）。

### 4.3 评估器 / 构建
- 改一个源文件的“增量”构建实测 63 s（与全量 59 s 相同）：每个不同的源码快照都是一次 1 分钟的 6 线程编译。诊断要攒成一个构建。
- nc_ingest 单次 t1 的 ± 在安静时约 10 %（0.4 W × 用时 + 2 %），两次测量要差约 20 % 才算 resolved。小于这个量的效果只能靠探针里的分块能量和 CPU 秒佐证。

## 5. 未解决的问题和下一步候选假设
（见各迭代的日志；本节在每个迭代结束后重写）
