# dec 谱系笔记

范围：任务 `sheet` 与 `seq`（配方，以及这两个任务依赖的 FFmpeg 源码 / 构建设置）。轮次 R0（试点）。

## 1. 当前最优

尚无（起点 `nova`，提交 a4ca85e）。起点 t1 中位数：`sheet` 13.7 J / 0.31 s / 44.2 W，`seq` 178.7 J / 8.97 s / 19.9 W。

## 2. 已确认有效的机制

（暂无）

## 3. 已确认无效或有害的做法

（暂无）

## 4. 对 FFmpeg / 负载行为的事实性观察

来自起点的三次 t1（t1-0003/0004/0005-start 的 `result.json`）和读源码，均未做新测量。

### sheet（权重 0.15）
- 配方：`ffprobe` 取时长 → 软解整条母版（dev-short：1080p H.264 High L5.0，yuvj420p 全范围，42 Mbit/s，125 帧；
  dev：50 Mbit/s，250 帧）→ `fps=12/D` 丢帧 → `scale=480:-2` → `tile=4x3` → mjpeg（没有 `-q:v`，按默认 200 kb/s
  码控，所以起点的 SSIM 只有 0.9117、PSNR 30.12）。起点配方没有 `nice`（seq 有 `nice -n 10`）。
- 0.31 s 里用了 1.96 CPU 秒：S 簇 3.1 核 @4.29 GHz + 两个 P 簇各约 1.15 核 @3.8–3.96 GHz，平均多耗 44 W。
  SoC CPU 9.2–9.6 J，其余（`rest`）4.2–4.4 J。计算几乎全部是 16 个帧线程的 H.264 软解（CABAC 为主）。
- 评估器的循环：每次重复前有两次 `find -delete` 和一次 `/bin/sh` 启动，这部分固定开销也记在任务头上；
  任务越便宜，这部分占比越大。
- 图片类输出的画质比较在 `gbrp` 下做（`format=gbrp` 后 ssim / psnr），所以输出 JPEG 的范围与矩阵标记会影响分数。

### seq（权重 0.10）
- dev-short：源 1080p H.264 1.78 Mbit/s yuv420p（tv）；`T_SPAN=0.92`（约 23 个源帧）、`PTS_SCALE=2.77778`、
  `NFRAMES=52`；`CROP=1920:1080:0:0`、`OW:OH=1920:1080`，即裁切和缩放在 dev 输入上都不改变尺寸
  （`scale` 仍要做 tv→pc 的范围转换，因为末尾有 `format=yuvj420p`）。dev：`T_IN=20`、`T_SPAN=1.28`、77 帧。
- 8.97 s 墙钟、9.2 CPU 秒：一个线程钉在 S 簇 @4.43 GHz（SoC CPU 约 11 W），`rest` 约 9 W
  （82 J，占比远高于其他 CPU 任务，推断是内存流量）。平均多耗约 20 W。
- 源码（`libavfilter/vf_minterpolate.c`）：
  - `me_mode=bidir` 时 `mc_mode=aobmc` 和 `vsbmc=1` **不起作用**：聚类 / 变块只在 `bilat` 分支里，
    `bidirectional_obmc` 不看 `mc_mode`。配方里的这两个参数对输出无影响。
  - 每个输出帧：`bidirectional_obmc` 把每个 16×16 块的 32×32 窗口（2 个方向 × 8040 块）逐像素写进三张
    “每像素列表”（`pixel_mvs` 128 B、`pixel_weights` 128 B、`pixel_refs` 36 B，1080p 合计约 600 MB），
    随后 `set_frame_data` 对 3 个平面各按**全亮度分辨率**遍历一次，每个像素约 16 项加权、一次整数除法。
  - 色度冗余：4:2:0 时每个色度样本被计算 4 次，只有最后一次写入（x、y 为该 2×2 组内最大者）留下来。
  - 每像素列表最多 32 项（16 次块贡献），超过的贡献被丢弃；丢弃与块的遍历顺序有关，等价改写要保持顺序。
  - `ADD_PIXELS` 里的 `mv*alpha/1024` 对整块是常数，只有裁剪（clip）随像素变化。
  - ME：EPZS，每块每方向约 15–25 次 32×32 SAD（`get_sad_ob`，纯 C），每输入帧 2×8040 次搜索。估计远小于 MC，未测。
  - 滤镜没有任何线程能力，整条链的瓶颈是它的单线程。
- 其余环节（解码 23 帧、范围转换、mjpeg `-q:v 2` 四帧线程编码 52 张）合计约 0.3 CPU 秒量级（由 CPU 秒 − 墙钟推断）。

### 两个任务共同
- `rest`（整机 − SoC CPU）不是常数：单线程满频约 9 W，多核更高；与时间成正比的那部分意味着
  “同样的计算拖长时间”并不省能，“删掉计算”才省。
- 构建：`eval-build/dec` 尚不存在，第一次改源码会触发一次完整构建（起点完整构建 62 s，6 并行）。

## 5. 未解决的问题和下一步候选假设

1. sheet 改硬解（VideoToolbox），帧留在 GPU 上、`fps` 丢帧之后再 `hwdownload`（只拷回 12 帧）。→ journal 001
2. seq：把 bidir MCI 的“每像素列表 + 三遍全分辨率”改写成按块直接累加（逐位等价），色度只算留下来的样本。
3. seq：QoS / `taskpolicy` 把单线程从 S 簇移走是否省能（`rest` 随时间增长，方向未知）。
4. seq：ME 的 32×32 SAD 换 NEON（`pixelutils`），或 MC 按行带并行（保持每像素贡献顺序即可逐位等价）。
5. sheet：`ffprobe` 的探测开销（`-analyzeduration 0`）、只解参考帧 + 目标帧（需要源码支持）。
