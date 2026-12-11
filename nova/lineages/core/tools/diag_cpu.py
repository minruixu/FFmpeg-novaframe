#!/usr/bin/env python3
"""Summarise the per-thread CPU times printed by a build with diag/thread-cpu.patch.

Usage: diag_cpu.py <run directory>

Reads <task>.err of a run and prints, per task, the CPU seconds per pipeline component for one execution of
the recipe (the recipe is repeated inside the measurement window, so every number is divided by the number of
"DIAG rusage" lines of the ffmpeg process that carries the main work).

Lines understood:
  DIAG cpu kind=<task|frame|slice|fenc|main> name=<thread name> obj=<ptr> s=<seconds>
  DIAG pool owner=<label> obj=<ptr> threads=<n>
  DIAG rusage user=<s> sys=<s>
What is not listed is CPU of threads the patch cannot see (libx264's own threads, VideoToolbox callbacks):
"unaccounted" = rusage - sum of the listed threads.
"""
import collections
import json
import os
import re
import sys


def main():
    run = sys.argv[1]
    res = json.load(open(os.path.join(run, "result.json")))
    for task in res["tasks"]:
        tid = task["id"]
        path = os.path.join(run, tid + ".err")
        if not os.path.exists(path):
            continue
        pools = {}
        by = collections.OrderedDict()
        rus = []
        for line in open(path, errors="replace"):
            m = re.search(r"DIAG pool owner=(\S+) obj=(\S+) threads=(\S+)", line)
            if m:
                pools[m.group(2)] = m.group(1)
                continue
            m = re.search(r"DIAG rusage user=(\S+) sys=(\S+)", line)
            if m:
                rus.append((float(m.group(1)), float(m.group(2))))
                continue
            m = re.search(r"DIAG cpu kind=(\S+) name=(.*?) obj=(\S+) s=(\S+)", line)
            if not m:
                continue
            kind, name, obj, secs = m.group(1), m.group(2), m.group(3), float(m.group(4))
            if kind == "slice":
                key = "slice workers of " + pools.get(obj, "pool?")
            elif kind == "frame":
                key = "frame threads " + re.sub(r"df\d+$", "df*", name)
            elif kind == "fenc":
                key = "frame-thread encoder workers"
            else:
                key = kind + " " + name
            by[key] = by.get(key, 0.0) + secs
        loops = task.get("loops") or 1
        user = sum(u for u, _ in rus) / loops
        sys_ = sum(s for _, s in rus) / loops
        listed = sum(by.values()) / loops
        print("== %s  loops=%d  cpu_s(evaluator)=%.3f  rusage of ffmpeg processes: user=%.3f sys=%.3f  (ffmpeg runs per loop: %.1f)"
              % (tid, loops, task.get("cpu_s", float("nan")), user, sys_, len(rus) / loops))
        for key, secs in sorted(by.items(), key=lambda kv: -kv[1]):
            print("   %8.4f s  %5.1f %%  %s" % (secs / loops, 100.0 * secs / loops / max(user + sys_, 1e-9), key))
        print("   %8.4f s  %5.1f %%  unaccounted (x264 threads, VideoToolbox, process start and exit)"
              % (user + sys_ - listed, 100.0 * (user + sys_ - listed) / max(user + sys_, 1e-9)))


if __name__ == "__main__":
    main()
