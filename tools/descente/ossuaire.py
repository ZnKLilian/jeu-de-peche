"""Zone 5 de l'Étang, L'Ossuaire : la crypte sous le village, bâtie dans la cage d'une bête immense. (Voir atelier.py.)

Ses côtes portent la voûte et se plantent dans les terrasses. Entre elles, on a rangé les morts : lits d'os dans les murs,
crânes alignés dans des niches, tombes sur les terrasses. La moelle luit encore, et des feux follets errent au milieu."""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, unit
from kit import candle, curtain, long_bone, skull

s = Scene("ossuaire", 45, left=[(3.6, -8.2), (5.4, -5.9)], right=[(4.0, -8.5), (5.9, -6.5)], back=[(5.2, -8.4), (8.0, -6.6)],
          warp=0.55, rough=0.28, bed=0.26, bed_freq=1.3, soft=0.28, join=0.55, hang=0.55, bump=0.20, floor=0.07)
r = s.r; s.blocks()
for k in range(3):
    s.shapes["crane_%d" % k] = skull(500 + k)
for k in range(2):
    s.shapes["os_%d" % k] = long_bone(510 + k); s.shapes["cierge_%d" % k] = candle(520 + k); s.shapes["filasse_%d" % k] = curtain(250 + k)

# La cage : l'échine court au fond sous la voûte, les côtes descendent des deux côtés, de l'avant vers l'arrière.
RIBS = []
for i, z in enumerate((1.8, -1.8, -4.8, -7.8, -10.8, -14.0)):
    for side in (-1, 1):
        foot = 7.1 + 0.75 * i + (0.5 if side > 0 else 0); g = s.y(side * foot, z); top = -0.9; a = np.linspace(0.10 if i else 0.36, 1, 9)   # la première sort de la voûte, sur les côtés
        arc = np.stack([side * (foot + 0.4) * np.sin(a * np.pi * 0.56) / np.sin(np.pi * 0.56), top + (g - 0.6 - top) * (1 - np.cos(a * np.pi * 0.5)) ** 1.15, z - 0.8 * (1 - a)], 1)
        RIBS.append((spline(arc, 34), 0.42 - 0.012 * i))
for i in range(0, 12, 2):   # la moelle luit au pied des côtes et sous la voûte
    for path, w in RIBS[i:i + 2]:
        s.lamp(path[-5] + [0, 0.3, 0.6], 0.9, 3.6, "lueur", 1.0 if i < 4 else 0.0, 0.0, 1)
TOMBS = [("tombe_croix", -7.4, -2.6, 0.7), ("tombe_stele_0", 7.9, -1.2, -0.7), ("tombe_stele_1", 8.3, -5.0, -0.5), ("tombe_croix", -5.2, -9.4, 0.2), ("tombe_stele_0", 3.8, -10.6, -0.2), ("tombe_ouverte", -1.0, -12.2, 0.0)]
CANDLES = []
for kind, x, z, yaw in TOMBS:
    for k in range(3):
        q = (x + np.sin(yaw) * 0.9 + (k - 1) * 0.42, z + np.cos(yaw) * 0.9 + r.normal() * 0.1); CANDLES.append(np.array([q[0], s.y(*q), q[1]]))
for q in CANDLES:
    s.lamp(q + [0, 0.62, 0.06], 0.55, 2.4, "lueur", 0.0, 0.42, 3)
s.more.update({"force": 1.7, "clarte": 0.42, "battement": 1, "poussieres": [60, 0.09, 0.35],
               "follets": [[-2.4, -2.6, -4.0, 1.5, 0.5], [2.8, -3.6, -5.2, 1.8, -0.4], [-0.6, -5.4, -8.0, 2.2, 0.35], [3.4, -6.6, -3.4, 1.0, 0.6], [-4.0, -5.0, -6.6, 1.2, -0.55]]})
s.solid["sol"] = ["ossements", "limon", 3.4, 0.30, False, 0.0, 0.0]; s.solid["cotes"] = ["ivoire", "ivoire", 1.6, 0.35, True, 0.0, 0.0]; s.alive["os"] = [0.0, 0.0, 0.0, True]
s.sol(moss=0.12, swell=0.03)
s.spots()

ribs = Shape()
for i, (path, w) in enumerate(RIBS):
    u = np.linspace(0, 1, len(path)); s.limb(ribs, path, w * (0.75 + 0.45 * np.sin(np.pi * u ** 0.8)) * (1 - 0.25 * u), 16, 0.10, i, 0.10, 1.4, 0.05, 0.62)
s.limb(ribs, spline([[0, -0.2, -2.4], [0.1, -1.0, -4.0], [-0.1, -1.05, -9.0], [0, -1.3, -17.0]], 60), 0.62 + 0.16 * np.sin(np.arange(60) * 1.55), 16, 0.16, 9, 0.10, 1.4)   # échine
s.shapes["cotes"] = ribs
for kind, x, z, yaw in TOMBS:
    s.thing(kind, (x, s.y(x, z) - 0.02, z), yaw, 1.15)
x, z = -9.0, -7.2; s.thing("ossuaire", (x, s.y(x, z), z), 0.7, 0.95)
for q in CANDLES:
    s.put("cierge_%d" % r.integers(2), q, r.random() * 6.28, r.uniform(0.7, 1.15))
# Crânes rangés sur deux lits, tout le long des murs, face à la ligne.
for side, low, h in ((-1, -8.2, -5.9), (1, -8.5, -6.5)):
    for y in (h - 0.75, h - 1.35):
        z = 2.4
        while z > -8.5:
            x = s.edge_x(side, y + 0.2, z); q = np.array([x, y, z])
            if abs(x) < 12 and r.random() > 0.12:
                m = s.vol.normal(q[None])[0]; s.put("crane_%d" % r.integers(3), q + m * 0.10, -np.arctan2(m[0], m[2]) + r.normal() * 0.12, r.uniform(0.62, 0.74))
            z -= r.uniform(0.46, 0.54)
        s.coping(side, y - 0.02, 2.6, -8.6, (0.26, 0.05, 0.30), 0.22) if False else None
for x, z, n, rad in ((-6.2, -5.4, 26, 0.95), (6.9, -7.4, 24, 0.9), (1.8, -9.6, 22, 0.9), (-4.7, 0.8, 16, 0.7), (5.4, 1.2, 14, 0.65)):
    s.pile(["crane_0", "crane_1", "crane_2"], n, x, z, rad, (0.62, 0.80)); s.pile(["os_0", "os_1"], n, x + 0.4, z + 0.5, rad * 1.5, (0.7, 1.0), tilt=0.9)
for i in s.scatter(s.flat * s.close, 90, 0.35, 0.85, 0.6, 3):
    s.put("os_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.5, 1.0), unit(s.N[i] + r.normal(size=3) * 0.15))
x, z = 6.4, -3.0; s.thing("crane_pieu", (x, s.y(x, z) - 0.1, z), -0.4, 1.0)
s.rocks(6, 40, (0.2, 0.5))
lip = s.p[(s.n[:, 1] < 0.0) & (s.n[:, 1] > -0.7) & (s.p[:, 1] < -3) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:16]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.7, 1.2))
s.more["noyes"] = [[x, round(s.y(x, z), 2), z] for x, z in ((-6.0, -7.6), (6.4, -9.6), (0.6, -14.0))]
s.write()
