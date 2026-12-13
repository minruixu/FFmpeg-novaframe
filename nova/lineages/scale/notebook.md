# scale 谱系笔记

范围（R1）：任务 `nc_social`（normal 档）的 recipe，以及它用到的像素转换和缩放代码：libswscale、`scale` / `scale_vt` 滤镜、硬件帧的下载和上传。
别的任务的 recipe 不归本谱系；改这些路径的源码会波及 `nc_ingest`、`master`、`web`，保留之前要跑完整 t1。预算 5 个迭代，用了 2 个（001 撤销，002 保留）。
只改 nc_social 时：总分的变化 = 0.15 × rel(nc_social) 的变化。nc_social 一次只有 3–4 J，`±` 8–10 %：单次 t1 分不开 15 % 以内的差别，要用同一时段的两次 t2 比。
工具：`tools/rundetail.py <run_id>[:task]`（空闲功率、簇活动、各硬件块忙碌时间、全部输出指标和 sha256；取自 R0 的 nc 谱系）。

## 1. 当前最优
- 提交：`scale #002 keep`（本文件所在提交）。源码：`scale_vt` 新增两个默认关闭的选项 `optimal_coefs`、`format`。
  recipe：硬解 → `scale_vt=1920:1080:optimal_coefs=1:format=nv12` → 硬编，帧不进系统内存，后台 QoS；命令失败时回退到 R0 的软件缩放命令。
- 成绩（起点设计 = 1）：

  | | run | nc_social | 对照 |
  |---|---|---|---|
  | t2（`--only nc_social`） | t2-0178-scale | 3.2 J，rel 0.304，±10 %（PARTIAL SCORE 0.3038 ± 0.0291） | 未改动的 recipe t2-0153-scale：4.3 J，rel 0.412，±8 %；ratio 0.738，resolved |
  | t1（完整） | t1-0179-scale | 3.4 J，rel 0.330，±9 %；SCORE 0.2742 ± 0.0098 | 参考 t1-0119-ref1：3.9 J，rel 0.372；SCORE 0.2857 ± 0.0230；tied |

  画质 vmaf 99.93 / p5 100.00 / psnr_y 44.35（t2），体积 ×1.04，用时 ×1.34。折合总分约 −0.016（t2，其余任务不变）。没有做完整 t2。
- 需要人工裁定：`optimal_coefs` 靠的是 Apple 未公开的会话属性 `UseOptimalMSRCoefficients`（002 的规则审计）。

## 2. 已确认有效的机制
1. **硬件缩放器换系数表**（002）：属性 `UseOptimalMSRCoefficients = true` 让 `VTPixelTransferSession` 的硬件缩放从“左上角对齐 + 粗核”变成“中心对齐 + 接近 lanczos”。
   同一个硬件块、同样的忙碌时间和进程 CPU（V1 对 V2：MSR0 0.170 s / 次，cpu_s 0.187 / 0.184），画面与任务参考的差距不大于 swscale 双三次
   （编码后 psnr_y 44.35–44.39 对 44.16；色度低 0.2–0.45 dB）。R0 记下的“取样位置偏”是默认系数表的性质，不是硬件的性质。
2. **画面对了以后的零拷贝**（002）：去掉每帧 12.4 MB 的拷回、16 线程的 swscale、3.1 MB 的上传。进程树 CPU 能量 0.59 → 0.08 J / 次，
   整机 4.3 → 3.2 J（t2）。整机省下的是进程自己少掉的两倍：P 簇、内存流量、用时缩短后 Super 簇少开的时间一起降（probe-0123 对 probe-0162：
   整机 100.2 → 67.6 J / 20 次；P 簇 13.8 → 约 2；Super 簇 32.7 → 24.5；内存侧 29.2 → 23.7）。

## 3. 已确认无效或有害的做法
- **用小数的源窗口偏移修正取样位置**（001，撤销）：clean aperture 的小数偏移、`SourceCropRectangle` 的小数原点、目标窗口的小数偏移都被取整
  （0.75 → 0，−0.5 → −1）；窗口伸出画面时整数平移也被忽略。`DownsamplingMode=Average` 不改变画面。
- **不经过硬件缩放器的传输引擎**（002 的 V3、V4，测量带 noisy 标记，只看方向和硬件块）：关掉硬件传输 → GPU 做（GPU 每次忙 0.216 s，`+gpu_J` 0.5，4.6 J）；
  再关掉 GPU → 系统自带的 CPU 缩放，单线程，用时 0.69 s（5.2 J）。画面都对（psnr_y 44.26 / 44.27），但都比硬件缩放器贵。
- 单次 t1 用来判断这个任务的 5–15 % 的差别：不行（002：t1 ratio 0.888 是 tied，同一候选 t2 ratio 0.738 是 resolved）。

