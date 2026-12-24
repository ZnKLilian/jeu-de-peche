"""Zone 11 de la Rivière, Les Cloches : celles des villages noyés sont venues jusqu'ici. Elles sonnent quand on descend. (Voir atelier.py.)

Un beffroi couché en cercle : des charpentes ancrées dans la pierre, des cloches de toutes tailles, et par terre celles qui
sont tombées, fendues, que la mousse a prises."""
import numpy as np
from atelier import Scene, Shape, rgb, spline, step, tube, unit
from kit import bell, candle

s = Scene("cloches", 347, left=[(3.7, -8.4), (5.6, -6.2)], right=[(3.9, -8.5), (6.0, -6.6)], back=[(5.2, -8.4), (8.2, -6.4)],
          warp=0.55, rough=0.24, fine=0.04, bed=0.10, soft=0.28, join=0.5, hang=0.5, bump=0.22, slope=0.06, floor=0.10)
r = s.r; s.blocks()
for k in range(3):
    s.shapes["cloche_%d" % k] = bell(2100 + k)
for k in range(2):
    s.shapes["cierge_%d" % k] = candle(2110 + k)
FRAMES = [(-6.9, -4.2, 4.4, 2.0), (7.3, -5.0, 4.4, 2.1), (-5.2, -9.4, 4.8, 2.5), (5.0, -10.2, 4.8, 2.4), (0.0, -13.6, 5.2, 3.3), (-11.0, -11.8, 4.6, 2.5), (11.0, -12.4, 4.6, 2.5), (-6.8, 0.9, 3.4, 1.4), (7.0, 0.2, 3.4, 1.4)]   # x, z, hauteur, cloche
for x, z, h, t in FRAMES:
    g = s.y(x, z); s.lamp((x, g + h - 0.5 - t * 1.05, z + 0.3), 1.4, 3.4 + t, "lueur", 1.3 if z > -10 else 0.0, 0.5 * t, 2)
SET = []
for x, z in ((-4.6, -2.6), (4.9, -3.0), (-4.4, -6.6), (4.7, -7.2), (-2.6, -10.6), (2.4, -11.2), (-8.6, -6.4), (8.8, -7.4)):
    for k in range(4):
        q = (x + r.normal() * 0.32, z + r.normal() * 0.30); SET.append(np.array([q[0], s.y(*q), q[1]]))
    s.lamp(SET[-1] + [0, 0.6, 0.1], 0.9, 3.4, "flamme", 0.6 if z > -8 else 0.0, 0.5, 3)
s.more.update({"force": 1.7, "clarte": 0.60, "battement": 2, "poussieres": [80, 0.07, 0.5]})
s.solid["sol"] = ["moellon", "limon", 3.4, 0.55, False, 0.0, 0.0]; s.solid["poutres"] = ["ecorce", "ecorce", 1.2, 0.30, True, 0.0, 0.0]; s.alive["cordes"] = [0.0, 0.0, 0.0, False]; s.alive["cloche"] = [0.0, 0.0, 0.8, True]
s.sol(moss=0.42)
s.spots()
beams, rope = Shape(), Shape(); hemp = np.array([*rgb('9a8a66'), 0.0])
def beam(a, b, w=0.16):
    s.limb(beams, np.linspace(np.asarray(a, float), np.asarray(b, float), 8), w, 4, 0.0, int(abs(a[0]) * 9), 0.15, 1.1, 0.0, 1.0)
for i, (x, z, h, t) in enumerate(FRAMES):   # chevalets : quatre jambes, deux traverses, un joug
    g = s.y(x, z); w = 0.75 * t + 0.35; top = g + h
    for sx in (-1, 1):
        for sz in (-0.7, 0.7):
            q = (x + sx * w * 1.18, z + sz); beam((q[0], s.y(*q) - 0.3, q[1]), (x + sx * w * 0.92, top + 0.1, z + sz * 0.35), 0.15)
        beam((x + sx * w * 1.05, g + h * 0.45, z - 0.62), (x + sx * w * 1.05, g + h * 0.45, z + 0.62), 0.10)
        beam((x + sx * w * 1.02, top - 1.0, z), (x + sx * w * 0.36, top, z), 0.10)
    beam((x - w * 1.25, top, z), (x + w * 1.25, top, z), 0.21)
    s.put("cloche_%d" % (i % 3), (x, top - 0.12, z), r.random() * 6.28, t, (r.normal() * 0.05, 1, r.normal() * 0.05))
    tube(rope, spline([[x + w * 1.1, top + 0.05, z + 0.1], [x + w * 1.15, g + h * 0.5, z + 0.35], [x + w * 1.1, g + 0.9, z + 0.4], [x + w * 1.25, g + 0.08, z + 0.75]], 14), 0.026, 6, hemp)
s.shapes["poutres"], s.shapes["cordes"] = beams, rope
for x, z, t, up in ((-4.7, -4.6, 1.5, (0.9, 0.45, 0.2)), (5.4, -5.9, 1.2, (-0.95, 0.35, 0.3)), (-8.8, -2.2, 1.3, (0.5, 0.8, 0.1)), (2.6, -9.6, 1.0, (0.2, 0.4, -0.9)), (-1.6, -10.6, 1.7, (-0.35, 0.9, 0.1)), (8.8, -2.6, 1.0, (-0.6, 0.7, 0.2)), (-7.4, -15.0, 2.4, (0.8, 0.5, 0.1)), (7.6, -16.0, 2.6, (-0.5, 0.8, 0.0))):   # tombées
    u = unit(np.array(up)); g = s.y(x, z); s.put("cloche_%d" % r.integers(3), np.array([x, g - 0.12 * t, z]) + u * t * (0.55 + 0.42 * u[1]) + [0, 0.42 * t * (1 - u[1]), 0], r.random() * 6.28, t, u)
for i in range(17):   # les petites pendent du plafond ; le courant les fait sonner
    x, z = r.uniform(3.0, 9.0) * (-1 if i % 2 else 1), r.uniform(-12, 1.0); s.more.setdefault("balance", []).append(["cloche", round(x, 2), round(r.uniform(-1.9, -1.2), 2), round(z, 2), round(r.random() * 6.28, 2), round(r.uniform(0.8, 1.5), 2), 0.06])
for q in SET:
    s.put("cierge_%d" % r.integers(2), q, 0.0, r.uniform(0.7, 1.15))
for i, (x, z, yaw) in enumerate(((-6.2, -7.2, 0.5), (6.4, -3.0, -1.2))):
    s.wall((x, s.y(x, z), z), (np.cos(yaw), 0, np.sin(yaw)), 2.2, 1.7, seed=i)
s.rocks(12, 60, (0.2, 0.6))
s.more["noyes"] = [[x, round(s.y(x, z), 2), z] for x, z in ((-8.6, -4.6), (8.9, -5.6), (-3.2, -9.0))]   # les sonneurs
s.write()
