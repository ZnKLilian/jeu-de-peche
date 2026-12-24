"""Zone 7 de la Rivière, L'Autre Rive : un amphithéâtre de marbre, et une porte au bout. Deux fois plus haute. (Voir atelier.py.)

Plus rien n'est de travers : les deux côtés se répondent. Des arbres blancs pleurent sur les gradins, ceux qui ont passé
regardent descendre la ligne, et l'escalier mène à une porte derrière laquelle il fait jour."""
import numpy as np
from atelier import Scene, Shape, arch, noise, spline, step, unit
from kit import candle, cloth, weeping

H = 19.2; F_ = -17.6
s = Scene("rive", 177, high=H, cell=0.125, left=[(3.7, F_), (5.2, -13.0), (6.4, -8.6), (7.4, -4.2)], right=[(3.7, F_), (5.2, -13.0), (6.4, -8.6), (7.4, -4.2)], back=[(4.4, F_), (15.0, -13.0), (17.0, -8.6), (19.0, -4.2)], out=(9.4, 9.4, 40.0),
          warp=0.22, rough=0.16, fine=0.03, bed=0.0, soft=0.20, join=0.35, hang=0.25, bump=0.12, slope=0.05, floor=0.10)
r = s.r; s.blocks()
for k in range(3):
    s.shapes["pleureur_%d" % k] = weeping(1770 + k, 3.6)
for k in range(2):
    s.shapes["cierge_%d" % k] = candle(1780 + k); s.shapes["drap_%d" % k] = cloth(1790 + k, 1.6, 2.6)
GATE = np.array([0.0, F_ + 1.55, -10.2])
s.lamp(GATE + [0, 2.6, 0.9], 1.6, 15.0, "pale", 5.0, 4.4, 1); s.lamp(GATE + [0, 5.0, 3.0], 1.0, 13.0, "pale", 1.8, 0.0, 1)
TREES = [(-7.6, -2.4, -13.0, 4.0), (7.6, -2.4, -13.0, 4.0), (-8.8, -4.8, -8.6, 3.9), (8.8, -4.8, -8.6, 3.9), (-9.8, -3.6, -4.2, 2.7), (9.8, -3.6, -4.2, 2.7), (-9.6, -8.0, -13.0, 4.2), (9.6, -8.0, -13.0, 4.2)]
CANDLES = []
for y in (-13.0, -8.6, -4.2):
    for side in (-1, 1):
        for z in np.arange(3.4, -9.0, -1.05):
            x = s.edge_x(side, y - 0.25, z); CANDLES.append(np.array([x + side * 0.40, y, z]))
for k in range(5):
    for side in (-1, 1):
        CANDLES.append(np.array([side * (4.9 + 0.10 * k), F_, -5.8 + k * 1.9]))
SET = []
for q in CANDLES:
    g = float(s.vol.ground(q[0], q[2], q[1] + 0.9, q[1] - 0.9))
    if np.isfinite(g):
        SET.append(np.array([q[0], g, q[2]])); s.lamp(SET[-1] + [0, 0.55, 0.05], 0.40, 2.6, "pale", 0.0, 0.38, 3)
for x, y, z in ((-6.6, -10.6, -2.0), (6.6, -10.6, -2.0), (-7.4, -6.4, -3.0), (7.4, -6.4, -3.0), (-8.0, -2.8, -2.6), (8.0, -2.8, -2.6)):
    s.lamp((x, y, z), 0.6, 6.0, "pale", 1.0, 0.0, 1)
s.more.update({"teinte": "pale", "force": 1.3, "clarte": 0.70, "battement": 1, "poussieres": [110, 0.10, 0.8, "pale"], "porte": [0.0, round(float(GATE[1] + 2.7), 2), -10.0]})
s.solid["sol"] = ["marbre", "marbre", 5.0, 0.0, False, 0.0, 0.0]; s.solid["bloc"] = ["marbre", "marbre", 3.0, 0.0, False, 0.06, 0.0]; s.solid["troncs"] = ["ivoire", "marbre", 1.4, 0.0, True, 0.0, 0.0]
s.sol(moss=0.0, swell=0.012)
s.spots()

