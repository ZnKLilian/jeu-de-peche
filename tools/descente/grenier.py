"""Zone 12 de l'Étang, Le Grenier du Guetteur : tout ce qu'il a pris, il l'a gardé. Chaque chose pend à son fil, à sa place. (Voir atelier.py.)

Sur les gradins, des rangées bien droites de petites choses ; au-dessus, les grandes, pendues sans jamais se toucher. Et des
yeux, dans le noir, qui comptent."""
import numpy as np
from atelier import Scene, Shape, model, rgb, spline, step, tube, unit
from kit import candle

s = Scene("grenier", 251, left=[(3.7, -8.4), (4.9, -7.0), (6.1, -5.5)], right=[(3.9, -8.5), (5.2, -7.2), (6.5, -5.8)], back=[(5.2, -8.4), (6.8, -7.1), (8.4, -5.7)],
          warp=0.35, rough=0.14, fine=0.03, bed=0.0, soft=0.14, join=0.2, hang=0.12, bump=0.08, slope=0.03, floor=0.06)
r = s.r; s.blocks()
for k in range(2):
    s.shapes["cierge_%d" % k] = candle(1210 + k)
HUNG = []   # (objet, x, z, bas de l'objet, lacet, taille)
BIG = ["barque_rouge", "charrette", "barque_bleue", "moulin_roue", "puits", "brouette", "table", "charrue", "epave", "barque_retournee", "etal", "banc", "echelle", "tonneaux", "maison_1", "charrette_renversee", "barque_bleue", "portillon", "tableau", "moulin_vent_ailes"]
PLACES = [(-5.0, -4.0, -4.6), (5.2, -3.4, -5.2), (-7.8, -1.0, -3.9), (7.9, -6.6, -4.6), (-4.4, -8.6, -5.6), (4.4, -8.8, -4.2), (8.4, 0.2, -4.2), (-8.6, -7.4, -4.4), (0.6, -13.6, -5.8), (-6.8, -13.4, -5.0), (7.4, -13.0, -5.2), (-3.4, -5.8, -3.0), (3.4, -5.6, -6.6), (-2.2, -10.4, -3.6), (3.2, -18.6, -6.4), (-10.6, -11.0, -5.2), (11.2, -10.4, -5.0), (6.0, 2.0, -5.6), (-6.0, 2.4, -5.6), (-3.8, -18.0, -5.0)]
for id_, (x, z, y) in zip(BIG, PLACES):
    HUNG.append((id_, x, z, y, r.uniform(-0.9, 0.9), 0.55 if id_ == "maison_1" else 0.8 if id_ in ("epave", "etal", "puits", "moulin_roue") else 0.5 if id_ == "moulin_vent_ailes" else 1.0))
LAMPS = []
for i in range(15):
    x, z = [(-3.0, -3.0), (3.2, -2.4), (-6.2, -5.6), (6.4, -5.0), (-2.6, -7.6), (2.6, -7.2), (-7.0, 0.8), (7.2, -1.8), (0.4, -10.8), (-5.4, -11.0), (5.8, -10.8), (-9.2, -9.2), (9.6, -8.4), (-1.6, -16.0), (3.0, -15.4)][i]; y = r.uniform(-6.0, -2.6); LAMPS.append((x, y, z))
    s.more.setdefault("balance", []).append(["lanterne", x, round(y, 2), z, 0.0, 1.3, 0.07]); s.lamp((x, y - 0.42, z + 0.12), 1.2, 4.6, "flamme", 1.1 if z > -6 and i % 2 == 0 else 0.0, 0.75, 3)
CANDLES = []
for side, rows in ((-1, (-8.4, -7.0, -5.5)), (1, (-8.5, -7.2, -5.8))):
    for y in rows:
        for z in np.arange(3.0, -8.5, -2.3):
            x = s.edge_x(side, y - 0.25, z) + side * 0.30; g = s.y(x, z, y + 1.0); CANDLES.append(np.array([x, g, z])); s.lamp((x, g + 0.5, z + 0.05), 0.5, 2.4, "flamme", 0.0, 0.36, 3)
s.more.update({"teinte": "flamme", "force": 1.8, "clarte": 0.38, "battement": 3, "poussieres": [60, 0.05, 0.4]})
s.solid["sol"] = ["moellon", "pave", 3.2, 0.0, False, 0.0, 0.0]
s.sol(moss=0.0, swell=0.012)
s.spots()
rope = Shape(); hemp = np.array([*rgb('8f7d58'), 0.0])
for id_, x, z, y, yaw, size in HUNG:   # quatre brins se rejoignent, puis un seul fil monte
    t = model(id_).reshape(-1, 3); lo, hi = t.min(0) * size, t.max(0) * size; s.thing(id_, (x, y - lo[1], z), yaw, size); c, si = np.cos(yaw), np.sin(yaw); top = y + hi[1] - lo[1]; knot = np.array([x, top + 0.7, z])
    for sx, sz in ((-0.32, -0.32), (0.32, -0.32), (0.32, 0.32), (-0.32, 0.32)):
        px, pz = (lo[0] + hi[0]) / 2 + sx * (hi[0] - lo[0]), (lo[2] + hi[2]) / 2 + sz * (hi[2] - lo[2]); near = t[np.argsort((t[:, 0] * size - px) ** 2 + (t[:, 2] * size - pz) ** 2)[:40]]; h = near[:, 1].max() * size
        a = np.array([x + c * px + si * pz, y - lo[1] + h, z - si * px + c * pz]); tube(rope, spline([a, (a + knot) / 2, knot], 5), 0.018, 4, hemp)
    tube(rope, spline([knot, knot + [0, (0.2 - knot[1]) / 2, 0], [x, 0.2, z]], 5), 0.026, 5, hemp)
for x, y, z in LAMPS:
    tube(rope, spline([[x, y, z], [x, y / 2, z], [x, 0.2, z]], 5), 0.014, 4, hemp)
s.shapes["cordes"] = rope; s.alive["cordes"] = [0.0, 0.0, 0.0, False]
for q in CANDLES:
    s.put("cierge_%d" % r.integers(2), q, 0.0, r.uniform(0.6, 1.0))
small = ["jarres", "paniers", "sacs", "seaux", "caisse", "tonneau", "nasses", "enclume", "bouee", "billot", "ruches", "borne_chemin", "effigie_tete", "effigie_tete_cornue", "ancre"]
for side, rows in ((-1, (-8.4, -7.0, -5.5)), (1, (-8.5, -7.2, -5.8))):   # les étagères : une chose, un espace, une chose
    for j, y in enumerate(rows):
        s.coping(side, y, 4.2, -9.0, (0.36, 0.10, 0.42), 0.10)
        for i, z in enumerate(np.arange(1.9, -8.6, -2.3)):
            x = s.edge_x(side, y - 0.25, z) + side * 0.72; id_ = small[(i * 3 + j * 5 + (side > 0) * 7) % len(small)]; s.thing(id_, (x, s.y(x, z, y + 1.0) + (0.25 if "effigie" in id_ or id_ == "bouee" else 0.0), z), -side * 0.7, 0.85)
s.more["yeux"] = [[side * x, y, z, t, False, side * 0.1] for x, y, z, t in ((9.0, -3.4, -9.4, 0.8), (6.4, -2.6, -11.4, 0.6), (10.6, -4.6, -13.0, 0.9), (3.4, -2.8, -14.0, 0.7)) for side in (-1, 1)]
s.write()
