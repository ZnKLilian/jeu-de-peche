"""Zone 13 de la Rivière, Les Fils : toutes les lignes jamais lancées descendent jusqu'ici. (Voir atelier.py.)

Des milliers de fils tendus dans le noir, chacun avec son hameçon, sa lanterne parfois. La nôtre est au milieu des autres.
Sur la berge, ceux qui n'ont pas lâché le leur."""
import numpy as np
from atelier import Scene, Shape, rgb, spline, step, tube, unit
from kit import long_bone, skull, thread

s = Scene("fils", 373, left=[(3.7, -8.6), (5.8, -7.2)], right=[(3.9, -8.7), (6.2, -7.4)], back=[(5.2, -8.6), (9.0, -7.6)],
          warp=0.75, rough=0.32, fine=0.05, bed=0.16, soft=0.35, join=0.6, hang=0.6, bump=0.26, floor=0.08)
r = s.r
HEIGHTS = (3.2, 4.6, 6.0, 7.4)
for k, h in enumerate(HEIGHTS):
    s.shapes["fil_%d" % k] = thread(2300 + k, h)
for k in range(2):
    s.shapes["crane_%d" % k] = skull(500 + k); s.shapes["os_%d" % k] = long_bone(510 + k)
LAMPS = []
while len(LAMPS) < 34:   # d'autres lanternes, à d'autres lignes
    z = -2.4 - 17 * r.random() ** 0.8; x = r.uniform(-1, 1) * 0.72 * (10 - z); y = r.uniform(-6.8, -1.8)
    if (abs(x) > 2.4 or z < -7) and all(np.hypot(x - a[0], z - a[2]) > 1.3 for a in LAMPS) and s.vol.dist(np.array([[x, y - 0.6, z]]))[0] > 0.5:
        LAMPS.append((x, y, z))
for i, (x, y, z) in enumerate(LAMPS):
    s.lamp((x, y - 0.40, z + 0.10), 0.9, 4.0, "lampe", 1.0 if i < 5 else 0.0, 0.8, 3); s.more.setdefault("balance", []).append(["lanterne", round(x, 2), round(y, 2), round(z, 2), 0.0, 1.0, 0.04])
FOLK = [(-4.9, -2.0), (5.3, -2.8), (-5.0, -5.6), (5.0, -6.6), (-6.8, -3.8), (7.4, -4.8), (-3.6, -9.6), (3.4, -10.2), (-7.4, -8.4), (8.0, -8.6), (-6.6, 0.6), (7.0, 0.0), (0.4, -13.0)]
for x, z in FOLK[:8]:
    s.lamp((x, s.y(x, z) + 1.6, z + 0.7), 0.7, 3.4, "pale", 0.0, 0.0, 1)
s.lamp((0, -1.6, -5.0), 1.0, 10.0, "pale", 1.4, 0.0, 1)
s.more.update({"teinte": "pale", "force": 1.3, "clarte": 0.55, "poussieres": [70, 0.05, 0.4, "pale"]})
s.solid["sol"] = ["caillou", "sable", 4.4, 0.0, False, 0.0, 0.0]; s.alive["fil"] = [0.03, 0.0, 0.55, True]; s.alive["cordes"] = [0.0, 0.0, 0.35, True]
s.sol(moss=0.0)
s.spots()
line = Shape(); white = np.array([*rgb('e6eef2'), 0.6])
for x, y, z in LAMPS:
    tube(line, [[x, y, z], [x, y / 2, z], [x, 0.4, z]], 0.008, 4, white)
for x, z in FOLK:   # ils tiennent leur fil à deux mains
    g = s.y(x, z); q = np.array([x, g, z]) + unit(np.array([-x * 0.5, 0, 3 - z])) * 0.42 + [0, 1.12, 0]; tube(line, spline([q, (q[0] * 0.995, q[1] + 1.2, q[2]), (q[0] * 0.98, 0.4, q[2] + 0.1)], 10), 0.008, 4, white)
    tube(line, spline([q, q + [0.12, -0.6, 0.05], [q[0] + 0.1, s.y(q[0], q[2]) + 0.03, q[2] + 0.12], [q[0] - 0.25, s.y(q[0], q[2]) + 0.03, q[2] + 0.25]], 12), 0.007, 4, white)
s.shapes["cordes"] = line
n = 0
while n < 620:   # les autres : serrés au loin, rares devant, jamais dans le passage
    z = 1.5 - 22 * r.random() ** 0.75; x = r.uniform(-1, 1) * 0.80 * (11 - z); k = r.integers(4)
    if abs(x) < 2.0 and z > -5 or (z > -2 and r.random() < 0.6):
        continue
    g = s.vol.ground(x, z, -1.7, -11.0); top = 0.4; low = top - HEIGHTS[k]
    if np.isfinite(g) and low < g + 0.2:   # le fil s'arrête au-dessus du sol
        low = g + r.uniform(0.15, 1.6)
    s.put("fil_%d" % k, (x, low + HEIGHTS[k], z), r.random() * 6.28, 1.0, light=(1, 1)); n += 1
for x, z, m in ((-5.4, -7.4, 9), (5.9, -1.2, 9), (-4.8, -0.4, 7), (4.6, -9.0, 9)):
    s.pile(["crane_0", "crane_1"], m, x, z, 0.6, (0.5, 0.7)); s.pile(["os_0", "os_1"], m, x + 0.4, z + 0.3, 0.9, (0.5, 0.9), tilt=0.9)
for id_, x, z, yaw, t in (("barque_retournee", -7.6, -5.8, 0.7, 1.0), ("nasses", 7.8, -2.4, -0.7, 1.1), ("tonneaux", 6.0, -8.2, 0.4, 1.0), ("banc", -6.0, -1.6, 0.9, 1.0), ("banc", 6.4, -3.8, -0.9, 1.0)):
    s.thing(id_, (x, s.y(x, z) - 0.04, z), yaw, t)
s.rocks(12, 50, (0.2, 0.6))
s.more["noyes"] = [[x, round(s.y(x, z), 2), z] for x, z in FOLK]
s.write()
