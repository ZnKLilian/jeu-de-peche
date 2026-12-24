"""Zone 14 de la Rivière, La Source : le fond, et le commencement. Deux fois plus haute que les autres. (Voir atelier.py.)

Un arbre blanc, plus vieux que l'eau. La rivière sort d'entre ses racines, et avec elle la seule lumière d'en bas. Tout ce
qui descend finit ici ; la barque du Passeur y est rangée, sa lanterne éteinte."""
import numpy as np
from atelier import Scene, Shape, noise, spline, step, unit
from kit import ball, flower, weeping

F_ = -19.7      # la berge ; l'eau est plus bas
s = Scene("source", 389, high=20.6, cell=0.125, left=[(0.0, -20.6), (3.4, F_), (4.8, -17.4), (5.9, -13.2), (7.0, -8.6), (8.0, -4.8)], right=[(0.0, -20.6), (3.6, F_), (5.0, -17.6), (6.2, -13.4), (7.3, -8.8), (8.2, -5.0)],
          back=[(0.0, -20.6), (4.0, F_), (13.5, -17.4), (16.0, -13.2), (18.0, -8.6), (20.0, -4.8)], out=(9.6, 9.6, 40.0), warp=0.75, rough=0.34, fine=0.05, bed=0.12, soft=0.45, join=0.8, hang=0.7, bump=0.30, slope=0.10, floor=0.12, rising=True)
r = s.r
GOLD = ('b99c5c', 'ecd99a', 'fffbe6')
for k in range(3):
    s.shapes["pleureur_%d" % k] = weeping(2400 + k, 4.2, ('c8b98c', 'efe2b0', 'fffdf0')); s.shapes["asphodele_%d" % k] = flower(1300 + k, ('5a6a3e', 'cfc88e', 'fffbe8'))
s.shapes["perle_0"] = ball(1, ('ffe9a8', 'fff6d0', 'ffffff'), 1.0)
AT = np.array([0.0, s.y(0.0, -11.5, -15.0), -11.5])
s.lamp((0, F_ + 1.4, -6.0), 1.9, 14.0, "lueur", 5.0, 5.0, 1); s.lamp((0, F_ + 0.2, -2.4), 1.9, 8.0, "lueur", 2.6, 3.4, 1); s.lamp((0, -11.0, -8.0), 0.9, 13.0, "pale", 2.2, 0.0, 1)
for x, y, z in ((-7.2, -11.4, -3.6), (7.4, -11.6, -4.0), (-8.2, -6.8, -4.4), (8.4, -7.0, -4.0), (-9.0, -3.4, -3.0), (9.2, -3.6, -3.4)):
    s.lamp((x, y, z), 0.7, 6.4, "lueur", 1.0, 0.0, 1)
