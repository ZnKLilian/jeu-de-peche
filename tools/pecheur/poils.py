"""Poils du pêcheur : mèches découpées sur la barbe, la moustache, les sourcils et les cheveux, plumes des mouches, franges de l'écharpe.

Chaque mèche est un ruban creux qui suit sa masse sculptée (tete.py). Toutes lisent la même petite image : huit mèches peintes brin à brin.
"""
import os

import cv2

import tete
from atelier import BIND, BONES, BROW, F, STACHE, TAU, blur, noise, np, step, tangents, to, unit, v3
from matieres import HAIR, SCARF

HEAD = BIND["tete"]
WIDE, TALL, KINDS = 1024, 1024, 8                 # huit bandes : 0-4 mèches, 5 fil de laine, 6-7 plumes
RNG = np.random.default_rng(1207)


def paint(folder, draft):
    """Image des mèches : clarté et découpe, puis normale des brins."""
    k = 2 if draft else 1; w, hgt = WIDE // KINDS // k, TALL // k; col = np.zeros((hgt, WIDE // k), F); alpha = np.zeros_like(col); high = np.zeros_like(col); v = np.linspace(0, 1, hgt)[:, None]; x = np.linspace(-1, 1, w)[None]; rng = np.random.default_rng(7)
    for i in range(KINDS):
        c, a, h = np.zeros((hgt, w), F), np.zeros((hgt, w), F), np.zeros((hgt, w), F)
        if i < 5:
            for j in range(46):
                x0 = rng.uniform(-.80, .80); tip = rng.uniform(-.22, .22) * (1 + .5 * (i % 3)); end = 1 - .50 * abs(x0) ** 1.6 * rng.uniform(.5, 1.2) - rng.uniform(0, .26); bend = rng.uniform(-.10, .10); path = x0 * (1 - .72 * v**1.7) + tip * v**2 + bend * np.sin(v * rng.uniform(3, 7) + rng.uniform(0, 6)) * v
                r = rng.uniform(.030, .062) * (1 - .75 * step(end - .35, end, v)); d = np.abs(x - path) / r; dome = np.sqrt(np.clip(1 - d * d, 0, 1)) * (v < end); z = dome * r * 8 + rng.uniform(0, .5); on = (dome > 0) & (z > h); lum = rng.uniform(.62, 1.06) * (.72 + .28 * dome); c = np.where(on, lum, c); h = np.where(on, z, h); a = np.maximum(a, np.clip(dome * 2.2, 0, 1) * (rng.random() > .0))
        elif i == 5:                                       # fil de laine torsadé, effiloché au bout
            for j in range(3):
                path = .30 * np.sin(v * 34 + j * TAU / 3) * (1 - .6 * v) + (j - 1) * .5 * step(.72, 1, v); r = .30 * (1 - .35 * v); d = np.abs(x - path) / r; dome = np.sqrt(np.clip(1 - d * d, 0, 1)) * (v < .97 - .05 * j); z = dome + .4 * np.cos(v * 34 + j * TAU / 3); on = (dome > 0) & (z > h); c = np.where(on, .66 + .34 * dome, c); h = np.where(on, z, h); a = np.maximum(a, np.clip(dome * 3, 0, 1))
        else:                                              # plume de coq : hampe et barbes
            env = np.sin(np.pi * np.clip(v * .92 + .05, 0, 1)) ** .6 * (.80 if i == 6 else .55); barb = .5 + .5 * np.sin((v * 92 - np.abs(x) * 9) * 2.0 + 1.5 * np.sin(v * 25)); a = ((np.abs(x) < env * (.80 + .20 * barb)) & (barb > .16)).astype(F); c = (.62 + .38 * barb) * (1 - .25 * np.abs(x)); shaft = np.abs(x) < .055 * (1 - .6 * v); c = np.where(shaft, 1.1, c); a = np.maximum(a, shaft * (v < .96)); h = barb * .5 + shaft
        s = np.s_[:, i * w:(i + 1) * w]; col[s], alpha[s], high[s] = c, a, h
    fill = col.copy(); known = alpha > .3                  # la couleur déborde sous la découpe
    for _ in range(12):
        m = blur(known.astype(F), 2.0); f = blur(fill * known, 2.0) / np.maximum(m, 1e-3); fill = np.where(known, fill, np.where(m > .02, f, .8)); known = known | (m > .02)
    gx, gy = np.gradient(blur(high, .8), axis=1), np.gradient(blur(high, .8), axis=0); n = unit(np.stack([-gx * 5 * k, gy * 5 * k, np.ones_like(gx)], -1)); b = lambda q: np.round(np.clip(q, 0, 1) * 255).astype(np.uint8); g = b(fill)
    cv2.imwrite(os.path.join(folder, "poils.webp"), np.dstack([g, g, g, b(alpha)]), [cv2.IMWRITE_WEBP_QUALITY, 92]); cv2.imwrite(os.path.join(folder, "poils_n.webp"), b(n * .5 + .5)[..., ::-1], [cv2.IMWRITE_WEBP_QUALITY, 90])


