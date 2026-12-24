"""Zone 3 de l'Étang, Les Barques noyées : un petit port au fond de l'eau, dont les fanaux brûlent encore. (Voir atelier.py.)

Un quai de pierre à droite, une grève de sable à gauche. Les barques ont coulé à leur place : posées sur la quille, un peu
penchées, à demi ensablées, encore attachées à leurs pieux. Une grande épave barre le fond."""
import numpy as np
from atelier import Scene, Shape, noise, rgb, spline, step, tube, unit
from kit import chain, curtain, mussel, ribbons, snail

s = Scene("barques", 21, left=[(3.9, -8.2), (5.6, -6.2)], right=[(4.2, -8.0), (5.9, -5.6)], back=[(5.6, -8.4), (8.8, -6.8)],
          warp=0.6, bed=0.22, soft=0.35, join=0.7, hang=0.7, bump=0.26, floor=0.07)
r = s.r; s.blocks()
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k)
    s.shapes["vallisnerie_%d" % k] = ribbons(220 + k, 24, 1.4, 0.020, [('3a4428', '4d5f36', '7c8a50'), ('3a4428', '56643a', '8d9458')])
s.shapes["moule"], s.shapes["limnee"] = mussel(), snail()
# Fanaux : pieux à lanterne sur le quai et la grève, plus ceux des barques.
POSTS = [(-6.6, -2.2), (6.5, -1.0), (7.0, -6.4), (-7.6, -8.4)]
BOATS = [("barque_bleue", -7.7, -4.6, 0.55, 1.45, 0.16), ("barque_rouge", 8.6, -3.6, -0.25, 1.4, -0.10), ("barque_retournee", -6.2, 1.4, 1.2, 1.25, 0.0),
         ("barque_bleue", 4.8, -11.0, 1.0, 1.4, 0.14), ("barque_rouge", -9.8, -12.6, -0.6, 1.4, -0.16), ("barque_bleue", 11.4, -14.5, 0.5, 1.4, 0.1), ("barque_rouge", 1.2, -19.5, 1.4, 1.5, 0.12), ("barque_bleue", -8.8, -20.0, 0.9, 1.5, -0.1)]
for i, (x, z) in enumerate(POSTS):
    s.lamp((x, s.y(x, z) + 1.80, z + 0.50), 1.3, 5.2, "lampe", 1.6 if z > -7 else 0.0, 1.0, 3)
MASTS = []
for i, (kind, x, z, yaw, size, tilt) in enumerate(BOATS):   # un mât court à la proue, son fanal au bout
    if kind == "barque_retournee":
        continue
    g = s.y(x, z); d = np.array([np.sin(yaw), 0, np.cos(yaw)]); foot = np.array([x, g + 0.25 * size, z]) + d * 1.15 * size; top = foot + [-tilt * 1.2, 1.75, 0]; tip = top + unit(np.array([-np.sign(x), 0, 0.5])) * 0.45 + [0, 0.05, 0]
    MASTS.append((foot, top, tip)); s.more.setdefault("balance", []).append(["lanterne", *[round(float(v), 2) for v in tip - [0, 0.03, 0]], 0.0, 1.25, 0.10])
    s.lamp(tip - [0, 0.42, -0.12], 1.15, 4.4, "lampe", 1.1 if z > -6 else 0.0, 0.8 if z > -8 else 1.2, 3)
for i in range(16):   # au loin, le port continue
    s.lamp((r.uniform(-15, 15), r.uniform(-6.0, -4.2), r.uniform(-25, -15)), 0.6, 3.0, "lampe", 0.0, r.uniform(0.5, 0.9), 3)
s.more.update({"teinte": "lampe", "force": 2.1, "clarte": 0.62, "battement": 3})
s.solid["sol"] = ["glaise", "sable", 5.0, 0.5, False, 0.0, 0.0]
s.sol(moss=0.28)
s.spots()

wood = Shape(); rope = Shape(); hemp = np.array([*rgb('9c8558'), 0.0])
for x, z in POSTS:
    s.thing("poteau_lanterne", (x, s.y(x, z) - 0.15, z), 0.0 + np.pi, 1.08)
