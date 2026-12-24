"""Zone 12 de la Rivière, Le Miroir : tout y est en double, sauf nous. (Voir atelier.py.)

La gauche est l'image exacte de la droite. Des miroirs en rang ; dans chacun, quelqu'un debout, là où il n'y a personne.
Devant l'un d'eux, il y a quelqu'un, et le miroir est vide."""
import numpy as np
from atelier import Scene, Shape, spline, step, unit
from kit import ball, candle, mirror, weeping

L = [(3.7, -8.5), (5.4, -7.0), (7.2, -5.5)]
s = Scene("miroir", 359, left=L, right=L, back=[(5.2, -8.5), (7.6, -7.0), (10.4, -5.5)], warp=0.0, rough=0.0, fine=0.02, bed=0.0, soft=0.12, join=0.2, hang=0.10, bump=0.0, slope=0.0, floor=0.14)
r = s.r; s.blocks()
for k in range(3):
    s.shapes["glace_%d" % k] = mirror(2200 + k)
s.shapes["vide_0"] = mirror(2207, False); s.shapes["cierge_0"] = candle(2210); s.shapes["perle_0"] = ball(2, ('a9b4c6', 'e8f0ff', 'ffffff'), 0.7)
for k in range(2):
    s.shapes["pleureur_%d" % k] = weeping(1770 + k, 2.6)
ROW = [(4.7, -2.2, 2.5), (4.9, -5.0, 2.5), (6.4, -0.4, 2.8), (6.6, -3.6, 2.9), (6.6, -7.2, 3.0), (8.6, -2.0, 3.1), (8.8, -5.6, 3.2), (4.0, -8.6, 2.8), (9.2, -9.6, 3.6), (5.6, -11.2, 3.6), (2.4, -12.2, 3.9), (12.0, -13.4, 4.2), (7.6, -15.6, 4.6)]
MID = np.array([0.0, s.y(0.0, -14.6), -14.6])
for x, z, t in ROW:
    for side in (-1, 1):
        g = s.y(side * x, z); s.lamp((side * x * 0.96, g + 0.55 * t, z + 0.55), 1.0, 3.0 + t * 0.7, "pale", 0.9 if z > -9 and t < 2.95 else 0.0, 0.0, 1)
s.lamp(MID + [0, 3.4, 1.0], 1.5, 9.0, "pale", 2.0, 0.0, 1)
CANDLES = [np.array([side * x, s.y(side * x, z), z]) for x in (4.15, 5.95, 7.8) for z in np.arange(2.8, -8.0, -1.8) for side in (-1, 1)]
for q in CANDLES:
    s.lamp(q + [0, 0.5, 0.05], 0.45, 2.4, "pale", 0.0, 0.34, 3)
s.more.update({"teinte": "pale", "force": 1.25, "clarte": 0.85, "poussieres": [70, 0.05, 0.3, "pale"]})
s.solid["sol"] = ["marbre", "marbre", 5.0, 0.0, False, 0.0, 0.0]; s.solid["bloc"] = ["marbre", "marbre", 3.0, 0.0, False, 0.05, 0.0]; s.solid["troncs"] = ["ivoire", "marbre", 1.4, 0.0, True, 0.0, 0.0]
s.alive["glace"] = s.alive["vide"] = [0.0, 0.0, 0.85, True]; s.alive["pleureur"] = [0.30, 1.0, 0.16, False]
s.sol(moss=0.0, swell=0.0)
s.spots()
for i, (x, z, t) in enumerate(ROW):   # chaque miroir regarde la ligne ; le septième à gauche est vide
    yaw = np.arctan2(-x, 7.0 - z)
    for side in (-1, 1):
        s.put("vide_0" if i == 3 and side < 0 else "glace_%d" % (i % 3), (side * x, s.y(side * x, z), z), -yaw * side, t, light=(1, 1))
s.put("glace_1", MID, 0.0, 6.0, light=(1, 1))
for q in CANDLES:
    s.put("cierge_0", q, 0.0, 0.8)
def block_line(y, x0, z0, z1):   # pierres de rive, les mêmes des deux côtés
    z = z0
    while z > z1:
        half = 0.52; x = abs(s.edge_x(1, y - 0.25, z - half)); g = s.y(x + 0.4, z - half, y + 1.0)
        for side in (-1, 1):
            s.put("bloc_0", (side * (x + 0.24), g + 0.07, z - half), 0.0, box=(0.36, 0.12, half * 0.97), tone=0.5)
        z -= half * 2 + 0.02
for (x, y) in L:
    block_line(y, x, 4.2, -9.0)
wood = Shape()
for x, z, h in ((8.0, -8.0, 3.7), (10.4, -4.0, 3.2), (4.2, -17.0, 4.2)):   # deux par deux, le même arbre
    for side in (-1, 1):
        rr = np.random.default_rng(int(x * 10)); g = s.y(side * x, z); at = np.array([x, g, z]); m = 14; u = np.linspace(0, 1, m); f = np.array([side, 1, 1.0])
        path = spline([at - [0, 0.4, 0], at + [0.10, h * 0.4, 0], at + [-0.30, h * 0.92, 0.1]], m); s.limb(wood, path * f, 0.22 * (1 - 0.5 * u + 0.6 * np.exp(-u * 12)), 12, 0.0, 3, 0.0, 1.4)
        for k in range(8):
            a = k * 0.8; d = np.array([np.cos(a), 0, np.sin(a)]); q = path[-1 - k % 4]; b = spline([q, q + d * 0.8 + [0, 0.5, 0], q + d * 1.5 + [0, 0.2, 0]], 10); s.limb(wood, b * f, np.linspace(0.08, 0.02, 10), 6, 0.0, k, 0.0, 0.9)
            for j in (4, 7, 9):
                s.put("pleureur_%d" % (k % 2), b[j] * f, side * rr.random() * 3.1, rr.uniform(0.7, 0.95))
s.shapes["troncs"] = wood
for k in range(24):   # et des perles d'air, immobiles, par paires
    x, y, z = r.uniform(2.6, 8), r.uniform(-7.5, -2.2), r.uniform(-9, 0); t = r.uniform(0.03, 0.09)
    for side in (-1, 1):
        s.put("perle_0", (side * x, y, z), 0.0, t, light=(1, 1))
x, z = -5.7, -2.5; s.more["noyes"] = [[x, round(s.y(x, z), 2), z]]
s.write()
