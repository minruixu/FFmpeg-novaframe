#!/usr/bin/env python3
# Condense an ffmpeg log made with "-loglevel time+debug" into a wall-clock timeline:
# prints every line that follows a gap of at least <min_gap_ms>, plus first/last lines.
# Usage: timeline.py <log file> [min_gap_ms] [substring to always print]...
import re, sys
path = sys.argv[1]; gap = float(sys.argv[2]) if len(sys.argv) > 2 else 4.0; keys = sys.argv[3:]
pat = re.compile(r'^\s*(\d+):(\d+):(\d+)\.(\d+)\s')
ts = []
for l in open(path, errors='replace').read().split('\n'):
    m = pat.match(l)
    if m:
        h, mi, s, f = m.groups(); ts.append((int(h) * 3600 + int(mi) * 60 + int(s) + float('0.' + f), l))
if not ts: sys.exit('no timed lines')
t0 = ts[0][0]; prev = t0
print(f'{len(ts)} timed lines, span {(ts[-1][0] - t0) * 1000:.0f} ms')
for n, (t, l) in enumerate(ts):
    if t - prev >= gap / 1000 or n == len(ts) - 1 or any(k in l for k in keys):
        print(f'+{(t - t0) * 1000:6.0f} ms (gap {(t - prev) * 1000:5.0f}) | {l[13:150]}')
    prev = t
