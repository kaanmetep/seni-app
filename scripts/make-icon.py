#!/usr/bin/env python3
"""Renders the app icons from the same geometry as SeniDesign/Neon.swift (ThreadFigure + NeonTint).

    scripts/make-icons.sh            renders all three into App/Resources/Assets.xcassets

    python3 scripts/make-icon.py heart|rings|loops   → prints an HTML page (SVG) for Chrome to screenshot

Keep SEGMENTS / loop parameters / tints in sync with Neon.swift."""
import math, sys

def heart_segments():
    return [
        ((0, 384), (150, 390), (270, 372), (332, 330)),
        ((332, 330), (396, 290), (478, 237), (470, 180)),
        ((470, 180), (466, 108), (364, 95), (334, 157)),
        ((334, 157), (302, 96), (204, 111), (198, 183)),
        ((198, 183), (190, 240), (270, 290), (332, 330)),
        ((332, 330), (398, 380), (540, 398), (700, 382)),
        ((700, 382), (790, 374), (860, 350), (900, 326)),
    ]

def loop_segments(centers, cy, r):
    segs, last = [], (0, 384)
    for i, cx in enumerate(centers):
        entry, exit_ = (cx - .3*r, cy + 1.05*r), (cx + .35*r, cy + 1.05*r)
        if i == 0:
            segs.append((last, (150, 390), (entry[0] - 110, entry[1] + 26), entry))
        else:
            segs.append((last, (last[0] + .55*r, last[1] + .3*r), (entry[0] - .55*r, entry[1] + .3*r), entry))
        segs.append((entry, (cx + .5*r, cy + .95*r), (cx + r, cy + .55*r), (cx + r, cy - .1*r)))
        segs.append(((cx + r, cy - .1*r), (cx + r, cy - .7*r), (cx + .55*r, cy - r), (cx - .05*r, cy - r)))
        segs.append(((cx - .05*r, cy - r), (cx - .6*r, cy - r), (cx - r, cy - .6*r), (cx - r, cy - .05*r)))
        segs.append(((cx - r, cy - .05*r), (cx - r, cy + .6*r), (cx - .45*r, cy + 1.02*r), exit_))
        last = exit_
    segs.append((last, (last[0] + 80, last[1] + 40), (600, 392), (700, 382)))
    segs.append(((700, 382), (790, 374), (860, 350), (900, 326)))
    return segs

FIGURES = {
    # segments, horizontal center, vertical center of the figure (design space)
    "heart": (heart_segments(), 334, 236),
    "rings": (loop_segments([292, 452], 228, 86), 372, 238),
    "loops": (loop_segments([246, 378, 510], 262, 62), 378, 262),
}
TINTS = {  # core, glow, bloom (NeonTint .rose / .mint / .amber)
    "heart": ("#FFF5F0", "#FF9EC0", "#FF6FA6", "255,111,166"),
    "rings": ("#F2FFF8", "#8FE6C0", "#3FC995", "63,201,149"),
    "loops": ("#FFF7EC", "#FFC38A", "#FF994A", "255,153,74"),
}
NIB, HAIR = -0.62, 0.32

def smoothstep(e0, e1, x):
    t = min(max((x - e0) / (e1 - e0), 0), 1)
    return t * t * (3 - 2 * t)

def outline(segments, width, scale, ox, oy):
    pts = []
    for a, b, c, d in segments:
        for i in range(60):
            t = i / 60; m = 1 - t
            pts.append((m**3*a[0] + 3*m*m*t*b[0] + 3*m*t*t*c[0] + t**3*d[0],
                        m**3*a[1] + 3*m*m*t*b[1] + 3*m*t*t*c[1] + t**3*d[1]))
    pts.append(segments[-1][3])
    L = [0.0]
    for i in range(1, len(pts)):
        L.append(L[-1] + math.dist(pts[i], pts[i-1]))
    left, right = [], []
    for i, p in enumerate(pts):
        q, n = pts[max(i-1, 0)], pts[min(i+1, len(pts)-1)]
        dx, dy = n[0]-q[0], n[1]-q[1]; ln = math.hypot(dx, dy) or 1e-4
        s = L[i] / L[-1]
        w = (HAIR + (1-HAIR)*abs(math.sin(math.atan2(dy, dx) - NIB))) * smoothstep(0, .05, s) * smoothstep(1, .8, s)
        h = max(w * width / 2, .15)
        x, y = ox + p[0]*scale, oy + p[1]*scale
        nx, ny = -dy/ln, dx/ln
        left.append((x + nx*h, y + ny*h)); right.append((x - nx*h, y - ny*h))
    poly = left + right[::-1]
    return "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in poly) + " Z"

def page(name):
    segments, cx, cy = FIGURES[name]
    core, glow, bloom, bloom_rgb = TINTS[name]
    S = 1.62; ox = 512 - cx*S; oy = 512 - cy*S   # figure centered, thread running off both edges
    layers = [(9.4*7, bloom, 40, .14), (9.4*3.2, bloom, 22, .45), (9.4*1.6, glow, 5, .7), (9.4, core, 0, 1)]
    paths = []
    for i, (w, color, blur, op) in enumerate(layers):
        if blur:
            paths.append(f'<filter id="b{i}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="{blur}"/></filter>')
        f = f' filter="url(#b{i})"' if blur else ''
        paths.append(f'<path d="{outline(segments, w, S, ox, oy)}" fill="{color}" opacity="{op}"{f}/>')
    return f'''<!doctype html><body style="margin:0;width:1024px;height:1024px;overflow:hidden;
background:radial-gradient(80% 55% at 0% 112%,rgba({bloom_rgb},.28),transparent 70%),#0D0B0B">
<svg width="1024" height="1024" viewBox="0 0 1024 1024">{''.join(paths)}</svg></body>'''

if __name__ == "__main__":
    print(page(sys.argv[1] if len(sys.argv) > 1 else "heart"))
