"""Zone 3 de la Rivière, Les Roues : un moulin dont on a ôté le toit et la rivière, et qui tourne encore. (Voir atelier.py.)

Le mur du moulin barre le fond. Ses roues y ont leur axe et une chaise de bois qui les porte ; derrière les arches, les
foyers brûlent. Sur les deux quais, ce qu'on y apportait : meules, sacs, bois."""
import numpy as np
from atelier import Scene, Shape, arch, spline, step, unit
from kit import chain, curtain

s = Scene("roues", 127, mouth=5.6, left=[(5.0, -8.4), (6.3, -7.2)], right=[(5.2, -8.6), (6.6, -7.4)], back=[(5.8, -8.5), (7.0, -7.3)],
          warp=0.35, rough=0.12, fine=0.03, bed=0.0, soft=0.12, join=0.18, hang=0.08, bump=0.08, slope=0.03, floor=0.07)
r = s.r; s.blocks(); W = -8.4      # le mur du moulin
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k)
WHEELS = [(-6.6, 1.22, 0.42), (6.9, 1.05, -0.50), (0.2, 0.92, 0.62)]      # x, taille, vitesse
ARCHES = [(-10.6, 1.25), (-2.9, 1.25), (3.5, 1.25), (10.9, 1.25)]         # foyers
for x, rad in ARCHES:
    g = s.y(x, W - 0.2); s.lamp((x, g + 0.75, W - 0.4), 1.9, 7.5, "lueur", 2.2 if abs(x) < 5 else 1.2, 1.5, 3); s.lamp((x, g + 0.6, W + 1.8), 0.8, 5.0, "lueur", 0.0, 0.0, 3)
for x, z in ((-7.6, -1.6), (8.0, -2.6)):
    s.lamp((x, s.y(x, z) + 1.75, z + 0.5), 1.0, 4.4, "lueur", 1.2, 0.8, 3)
for x, y, z in ((-6.4, -5.0, -3.2), (6.6, -5.2, -3.4), (0.2, -5.4, -4.2)):   # le feu éclaire les roues de face
    s.lamp((x, y, z), 0.7, 6.5, "lueur", 2.0, 0.0, 3)
for i in range(8):
    s.lamp((r.uniform(-14, 14), r.uniform(-7, -3.5), r.uniform(-25, -17)), 0.7, 4.0, "lueur", 0.0, r.uniform(0.6, 1.2), 3)
s.more.update({"force": 2.6, "clarte": 0.75, "battement": 3, "poussieres": [110, 0.06, 2.2]})
s.solid["sol"] = ["moellon", "pave", 3.2, 0.45, False, 0.0, 0.0]
s.sol(moss=0.18, swell=0.015)
s.spots()

wood, rope = Shape(), Shape()
# Le mur : plein entre les arches, des foyers dessous, le haut ruiné.
edges = [-15.0] + [v for x, rad in ARCHES for v in (x - rad - 0.15, x + rad + 0.15)] + [15.0]
for k in range(0, len(edges), 2):
    a, b = edges[k], edges[k + 1]; g = min(s.y((a + b) / 2, W), s.y(a, W), s.y(b, W)); s.wall((a, g - 0.2, W), (1, 0, 0), b - a, 5.6, (0.46, 0.22, 0.42), 0.02, 1.2, seed=k)
for x, rad in ARCHES:
    g = s.y(x, W); arch(s, (x, g + 0.55, W), rad, 0.4, 0, np.pi, 0.24, 0.44, seed=int(x * 10) % 97)
    s.wall((x - rad - 0.2, g + 0.55 + rad + 0.42, W), (1, 0, 0), 2 * rad + 0.4, 5.0 - rad - 0.6, (0.46, 0.22, 0.42), 0.02, 1.2, seed=int(x) % 89)
    for q in range(5):
        s.thing("tas_bois", (x, g - 0.05, W - 0.9), 0.1, 0.8) if q == 0 else None
# Les roues : l'axe entre dans le mur ; devant, une chaise de bois le porte.
for x, size, speed in WHEELS:
    z = W + 2.2; y = s.y(x, z) + 2.0 * size + 0.12 if abs(x) > 3 else -4.6
    s.more.setdefault("tourne", []).append(["moulin_roue", x, round(y, 2), z, round(np.pi, 3), size, speed])
    s.limb(wood, spline([[x, y, W - 0.3], [x, y, z], [x, y, z + 1.0]], 8), np.full(8, 0.15 * size), 10, 0.06, 2, 0.4)
    if abs(x) > 3:
        for sx in (-1, 1):
            a = np.array([x + sx * 1.15 * size, s.y(x + sx * 1.15 * size, z + 0.85) - 0.2, z + 0.85]); s.limb(wood, spline([a, (a + [x, y, z + 0.85]) / 2, [x - sx * 0.12, y + 0.3, z + 0.85]], 10), np.full(10, 0.13), 8, 0.08, 3, 0.5)
        a, b = np.array([x - 0.85 * size, y - 1.15 * size, z + 0.85]), np.array([x + 0.85 * size, y - 1.15 * size, z + 0.85]); s.limb(wood, spline([a, (a + b) / 2, b], 8), np.full(8, 0.10), 7, 0.08, 4, 0.5)
# La conduite : elle amène l'eau du haut du mur sur les grandes roues.
for x, size, speed in WHEELS[:2]:
    side = np.sign(x); y = s.y(x, W + 2.2) + 4.0 * size + 0.55; s.thing("moulin_coursier", (x + side * 0.3, min(y, -2.3), W + 1.6), 0.0, 1.05)
for id_, x, z, yaw, size in (("meule", 8.6, -4.8, 0.4, 0.80), ("grumes", -8.8, -4.6, 0.3, 0.9), ("sacs", -7.0, -4.0, 0.4, 1.2), ("sacs", -7.4, 0.4, 1.4, 1.1), ("tonneaux", 7.4, 0.8, 0.6, 1.1), ("brouette", 7.2, -6.0, -0.8, 1.0), ("caisses", -8.6, 1.6, 0.5, 1.1),
                             ("poteau_lanterne", -7.6, -1.6, np.pi, 1.05), ("poteau_lanterne", 8.0, -2.6, np.pi, 1.05), ("enclume", 6.9, -4.2, 0.4, 1.0)):
    s.thing(id_, (x, s.y(x, z) - 0.02, z), yaw, size)
chain(rope, [[-9.4, -1.6, -3.4], [-9.4, -3.2, -3.4], [-9.4, -4.6, -3.4]], 0.07); chain(rope, [[9.6, -1.6, -5.4], [9.6, -3.0, -5.4], [9.6, -4.0, -5.4]], 0.07)
s.shapes["bois"], s.shapes["cordes"] = wood, rope
for side, rows in ((-1, (-8.4, -7.2)), (1, (-8.6, -7.4))):
    for y in rows:
        s.coping(side, y, 4.0, -7.6, (0.42, 0.13, 0.42), 0.12)
s.rocks(8, 60, (0.18, 0.40))
lip = s.p[(np.abs(s.n[:, 1]) < 0.5) & (s.p[:, 1] < -7.0) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:18]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.6, 1.0))
s.write()
