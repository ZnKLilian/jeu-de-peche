"""Zone 2 de la Rivière, Le Lavoir englouti : la place où l'on lavait, telle qu'on l'a laissée. (Voir atelier.py.)

Deux quais de pierre descendent en marches vers le bassin. Le lavoir couvert est à gauche ; en face, des fils tendus entre
des perches portent des draps qui luisent et flottent tous dans le même sens. Les lavandières sont à genoux, au bord."""
import numpy as np
from atelier import Scene, Shape, rgb, spline, step, tube, unit
from kit import cloth, curtain, ribbons

s = Scene("lavoir", 113, left=[(3.7, -8.3), (4.7, -7.3), (5.7, -6.3)], right=[(3.9, -8.4), (5.0, -7.3), (6.1, -6.2)], back=[(5.2, -8.4), (6.6, -7.4), (8.2, -6.4)],
          warp=0.38, rough=0.12, fine=0.03, bed=0.0, soft=0.12, join=0.18, hang=0.08, bump=0.08, slope=0.03, floor=0.09)
r = s.r; s.blocks()
for k in range(4):
    s.shapes["drap_%d" % k] = cloth(1130 + k, (1.5, 1.2, 1.7, 1.0)[k], (1.8, 1.5, 1.6, 1.2)[k])
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k); s.shapes["vallisnerie_%d" % k] = ribbons(1020 + k, 22, 1.3, 0.022, [('3a4a3a', '4c6a4c', '8aa078'), ('3a4a3a', '5a7450', '98a884')])
# Les fils : d'une perche à l'autre. Celui du milieu enjambe le bassin, derrière la ligne.
LINES = [((-6.9, -5.9), (7.2, -5.9), 9), ((-9.6, -10.6), (9.6, -10.6), 11), ((6.9, -0.4), (9.6, -5.6), 4), ((-11.0, -16.0), (11.5, -16.0), 12), ((-6.6, 2.2), (-7.4, -1.6), 2)]
ROPES, SHEETS = [], []
for a, b, n in LINES:
    A = np.array([a[0], s.y(*a) + 3.0, a[1]]); B = np.array([b[0], s.y(*b) + 3.0, b[1]]); A[1] = min(A[1], -2.6); B[1] = min(B[1], -2.6); sag = 0.045 * np.linalg.norm(B - A)
    path = spline([A, A * 0.75 + B * 0.25 - [0, sag * 0.75, 0], (A + B) / 2 - [0, sag, 0], A * 0.25 + B * 0.75 - [0, sag * 0.75, 0], B], 60); ROPES.append((path, a, b)); yaw = -np.arctan2(B[2] - A[2], B[0] - A[0])
    for k in range(n):
        q = path[int(60 * (k + 0.75) / (n + 0.5))]
        if abs(q[0]) < 1.0 and q[2] > -7 or r.random() < 0.10:
            continue
        SHEETS.append((q, yaw)); s.lamp(q + [0.2, -0.8, 0.5], 0.85, 3.8, "lueur", 0.9 if q[2] > -7 and k % 3 == 0 else 0.0, 0.0, 1)
s.more.update({"force": 1.25, "clarte": 0.60})
s.alive["drap"] = [0.24, 0.8, 0.30, False]
s.solid["sol"] = ["moellon", "pave", 3.2, 0.55, False, 0.0, 0.0]
s.sol(moss=0.26, swell=0.015)
s.spots()

wood, rope = Shape(), Shape(); hemp = np.array([*rgb('a89468'), 0.0])
for path, a, b in ROPES:
    tube(rope, path, 0.022, 5, hemp)
    for q, end in ((a, path[0]), (b, path[-1])):
        g = s.y(*q); s.limb(wood, spline([[q[0], g - 0.3, q[1]], [q[0] + 0.03, (g + end[1]) / 2, q[1]], [q[0], end[1] + 0.22, q[1]]], 10), np.linspace(0.095, 0.065, 10), 8, 0.08, 2, 0.6)
        s.put("bloc_%d" % r.integers(4), (q[0], g + 0.10, q[1]), 0.2, box=(0.26, 0.14, 0.26))
s.shapes["bois"], s.shapes["cordes"] = wood, rope
for q, yaw in SHEETS:
    s.put("drap_%d" % r.integers(4), q, -yaw + r.normal() * 0.06, r.uniform(0.9, 1.1))
x, z = -9.6, -5.2; s.thing("lavoir", (x, s.y(x, z) + 0.12, z), 0.62, 0.86)
for side, rows in ((-1, (-8.3, -7.3, -6.3)), (1, (-8.4, -7.3, -6.2))):
    for y in rows:
        s.coping(side, y, 4.0, -8.5, (0.40, 0.11, 0.42), 0.12)
# Les lavandières, à genoux sur la marche du bas, tournées vers l'eau, leur seau à côté.
for side, y, z in ((1, -7.3, -2.2), (1, -7.3, -4.6), (-1, -7.3, -0.6), (-1, -7.3, -3.6)):
    x = s.edge_x(side, y - 0.3, z) + side * 0.95; g = s.y(x, z); yaw = side * np.pi / 2
    s.thing("lavandiere", (x, g + 0.05, z), yaw, 1.12); s.thing("lavandiere_bras", (x - side * 0.2, g + 0.92, z), yaw, 1.12); s.thing("seaux", (x + side * 0.1, g, z - 1.0), yaw, 1.0)
for id_, x, z, yaw, size in (("paniers", 7.6, 0.6, 0.4, 1.2), ("paniers", -6.7, -7.6, 1.0, 1.2), ("banc_pierre", 9.0, -7.4, -0.4, 1.0), ("auge", 7.4, -8.4, 0.2, 1.1), ("table", -8.0, 1.4, 0.8, 0.9), ("puits", 5.6, -12.2, 0.3, 0.8)):
    s.thing(id_, (x, s.y(x, z), z), yaw, size)
s.wall((-14.0, s.y(-12, -12.6) - 0.1, -12.6), (1, 0, 0), 5.4, 2.6, seed=3); s.wall((8.8, s.y(10, -12.8) - 0.1, -12.8), (1, 0, 0), 5.4, 2.4, seed=4)
s.rocks(8, 60, (0.18, 0.40))
for i in s.scatter(s.flat * s.clear * s.close, 46, 0.5, 0.92, 0.35, 2):
    s.put("vallisnerie_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.5, 1.0))
lip = s.p[(np.abs(s.n[:, 1]) < 0.5) & (s.p[:, 1] < -6.4) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:26]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.6, 1.0))
s.write()