s.more.update({"force": 1.5, "clarte": 0.85, "monte": True, "poussieres": [150, 0.09, 2.0]})
s.solid["sol"] = ["limon", "sable", 4.8, 0.95, False, 0.0, 0.0]; s.solid["tronc"] = ["ivoire", "marbre", 1.8, 0.10, True, 0.0, 0.9]
s.alive["pleureur"] = [0.40, 1.0, 0.22, False]; s.alive["asphodele"] = [0.0, 0.8, 0.55, True]; s.alive["perle"] = [0.0, 0.0, 1.8, True]
s.sol(moss=0.62, moss_low=0.0, moss_high=0.2)
s.spots(20000)
wood = Shape(); TIPS = []; m = 30; u = np.linspace(0, 1, m)
for k in range(5):   # cinq fûts tressés ne font qu'un tronc
    a = k * 1.257; w = np.stack([np.cos(a + u * 3.4), 0 * u, np.sin(a + u * 3.4)], 1) * (1.15 - 0.45 * u + 1.5 * np.exp(-u * 9))[:, None]; path = AT + w + np.stack([0.5 * np.sin(u * 2.4), -1.0 + u * (-6.4 - AT[1] + 1.0), 0 * u], 1)
    s.limb(wood, path, 1.0 * (1 - 0.42 * u + 0.5 * np.exp(-u * 9)), 18, 0.22, k, 0.1, 1.8, 0.3)
    for j in range(5):   # de chaque fût, des branches maîtresses qui passent au-dessus des gradins
        i = m - 1 - j * 2; b = a + 3.4 + j * 1.3 + r.normal() * 0.3; d = np.array([np.cos(b) * 1.25, 0, np.sin(b) * 0.8 + 0.25]); L = r.uniform(4.0, 7.0); q = path[i]
        lim = spline([q, q + d * L * 0.35 + [0, 1.5, 0], q + d * L * 0.75 + [0, 2.6, 0], q + d * L * 1.05 + [0, 2.4, 0]], 22); lim[:, 1] = np.minimum(lim[:, 1], -1.7); s.limb(wood, lim, np.linspace(0.46, 0.05, 22) * r.uniform(0.8, 1.1), 10, 0.18, k * 7 + j, 0.05, 1.4)
        for e in range(7, 22, 3):
            TIPS.append(lim[e])
        for e in (9, 14, 18):
            f = unit(d + r.normal(size=3) * 0.7 + [0, 0.1, 0]); tw = spline([lim[e], lim[e] + f * 0.9 + [0, 0.3, 0], lim[e] + f * 1.8 + [0, 0.1, 0]], 9); tw[:, 1] = np.minimum(tw[:, 1], -1.6); s.limb(wood, tw, np.linspace(0.13, 0.02, 9), 6, 0.1, e, 0.0, 1.0); TIPS += [tw[4], tw[6], tw[8]]
for k in range(17):   # les racines descendent jusqu'à l'eau, et la tiennent
    a = 0.10 + (np.pi - 0.2) * k / 16; o = np.array([np.cos(a), 0, np.sin(a)]); s.root(wood, AT + o * 1.7 + [0, 0.7, 0], o + [0, -0.3, 0], r.uniform(6, 11), r.uniform(0.30, 0.48), 90 + k, 1, 11, wander=0.5)
s.shapes["tronc"] = wood
for q in TIPS:
    if abs(q[0]) > 1.7 or q[2] < -4:   # rien ne pend dans le passage
        g = s.vol.ground(q[0], q[2], q[1] - 0.3, F_ - 1); drop = q[1] - g if np.isfinite(g) else 5.0
        s.put("pleureur_%d" % r.integers(3), q, r.random() * 6.28, float(np.clip(drop / 4.4, 0.30, 1.0)) * r.uniform(0.7, 1.0))
for i in s.scatter(s.flat * s.clear * s.close * step(-20.2, -19.9, s.Q[:, 1]), 330, 0.36, 0.9, 0.4, 2):
    s.put("asphodele_%d" % r.integers(3), s.Q[i], r.random() * 6.28, r.uniform(0.6, 1.35))
for k in range(90):   # ce qui monte de l'eau
    y = r.uniform(F_ + 0.4, -3.0); w = 1.0 - (y - F_) / 19; z = r.uniform(-10, 1); x = r.normal() * (1.5 + 2.6 * (1 - w))
    if s.vol.dist(np.array([[x, y, z]]))[0] > 0.3 and (abs(x) > 1.2 or z < -3):
        s.put("perle_0", (x, y, z), 0.0, r.uniform(0.02, 0.06), light=(1, 1))
x, z = -3.3, -4.6; g = s.y(x, z, F_ + 2.0); s.thing("barque_rouge", (x, g + 0.12, z), 0.5, 1.35, 0.0, 0.10); x, z = 3.6, -5.2; g = s.y(x, z, F_ + 2.0); s.thing("lanterne", (x, g + 0.62, z), 0.4, 1.3)
s.rocks(14, 70, (0.2, 0.7))
s.more["noyes"] = [[4.5, round(s.y(4.5, -6.6, F_ + 2.4), 2), -6.6]]   # le Passeur, assis à la fin de son voyage
s.write()
