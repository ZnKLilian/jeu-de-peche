"""Zone 9 de l'Étang, La Nacre : là où la bête a fait ses perles. Des coquilles comme des lits, ouvertes sur leur lueur. (Voir atelier.py.)"""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, unit
from kit import ball, curtain, mussel, shell, snail

s = Scene("nacre", 213, left=[(3.6, -8.4), (5.0, -6.6), (6.4, -4.6)], right=[(3.9, -8.2), (5.4, -6.0)] + [(6.9, -4.8)], back=[(5.2, -8.3), (7.0, -6.6), (9.0, -5.0)],
          warp=0.8, rough=0.30, bed=0.30, bed_freq=0.8, soft=0.55, join=0.8, hang=1.0, bump=0.26, floor=0.10)
r = s.r
for k in range(3):
    s.shapes["coquille_%d" % k] = shell(900 + k, (('8c7f86', 'd9c9cc', 'fbeff0'), ('7f8a92', 'c6d6dc', 'f2fbfd'), ('94827a', 'e0cbb8', 'fff2e2'))[k])
for k in range(2):
    s.shapes["perle_%d" % k] = ball(3 if k == 0 else 2)
s.shapes["moule"], s.shapes["limnee"] = mussel(), snail()
BEDS = [(-7.2, -3.2, 2.2), (7.6, -4.4, 2.5), (-5.6, -8.4, 2.0), (4.4, -9.6, 2.3), (-1.0, -12.8, 3.0), (9.2, -11.0, 2.8), (-10.4, -11.6, 3.0), (6.4, 0.6, 1.4), (-6.2, 1.4, 1.5), (3.0, -17.5, 3.4), (-6.4, -18.0, 3.4)]
SET = []
for x, z, t in BEDS:
    g = s.y(x, z); yaw = np.arctan2(-x, 9 - z) + r.normal() * 0.2; SET.append((np.array([x, g, z]), yaw, t)); f = np.array([np.sin(yaw), 0, np.cos(yaw)])
    s.lamp(np.array([x, g + 0.55 * t, z]) + f * 0.35 * t, 1.5, 3.0 + 1.9 * t, "pale", 1.3 if z > -10 else 0.0, 0.34 * t, 1)
s.more.update({"teinte": "pale", "force": 1.0, "clarte": 0.65, "poussieres": [90, 0.08, 0.5, "pale"]})
s.solid["sol"] = ["marbre", "sable", 4.6, 0.10, False, 0.0, 0.0]; s.alive["coquille"] = [0.0, 0.3, 0.22, True]; s.alive["perle"] = [0.0, 0.2, 0.7, True]
s.sol(moss=0.10)
s.spots()
for q, yaw, t in SET:
    f = np.array([np.sin(yaw), 0, np.cos(yaw)]); s.put("coquille_%d" % r.integers(3), q + [0, 0.30 * t, 0], -yaw, t); s.put("perle_0", q + [0, 0.30 * t, 0] + f * 0.10 * t, r.random() * 6.28, 0.20 * t)
for i in s.scatter(s.flat * s.close, 70, 0.6, 0.7, 0.4, 2, [q for q, *_ in SET]):
    t = r.uniform(0.18, 0.7); s.put("coquille_%d" % r.integers(3), s.Q[i] + [0, 0.25 * t, 0], r.random() * 6.28, t, unit(s.N[i] + r.normal(size=3) * 0.25))
for i in s.scatter(s.flat * s.close * step(0.2, 0.5, 1 - s.AO), 160, 0.16, 0.95, 0.5, 3):   # perles roulées dans les creux
    t = r.uniform(0.04, 0.17); s.put("perle_1", s.Q[i] + [0, t * 0.8, 0], r.random() * 6.28, t)
wall = s.p[(np.abs(s.n[:, 1]) < 0.4) & (s.p[:, 1] < -2) & (s.p[:, 2] > -13)]
for q in wall[r.permutation(len(wall))[:90]]:   # et des grappes dans la paroi
    m = s.vol.normal(q[None])[0]; t = r.uniform(0.10, 0.42); s.put("coquille_%d" % r.integers(3), q + m * 0.04, -np.arctan2(m[0], m[2]), t, unit(np.array([0, 1, 0]) + m * 0.35))
for i in s.scatter(s.flat * step(-11, -8, s.Q[:, 2]), 60, 0.2, 0.95, 0.7, 6):
    s.put("moule" if i % 2 else "limnee", s.Q[i], r.random() * 6.28, r.uniform(1.0, 2.0), unit(s.N[i] + r.normal(size=3) * 0.35))
s.rocks(10, 50, (0.2, 0.6))
s.more["noyes"] = [[x, round(s.y(x, z), 2), z] for x, z in ((-8.2, -6.6), (7.4, -8.0))]
s.write()
