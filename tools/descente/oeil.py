"""Zone 14 de l'Étang, L'Œil : le fond. Il n'y a rien dessous. Deux fois plus haute que les autres. (Voir atelier.py.)

Un cirque de pierre noire, sept gradins, autour d'un œil plus grand qu'une maison. Tous ceux qui sont descendus jusqu'ici
y sont encore, tournés vers lui. La terre porte ses veines : elles viennent toutes de lui."""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, unit
from kit import candle

H = 19.2; F_ = -20.6
L = [(0.0, F_), (5.0, -17.6), (5.8, -14.6), (6.6, -11.6), (7.3, -8.6), (8.0, -5.6)]
s = Scene("oeil", 277, high=20.6, cell=0.125, left=L, right=L, back=[(0.0, F_), (17.0, -17.6), (18.5, -14.6), (20.0, -11.6), (21.5, -8.6), (23.0, -5.6)], out=(9.6, 9.6, 40.0),
          warp=0.18, rough=0.16, fine=0.05, bed=0.0, soft=0.16, join=0.25, hang=0.18, bump=0.08, slope=0.03, floor=0.05, rising=True)
r = s.r; s.blocks()
for k in range(2):
    s.shapes["cierge_%d" % k] = candle(1410 + k)
EYE = np.array([0.0, -11.6, -13.5]); s.lamp(EYE + [0, 0, 1.5], 1.7, 20.0, "lueur", 5.0, 7.0, 2); s.lamp((0, F_ + 1.6, -5.0), 1.0, 9.0, "lueur", 1.6, 0.0, 2)
SET, FOLK = [], []
for y in (-17.6, -14.6, -11.6, -8.6, -5.6):
    for side in (-1, 1):
        for i, z in enumerate(np.arange(3.6, -11.0, -1.15)):
            x = s.edge_x(side, y - 0.25, z); g = float(s.vol.ground(x + side * 0.42, z, y + 0.9, y - 0.9))
            if np.isfinite(g):
                if i % 4 == 2 and z < 1.5:
                    FOLK.append([round(x + side * 0.55, 2), round(g, 2), round(float(z), 2)])
                else:
                    SET.append(np.array([x + side * 0.34, g, z])); s.lamp(SET[-1] + [0, 0.5, 0.05], 0.45, 2.4, "lueur", 0.0, 0.36, 3)
s.more.update({"force": 1.7, "clarte": 0.45, "battement": 2, "monte": True, "poussieres": [120, 0.06, 1.6]})
s.solid["sol"] = ["caillou", "caillou", 4.4, 0.0, False, 0.0, 0.0]; s.solid["veines"] = ["ecorce", "ecorce", 1.0, 0.0, True, 0.0, 2.6]; s.solid["bloc"] = ["caillou", "caillou", 2.6, 0.0, False, 0.10, 0.0]
s.sol(moss=0.0, swell=0.015)
s.spots()
for q in SET:
    s.put("cierge_%d" % r.integers(2), q, r.random() * 6.28, r.uniform(0.7, 1.1))
for y in (-17.6, -14.6, -11.6, -8.6, -5.6):
    for side in (-1, 1):
        s.coping(side, y, 4.2, -11.5, (0.40, 0.14, 0.60), 0.10)
veins = Shape()
for k in range(26):   # des veines partent de l'œil, courent au sol et montent les gradins
    a = -0.15 + k * (np.pi + 0.3) / 25; d = np.array([np.cos(a), 0, np.sin(a)]); at = np.array([EYE[0], F_ + 0.4, EYE[2] + 2.0]) + d * 2.6; path = [at]
    for i in range(70):
        d = unit(d + r.normal(size=3) * [0.10, 0, 0.10] + [0, 0, 0.010]); q = path[-1] + d * 0.24; g = float(s.vol.ground(q[0], q[2], path[-1][1] + 3.6, F_ - 1.0))
        if not np.isfinite(g) or abs(q[0]) > 10.5:
            break
        path.append(np.array([q[0], g + 0.02, q[2]]))
    if len(path) > 8:
        m = len(path); s.limb(veins, spline(path, m * 2), np.linspace(0.24, 0.05, m * 2) * r.uniform(0.7, 1.2), 9, 0.2, k, 0.0, 1.0)
for k in range(34):   # l'orbite : des racines de chair qui le tiennent
    a = k * 2 * np.pi / 34; d = np.array([np.cos(a) * 1.55, np.sin(a), 0]); q = EYE + d * 4.1 + [0, 0, -0.4]; e = EYE + d * r.uniform(6.6, 9.5) + [0, 0, r.uniform(-3, 1.0)]
    s.limb(veins, spline([q, (q + e) / 2 + r.normal(size=3) * 0.7, e], 26), np.linspace(0.62, 0.20, 26) * r.uniform(0.7, 1.2), 11, 0.24, k, 0.0, 1.3, 0.5)
s.shapes["veines"] = veins
for x, z, t in ((3.4, -6.4, 2.4), (4.6, -9.6, 3.2), (2.8, -2.6, 1.6)):
    for side in (-1, 1):
        s.thing("pierre_levee_%d" % r.integers(3), (side * x, F_ + 0.05, z), -side * 0.4, t)
s.more["noyes"] = FOLK
s.more["yeux"] = [[0.0, float(EYE[1]), float(EYE[2]), 8.2, True, 0.0]] + [[side * x, y, z, t, False, side * r.uniform(0.0, 0.3)] for x, y, z, t in ((7.6, -4.0, -12.0, 1.0), (9.0, -7.4, -13.0, 1.3), (5.6, -2.6, -13.0, 0.8), (10.4, -10.2, -14.0, 1.4), (8.4, -15.4, -13.0, 1.2), (3.0, -3.4, -14.0, 0.7), (6.4, -18.4, -13.4, 1.0)) for side in (-1, 1)]
s.more["griffes"] = [[-1 if i % 2 else 1, round(-3.0 - i * 2.6, 2), round(r.uniform(0.9, 1.2), 2)] for i in range(6)]
s.write()
