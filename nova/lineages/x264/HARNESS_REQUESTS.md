# 对 harness 的意见（x264，R1 / h1）

按"花了我多少"排序。每条写：发生了什么、证据、希望怎样。

1. **机器不安静时仍然测量，测完标 `(noisy)`，这一行就不能用。**
   001 的三个 web 变体（t1-0140、0141、0142）都在"空闲 5.8–7.0 W、别的进程占 2.3–2.7 个核"的时候测的，
   评估器各重测一次后仍然不安静，三行全是 `(noisy)`。每次重测都是一次白白的发热。
   希望：连续几个空闲窗口不安静时，把这个测量退回队列、等机器安静再测（或者让提交方选 `--when-quiet`），
   而不是测两遍再打标记。

2. **评估器的表里没有进程自己的 CPU 能量（`tree_cpu_j`）。**
   在 `(noisy)` 的行和 background 工作点（±% 25–40）上，能比较变体的只有 cpu_s、wall 和 `tree_cpu_j`。
   我每次都要用 `nova/lineages/enc/tools/tab.py` 从 `result.json` 里取。希望 `show` 的第二张表加上这一列，
   或者把 `tab.py` 收进 `LAB/bin`。

3. **`--only <task>` 的 t0 仍然跑六个配方，所以"从干净的源码树提交一个只改配方的变体"要手工 stash。**
   001 的源码改动还在工作区时，我要给 002 提交只改 master 配方的三个变体：不 stash 的话它们会带着 001 的源码
   （构建键变了，结果不能直接和参照的构建比）；stash 源码而不 stash web 配方的话 t0 会因为 web 配方用了新选项而失败。
   希望：`run --from <commit>`（从某个提交取快照）或者 `--only` 时 t0 也只检查被点名的配方。

4. **`nv-eval run … --detach | head -1` 会让评估器以 EPIPE 崩溃并打印 Node 的调用栈**（提交本身成功了：
   t1-0146、0147、0148）。希望对 stdout 的 EPIPE 静默退出。

5. **x264 的构建参数值得由 harness 试一次**（我改不了 `LAB/data/deps`）。`build-x264.log`：`-O3 -ffast-math
   -fno-tree-vectorize`，没有 `-mcpu`、没有 LTO，`interlaced: yes`、`bit depth: all`、`chroma format: all`。
   master 和 web 的 CPU 时间 87–95 % 在 x264 里，其中 trellis、CABAC 的 RD 计数、`me_search_ref`、`refine_subpel`、
   `mb_analyse_intra` 的自身时间是 C（probe-0127、0128：合计约占 web 的 30 %、master 的 34 %）。`--disable-interlaced`、`--chroma-format=420`、
   `--enable-lto`、`--extra-cflags=-mcpu=native` 各自能省多少没有测过。前两项在源码里的作用是把
   `MB_INTERLACED`、`CHROMA_FORMAT` 从运行时读的字段变成编译期常数（`common/common.h:71-84`）。
   这是请求，不是结论。
