"""Zone 7 de l'Étang, La Gueule : il n'y a plus de lieu, seulement quelqu'un. Deux fois plus haute que les autres. (Voir atelier.py.)

Les terrasses sont des gencives, chacune avec sa rangée de dents tournées vers le passage ; les parois respirent, des yeux
s'y ouvrent, des filets de salive pendent. Tout au fond, un œil immense attend."""
import numpy as np
from atelier import Scene, Shape, noise, sides, spline, step, unit
from gueule_kit import drool
from kit import tooth

H = 19.2
s = Scene("gueule", 71, high=H, cell=0.125, left=[(3.5, -17.4), (4.6, -13.2), (5.4, -8.6), (6.0, -4.0)], right=[(3.9, -17.8), (5.0, -14.4), (5.7, -10.0), (6.4, -5.2)], back=[(5.4, -17.6), (6.4, -13.8), (7.2, -9.4), (8.2, -4.8)],
          warp=0.8, rough=0.42, bed=0.0, soft=0.65, join=1.0, hang=1.15, bump=0.34, slope=0.12, floor=0.05, rising=True, out=(9.2, 9.6, 13.0))
r = s.r
for k in range(4):
    s.shapes["dent_%d" % k] = tooth(800 + k)
for k in range(2):
    s.shapes["salive_%d" % k] = drool(820 + k)
for i in range(15):   # lueur de sang, dans les plis
    side = -1 if i % 2 else 1; y = -1.6 - i * 1.18; z = r.uniform(-7.5, -1.0); x = s.edge_x(side, y, z)
    s.lamp((np.clip(x, -10, 10) - side * 0.8, y, z), 1.2, 4.8, "lueur", 1.5 if i % 2 == 0 else 0.0, 0.0, 2)
s.lamp((0, -H + 0.6, -4.5), 1.6, 9.0, "lueur", 3.2, 4.0, 2)
s.more.update({"force": 1.5, "clarte": 0.50, "battement": 2, "monte": True})
s.solid["sol"] = ["chair", "chair", 4.6, 0.0, False, 0.0, 0.35]; s.alive["dent"] = [0.0, 0.0, 0.0, True]; s.alive["salive"] = [0.10, 1.0, 0.05, False]
s.sol(moss=0.0, swell=0.05)

# Les dents : une rangée par gencive, sur tout le tour, plus longues au milieu.
def lip_point(angle, y):
    """Bord de la gencive dans une direction : on part de l'axe et on avance jusqu'à la chair."""
    d = np.array([np.cos(angle) * 1.15, 0, -np.sin(angle)]); t = np.arange(1.5, 14, 0.06); q = np.array([0, y, -1.5]) + d * t[:, None]; hit = s.vol.dist(q) < 0
    return (q[np.argmax(hit)], d) if hit.any() else (None, d)
for row, (yl, yr, yb) in enumerate(zip((-17.4, -13.2, -8.6, -4.0), (-17.8, -14.4, -10.0, -5.2), (-17.6, -13.8, -9.4, -4.8))):
    n = 25; big = (1.25, 1.55, 1.75, 2.1)[row]
    for k in range(n):
        a = np.pi * k / (n - 1); w = abs(np.cos(a)); y = (yl if a > np.pi / 2 else yr) * w ** 2 + yb * (1 - w ** 2)
        for back in (0, 1):
            q, d = lip_point(a + back * 0.06, y - 0.30)
            if q is None or r.random() < 0.06:
                continue
            p = q + d * (0.38 + 0.55 * back); g = float(s.vol.ground(p[0], p[2], y + 1.6, y - 1.5))
            if np.isfinite(g):
                L = big * r.uniform(0.72, 1.12) * (0.62 if back else 1.0); inward = -unit(d); up = unit(np.array([0, 1, 0]) + inward * (0.45 - 0.35 * back) + r.normal(size=3) * 0.06)
                s.put("dent_%d" % r.integers(4), (p[0], g - 0.05, p[2]), np.arctan2(-inward[2], -inward[0]) - np.pi / 2, L * 0.80, up, stretch=1.25)
    for side, z in ((-1, 2.2), (-1, 0.6), (1, 2.2), (1, 0.6), (-1, 3.8), (1, 3.8)):   # la mâchoire vient jusqu'à nous
        y = yl if side < 0 else yr; x = s.edge_x(side, y - 0.30, z)
        for off in (0.0, 0.75):
            g = float(s.vol.ground(x + side * 0.4, z - off, y + 1.6, y - 1.5))
            if np.isfinite(g):
                s.put("dent_%d" % r.integers(4), (x + side * 0.4, g - 0.05, z - off), 0.0 if side > 0 else np.pi, big * r.uniform(0.6, 0.9), unit(np.array([-side * 0.45, 1, 0])), stretch=1.25)
over = s.p[(s.n[:, 1] < -0.45) & (s.p[:, 2] > -10) & (s.p[:, 1] < -3)]
for q in over[r.permutation(len(over))[:34]]:
    m = s.vol.normal(q[None])[0]; s.put("salive_%d" % r.integers(2), q, float(np.arctan2(-m[0], m[2])), r.uniform(0.7, 1.5))
eyes = []
for i in range(15):
    side = -1 if i % 2 else 1; y = -2.8 - i * 0.98; z = r.uniform(-5.5, -2.4); x = s.edge_x(side, y, z)
    if abs(x) < 9:
        eyes.append([round(x - side * 0.55, 2), round(y, 2), round(z + 0.7, 2), round(r.uniform(0.7, 1.5), 2), False, round(side * r.uniform(0.1, 0.45), 2)])
eyes.append([0.0, -H + 0.7, -5.0, 5.2, True, 0.0])
s.more["yeux"] = eyes
s.more["griffes"] = [[-1 if i % 2 else 1, round(-2.6 - i * 2.4, 2), round(r.uniform(0.85, 1.2), 2)] for i in range(6)]
s.write()
