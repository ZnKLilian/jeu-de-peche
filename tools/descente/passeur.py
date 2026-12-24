"""Zone 5 de la Rivière, Les Barques du Passeur : sous l'eau, il y a une autre surface, et la flottille y flotte. (Voir atelier.py.)

Les barques sont toutes à la même hauteur, l'avant du même côté, chacune tenue par une chaîne à sa pierre. Elles attendent en
deux files, jusqu'à l'horizon, un fanal à la proue. Le Passeur est debout dans la première ; son ponton est à droite."""
import numpy as np
from atelier import Scene, Shape, noise, rgb, spline, step, tube, unit
from kit import chain, curtain, ribbons

s = Scene("passeur", 151, left=[(3.8, -8.6), (5.6, -7.2)], right=[(4.0, -8.7), (6.0, -6.6)], back=[(5.4, -8.6), (9.4, -7.6)],
          warp=0.65, rough=0.30, bed=0.18, soft=0.40, join=0.75, hang=0.7, bump=0.24, floor=0.08)
r = s.r; s.blocks(); LEVEL = -4.6
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k); s.shapes["vallisnerie_%d" % k] = ribbons(1020 + k, 22, 1.3, 0.022, [('3a4030', '555f3e', '8a8e58'), ('3a4030', '5e6440', '9a9860')])
BOATS = [(-5.4, -3.2, 1.45), (6.4, -5.6, 1.4)] + [(side * (5.6 + 0.10 * k * k * 0.5 + 0.35 * k), -8.6 - 3.6 * k, 1.4) for k in range(5) for side in (-1, 1)] + [(-0.6, -14.0, 1.35), (0.8, -20.5, 1.35)]
MASTS = []
for i, (x, z, size) in enumerate(BOATS):
    y = LEVEL + 0.05 * float(np.sin(i * 2.1)); foot = np.array([x, y + 0.1 * size, z + 1.35 * size]); top = foot + [0, 1.75, 0.10]; tip = top + [(-0.42 if x > 0 else 0.42), 0.06, 0.12]; MASTS.append((foot, top, tip))
    s.more.setdefault("balance", []).append(["lanterne", *[round(float(v), 2) for v in tip - [0, 0.03, 0]], 0.0, 1.25, 0.10])
    s.lamp(tip - [0, 0.42, -0.10], 1.3, 5.5, "lampe", 1.4 if z > -9 else 0.0, 0.85 if z > -9 else 1.35, 3)
for i in range(26):   # et des dizaines d'autres, jusqu'au bout du noir
    s.lamp((r.uniform(-19, 19), LEVEL + 1.3 + r.normal() * 0.12, r.uniform(-40, -25)), 0.0, 1.0, "lampe", 0.0, r.uniform(0.35, 0.8), 3)
jx, jz = 7.6, -0.8; s.lamp((jx - 0.6, LEVEL + 1.95, jz - 0.7), 1.2, 4.8, "lampe", 1.4, 0.8, 3)
s.more.update({"teinte": "lampe", "force": 1.9, "clarte": 0.55, "battement": 3})
s.solid["sol"] = ["glaise", "sable", 5.0, 0.40, False, 0.0, 0.0]
s.sol(moss=0.22)
s.spots()

wood, rope = Shape(), Shape(); hemp = np.array([*rgb('9c8558'), 0.0])
for i, (x, z, size) in enumerate(BOATS):
    y = LEVEL + 0.05 * float(np.sin(i * 2.1)); s.thing("barque_bleue" if i % 2 else "barque_rouge", (x, y, z), r.normal() * 0.05, size, r.normal() * 0.03)
    g = s.y(x, z); foot, top, tip = MASTS[i]; s.limb(wood, spline([foot, (foot + top) / 2, top, tip], 12), np.linspace(0.05, 0.028, 12), 6, 0.05, 2)
    if z > -17:   # la chaîne, tendue droite, jusqu'à sa pierre
        q = np.array([x, y - 0.12 * size, z + 1.5 * size]); g = s.y(x, z + 1.5 * size); chain(rope, [q, (q + [x, g + 0.35, z + 1.5 * size]) / 2, [x, g + 0.35, z + 1.5 * size]], 0.062); s.put("bloc_%d" % (i % 4), (x, g + 0.17, z + 1.5 * size), 0.3 * i, box=(0.42, 0.24, 0.36))
# Le ponton du Passeur : des pieux dans la terrasse, un platelage à la hauteur des barques, sa cloche au bout.
for x in (6.9, 9.4):
    for z in (0.9, -1.4, -3.2):
        g = s.y(x, z); s.limb(wood, spline([[x, g - 0.5, z], [x, (g + LEVEL) / 2, z], [x, LEVEL + 0.35, z]], 8), np.full(8, 0.13), 10, 0.08, 3)
for k in range(9):
    s.thing("planche_%d" % (k % 6), (8.15, LEVEL + 0.08, 1.3 - k * 0.56), r.normal() * 0.03, 1.75)
s.thing("poteau_lanterne", (jx - 0.6, LEVEL + 0.12, jz - 1.15), np.pi, 1.0); s.limb(wood, spline([[9.3, LEVEL, -3.3], [9.3, LEVEL + 2.3, -3.3], [8.9, LEVEL + 2.75, -3.3], [8.3, LEVEL + 2.8, -3.3]], 16), np.linspace(0.10, 0.07, 16), 9, 0.08, 5)
s.more["balance"].append(["cloche", 8.45, round(LEVEL + 2.72, 2), -3.3, 0.3, 0.75, 0.22]); s.thing("sacs", (8.8, LEVEL + 0.12, 0.6), 0.4, 1.0); s.thing("tonneaux", (8.9, LEVEL + 0.12, -0.6), 1.1, 0.9)
tube(rope, spline([[6.95, LEVEL + 0.3, -3.2], [6.7, LEVEL + 0.10, -3.9], [6.4, LEVEL + 0.55, -4.0]], 10), 0.03, 6, hemp)
s.limb(wood, spline([[-4.75, LEVEL - 1.9, -3.0], [-4.95, LEVEL + 0.8, -3.0], [-5.1, LEVEL + 3.0, -3.0]], 12), np.linspace(0.035, 0.028, 12), 6, 0.05, 7)      # la perche
s.shapes["bois"], s.shapes["cordes"] = wood, rope
s.rocks(16, 90, (0.25, 0.7))
for i in s.scatter(s.flat * s.clear * s.close, 60, 0.45, 0.92, 0.35, 2):
    s.put("vallisnerie_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.6, 1.2), unit(s.N[i] * 0.4 + [0, 1, 0]))
lip = s.p[(s.n[:, 1] < 0.0) & (s.n[:, 1] > -0.7) & (s.p[:, 1] < -6.5) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:20]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.7, 1.2))
s.more["noyes"] = [[-5.35, round(LEVEL - 0.45, 2), -3.3], [-6.8, round(s.y(-6.8, -5.4), 2), -5.4]]
s.write()
