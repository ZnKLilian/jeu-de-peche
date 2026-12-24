"""Zone 11 de l'Étang, Le Nid : la Vieille Mère pond ici. Des œufs par centaines, et dans chacun un œil qui s'est ouvert. (Voir atelier.py.)"""
import numpy as np
from atelier import Scene, Shape, noise, rgb, spline, step, tube, unit
from kit import candle, egg

s = Scene("nid", 239, left=[(3.5, -8.0), (5.4, -5.2)], right=[(3.9, -8.4), (6.0, -6.0)], back=[(5.0, -8.2), (7.6, -5.8)],
          warp=1.0, rough=0.45, bed=0.0, soft=0.60, join=1.0, hang=1.1, bump=0.50, slope=0.22, floor=0.06)
r = s.r
for k in range(4):
    s.shapes["oeuf_%d" % k] = egg(1100 + k)
s.shapes["cierge_0"] = candle(1110)
CLUTCH = [(-7.0, -2.6, 1.9, 1.25, 34), (7.6, -4.4, 2.1, 1.35, 36), (-5.4, -8.6, 2.0, 1.2, 30), (4.8, -10.4, 2.3, 1.4, 34), (-1.2, -13.4, 2.8, 1.8, 34), (9.6, -11.8, 2.6, 1.6, 26), (-10.6, -11.4, 2.6, 1.6, 26), (6.8, 1.0, 1.3, 0.9, 20), (-6.4, 1.8, 1.3, 0.9, 18), (3.6, -18.0, 3.2, 2.2, 22), (-6.0, -18.4, 3.2, 2.2, 22)]
for x, z, rad, t, n in CLUTCH:
    s.lamp((x, s.y(x, z) + 0.8 * t, z + 0.8), 1.3, 3.6 + rad, "lueur", 1.3 if z > -10 else 0.0, 0.0, 2)
s.more.update({"force": 1.6, "clarte": 0.42, "battement": 2, "poussieres": [70, 0.07, 0.6]})
s.solid["sol"] = ["boue", "boue", 4.4, 0.10, False, 0.0, 0.0]; s.alive["oeuf"] = [0.0, 0.7, 0.95, True]; s.solid["toile"] = ["ivoire", "ivoire", 1.2, 0.0, True, 0.0, 0.0]
s.sol(moss=0.0, swell=0.06)
s.spots()
taken = []
for x, z, rad, t, n in CLUTCH:   # des pontes serrées, les plus gros au milieu
    for k in range(n):
        u = k / n; a = k * 2.4; d = rad * np.sqrt(u) * r.uniform(0.85, 1.1); q = (x + np.cos(a) * d, z + np.sin(a) * d * 0.8); g = s.y(*q); size = t * (1.0 - 0.62 * u) * r.uniform(0.85, 1.15); face = np.arctan2(-q[0], 8 - q[1]); taken.append(q)
        s.put("oeuf_%d" % r.integers(4), (q[0], g - 0.06 * size, q[1]), -face + r.normal() * 0.35, size, unit(np.array([np.cos(a) * 0.22 * u, 1, np.sin(a) * 0.22 * u])))
under = s.p[(s.n[:, 1] < -0.4) & (s.p[:, 2] > -13)]
for q in under[r.permutation(len(under))[:60]]:   # d'autres pendent des surplombs
    t = r.uniform(0.3, 0.8); s.put("oeuf_%d" % r.integers(4), q + [0, 0.05, 0], -np.arctan2(-q[0], 8 - q[2]), t, (r.normal() * 0.1, -1, r.normal() * 0.1))
# Les brins qui tiennent le nid : ils vont d'une paroi à l'autre, épais comme le bras, toujours derrière la ligne.
web = Shape()
for i in range(22):
    y = r.uniform(-8.0, -2.4); z = r.uniform(-13, -3.4) if i % 3 else r.uniform(-3, 2.5); a = np.array([s.edge_x(-1, y, z) - 0.4, y, z]); b = np.array([s.edge_x(1, y + 0.1, z) + 0.4, np.clip(y + r.normal() * 2.4, -8.2, -1.8), z + r.normal() * 1.8])
    if i % 3 == 0:   # devant, ils ne traversent pas : ils s'arrêtent sur le côté
        side = -1 if i % 2 else 1; a = np.array([s.edge_x(side, y, z) + side * 0.4, y, z]); b = np.array([a[0] - side * r.uniform(0.2, 1.6), -0.8, z - 1.6])
    a[0], b[0] = np.clip(a[0], -13, 13), np.clip(b[0], -13, 13); m = 26; w = r.uniform(0.03, 0.09); u = np.linspace(0, 1, m)
    s.limb(web, spline([a, (a + b) / 2 - [0, 0.12 * np.linalg.norm(b - a) * 0.6, 0], b], m), w * (0.6 + 1.2 * np.abs(2 * u - 1) ** 2), 7, 0.15, i, 0.0, 0.8)
s.shapes["toile"] = web
for id_, x, z, yaw, size in (("autel", 5.4, -7.8, -0.4, 1.0), ("crane_pieu", -4.8, -6.0, 0.4, 1.0), ("crane_pieu", 6.2, -6.6, -0.4, 0.9)):   # quelqu'un vient les veiller
    s.thing(id_, (x, s.y(x, z) - 0.06, z), yaw, size)
s.rocks(10, 40, (0.2, 0.6))
s.more["noyes"] = [[5.0, round(s.y(5.0, -6.4), 2), -6.4]]
s.more["tentacules"] = [[-1 if i % 2 else 1, round(-2.0 - i * 1.6, 2), round(r.uniform(3.2, 4.6), 2), 0.18] for i in range(4)]
s.write()