class Locks:
    def __init__(self):
        self.p, self.n, self.uv, self.t, self.c, self.w, self.count = [], [], [], [], [], [], 0

    def ribbon(self, path, normal, wide, kind, tint, weights, hollow=.22, dark=.55, tip=.55, soft=None):
        """Ruban le long de `path` (m, 3) ; `normal` (m, 3) : dehors ; `wide` : largeur ; `dark` : ombre à la racine."""
        m = len(path); T = unit(np.gradient(path, axis=0)); side = unit(np.cross(T, normal)); N = unit(np.cross(side, T)); f = np.linspace(0, 1, m); w = wide * (.80 + .35 * np.sin(np.pi * np.clip(f * 1.1, 0, 1))) * (1 - (1 - tip) * f**2)
        for j, s in enumerate((-1, 0, 1)):
            self.p.append(path + side * (s * w / 2)[:, None] + N * ((1 - abs(s)) * hollow * w)[:, None]); self.n.append(unit((normal if soft is None else soft) + side * s * .55)); self.uv.append(np.stack([np.full(m, (kind + .5 + s * .47) / KINDS), .004 + .992 * f], -1)); k = dark + (1 - dark) * step(0, .55, f); self.c.append(np.concatenate([(np.asarray(tint)[None] * k[:, None]) ** 2.2, np.ones((m, 1))], 1))
        a = self.count + np.arange(m - 1)
        for j in (0, m):
            q = a + j; self.t.append(np.concatenate([np.stack([q, q + m, q + 1], -1), np.stack([q + 1, q + m, q + m + 1], -1)]))
        P = np.concatenate(self.p[-3:]); W = np.zeros((len(P), len(BONES)), F)
        for b, k in (weights(P) if callable(weights) else {weights: 1.0}).items():
            W[:, BONES.index(b)] = np.broadcast_to(k, len(P))
        self.w.append(W); self.count += 3 * m


def grad(sdf, p, e=.002):
    k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F); d = sdf((p[None] + k[:, None] * F(e)).reshape(-1, 3)).reshape(4, -1, 1); return unit((d * k[:, None]).sum(0))


def cast(sdf, o, d, far=.2):
    """Surface vue de dehors, le long d'un rayon venu de loin."""
    lo, hi = 0.0, far
    for n in (90, 24):
        r = np.linspace(hi, lo, n); s = sdf((o + d * r[:, None]).astype(F)); i = int(np.argmax(s < 0))
        if not (s < 0).any():
            return None
        hi, lo = r[max(i - 1, 0)], r[i]
    return o + d * lo


def grow(sdf, root, way, long, steps, lift, wave, curl=0.0):
    """Fait pousser une mèche : elle suit `way`, glisse sur la masse, ondule, et relève sa pointe."""
    p = root.astype(F); out = [p]; nn = [grad(sdf, p[None])[0]]; d = np.asarray(way, F); ph = RNG.uniform(0, 6)
    for i in range(1, steps):
        f = i / (steps - 1); n = nn[-1]; t = d - n * (d @ n) * (.85 if f < .8 else .4); s = np.cross(n, t); t = unit(t + s * wave * np.sin(f * 4.2 + ph) + n * (curl * f)); q = p + t * long / (steps - 1); near = float(sdf(q[None])[0]); want = lift * (.45 + f * .9)
        if near < want:
            q = q + grad(sdf, q[None])[0] * (want - near)
        out.append(q); nn.append(grad(sdf, q[None])[0]); p = q
    return np.array(out), np.array(nn)


