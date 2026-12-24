"""Zone 9 de la Rivière, Le Registre : le Passeur note tout. Un livre par noyé, une étagère par siècle. (Voir atelier.py.)"""
import numpy as np
from atelier import Scene, Shape, spline, step, unit
from kit import book, candle, cloth

s = Scene("registre", 313, left=[(3.7, -8.4), (5.2, -5.9)], right=[(3.9, -8.5), (5.5, -6.1)], back=[(5.2, -8.4), (7.2, -6.0)], out=(7.9, 8.2, 10.6),
          warp=0.22, rough=0.06, fine=0.02, bed=0.0, soft=0.10, join=0.12, hang=0.0, bump=0.04, slope=0.0, floor=0.06)
r = s.r; s.blocks()
COVERS = [('2a1a14', '6a3a28', '9a5a3a'), ('16202a', '2c4a5c', '4a7084'), ('241a10', '5c4524', '8a6a38'), ('1a2418', '36502e', '567446'), ('2a1420', '5a2c44', '824460'), ('20201c', '4c4a40', '767264')]
for k in range(6):
    s.shapes["livre_%d" % k] = book(1900 + k, COVERS[k])
for k in range(2):
    s.shapes["cierge_%d" % k] = candle(1910 + k); s.shapes["rouleau_%d" % k] = cloth(1920 + k, 0.8, 3.6)
def rim(angle, y):
    d = np.array([np.cos(angle) * 1.15, 0, -np.sin(angle)]); t = np.arange(1.5, 14, 0.04); q = np.array([0, y, -1.5]) + d * t[:, None]; hit = s.vol.dist(q) < 0
    return (q[np.argmax(hit)], unit(d)) if hit.any() else (None, d)
DESKS = [(-6.6, -3.0, 0.9), (6.9, -4.2, -0.9), (-5.9, 1.0, 1.1), (6.3, 0.4, -1.1), (-5.6, -7.0, 0.6), (5.6, -7.6, -0.6)]
MAIN = np.array([0.0, s.y(0.0, -9.6), -9.6])
for x, z, yaw in DESKS:
    s.lamp((x, s.y(x, z) + 1.55, z), 1.3, 4.8, "flamme", 1.2 if z > -6 else 0.6, 0.55, 3)
s.lamp(MAIN + [0, 2.5, 1.0], 1.6, 8.0, "flamme", 2.4, 1.3, 3)
SHELVES = [y for y in (-8.0, -7.35, -6.7)] ; HIGH = [-5.2, -4.45, -3.7, -2.95, -2.2]
LIGHTS = []
for y in HIGH[::2]:
    for k in range(9):
        a = np.pi * (0.06 + 0.88 * k / 8); q, d = rim(a, y)
        if q is not None:
            LIGHTS.append(q - d * 0.30 + [0, -0.02, 0]); s.lamp(LIGHTS[-1] + [0, 0.42, 0], 0.55, 2.6, "flamme", 0.0, 0.34, 3)
