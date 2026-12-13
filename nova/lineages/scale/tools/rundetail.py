#!/usr/bin/env python3
# Print the per-task detail of evaluator runs that the summary table leaves out:
# idle power (display on/off), CPU split, cluster activity, per-block hardware time, all outputs.
# Usage: rundetail.py <run_id>[:task,task] ...   (reads LAB/data/runs/<run_id>/)
import json, sys, os
RUNS = '/path/to/ffmpeg-nova-lab/data/runs'
for arg in sys.argv[1:]:
    run, _, only = arg.partition(':')
    only = only.split(',') if only else None
    try:
        r = json.load(open(os.path.join(RUNS, run, 'result.json')))
    except Exception as e:
        print(run, 'no result:', e); continue
    for t in r.get('tasks', []):
        if only and t['id'] not in only: continue
        if 'above_j' not in t:
            print(run, t['id'], 'INCOMPLETE', t.get('problems')); continue
        for i, rep in enumerate(t['reps']):
            print(f"{run} {t['id']} rep{i+1} J {rep['above_j']:.3f} W {rep['above_w']:.2f} wall {rep['wall_s']:.4f} loops {rep['loops']} cpu_s {rep['cpu_s']:.3f} treeJ {rep['tree_cpu_j']:.3f} "
                  f"idle {rep['idle_w']:.2f} ({rep['idle_before_w']:.2f}/{rep['idle_after_w']:.2f}) foreign {rep['foreign_cores']:.2f} (idle {rep['idle_foreign_cores']:.2f}) noisy {rep['contaminated']} {rep['why']}")
            s = rep.get('soc')
            if s:
                print('    socCPU %.2f rest %.2f' % (s['cpu_above_j'], rep['above_j'] - s['cpu_above_j'] - s['gpu_above_j'] - s['ane_above_j']),
                      'clusters', {k: (round(v['busy_cores'], 2), v['mhz']) for k, v in s['clusters'].items()})
            mf = os.path.join(RUNS, run, 'work', t['id'], f'meter-{i+1}.json')
            if os.path.exists(mf):
                m = json.load(open(mf)); L = rep['loops']
                print('    hw/loop', {k: round(v / L, 3) for k, v in m['extra']['hw_active_s'].items() if v > 0},
                      'user/sys', round(m['tree']['user_s'] / L, 3), round(m['tree']['sys_s'] / L, 3), 'PDBR', m['extra']['smc_rails_avg_w']['PDBR'], 'peakW', m['sys']['peak_w'])
        for k, o in t['outputs'].items():
            print('    ', k, {a: (round(b, 3) if isinstance(b, float) else b) for a, b in o.items() if a != 'problems'})
        if t.get('problems'): print('    PROBLEMS', t['problems'])
