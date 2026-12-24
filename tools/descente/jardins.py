"""Zone 8 de la Rivière, Les Jardins noyés : passé la porte, on entre dans un parc. Quelqu'un l'entretient encore. (Voir atelier.py.)"""
import numpy as np
from atelier import Scene, Shape, arch, spline, step, unit
from kit import ball, flower, weeping

s = Scene("jardins", 301, left=[(3.7, -8.4), (5.0, -7.0), (6.4, -5.6)], right=[(3.9, -8.5), (5.2, -7.1), (6.6, -5.7)], back=[(5.2, -8.4), (7.0, -7.2), (9.6, -6.2)],
          warp=0.32, rough=0.12, fine=0.03, bed=0.0, soft=0.14, join=0.2, hang=0.10, bump=0.10, slope=0.04, floor=0.12)
r = s.r; s.blocks()
for k in range(3):
    s.shapes["asphodele_%d" % k] = flower(1300 + k); s.shapes["pleureur_%d" % k] = weeping(1770 + k, 3.0)
s.shapes["perle_0"] = ball(3, ('9fc4b4', 'e2fff2', 'ffffff'), 0.9)
FOUNT = np.array([0.3, s.y(0.3, -12.0), -12.0]); s.lamp(FOUNT + [0, 3.0, 0.6], 1.5, 9.0, "lueur", 2.2, 1.7, 1)
ARCHES = [(-3.9, -8.2), (4.3, -8.2)]
for x, z, t in ((-6.8, -2.8, 0.36), (7.1, -4.4, 0.36), (-6.0, 1.4, 0.28), (6.6, 0.8, 0.28), (-8.4, -8.4, 0.36), (8.8, -9.6, 0.36)):   # globes sur leurs piédestaux
    g = s.y(x, z); s.lamp((x, g + 1.35, z), 1.2, 4.6, "lueur", 1.2 if z > -8 else 0.0, 0.62, 1)
    for k in range(3):
        s.put("bloc_%d" % k, (x, g + 0.16 + 0.32 * k, z), 0.0, box=(0.30 - 0.04 * k, 0.16, 0.30 - 0.04 * k))
    s.put("perle_0", (x, g + 0.94 + t, z), 0.0, t)
s.more.update({"force": 1.2, "clarte": 0.85, "poussieres": [90, 0.08, 0.5]})
s.solid["sol"] = ["marbre", "limon", 4.6, 0.95, False, 0.0, 0.0]; s.solid["bloc"] = ["marbre", "marbre", 3.0, 0.30, False, 0.06, 0.0]; s.solid["troncs"] = ["ivoire", "marbre", 1.4, 0.0, True, 0.0, 0.0]
s.alive["asphodele"] = [0.0, 0.8, 0.60, True]; s.alive["perle"] = [0.0, 0.2, 0.8, True]; s.alive["pleureur"] = [0.35, 1.0, 0.12, False]
s.sol(moss=0.55, moss_low=0.0, moss_high=0.2, swell=0.015)
s.spots()
for side, rows in ((-1, (-8.4, -7.0, -5.6)), (1, (-8.5, -7.1, -5.7))):
    for y in rows:
        s.coping(side, y, 4.2, -9.0, (0.34, 0.12, 0.46), 0.10)
for side in (-1, 1):   # haies taillées, au cordeau, sur la terrasse haute
    for z in np.arange(3.2, -8.0, -2.55):
        x = s.edge_x(side, -6.2 if side < 0 else -6.3, z) + side * 1.9; s.thing("haie_%d" % r.integers(2), (x, s.y(x, z) - 0.05, z), np.pi / 2, 0.92)
for x, z in ARCHES + [(-8.8, -13.0), (9.4, -13.4)]:   # tonnelles
    g = s.y(x, z); arch(s, (x, g + 1.5, z), 1.05, 0.3, 0, np.pi, 0.17, 0.30, seed=int(abs(x) * 9))
    for sx in (-1, 1):
        for k in range(5):
            s.put("bloc_%d" % (k % 4), (x + sx * 1.22, g + 0.16 + 0.30 * k, z), 0.0, box=(0.19, 0.15, 0.28))
# La fontaine : trois vasques, l'eau remplacée par des rameaux de lumière.
for rad, h, n in ((2.3, 0.0, 18), (1.25, 1.25, 11), (0.62, 2.15, 7)):
    for k in range(n):
        a = k * 2 * np.pi / n; s.put("bloc_%d" % (k % 4), FOUNT + [np.cos(a) * rad, h + 0.20, np.sin(a) * rad], a + np.pi / 2, box=(rad * np.pi / n * 0.96, 0.20, 0.17))
    for k in range(4):
        s.put("bloc_%d" % k, FOUNT + [0, h - 0.55 + 0.30 * k * (h > 0), 0], k, box=(0.34, 0.20, 0.34))
s.put("perle_0", FOUNT + [0, 3.0, 0], 0.0, 0.48)
for k in range(10):
    a = k * 0.63; s.put("pleureur_%d" % (k % 3), FOUNT + [np.cos(a) * 0.45, 2.75, np.sin(a) * 0.45], a, 0.62)
wood = Shape()
for x, z, h in ((-9.2, -5.4, 3.6), (9.6, -6.6, 3.6), (-6.6, -11.4, 4.0), (7.0, -12.6, 4.0)):   # saules blancs
    g = s.y(x, z); at = np.array([x, g, z]); m = 14; u = np.linspace(0, 1, m); path = spline([at - [0, 0.4, 0], at + [0.12, h * 0.4, 0], at + [-np.sign(x) * 0.3, h * 0.9, 0.1]], m); s.limb(wood, path, 0.24 * (1 - 0.5 * u + 0.6 * np.exp(-u * 12)), 12, 0.2, 3, 0.0, 1.4)
    for k in range(8):
        a = k * 0.8; d = np.array([np.cos(a), 0, np.sin(a)]); q = path[-1 - k % 4]; b = spline([q, q + d * 0.8 + [0, 0.5, 0], q + d * 1.5 + [0, 0.25, 0]], 10); s.limb(wood, b, np.linspace(0.09, 0.02, 10), 6, 0.1, k, 0.0, 0.9)
        for j in (4, 7, 9):
            s.put("pleureur_%d" % r.integers(3), b[j], r.random() * 6.28, r.uniform(0.7, 0.95))
s.shapes["troncs"] = wood
for i in s.scatter(s.flat * s.clear * s.close, 230, 0.34, 0.92, 0.45, 2):   # parterres
    s.put("asphodele_%d" % r.integers(3), s.Q[i], r.random() * 6.28, r.uniform(0.5, 1.15))
for id_, x, z, yaw, t in (("banc_pierre", -7.6, -5.0, 1.1, 1.1), ("banc_pierre", 7.8, -2.2, -1.1, 1.1), ("banc_pierre", -2.6, -9.8, 0.4, 1.0), ("seaux", 6.0, -5.8, 0.4, 1.0), ("brouette", -5.7, -6.8, 0.6, 0.9)):
    s.thing(id_, (x, s.y(x, z), z), yaw, t)
s.more["noyes"] = [[-7.4, round(s.y(-7.4, -4.0), 2), -4.0], [5.6, round(s.y(5.6, -6.6), 2), -6.6], [2.8, round(s.y(2.8, -10.4), 2), -10.4]]
s.write()
