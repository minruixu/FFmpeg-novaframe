# vt 谱系笔记

范围（R1）：任务 `nc_ingest` 在 `normal` 档的 recipe，以及它用到的 FFmpeg VideoToolbox 路径（硬解胶水 `libavcodec/videotoolbox.c`、
硬编 `videotoolboxenc.c`、硬件帧传输 `libavutil/hwcontext_videotoolbox.c`、`ffmpeg` 程序驱动它们的方式）。这些源码也被 `sheet`、`web`、
`nc_social` 用到：源码改动保留前必须跑完整 t1。预算五个迭代。标记：【已测】= 评估器 / 探针给出的数；【推断】= 没有测量支持。

## 1. 当前最优
提交 e146665（`lin/vt`）= `nova` 0c07201 + 001 + 003，全部在 `libavcodec/videotoolbox.c`；六个 recipe 与 `nova` 相同。规则审计在日志 003 末尾。
五个迭代用了三个（001 保留、002 撤销、003 保留）；没有开第四个。
| 层 | run | 成绩 | 备注 |
|---|---|---|---|
| t1（完整） | t1-0181-vt | **0.2558 ± 0.0087**，verdict OK | 参考 t1-0119-ref1 是 0.2857 ± 0.0230（其中 master、nc_ingest 两行 noisy），`show --vs`：tied，energy x0.9160 |
| t1 逐任务 | 同上 + t1-0184-vt | nc_ingest 4.1 J（0.545）；nc_social 3.4 / 3.6 J（0.329 / 0.342）；sheet 2.4 / 2.4 J（0.173 / 0.178）；web 59.3 J（0.477） | 同批对照：nc_ingest 5.0 J（t1-0168-vt，resolved）；nc_social 3.9 / 4.0 J、sheet 2.7 / 2.6 J（tied） |
| t2（三个解码为主的任务） | t2-0187-vt | 子集加权分 **0.3237 ± 0.0175**，verdict OK：nc_ingest 7.1 J（0.579）、nc_social 3.9 J（0.371）、sheet 2.9 J（0.106） | master、seq、web 没有跑 t2；今天的对照 t2（t2-0188-vt、t2-0199-vt）是在机器不安静时测的，不能用；R0 之后的 `nova` 在 t2 上是 7.9 / 4.0 / 3.1 J（0.642 / 0.381 / 0.114） |

## 2. 已确认有效的机制
- **（003，保留）硬解会话共享解码器自己的缓冲池。** FFmpeg 给目标缓冲要了“OpenGL 纹理兼容”属性，解码器自己的缓冲（格式、尺寸、布局都一样）不带它，
  VideoToolbox 于是每帧经硬件缩放器把画面从解码器的池拷到调用方的池（`PixelBufferPoolIsShared = false`）。不要这个属性，这一遍就没有了：
  scaler 中断和 MSR 的电压档请求消失，解码辅助进程的指令数 −29 %，nc_ingest 每次循环 4.75 → 3.97 J（探针）/ 5.0 → 4.1 J（t1，resolved），
  用时 −16 % 到 −22 %，输出不变。nc_social、sheet 各 −10 % 左右（单批 tied，两批同向）。对所有硬解任务生效，不需要改 recipe。
- （001，保留）同步解码之后不再调 `WaitForAsynchronousFrames`：每帧少一次到辅助进程的同步往返，输出不变；能量效果 ≤ 3 %，未单独测出。
- （002，未并入）**解码输出阶段可以顺带缩小**，CPU 工作量 −71 %、整机 −30 %（Q：3.4 J 对 5.0 J）。画质是障碍，见第 3 节。
  注意：003 之后全尺寸路线已经没有那一遍传输，而缩小路线必须有一遍——两者的差距比 002 测到的小（Q 3.4 J 对 003 的 4.1 J），H（4.0 J）已经不占优。
  补丁 `diag/002-vt_downscale-on-001.patch`，recipe `diag/002-ingest_*.sh`。
- （002）**硬件缩放的偏移可以用整像素的源矩形拿掉**：格式描述上的 clean aperture + `kVTScalingMode_CropSourceToCleanAperture`。
  矩形只能放在整像素上（小数位置被截断、小数尺寸不可用、超出画面的矩形被整个忽略）。4:1 的偏移约 1.05 像素 → 内移 1 像素即可；2:1 的 0.35 像素补不了。
- （002）**两次 2:1 的级联 = area**：第一次从第 1 列 / 行起，两次的偏移相消（−0.65 + 0.70），代理 vmaf 98.87 / p5 94.97，与起点无差别（HH）。

