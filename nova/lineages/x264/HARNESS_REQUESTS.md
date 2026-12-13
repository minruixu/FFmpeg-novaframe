# 对 harness 的意见（x264，R1 / h1）

按"花了我多少"排序。每条写：发生了什么、证据、希望怎样。

1. **机器不安静时仍然测量，测完标 `(noisy)`，这一行就不能用。**
   001 的三个 web 变体（t1-0140、0141、0142）都在"空闲 5.8–7.0 W、别的进程占 2.3–2.7 个核"的时候测的，
   评估器各重测一次后仍然不安静，三行全是 `(noisy)`。每次重测都是一次白白的发热。
   希望：连续几个空闲窗口不安静时，把这个测量退回队列、等机器安静再测（或者让提交方选 `--when-quiet`），
   而不是测两遍再打标记。

2. **被打扰的测量没有被标出来，而且 ± 把它判成了 resolved。**
   完整 t1（t1-0171-x264）里 nc_social 读到 5.3 J ± 0.4（参照 3.9 J ± 0.3，`show --vs` 判为 resolved，变差 37 %），
   它把 web 的收益几乎全部抵掉，总分与参照并列。这一行的第一次重复被判 disturbed，第二次被接受，没有 `(noisy)`；
   但它的 P0 簇是 2287 MHz（参照 1438 MHz）、wall 更短：一个 `taskpolicy -c background` 的任务不可能自己把簇的频率
   抬高，是同一个簇上别的进程在跑。同一构建上重测（t1-0183-x264）是 3.7 J。同一次运行里 master、seq 的 `hw_s`
   是 0.90、0.43（这两个任务不用硬件编解码器，参照里是 0.02、0.00），也没有被标记。
   希望：(a) 任务自己不用硬件编解码器而 `hw_s` 明显大于零时标 `(noisy)`；(b) 套着 background 上限的任务，
   所在簇的平均频率明显高于最低频点时标 `(noisy)`；(c) 改了源码的完整 t1 里，范围之外的任务若与参照不并列，
   提示"用 `--only <task> --fresh` 复核"。为这一行我多提交了一次测量，并且差点把一个有效的改动判成"总分没变"。

3. **评估器的表里没有进程自己的 CPU 能量（`tree_cpu_j`）。**
   在 `(noisy)` 的行和 background 工作点（±% 25–40）上，能比较变体的只有 cpu_s、wall 和 `tree_cpu_j`。
   我每次都要用 `nova/lineages/enc/tools/tab.py` 从 `result.json` 里取。希望 `show` 的第二张表加上这一列，
   或者把 `tab.py` 收进 `LAB/bin`。

4. **`--only <task>` 的 t0 仍然跑六个配方，所以"从干净的源码树提交一个只改配方的变体"要手工 stash。**
   001 的源码改动还在工作区时，我要给 002 提交只改 master 配方的三个变体：不 stash 的话它们会带着 001 的源码
   （构建键变了，结果不能直接和参照的构建比）；stash 源码而不 stash web 配方的话 t0 会因为 web 配方用了新选项而失败。
   希望：`run --from <commit>`（从某个提交取快照）或者 `--only` 时 t0 也只检查被点名的配方。

5. **`nv-eval run … --detach | head -1` 会让评估器以 EPIPE 崩溃并打印 Node 的调用栈**（提交本身成功了：
   t1-0146、0147、0148）。希望对 stdout 的 EPIPE 静默退出。

6. **x264 的构建参数值得由 harness 试一次**（我改不了 `LAB/data/deps`）。`build-x264.log`：`-O3 -ffast-math
   -fno-tree-vectorize`，没有 `-mcpu`、没有 LTO，`interlaced: yes`、`bit depth: all`、`chroma format: all`。
   master 和 web 的 CPU 时间 87–95 % 在 x264 里，其中 trellis、CABAC 的 RD 计数、`me_search_ref`、`refine_subpel`、
   `mb_analyse_intra` 的自身时间是 C（probe-0127、0128：合计约占 web 的 30 %、master 的 34 %）。`--disable-interlaced`、`--chroma-format=420`、
   `--enable-lto`、`--extra-cflags=-mcpu=native` 各自能省多少没有测过。前两项在源码里的作用是把
   `MB_INTERLACED`、`CHROMA_FORMAT` 从运行时读的字段变成编译期常数（`common/common.h:71-84`）。
   这是请求，不是结论。
