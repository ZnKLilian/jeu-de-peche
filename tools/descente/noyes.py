"""Zone 6 de la Rivière, Le Mur des noyés : tous ceux que la rivière a gardés ont ici leur place et leur cierge. (Voir atelier.py.)

Trois gradins de pierre tournent autour du puits. À chacun, des niches : dans les unes un ex-voto, dans les autres
quelqu'un, debout. Sur chaque rebord, les cierges se touchent, et leur flamme fait toute la lumière."""
import numpy as np
from atelier import Scene, Shape, arch, spline, step, unit
from kit import candle, curtain

s = Scene("noyes", 163, left=[(3.6, -8.5), (4.8, -6.4), (6.0, -4.2)], right=[(3.8, -8.6), (5.1, -6.6), (6.4, -4.4)], back=[(5.0, -8.5), (6.6, -6.4), (8.2, -4.2)], out=(8.4, 8.8, 10.4),
          warp=0.35, rough=0.13, fine=0.03, bed=0.0, soft=0.13, join=0.2, hang=0.08, bump=0.08, slope=0.03, floor=0.06)
r = s.r; s.blocks()
for k in range(3):
    s.shapes["cierge_%d" % k] = candle(1630 + k)
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k)
def rim(angle, y):
    """Bord d'un gradin dans une direction, vu du puits."""
    d = np.array([np.cos(angle) * 1.15, 0, -np.sin(angle)]); t = np.arange(1.5, 14, 0.05); q = np.array([0, y, -1.5]) + d * t[:, None]; hit = s.vol.dist(q) < 0
    return q[np.argmax(hit)] if hit.any() else None, unit(d)
CANDLES = []
for row, (yl, yr, yb) in enumerate(((-8.5, -8.6, -8.5), (-6.4, -6.6, -6.4), (-4.2, -4.4, -4.2))):
    for k in range(64):
        a = np.pi * (k + r.random() * 0.8) / 64; w = np.cos(a) ** 2; y = (yl if a > np.pi / 2 else yr) * w + yb * (1 - w); q, d = rim(a, y - 0.25)
        if q is not None and r.random() < 0.80:
            p = q + d * r.uniform(0.16, 0.95); CANDLES.append(p)
    for side in (-1, 1):
        y = yl if side < 0 else yr
        for z in np.arange(4.4, -1.4, -0.34):
            x = s.edge_x(side, y - 0.25, z)
            if r.random() < 0.78:
                CANDLES.append(np.array([x + side * r.uniform(0.16, 0.95), y, z + r.normal() * 0.06]))
SET = []
for q in CANDLES:
    g = float(s.vol.ground(q[0], q[2], q[1] + 0.8, q[1] - 0.8))
    if np.isfinite(g):
        SET.append((np.array([q[0], g, q[2]]), r.uniform(0.55, 1.25)))
for i, (q, t) in enumerate(SET):
    s.lamp(q + [0, 0.55 * t, 0.05], 0.42, 2.1, "flamme", 0.0, 0.30 + 0.16 * t, 3)
for x, y, z in ((-5.6, -5.4, -2.4), (5.9, -5.6, -3.4), (0, -5.2, -8.2), (-4.6, -7.4, -4.6), (4.8, -3.4, -5.6)):   # de vraies lampes, pour ce qui passe
    s.lamp((x, y, z), 0.5, 6.0, "flamme", 1.3, 0.0, 3)
s.more.update({"teinte": "flamme", "force": 1.8, "clarte": 0.30, "battement": 3, "poussieres": [50, 0.06, 0.9]})
s.solid["sol"] = ["moellon", "pave", 3.4, 0.20, False, 0.0, 0.0]
s.sol(moss=0.10, swell=0.012)
s.spots()

for q, t in SET:
    s.put("cierge_%d" % r.integers(3), q, r.random() * 6.28, t, unit(np.array([0, 1, 0]) + r.normal(size=3) * 0.03))
def ring(y3, n, start=0.10, stop=0.90):
    for k in range(n):
        a = np.pi * (start + (stop - start) * k / (n - 1)); w = np.cos(a) ** 2; y = (y3[0] if a > np.pi / 2 else y3[1]) * w + y3[2] * (1 - w); q, d = rim(a, y - 0.25)
        if q is not None:
            yield k, q, d, y
drowned = []
for row, (y3, n) in enumerate((((-6.4, -6.6, -6.4), 9), ((-4.2, -4.4, -4.2), 11))):
    for k, q, d, y in ring(y3, n):
        p = q + d * 1.28; g = float(s.vol.ground(p[0], p[2], y + 0.8, y - 0.8)); yaw = np.arctan2(-d[0], -d[2])
        if not np.isfinite(g):
            continue
        if k % 2 == 0:
            s.thing("ex_voto", (p[0], g, p[2]), yaw, 0.62)
        elif p[2] < 2 and len(drowned) < 9:
            drowned.append([round(float(p[0]), 2), round(g, 2), round(float(p[2]), 2)])
for y3 in ((-8.5, -8.6, -8.5), (-6.4, -6.6, -6.4), (-4.2, -4.4, -4.2)):   # pierres de rive tout autour
    for k in range(38):
        a = np.pi * (k + 0.5) / 38; w = np.cos(a) ** 2; y = (y3[0] if a > np.pi / 2 else y3[1]) * w + y3[2] * (1 - w); q, d = rim(a, y - 0.25)
        if q is not None:
            g = float(s.vol.ground(q[0] + d[0] * 0.4, q[2] + d[2] * 0.4, y + 0.6, y - 0.6)); q2, _ = rim(a + 0.02, y - 0.25)
            if np.isfinite(g) and q2 is not None:
                t = unit(q2 - q); s.put("bloc_%d" % r.integers(4), (q[0] + d[0] * 0.24, g + 0.02, q[2] + d[2] * 0.24), np.arctan2(t[2], t[0]), box=(np.linalg.norm(q) * 0.044, 0.13, 0.30))
    for side in (-1, 1):
        s.coping(side, y3[0] if side < 0 else y3[1], 4.4, -1.2, (0.30, 0.13, 0.30), 0.06)
# Plaques gravées dans le mur, des poupées et des rubans pendus à la voûte.
wall = s.p[(np.abs(s.n[:, 1]) < 0.25) & (s.p[:, 1] < -1.6) & (s.p[:, 2] > -13) & (s.p[:, 2] < 4)]
for q in wall[r.permutation(len(wall))[:150]]:
    m = s.vol.normal(q[None])[0]; s.put("bloc_%d" % r.integers(4), q + m * 0.02, np.arctan2(-m[0], m[2]), box=(r.uniform(0.16, 0.34), r.uniform(0.12, 0.24), 0.05), tone=0.9)
for i in range(12):
    a = np.pi * (0.06 + 0.88 * i / 11); d = np.array([np.cos(a) * 1.15, 0, -np.sin(a)]); q = np.array([0, -1.75, -1.5]) + d * r.uniform(4.2, 6.0); L = r.uniform(0.6, 1.8)
    s.more.setdefault("balance", []).append([("pendu_poupee", "pendu_ruban", "haillon_1")[i % 3], round(q[0], 2), round(q[1] + 0.3, 2), round(q[2], 2), round(r.uniform(-0.6, 0.6), 2), round(1.4 + L * 0.4, 2), 0.16])
s.more["noyes"] = drowned; s.more["tentacules"] = [[-1 if i % 2 else 1, round(-2.6 - i * 1.5, 2), round(r.uniform(3.4, 4.8), 2), 0.14] for i in range(4)]
s.rocks(4, 30, (0.15, 0.3))
s.write()
