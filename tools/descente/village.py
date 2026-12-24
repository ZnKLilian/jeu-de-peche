"""Zone 4 de l'Étang, Le Village noyé : une rue en pente au bord d'une place effondrée. (Voir atelier.py.)

Les maisons sont droites, chacune sur sa terrasse, tournées vers la place. Les terrasses ont leurs murs de soutènement, un
escalier descend vers la place, et le trou où passe la ligne est ce qui reste de cette place. Au fond, la chapelle."""
import numpy as np
from atelier import Scene, front, step, unit
from kit import curtain, ribbons, window

s = Scene("village", 33, left=[(3.8, -8.5), (5.5, -7.0)], right=[(4.0, -8.7), (5.7, -7.3)], back=[(5.4, -8.6), (8.4, -7.1)],
          warp=0.42, rough=0.13, fine=0.03, bed=0.0, soft=0.14, join=0.22, hang=0.10, bump=0.10, slope=0.05, floor=0.09)
r = s.r; s.blocks()
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k)
    s.shapes["vallisnerie_%d" % k] = ribbons(220 + k, 24, 1.3, 0.020, [('3a4428', '4d5f36', '7c8a50'), ('3a4428', '56643a', '8d9458')])
HOUSES = [("maison_0", -9.3, -4.4, 1.05, 0.86), ("maison_1", 9.6, -5.2, -1.0, 0.86), ("maison_1", -6.4, -11.8, 0.45, 0.88), ("maison_0", 6.6, -12.8, -0.35, 0.88),
          ("maison_ruine", -12.8, -12.0, 0.7, 0.85), ("maison_pierre", 13.0, -13.0, -0.6, 0.75), ("maison_0", -8.6, -19.0, 0.2, 0.9), ("maison_1", 9.4, -19.6, -0.2, 0.9)]
for k in range(3):
    s.shapes["fenetre_%d" % k] = window(400 + k)
PANES = []
for i, (kind, x, z, yaw, size) in enumerate(HOUSES):   # les fenêtres sont sur les façades, et ce sont elles qui éclairent la rue
    g = s.y(x, z) + 0.30 * size; f = np.array([np.sin(yaw), 0, np.cos(yaw)]); t = np.array([np.cos(yaw), 0, -np.sin(yaw)]); near = z > -8
    for px, py, w in ((-1.45, 1.55, 1.0), (1.45, 1.55, 1.0), (0.0, 3.35, 0.72)):
        d = front(kind, px, py)
        if np.isfinite(d) and d > 0.8:
            q = np.array([x, g, z]) + t * px * size + f * (d + 0.02) * size + [0, py * size, 0]; PANES.append((q, yaw, size * w))
            s.lamp(q + f * 0.35, 0.8, 4.2, "fenetre", 0.0, 0.55 if near else 0.9, 3)
    s.lamp(np.array([x, g + 1.5, z]) + f * 4.2 * size, 0.7, 5.4, "fenetre", 1.7 if near else (1.0 if z > -15 else 0.0), 0.0, 3)
s.lamp((-5.9, s.y(-5.9, -0.6) + 1.75, -0.1), 1.2, 4.6, "lampe", 1.4, 0.9, 3); s.lamp((5.9, s.y(5.9, -7.6) + 1.75, -7.1), 1.2, 4.6, "lampe", 1.2, 0.9, 3)
chap = np.array([0.4, s.y(0.4, -18.5), -18.5]); s.lamp(chap + [0, 3.6, 3.4], 1.4, 8.0, "fenetre", 2.4, 2.6, 2)
for i in range(10):
    s.lamp((r.uniform(-16, 16), r.uniform(-6.6, -4.4), r.uniform(-26, -21)), 0.4, 2.0, "fenetre", 0.0, r.uniform(0.35, 0.7), 3)
s.more.update({"teinte": "fenetre", "force": 1.9, "clarte": 0.75, "battement": 3})
s.solid["sol"] = ["moellon", "pave", 3.2, 0.62, False, 0.0, 0.0]
s.sol(moss=0.30, swell=0.015)
s.spots()

for q, yaw, size in PANES:
    s.put("fenetre_%d" % r.integers(3), q, -yaw, size)
for kind, x, z, yaw, size in HOUSES:
    s.thing(kind, (x, s.y(x, z) + 0.30 * size, z), yaw, size)
s.thing("chapelle", chap + [0, 0.1, 0], 0.0, 0.47)
# Murs de soutènement et pierres de rive : la place, puis la rue.
for side, low, high_ in ((-1, -8.5, -7.0), (1, -8.7, -7.3)):
    s.coping(side, high_, 4.0, -9.0, (0.40, 0.13, 0.34)); s.coping(side, low, 4.0, -8.0, (0.36, 0.13, 0.30))
# L'escalier de la rue à la place.
for k in range(5):
    z = -1.4; x0 = s.edge_x(1, -7.6, z); s.put("bloc_%d" % (k % 4), (x0 - 0.15 - 0.34 * k, -7.42 - 0.27 * k, z), 0.0, box=(0.30, 0.16, 0.95))
for id_, x, z, yaw, size in (("puits", 7.2, -2.2, 0.3, 0.92), ("poteau_lanterne", -5.9, -0.6, np.pi, 1.05), ("poteau_lanterne", 5.9, -7.6, np.pi, 1.05), ("charrette", -6.3, -7.4, 0.5, 0.95), ("banc_pierre", -7.0, -1.4, 1.0, 1.0),
                             ("tas_bois", -11.0, -1.2, 1.0, 1.0), ("auge", 9.2, -1.0, 0.2, 1.0), ("caisses", 8.4, -8.2, -0.6, 1.0), ("tonneaux", -4.6, -9.6, 0.4, 1.0), ("indicateur", 4.8, -9.4, 0.3, 1.0), ("calvaire_croix", -1.8, -10.4, 0.1, 1.1)):
    s.thing(id_, (x, s.y(x, z) - 0.02, z), yaw, size)
s.wall((-13.0, s.y(-12.0, -8.6) - 0.1, -8.6), (1, 0, 0.1), 4.6, 1.5, seed=1); s.wall((9.4, s.y(10.0, -9.0) - 0.1, -9.0), (1, 0, -0.1), 5.0, 1.6, seed=2)
# La cloche, sous une potence au bord de la place : elle bat encore.
bx, bz = 5.4, -4.4; g = s.y(bx, bz); s.thing("gibet", (bx + 1.45, g - 0.05, bz), np.pi, 0.95); s.more["balance"] = [["cloche", bx + 1.45 - 1.6, round(g + 3.72, 2), bz, 0.3, 0.75, 0.30]]
s.rocks(10, 70, (0.18, 0.42))
for i in s.scatter(s.flat * s.clear * s.close, 44, 0.5, 0.92, 0.35, 2):
    s.put("vallisnerie_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.5, 1.1))
lip = s.p[(np.abs(s.n[:, 1]) < 0.4) & (s.p[:, 1] < -7.2) & (s.p[:, 2] > -12)]
for q in lip[r.permutation(len(lip))[:24]]:
    m = s.vol.normal(q[None])[0]; s.put("filasse_%d" % r.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), r.uniform(0.6, 1.1))
s.more["noyes"] = [[round(x, 2), round(s.y(x, z), 2), z] for x, z in ((-6.6, -5.6), (7.4, -6.6), (-3.8, -11.2), (3.0, -11.6))]
s.write()
