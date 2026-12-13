# 002 硬件缩放器换用“最优系数”，nc_social 走零拷贝（解码表面 → `scale_vt` → 编码器）

- 谱系 / 父提交: scale / 0d706c2
- 状态: 进行中

## 假设（改代码之前写）
机制：
1. 硬件缩放器（MSR）有两套系数。默认那套左上角对齐、核也粗（2:1 时对 swscale 双三次只有 41.0 dB）；属性 `UseOptimalMSRCoefficients`
   打开后是中心对齐的、接近 lanczos 的核（2:1 时对双三次 53.9 dB，对 lanczos 56.6 dB；t0-0131-scale）。编码本身相对参考的误差是 44.2 dB，
   所以 53.9 dB 的缩放差别在编码之后几乎看不出来：零拷贝路线不再有 R0 发现的那四分之一像素偏移，画质余量回到与精确缩放相同的水平。
2. 画面对了以后，零拷贝路线比现在的 recipe 少三样东西：每帧 12.4 MB 的拷回、16 线程的 swscale 双三次（钳制下每帧约 13 ms CPU）、3.1 MB 的上传。
   probe-0123-scale 显示这些是 ffmpeg 自己 CPU 的 80 % 以上、P0 簇能量（整机多出能量的 14 %）的绝大部分，还带着 4K 帧在系统内存里的一读一写；
   用时也由它们决定（0.65 s 对零拷贝的 0.57 s），而 Super 簇被两个 XPC 服务叫醒的时间跟着用时走。
3. “最优系数”只是换一张系数表，硬件缩放器每帧仍然只走一遍，所以能量应当与默认系数的零拷贝相同（R0：t1 3.5–3.7 J，t2 3.2 J）。
   另外两种不经过硬件缩放器的引擎（关掉硬件传输 → GPU 或 CPU；再关掉 GPU → CPU）画面同样对（57.1 / 54.7 dB），但要多叫醒一个 GPU 或多用 CPU，应当更贵。

依据：t0-0129-scale、t0-0131-scale（001 的两次诊断）；probe-0123-scale；`nova/lineages/nc/journal/001-…md`（A-g / B-g：t1-0091-nc、t1-0057/0058-nc、
t2-0089-nc、t2-0096-nc）；本轮参考 t1-0119-ref1（nc_social 3.9 J，rel 0.372，±9 %，wall 0.65 s，cpu_s 1.3，psnr_y 44.16，p5 100）。

## 预测（改代码之前写）
- 只有 nc_social 会变。四个变体只差一个参数——传输会话用哪套系数 / 哪个引擎；recipe 都是零拷贝 + 后台 QoS，其余参数与现在的 recipe 相同。
  变体在带诊断旋钮的构建上测（`scale_vt=…:prop_on=…` / `prop_off=…`），`--only nc_social`。
  - V1 `UseOptimalMSRCoefficients=true`：above_J 3.2–3.6（比参考低 8–18 %）；wall 0.56–0.60 s；cpu_s 约 0.2；hw_s 与 V2 相同；
    psnr_y 43.4–44.0，vmaf_mean ≥ 99.85，vmaf_p5 ≥ 99.9，体积 ±2 %。
  - V2 默认系数（对照，即 R0 的 B + QoS）：above_J 与 V1 相差不到 5 %；psnr_y 约 40.7，vmaf_p5 约 99.0。
  - V3 `EnableHardwareAcceleratedTransfer=false`：above_J 比 V1 高 5–30 %（3.5–4.4 J），若引擎是 GPU 则 `+gpu_J` 明显不为零；psnr_y 约 44.0。
  - V4 再加 `EnableGPUAcceleratedTransfer=false`（CPU 引擎）：cpu_s 0.6–1.3；above_J 3.5–3.9；psnr_y 约 43.7。
- 保留或撤销的判据（`harness/SMOKE.md`：差要大于两者 `±` 之和才算分辨出来，且 ≥ 4 %）：
  1. 画质门槛（t1）：没有规则越线，vmaf_p5 ≥ 99.5，psnr_y ≥ 42.4（比起点高 1 dB 以上）。
  2. 过了门槛的变体里取 above_J 最低的；相差小于两者 `±` 之和算打平，打平时取 cpu_s 与 gpu_J 更少的，再取 psnr_y 更高的。
  3. 选中的变体相对 t1-0119-ref1 的 nc_social 是 resolved 且低 ≥ 4 % → 保留（待 t2）。若是 tied → 对选中的变体和未改动的 recipe 各做一次
     `t2 --only nc_social`（R0 的 t2 数字出自 h0，没有 `±`），t2 上 resolved 更低才保留，否则撤销。
  4. 保留时把诊断旋钮换成一个有名字的选项（默认关闭），然后跑完整 t1：其余五个任务相对参考没有 resolved 的变差（它们不经过这段代码，预计全部 tied；
     标了 noisy 的行用 `--only <task> --fresh` 重测）。
- 放弃标准：V1 的画质门槛不过；或没有变体在 t2 上低于参考。
- 需要人工裁定的一点（不影响测量）：`UseOptimalMSRCoefficients` 不在公开头文件里。