def grey(lo=.92, hi=1.28):
    k = RNG.uniform(lo, hi); return HAIR * F([1.03, 1.0, .965]) * k if RNG.random() > .16 else HAIR * F([.80, .76, .72]) * k


def build(folder, draft=False):
    paint(folder, draft); L = Locks(); H = HEAD[:3, 3].astype(F); beard, hair, face = tete.beard_volume, tete.hair_volume, tete.skull
    beard_w = tete.beard_weights; put = lambda path, nn, wide, kind, tint, w, **k: L.ribbon(path + H, nn, wide, kind, tint, w, **k)
    # Barbe : rangs du bas vers le haut, chaque rang couvre la racine du précédent.
    rows = [(-.056, 12, .80, .062, 1.0), (-.036, 18, 1.0, .072, 1.0), (-.016, 23, 1.15, .076, 1.0), (.004, 26, 1.28, .076, .95), (.022, 28, 1.36, .072, .9), (.038, 29, 1.44, .066, .85), (.054, 30, 1.50, .060, .8), (.068, 28, 1.55, .052, .75), (.082, 25, 1.58, .044, .7), (.096, 20, 1.60, .038, .65)]
    for y, n, wide, long, big in rows:
        for i in range(n):
            t = ((i + RNG.uniform(-.3, .3)) / (n - 1) - .5) * 2 * wide
            if y > .062 and abs(t) < (.12 if y < .075 else .32 if y < .09 else .46):
                continue
            o = v3(0, y + RNG.uniform(-.006, .006) + .030 * max(abs(t) - .5, 0) * (y > .03), -.030); root = cast(beard, o, v3(np.sin(t), 0, -np.cos(t)))
            if root is None:
                continue
            way = unit(v3(np.sin(t) * .28, -1, -.22 * np.cos(t)) + RNG.normal(0, .07, 3)); path, nn = grow(beard, root - .003 * v3(np.sin(t), 0, -np.cos(t)), way, long * RNG.uniform(.8, 1.2), 6, .0020, .20, .07); put(path, nn, .0165 * big * RNG.uniform(.85, 1.15), RNG.integers(0, 5), grey(), beard_w, dark=.62)
    for side in (-1, 1):                                    # pattes : jusque sous le chapeau
        for i in range(30):
            y = RNG.uniform(.112, .212); z = RNG.uniform(-.040, .004) + .20 * max(y - .16, 0); root = cast(beard if y < .165 else face, v3(0, y, z), v3(side, 0, -.12))
            if root is None:
                continue
            path, nn = grow(beard if y < .165 else face, root, unit(v3(side * .05, -1, -.18) + RNG.normal(0, .06, 3)), RNG.uniform(.040, .058), 5, .0016, .12, .04); put(path, nn, .0125, RNG.integers(0, 5), grey(.86, 1.12), beard_w, dark=.75)
    # Moustache : épaisse, tombante, elle couvre la lèvre et rejoint la barbe.
    for side, n in ((1, "d"), (-1, "g")):
        for i in range(30):
            f = np.clip((i % 15) / 14 + RNG.uniform(-.02, .02), 0, 1); lay = i // 15; root = cast(face, v3(side * (.0010 + .0300 * f), .1080 - .0070 * f**2 - .0065 * lay, -.05), v3(side * .18 * f, .0, -1)); a = .18 + .92 * (1 - f) ** 1.2; way = v3(side * np.sin(a), -np.cos(a) * .85, -.22); m = 6; long = RNG.uniform(.046, .058) * (1.08 - .24 * f); s = np.linspace(0, 1, m)[:, None]
            path = root + unit(way) * long * s + v3(side * .003, -.016, .010) * s**2 + v3(0, 0, -.0075 + .003 * lay) * np.sin(np.clip(s * 2.2 + .25, 0, np.pi)) + RNG.normal(0, .0018, 3) * s; nn = unit(np.stack([side * (.25 + .9 * s[:, 0]), .30 - .2 * s[:, 0], -np.ones(m)], -1)); put(path.astype(F), nn, .0135 * RNG.uniform(.85, 1.15), RNG.integers(0, 5), grey(.96, 1.30), "moustache_" + n, dark=.70, hollow=.30, tip=.45)
        # Sourcils broussailleux.
        for i in range(34):
            f = np.clip((i % 17) / 16 + .03 * (i // 17), 0, 1); x, y, z = .0125 + .052 * f, .1965 + .0085 * np.sin(f * 2.4) - .0065 * f**2, 0; root = cast(face, v3(side * x, y - .0045 + .0040 * (i % 3), -.02), v3(side * .30 * f, 0, -1)); way = unit(v3(side * (.75 + .45 * f), .60 - .95 * f, -.16 + .08 * f) + RNG.normal(0, .10, 3)); path, nn = grow(face, root + v3(0, 0, -.0012), way, RNG.uniform(.018, .027), 5, .0024 + .0010 * (i % 3), .10, .16); put(path, nn, .0120, RNG.integers(0, 5), grey(.86, 1.18), "sourcil_" + n, dark=.75, hollow=.25)
    # Cheveux : longs dans la nuque, ils sortent du chapeau et se relèvent sur le col.
    for lay, (y, n, long, spread) in enumerate([(.072, 18, .066, 1.25), (.098, 22, .080, 1.50), (.125, 25, .088, 1.66), (.155, 26, .094, 1.76), (.185, 24, .100, 1.88)]):
        for i in range(n):
            t = ((i + RNG.uniform(-.3, .3)) / (n - 1) - .5) * 2 * spread; root = cast(hair, v3(0, y + RNG.uniform(-.006, .006), .024), v3(np.sin(t), 0, np.cos(t)))
            if root is None or abs(np.sin(t)) > .80 and np.cos(t) * .11 + .024 < .040 and y < .165:
                continue
            path, nn = grow(hair, root, unit(v3(np.sin(t) * .10, -1, .10 * np.cos(t) + .05) + RNG.normal(0, .06, 3)), long * RNG.uniform(.8, 1.2), 7, .0022 + .0005 * lay, .24, .14); put(path, nn, .0180 * RNG.uniform(.85, 1.15), RNG.integers(0, 5), grey(.84, 1.16), "tete", dark=.66)
    # Plumes des mouches piquées au ruban.
    M = BIND["chapeau"]
    for u, col, k in tete.FLIES:
        P0 = tete.crown_at(np.array([u], F), np.array([.040], F), .0075)[0]; n = unit(P0 * v3(1, 0, 1)); s = v3(-n[2], 0, n[0])
        for j in range(9):
            a = (j - 4) * .27 + RNG.uniform(-.06, .06); long = RNG.uniform(.036, .050) * (1 - .10 * abs(j - 4) * .5); f = np.linspace(0, 1, 5)[:, None]; way = v3(0, np.cos(a), 0) + s * np.sin(a) + n * .20; path = P0 + n * .0015 * (j % 3) + way * long * f + n * .013 * f**2 - v3(0, .009, 0) * f**2; L.ribbon(to(M, path.astype(F)), np.tile(n, (5, 1)), .0092, 6 + j % 2, col * RNG.uniform(.85, 1.35), "chapeau", dark=.8, hollow=.15, tip=.9)
    if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "accessoires.py")):
        import accessoires
        for p, nn, w in accessoires.fringe(RNG):
            L.ribbon(p, nn, w, 5, SCARF * F([1.25, 1.0, 1.0]) * RNG.uniform(.85, 1.15), "echarpe_2", dark=.9, hollow=.3, tip=1.0)
    p, n, uv, t, c, w = (np.concatenate(q) for q in (L.p, L.n, L.uv, L.t, L.c, L.w)); return p.astype(F), n.astype(F), tangents(p, n, uv, t), uv.astype(F), w, t, c.astype(F)
