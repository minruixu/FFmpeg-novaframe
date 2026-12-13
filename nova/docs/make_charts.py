#!/usr/bin/env python3
"""Draws the figures of the top-level README as SVG, one light and one dark variant each.

    python3 nova/docs/make_charts.py          # writes nova/docs/img/*.svg

The numbers are the evaluator's medians of three measurements per task on the 10 s
development inputs: the original pipeline (run t2-0009-start) and this fork (run
t2-0213-int1). Energy and power are whole-machine values above idle.
"""
import os

# task id, name in the figures, what it is
TASKS = [
    ("master", "Film master encode", "JPEG frames + mix → H.264 CRF 15"),
    ("web", "Web delivery encode", "master → H.264 7 Mbit/s"),
    ("sheet", "Contact sheet", "12 frames picked from the master"),
    ("seq", "Frame-rate conversion", "crop, scale, motion interpolation"),
    ("ingest", "Ingest", "4K HEVC → proxy, thumbnails, audio"),
    ("segment", "Segment encode", "4K HEVC → 1080p H.264, hardware"),
]
# per task: (before, after)
ENERGY_J = {"master": (820.4, 38.4), "web": (271.2, 75.4), "sheet": (26.8, 2.9),
            "seq": (258.2, 5.9), "ingest": (12.3, 6.8), "segment": (10.5, 2.7)}
# reduction in percent, from the unrounded measurements (the pairs above are rounded for display)
ENERGY_CUT = {"master": 95.3, "web": 72.2, "sheet": 89.1, "seq": 97.7, "ingest": 44.2, "segment": 74.4}
POWER_W = {"master": (30.7, 3.1), "web": (84.2, 13.0), "sheet": (58.1, 3.0),
           "seq": (20.4, 0.9), "ingest": (10.1, 6.3), "segment": (23.9, 5.5)}
PEAK_C = {"master": (89.0, 38.3), "web": (102.3, 48.1), "sheet": (93.4, 41.2),
          "seq": (60.7, 35.6), "ingest": (45.7, 41.0), "segment": (55.1, 41.3)}

THEMES = {
    "light": dict(ink="#191919", ink2="#666666", grid="#e7e7e7", axis="#c2c2c2",
                  border="#d9d9d9", good="#006c10", fill="#257de0", track="#cce3fd",
                  before="#84b9f3", after="#1b64be", link="#c2c2c2", ring="#ffffff"),
    "dark": dict(ink="#efefef", ink2="#9c9c9c", grid="#303030", axis="#474747",
                 border="#3a3a3a", good="#53c556", fill="#338ced", track="#0e3d7e",
                 before="#1757ac", after="#6aabf1", link="#474747", ring="#0d1117"),
}
FONT = "system-ui,-apple-system,'Segoe UI',Helvetica,Arial,sans-serif"
W = 920


def text(x, y, s, fill, size=13, weight=400, anchor="start"):
    return (f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" font-weight="{weight}" '
            f'fill="{fill}" text-anchor="{anchor}">{s}</text>')


def svg(height, body, label):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {height}" width="{W}" '
            f'height="{height}" font-family="{FONT}" role="img" aria-label="{label}">\n'
            + "\n".join(body) + "\n</svg>\n")


def num(v):
    return f"{v:,.0f}" if v >= 100 else f"{v:.1f}"


def headline(t):
    tiles = [
        ("Energy, six-task workload", "132 J", "−91%", "from 1,399 J"),
        ("Mean extra power", "4.8 W", "−85%", "from 31.4 W"),
        ("Highest power peak", "29 W", "−73%", "from 107 W"),
        ("Hottest CPU temperature", "48 °C", "−54 °C", "from 102 °C"),
    ]
    gap, h = 16, 132
    tw = (W - 3 * gap) / 4
    out = []
    for i, (label, value, delta, ref) in enumerate(tiles):
        x = i * (tw + gap)
        out.append(f'<rect x="{x + .5:.1f}" y="0.5" width="{tw - 1:.1f}" height="{h - 1}" rx="10" '
                   f'fill="none" stroke="{t["border"]}"/>')
        out.append(text(x + 20, 34, label, t["ink2"], 13))
        out.append(text(x + 20, 80, value, t["ink"], 38, 600))
        # the arrow says "down" without relying on the colour
        out.append(f'<path d="M{x + 20:.1f} 101 h10 l-5 8 z" fill="{t["good"]}"/>')
        # one text element, so the reference value follows the delta at the font's own width
        out.append(f'<text x="{x + 36:.1f}" y="110" font-size="14"><tspan font-weight="600" '
                   f'fill="{t["good"]}">{delta}</tspan><tspan dx="7" font-size="13" '
                   f'fill="{t["ink2"]}">{ref}</tspan></text>')
    return svg(h, out, "Headline results: energy 1,399 J to 132 J, mean extra power 31.4 W to 4.8 W, "
                       "highest power peak 107 W to 29 W, hottest CPU temperature 102 to 48 degrees C")


