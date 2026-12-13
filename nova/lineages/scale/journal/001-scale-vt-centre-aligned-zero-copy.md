# 001 `scale_vt` 的取样位置对齐 swscale（小数的源窗口偏移），nc_social 改走零拷贝

- 谱系 / 父提交: scale / 9c54888
- 状态: 撤销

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

## 第一次诊断的结果（t0-0129-scale，只做测量；在提交第二次诊断之前写）
构建里给 `scale_vt` 加了只用于诊断的旋钮（源窗口的小数平移 `sx/sy`、窗口内缩 `shrink`、目标窗口平移 `dx/dy`、按名字设置 / 读取会话属性），
recipe 对每种设置各缩 5 帧并与 swscale 的结果算三个平面的 PSNR（`diag/001-diag-phase-1.sh`）。micro 素材，2:1，对 swscale 双三次：

| 设置 | PSNR y / u / v（dB） |
|---|---|
| 默认（整帧窗口，无平移） | 41.05 / 55.05 / 54.95 |
| 整帧窗口平移 0.25、0.375、0.5 px；4:1 时平移 1、1.5 px | 与不平移逐位相同（41.046768；4:1 是 35.939465） |
| 内缩 2 px 的窗口（swscale 一侧裁同样的窗口）：平移 0 | 41.88 |
| 同上，平移 0.25 / 0.375 / 0.5 / 0.75（两个方向或只一个方向） | 与平移 0 逐位相同（41.881156） |
| 同上，平移 1 px | 41.71 |
| 同上，平移 −0.5 px | 33.44 |
| 目标窗口平移 ±0.25 px | 与默认逐位相同 |
| `DownsamplingMode=Average` | 与默认逐位相同 |
| 属性 `UseOptimalMSRCoefficients=true` | **53.89 / 54.85 / 54.78** |
| 属性 `EnableHardwareAcceleratedTransfer=false` | 57.14 / 58.03 / 57.47 |
| 再加 `EnableGPUAcceleratedTransfer=false` | 54.67 / 58.88 / 58.59 |

读法：
- **预测错了：clean aperture 的小数偏移不起作用。** 小数部分被向下取整（0.75 等于 0，−0.5 等于 −1）；窗口伸出画面时连整数平移也被忽略。
  目标侧的小数偏移同样无效。假设的第 2 步在 clean aperture 这条路上不成立。
- 平移 0 与平移 1 px 几乎对称（41.88 对 41.71），所以默认取样位置的真值就是 0.5 个源像素（左上角对齐），不是 R0 抛物线估出的 0.37。预测的这一半对了。
- 会话自己报告的可写属性（`VTSessionCopySupportedPropertyDictionary`）里有两个不在公开头文件里的：`SourceCropRectangle`、`DestinationRectangle`；
  `HardwareSupportsFractionalDimensions` 读出来是 true。所以“小数的源原点”还有一条没试过的路：把窗口作为 `SourceCropRectangle` 给会话。
- 没有预料到的发现：`UseOptimalMSRCoefficients`（SDK 的 `VideoToolbox.tbd` 里有这个导出符号，公开头文件里没有，会话的属性表里也没有列出）
  一打开，硬件缩放的画面与 swscale 双三次的差就从 41.05 dB 变成 53.89 dB——位置和滤波核一起对上了。这是另一个机制（换一套系数），不是本条假设的机制。
  它是否仍由硬件缩放器完成、别的倍数下是否成立，还不知道。

第二次诊断（t0，只做测量，`diag/001-diag-phase-2.sh`）问三件事：
1. `SourceCropRectangle` 的小数原点是否起作用（本条假设剩下的唯一一条路）。预测：若起作用，内缩窗口平移 0.5 px 时同位置亮度 PSNR ≥ 46 dB，
   平移 0 与平移 1 px 仍是 41.9 / 41.7；若仍被取整，本条假设按放弃标准结束。
2. `UseOptimalMSRCoefficients` 的画面是哪一种软件核（对 bicubic / bilinear / area / lanczos / spline）、4:1、3:1、1.5:1、1:1 时如何、
   是否仍然遵守 clean aperture 的裁剪。这些数字属于下一条假设（002）的依据，不在本条里做保留 / 撤销的决定。
3. 会话对一个不存在的属性名返回什么状态（审计用：能否靠返回值发现系统不认识某个属性）。

## 改动
只有诊断用的改动，没有候选：`libavfilter/vf_scale_vt.c` 加了一组只用于诊断的选项（全文 `diag/001-scale-vt-diag-knobs.patch`），
recipe 在正式命令前面加了诊断段（`diag/001-diag-phase-1.sh`、`001-diag-phase-2.sh`，输出 `001-diag-phase-{1,2}.out.txt`）。两者都没有提交进分支。

