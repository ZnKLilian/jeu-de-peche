"""Zone 13 de l'Étang, La Forêt renversée : le haut est devenu le bas. Une forêt pousse la tête en bas, et le ciel est au fond. (Voir atelier.py.)

Au plafond : des arbres, une maison où l'on veille, une clôture, un sentier. Tout y est droit, pour qui aurait les pieds en
l'air. En dessous il n'y a plus que des étoiles, et des fleurs qui se tournent vers elles."""
import numpy as np
from atelier import Scene, Shape, front, noise, step, unit
from kit import flower, window

s = Scene("inverse", 263, left=[(3.6, -8.6), (5.2, -7.6)], right=[(3.9, -8.7), (5.6, -7.4)], back=[(5.0, -8.6), (8.0, -7.8)],
          warp=0.8, rough=0.30, bed=0.12, soft=0.45, join=0.8, hang=0.7, bump=0.26, floor=0.10)
r = s.r; UP = -1.25     # le sol d'en haut
for k in range(3):
    s.shapes["asphodele_%d" % k] = flower(1300 + k)
s.shapes["fenetre_0"] = window(1310); s.shapes["etoile"] = Shape()
from kit import ball  # noqa: E402
s.shapes["etoile"] = ball(1, ('cfe4ff', 'eaf4ff', 'ffffff'), 1.0)
STARS = []
for i in range(190):   # le ciel d'en bas : semé dans le passage, derrière, et sous les bords
    z = r.uniform(-24, 2.0); x = r.uniform(-1, 1) * 0.95 * (12 - z); y = r.uniform(-11.0, -4.8)
    if s.vol.dist(np.array([[x, y, z]]))[0] > 0.4 and (abs(x) > 1.6 or z < -4):
        STARS.append((np.array([x, y, z]), r.uniform(0.012, 0.045)))
for q, t in STARS:
    s.lamp(q, 0.20, 1.6, "pale", 0.0, 5.5 * t, 3 if t > 0.03 else 0)
HOUSE = (5.9, -5.4, 0.80); s.lamp((HOUSE[0] - 1.4, UP - 1.4, HOUSE[1] + 3.0), 1.0, 5.0, "fenetre", 1.8, 0.0, 3)
s.lamp((-4.8, UP - 1.62, -3.23), 1.0, 5.0, "lampe", 1.5, 0.85, 3)
for x, y, z in ((-6.4, -6.6, -3.0), (6.4, -6.4, -3.6), (0.0, -7.4, -10.0)):
    s.lamp((x, y, z), 0.7, 6.0, "pale", 0.9, 0.0, 1)
s.more.update({"teinte": "pale", "force": 1.1, "clarte": 0.75, "monte": True, "poussieres": [80, 0.07, 1.6, "pale"]})
s.solid["sol"] = ["limon", "limon", 4.8, 0.75, False, 0.0, 0.0]; s.alive["asphodele"] = [0.0, 0.8, 0.75, True]; s.alive["etoile"] = [0.0, 0.0, 2.6, True]
s.sol(moss=0.50, moss_low=0.0, moss_high=0.1)
s.spots()
for q, t in STARS:
    s.put("etoile", q, 0.0, t, light=(1, 1))
def hang(id_, x, z, yaw, size, sink=0.0):
    s.thing(id_, (x, UP + sink, z), yaw, size, 0.0, np.pi)
TREES = [("sapin_0", -7.8, -5.6, 0.82), ("bouleau_0", -5.2, -8.4, 0.72), ("feuillu_1", 9.6, -9.6, 0.78), ("sapin_1", 3.4, -9.4, 0.86), ("bouleau_2", -2.2, -11.6, 0.74), ("sapin_2", -10.6, -10.6, 0.92), ("feuillu_3", -7.0, -15.4, 0.82), ("sapin_0", 6.8, -14.6, 0.95), ("bouleau_1", 1.4, -16.4, 0.78), ("sapin_1", 11.6, -15.6, 0.95), ("sapin_2", -1.8, -20.6, 1.0), ("arbre_mort_0", -7.4, -1.4, 0.95), ("jeune_sapin", 8.6, -1.2, 1.2), ("jeune_sapin", -6.0, 1.0, 1.0)]
for id_, x, z, t in TREES:
    hang(id_, x, z, r.random() * 6.28, t, 0.25)
x, z, t = HOUSE; yaw = -0.45; s.thing("maison_0", (x, UP + 0.1, z), -yaw + np.pi, t, 0.0, np.pi)
# La maison est la tête en bas : ses fenêtres aussi (demi-tour autour de l'axe de la façade).
f = np.array([np.sin(yaw), 0, np.cos(yaw)]); side = np.array([np.cos(yaw), 0, -np.sin(yaw)])
for px, py in ((-1.45, 1.55), (1.45, 1.55), (0.0, 3.35)):
    d = front("maison_0", px, py); q = np.array([x, UP + 0.1, z]) + side * -px * t + f * (d + 0.02) * t - [0, py * t, 0]; s.put("fenetre_0", q, -yaw, t * (0.72 if px == 0 else 1.0)); s.lamp(q + f * 0.3, 0.7, 3.2, "fenetre", 0.0, 0.55, 3)
hang("poteau_lanterne", -4.8, -2.8, 0.0, 1.0); hang("lanterne", -4.8, -3.23, 0.3, 1.0, -2.0); hang("puits", -3.6, -5.6, 0.4, 0.8); hang("indicateur", 3.6, -3.4, 0.5, 0.9); hang("banc", -6.4, -3.6, 0.8, 0.9)
for k in range(9):
    hang("cloture_poteau", 2.9 + k * 1.02, -2.2 - 0.1 * k, 0.0, 1.0)
for i in range(26):
    x, z = r.uniform(-10, 10), r.uniform(-14, 1.5)
    if abs(x) > 3.2 or z < -6:
        hang(("herbes_%d" % r.integers(3)) if i % 3 else "fougere_%d" % r.integers(2), x, z, r.random() * 6.28, r.uniform(0.7, 1.1), 0.1)
for i in s.scatter(s.flat * s.close, 210, 0.30, 0.8, 0.4, 2):
    s.put("asphodele_%d" % r.integers(3), s.Q[i], r.random() * 6.28, r.uniform(0.6, 1.35), unit(s.N[i] * 0.3 + [0, 1, 0]))
s.rocks(14, 60, (0.2, 0.7))
s.more["noyes"] = [[x, round(s.y(x, z), 2), z] for x, z in ((-6.0, -6.0), (6.8, -7.8))]
s.write()