def energy(t):
    name_w, fig_w, row_h, top = 300, 96, 50, 64
    bar_x, bar_w, bar_h = name_w, W - name_w - fig_w, 14
    out = [text(0, 20, "Energy per task", t["ink"], 16, 600),
           text(0, 42, "Bar: the share of the original pipeline’s energy this fork still uses "
                       "(full track = original).", t["ink2"], 13)]
    for i, (tid, name, what) in enumerate(TASKS):
        b, a = ENERGY_J[tid]
        y = top + i * row_h
        out.append(text(0, y + 16, name, t["ink"], 14, 600))
        out.append(text(0, y + 34, f"{num(b)} J → {num(a)} J", t["ink2"], 12.5))
        by = y + 12
        out.append(f'<rect x="{bar_x}" y="{by}" width="{bar_w}" height="{bar_h}" rx="4" fill="{t["track"]}"/>')
        fw = max(bar_w * (1 - ENERGY_CUT[tid] / 100), 6)
        # square at the baseline, rounded at the data end
        out.append(f'<path d="M{bar_x} {by} h{fw - 4:.1f} a4 4 0 0 1 4 4 v{bar_h - 8} a4 4 0 0 1 -4 4 '
                   f'h{-(fw - 4):.1f} z" fill="{t["fill"]}"/>')
        out.append(text(W, y + 24, f"−{ENERGY_CUT[tid]:.0f}%", t["ink"], 16, 600, "end"))
    h = top + len(TASKS) * row_h
    return svg(h, out, "Energy per task before and after: "
               + "; ".join(f"{n} {num(ENERGY_J[i][0])} J to {num(ENERGY_J[i][1])} J" for i, n, _ in TASKS))


def dumbbells(t):
    name_w, gap, top, row_h = 190, 44, 96, 40
    pw = (W - name_w - gap) / 2 - 12
    panels = [
        ("Mean extra power while the task runs", "W", POWER_W, 0, 90, [0, 30, 60, 90], name_w),
        ("Peak CPU temperature during the task", "°C", PEAK_C, 30, 110, [40, 60, 80, 100],
         name_w + pw + gap + 12),
    ]
    h = top + len(TASKS) * row_h + 34
    out = [text(0, 20, "Power and temperature per task", t["ink"], 16, 600)]
    # legend: two series, named
    lx = W - 250
    out.append(f'<circle cx="{lx}" cy="15" r="5" fill="{t["before"]}"/>')
    out.append(text(lx + 11, 19.5, "Original pipeline", t["ink2"], 13))
    out.append(f'<circle cx="{lx + 140}" cy="15" r="5" fill="{t["after"]}"/>')
    out.append(text(lx + 151, 19.5, "This fork", t["ink2"], 13))
    for i, (tid, name, what) in enumerate(TASKS):
        out.append(text(0, top + i * row_h + 4.5, name, t["ink"], 13.5))
    for title, unit, data, lo, hi, ticks, x0 in panels:
        sx = lambda v: x0 + (v - lo) / (hi - lo) * pw
        out.append(text(x0, 58, title, t["ink2"], 13))
        y0, y1 = top - 22, top + (len(TASKS) - 1) * row_h + 20
        for k in ticks:
            out.append(f'<line x1="{sx(k):.1f}" x2="{sx(k):.1f}" y1="{y0}" y2="{y1}" stroke="{t["grid"]}"/>')
            out.append(text(sx(k), y1 + 18, f"{k} {unit}", t["ink2"], 12, 400, "middle"))
        worst = max(TASKS, key=lambda task: data[task[0]][0])[0]
        for i, (tid, name, what) in enumerate(TASKS):
            b, a = data[tid]
            y = top + i * row_h
            out.append(f'<line x1="{sx(a):.1f}" x2="{sx(b):.1f}" y1="{y}" y2="{y}" stroke="{t["link"]}" '
                       f'stroke-width="2" stroke-linecap="round"/>')
            out.append(f'<circle cx="{sx(b):.1f}" cy="{y}" r="6" fill="{t["before"]}" stroke="{t["ring"]}" stroke-width="2"/>')
            out.append(f'<circle cx="{sx(a):.1f}" cy="{y}" r="6" fill="{t["after"]}" stroke="{t["ring"]}" stroke-width="2"/>')
            # one number per row: this fork's value; plus the single worst original value
            # a halo in the page colour keeps the numbers clear of the gridlines
            halo = f'paint-order="stroke" stroke="{t["ring"]}" stroke-width="4" stroke-linejoin="round"'
            out.append(f'<text x="{sx(a):.1f}" y="{y - 12}" font-size="12.5" font-weight="600" '
                       f'fill="{t["ink"]}" text-anchor="middle" {halo}>{num(a)}</text>')
            if tid == worst:
                out.append(f'<text x="{sx(b):.1f}" y="{y - 12}" font-size="12.5" fill="{t["ink2"]}" '
                           f'text-anchor="middle" {halo}>{num(b)}</text>')
    return svg(h, out, "Mean extra power and peak CPU temperature per task, original pipeline against this fork: "
               + "; ".join(f"{n} {POWER_W[i][0]} W to {POWER_W[i][1]} W, {PEAK_C[i][0]:.0f} to {PEAK_C[i][1]:.0f} degrees C"
                           for i, n, _ in TASKS))


def main():
    out_dir = os.path.join(os.path.dirname(os.path.abspath(__file__)), "img")
    os.makedirs(out_dir, exist_ok=True)
    for theme, t in THEMES.items():
        for name, draw in (("headline", headline), ("energy", energy), ("power-temperature", dumbbells)):
            with open(os.path.join(out_dir, f"{name}-{theme}.svg"), "w", encoding="utf-8") as f:
                f.write(draw(t))


if __name__ == "__main__":
    main()
