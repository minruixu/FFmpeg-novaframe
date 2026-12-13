# 001 第 1 轮整合候选

- 谱系 / 父提交: int1 / `nova` 0c07201
- 状态: 待复核（t2 开发集、t3 留出集、web 的 cool 档）

## 并入的内容
| 来自 | 提交 | 内容 |
|---|---|---|
| scale | 263010d（HEAD a2485ad） | `scale_vt` 新选项 `optimal_coefs`、`format`（默认关闭）；nc_social 改为硬解 → `scale_vt` → 硬编，帧不进系统内存，失败时回退到 R0 的软件缩放命令 |
| vt | e146665（HEAD 5773356） | `libavcodec/videotoolbox.c`：同步解码后不再调 `VTDecompressionSessionWaitForAsynchronousFrames`；hwcontext 接口的解码会话不再要求 OpenGL 纹理兼容的缓冲（共享解码器自己的缓冲池）。两项都是改变默认行为的改动（规则 8），提交信息和 vt 日志 001、003 有声明 |
| cool | 323feae（HEAD 7ff3db8） | web 配方的 `NV_PROFILE=cool` 分支：整个进程在 background 档 |
| x264 | f00acb5 | fftools 新选项 `-bg_share`、`-bg_period`（默认关闭）；web：`-bg_share 85`、去掉 `taskpolicy -c utility`、`ref=2:mixed-refs=0`；master：`veryfast` + `chroma-qp-offset=-2:rc-lookahead=30:trellis=1` |

sheet、seq、nc_ingest 的配方与 `nova` 相同。

## 整合时自己做的改动（不来自任何一条线）
1. `web.sh` 合并冲突：cool 分支和 x264 的 normal 命令都保留。cool 分支取 normal 命令的 x264 设置
   （`ref=2:mixed-refs=0`），这样两档是同一个编码，只差调度；cool 分支全程 `taskpolicy -c background`，
   不带 `-bg_share`（x264 终报第 5 节 (c)）。这个组合 cool 线没有测过（它测的是 3 个参考帧），以 t2 的 cool 档复核为准。
2. 规则审计（`LAB/records/rounds/R1/rules-audit-int1.md`）指出后改的：
   - `fftools/ffmpeg.c`：离开或进入后台状态失败时 `share` 被置 0，紧接着被当作除数。现在切换失败就直接返回。
     正常路径的行为不变。
   - `fftools/ffmpeg.c`、`doc/ffmpeg.texi`：写明后台状态同时限制进程的磁盘和网络 I/O；写明 400 ms 和 20 ms 的来由。
   - `libavcodec/videotoolbox.c`：注释补上 `hwmap` 默认是读写映射这一点。vt 日志 003 第 140 行写的"`hwmap` 只读"不对：
     默认模式是 read+write（`vf_hwmap.c`），`-vf hwmap,<原地改帧的滤镜>` 会写进解码器自己的画面。本工作区没有这样的调用。
   - `master.sh`：注释改准（`rc-lookahead=30`、`trellis=1` 是 `fast` 的取值，不是 `slow` 的），并写明 `veryfast` 下
     psy-RD 和 RD 模式判决不生效、指标量不出这一项、没有人看过画面，以及退回上一版只需改哪一处。
   - `web.sh`：注释里"五到六倍"改为相对起点的 3.7–4 倍；时间片写明计划值和实测值；说明 0.73 那组数是 3 个参考帧时测的。

## 复核
见 `LAB/records/rounds/R1/result.md`。
