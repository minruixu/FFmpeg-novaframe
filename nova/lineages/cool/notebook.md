# cool 谱系笔记

范围：六个任务在 `NV_PROFILE=cool`（时间上限 6 倍）下的配方分支。normal 档的命令属于别的谱系，一字不动；
FFmpeg 源码和构建不在范围内。轮次 R1（harness h1），预算 5 个迭代。提交都用 `--profile cool`。
本轮参考：t1-0119-ref1（未改动的 `nova`，normal 档，t1 0.2857 ± 0.0230）。

## 1. 当前最优
提交：`cool #001 keep`（323feae）。只有 `web.sh` 有 cool 分支，其余五个配方两档相同。

| 任务 | t1（cool） | 来源 | t2（cool） |
|---|---|---|---|
| web | 24.7 J，rel 0.199 ±12 %，3.9 W，6.27 s（3.72 倍） | t1-0124-cool | t2-0130-cool，待出 |
| 其余五个 | 与参考相同：master 0.095、sheet 0.199、seq 0.057、nc_ingest 0.683、nc_social 0.372 | t1-0119-ref1 | R0：t2-0106-int0 |

折合六任务 t1 得分约 0.228（换算；评估器还没有打印过六任务的 cool 得分）。

## 2. 已确认有效的机制
- **web 整个进程进 background（001）。** 命令与 normal 档相同，只把 `taskpolicy -c utility` 换成 `-c background`。
  60.6 → 24.7 J（resolved），51.0 → 3.9 W，峰值温度 74 → 42 ℃，wall 1.19 → 6.27 s（起点的 3.72 倍），画质体积不变。
  normal 档不能用它只是因为 3 倍上限。

## 3. 已确认无效或有害的做法
（本谱系还没有；R0 的结论见 `nova/lineages/{enc,dec,nc,core}/notebook.md` 第 3 节，不重复测。）

## 4. 对 FFmpeg / 负载行为的事实性观察
- 参考 run 里各任务的簇占用（t1-0119-ref1）：background 下的 master 4.30 核 @ 1420 MHz、seq 1.49 核；两个硬件任务
  虽然 ffmpeg 在 background，S 簇上仍有 0.44–0.51 个核 @ 约 3 GHz（master、seq 只有 0.09–0.13）——
  不是 ffmpeg 自己的线程（XPC 服务或内核），待 probe 确认。
- 硬件任务的能量大头不在 CPU：nc_social cpu_J 1.0 / rest_J 2.9；nc_ingest 2.1 / 3.0；sheet 0.8 / 1.9。
- web 在 background 下"其余"功率约 1.7 W（10.8 J / 6.27 s），随时间走：background 里应当把 6 个核填满而不是减线程。
- h1 的 ±%：background 下的短任务因为窗口里重复多次，±% 反而小（web 6 次重复 ±12 %）；只跑一次的长任务
  （master，±39 % 且 noisy）最差。

## 5. 未解决的问题和下一步候选假设
1. web 的 t2 时间倍数（推算 4.5 倍）。
2. sheet 在 cool 档进 background（硬解的 CPU 侧每帧 2.2 ms 现在跑在 S 簇 3.5 GHz）。
3. nc_ingest / nc_social：web 之后它们占 cool 得分的六成；先看 probe-0125-cool、probe-0126-cool。
