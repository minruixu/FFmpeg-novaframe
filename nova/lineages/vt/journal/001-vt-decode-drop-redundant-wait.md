# 001 硬解每帧少一次同步 XPC 往返：去掉 DecodeFrame 之后多余的 WaitForAsynchronousFrames

- 谱系 / 父提交: vt / f887de7
- 状态: 进行中

## 假设（改代码之前写）
机制：`libavcodec/videotoolbox.c` 的 `videotoolbox_session_decode_frame()` 每解一帧先调用
`VTDecompressionSessionDecodeFrame(session, sample, 0 /* decodeFlags */, …)`，紧接着调用
`VTDecompressionSessionWaitForAsynchronousFrames(session)`。SDK 头文件写明：两个标志
（`EnableAsynchronousDecompression`、`EnableTemporalProcessing`）都不设置时，“解压必须完成，输出回调在
`VTDecompressionSessionDecodeFrame` 返回之前被调用”（`VTDecompressionSession.h:170-171`，`VTErrors.h` 中
`VTDecodeFrameFlags` 的说明同义）。FFmpeg 传的正是 0，所以返回时这一帧已经交出，没有任何异步帧或被延迟的帧可等。
但这次“等待”并不是空操作：硬解在系统的 `VTDecoderXPCService` 进程里做，`WaitForAsynchronousFrames` →
`VTDecompressionSessionFinishDelayedFrames` → `RemoteVideoDecoder_FinishDelayedFrames` →
`xpc_connection_send_message_with_reply_sync`，即每帧多一次到辅助进程的同步消息往返：ffmpeg 的解码线程多阻塞一次，
辅助进程（它的线程是固定优先级 47 / 53，不受 recipe 的后台 QoS 钳制，跑在 S 簇约 2.9 GHz）每帧多被唤醒一次。
去掉它，输出逐字节不变，每帧少一次往返。

依据：
- probe-0122-vt（nc_ingest，带采样）：15 个 ffmpeg 进程合计，`vtDecompressionSessionDecodeFrameCommon` 下 2063 个样本
  （占进程墙钟样本的约 65 %：同步提交 878 + 等待出帧的信号量 1095），`RemoteVideoDecoder_FinishDelayedFrames` 下 81 个，
  全部落在 `xpc_connection_send_message_with_reply_sync` → `mach_msg2_trap`：多余的往返约为解码墙钟的 3.9 %、进程墙钟的 2.6 %。
- probe-0121-vt（不采样，15 次循环 13.14 s）：两个辅助进程 3.11 CPU 秒 / 6.13 J，几乎全在 S 簇（平均 2.9 GHz，簇有 63.5 % 的时间开着，
  平均只有 0.49 个核在忙）；S 簇的能量 15.0 J 里只有 6.1 J 记在线程上。每次循环 4.75 J 的构成：CPU 簇 1.67 J（P 簇 0.66、S 簇 1.00），
  内存侧 1.73 J，fabric 0.41 J，媒体引擎 0.21 J，不在任何通道里的 0.74 J。
- Apple SDK 头文件（MacOSX.sdk，`VTDecompressionSession.h`、`VTErrors.h`）。

## 预测（改代码之前写）
- 受影响：所有走 VideoToolbox 硬解的任务（nc_ingest、nc_social、sheet、web）；master、seq 不变。所有输出逐字节不变
  （解码结果相同，只是少一次无事可做的往返）。
- nc_ingest：每次循环墙钟 −2–3 %（0.88 → 约 0.855 s）；`VTDecoderXPCService` 的 CPU 秒 −5–15 %（每次循环 0.130 → 0.11–0.125 s）；
  ffmpeg 的 `av:hevc:df*` 线程 CPU 略降；above_J −1–3 %（约 −0.05 到 −0.15 J），**低于 t1 的分辨率**（安静时 ± 约 10 %）。
- sheet（解码决定用时，1080p 每帧硬件时间更短，往返占比更大）：墙钟 −3–6 %，这对它 3 倍的时间上限是净增余量；above_J 变化不可分辨。
- nc_social：墙钟 −2–4 %；web：不可见（x264 决定一切）。
- 变体：无（单一改动）。
- 保留或撤销的判据：预期的能量效果小于 `harness/SMOKE.md` 的 4 % 线，按它的规定不凭能量差决定，而凭“其他依据”：
  (1) t0 通过、完整 t1 的 verdict 为 OK，四个硬解任务的输出体积和画质数字与参考 t1-0119-ref1 相同（评估器标 `=bytes` 的任务仍然标）；
  (2) 完整 t1 的总分相对参考没有“已分辨的变差”（`show --vs` 不是 resolved 的上升）；
  (3) 探针证实机制：nc_ingest 探针里解码辅助进程每次循环的 CPU 秒不高于 probe-0121-vt，每次循环墙钟不长于它。
  三条都满足 → 保留（同样的结果、更少的工作、更短的用时）；(1) 不满足 → 撤销；(2) 或 (3) 不满足 → 重测一次再定。
- 放弃标准：任何任务输出不同、帧数不符或解码报错（说明“返回前已出帧”的保证在这条远程解码路径上不成立）；或墙钟 / 辅助进程 CPU 反而上升。

## 改动
（评估之后填写）

## 结果
（评估之后填写）

## 分析
（评估之后填写）

## 决定
（评估之后填写）

## external
无（只读了本机 SDK 自带的 Apple 头文件）
