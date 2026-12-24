"""Zone 8 de l'Étang, Le Gésier : la bête a tout avalé, et rien n'est tout à fait digéré. (Voir atelier.py.)

Des poches de chair pleines d'un suc qui luit ; dedans, ce qui est tombé depuis toujours : barques, charrettes, une maison
rongée. Tout s'est posé au fond des poches, tout penche vers le passage, là où tout finit par glisser."""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, unit
from kit import ball, long_bone, skull, tooth
from gueule_kit import drool

s = Scene("gesier", 201, left=[(3.6, -8.2), (5.4, -5.4)], right=[(3.9, -7.6), (6.0, -6.2)], back=[(5.2, -8.2), (8.0, -6.2)], out=(9.0, 9.4, 24.0),
          warp=0.95, rough=0.45, bed=0.0, soft=0.75, join=1.1, hang=1.1, bump=0.55, slope=-0.10, floor=0.06, rising=True)
r = s.r
s.shapes["bulle"] = ball(2, ('5a6a1c', 'a8c43a', 'f0ffa8'), 0.9)
for k in range(2):
    s.shapes["salive_%d" % k] = drool(820 + k); s.shapes["crane_%d" % k] = skull(500 + k); s.shapes["os_%d" % k] = long_bone(510 + k)
POOLS = [(-7.2, -2.4, 1.9), (7.4, -4.6, 2.0), (-6.4, -8.6, 2.2), (4.6, -10.8, 2.4), (-0.8, -13.6, 2.6), (8.0, 1.0, 1.5), (-9.6, -13.6, 2.6)]
BUB = []
for x, z, rad in POOLS:
    g = s.y(x, z); s.lamp((x, g + 0.9, z + 0.5), 1.4, 5.0 + rad, "lueur", 1.4 if z > -9 else 0.6, 1.5, 1)
    for k in range(16):
        a = r.random() * 6.28; d = rad * np.sqrt(r.random()); q = (x + np.cos(a) * d, z + np.sin(a) * d * 0.8); BUB.append((np.array([q[0], s.y(*q), q[1]]), r.uniform(0.06, 0.34)))
s.more.update({"force": 1.7, "clarte": 0.50, "battement": 1, "monte": True, "poussieres": [90, 0.10, 1.4]})
s.solid["sol"] = ["chair", "chair", 5.2, 0.0, False, 0.0, 0.0]; s.alive["bulle"] = [0.0, 0.2, 1.5, True]; s.alive["salive"] = [0.10, 1.0, 0.05, False]; s.alive["os"] = [0, 0, 0, True]
s.sol(moss=0.0, swell=0.06)
s.spots()
for q, t in BUB:
    s.put("bulle", q + [0, t * 0.35, 0], r.random() * 6.28, t, stretch=0.8)
# Ce qui a été avalé : au fond des poches, enfoncé, incliné vers le passage.
for id_, x, z, yaw, size, tilt in (("barque_bleue", -7.4, -3.4, 0.9, 1.35, 0.30), ("epave", 7.8, -6.0, -0.6, 1.25, -0.22), ("maison_ruine", -9.2, -11.6, 0.7, 0.72, 0.16), ("charrette", 5.8, -1.0, -1.1, 1.0, -0.25), ("moulin_roue", 5.4, -12.2, 0.3, 0.9, 0.0), ("tonneaux", -5.6, -5.8, 0.4, 1.1, 0.15),
                                  ("cloche", 8.4, 0.6, 0.6, 1.4, 0.4), ("ancre", -5.8, 0.4, 0.4, 1.2, 0.2), ("croix", 0, 0, 0, 0, 0), ("chapelle", 1.6, -17.5, 0.2, 0.42, 0.14), ("poteau_lanterne", 4.8, -7.6, 2.6, 1.1, 0.35)):
    if size:
        g = s.y(x, z); s.thing(id_, (x, g - 0.22 * size + (1.6 if id_ == "cloche" else 1.4 if id_ == "moulin_roue" else 0), z), yaw, size, tilt, 0.12)
for x, z, n in ((-4.6, -2.4, 12), (4.8, -4.0, 12), (-3.6, -9.4, 14)):
    s.pile(["crane_0", "crane_1"], n, x, z, 0.8, (0.55, 0.75)); s.pile(["os_0", "os_1"], n, x + 0.5, z + 0.4, 1.2, (0.6, 1.0), tilt=0.9)
over = s.p[(s.n[:, 1] < -0.4) & (s.p[:, 2] > -13)]
for q in over[r.permutation(len(over))[:44]]:
    m = s.vol.normal(q[None])[0]; s.put("salive_%d" % r.integers(2), q, float(np.arctan2(-m[0], m[2])), r.uniform(0.7, 1.7))
s.rocks(8, 30, (0.2, 0.5))
s.write()
