"""Zone 1 de la Rivière, Le Courant : le lit d'une rivière vu en coupe. L'eau va vers la droite, et tout le dit. (Voir atelier.py.)

Un lit de galets entre deux berges, de gros blocs, un tronc coincé en travers. Les herbes se couchent dans le courant ; une
barrière de pieux et de filets barre le fond ; une barque tire sur son amarre, vers l'aval."""
import numpy as np
from atelier import Scene, Shape, noise, rgb, rock, spline, step, tube, unit
from kit import curtain, dead_leaf, mussel, ribbons, snail

s = Scene("courant", 101, first=True, covers=[(-2.9, -4.4, 2.2, 0.8, 2.6)], left=[(3.7, -7.8), (5.4, -4.0)], right=[(3.9, -7.2), (5.9, -5.0)], back=[(5.0, -7.8), (8.6, -5.2)], out=(8.6, 9.2, 60.0),
          warp=0.85, rough=0.45, bed=0.20, soft=0.45, join=0.75, hang=0.8, bump=0.36)
r = s.r; TOP = 2.6
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k); s.shapes["feuille_%d" % k] = dead_leaf(260 + k, k == 0)
    s.shapes["renoncule_%d" % k] = ribbons(1010 + k, 30, 3.0, 0.017, [('2f4426', '4a6a34', '86a04e'), ('2f4426', '3f6238', '6f9450')], 0.25)
    s.shapes["vallisnerie_%d" % k] = ribbons(1020 + k, 22, 1.3, 0.022, [('3a4a2a', '4c6c38', '8aa052'), ('3a4a2a', '5a7440', '98a85a')])
s.shapes["moule"], s.shapes["limnee"] = mussel(), snail()
s.alive["renoncule"] = [0.40, 1.0, 0.0, False]
s.solid["sol"] = ["glaise", "gravier", 4.2, 0.55, False, 0.0, 0.0]
s.more["clarte"] = 0.85
s.sol(moss=0.24)
s.spots(20000)

# De gros blocs, polis, posés au bord des marches ; le tronc s'est coincé entre deux d'entre eux.
for k in range(3):
    q, t = rock(1030 + k, 4, 0.72, 12); s.shapes["rocher_%d" % k] = Shape().add(q, t, (1, 1, 0.6, 0.5))
s.solid["rocher"] = ["caillou", "caillou", 2.4, 0.85, False, 0.10, 0.0]
for x, z, t in ((-6.9, -1.8, 1.05), (-5.6, -7.4, 1.25), (6.9, -3.6, 1.35), (8.6, -7.6, 1.6), (0.8, -10.8, 1.3), (-10.0, -9.8, 1.7), (4.6, -13.6, 1.5), (-3.2, -15.0, 1.6), (7.0, 1.6, 0.8), (-7.8, 2.4, 0.9), (11.4, -13.0, 1.8)):
    s.put("rocher_%d" % r.integers(3), (x, s.y(x, z) + t * 0.28, z), r.random() * 6.28, t, unit(np.array([0, 1, 0]) + r.normal(size=3) * 0.12))
wood, rope = Shape(), Shape(); hemp = np.array([*rgb('9c8558'), 0.0])
A = np.array([-7.4, s.y(-7.4, -6.6) + 1.1, -6.8]); B = np.array([1.6, s.y(1.6, -9.4) + 1.5, -9.8]); path = spline([A, A * 0.6 + B * 0.4 + [0, 0.35, 0], B, B + [2.4, 0.5, -0.6]], 40); u = np.linspace(0, 1, 40)
s.limb(wood, path, 0.46 * (1 - u * 0.55), 16, 0.20, 3, 0.8, 1.6)
for k in range(7):
    i = 5 + k * 5; d = unit(np.array([0.8, r.uniform(0.2, 0.9), r.normal() * 0.5])); L = r.uniform(0.7, 1.8); b = spline([path[i], path[i] + d * L * 0.5, path[i] + d * L + [0.3, 0.1, 0]], 10); s.limb(wood, b, np.linspace(0.12, 0.02, 10), 7, 0.14, k, 0.7)
