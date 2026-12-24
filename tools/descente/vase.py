"""Zone 2 de l'Étang, La Vase : une forêt noyée, debout dans la boue, que des champignons éclairent. (Voir atelier.py.)

Des arbres morts tiennent encore par leurs racines ; ce qui est tombé d'en haut s'est enfoncé dans la vase. Les champignons
poussent là où le bois pourrit : au pied des troncs, sur les souches, sous les bords."""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, unit
from kit import curtain, mushroom, mussel

s = Scene("vase", 12, left=[(3.4, -7.9), (5.0, -4.3)], right=[(3.9, -7.0), (6.4, -5.2)], back=[(5.0, -8.0), (7.6, -5.4)],
          warp=0.9, bed=0.10, soft=0.60, join=0.95, hang=0.75, bump=0.42, slope=0.14, floor=0.07)
r = s.r
for k in range(4):
    s.shapes["champignon_%d" % k] = mushroom(300 + k)
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k)
s.shapes["moule"] = mussel()

# Les arbres : un grand à gauche, un cassé à droite, le reste de la forêt derrière.
TREES = [(-7.4, -4.6, 6.6, 0.44, (1.0, 0.2)), (7.9, -6.2, 5.6, 0.36, (-0.9, 0.3)), (-3.6, -10.4, 7.4, 0.42, (0.4, 0)), (3.4, -12.6, 7.6, 0.46, (-0.5, 0)), (9.8, -11.5, 6.8, 0.4, (-0.4, 0)),
         (-10.6, -12.5, 7.0, 0.44, (0.6, 0)), (0.2, -17.0, 8.0, 0.5, (0.2, 0)), (-6.4, -18.0, 8.0, 0.5, (0.3, 0)), (7.6, -18.5, 8.0, 0.5, (-0.4, 0))]
FEET = [np.array([x, s.y(x, z), z]) for x, z, *_ in TREES]
STUMPS = [np.array([x, s.y(x, z), z]) for x, z in ((5.9, -2.0), (-5.7, -0.6), (-1.4, -8.2))]
# Bouquets de champignons : (pied, rayon du bouquet, taille, nombre).
groups = [(FEET[0], 0.9, 1.15, 9), (FEET[1], 0.8, 0.95, 8), (FEET[2], 0.9, 1.3, 7), (FEET[3], 0.9, 1.3, 7), (FEET[4], 0.8, 1.1, 5), (FEET[5], 0.8, 1.1, 5), (FEET[6], 1.0, 1.5, 6),
          (np.array([6.7, s.y(6.7, -3.3), -3.3]), 1.0, 2.1, 6), (np.array([-5.4, s.y(-5.4, -2.6), -2.6]), 0.8, 1.0, 7), (np.array([4.6, s.y(4.6, -5.6), -5.6]), 0.7, 0.8, 7),
          (np.array([-4.2, s.y(-4.2, -5.4), -5.4]), 0.7, 0.8, 7), (np.array([1.6, s.y(1.6, -9.0), -9.0]), 0.8, 1.0, 6), (np.array([7.6, s.y(7.6, 0.6), 0.6]), 0.7, 0.9, 6)]
for at, rad, size, n in groups:
    s.lamp(at + [0, 0.75 * size, 0.5], 1.15, 2.6 + 1.6 * size, energy=0.9 if at[2] > -7 else 0.0, halo=0.9 + 0.5 * size, beat=1)
s.more["poussieres"] = [90, 0.10, 0.5]
s.more.update({"force": 1.9, "clarte": 0.55})
s.solid["sol"] = ["boue", "boue", 5.0, 0.55, False, 0.0, 0.0]
s.sol(moss=0.30)
s.spots()

wood = Shape()
for i, ((x, z, h, r0, lean), at) in enumerate(zip(TREES, FEET)):
    s.tree(wood, at, h, r0, 40 + i, lean, 8 if i < 2 else 6)
log = [np.array([8.6, s.y(8.6, -1.2) + 0.30, -1.2]), np.array([5.2, s.y(5.2, 0.3) + 0.22, 0.3])]   # tronc couché, à demi enfoncé
s.limb(wood, spline([log[0], (log[0] + log[1]) / 2 + [0, 0.12, 0], log[1]], 14), np.linspace(0.40, 0.26, 14), 14, 0.22, 5)
s.shapes["bois"] = wood
for at in STUMPS:
    s.thing("souche_%d" % r.integers(2), at - [0, 0.12, 0], r.random() * 6.28, 1.5)

taken = []
for at, rad, size, n in groups:
    if not np.isfinite(at[1]):
        continue
    for k in range(n):
        a = k * 2.4 + r.random(); d = rad * (0.35 + 0.65 * k / n); x, z = at[0] + np.cos(a) * d, at[2] + np.sin(a) * d * 0.8; g = s.y(x, z, at[1] + 1.2)
        if np.isfinite(g):
            t = size * (1.0 - 0.72 * k / n) * r.uniform(0.85, 1.15); taken.append((x, g, z))
            s.put("champignon_%d" % r.integers(4), (x, g, z), r.random() * 6.28, t, unit(np.array([np.cos(a) * 0.22, 1, np.sin(a) * 0.22])))
for path_at in (0, 1):   # et le long des troncs
    x, z, h, r0, lean = TREES[path_at]
    for k in range(9):
        v = 0.12 + 0.07 * k; a = r.uniform(0.2, 2.9); q = FEET[path_at] + [lean[0] * v * 0.6 + np.cos(a) * r0 * 0.8, h * v, np.sin(a) * r0 * 0.8]
        s.put("champignon_%d" % r.integers(4), q, a, r.uniform(0.22, 0.46), unit(np.array([np.cos(a) * 0.9, 0.7, np.sin(a) * 0.9])))
for i in s.scatter(s.flat * s.close, 60, 0.35, 0.9, 0.5, 9, list(taken)):   # petits, un peu partout
    s.put("champignon_%d" % r.integers(4), s.Q[i], r.random() * 6.28, r.uniform(0.12, 0.30), unit(s.N[i] + r.normal(size=3) * 0.2))
s.rocks(12, 50, (0.25, 0.6))
for i in s.scatter(s.flat * step(-11, -8, s.Q[:, 2]), 34, 0.24, 0.95, 0.7, 6):
    s.put("moule", s.Q[i] - s.N[i] * 0.02, r.random() * 6.28, r.uniform(1.0, 1.8), unit(s.N[i] + r.normal(size=3) * 0.35))
lip = s.p[(s.n[:, 1] < 0.0) & (s.n[:, 1] > -0.7) & (s.p[:, 1] < -2.5) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:34]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.8, 1.6))
# Ce qui est tombé d'en haut s'enfonce, droit ou à peine penché.
x, z = -6.9, 1.2; s.thing("charrette", (x, s.y(x, z) - 0.42, z), 0.9, 1.0, 0.10, 0.12)
x, z = 5.6, -8.0; s.thing("tonneau", (x, s.y(x, z) - 0.25, z), 0.4, 1.3, 0.18)
x, z = 4.7, -0.9; s.thing("caisse", (x, s.y(x, z) - 0.22, z), 0.5, 1.0, 0.12)
s.write()