## 结果
- 只做测量的 run：`probe-0123-scale`（起点 recipe 的能量去向，见 notebook 第 4 节）；`t0-0129-scale`（第一次诊断，表在上面）；
  `t0-0131-scale`（第二次诊断）。本条没有做 t1：按放弃标准，在测能量之前就结束了。对比基准：t1-0119-ref1（nc_social 3.9 J，rel 0.372，±9 %）。
- 第二次诊断（micro 素材，5 帧；亮度 / 色度 PSNR，dB）：

  | 设置 | 对 swscale | y / u / v |
  |---|---|---|
  | `SourceCropRectangle`，内缩窗口，原点平移 0 / 0.25 / 0.5 | bicubic（同样的窗口） | 41.88 / 54.11 / 53.95，三者逐位相同 |
  | 同上，平移 1 px | 同上 | 41.71 |
  | `SourceCropRectangle` 整帧，原点 0.5（缩放模式 Normal 或 CropSourceToCleanAperture） | bicubic | 41.05，与默认逐位相同 |
  | `UseOptimalMSRCoefficients`，2:1 | bicubic / bilinear / area / lanczos / spline | 53.89 / 46.23 / 50.53 / **56.63** / 55.12（色度 54.4–54.9） |
  | 同上，4:1（默认系数是 35.94） | bicubic / area | 46.53 / 46.63 |
  | 同上，3:1（默认 38.00） | bicubic | 49.05 |
  | 同上，1.5:1（默认 46.41） | bicubic | 61.38 |
  | 1:1，默认或“最优”系数 | 不缩放 | y 无穷大（逐位相同），u 56.56，v 56.49 |
  | `UseOptimalMSRCoefficients` + 内缩窗口，平移 0 / 平移 1 px（swscale 一侧 `crop exact=1`） | bicubic | y 54.77 / 54.76（裁剪照常生效） |
  | 不存在的属性名 | – | `VTSessionSetProperty` 返回 −12900（kVTPropertyNotSupportedErr） |

## 分析
- **本条假设的机制不成立。** 硬件缩放器的源窗口原点只取整数：clean aperture 的小数偏移、`SourceCropRectangle` 的小数原点、目标窗口的小数偏移都被取整
  （或在窗口伸出画面时被忽略），尽管会话报告 `HardwareSupportsFractionalDimensions = true`。按事先写的放弃标准（所有试过的偏移改善都不到 2 dB）结束。
- 预测对的一半：默认取样位置确实是左上角对齐（偏 0.5 个源像素 × (倍数−1)）：平移 0 与平移 1 px 的 PSNR 对称（41.88 / 41.71）。
- 预测之外、比假设更有用的发现：硬件缩放器有第二套系数。属性 `UseOptimalMSRCoefficients` 打开后，画面在 2:1 时与 swscale 的 lanczos 差 56.6 dB、
  与任务参考所用的双三次差 53.9 dB（默认系数是 41.0 dB）；别的倍数同样大幅改善；1:1 时亮度逐位不变；clean aperture 的整数裁剪照常生效。
  默认那套系数不只是位置偏，核也粗（3:1、4:1 时只有 36–38 dB）。
- 这个属性的身份：公开头文件 `VTPixelTransferProperties.h` 里没有；SDK 的 `VideoToolbox.tbd` 导出了 `kVTPixelTransferPropertyKey_UseOptimalMSRCoefficients`；
  会话的 `VTSessionCopySupportedPropertyDictionary` 没有列出它，但 `VTSessionSetProperty` 接受它（返回 0），而对不认识的名字返回 −12900。
  所以系统若哪天不再认识它，调用方能从返回值知道。它是否仍在硬件缩放器上完成、能量是否与默认系数相同：还没有测，是 002 的内容。
- 旁证：1:1 的“缩放”亮度逐位不变而色度只有 56.5 dB——`scale_vt` 每次都会把色度重新取样一遍（很可能是目标缓冲没有色度取样位置的标记，
  系统按另一种位置换算）。对任务的指标无关紧要（编码后的色度 PSNR 是 44–47 dB），记在 notebook 里。
- 学到的做法：一次构建里放一组按名字设置属性的旋钮、一个 recipe 里扫几十种设置（每种 5 帧），两次 t0 就回答了 R0 留下的“取样位置能不能修”。

## 决定
撤销。源码和 recipe 回到父提交的状态（诊断补丁和脚本留在 `diag/`）。假设里“小数偏移”的机制被否定；“换一套系数”的机制另开 002，带自己的预测。

## external
无（只读了本机 SDK 的头文件和 `VideoToolbox.tbd`）