# La barrière : des pieux battus en ligne dans le lit, un filet tendu entre eux.
for k in range(9):
    x = 2.0 + k * 1.25; z = -7.6 - 0.16 * k; g = s.y(x, z)
    s.limb(wood, spline([[x, g - 0.6, z], [x + 0.03, g + 1.2, z], [x + 0.10, g + 2.3 + r.normal() * 0.15, z]], 8), np.array([0.10, 0.10, 0.10, 0.095, 0.09, 0.085, 0.08, 0.05]), 8, 0.08, k, 0.7)
for k in range(3):
    x = 3.9 + k * 3.75; z = -7.75 - 0.5 * k; s.thing("filets_perches", (x, s.y(x, z) - 0.05, z), -0.12, 0.96)
x, z = 5.9, -5.9; s.thing("nasses", (x, s.y(x, z) - 0.03, z), 0.15, 1.05); x, z = -6.3, 0.6; s.thing("nasses", (x, s.y(x, z) - 0.03, z), 0.25, 0.95)
# La barque, retenue par l'avant : elle s'est rangée dans le courant.
x, z = -7.0, -4.4; g = s.y(x, z); s.limb(wood, spline([[x, g - 0.6, z], [x, 0, z], [x + 0.05, TOP + 0.7, z]], 12), np.full(12, 0.16), 12, 0.08, 4, 0.8)
s.thing("barque_bleue", (-2.9, TOP - 0.28, -4.4), -np.pi / 2, 1.25); tube(rope, spline([[-6.95, TOP - 0.45, -4.4], [-6.0, TOP - 0.62, -4.4], [-5.1, TOP - 0.05, -4.4]], 14), 0.034, 6, hemp)
for k in range(4):
    a = np.linspace(0, 2 * np.pi, 15); tube(rope, np.stack([-7.0 + np.cos(a) * 0.19, TOP - 0.50 + k * 0.06 + a * 0.006, -4.4 + np.sin(a) * 0.19], 1), 0.032, 6, hemp)
s.shapes["bois"], s.shapes["cordes"] = wood, rope
taken = []
for i in s.scatter(s.flat * s.clear * s.close, 52, 0.8, 0.85, 0.30, 1, taken):
    s.put("renoncule_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.6, 1.15))
for i in s.scatter(s.flat * s.clear * s.close, 90, 0.42, 0.9, 0.35, 2, taken):
    s.put("vallisnerie_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.6, 1.2), unit(s.N[i] * 0.4 + [0, 1, 0]))
s.rocks(36, 150, (0.25, 0.7))
for i in s.scatter(s.flat * step(-12, -8, s.Q[:, 2]), 34, 0.22, 0.95, 0.7, 6):
    s.put("moule", s.Q[i] - s.N[i] * 0.02, r.random() * 6.28, r.uniform(0.9, 1.6), unit(s.N[i] + r.normal(size=3) * 0.35))
for i in s.scatter(step(0.3, 0.6, s.N[:, 1]) * step(-10, -6, s.Q[:, 2]), 22, 0.5, 0.5, 0.5, 7):
    s.put("limnee", s.Q[i], r.random() * 6.28, r.uniform(0.8, 1.5), unit(s.N[i] + r.normal(size=3) * 0.8))
for i in s.scatter(s.flat * step(-13, -9, s.Q[:, 2]), 150, 0.12, 0.9, 0.55, 8):
    s.put("feuille_%d" % r.integers(2), s.Q[i] + s.N[i] * 0.012, r.random() * 6.28, r.uniform(0.7, 1.4), unit(s.N[i] + r.normal(size=3) * 0.18))
lip = s.p[(s.n[:, 1] < 0.1) & (s.n[:, 1] > -0.6) & (s.p[:, 1] > -9) & (s.p[:, 1] < 0) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:30]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.7, 1.2))
s.write()