## 3. 已确认无效或有害的做法
- **多一遍硬件传输会话是固定价**：每帧约 8–14 mJ，与画面大小关系不大（002 的 HH：只比 Q 多一遍 1080p → 540p 的 `scale_vt`，贵 1.7 J / 125 帧，
  把缩小省下的全吃掉；R0 nc#005 的 4.0 → 3.4 J / 75 帧是同一件事）。**不要用“再加一遍硬件处理”去换 CPU 工作。**
- 硬件缩放器的 4:1 核不是 4×4 平均：对齐以后代理 vmaf_p5 仍比起点低 4.2（Q，违规）。4:1 不能一步做。
- 001 去掉的那次每帧往返在辅助进程里只值约 1 % 的指令数：往返次数不是辅助进程开销的主体。
- R0 已确立而不必重测的见 `nova/lineages/nc/notebook.md` 第 3 节（省电提示、`hwmap`、未对齐的硬件缩放）。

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

### 4.3 硬解会话与缩放器（D1 = t0-0143-vt，D2 = t0-0145-vt）【已测】
- `kVTDecompressionPropertyKey_PixelBufferPoolIsShared = false`（全尺寸、FFmpeg 的原样请求下）：会话不把解码器自己的缓冲交出来，每帧一遍传输（MSR，scaler 中断每帧 2 次）。
  `SupportedPixelFormatsOrderedByPerformance`、`ReducedResolutionDecode`、`ThreadCount` 等可选属性这个解码器都不支持（−12900）。
- 不补偿时硬件缩放对 swscale area 的亮度 PSNR：2:1 为 40.4 dB，4:1 为 35.6 dB；4:1 内移 1 像素后 41.9 dB（micro 输入前 4 帧）。
- 帧尺寸变小后 fftools 一侧不用改：`videotoolbox_buffer_create()` 会按实际缓冲重建帧上下文，只需在 `videotoolbox_postproc_frame()` 里把帧的宽高改成实际值。

### 4.4 评估器 / 构建
- 每个谱系的第一次构建是全量的（63 s）；之后改一个文件 2–4 s。`t0` 不受安静闸门限制，可以放心用来跑诊断 recipe（让 recipe 自己打印 PSNR / 日志）。
- nc_ingest 单次 t1 的 ± 在安静时约 8–11 %（0.4 W × 用时 + 2 %），两次测量要差约 0.8–0.9 J（约 18 %）才算 resolved。
  小于这个量的效果只能靠探针里的分块能量和**指令数**（`tools/probecmp.py`；CPU 秒会随别的进程把 P 簇频率拉高而变）佐证。
- 同一迭代的对照和变体要一起提交、同批测量；机器不安静时的行（noisy）不进缓存，要用 `--fresh` 重交。

## 5. 未解决的问题和下一步候选假设
1. **003 之后 nc_ingest 每次循环 3.97 J 的去向**（probe-0182-vt）：内存侧 1.42 J、S 簇 0.94 J（仍几乎全是两个辅助进程和簇的固定开销）、P 簇 0.59 J、
   不在通道里的 0.61 J、fabric 0.33 J、媒体引擎 0.09 J。辅助进程每次循环的指令数：解码 0.67 G（其中进程启动 / 建会话约 0.31 G）、编码 0.68 G（其中约 0.44 G 是启动和两次建会话）。
   **辅助进程的固定部分（每个 ffmpeg 进程一对新进程 + 会话建立）现在占它们的一半以上**，且都在 S 簇 3–4 GHz 上。
2. **编码一侧**（D4 = t0-0189-vt）：`h264_videotoolbox` 吃软件 nv12 帧时池是共享的；吃 **yuv420p** 帧时不共享（调用方的池是三平面 `y420`），每帧要在编码辅助进程里再转一次。
   本实验室的 recipe 都喂 nv12。修法（未做）：`videotoolboxenc.c` 在收到 yuv420p 时仍按 nv12 建池，把色度交织并进它本来就要做的那次上传拷贝。需要一个喂 yuv420p 的任务才能测。
3. **异步提交 + async-safe**（草稿 `diag/003-draft-async-on-002.patch`，建在 002 的树上，未评估，需要改到当前树）：解码仍是节拍
   （003 之后每帧约 3.3 ms，与拷回串行）；让下一帧的硬解与上一帧的出帧 / 拷回重叠，预计墙钟再 −25–35 %，能量效果未知。
4. `h264_videotoolbox` 为取参数集多建的临时编码会话（R0 nc 的建议 3）：属于第 1 条里编码辅助进程的固定部分，预计 1–3 %。
5. `scale_vt` 之类独立传输会话每帧约 14 mJ（002 HH），比解码会话内部那一遍（约 6 mJ，003）贵：`nc_social` 若想走零拷贝硬件缩放，要先弄清这笔钱花在哪（`scale` 谱系的范围）。
6. H 的偏移若能在 CPU 那一步补掉（swscale 没有亮度相位参数）就能带着画质余量用；但见第 2 节的注意：003 之后它已不占优。
