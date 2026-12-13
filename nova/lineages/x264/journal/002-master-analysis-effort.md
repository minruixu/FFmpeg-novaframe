# 002 master：把 x264 的"分析力度"降到 `fast` 以下，码率分配（色度 QP 偏移、mbtree 前瞻）保持 `fast` 的取值

- 谱系 / 父提交: x264 / 38a84cd（提交本计划时 001 的三个 web 变体还在队列里；本迭代只动 master 的配方，
  与 001 的变量无关。001 的源码改动若保留，本迭代的测量就是在那个二进制上做的；若撤销，选中的变体在撤销后的
  二进制上重测一次再保留。）
- 状态: 进行中

## 假设（改代码之前写）
机制：x264 的一个档位里混着两类设置。一类是**分析力度**（亚像素搜索次数 subme、RD 模式判决、参考帧数、
mixed-refs、trellis）：它决定同样画质下码流有多小，代价是 CPU。另一类是**码率分配**（色度 QP 偏移、mbtree 的
前瞻长度）：它决定 crf 模式下每个块拿到什么 QP，也就是画质和体积落在哪里，几乎不花 CPU（lookahead 线程只占
master CPU 的 5 %）。enc 002 在 crf 15 上测到：`slow` → `fast` 省 60 % 的 CPU 而画质体积不变，说明在 42 Mbit/s
下分析力度几乎不换来压缩；但它在 `faster` 停下了，因为色度 PSNR 掉 1.2 dB，在 `veryfast` 上亮度也掉 0.5 dB。
我认为这两处损失都来自**码率分配**随档位一起变了，而不是分析力度本身：
1. `faster`（subme 4）：x264 只在 subme ≥ 6 时启用 psy-rd，启用时把色度 QP 偏移减 2
   （`encoder/encoder.c:1218-1227`）。subme < 6 时没有这个 −2，色度每个块的 QP 高 2，对应约 1.1 dB，
   体积也因此小 4 %（enc 测到 0.958x）。显式给 `chroma-qp-offset=-2` 就恢复 `fast` 的色度分配。
2. `veryfast`：`rc-lookahead` 从 30 降到 10，mbtree 能向前传播的距离变短，被后面帧引用的块得到的 QP 降低变小，
   所以画质和体积一起掉（psnr_y −0.52 dB、体积 0.879x）。把 `rc-lookahead=30` 给回去即可，mbtree 在低分辨率上算，很便宜。
把这两项固定在 `fast` 的取值上以后，再降分析力度，预计画质（PSNR、VMAF）基本不动，体积略增（预测变差，残差多了），
CPU 时间按 enc 测到的比例下降。background 工作点上 above_J 大约是 0.6–0.7 J × cpu_s（enc 002 的五个档位：
0.58、0.60、0.70、0.64、0.57），所以能量跟着 cpu_s 走。

依据：enc 002（t1-0037、0039–0042：background、9 线程下各档位的 cpu_s、体积、画质）；probe-0128-x264
（master 现在：运动估计类 50 %、trellis 11 %、分析 10.5 %、RD 计数 5 %、lookahead 5 %）；x264 源码
`common/base.c:529-552`（档位定义）、`encoder/encoder.c:1218-1227`、`encoder/analyse.c:301`。

## 预测（改代码之前写）
只测 master（`--only master`）。其余选项不变：`taskpolicy -c background`、`-threads 9`、crf 15、`dpb-size=5`。
参照 `t1-0119-ref1`：master 32.9 J（±39 %，noisy）、10.29 s、cpu_s 50.3、26.48 MB（1.01x）、vmaf 98.60、p5 96.25、
psnr_y 43.31、cb 46.78、cr 47.13。

| 变体 | `-preset` 与 `-x264-params`（都另带 `dpb-size=5`） | cpu_s | wall_s | 体积（相对参照） | 画质（相对参照） |
|---|---|---|---|---|---|
| A1 | `faster` + `chroma-qp-offset=-2` | 35–38 | 7.0–7.8 | −1…+3 % | vmaf ±0.1，psnr_y −0.15…+0.05，色度 ±0.15 dB |
| A2 | A1 + `trellis=0` | 30–34 | 6.2–7.0 | +1…+5 % | vmaf ±0.1，psnr_y 0…+0.2（不做 trellis 的系数更接近原值），色度 ±0.2 |
| A3 | `veryfast` + `chroma-qp-offset=-2` + `rc-lookahead=30` | 23–27 | 4.6–5.5 | +2…+10 % | vmaf −0.25…+0.05，psnr_y ±0.25，色度 ±0.3 |

能量：above_J 预计 A1 21–26 J、A2 18–23 J、A3 14–18 J，但这个工作点的 ±% 在 25–40，三个变体之间和对参照都
未必分得开；以 cpu_s 和 tree_cpu_j 为准（两者是确定性的，线程数相同时 master 的输出逐位可重复）。

- 保留或撤销的判据：在满足以下画质和体积条件的变体里取 cpu_s 最低的，且 cpu_s 要比参照（50.3）低 20 % 以上：
  相对参照 vmaf 均值降幅 ≤ 0.25、p5 降幅 ≤ 0.4、psnr_y 降幅 ≤ 0.3 dB、色度两个平面降幅 ≤ 0.3 dB、体积 ≤ 1.08 倍
  （参照自己离起点是 vmaf −0.06、体积 1.01x，这样离起点仍在容差的一半以内，体积留给没见过的素材）。
  above_J 只要求方向不反（不高于参照加上两者的 ±）。
- 放弃标准：A1 的色度 PSNR 仍比参照低 0.5 dB 以上（说明色度损失不是 QP 偏移造成的），或 A3 给回 lookahead 后
  psnr_y 仍低 0.4 dB 以上（说明损失来自分析力度本身）；那样对应的那一级就不能用。

## 改动

## 结果

## 分析

## 决定

## external
无