## 4. 对 FFmpeg / 负载行为的事实性观察
硬件缩放器（t0-0129、t0-0131、t0-0159-scale；micro 素材 5 帧，亮度 PSNR，对 swscale 双三次）：
- 默认系数：2:1 41.0 dB，3:1 38.0，4:1 35.9，1.5:1 46.4。取样位置偏 0.5 × (倍数−1) 个源像素（平移 0 与平移 1 px 对称：41.88 / 41.71）。
- “最优”系数：2:1 53.9 dB（对 lanczos 56.6、spline 55.1、area 50.5、bilinear 46.2），3:1 49.0，4:1 46.5（对 area 46.6），1.5:1 61.4；1:1 亮度逐位不变；整数裁剪照常。
- 色度：任何一次 `scale_vt`（包括 1:1）都把色度重新取样，与 swscale 差 54–56 dB。原因未确认（猜测：目标缓冲没有色度取样位置标记）。
- 10 bit 源（p010）：`format=nv12` 时同一遍传输转成 8 bit，与“拷回 p010 + swscale → 8 bit”差 y 50.1 / u 50.9 / v 55.1 dB；
  不写 `format` 时编码器也接受 p010 硬件帧并输出 High / yuv420p（转换发生在编码服务里，画面没量过）。
- `VTSessionSetProperty` 对不认识的属性名返回 −12900；`VTSessionCopySupportedPropertyDictionary` 没有列出 `UseOptimalMSRCoefficients`，但设置它返回 0。
  会话报告的可写属性里有两个不在公开头文件里的：`SourceCropRectangle`、`DestinationRectangle`（整数时与 clean aperture 等效）。
- `h264_videotoolbox` 对相同的输入帧给出逐字节相同的码流（带 recipe 的 `filter_units=remove_types=6` 时；不去掉 SEI 时两次输出 `cmp` 不同，原因未查）。
- `videotoolboxenc.c` 在零拷贝时持有帧缓冲的引用直到该帧编完（`node->frame_buf`），帧池不会提前复用缓冲。

候选（零拷贝）的能量去向（probe-0162-scale，20 次循环，整机多出 67.6 J；探针的焦耳不是成绩，只看比例）：
- Super 簇 36 %（24.5 J）：ffmpeg 不在上面。两个不在进程树里的 XPC 服务（`VTDecoderXPCService` 1.75 CPU 秒 / 4.2 J，`VTEncoderXPCService` 1.26 / 4.1 J，
  优先级 31，QoS 钳制管不到）加上簇被一直叫醒的开销；簇 78 % 的时间开着，平均 3.3 GHz。两个服务的主线程（每次运行各约 20 ms，合计 3.2 J）推断是每次启动的固定成本（没有单独验证）。
- 内存侧 35 %（23.7 J）；媒体引擎 8 %（MSR0 3.49 J——比起点 recipe 的 1.24 J 多出来的是缩放那一遍；AVE0 1.95 J）；fabric 7 %；不在任何通道里 11 %。
- ffmpeg 自己 2 %（1.54 J）：滤镜线程里的同步传输调用每帧约 1 ms CPU，主线程每次运行约 60 ms。
- 含义：本谱系范围内（缩放、拷贝、recipe）已经没有大于测量分辨率的东西。剩下的属于 VideoToolbox 会话怎么被驱动（`vt` 谱系）。

## 5. 未解决的问题和下一步候选假设
1. **把缩放并进解码输出那一遍**（不在本谱系范围，交给 `vt` / 编排者）：现在每帧过两遍硬件缩放器（解码输出 4K → 4K，`scale_vt` 4K → 1080p）。R0 的“半尺寸解码”
   （nc 005，t2 2.7 J）只走一遍，没并入是因为画面偏移。解码会话接受 `kVTDecompressionPropertyKey_PixelTransferProperties`（公开的键）；
   若把 `UseOptimalMSRCoefficients` 放进那个字典同样生效，那条路线就有了正确的画面。先用 `diag/001-diag-phase-2.sh` 的办法量画面，再量能量。未测。
2. **nc_ingest 的代理**（`vt` 的 recipe）：4:1 时“最优”系数对 area 是 46.6 dB（默认 35.9）。R0 的 I1 / I2（硬件 2:1 + swscale area 2:1）因为偏移只剩不到 1 分的 vmaf 余量；
   换成最优系数的 2:1（对 lanczos 56.6 dB）后应当有余量。未测。
3. 色度重新取样：给目标缓冲写上与源相同的色度位置标记（`av_vt_pixbuf_set_attachments`）后 1:1 的色度是否逐位不变。只关乎画面（现在低 0.2–0.45 dB），不关乎能量。
4. `kVTPixelTransferPropertyKey_RealTime = false`（公开属性）：未测；MSR0 只占 5 %，预计分辨不出来。
5. 留出集上没有量过这套系数的画质；参考画面换成别的素材后 psnr 的余量应当重看一次（t3 是编排者的事）。