for foot, top, tip in MASTS:
    s.limb(wood, spline([foot, (foot + top) / 2, top, tip], 14), np.linspace(0.055, 0.028, 14), 7, 0.06, 2)
for kind, x, z, yaw, size, tilt in BOATS:
    g = s.y(x, z); s.thing(kind, (x, g - (0.10 if kind == "barque_retournee" else 0.02), z), yaw, size, tilt)
# La grande épave du fond, couchée en travers, ses membrures debout.
x, z = -2.4, -12.2; s.thing("epave", (x, s.y(x, z) - 0.25, z), 1.25, 2.5, 0.10)
# Le quai : son mur suit le bord de la terrasse, avec une échelle, des bittes et des marchandises.
s.coping(1, -5.6, 3.0, -9.5, (0.50, 0.16, 0.34)); s.coping(1, -5.95, 3.0, -9.0, (0.42, 0.18, 0.40), 0.02)
for z in (1.6, -2.6, -5.0):
    x = s.edge_x(1, -5.9, z) + 0.75; g = s.y(x, z)
    s.limb(wood, spline([[x, g - 0.5, z], [x, g + 0.3, z], [x + 0.02, g + 0.75, z]], 6), np.array([0.15, 0.15, 0.14, 0.15, 0.17, 0.14]), 10, 0.08, 3)
ex = s.edge_x(1, -6.8, -4.0); s.thing("echelle", (ex - 0.35, s.y(ex - 0.6, -4.0, -6.2) - 0.1, -4.0), np.pi / 2, 0.95)
for id_, x, z, yaw, size in (("caisses", 8.0, 0.4, 0.3, 1.1), ("tonneaux", 9.0, -6.0, 1.2, 1.1), ("seaux", 7.3, -3.3, 0.5, 1.1), ("paniers", 7.0, -8.0, 0.2, 1.2), ("nasses", -5.6, -5.8, 0.6, 1.0), ("filets_perches", -8.6, -1.4, 0.5, 1.0)):
    s.thing(id_, (x, s.y(x, z) - 0.04, z), yaw, size)
x, z = -4.6, -2.6; s.thing("ancre", (x, s.y(x, z) - 0.12, z), 0.7, 1.0, 0.15)
# Amarres : des barques à leurs pieux, et la chaîne de l'ancre.
for (a, b) in (((-7.7, -4.6), POSTS[0]), ((8.6, -3.6), POSTS[1])):
    A = np.array([a[0], s.y(*a) + 0.95, a[1] + 1.8]); B = np.array([b[0], s.y(*b) + 0.7, b[1]])
    tube(rope, spline([A, (A + B) / 2 - [0, 0.45, 0], B], 14), 0.032, 6, hemp)
A = np.array([-4.6, s.y(-4.6, -2.6) + 0.35, -2.4]); B = np.array([-7.0, s.y(-7.0, -3.4) + 0.75, -3.4]); m = (A + B) / 2; chain(rope, [A, [m[0], s.y(m[0], m[2]) + 0.08, m[2]], B], 0.065)
s.shapes["cordes"] = rope; s.shapes["bois"] = wood
s.rocks(14, 70, (0.22, 0.6))
for i in s.scatter(s.flat * s.clear * s.close * (s.Q[:, 0] < 4), 46, 0.45, 0.92, 0.35, 2):
    s.put("vallisnerie_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.6, 1.2), unit(s.N[i] * 0.4 + [0, 1, 0]))
for i in s.scatter(s.flat * step(-11, -8, s.Q[:, 2]), 40, 0.22, 0.95, 0.7, 6):
    s.put("moule", s.Q[i] - s.N[i] * 0.02, r.random() * 6.28, r.uniform(0.9, 1.6), unit(s.N[i] + r.normal(size=3) * 0.35))
for i in s.scatter(s.flat * step(-9, -6, s.Q[:, 2]), 16, 0.5, 0.5, 0.5, 7):
    s.put("limnee", s.Q[i], r.random() * 6.28, r.uniform(0.8, 1.5), unit(s.N[i] + r.normal(size=3) * 0.7))
lip = s.p[(s.n[:, 1] < 0.0) & (s.n[:, 1] > -0.7) & (s.p[:, 1] < -2.5) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:26]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.7, 1.3))
s.write()
