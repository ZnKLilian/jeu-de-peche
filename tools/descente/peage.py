"""Zone 10 de la Rivière, Le Péage : chacun a payé son passage. Le cuivre est resté. (Voir atelier.py.)

Des dunes de pièces, une balance plus haute qu'une maison, et sur ses plateaux, d'un côté l'or, de l'autre une lanterne."""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, unit
from kit import candle, chain, coin

s = Scene("peage", 331, left=[(3.6, -8.2), (5.4, -5.8)], right=[(3.9, -8.4), (5.9, -6.4)], back=[(5.2, -8.4), (7.8, -6.4)],
          warp=0.7, rough=0.22, fine=0.05, bed=0.0, soft=0.55, join=0.9, hang=0.6, bump=0.55, slope=0.16, floor=0.06)
r = s.r; s.blocks()
s.shapes["piece"] = coin(0); s.shapes["cierge_0"] = candle(1000)
PIV = np.array([0.2, s.y(0.2, -11.0), -11.0]); TOP = -2.3
for x, y, z, p in ((-6.6, 1.2, -3.0, 1.2), (6.9, 1.2, -4.0, 1.2), (-5.4, 1.0, -8.0, 1.2), (5.6, 1.0, -8.6, 1.2), (0.0, 1.4, -13.6, 1.3), (6.6, 0.9, 1.0, 0.9), (-6.6, 0.9, 1.4, 0.9)):
    s.lamp((x, s.y(x, z) + y, z), p, 5.6, "lueur", 1.3 if z > -9 else 0.7, 0.0, 3)
s.more.update({"force": 2.0, "clarte": 0.50, "battement": 3, "monte": True, "poussieres": [90, 0.05, 1.2]})
s.solid["sol"] = ["glaise", "gravier", 3.6, 0.0, False, 0.0, 0.0]; s.alive["piece"] = [0.0, 0.0, 0.55, True]
s.sol(moss=0.0)
s.spots(26000)
for i in s.scatter(step(0.35, 0.7, s.N[:, 1]) * s.close, 1500, 0.13, 0.55, 0.5, 2):   # le sol en est couvert
    s.put("piece", s.Q[i] + s.N[i] * r.uniform(0.0, 0.05), r.random() * 6.28, r.uniform(0.26, 0.46), unit(s.N[i] + r.normal(size=3) * 0.30))
for x, z, n, rad in ((-7.4, -3.6, 150, 1.7), (7.8, -5.4, 170, 1.9), (-5.2, -9.4, 120, 1.6), (4.6, -10.0, 120, 1.6), (7.0, 1.4, 70, 1.1), (-6.8, 2.0, 70, 1.1), (-1.6, -14.6, 120, 2.0)):
    s.pile("piece", n, x, z, rad, (0.30, 0.46), tilt=0.7)
wood, rope = Shape(), Shape()
# La balance : un fût de pierre, un fléau penché, deux plateaux.
k = 0
while PIV[1] + 0.3 + 0.5 * k < TOP - 0.2:
    s.put("bloc_%d" % (k % 4), PIV + [0, 0.2 + 0.5 * k, 0], 0.15 * k, box=(0.75 - 0.045 * k, 0.26, 0.75 - 0.045 * k)); k += 1
A, B = np.array([PIV[0] - 4.6, TOP - 0.55, PIV[2]]), np.array([PIV[0] + 4.6, TOP + 0.45, PIV[2]]); s.limb(wood, spline([A, (A + B) / 2 + [0, 0.12, 0], B], 30), 0.20 * (1 - 0.35 * np.abs(np.linspace(-1, 1, 30))), 12, 0.08, 3, 0.0, 1.2)
for q, load in ((A, 1), (B, 0)):
    c = q - [0, 2.35, 0]
    for a in np.arange(3) * 2.09 + 0.4:
        chain(rope, [q, (q + c) / 2 + [np.cos(a) * 0.55, 0, np.sin(a) * 0.55], c + [np.cos(a) * 1.15, 0, np.sin(a) * 1.15]], 0.07, 'a87a3c')
    for k in range(13):
        a = k * 2 * np.pi / 13; s.put("bloc_%d" % (k % 4), c + [np.cos(a) * 1.02, -0.02, np.sin(a) * 1.02], a + np.pi / 2, box=(0.27, 0.09, 0.24))
    for k in range(6):
        a = k * 1.05; s.put("bloc_%d" % (k % 4), c + [np.cos(a) * 0.48, -0.06, np.sin(a) * 0.48], a, box=(0.36, 0.07, 0.36))
    if load:
        for k in range(90):
            u = k / 90; a = k * 2.4; d = 0.95 * np.sqrt(1 - u); s.put("piece", c + [np.cos(a) * d, 0.08 + u * 0.85, np.sin(a) * d], r.random() * 6.28, 0.40, unit(np.array([0, 1, 0]) + r.normal(size=3) * 0.3), light=(1, 0.8))
    else:
        s.thing("lanterne", c + [0, 1.05, 0], 0.4, 2.0); s.lamp(c + [0, 0.55, 0.3], 1.0, 4.0, "lampe", 1.4, 1.1, 3)
s.shapes["bois"], s.shapes["cordes"] = wood, rope; s.alive["cordes"] = [0.0, 0.0, 0.0, False]
# Le guichet : un étal, son panneau, celui qui compte ; et ceux qui attendent leur tour, une pièce à la main.
x, z = -7.6, -6.4; s.thing("etal", (x, s.y(x, z) - 0.15, z), 0.8, 0.85); x, z = 8.0, -2.4; s.thing("caisses", (x, s.y(x, z) - 0.05, z), -0.6, 1.2); x, z = -5.9, -1.0; s.thing("sacs", (x, s.y(x, z) - 0.05, z), 0.6, 1.4); x, z = 5.9, -6.4; s.thing("sacs", (x, s.y(x, z) - 0.05, z), 1.6, 1.4); x, z = 6.6, -0.6; s.thing("tonneaux", (x, s.y(x, z) - 0.05, z), 0.6, 1.1)
s.more["noyes"] = [[x, round(s.y(x, z), 2), z] for x, z in ((-8.4, -5.2), (-5.0, -5.4), (-4.4, -7.0), (6.2, -8.8), (7.6, -10.4))]
s.rocks(6, 30, (0.2, 0.5))
s.write()
