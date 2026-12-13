#!/usr/bin/env python3
"""Compare probes by quantities that do not depend on the clock the threads ran at.

Usage: probecmp.py <probe run id> [<probe run id> ...]
Prints, per run and per loop of the recipe: instructions, CPU seconds and CPU energy of ffmpeg and of the two
VideoToolbox helper processes, and of the thread groups that matter for the hardware path. CPU seconds change
with the cluster frequency (a busy machine pulls the P cluster up); instruction counts do not.
"""
import json, collections, sys, os
RUNS = '/path/to/ffmpeg-nova-lab/data/runs'

def load(run):
    d = json.load(open(os.path.join(RUNS, run, 'probe', 'probe.json')))
    procs = collections.defaultdict(lambda: [0, 0.0, 0.0, 0])
    thr = collections.defaultdict(lambda: [0, 0.0, 0.0, 0])
    for p in d['processes']:
        c = p.get('comm') or '?'
        r = p.get('rusage') or {}
        a = procs[c]
        a[0] += r.get('instructions') or 0
        a[1] += r.get('cpu_s') or 0
        a[2] += r.get('energy_j') or 0
        a[3] += 1
        for t in p.get('threads') or []:
            nm = t.get('name') or '(unnamed)'
            if nm.startswith('av:'):
                nm = 'av:*:df*'
            b = thr[(c, nm)]
            b[0] += t.get('instructions') or 0
            b[1] += t.get('cpu_s') or 0
            b[2] += t.get('energy_j') or 0
            b[3] += 1
    return d, procs, thr

for run in sys.argv[1:]:
    d, procs, thr = load(run)
    loops = max(procs['ffmpeg'][3], 1)
    others = d.get('totals', {})
    print(f'== {run}: wall {d["wall_s"]:.2f} s, {loops} loops, {d["wall_s"]/loops:.3f} s per loop')
    print('   per loop:                                   instr (1e9)   CPU s     CPU J')
    for c in ['ffmpeg', 'VTDecoderXPCService', 'VTEncoderXPCService']:
        a = procs[c]
        print(f'   {c:44s} {a[0]/1e9/loops:9.3f} {a[1]/loops:9.4f} {a[2]/loops:9.4f}')
    for k in sorted(thr, key=lambda k: -thr[k][0]):
        b = thr[k]
        if b[0] / 1e9 / loops < 0.01:
            continue
        print(f'     {k[0][:18]:18s} {k[1][:25]:25s} {b[0]/1e9/loops:9.3f} {b[1]/loops:9.4f} {b[2]/loops:9.4f}')
