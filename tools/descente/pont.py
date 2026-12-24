"""Zone 4 de la Rivière, Le Pont rompu : un pont qui traversait d'une rive à l'autre, dont l'arche du milieu est tombée. (Voir atelier.py.)

Les piles sont fondées sur le roc des deux côtés, les arches des rives tiennent toujours, celle du milieu s'arrête dans le
vide : c'est là que la ligne passe. Ses pierres sont en tas dessous. Les lampes du parapet brûlent, froides, dans la brume."""
import numpy as np
from atelier import Scene, Shape, arch, noise, step, unit
from kit import curtain, ribbons

s = Scene("pont", 139, mouth=6.4, left=[(3.9, -8.3), (5.4, -6.7)], right=[(4.1, -8.5), (5.8, -7.0)], back=[(5.6, -8.4), (11.0, -7.0)],
          warp=0.8, rough=0.42, bed=0.26, soft=0.35, join=0.6, hang=0.75, bump=0.30, floor=0.08)
r = s.r; s.blocks()
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k); s.shapes["vallisnerie_%d" % k] = ribbons(1020 + k, 22, 1.3, 0.022, [('33443e', '46625a', '7f9c8c'), ('33443e', '52705e', '8fa894')])
Z = -6.6; HALF = 1.25; SPRING = -5.35; RAD = 1.75        # axe du pont, demi-largeur, naissance et rayon des arches
DECK = SPRING + RAD + 0.95
LAMPS = [(-6.9, Z + HALF - 0.2), (7.3, Z + HALF - 0.2), (-11.6, Z + HALF - 0.2), (12.0, Z + HALF - 0.2)]
for x, z in LAMPS:
    s.lamp((x, DECK + 1.72, z + 0.45), 1.3, 6.0, "froide", 1.8 if abs(x) < 9 else 0.0, 1.0, 1)
for i in range(9):   # un autre pont, plus loin, dans la brume
    s.lamp((-16 + i * 4.0, -3.4, -20.5), 0.9, 5.0, "froide", 0.0, 1.1, 1)
s.lamp((0, -7.4, -9.0), 0.8, 7.0, "froide", 1.0, 0.0, 1)
s.more.update({"teinte": "froide", "force": 1.4, "clarte": 0.70, "poussieres": [70, 0.10, 0.25, "froide"]})
s.solid["sol"] = ["glaise", "gravier", 5.0, 0.55, False, 0.0, 0.0]
s.sol(moss=0.28)
s.spots()

def pier(x, wide=0.95):
    g = min(s.y(x - wide, Z), s.y(x + wide, Z), s.y(x, Z + HALF), s.y(x, Z - HALF))
    for zf in (Z + HALF - 0.28, Z - HALF + 0.28):
        s.wall((x - wide, g - 0.35, zf), (1, 0, 0), 2 * wide, SPRING - g + 0.45, (0.40, 0.21, 0.28), 0.0, 0.0, seed=int(abs(x) * 10 + zf))
    for sx in (-1, 1):
        s.wall((x + sx * (wide - 0.24), g - 0.35, Z - HALF + 0.3), (0, 0, 1), 2 * HALF - 0.6, SPRING - g + 0.45, (0.40, 0.21, 0.24), 0.0, 0.0, seed=int(abs(x) * 7 + sx + 3))
    n = 4   # avant-bec, face au courant
    for k in range(int((SPRING - g) / 0.44)):
        s.put("bloc_%d" % (k % n), (x, g + 0.2 + k * 0.44, Z + HALF + 0.22), 0.0, box=(0.55, 0.21, 0.42))
