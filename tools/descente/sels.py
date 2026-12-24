"""Zone 10 de l'Étang, Les Sels : ce qui a séché depuis le début des temps. Le sel a poussé, il a pris la couleur du soir. (Voir atelier.py.)"""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, unit
from kit import crystal, skull

s = Scene("sels", 227, left=[(3.5, -8.1), (5.2, -5.6)], right=[(3.9, -8.4), (5.8, -6.4)], back=[(5.2, -8.3), (8.4, -6.0)],
          warp=0.8, rough=0.55, fine=0.16, bed=0.22, soft=0.16, join=0.35, hang=0.8, bump=0.34, floor=0.07)
r = s.r
SET = [("violet", ('33294f', '7d68bd', 'e4d9ff')), ("rose", ('4a2844', 'b8649a', 'ffd8ee')), ("clair", ('4c5a78', 'a5bbe0', 'f4faff'))]
for k in range(5):
    s.shapes["cristal_%d" % k] = crystal(1000 + k, SET[k % 3][1])
GREAT = [(-7.2, -3.8, 3.3, 0.5), (7.7, -5.6, 3.8, -0.4), (-4.8, -9.6, 3.2, 0.3), (3.8, -11.4, 4.0, -0.2), (-9.8, -12.0, 4.6, 0.5), (10.2, -12.6, 4.6, -0.5), (0.0, -17.0, 5.4, 0.0), (6.6, 0.4, 2.0, -0.5), (-6.6, 1.2, 1.8, 0.4)]
for x, z, t, lean in GREAT:
    s.lamp((x + lean * 0.5, s.y(x, z) + 0.55 * t, z + 0.6), 1.5, 3.4 + 1.3 * t, "lueur", 1.5 if z > -10 else 0.0, 0.5 * t, 1)
s.more.update({"force": 1.7, "clarte": 0.60, "poussieres": [80, 0.07, 0.5]})
s.solid["sol"] = ["marbre", "sable", 4.0, 0.0, False, 0.0, 0.0]; s.alive["cristal"] = [0.0, 0.35, 0.95, True]
s.sol(moss=0.0)
s.spots()
for x, z, t, lean in GREAT:   # les grands : une gerbe au pied, une flèche au milieu
    g = s.y(x, z); s.put("cristal_%d" % r.integers(5), (x, g - 0.1, z), r.random() * 6.28, t, unit(np.array([lean * 0.4, 1, 0.1])))
    for k in range(9):
        a = k * 0.7 + r.random() * 0.4; d = t * r.uniform(0.22, 0.42); q = (x + np.cos(a) * d, z + np.sin(a) * d); s.put("cristal_%d" % r.integers(5), (q[0], s.y(*q) - 0.05, q[1]), r.random() * 6.28, t * r.uniform(0.16, 0.42), unit(np.array([np.cos(a) * 0.6, 1, np.sin(a) * 0.6])))
for i in s.scatter(s.close * step(0.2, 0.5, s.N[:, 1]), 130, 0.45, 0.85, 0.45, 2):
    s.put("cristal_%d" % r.integers(5), s.Q[i] - s.N[i] * 0.03, r.random() * 6.28, r.uniform(0.14, 0.60), unit(s.N[i] + r.normal(size=3) * 0.3))
skin = s.p[(s.n[:, 1] < 0.4) & (s.p[:, 2] > -14)]
for q in skin[r.permutation(len(skin))[:190]]:   # ils poussent aussi des parois et des surplombs
    m = s.vol.normal(q[None])[0]; s.put("cristal_%d" % r.integers(5), q - m * 0.04, r.random() * 6.28, r.uniform(0.15, 0.75), unit(m + r.normal(size=3) * 0.25))
for x, z, yaw, id_ in ((-5.2, -4.4, 0.6, "presence"), (6.0, -8.2, -0.5, "presence")):   # pris dans le sel, debout
    g = s.y(x, z); s.thing(id_, (x, g + 0.72, z), yaw + np.pi, 1.1)
    for k in range(10):
        a = k * 0.63; s.put("cristal_%d" % r.integers(5), (x + np.cos(a) * 0.45, g, z + np.sin(a) * 0.45), a, r.uniform(0.5, 1.25), unit(np.array([-np.cos(a) * 0.25, 1, -np.sin(a) * 0.25])))
s.rocks(8, 40, (0.2, 0.6))
s.write()