s.more.update({"teinte": "flamme", "force": 1.9, "clarte": 0.45, "battement": 3, "poussieres": [70, 0.05, 0.4]})
s.solid["sol"] = ["moellon", "pave", 3.2, 0.0, False, 0.0, 0.0]; s.solid["planches"] = ["ecorce", "ecorce", 1.2, 0.0, True, 0.0, 0.0]; s.alive["livre"] = [0.0, 0.0, 0.8, True]; s.alive["rouleau"] = [0.10, 0.6, 0.06, False]
s.sol(moss=0.0, swell=0.006)
s.spots()
wood = Shape()
for y in SHELVES + HIGH:   # une planche tout autour, et ses livres, dos vers nous
    line = []
    for a in np.linspace(0.0, np.pi, 90):
        q, d = rim(a, y + 0.2)
        if q is not None and abs(q[0]) < 11.5:
            line.append((q, d))
    pts = np.array([q - d * 0.10 for q, d in line]); front_ = {}
    for side in (1, -1):   # et jusqu'à nous, le long des côtés
        for z in np.arange(-1.4, 4.4, 0.35):
            x = s.edge_x(side, y + 0.2, z); line.append((np.array([x, y + 0.2, z]), np.array([side, 0, 0.0])))
    order = pts[np.argsort(np.arctan2(-(pts[:, 2] + 1.5), pts[:, 0]))]; full = np.concatenate([[[s.edge_x(1, y + 0.2, z) - 0.10, y, z] for z in (4.2, 2.0, 0.0)], order[1:-1], [[s.edge_x(-1, y + 0.2, z) + 0.10, y, z] for z in (0.0, 2.0, 4.2)]]); full[:, 1] = y
    n = 110; path = spline(full[:: max(len(full) // 40, 1)], n); s.limb(wood, path, 0.24, 6, 0.0, 1, 0.0, 1.2, 0.0, 0.18)
    dist = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); t = 0.2; gap = 0
    while t < dist[-1] - 0.3:
        q = np.array([np.interp(t, dist, path[:, j]) for j in range(3)]); q2 = np.array([np.interp(t + 0.1, dist, path[:, j]) for j in range(3)]); v = unit(q2 - q); inward = np.array([v[2], 0, -v[0]]); inward = inward if inward @ (np.array([0, 0, -1.5]) - q * [1, 0, 1]) > 0 else -inward
        if r.random() < 0.035:
            t += r.uniform(0.3, 0.9); continue
        h = r.uniform(0.44, 0.60); lean = r.normal() * 0.05 + (0.30 if r.random() < 0.04 else 0); s.put("livre_%d" % r.integers(6), q + [0, 0.03, 0] + inward * 0.02, -np.arctan2(inward[0], inward[2]), h, unit(np.array([0, 1, 0]) + v * lean)); t += h * r.uniform(0.26, 0.36)
s.shapes["planches"] = wood
for q in LIGHTS:
    s.put("cierge_%d" % r.integers(2), q, 0.0, 0.7)
for x, z, yaw in DESKS:   # un pupitre, un registre ouvert, une bougie
    g = s.y(x, z); s.thing("table", (x, g, z), yaw, 0.95); f = np.array([np.sin(yaw), 0, np.cos(yaw)]); side = np.array([f[2], 0, -f[0]])
    for sg in (-1, 1):
        s.put("bloc_0", np.array([x, g + 1.08, z]) + side * sg * 0.21, -yaw, box=(0.20, 0.025, 0.28), up=unit(np.array([0, 1, 0]) + side * sg * -0.16), tone=0.98)
    s.put("cierge_0", np.array([x, g + 1.04, z]) + side * 0.62, 0.0, 0.85); s.thing("banc", tuple(np.array([x, g, z]) - f * 0.9), yaw, 0.8)
    for k in range(5):
        s.put("livre_%d" % r.integers(6), np.array([x, g + 0.06 + 0.14 * k, z]) - side * 1.25 + r.normal(size=3) * [0.04, 0, 0.04], r.normal() * 0.4, 0.55, (1, 0.02, 0))
# Le grand livre, sur son lutrin de pierre ; celui qui écrit est derrière.
for k in range(6):
    s.put("bloc_%d" % (k % 4), MAIN + [0, 0.18 + 0.32 * k, 0], 0.1 * k, box=(0.95 - 0.10 * k, 0.17, 0.62 - 0.05 * k))
for sg in (-1, 1):
    s.put("bloc_1", MAIN + [sg * 0.86, 2.14, 0.10], 0.0, box=(0.84, 0.10, 1.05), up=unit(np.array([-sg * 0.20, 1, 0.42])), tone=0.98)
for x in (-1.9, 1.9):
    for k in range(3):
        s.put("cierge_%d" % (k % 2), MAIN + [x + 0.12 * k, 0.02, 0.5 - 0.22 * k], 0.0, 1.5 + 0.3 * k)
for i in range(16):   # les rôles des derniers arrivés, pendus à la voûte
    a = np.pi * (0.07 + 0.86 * i / 15); d = np.array([np.cos(a) * 1.15, 0, -np.sin(a)]); q = np.array([0, -1.5, -1.5]) + d * r.uniform(4.0, 5.4); s.put("rouleau_%d" % (i % 2), q, np.arctan2(-d[0], d[2]) * -1 + np.pi / 2 * 0, r.uniform(0.7, 1.0), light=(1.0, 0.7))
for x, z, yaw in ((-6.9, -5.2, 1.2), (7.2, -2.0, -1.2)):
    s.thing("echelle", (x, s.y(x, z) - 0.02, z), yaw + np.pi, 1.05)
s.more["noyes"] = [[0.0, round(float(MAIN[1]) + 0.35, 2), -11.0], [-6.4, round(s.y(-6.4, -8.4), 2), -8.4], [6.6, round(s.y(6.6, -5.8), 2), -5.8]]
s.write()
