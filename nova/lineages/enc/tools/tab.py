#!/usr/bin/env python3
"""tab.py <run_id> [...]: one line per task of each run, from LAB/data/runs/<run_id>/result.json.

Prints what the evaluator's table shows plus the low-noise secondary quantities that the table
leaves out (process CPU energy, cluster occupancy and frequency, idle power before and after).
Reads files only; runs nothing.
"""
import json, sys
LAB = "/path/to/ffmpeg-nova-lab"
base = json.load(open(LAB + "/harness/baseline.json"))
for rid in sys.argv[1:]:
    tier = rid.split("-")[0]
    try:
        d = json.load(open(f"{LAB}/data/runs/{rid}/result.json"))
    except FileNotFoundError:
        print(rid, "no result yet"); continue
    for t in d.get("tasks", []):
        if "above_j" not in t:
            print(rid, t["id"], "PROBLEM", t.get("problems")); continue
        b = base[tier][t["id"]]
        rep = t["reps"][0]
        cl = t.get("clusters") or {}
        cs = " ".join(f"{k.split('-')[0]}:{v['busy_cores']:.2f}@{v['mhz']}" for k, v in sorted(cl.items()))
        o = list(t["outputs"].values())[0]
        bo = list(b["outputs"].values())[0]
        q = ""
        if o.get("vmaf_mean") is not None:
            q = (f"size {o['size']} ({o['size']/bo['size']:.3f}x) vmaf {o['vmaf_mean']:.2f} ({o['vmaf_mean']-bo['vmaf_mean']:+.2f}) "
                 f"p5 {o['vmaf_p5']:.2f} ({o['vmaf_p5']-bo['vmaf_p5']:+.2f}) psnr_y {o['psnr_y']:.2f} ({o['psnr_y']-bo['psnr_y']:+.2f}) "
                 f"cb {o['psnr_cb']-bo['psnr_cb']:+.2f} cr {o['psnr_cr']-bo['psnr_cr']:+.2f}")
        idles = "/".join(f"{r['idle_before_w']:.2f}>{r['idle_after_w']:.2f}" for r in t["reps"])
        aj = "/".join(f"{r['above_j']:.1f}" for r in t["reps"])
        print(f"{rid} {t['id']:6s} above {t['above_j']:6.1f}J rel {t['above_j']/b['above_j']:.3f} [{aj}] {t['above_w']:5.1f}W peak {t['sys_peak_w']:5.1f} "
              f"wall {t['wall_s']:6.2f} ({t['wall_s']/b['wall_s']:.2f}x) cpu_s {t['cpu_s']:6.1f} tree {t.get('tree_cpu_j',0):6.1f}J soc {t.get('soc_cpu_j') or 0:6.1f} "
              f"hw_s {t.get('hw_codec_s',0):.2f} idle {idles} noisy {t.get('contaminated')} | {cs} | {q} {t.get('problems') or ''}")
