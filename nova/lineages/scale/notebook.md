# scale 谱系笔记

范围（R1）：任务 `nc_social`（normal 档）的 recipe，以及它用到的像素转换和缩放代码：libswscale、`scale` / `scale_vt` 滤镜、硬件帧的下载和上传。
别的任务的 recipe 不归本谱系；改这些路径的源码会波及 `nc_ingest`、`master`、`web`，保留之前要跑完整 t1。预算 5 个迭代，已用 1 个。
只改 nc_social 时：总分的变化 = 0.15 × rel(nc_social) 的变化。nc_social 一次只有 3–4 J，`±` 约 9 %：两次 t1 要差 0.6 J 以上才分得开，小于这个数要靠 t2。

## 1. 当前最优
- 还是起点（`nova` 9c54888 的 recipe 和源码）。本轮参考 t1-0119-ref1：总分 0.2857 ± 0.0230；nc_social 3.9 J，rel 0.372，±9 %，
  above_W 6.0，wall 0.65 s（×1.45），cpu_s 1.3，画质 vmaf 99.88 / p5 100.00 / psnr_y 44.16。t2（R0，t2-0106-int0）：4.0 J，rel 0.381。

## 2. 已确认有效的机制
- （本谱系还没有经 t1 确认的。）

## 3. 已确认无效或有害的做法
- **用小数的源窗口偏移修正硬件缩放器的取样位置**（001，撤销）：clean aperture 的小数偏移、`SourceCropRectangle` 的小数原点、
  目标窗口的小数偏移都被取整（0.75 → 0，−0.5 → −1）；窗口伸出画面时整数平移也被忽略。`DownsamplingMode=Average` 也不改变画面。

## 4. 对 FFmpeg / 负载行为的事实性观察
硬件缩放器（`scale_vt` = `VTPixelTransferSession`，t0-0129-scale、t0-0131-scale；micro 素材 5 帧，亮度 PSNR，对 swscale 双三次）：
- 默认系数：左上角对齐（偏 0.5 × (倍数−1) 个源像素），核也粗：2:1 41.0 dB，3:1 38.0，4:1 35.9，1.5:1 46.4。
- 属性 `UseOptimalMSRCoefficients = true`（公开头文件里没有；`VideoToolbox.tbd` 有导出符号；`VTSessionSetProperty` 返回 0，对不认识的名字返回 −12900）：
  2:1 53.9 dB（对 lanczos 56.6、spline 55.1、area 50.5、bilinear 46.2），3:1 49.0，4:1 46.5，1.5:1 61.4；1:1 亮度逐位不变；整数裁剪照常。
- `EnableHardwareAcceleratedTransfer = false`：57.1 dB（不走硬件缩放器；是 GPU 还是 CPU 没有确认）；再加 `EnableGPUAcceleratedTransfer = false`：54.7 dB。
- 色度：任何一次 `scale_vt`（包括 1:1）都把色度重新取样，与 swscale 差 54–56 dB（u、v 相同量级）。原因未确认（猜测：目标缓冲没有色度取样位置标记）。
- 会话报告的可写属性里有两个不在公开头文件里的：`SourceCropRectangle`、`DestinationRectangle`（整数时与 clean aperture 等效）。
- 诊断方法：`diag/001-scale-vt-diag-knobs.patch`（按名字设置 / 读取会话属性、窗口平移和内缩）+ `diag/001-diag-phase-2.sh`（一个 recipe 扫几十种设置）。

起点 recipe（拷回 + swscale + 后台 QoS）的能量去向（probe-0123-scale，20 次循环；探针的焦耳不是成绩，只看比例）：
- 整机多出的能量里 CPU 簇占 46 %，内存侧 29 %，fabric 6 %，媒体引擎（AVE0 + MSR0）3 %，不在任何通道里 15 %。
- **CPU 簇能量的 70 % 在 Super 簇**（32.7 J 对 P0 簇 13.8 J），尽管 ffmpeg 自己被钳在 P0 簇 1.4 GHz 上（26.0 CPU 秒只记到 11.6 J）。
  Super 簇 78 % 的时间是开着的，平均 0.73 个核忙、3.35 GHz。在上面跑的是两个不在进程树里的 XPC 服务
  （`VTDecoderXPCService` 1.86 CPU 秒 / 4.3 J，`VTEncoderXPCService` 1.23 CPU 秒 / 3.9 J，优先级 31，QoS 钳制管不到它们）和读不到的内核线程；
  Super 簇其余约 24 J 是簇被这些零碎工作一直叫醒在高电压档的开销。
- ffmpeg 自己的 CPU：无名线程（swscale 的 slice 线程）18.0 CPU 秒 / 8.65 J，滤镜图线程 2.0 / 0.81，解码线程 2.5 / 0.83，编码线程 0.49 / 0.16。
  即软件缩放在钳制下每帧约 13 ms CPU，是 ffmpeg 自己 CPU 的 77 %，但只是整机多出能量的约 10 %。
- 含义：在本谱系范围内能动的是 P0 簇上的那 14 %（缩放、拷回、上传）、内存流量，以及用时（Super 簇被叫醒的时间跟着用时走）。
  Super 簇上的那一大块属于 VideoToolbox 会话怎么被驱动，是 `vt` 谱系的范围。

## 5. 未解决的问题和下一步候选假设
1. （002，进行中）`UseOptimalMSRCoefficients` 让硬件缩放的画面与参考一致 → nc_social 走零拷贝（解码表面 → `scale_vt` → 编码器）。
   R0 量过零拷贝的能量（默认系数）：t1 3.5–3.7 J，t2 3.2 J。要测：这套系数是否仍在硬件缩放器上完成、能量是否相同；与 GPU / 软件引擎相比如何。
2. `scale_vt` 的传输会话加 `kVTPixelTransferPropertyKey_RealTime = false`（公开属性，“后台操作可设为 false”）：对硬件块电压档和能量的影响未测。
3. 色度重新取样的原因：给目标缓冲写上与源相同的色度位置标记（`av_vt_pixbuf_set_attachments`）后 1:1 的色度是否逐位不变。只关乎画面，不关乎能量。
4. 给 `vt` 谱系 / 编排者的线索：R0 的“半尺寸解码”（nc 005，2.6 J）没并入是因为画面偏移；解码会话接受 `kVTDecompressionPropertyKey_PixelTransferProperties`，
   若把 `UseOptimalMSRCoefficients` 放进去同样生效，那条路线就有了正确的画面。未测，不在本谱系范围内。