def fill(x0, x1, cx, whole=True, seed=0):
    """Tympans au-dessus d'une arche, puis le tablier et son parapet."""
    rr = np.random.default_rng(seed)
    for zf in (Z + HALF - 0.22, Z - HALF + 0.22):
        y = SPRING + 0.2
        while y < DECK - 0.1:
            x = x0
            while x < x1:
                w = 0.36 * rr.uniform(0.8, 1.2); d = np.hypot(x + w - cx, y - SPRING)
                if d > RAD + 0.66:
                    s.put("bloc_%d" % rr.integers(4), (x + w, y, zf), rr.normal() * 0.01, box=(w * 0.97, 0.20, 0.26))
                x += 2 * w
            y += 0.42
    x = x0
    while x < x1:
        w = 0.42 * rr.uniform(0.85, 1.15)
        for zd in (-0.8, 0.0, 0.8):
            s.put("bloc_%d" % rr.integers(4), (x + w, DECK, Z + zd), 0.0, box=(w * 0.98, 0.12, 0.42))
        for zf in (Z + HALF + 0.02, Z - HALF - 0.02):
            if rr.random() > 0.08:
                s.put("bloc_%d" % rr.integers(4), (x + w, DECK + 0.42, zf), 0.0, box=(w * 0.96, 0.32, 0.15))
        x += 2 * w
P0 = 5.9; STEP = 2 * RAD + 1.9
for side in (-1, 1):
    pier(side * P0); pier(side * (P0 + STEP))
    c = side * (P0 + STEP / 2); arch(s, (c, SPRING, Z), RAD, 0, 0, np.pi, 0.30, HALF, seed=5 + side)
    fill(min(side * (P0 - 0.9), side * 14.5), max(side * (P0 - 0.9), side * 14.5), c, seed=20 + side)
    # Le départ de l'arche tombée : elle avance de moins en moins dans le vide.
    cx = side * (P0 - 0.95 - RAD * 1.75); big = RAD * 1.75; a0 = 0.0 if side > 0 else np.pi
    arch(s, (cx, SPRING - 0.35, Z), big, 0, a0, a0 + side * 0.92, 0.30, HALF, seed=40 + side)
    for k in range(5):
        for zd in (-0.8, 0.0, 0.8):
            if r.random() > 0.14 * k:
                s.put("bloc_%d" % r.integers(4), (side * (P0 - 1.35 - k * 0.52), DECK - 0.02 * k, Z + zd), r.normal() * 0.03, box=(0.26, 0.13, 0.40))
# L'arche tombée : ses pierres en tas, là où elles ont atterri.
for i in range(74):
    side = -1 if i % 2 else 1; x = side * r.uniform(3.6, 7.6); z = Z + r.normal() * 1.8 + 1.2; k = r.uniform(0.7, 1.25)
    if z < 3:
        g = s.y(x, z); s.put("bloc_%d" % r.integers(4), (x, g + 0.13 * k, z), r.random() * 6.28, box=(0.42 * k, 0.21 * k, 0.28 * k), up=unit(np.array([0, 1, 0]) + r.normal(size=3) * 0.45))
for x, z in LAMPS:
    s.thing("poteau_lanterne", (x, DECK + 0.10, z), np.pi, 1.0)
Z, HALF, SPRING, RAD = -20.0, 0.8, -6.2, 1.5; DECK = SPRING + RAD + 0.8       # le pont du fond, entier
for k in range(8):
    x = -14 + k * 4.0; arch(s, (x, SPRING, Z), RAD, 0, 0, np.pi, 0.28, HALF, seed=60 + k)
    s.wall((x + 1.55, SPRING - 1.6, Z + 0.5), (1, 0, 0), 0.9, 1.7, (0.42, 0.22, 0.4), 0.0, 0.0, seed=k); fill(x - 2.0, x + 2.0, x, seed=70 + k)
x, z = -8.6, -1.6; s.thing("calvaire_niche", (x, s.y(x, z) - 0.05, z), 0.8, 1.15); x, z = 8.4, -0.8; s.thing("borne_chemin", (x, s.y(x, z), z), -0.4, 1.4)
s.rocks(26, 90, (0.25, 0.85))
for i in s.scatter(s.flat * s.clear * s.close, 56, 0.45, 0.92, 0.35, 2):
    s.put("vallisnerie_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.6, 1.2), unit(s.N[i] * 0.4 + [0, 1, 0]))
lip = s.p[(s.n[:, 1] < 0.0) & (s.n[:, 1] > -0.7) & (s.p[:, 1] < -2.5) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:28]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.7, 1.3))
s.more["noyes"] = [[x, round(s.y(x, z), 2), z] for x, z in ((-7.4, -3.4), (7.0, -3.2))] + [[-9.6, round(-3.6 + 1.75 - 1.0, 2), -6.6]]
s.write()
