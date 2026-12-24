"""Le passage entre les mondes : un canal de nuit, coupé par une colline qu'il traverse sous une voûte de pierre.

La barque du Passeur le suit (scripts/fx/voyage_show.gd). Du côté de l'étang : roseaux, nénuphars, saules. Sous la voûte :
des cierges dans les niches. Du côté de la rivière : perches et draps blancs, lanternes, lavandière. L'eau est à y = 0."""
import numpy as np
from atelier import F, Place, Scene, Shape, Volume, arch, noise, rock, rgb, smax, smin, spline, step, tube, unit
from kit import candle, cloth, curtain, ribbons, typha

HILL = -19.0


def way(z):
    """Milieu du canal (le même calcul que VoyageShow.way)."""
    return 1.5 * np.sin(z * 0.10 + 0.6)


def shape(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]; flat = p * np.array([1, 0, 1], F); a = np.abs(x - way(z)); w = 3.7 + 0.8 * noise(flat, 0.16, 3)
    bank = -2.2 + (2.9 + 0.5 * noise(flat, 0.3, 4, 2)) * step(w - 0.6, w + 1.7, a) + 0.20 * np.maximum(a - w - 1.7, 0) + 0.12 * noise(flat, 1.3, 5)
    bump = np.exp(-((z - HILL) / 5.2) ** 4); top = -1.5 + (9.0 + 1.2 * noise(flat, 0.22, 6, 2)) * bump + 0.25 * noise(p, 0.9, 7, 2)
    hollow = np.where(y > 0, np.hypot(a / 2.75, y / 3.55), a / 2.75); tunnel = (1.0 - hollow) * 2.75
    return smin(y - bank, smax(y - top, tunnel, 0.25), 0.6)


def keep(p, n):
    return (np.abs(p[:, 0]) < 15.5) & (p[:, 1] < 11.5)


s = Scene.__new__(Scene); s.r = np.random.default_rng(7); s.high = 0.9; s.first = False; s.top = 11.0; s.warp = 0
Place.__init__(s, "passage", Volume((-16, -3.0, -52), (16, 12.0, 16), 0.12, shape, "v3")); r = s.r
s.vol.light((0.22, 0.10), (), None, False, 0.05); s.blocks()
for k in range(4):
    s.shapes["massette_%d" % k] = typha(200 + k)
for k in range(2):
    s.shapes["filasse_%d" % k] = curtain(250 + k); s.shapes["cierge_%d" % k] = candle(520 + k); s.shapes["drap_%d" % k] = cloth(1130 + k, 1.5, 1.7)
    s.shapes["vallisnerie_%d" % k] = ribbons(220 + k, 22, 1.0, 0.018, [('3a4a2a', '4c6c38', '8aa052'), ('3a4a2a', '5a7440', '98a85a')])
NICHES = [(side, z) for z in (-15.4, -17.8, -20.2, -22.6) for side in (-1, 1)]
for side, z in NICHES:
    q = np.array([way(z) + side * 2.55, 0.62, z]); s.lamp(q + [-side * 0.15, 0.55, 0], 1.3, 4.2, "flamme", 0.8 if side > 0 else 0.0, 0.55, 3)
LAMPS = [(1, 5.6), (-1, -5.2), (1, -30.5), (-1, -37.0), (1, -43.5)]
for side, z in LAMPS:
    x = way(z) + side * 4.9; s.lamp((x - side * 0.45, s.y(x, z) + 1.66, z + 0.05), 1.2, 5.2, "lampe", 1.5, 0.9, 3)
s.more.update({"teinte": "flamme", "force": 2.0, "clarte": 0.75, "battement": 3})
s.solid["sol"] = ["glaise", "limon", 5.0, 0.95, False, 0.0, 0.0]
s.p, s.n = s.ground("sol", keep, moss=0.62, moss_low=0.02, moss_high=0.25)
whole = s.shapes.pop("sol"); p, n, uv, c, t = whole.arrays(); deep = p[t][:, :, 1].min(1) < 0.0       # le lit à part, avec la ligne d'eau : reflété, il dépasserait de l'eau
for name, pick in (("sol", ~deep), ("lit", deep)):
    s.shapes[name] = Shape().add(p, t[pick], c, uv, n)
s.solid["lit"] = s.solid["sol"]
z = r.uniform(-50, 14, 26000); x = way(z) + r.choice([-1, 1], 26000) * r.uniform(2.4, 11, 26000); y = s.vol.ground(x, z, 11.0, -2.3); ok = np.isfinite(y)
s.Q = np.stack([x, y, z], -1)[ok]; s.N = s.vol.normal(s.Q); s.AO, s.SKY = s.vol.clarity(s.Q); s.flat = step(0.6, 0.9, s.N[:, 1]); s.close = np.ones(len(s.Q)); s.clear = s.close
pond = step(HILL + 4, HILL + 8, s.Q[:, 2]); river = step(HILL - 4, HILL - 8, s.Q[:, 2]); shore = step(-1.3, -0.7, s.Q[:, 1]) * step(0.5, 0.0, s.Q[:, 1])
for i in s.scatter(shore * pond, 60, 0.62, 0.8, 0.35, 1):
    s.put("massette_%d" % r.integers(4), s.Q[i], r.random() * 6.28, r.uniform(0.36, 0.62))
for i in s.scatter(shore * river * 0.6, 14, 1.0, 0.8, 0.35, 2):
    s.put("massette_%d" % r.integers(4), s.Q[i], r.random() * 6.28, r.uniform(0.30, 0.5))
for i in s.scatter(step(-0.2, 0.2, s.Q[:, 1]) * step(3.4, 2.2, s.Q[:, 1]), 170, 0.35, 0.6, 0.4, 3):
    s.put("vallisnerie_%d" % r.integers(2), s.Q[i], r.random() * 6.28, r.uniform(0.4, 0.9), s.N[i])
