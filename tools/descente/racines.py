"""Zone 6 de l'Étang, Les Racines : on descend au milieu des racines d'un arbre plus vieux que l'étang. (Voir atelier.py.)

Elles tombent de la voûte, épousent les parois, enjambent le vide et plongent toutes vers le même cœur, au fond. La sève
qui bat dans leurs gerces fait la lumière ; des bulbes en pendent comme des fruits."""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, tube, unit
from kit import bulb, ramp

s = Scene("racines", 57, left=[(3.3, -8.0), (5.0, -4.8)], right=[(3.7, -7.2), (5.8, -5.6)], back=[(4.8, -8.0), (7.2, -5.2)],
          warp=0.95, rough=0.5, bed=0.0, soft=0.55, join=0.9, hang=0.9, bump=0.42, slope=0.16, floor=0.05, rising=True)
r = s.r
for k in range(3):
    s.shapes["bulbe_%d" % k] = bulb(600 + k)
great, small = Shape(), Shape(); PATHS = []
# Les grandes : de la voûte vers le passage, en longeant les parois.
for i in range(17):
    side = -1 if i % 2 else 1; z = 2.4 - i * 0.98 + r.normal() * 0.3; x = side * r.uniform(6.2, 9.0); top = np.array([x, -0.9, z]); r0 = r.uniform(0.42, 0.95) * (1.0 if i < 12 else 1.25)
    PATHS.append((s.creep(top, (-side * 0.35, -1, r.normal() * 0.3), r.uniform(9.5, 13.5), r0, 0.1, 700 + i, 0.5, 0.75), r0, 700 + i))
# Celles qui enjambent le vide, en hauteur et derrière la ligne.
for i, (y, z, sag) in enumerate(((-2.6, -4.4, 0.9), (-4.4, -7.4, 1.2), (-3.2, -10.5, 1.4), (-6.4, -5.6, 0.7), (-5.6, -12.0, 1.0), (-7.2, -8.6, 0.9))):
    a = np.array([s.edge_x(-1, y, z) - 0.7, y + r.normal() * 0.4, z]); b = np.array([s.edge_x(1, y, z) + 0.7, y + r.normal() * 0.6, z + r.normal() * 0.8]); a[0] = max(a[0], -13); b[0] = min(b[0], 13)
    PATHS.append((spline([a, a * 0.66 + b * 0.34 - [0, sag, 0.3], a * 0.3 + b * 0.7 - [0, sag * 0.8, -0.3], b], 40), r.uniform(0.26, 0.48), 760 + i))
heart = np.array([0.0, -6.8, -21.0])
s.lamp(heart, 1.5, 13.0, "lueur", 4.0, 5.5, 2)
BULBS = []
for path, r0, seed in PATHS:
    for k in range(5 if seed >= 760 else 4):
        i = int(len(path) * r.uniform(0.25, 0.85)); q = path[i]
        if s.vol.dist(q[None] - [0, 0.9, 0])[0] > 0.35 and abs(q[0]) > 1.7 - 0.15 * min(q[2] + 4, 0):
            t = r.uniform(0.6, 1.25); BULBS.append((q - [0, r0 * 0.6, 0], t)); near = q[2] > -7
            s.lamp(q - [0, r0 * 0.6 + t * 0.75, -0.15], 0.9, 3.4 * (0.7 + t), "lueur", 0.9 if near and len(BULBS) % 3 == 0 else 0.0, 0.55 + 0.5 * t, 2)
s.more.update({"force": 2.6, "clarte": 0.55, "battement": 2, "monte": True, "poussieres": [70, 0.075, 1.1]})
s.solid["sol"] = ["ecorce", "ecorce", 5.0, 0.22, False, 0.0, 0.35]; s.solid["racines"] = ["ecorce", "ecorce", 1.0, 0.40, True, 0.0, 1.5]; s.solid["liens"] = ["ecorce", "ecorce", 1.0, 0.3, True, 0.0, 1.2]
s.sol(moss=0.15)
s.spots()

for path, r0, seed in PATHS:
    m = len(path); u = np.linspace(0, 1, m); w = (r0 * (1 - u) ** 0.6 + r0 * 0.18) if seed < 760 else r0 * (0.75 + 0.35 * np.abs(2 * u - 1))
    s.limb(great, path, w * (1 + 0.14 * noise(path, 1.1, seed % 9)), 18, 0.24, seed, 0.45, 1.7, 0.45); rnd = np.random.default_rng(seed)
    for k in range(4):   # chacune se divise
        i = int(m * rnd.uniform(0.15, 0.85)); nn = s.vol.normal(path[i][None])[0]
        s.root(small, path[i], unit(rnd.normal(size=3) + nn * 0.4 - [0, 0.6, 0]), rnd.uniform(1.8, 4.2), w[i] * rnd.uniform(0.22, 0.42), seed * 5 + k, 1, 9)
# Le cœur : une souche immense où tout se rejoint.
for k in range(13):
    a = k * 0.483; o = np.array([np.cos(a), 0, np.sin(a) * 0.6]); q = heart + o * 1.7
    s.limb(great, spline([q + [0, 4.6, 0], q + o * 0.5 + [0, 1.6, 0], q + o * 1.1 - [0, 0.6, 0], q + o * 3.6 - [0, 2.0, 0]], 26), np.linspace(0.85, 0.40, 26), 14, 0.24, k, 0.3, 1.7)
s.shapes["racines"], s.shapes["liens"] = great, small
for q, t in BULBS:
    s.put("bulbe_%d" % r.integers(3), q, r.random() * 6.28, t)
hair = Shape(); under = s.p[(s.n[:, 1] < -0.3) & (s.p[:, 2] > -14)]
for q in under[r.permutation(len(under))[:260]]:
    L = r.uniform(0.3, 1.6); a = r.normal(size=2) * 0.2; col = np.concatenate([ramp(np.linspace(0.2, 1, 6), '3c2a1e', '8c5c38'), np.linspace(0, 0.9, 6)[:, None]], 1)
    tube(hair, spline([q + [0, 0.08, 0], q + [a[0], -L * 0.5, a[1]], q + [a[0] * 2.2, -L, a[1] * 0.6]], 6), np.linspace(0.022, 0.004, 6), 4, col)
s.shapes["radicelles"] = hair
s.rocks(10, 60, (0.25, 0.7))
s.more["tentacules"] = [[-1 if i % 2 else 1, round(-1.6 - i * 0.92, 2), round(r.uniform(3.8, 5.6), 2), round(r.uniform(0.16, 0.30), 2)] for i in range(8)]
s.write()
