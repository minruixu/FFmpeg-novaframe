#!/usr/bin/env python3
"""One line per task of one or more of this lineage's runs, next to the starting design of the same tier.

Usage: run_summary.py <run_id> [<run_id> ...]

Columns: energy above idle and its ratio to the starting design, the SoC CPU part and the rest, mean extra power,
wall time and its ratio, CPU seconds, loops, busy cores and frequency per CPU cluster, and whether the first
output has the same size and quality numbers as the starting design ("same" is the evidence used for
"bit-identical output": byte count and metrics equal to all recorded digits).
"""
import json
import os
import sys

LAB = "/path/to/ffmpeg-nova-lab"


def main():
    base_all = json.load(open(os.path.join(LAB, "harness", "baseline.json")))
    for run in sys.argv[1:]:
        path = os.path.join(LAB, "data", "runs", run, "result.json")
        if not os.path.exists(path):
            print("== %s: no result.json yet" % run)
            continue
        res = json.load(open(path))
        req = json.load(open(os.path.join(LAB, "data", "runs", run, "request.json")))
        base = base_all.get(req["tier"], {})
        print("== %s  %s  verdict=%s  score=%s  note: %s" % (run, req["tier"], res.get("verdict"), res.get("score"), req.get("note")))
        for t in res["tasks"]:
            b = base.get(t["id"], {})
            cl = t.get("clusters") or {}
            cls = " ".join("%s %.2f@%s" % (k.split("-")[0], v.get("busy_cores") or 0, v.get("mhz") if v.get("mhz") is not None else "?")
                           for k, v in sorted(cl.items()))
            same = "-"
            outs, bouts = t.get("outputs") or {}, b.get("outputs") or {}
            if outs and bouts:
                diffs = []
                for name, o in outs.items():
                    bo = bouts.get(name, {})
                    for k, v in o.items():
                        if k in ("problems", "frames_compared"):
                            continue
                        if bo.get(k) != v:
                            diffs.append("%s.%s %s->%s" % (name.split("/")[0], k, bo.get(k), v))
                same = "same" if not diffs else "; ".join(diffs[:4]) + (" ..." if len(diffs) > 4 else "")
            flags = ""
            if t.get("contaminated"):
                flags += " NOISY"
            if t.get("problems"):
                flags += " PROBLEMS=" + "|".join(map(str, t["problems"]))
            print("  %-10s J=%7.2f x%.3f cpuJ=%6.1f restJ=%6.1f W=%5.1f peak=%5.1f wall=%7.3f x%.2f cpu_s=%6.2f loops=%2d | %s | %s%s" % (
                t["id"], t["above_j"], t["above_j"] / b["above_j"] if b.get("above_j") else float("nan"),
                t.get("soc_cpu_j") or 0, t.get("rest_j") or 0, t["above_w"], t.get("sys_peak_w") or 0,
                t["wall_s"], t["wall_s"] / b["wall_s"] if b.get("wall_s") else float("nan"),
                t["cpu_s"], t.get("loops") or 1, cls, same, flags))


if __name__ == "__main__":
    main()