wood = Shape(); TIPS = []
for i, (x, z, y, h) in enumerate(TREES):
    g = float(s.vol.ground(x, z, y + 1.4, y - 1.4)); at = np.array([x, g, z]); side = np.sign(x); m = 16; u = np.linspace(0, 1, m)
    path = spline([at - [0, 0.5, 0], at + [side * 0.10, h * 0.3, 0], at + [-side * 0.10, h * 0.62, 0.05], at + [-side * 0.45, h * 0.92, 0.1]], m); s.limb(wood, path, 0.30 * (1 - 0.55 * u + 0.6 * np.exp(-u * 12)), 14, 0.20, i, 0.0, 1.4)
    for k in range(7):   # des branches qui montent, puis retombent
        a = k * 0.9 + 0.3; j = int(m * (0.55 + 0.06 * k)); d = np.array([np.cos(a), 0, np.sin(a) * 0.8]); L = h * (0.26 + 0.05 * (k % 3)); b = spline([path[j], path[j] + d * L * 0.4 + [0, L * 0.40, 0], path[j] + d * L * 0.9 + [0, L * 0.42, 0], path[j] + d * L * 1.2 + [0, L * 0.12, 0]], 14)
        s.limb(wood, b, np.linspace(0.11, 0.022, 14), 7, 0.12, k, 0.0, 0.9)
        for q in (b[5], b[8], b[11], b[13]):
            TIPS.append((q, min(q[1] - g, 3.6)))
s.shapes["troncs"] = wood
for q, drop in TIPS:
    s.put("pleureur_%d" % r.integers(3), q, r.random() * 6.28, r.uniform(0.75, 1.0) * np.clip(drop / 3.2, 0.45, 1.05))
for q in SET:
    s.put("cierge_%d" % r.integers(2), q, r.random() * 6.28, r.uniform(0.8, 1.15))
for y in (-13.0, -8.6, -4.2):
    for side in (-1, 1):
        s.coping(side, y, 4.2, -10.0, (0.36, 0.12, 0.55), 0.10)
# L'escalier et la porte.
for k in range(6):
    w = 5.4 - 0.55 * k; y = F_ + 0.13 + 0.26 * k; z = GATE[2] + 3.1 - 0.62 * k
    n = 5
    for j in range(n):
        s.put("bloc_%d" % r.integers(4), (-w + (j + 0.5) * 2 * w / n, y, z - 0.6), 0.0, box=(w / n * 0.985, 0.13, 1.0))
s.thing("portail", GATE + [0, 0.05, 0], 0.0, 2.1)
for side in (-1, 1):
    for k in range(9):
        t = 1 - 0.018 * k; s.put("bloc_%d" % (k % 4), (side * 4.35, GATE[1] - 1.1 + 0.56 * k, GATE[2]), 0.02 * k, box=(0.52 * t, 0.27, 0.52 * t))
arch(s, (0, GATE[1] + 3.75, GATE[2]), 3.95, 0.5, 0, np.pi, 0.36, 0.45, seed=3)
for i, (x, z, t) in enumerate(((5.6, -5.0, 1.9), (6.4, -8.0, 2.4), (7.4, -11.4, 3.0), (9.4, -15.0, 3.6))):   # l'allée de pierres levées
    for side in (-1, 1):
        s.thing("pierre_levee_%d" % (i % 3), (side * x, s.y(side * x, z, F_ + 1.5) - 0.05, z), -side * 0.5, t)
for side in (-1, 1):   # deux voiles, de part et d'autre du passage
    for z in (-3.4, -5.6):
        x = side * 4.7; s.put("drap_%d" % (0 if side < 0 else 1), (x, -1.55, z), side * 0.35, 1.15)
s.more["noyes"] = [[round(side * x, 2), round(float(s.vol.ground(side * x, z, y + 1.2, y - 1.2)), 2), z] for x, z, y in ((7.0, -5.2, -13.0), (7.2, 0.2, -13.0), (8.4, -6.0, -8.6), (8.4, -0.6, -8.6), (9.4, -1.2, -4.2)) for side in (-1, 1)]
s.more["yeux"] = [[0.0, round(float(GATE[1] + 9.0), 2), -10.6, 3.4, True, 0.0]] + [[side * 6.9, y, z, t, False, side * 0.12] for y, z, t in ((-11.2, -6.4, 0.9), (-6.8, -7.0, 1.1), (-3.0, -7.4, 0.9)) for side in (-1, 1)]
s.more["noyes"] = [q for q in s.more["noyes"] if np.isfinite(q[1])]
s.write()