s.rocks(26, 130, (0.25, 0.7))
wood, rope = Shape(), Shape(); hemp = np.array([*rgb('a89468'), 0.0])
# La voûte : un arc de pierres à chaque bout, son mur autour, et des niches pleines de cierges.
for z, seed in ((HILL + 4.35, 1), (HILL - 4.35, 2)):
    c = way(z); arch(s, (c, 0.05, z), 2.72, 0.4, 0.02, np.pi - 0.02, 0.36, 0.45, seed=seed)
    for side in (-1, 1):
        for k in range(5):
            s.put("bloc_%d" % (k % 4), (c + side * 3.12, -0.75 + 0.36 * k, z), 0.0, box=(0.38, 0.18, 0.46))
        s.wall((c + (3.45 if side > 0 else -6.4), -0.4, z - np.sign(z - HILL) * 0.15), (1, 0, 0), 2.95, 3.6, (0.42, 0.21, 0.36), 0.02, 1.4, seed=seed * 5 + side)
for side, z in NICHES:
    x = way(z) + side * 2.62; s.put("bloc_0", (x + side * 0.05, 0.50, z), 0.0, box=(0.26, 0.09, 0.55))
    for k in range(4):
        s.put("cierge_%d" % r.integers(2), (x - side * r.uniform(0.02, 0.16), 0.58, z - 0.36 + 0.24 * k), r.random() * 6.28, r.uniform(0.6, 1.15))
under = s.p[(s.n[:, 1] < -0.3) & (s.p[:, 1] > 1.2) & (np.abs(s.p[:, 0] - way(s.p[:, 2])) > 2.0) & (s.p[:, 0] < way(s.p[:, 2]))]      # la caméra passe à droite : rien n'y pend
for q in under[r.permutation(len(under))[:46]]:
    s.put("filasse_%d" % r.integers(2), q, r.random() * 6.28, r.uniform(0.5, 1.2))
for i, (side, z) in enumerate(LAMPS):
    x = way(z) + side * 4.9; s.thing("poteau_lanterne", (x, s.y(x, z) - 0.05, z), side * np.pi / 2, 1.05); s.thing("lanterne", (x - side * 0.45, s.y(x, z) + 2.04, z), 0.4, 1.0)
# Côté étang : des saules, un arbre mort, une barque tirée sur la rive, des nénuphars.
for side, z, t, k in ((-1, 8.6, 1.0, 0), (1, 0.4, 0.95, 1), (-1, -8.2, 0.9, 1), (1, 12.4, 1.0, 0)):
    x = way(z) + side * 8.0; s.thing("saule_%d" % k, (x, s.y(x, z) - 0.1, z), r.random() * 6.28, t)
for side, z in ((1, -9.4), (-1, 2.4)):
    x = way(z) + side * 6.2; s.tree(wood, (x, s.y(x, z), z), 5.2, 0.30, 11 + side, (-side * 0.8, 0), 6)
x = way(3.0) + 5.4; s.thing("barque_bleue", (x, s.y(x, 3.2) + 0.05, 3.2), 0.5, 1.1, -0.16)
for i in range(30):
    z = r.uniform(-12, 14); side = r.choice([-1, 1]); x = way(z) + side * r.uniform(1.75, 3.4); s.thing("nenuphar" if i % 4 else "nenuphar_fleur", (x, 0.0, z), r.random() * 6.28, r.uniform(0.30, 0.55))
# Côté rivière : des perches, des draps qui sèchent dans le brouillard, une lavandière au bord.
for (sa, za), (sb, zb), n in (((-1, -27.0), (-1, -32.4), 4), ((1, -33.6), (1, -39.6), 4), ((-1, -40.0), (1, -41.6), 6)):
    A = np.array([way(za) + sa * 5.0, 0, za]); B = np.array([way(zb) + sb * 5.0, 0, zb])
    for q in (A, B):
        q[1] = s.y(q[0], q[2]); s.limb(wood, spline([q - [0, 0.4, 0], q + [0.03, 1.5, 0], q + [0, 3.4, 0]], 10), np.linspace(0.09, 0.06, 10), 8, 0.08, 2, 0.6); q[1] += 3.2
    if sa != sb:
        A[1] += 1.1; B[1] += 1.1
    path = spline([A, (A + B) / 2 - [0, 0.32, 0], B], 40); tube(rope, path, 0.02, 5, hemp); yaw = np.arctan2(B[2] - A[2], B[0] - A[0])
    for k in range(n):
        if sa == sb or k not in (2, 3):
            s.put("drap_%d" % (k % 2), path[int(40 * (k + 0.6) / (n + 0.2))], yaw, r.uniform(0.9, 1.1), light=(1.0, 0.9))
x = way(-35.0) - 4.0; s.thing("lavandiere", (x, max(s.y(x, -35.0), 0.02), -35.0), np.pi / 2, 1.1)
for id_, side, z, d, t in (("ex_voto", 1, -26.2, 5.6, 0.8), ("calvaire_croix", -1, -25.4, 5.2, 1.2), ("pierre_levee_0", 1, -47.0, 5.4, 1.6), ("pierre_levee_1", -1, -46.0, 5.6, 1.7), ("totem", 1, -12.6, 5.4, 1.0), ("tombe_croix", -1, -12.0, 5.4, 1.1)):
    x = way(z) + side * d; s.thing(id_, (x, s.y(x, z) - 0.05, z), -side * np.pi / 2 * (0.7 if z < HILL else 1), t)
s.shapes["bois"], s.shapes["cordes"] = wood, rope
s.write()
