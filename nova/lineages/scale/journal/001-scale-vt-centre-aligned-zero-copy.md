# 001 `scale_vt` 的取样位置对齐 swscale（小数的源窗口偏移），nc_social 改走零拷贝

- 谱系 / 父提交: scale / 9c54888
- 状态: 进行中

## 假设（改代码之前写）
机制：
1. R0 的 nc 谱系（t0-0094-nc）量到：硬件缩放器（MSR）的亮度结果与“源向右下平移后再用 swscale 缩放”更接近，偏移量按 (倍数−1) 成比例
   （2:1 约 0.37 px，4:1 约 1.06 px，三点抛物线估计，真值可能是 0.5 / 1.5）。这是“输出网格的第一个取样点对齐源窗口左上角”的形状，
   而 swscale 和任务的参考是中心对齐。差别只是一个与内容无关的几何常数，不是滤波核的问题。
2. `libavfilter/vf_scale_vt.c:179-215` 已经把源窗口作为 clean aperture 附在源缓冲上，但四个数都是整数（`kCFNumberIntType`）。
   CoreVideo 的 clean aperture 偏移量是 CFNumber，可以是小数；本机 SDK 的 `VideoToolbox.tbd` 导出符号里有
   `HardwareSupportsFractionalDimensions`、`AllowFractionalSourceOffsets`、`ReducedPrecisionFractionalOffsets`，说明硬件路径本来就接受小数的源原点。
   如果把源窗口整体平移 k·(倍数−1) 个源像素（k 待测，左上角对齐时 k = 0.5），硬件缩放的取样点就落在 swscale 的网格上，剩下的只是滤波核的差别。
3. 取样位置对齐以后，nc_social 可以走零拷贝路线（解码表面 → `scale_vt` → 编码器），省掉每帧 12.4 MB 的拷回、16 线程的 swscale 双三次、
   3.1 MB 的上传。R0 量过这条路线（位置没修）：t1 3.5–3.7 J、t2 3.2 J，对现在的 recipe 3.8 / 4.0 J；它没被采用只是因为画面偏了四分之一个输出像素
   （vmaf_p5 余量 0.24–0.48，静止镜头上会越线）。

依据：`nova/lineages/nc/journal/005-…md` 的 t0-0094-nc 表、`001-…md` 的 A-g / B-g 对比（t1-0091-nc、t1-0057/0058-nc、t2-0089-nc、t2-0096-nc）；
`libavfilter/vf_scale_vt.c`；SDK 头文件 `VTPixelTransferProperties.h`、`CVImageBuffer.h` 和 `VideoToolbox.tbd`（只读了本机文件）。

## 预测（改代码之前写）
- 只做测量的诊断（t0，不计迭代）：2:1 时 `scale_vt` 对 swscale 双三次的同位置亮度 PSNR，在最佳偏移下从约 42.9 dB 升到 ≥ 46 dB；
  最佳偏移每个方向在 0.35–0.5 个源像素之间；整数平移 1 px 的结果与不平移对称（若真值是 0.5）。色度 PSNR 不变或略升。
  若小数偏移被取整（结果只在整数处变化），假设的第 2 步不成立。
- 只有 nc_social 会变（只有它的 recipe 用 `scale_vt`；新选项默认关闭，`scale_vt` 的默认行为不变，其他任务不经过这段代码）。
- 变体：
  - V1（修正取样位置的 `scale_vt` 零拷贝 + 后台 QoS）：above_J 比本轮参考（t1-0119-ref1 的 nc_social，R0 是 3.8 J）低 5–18 %（约 3.2–3.6 J）；
    wall 0.56–0.58 s（×1.25–1.30）；cpu_s 约 0.2。画质：psnr_y ≥ 42.5（起点 41.38，未修正的硬件缩放 40.74，精确缩放 44.16）；
    vmaf_mean ≥ 99.80；vmaf_p5 ≥ 99.5（未修正 98.98）；体积 ±4 %。
  - V2（对照：同一 recipe 不开修正，即 R0 的 B + QoS）：能量与 V1 相同（噪声内）；画质同 R0（vmaf_p5 约 98.98、psnr_y 约 40.74）。
    它的用处是给“零拷贝路线的能量”第二次独立测量。
- 保留或撤销的判据（`harness/SMOKE.md`：两次测量之差要大于两者 `±` 之和才算分辨出来，且 ≥ 4 %）：
  1. 画质门槛（t1）：V1 没有任何规则越线，vmaf_p5 ≥ 99.5，psnr_y ≥ 42.4（比起点高 1 dB 以上，离容差线 4 dB 以上）。不满足 → 撤销。
  2. 能量：V1 的 nc_social above_J 低于参考且 `show --vs` 判为 resolved、降幅 ≥ 4 % → 保留（待 t2）。t1 上是 tied → 对 V1 做 `t2 --only nc_social`，
     与当前 recipe 的 t2 比；t2 上 resolved 更低才保留，否则撤销 recipe（没有使用者的源码选项也不保留）。
  3. 因为改了源码：保留之前跑一次完整 t1，其他五个任务相对参考没有 resolved 的变差。
- 放弃标准：硬件缩放器不理会小数偏移（所有试过的偏移——源侧和目标侧——同位置 PSNR 的改善都不到 2 dB），或画质门槛不过。

## 改动
（评估之后补）
