"""Décor de l'étang, lisse et texturé, dans le style du pêcheur : deux modèles Blockbench.

  python tools/blockbench/decor.py nature|rive [taille de texture] [ombres.png]   (demande numpy et pillow)

« nature » : arbres, arbre mort, rochers, galets, souches, troncs, buissons, roseaux, nénuphars.
« rive » : planches, poutre et poteaux du ponton, barques.
Un os par élément, posé à plat sur le sol (y = 0) ; tailles reprises de scripts/world/pond_zone.gd et pond_decor.gd.
Écrit art/decor/<nom>.bbmodel.
"""
import math
import os
import sys
import zlib

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bbkit import TAU, Model, _hash, capsule, ell, fbm, noise, rot, rows, smax, smin, smooth, spline, star, tube, v3

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WHAT = sys.argv[1] if len(sys.argv) > 1 else "nature"


class Decor(Model):
    """Modèle dont chaque élément existe en deux versions : détaillée, et allégée pour le loin (os « _loin », caché)."""
    LEFT_OUT = ("branche_", "pied_", "chapeau_", "polypore_", "rameaux_bord", "tige_", "moignon")
    low = False

    def add(self, bone, name, f, nu, nv, color, lnu=None, lnv=None, **kw):
        kw.setdefault("own", "share" not in kw)
        key = kw.setdefault("share", f"{bone}/{name}")
        if not self.low:
            grids[key] = super().add(bone, name, f, nu, nv, color, **kw)
            return
        if name.startswith(self.LEFT_OUT):
            return
        for k in ("us", "vs"):
            if kw.get(k) is not None:
                a = list(kw[k])
                kw[k] = a[::2] + ([] if len(a) % 2 else a[-1:])
        super().add(bone + "_loin", name, f, lnu or max(5, round(nu * 0.55)), lnv or max(3, round(nv * 0.55)), color, hidden=True, grid=grids[key], **kw)

    def add_raw(self, bone, name, *a, **kw):
        if self.low and name.startswith(self.LEFT_OUT):
            return
        super().add_raw(bone + ("_loin" if self.low else ""), name, *a, hidden=self.low, **kw)


grids = {}
M = Decor(WHAT, os.path.join(ROOT, "resources", "palette.tres"))
C = M.pal
RNG = np.random.default_rng(11)
GRASS, WOOD, ROCK = C["grass"], C["wood"], C["rock"]
MOSS = v3(0.30, 0.38, 0.20)


def element(bone, build, *args, far=True):
    """Construit un élément, puis sa version lointaine avec le même tirage : même silhouette, moins de détails."""
    global RNG
    for low in ((False, True) if far else (False,)):
        RNG = np.random.default_rng(zlib.crc32(bone.encode()))
        M.low = low
        if low:
            M.bone(bone + "_loin", None, M.bones[bone]["origin"])
        build(bone, *args)
    M.low = False


def dark(c, k):
    return np.asarray(c) * (1 - k)


def light(c, k):
    return np.asarray(c) + (1 - np.asarray(c)) * k


def lerp(a, b, t):
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def mul(col, k):
    return np.asarray(col)[None, None] * np.asarray(k)[..., None]


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


# --- Peinture ----------------------------------------------------------------------------------------------------

def around(u, v, k, h):
    """Point de bruit sans couture autour d'un tube."""
    return np.stack([np.cos(u * TAU) * k, np.sin(u * TAU) * k, v * h], -1)


def bark(col, moss=0.6, ridge=3.2, long=5.0, seed=0):
    """Écorce : sillons verticaux, plaques, mousse au pied et sur un côté."""
    def f(u, v, P):
        q = around(u, v, ridge, long) + seed
        n = fbm(q, 1.0, 4, seed)
        groove = 1 - np.abs(noise(q * [1.5, 1.5, 0.6], 1.6, seed + 3))
        out = mul(col, 0.92 + 0.30 * n)
        out = mix(out, np.asarray(col) * 0.38, smooth(0.80, 0.98, groove))
        out = mix(out, light(np.asarray(col) * 1.15, 0.08), 0.5 * smooth(0.15, 0.5, fbm(q, 2.6, 3, seed + 9)))
        side = 0.5 + 0.5 * np.cos(u * TAU + seed)
        m = smooth(0.05, 0.45, fbm(P, 2.4, 4, seed + 5) + 0.55 * smooth(0.9, 0.0, P[..., 1]) + 0.25 * side - 0.35)
        return mix(out, mul(MOSS, 0.85 + 0.35 * fbm(P, 22, 3, 2)), moss * m)
    return f


def leaves(u, v, cu, cv, seed, size=0.62, turn=1.7):
    """Feuilles peintes, une par case d'une grille irrégulière. Renvoie (dedans, teinte, nervure, hauteur dans la feuille)."""
    x, y = u * cu, v * cv
    ix, iy = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    best = np.full(u.shape, -1.0)
    tone, rib, along = np.zeros(u.shape), np.zeros(u.shape), np.zeros(u.shape)
    zero = np.zeros_like(ix)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            i, j = ix + dx, iy + dy
            iw = np.mod(i, cu)
            h = [_hash(iw, j, zero + k, seed) for k in range(4)]
            a = (h[2] - 0.5) * 2 * turn
            px, py = x - (i + 0.2 + 0.6 * h[0]), y - (j + 0.2 + 0.6 * h[1])
            lx, ly = px * np.cos(a) - py * np.sin(a), px * np.sin(a) + py * np.cos(a)
            t = np.clip((ly / size + 1) / 2, 0, 1)                 # 0 = pointe (en bas), 1 = attache
            half = size * 0.62 * np.sin(np.pi * t ** 0.75)
            hit = (np.abs(ly) < size) & (np.abs(lx) < half) & (h[3] > best)
            best = np.where(hit, h[3], best)
            tone = np.where(hit, h[0] * 0.6 + h[1] * 0.4, tone)
            rib = np.where(hit, np.abs(lx) / np.maximum(half, 1e-3), rib)
            along = np.where(hit, t, along)
    return best >= 0, tone, rib, along


def foliage(col, cu=44, cv=22, seed=0):
    """Masse de feuillage : deux couches de feuilles peintes, dessous sombre, dessus éclairé."""
    def f(u, v, P):
        out = mul(dark(col, 0.52), np.ones_like(u))
        for k, (s, d) in enumerate(((0.80, 0.22), (0.66, 0.0))):
            hit, tone, rib, along = leaves(u, v, cu, cv, seed + k * 31, s)
            c = mul(dark(col, d), 0.74 + 0.52 * tone + 0.16 * (1 - along))
            c = mix(c, light(np.asarray(col) * 1.25, 0.05), 0.45 * smooth(0.10, 0.02, rib))
            c = c * (1 - 0.30 * smooth(0.72, 1.0, rib))[..., None]
            keep = hit if k == 0 else hit & (tone > 0.22)
            out = np.where(keep[..., None], c, out)
        up = smooth(0.05, 0.85, v)
        return out * (0.58 + 0.55 * up)[..., None] * (1 + 0.08 * fbm(np.stack([np.cos(u * TAU) * 2, np.sin(u * TAU) * 2, v * 4], -1), 1.0, 3, seed))[..., None]
    return f


def leaf_card(col):
    """Huit feuilles côte à côte, de teintes voisines, avec leur nervure."""
    def f(u, v, P):
        k = np.floor(u * 8)
        x = np.abs((u * 8) % 1.0 - 0.5) * 2
        tone = 0.92 + 0.34 * ((k * 3) % 8) / 8
        out = mul(col, tone * (0.78 + 0.34 * v))
        vein = smooth(0.07, 0.02, np.abs((v * 7 + x * 1.6) % 1.0 - 0.5) * 0.6)
        out = mix(out, light(np.asarray(col) * 1.3, 0.08), np.maximum(0.55 * smooth(0.14, 0.03, x), 0.16 * vein))
        return out * (1 - 0.22 * smooth(0.6, 1.0, x))[..., None]
    return f


def needles(col, seed=0):
    """Jupe de sapin : rameaux qui descendent, aiguilles en épi."""
    def f(u, v, P):
        n = 26
        s = (u * n) % 1.0 - 0.5
        k = np.floor(u * n)
        j = _hash(np.mod(k, n).astype(np.int64), np.zeros_like(k).astype(np.int64), np.zeros_like(k).astype(np.int64), seed)
        comb = np.sin((v * 30 + np.abs(s) * 5 + j * 6) * TAU) * 0.5 + 0.5
        out = mul(col, 0.62 + 0.42 * comb * (1 - np.abs(s)) + 0.22 * j)
        out = mix(out, light(np.asarray(col) * 1.3, 0.05), 0.40 * smooth(0.10, 0.03, np.abs(s)))
        tip = smooth(0.55, 0.05, v)
        out = mix(out, light(np.asarray(col) * 1.35, 0.06), 0.38 * tip * comb)
        return out * (0.62 + 0.42 * smooth(1.0, 0.25, v))[..., None]
    return f


def stone(col, moss=0.8, seed=0, cracks=0.75):
    """Pierre : grain, veines, éclats clairs, lichen, mousse sur le dessus, pied sombre."""
    def f(u, v, P):
        q = P + seed * 3.1
        out = mul(col, 0.95 + 0.26 * fbm(q, 2.2, 5, 1) + 0.08 * noise(q, 38, 2))
        crack = 1 - np.abs(fbm(q, 1.5, 4, 8))
        out = mix(out, np.asarray(col) * 0.42, cracks * smooth(0.965, 0.995, crack))
        out = mix(out, light(col, 0.22), 0.45 * smooth(0.18, 0.5, fbm(q, 4.5, 4, 14)))
        spots = smooth(0.30, 0.46, fbm(q, 7.5, 3, 23)) * smooth(-0.2, 0.2, noise(q, 1.7, 29))
        out = mix(out, mul(v3(0.62, 0.62, 0.46), 0.9 + 0.3 * noise(q, 45, 3)), 0.65 * spots)
        top = smooth(0.18, 0.52, P[..., 1] + 0.42 * fbm(q, 2.6, 4, 31))
        out = mix(out, mul(MOSS, 0.85 + 0.45 * fbm(q, 16, 3, 5)), moss * top)
        return out * (0.62 + 0.38 * smooth(-0.45, 0.1, P[..., 1]))[..., None]
    return f


def timber(col, axis=0, length=2.0, paint=None, wear=0.35, nails=(), seed=0, wet=None, cracks=0.8):
    """Bois débité : veines dans la longueur, fentes, bords usés, peinture écaillée en option, clous rouillés."""
    def f(u, v, P):
        a = P[..., axis]
        o = [P[..., k] for k in range(3) if k != axis]
        q = np.stack([a * 1.3, o[0] * 11, o[1] * 11], -1) + seed * 5.3
        g = fbm(q, 1.0, 4, seed)
        ring = np.sin((o[0] * 60 + o[1] * 40 + g * 5.5))
        out = mul(col, 0.96 + 0.26 * g + 0.07 * ring)
        out = mix(out, np.asarray(col) * 0.36, cracks * smooth(0.90, 0.985, 1 - np.abs(noise(q * [1.0, 0.8, 0.8], 1.3, seed + 4))) * smooth(-0.1, 0.4, noise(q, 0.4, seed + 6)))
        out = mix(out, light(np.asarray(col) * 1.2, 0.12), 0.4 * smooth(0.15, 0.55, fbm(P + seed, 5, 4, 12)))
        if paint is not None:
            chip = fbm(np.stack([a * 2.2, o[0] * 7, o[1] * 7], -1) + seed, 1.0, 5, 41)
            coat = mul(paint, 0.94 + 0.16 * fbm(P, 6, 4, 3) + 0.05 * ring)
            on = smooth(-wear - 0.03, -wear + 0.03, chip)
            edge = on * smooth(-wear + 0.12, -wear + 0.03, chip)
            out = mix(out, coat * (1 + 0.25 * edge)[..., None], on)
        for at in nails:
            d = np.linalg.norm((P - np.asarray(at)) * [1, 0.2, 1], axis=-1)
            out = mix(mix(out, v3(0.30, 0.16, 0.09), 0.5 * smooth(0.045, 0.012, d)), v3(0.16, 0.13, 0.12), smooth(0.016, 0.011, d))
        if wet:
            out = wet(out, P)
        return out
    return f


# --- Formes ------------------------------------------------------------------------------------------------------

def sphere(c, r, lump=0.20, seed=0, flat=0.72):
    """Masse arrondie bosselée, dessous aplati."""
    c, r = np.asarray(c, float), np.asarray(r, float)

    def f(u, v):
        a, b = u * TAU, (v - 0.5) * math.pi
        d = np.stack([np.cos(a) * np.cos(b), np.sin(b), np.sin(a) * np.cos(b)], -1)
        k = 1 + lump * noise(d + seed * 7.7, 2.0, seed) + lump * 0.5 * noise(d + seed * 3.3, 4.5, seed + 1)
        d = d * [1, 1, 1]
        d[..., 1] = np.where(d[..., 1] < 0, d[..., 1] * flat, d[..., 1])
        return c + d * r * k[..., None]
    return f


def bar(length, w, h, center=(0, 0, 0), basis=None, bevel=0.012, warp=0.0, power=7.0, seed=0):
    """Planche ou poutre le long de X, arêtes adoucies et bouts pleins. À échantillonner avec BAR_V."""
    c, B = np.asarray(center, float), np.eye(3) if basis is None else basis

    def f(u, v):
        a = u * TAU
        ca, sa = np.cos(a), np.sin(a)
        # Plus de points près des coins.
        n = (np.abs(ca) ** power + np.abs(sa) ** power) ** (-1 / power)
        end = np.interp(v, [0, 0.04, 0.08, 0.92, 0.96, 1], [0.0, 1.0, 1.0, 1.0, 1.0, 0.0])
        x = np.interp(v, [0, 0.04, 0.08, 0.92, 0.96, 1], [-length / 2, -length / 2, -length / 2 + bevel, length / 2 - bevel, length / 2, length / 2])
        inset = np.interp(v, [0, 0.04, 0.08, 0.92, 0.96, 1], [bevel, bevel, 0, 0, bevel, bevel])
        y, z = sa * n * (h / 2 - inset) * end, ca * n * (w / 2 - inset) * end
        k = warp * noise(np.stack([x * 1.5, ca * 0.7 + seed * 5, sa * 0.7], -1), 1.0, seed)
        return c + np.stack([x, y + k * end, z + 0.7 * k * end], -1) @ B.T
    return f


BAR_V = [0, 0.04, 0.08, 0.36, 0.64, 0.92, 0.96, 1]
CORNERS = [0, 0.088, 0.125, 0.162, 0.338, 0.375, 0.412, 0.588, 0.625, 0.662, 0.838, 0.875, 0.912, 1]


def add_bar(bone, name, length, w, h, color, mesh=None, density=1.0, **kw):
    # Les coins de la section dépendent des proportions : les angles sont ceux du carré, étirés par w et h.
    M.add(bone, name, bar(length, w, h, **kw), 0, 0, color, us=CORNERS, vs=BAR_V, mesh=mesh, density=density)


def disc(profile, center=(0, 0, 0), basis=None):
    pr, c, B = np.asarray(profile, float), np.asarray(center, float), np.eye(3) if basis is None else basis
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))])
    d /= d[-1]

    def f(u, v):
        r, y, a = np.interp(v, d, pr[:, 0]), np.interp(v, d, pr[:, 1]), u * TAU
        return c + np.stack([np.cos(a) * r, y, np.sin(a) * r], -1) @ B.T
    return f, d


def limb(bone, name, pts, rad, color, nu=8, nv=5, caps=(0, 0.08), disp=None, mesh=None, density=0.6):
    M.add(bone, name, tube(pts, rad, None, disp, caps), nu, 0, color, vs=rows(nv, *caps), mesh=mesh, density=density)


def cards(bone, clumps, count, size, col, key, droop=0.5, low=-0.35):
    """Feuilles en relief (losanges pliés) semées sur les masses de feuillage : elles cassent la silhouette."""
    if M.low:
        count, size = count // 6, size * 1.8
    V, F, T = [], [], []
    tries = 0
    while len(F) < count and tries < count * 20:
        tries += 1
        i = RNG.integers(len(clumps))
        c, r = np.asarray(clumps[i][0]), np.asarray(clumps[i][1])
        d = RNG.normal(size=3)
        d /= np.linalg.norm(d)
        if d[1] < low:
            continue
        p = c + d * r * (1.0 if d[1] > 0 else [1, 0.72, 1])
        if any(j != i and np.linalg.norm((p - np.asarray(o[0])) / np.asarray(o[1])) < 0.93 for j, o in enumerate(clumps)):
            continue
        out = d / r
        out /= np.linalg.norm(out)
        side = np.cross(out, RNG.normal(size=3))
        side /= np.linalg.norm(side)
        way = np.cross(side, out) * 0.9 + out * 0.55 - v3(0, droop, 0)
        way /= np.linalg.norm(way)
        side = np.cross(way, out)
        side /= np.linalg.norm(side)
        s = size * RNG.uniform(0.7, 1.25)
        b = len(V)
        root = p - out * 0.10 * s
        V += [root, root + way * s * 0.45 - side * s * 0.30 + out * s * 0.10, root + way * s, root + way * s * 0.45 + side * s * 0.30 + out * s * 0.10]
        F.append([b, b + 1, b + 2, b + 3])
        k = RNG.integers(8)
        T.append([((k + a) / 8, t) for a, t in ((0.5, 0.98), (0.04, 0.55), (0.5, 0.02), (0.96, 0.55))])
    M.add_raw(bone, "feuilles", V, F, T, leaf_card(col), "feuille_" + key, (256, 64), mesh="feuilles")


def crown(bone, clumps, col, key, count, size, nu=14, nv=9, seed=0):
    for k, (c, r) in enumerate(clumps):
        M.add(bone, f"feuillage_{k}", sphere(c, r, 0.26, seed + k), nu, nv, foliage(col, seed=len(key)), share="masse_" + key, px=(512, 256), mesh="feuilles")
    cards(bone, clumps, count, size, col, key)


def mushrooms(bone, at, count):
    cap = lambda u, v, P: mix(mul(lerp(C["accent"], C["folk_paint"], 0.45), 0.9 + 0.2 * v), v3(0.86, 0.82, 0.74),
                              np.where(v < 0.45, 1.0, smooth(0.30, 0.22, np.hypot((u * 7) % 1.0 - 0.5, ((v - 0.45) * 5) % 1.0 - 0.5))))
    for k in range(count):
        p = np.asarray(at) + [RNG.uniform(-0.16, 0.16), 0, RNG.uniform(-0.10, 0.16)]
        h, s = RNG.uniform(0.09, 0.19), RNG.uniform(0.8, 1.25)
        tip = p + [RNG.uniform(-0.02, 0.02), h, RNG.uniform(-0.02, 0.02)]
        M.add(bone, f"pied_{k}", tube([p - [0, 0.04, 0], (p + tip) / 2, tip], [0.026 * s, 0.019 * s, 0.020 * s]), 7, 3, lambda u, v, P: mul(v3(0.80, 0.76, 0.66), 0.75 + 0.3 * v),
              share="pied_champignon", px=(24, 24), mesh="champignons")
        f, d = disc(np.array([(0, 0.004), (0.045, -0.004), (0.074, -0.006), (0.078, 0.008), (0.062, 0.040), (0.034, 0.060), (0, 0.066)]) * s, tip)
        M.add(bone, f"chapeau_{k}", f, 12, 0, cap, vs=d, share="champignon", px=(96, 48), mesh="champignons")


def moved_bones(row):
    """Pose les éléments en rangées, espacés, pour qu'on les voie tous dans Blockbench."""
    for z, gap, names in row:
        x = -gap * (len(names) - 1) / 2
        for n in names:
            M.bone(n, None, (x, 0, z))
            x += gap


# --- Nature ------------------------------------------------------------------------------------------------------

def leafy(bone, col, key, seed):
    h = RNG.uniform(2.8, 3.8)
    lean = v3(RNG.uniform(-0.3, 0.3), h, RNG.uniform(-0.3, 0.3))
    ph = RNG.uniform(0, TAU)
    roots = lambda u, v: 0.20 * np.clip(np.cos(5 * u * TAU + ph), 0, 1) ** 2 * np.exp(-v * 11) + 0.018 * np.sin(u * TAU * 7 + v * 9)
    limb(bone, "tronc", [(0, -0.25, 0), (0.02, 0.5, 0), lean * [0.4, 0.45, 0.4] + [0.06, 0, 0.03], lean, lean + [0, 1.2, 0]], [0.50, 0.36, 0.30, 0.25, 0.16],
         bark(dark(WOOD, 0.12), seed=seed), 14, 9, (0, 0.05), roots, density=0.8)
    for k in range(4):
        a = k * 1.65 + 0.4 + ph
        s = lean * (0.70 + 0.07 * k)
        e = s + v3(math.cos(a) * 1.35, 1.25, math.sin(a) * 1.35)
        limb(bone, f"branche_{k}", [s, (s + e) / 2 + [math.cos(a) * 0.12, -0.12, math.sin(a) * 0.12], e], [0.15, 0.10, 0.05], bark(dark(WOOD, 0.16), 0.3, seed=seed + k), 7, 4, density=0.5)
    clumps = [(lean + [0, 2.5, 0], (2.2, 1.95, 2.2))]
    n = 6 + seed % 3
    for k in range(n):
        a = TAU * (k + RNG.uniform(-0.35, 0.35)) / n
        r = RNG.uniform(0.95, 1.85)
        clumps.append((lean + [math.cos(a) * 1.85, RNG.uniform(0.7, 3.1), math.sin(a) * 1.85], (r, r * 0.88, r)))
    clumps.append((lean + [RNG.uniform(-0.5, 0.5), 3.9, RNG.uniform(-0.5, 0.5)], (1.35, 1.1, 1.35)))
    crown(bone, clumps, col, key, 340, 0.40, seed=seed * 10)


def fir(bone, seed):
    col = dark(lerp(GRASS, C["water_deep"], 0.17), 0.24)
    tiers, y, r = 6 + seed % 2, 1.15, RNG.uniform(2.45, 2.9)
    H = 0.0
    skirts = []
    for t in range(tiers):
        hgt = r * 1.12
        skirts.append((y, r, hgt))
        H = y + hgt
        y += hgt * 0.40
        r *= 0.80
    limb(bone, "tronc", [(0, -0.2, 0), (0, 1.0, 0), (0, H * 0.6, 0), (0, H - 0.5, 0)], [0.40, 0.29, 0.18, 0.04], bark(dark(WOOD, 0.22), 0.5, seed=seed + 20), 10, 6,
         disp=lambda u, v: 0.10 * np.clip(np.cos(4 * u * TAU), 0, 1) * np.exp(-v * 14), density=0.7)
    for t, (y0, r0, h0) in enumerate(skirts):
        ph, ox, oz, n = RNG.uniform(0, TAU), RNG.uniform(-0.1, 0.1), RNG.uniform(-0.1, 0.1), 9 - t // 2

        def f(u, v, y0=y0, r0=r0, h0=h0, ph=ph, ox=ox, oz=oz, n=n, t=t):
            a = u * TAU
            tooth = np.abs(((u * n + ph) % 1.0) - 0.5) * 2                                   # 1 = pointe du rameau
            reach = 0.80 + 0.26 * tooth + 0.07 * np.sin(a * 3 + ph)
            q = np.interp(v, [0, 0.16, 0.30, 1.0], [0.18, 0.86, 1.0, 0.0])
            rr = r0 * (q ** 0.86) * (1 + (reach - 1) * np.clip(q, 0, 1) ** 2)
            yy = np.interp(v, [0, 0.16, 0.30, 0.6, 1.0], [0.20, 0.05, 0.0, 0.42, 1.0]) * h0 - 0.13 * r0 * tooth * np.clip(q, 0, 1) ** 3
            return np.stack([np.cos(a) * rr + ox, y0 + yy, np.sin(a) * rr + oz], -1)
        M.add(bone, f"rameaux_{t}", f, 2 * n + (2 * n if t < 3 else 0), 0, needles(light(col, 0.02 * t), seed=1), vs=[0, 0.16, 0.30, 0.42, 0.62, 0.82, 1], share="aiguilles", px=(512, 256), mesh="feuilles", lnu=2 * n)
    # Rameaux qui dépassent au bord des étages.
    V, F, T = [], [], []
    for y0, r0, h0 in skirts[:-1]:
        for k in range(13):
            a = RNG.uniform(0, TAU)
            d, s = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a)) * r0 * 0.12
            p = d * r0 * 0.72 + [0, y0 + h0 * 0.16, 0]
            e = d * r0 * RNG.uniform(1.02, 1.16) + [0, y0 - 0.15 * r0, 0]
            b = len(V)
            V += [p, (p + e) / 2 - s + [0, 0.05, 0], e, (p + e) / 2 + s + [0, 0.05, 0]]
            F.append([b, b + 1, b + 2, b + 3])
            j = RNG.integers(8)
            T.append([((j + x) / 8, t) for x, t in ((0.5, 0.98), (0.04, 0.55), (0.5, 0.02), (0.96, 0.55))])
    M.add_raw(bone, "rameaux_bord", V, F, T, leaf_card(light(col, 0.05)), "feuille_sapin", (256, 64), mesh="feuilles")


def birch(bone, col, key, seed):
    white = lerp(C["foam"], ROCK, 0.20) * 0.92

    def skin(u, v, P):
        q = around(u, v, 1.2, 26) + seed
        out = mul(white, 0.94 + 0.12 * fbm(q, 0.8, 4, 2))
        lent = smooth(0.42, 0.56, noise(q * [1.6, 1.6, 1.0], 1.0, seed)) * smooth(-0.3, 0.2, noise(q, 0.35, seed + 2))
        out = mix(out, v3(0.13, 0.12, 0.12), 0.9 * lent)
        foot = smooth(0.13, 0.0, v + 0.06 * fbm(q, 0.7, 3, 7))
        out = mix(out, dark(WOOD, 0.45), 0.85 * foot)
        return mix(out, MOSS, 0.5 * smooth(0.06, 0.0, v))
    top = v3(RNG.uniform(-0.5, 0.5), 6.6, RNG.uniform(-0.5, 0.5))
    limb(bone, "tronc", [(0, -0.2, 0), (0.05, 1.6, -0.04), top * [0.4, 0.55, 0.4] + [0.08, 0, 0.05], top], [0.25, 0.185, 0.14, 0.06], skin, 11, 8, density=1.0,
         disp=lambda u, v: 0.06 * np.clip(np.cos(4 * u * TAU + seed), 0, 1) * np.exp(-v * 18))
    for k in range(5):
        a = k * 1.9 + 0.5
        s = v3(*(top * (0.44 + 0.09 * k)))
        e = s + v3(math.cos(a), 1.25, math.sin(a)) * 0.95
        limb(bone, f"branche_{k}", [s, (s + e) / 2 + [math.cos(a) * 0.08, -0.06, math.sin(a) * 0.08], e], [0.055, 0.04, 0.02], bark(dark(white, 0.35), 0.0, seed=k), 6, 3, density=0.4)
    clumps = []
    for k in range(8):
        f = k / 7
        a, sp, r = k * 2.4 + seed, 0.62 * (1 - f * f), (1.32 - 0.66 * f) * RNG.uniform(0.85, 1.12)
        clumps.append((v3(math.cos(a) * sp + top[0] * f, 3.8 + 3.9 * f, math.sin(a) * sp + top[2] * f), (r * 0.94, r * 1.12, r * 0.94)))
    crown(bone, clumps, col, key, 300, 0.30, 12, 8, seed=seed * 9)


def willow(bone, seed):
    col = lerp(GRASS, C["flower_yellow"], 0.12) * 0.96
    ph = seed * 1.3
    skin = lambda k: bark(dark(lerp(WOOD, ROCK, 0.35), 0.16), 0.8, 2.6, seed=seed + 40 + k)
    limb(bone, "tronc", [(0, -0.3, 0), (0.06, 0.8, 0), (0.18, 2.0, 0.08), (0.30, 3.7, 0.10)], [0.70, 0.52, 0.42, 0.28], skin(0), 16, 9, density=0.9,
         disp=lambda u, v: 0.26 * np.clip(np.cos(5 * u * TAU + ph), 0, 1) ** 2 * np.exp(-v * 10) + 0.03 * np.sin(u * TAU * 6 + v * 12))
    for k in range(5):
        a = k * TAU / 5 + ph
        s = v3(0.22, 2.4 + 0.2 * (k % 2), 0.08)
        limb(bone, f"branche_{k}", [s, s + v3(math.cos(a) * 0.8, 1.3, math.sin(a) * 0.8), s + v3(math.cos(a) * 1.9, 2.2, math.sin(a) * 1.9)], [0.22, 0.15, 0.07], skin(k + 1), 8, 4, density=0.5)
    clumps = [(v3(0.2, 5.15, 0), (2.5, 1.30, 2.5))]
    for k in range(6):
        a = k * TAU / 6 + 0.3 + ph
        clumps.append((v3(0.2 + math.cos(a) * 1.75, 4.95 + 0.25 * math.sin(k * 2.2), math.sin(a) * 1.75), (1.30, 0.95, 1.30)))
    crown(bone, clumps, col, "saule", 170, 0.32, 14, 7, seed=seed * 8)

    def strip(u, v, P):
        """Rideau : longues tiges garnies de feuilles fines, tête-bêche."""
        out = mul(col, 0.36 + 0.12 * v)
        for k, d in enumerate((0.74, 1.0)):
            hit, tone, rib, along = leaves(u, v, 3, 34, 5 + k * 13, 0.80, 0.7)
            leaf = mul(col, d * (0.72 + 0.50 * tone + 0.14 * v))
            leaf = mix(leaf, light(col * 1.25, 0.08), 0.5 * smooth(0.16, 0.04, rib))
            out = np.where((hit & ((k == 0) | (tone > 0.18)))[..., None], leaf, out)
        return out
    V, F, T = [], [], []
    for ring, (n, rad, top) in enumerate(((40, 3.0, 5.35), (30, 2.45, 5.0), (18, 1.7, 4.8))):
        steps = (0, 2, 4) if M.low else (0, 1, 2, 3, 4)
        for k in range(n):
            a = TAU * (k + RNG.uniform(-0.35, 0.35)) / n + ring * 0.4
            o, w = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a)) * RNG.uniform(0.17, 0.26)
            low, c = RNG.uniform(0.45, 1.9) + ring * 0.3, v3(0.2, 0, 0)
            sway = RNG.uniform(-0.18, 0.18)
            pts = [c + o * rad * 0.80 + [0, top, 0], c + o * rad * 1.06 + [0, top - 0.55, 0], c + o * rad * 1.15 + [0, lerp(top, low, 0.45), 0], c + o * rad * 1.12 + [0, lerp(top, low, 0.75), 0], c + o * rad * 1.06 + [0, low, 0]]
            if M.low and k % 2:
                continue
            b = len(V)
            for j in steps:
                p, q = pts[j], j / 4
                ww = w * [0.8, 1.0, 0.95, 0.72, 0.12][j] * (1.9 if M.low else 1)
                shift = w / np.linalg.norm(w) * sway * q * q
                V += [p - ww + shift, p + ww + shift]
            for j in range(len(steps) - 1):
                q0, q1 = 1 - steps[j] / 4, 1 - steps[j + 1] / 4
                F.append([b + 2 * j, b + 2 * j + 1, b + 2 * j + 3, b + 2 * j + 2])
                T.append([(0, q0), (1, q0), (1, q1), (0, q1)])
    M.add_raw(bone, "rideaux", V, F, T, strip, "rideau", (128, 512), mesh="feuilles")


def dead_tree(bone, seed):
    skin = lambda k: bark(light(C["dead_bark"] * 1.5, 0.04), 0.35, 2.6, 4.0, seed=seed + k)
    top = v3(0.5, 4.6, -0.2)
    limb(bone, "tronc", [(0, -0.25, 0), (-0.10, 0.9, 0.05), (0.14, 2.3, 0.10), (0.16, 3.4, -0.10), top], [0.40, 0.27, 0.22, 0.15, 0.04], skin(0), 13, 10, density=1.0,
         disp=lambda u, v: 0.16 * np.clip(np.cos(5 * u * TAU + seed), 0, 1) ** 2 * np.exp(-v * 12) + 0.018 * np.sin(u * TAU * 5 + v * 26))
    for k, (h, a, ln, up) in enumerate([(1.7, 0.4, 1.5, 0.75), (2.2, 2.7, 1.9, 0.9), (2.7, 4.6, 1.4, 1.0), (3.1, 1.6, 1.3, 1.1), (3.5, 3.6, 1.0, 1.0), (1.3, 5.3, 0.5, 0.3)]):
        a += seed * 0.9
        d = v3(math.cos(a), 0, math.sin(a))
        s = v3(0.12, h, 0.03)
        m = s + d * ln * 0.55 + [0, up * 0.25 * ln, 0]
        e = s + d * ln + [0.1, up * 0.85 * ln, -0.08]
        r = 0.115 - 0.013 * k
        limb(bone, f"branche_{k}", [s, m, e], [r, r * 0.65, 0.012], skin(k + 2), 7, 5, density=0.6)
        if k < 5:
            print(f"perchoir {bone} {k} : Vector3({e[0]:.2f}, {e[1]:.2f}, {e[2]:.2f})")
            side = v3(-d[2], 0.5, d[0]) * (1 if k % 2 else -1)
            limb(bone, f"rameau_{k}", [m, m + side * ln * 0.28 + d * 0.12, m + side * ln * 0.50 + d * 0.30 + [0, 0.1, 0]], [r * 0.5, r * 0.32, 0.008], skin(k + 9), 6, 4, density=0.5)


def rock(bone, seed):
    col = [ROCK, dark(ROCK, 0.08), light(ROCK, 0.06)][seed % 3]
    cuts = []
    for k in range(11):
        d = RNG.normal(size=3) * [1, 0.7, 1]
        d /= np.linalg.norm(d)
        cuts.append((d, RNG.uniform(0.50, 0.74)))
    bumps = [(RNG.uniform(-0.45, 0.45), RNG.uniform(-0.15, 0.15), RNG.uniform(-0.4, 0.4)) for _ in range(2)]

    def sdf(p):
        d = ell(p, (0, 0, 0), (1.0, 0.68, 0.86))
        for b in bumps:
            d = smin(d, ell(p, b, (0.62, 0.46, 0.55)), 0.12)
        for n, h in cuts:
            q = h * math.sqrt(n[0] ** 2 + (0.72 * n[1]) ** 2 + (0.9 * n[2]) ** 2) * 1.12
            d = smax(d, p @ n - q, 0.035)
        return d + 0.035 * fbm(p + seed * 4, 2.4, 3, seed)
    M.add(bone, bone, star(sdf, (0, 0, 0), reach=1.5), 28, 17, stone(col, seed=seed), density=1.0)


def slab(bone):
    """Gros rocher plat où l'on s'assoit pour pêcher : dessus à y = 0,65, -Z vers l'eau."""
    def sdf(p):
        q = np.abs(p) - v3(1.02, 0.52, 0.80)
        d = np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - 0.13
        for sx in (-1, 1):
            d = smin(d, ell(p, (sx * 1.20, 0.18, 0.35), (0.78, 0.50, 0.70)), 0.10)
        d = smin(d, ell(p, (0.3, 0.45, 0.80), (0.52, 0.30, 0.45)), 0.10)
        return smax(d + 0.040 * fbm(p, 2.0, 3, 5), p[..., 1] - 0.65, 0.05)
    M.add(bone, bone, star(sdf, (0, 0, 0), reach=2.4), 40, 22, stone(light(ROCK, 0.04), 0.55, 7), density=1.0)


def stump(bone, seed):
    ph = seed * 2.1
    wood = light(WOOD, 0.22)

    def cut(u, v, P):
        r = np.hypot(P[..., 0], P[..., 2])
        a = np.arctan2(P[..., 2], P[..., 0])
        rr = r + 0.012 * np.sin(a * 3 + 1) + 0.008 * noise(P, 9, 3)
        out = mul(wood, 0.86 + 0.16 * np.sin(rr * 150) + 0.10 * fbm(P, 8, 3, 2))
        crack = smooth(0.05, 0.015, np.abs(((a / TAU * 5 + 0.13 * noise(P, 5, 4) + ph) % 1.0) - 0.5)) * smooth(0.03, 0.2, r)
        out = mix(out, wood * 0.35, 0.8 * crack)
        return mix(out, MOSS, 0.55 * smooth(0.0, 0.4, fbm(P, 5, 4, 8 + seed)))
    side = tube([(0, -0.22, 0), (0, 0.12, 0), (0.01, 0.36, 0), (0.02, 0.575, 0)], [0.50, 0.40, 0.37, 0.365],
                disp=lambda u, v: 0.26 * np.clip(np.cos(5 * u * TAU + ph), 0, 1) ** 2 * np.exp(-v * 4.2) + 0.014 * np.sin(u * TAU * 9 + 2) + 0.03 * smooth(0.8, 1.0, v) * np.sin(u * TAU * 3 + ph))
    M.add(bone, "ecorce", side, 30, 9, bark(dark(WOOD, 0.12), 0.9, 2.6, 2.0, seed + 60), mesh="souche", density=1.2)
    M.add(bone, "coupe", lambda u, v: v3(0.02, 0, 0) * (1 - v)[..., None] + v3(0, 0.575, 0) * (1 - v)[..., None] * 0 + np.stack(
        [side(u, np.ones_like(v))[..., 0] * v, side(u, np.ones_like(v))[..., 1] * v + 0.592 * (1 - v), side(u, np.ones_like(v))[..., 2] * v], -1), 30, 4, cut, inside=(0, -5, 0), density=1.4, mesh="souche_coupe")
    for k, h in enumerate((0.24, 0.34, 0.42)):                                                   # polypores en étagère
        a = 2.2 + k * 0.5 + ph
        M.add(bone, f"polypore_{k}", sphere((math.cos(a) * 0.40, h, math.sin(a) * 0.40), (0.11 - 0.015 * k, 0.026, 0.10 - 0.015 * k), 0.05, k), 10, 6,
              lambda u, v, P: mul(lerp(WOOD, C["foam"], 0.42), 0.7 + 0.45 * np.abs(np.sin(v * 9))), share="polypore", px=(48, 48), mesh="champignons")
    mushrooms(bone, (0.62, 0.02, 0.2), 3 + seed)


def log(bone, seed):
    path = [(-1.52, 0.25, 0), (-0.6, 0.235, 0.05), (0.5, 0.215, -0.04), (1.52, 0.205, 0)]
    body = tube(path, [0.32, 0.30, 0.275, 0.25], disp=lambda u, v: 0.014 * np.sin(u * TAU * 8 + v * 5) + 0.020 * np.sin(v * 17 + u * 6))
    skin = bark(dark(WOOD, 0.10), 0.0, 2.6, 3.2, seed + 70)

    def mossy(u, v, P):
        out = skin(u, v, P)
        m = smooth(0.30, 0.46, P[..., 1] + 0.16 * fbm(P + seed, 3.0, 4, 4))
        return mix(out, mul(MOSS, 0.85 + 0.45 * fbm(P, 18, 3, 6)), 0.95 * m)
    M.add(bone, "tronc", body, 22, 14, mossy, density=1.2)
    wood = light(WOOD, 0.20)
    for sx, end in ((-1, 0.0), (1, 1.0)):
        c = np.asarray(path[0 if sx < 0 else -1]) + [sx * 0.012, 0, 0]
        M.add(bone, f"coupe_{sx}", lambda u, v, end=end, c=c: c * (1 - v)[..., None] + body(u, np.full_like(v, end)) * v[..., None], 22, 3,
              lambda u, v, P: mix(mul(wood, 0.86 + 0.18 * np.sin(v * 42 + 0.6 * np.sin(u * TAU * 2))), wood * 0.35, 0.7 * smooth(0.05, 0.02, np.abs((u * 3) % 1.0 - 0.5)) * v),
              inside=(0, 0.25, 0), density=1.2)
    limb(bone, "moignon", [(0.5, 0.30, 0.02), (0.62, 0.58, 0.12), (0.76, 0.86, 0.26)], [0.10, 0.072, 0.045], bark(dark(WOOD, 0.10), 0.4, seed=seed + 75), 9, 4, (0, 0.05))
    mushrooms(bone, (-0.2 + seed * 0.8, 0.02, 0.45), 4)


def bush(bone, seed):
    col = dark(GRASS, 0.05 + 0.045 * seed)
    clumps = []
    for k in range(2 + seed % 2):
        r = RNG.uniform(0.62, 0.92)
        clumps.append((v3(k * 0.7 - 0.4, r * 0.55, RNG.uniform(-0.3, 0.3)), (r, r * 0.84, r)))
    clumps.append((v3(RNG.uniform(-0.3, 0.4), 0.34, 0.48), (0.50, 0.42, 0.46)))
    crown(bone, clumps, col, "buisson_%d" % (seed % 2), 130, 0.21, 12, 7, seed=seed * 6 + 3)


def reeds(bone, seed):
    green = lerp(GRASS, C["sand"], 0.15)

    def blade(u, v, P):
        x = np.abs(u - 0.5) * 2
        out = mul(green, (0.62 + 0.45 * v) * (1 - 0.18 * x))
        out = mix(out, light(green * 1.2, 0.08), 0.5 * smooth(0.18, 0.05, x))
        return mix(out, lerp(C["folk_straw"], green, 0.3) * 1.15, 0.75 * smooth(0.62, 1.0, v + 0.1 * np.sin(u * 9)))
    V, F, T = [], [], []
    for k in range(20):
        base = v3(RNG.uniform(-0.75, 0.75), -0.1, RNG.uniform(-0.75, 0.75))
        h, a = RNG.uniform(1.4, 2.35), RNG.uniform(0, TAU)
        d, s = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a)) * RNG.uniform(0.035, 0.055)
        bend = RNG.uniform(0.10, 0.55)
        if M.low and k % 2:
            continue
        steps = (0, 0.68, 1.0) if M.low else (0, 0.35, 0.68, 0.88, 1.0)
        b = len(V)
        for q in steps:
            p = base + d * bend * q ** 2.4 + [0, h * (q - 0.10 * bend * q ** 3), 0]
            w = s * np.interp(q, [0, 0.35, 0.68, 0.88, 1.0], [0.8, 1.0, 0.85, 0.5, 0.06]) * (1.8 if M.low else 1)
            V += [p - w, p + w]
        for j in range(len(steps) - 1):
            q0, q1 = steps[j:j + 2]
            F.append([b + 2 * j, b + 2 * j + 1, b + 2 * j + 3, b + 2 * j + 2])
            T.append([(0, q0), (1, q0), (1, q1), (0, q1)])
    M.add_raw(bone, "brins", V, F, T, blade, "brin", (48, 256), mesh="feuilles")
    brown = dark(WOOD, 0.36)
    for k in range(4 + seed % 3):                                                                # massettes
        p = v3(RNG.uniform(-0.6, 0.6), -0.1, RNG.uniform(-0.6, 0.6))
        e = p + [RNG.uniform(-0.2, 0.2), RNG.uniform(1.75, 2.35), RNG.uniform(-0.2, 0.2)]
        d = (e - p) / np.linalg.norm(e - p)
        M.add(bone, f"tige_{k}", tube([p, (p + e) / 2 + [0.03, 0, 0.02], e], [0.014, 0.011, 0.005]), 5, 4, lambda u, v, P: mul(green, 0.7 + 0.3 * v), share="tige", px=(16, 64), mesh="massettes")
        M.add(bone, f"massette_{k}", tube([e - d * 0.52, e - d * 0.36, e - d * 0.18], [0.050, 0.056, 0.048], caps=(0.18, 0.18)), 9, 0,
              lambda u, v, P: mul(brown, 0.80 + 0.30 * v + 0.16 * noise(np.stack([u * 40, v * 60, u * 0], -1), 1.0, 3)), vs=rows(2, 0.18, 0.18), share="massette", px=(64, 64), mesh="massettes")


def lily(bone, flower):
    col = dark(GRASS, 0.04) * v3(0.92, 1.06, 0.88)

    def pad(u, v):
        a = 0.16 + u * (TAU - 0.32)
        r = np.interp(v, [0, 0.5, 0.86, 1.0], [0.0, 0.52, 0.94, 1.0]) * (1 + 0.025 * np.sin(a * 7))
        y = 0.028 + 0.012 * np.sin(a * 5 + 1) * v + np.interp(v, [0, 0.86, 1.0], [0, 0.0, 0.075]) * (0.6 + 0.4 * np.sin(a * 2 + 0.7))
        return np.stack([np.cos(a) * r, y, np.sin(a) * r], -1)

    def skin(u, v, P):
        vein = smooth(0.09, 0.02, np.abs((u * 13) % 1.0 - 0.5) * (0.35 + v)) * smooth(0.03, 0.15, v)
        fork = smooth(0.06, 0.02, np.abs((u * 26 + 0.5) % 1.0 - 0.5) * (0.35 + v)) * smooth(0.45, 0.6, v)
        out = mul(col, 0.88 + 0.22 * fbm(P, 4, 4, 3))
        out = mix(out, light(col * 1.25, 0.10), 0.55 * np.maximum(vein, 0.7 * fork))
        out = mix(out, lerp(C["flower_yellow"], WOOD, 0.45) * 0.9, 0.6 * smooth(0.20, 0.5, fbm(P, 3.2, 4, 12)) * smooth(0.5, 1.0, v))
        return mix(out, lerp(C["folk_paint"], col, 0.45), 0.55 * smooth(0.90, 0.99, v))
    M.add(bone, bone, pad, 26, 0, skin, closed=False, vs=[0, 0.3, 0.6, 0.86, 1.0], inside=(0, -5, 0), density=0.8)
    if flower:
        c = v3(0.18, 0.05, 0.08)
        pink = lerp(C["accent"], v3(1, 0.95, 0.92), 0.55)
        petal = lambda u, v, P: mix(mul(pink, 0.86 + 0.20 * v + 0.05 * np.sin(u * 40)), lerp(C["accent"], pink, 0.35), 0.7 * smooth(0.45, 0.0, v))
        V, F, T = [], [], []
        for n, ln, up, w in ((8, 0.42, 0.10, 0.085), (7, 0.34, 0.24, 0.075), (5, 0.24, 0.30, 0.06)):
            for k in range(n):
                a = TAU * k / n + ln * 9
                d, s = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a)) * w
                b = len(V)
                p = [c + d * 0.03, c + d * ln * 0.5 + [0, up * 0.35, 0], c + d * ln * 0.8 + [0, up * 0.75, 0], c + d * ln * 0.92 + [0, up * 1.15, 0]]
                for q, wk in zip(p, (0.35, 1.0, 0.8, 0.08)):
                    V += [q - s * wk, q + s * wk]
                for j in range(3):
                    F.append([b + 2 * j, b + 2 * j + 1, b + 2 * j + 3, b + 2 * j + 2])
                    T.append([(0, j / 3), (1, j / 3), (1, (j + 1) / 3), (0, (j + 1) / 3)])
        M.add_raw(bone, "petales", V, F, T, petal, "petale", (48, 64), mesh="fleur")
        M.add(bone, "coeur", sphere(c + [0, 0.07, 0], (0.075, 0.06, 0.075), 0.1, 3), 10, 6, lambda u, v, P: mul(C["flower_yellow"], 0.75 + 0.3 * np.abs(np.sin(u * 60))), mesh="fleur_coeur")


def nature():
    M.detail = 1.0
    golden = lerp(GRASS, C["flower_yellow"], 0.55)
    moved_bones([(0, 8.0, [f"feuillu_{k}" for k in range(5)]), (-11, 7.0, [f"sapin_{k}" for k in range(3)] + [f"bouleau_{k}" for k in range(3)]),
                 (-23, 9.0, ["saule_0", "saule_1", "arbre_mort_0", "arbre_mort_1"]),
                 (9, 2.6, [f"rocher_{k}" for k in range(6)]), (12.5, 2.6, ["souche_0", "souche_1"]), (12.6, 0.0, []),
                 (16, 2.6, [f"buisson_{k}" for k in range(4)]), (19, 2.4, [f"roseaux_{k}" for k in range(4)]), (21.5, 2.4, ["nenuphar", "nenuphar_fleur"])])
    M.bone("dalle", None, (-6.0, 0, 21.5))
    M.bone("tronc_0", None, (-5.6, 0, 12.5))
    M.bone("tronc_1", None, (5.6, 0, 12.5))
    for k in range(3):
        M.bone(f"galet_{k}", None, (3.4 + 0.5 * k, 0, 21.5))
    for k, col in enumerate([dark(GRASS, 0.14), dark(GRASS, 0.04), dark(lerp(GRASS, C["water_shallow"], 0.18), 0.06), light(GRASS, 0.06), golden]):
        element(f"feuillu_{k}", leafy, col, f"f{k}", k + 1)
    for k in range(3):
        element(f"sapin_{k}", fir, k)
        green = lerp(GRASS, C["flower_yellow"], 0.16)
        element(f"bouleau_{k}", birch, lerp(golden, GRASS, 0.35) if k == 2 else light(green, 0.05), "b1" if k == 2 else "b0", k + 1)
    for k in range(2):
        element(f"saule_{k}", willow, k)
        element(f"arbre_mort_{k}", dead_tree, k * 2 + 1, far=False)
        element(f"souche_{k}", stump, k)
        element(f"tronc_{k}", log, k)
        element(["nenuphar", "nenuphar_fleur"][k], lily, k == 1, far=False)
    element("dalle", slab, far=False)
    for k in range(6):
        element(f"rocher_{k}", rock, k)
    for k in range(4):
        element(f"buisson_{k}", bush, k)
        element(f"roseaux_{k}", reeds, k)
    for k, col in enumerate([light(ROCK, 0.26), lerp(ROCK, C["sand"], 0.6), light(ROCK, 0.08)]):
        M.add(f"galet_{k}", f"galet_{k}", sphere((0, 0, 0), (1.0, 0.5, 0.75), 0.08, k, 1.0), 7, 4, stone(col, 0.0, k + 9), density=0.12)


# --- Rive --------------------------------------------------------------------------------------------------------

def algae(level):
    """Bois mouillé : ligne d'algues et de vase sous `level`."""
    def f(out, P):
        y = P[..., 1] + 0.05 * fbm(P, 9, 3, 3)
        out = out * (1 - 0.35 * smooth(level + 0.25, level, y))[..., None]
        return mix(out, mul(v3(0.16, 0.21, 0.12), 0.9 + 0.4 * fbm(P, 20, 3, 8)), 0.85 * smooth(level + 0.05, level - 0.06, y))
    return f


def rope(bone, name, pts, r, nu=7, nv=24, mesh="corde", closed=False):
    twist = lambda u, v, P: mul(C["folk_rope"] * 1.35, 0.70 + 0.45 * np.abs(np.sin((u + v * 60) * math.pi * 2)))
    M.add(bone, name, tube(pts, [r, r]), nu, nv, twist, share="corde", px=(32, 512), mesh=mesh)


def boat(bone, paint, seed):
    zs = np.array([-1.62, -0.9, 0.0, 0.85, 1.45, 1.86])
    k = lambda vals, v: spline(vals, v)[..., 0]
    z_of = lambda v: k(zs, v)
    w_of = lambda v: k([0.50, 0.64, 0.70, 0.60, 0.35, 0.035], v)
    h_of = lambda v: k([0.46, 0.42, 0.40, 0.44, 0.53, 0.66], v)
    keel = lambda v: k([-0.13, -0.16, -0.16, -0.15, -0.09, 0.10], v)
    n = 5                                                                                       # bordages par côté

    def hull(u, v, off=0.0, lap=0.016):
        s = u * 2 - 1
        t = np.abs(s)
        w, h, b = w_of(v) - off, h_of(v), keel(v) + off
        step = lap * ((t * n) % 1.0) * np.clip(w / 0.5, 0, 1)                                      # à clins : chaque planche recouvre la suivante
        x = np.sign(s) * np.maximum(w * np.sin(np.clip(t, 0, 1) * math.pi / 2) ** 0.85 + step, 0.0)
        y = b + (h - b) * t ** 1.9
        return np.stack([x, y, z_of(v) + 0.10 * (1 - t) * smooth(0.7, 1.0, v) * -1], -1)
    us = np.unique(np.concatenate([[0.5]] + [0.5 + s * 0.5 * np.array([(i + e) / n for i in range(n) for e in (0.0, 0.97)] + [1.0]) for s in (-1, 1)]))
    vs = np.linspace(0, 1, 17)
    wood = timber(light(WOOD, 0.06), 2, seed=seed)

    def outside(u, v, P):
        t = np.abs(u * 2 - 1)
        band = np.where((t > 0.80)[..., None], C["panel"] * 0.86, np.asarray(paint) * 0.92)
        base = timber(light(WOOD, 0.02), 2, paint=v3(1, 1, 1), wear=0.24, seed=seed)(u, v, P)
        raw = timber(light(WOOD, 0.02), 2, seed=seed)(u, v, P)
        on = np.clip((base - raw).mean(-1) / np.maximum(1 - raw.mean(-1), 0.05), 0, 1)
        out = mix(raw, band * (0.92 + 0.16 * fbm(P, 5, 4, 3))[..., None], smooth(0.35, 0.65, on))
        out = out * (1 - 0.50 * smooth(0.93, 0.995, (t * n) % 1.0) - 0.18 * smooth(0.18, 0.0, (t * n) % 1.0))[..., None]
        rivet = smooth(0.012, 0.008, np.hypot((P[..., 2] % 0.24) - 0.12, ((t * n) % 1.0 - 0.80) * 0.14))
        return algae(-0.03)(mix(out, v3(0.25, 0.17, 0.12), rivet), P)
    M.add(bone, "coque", hull, 0, 0, outside, closed=False, us=us, vs=vs, inside=(0, 0.35, 0), density=1.3)

    def inner(u, v):
        P = hull(u, v, 0.045, 0.0)
        P[..., 1] = np.maximum(P[..., 1], 0.14)
        return P
    M.add(bone, "interieur", inner, 0, 0, lambda u, v, P: wood(u, v, P) * (0.60 + 0.42 * smooth(0.10, 0.42, P[..., 1]))[..., None] * (
          1 - 0.45 * smooth(0.03, 0.01, np.abs((P[..., 0] / 0.16) % 1.0 - 0.5) * 0.3) * (P[..., 1] < 0.145))[..., None],
          closed=False, us=np.linspace(0, 1, 17), vs=vs, inside=(0, 0.35, 0), density=1.0)
    M.patches[-1]["flip"] = True
    rail = timber(np.asarray(paint) * 0.8, 2, wear=0.1, seed=seed + 3)
    v = np.linspace(0, 1, 15)
    for sx in (-1, 1):                                                                          # plats-bords et membrures
        edge = np.stack([sx * (w_of(v) - 0.012), h_of(v) + 0.006, z_of(v)], -1)
        M.add(bone, f"plat_bord_{sx}", tube(edge, [0.036, 0.036], [0.026, 0.026], caps=(0.02, 0.02), power=3.0), 9, 0, rail, vs=rows(14, 0.02, 0.02), mesh="plats_bords")
    for j, q in enumerate((0.16, 0.34, 0.52, 0.70)):
        t = np.linspace(0.02, 0.98, 13)
        P = inner(t, np.full(13, q))
        M.add(bone, f"membrure_{j}", tube(P + [0, 0.008, 0], [0.020, 0.020], power=3.0), 7, 14, wood, mesh="membrures", density=0.8)
    # Tableau arrière, étrave, bancs.
    t = np.linspace(0, 1, 15)
    M.add(bone, "tableau", lambda u, v: np.stack([hull(u, v * 0)[..., 0] * 0.99, lerp_y(hull(u, v * 0)[..., 1], 0.47, v), np.full_like(u, -1.625)], -1), 0, 0,
          timber(light(WOOD, 0.02), 0, paint=np.asarray(paint) * 0.9, wear=0.22, seed=seed + 5), closed=False, us=us, vs=[0, 0.5, 1], inside=(0, 0.2, 0), density=1.2)
    M.add(bone, "tableau_dedans", lambda u, v: np.stack([hull(u, v * 0)[..., 0] * 0.95, lerp_y(np.maximum(hull(u, v * 0)[..., 1], 0.12), 0.47, v), np.full_like(u, -1.585)], -1), 0, 0,
          timber(light(WOOD, 0.02), 0, seed=seed + 6), closed=False, us=us, vs=[0, 0.5, 1], inside=(0, 0.2, -5), density=0.8)
    add_bar(bone, "tableau_haut", 1.02, 0.075, 0.05, timber(np.asarray(paint) * 0.8, 0, seed=seed + 7), center=(0, 0.475, -1.605))
    M.add(bone, "etrave", tube([(0, -0.10, 1.38), (0, 0.10, 1.76), (0, 0.42, 1.88), (0, 0.76, 1.94)], [0.030, 0.034, 0.034, 0.030], [0.040, 0.045, 0.045, 0.036], caps=(0.04, 0.05), power=3.0), 10, 0,
          timber(np.asarray(paint) * 0.8, 1, seed=seed + 8), vs=rows(8, 0.04, 0.05))
    for j, (z, w) in enumerate(((-0.75, 1.24), (0.45, 1.24), (1.12, 0.86))):
        add_bar(bone, f"banc_{j}", w, 0.27, 0.045, timber(WOOD, 0, seed=seed + 10 + j, nails=[(x, 0.33, z + d) for x in (-0.5, 0.5) for d in (-0.07, 0.07)]), center=(0, 0.315, z), seed=j, warp=0.006, bevel=0.010, density=1.3)
    # Rames posées sur les bancs, anneau et cordage lové.
    for sx in (-1, 1):
        a, b = v3(sx * 0.20, 0.375, -1.15), v3(sx * 0.36, 0.40, 1.10)
        d = (b - a) / np.linalg.norm(b - a)
        ash = timber(light(WOOD, 0.24), 2, seed=seed + 20)
        M.add(bone, f"rame_{sx}", tube([a, a + d * 0.12, (a + b) / 2, b], [0.015, 0.021, 0.022, 0.021], caps=(0.02, 0.02)), 8, 0, ash, vs=rows(8, 0.02, 0.02), mesh="rames")
        M.add(bone, f"pale_{sx}", tube([b - d * 0.05, b + d * 0.12, b + d * 0.34, b + d * 0.50], [0.022, 0.060, 0.074, 0.052], [0.018, 0.013, 0.010, 0.008], caps=(0, 0.10), power=2.6), 12, 0,
              timber(light(WOOD, 0.24), 2, paint=C["panel"] * 0.85, wear=0.12, seed=seed + 21), vs=rows(6, 0, 0.10), mesh="rames")
    t = np.linspace(0, TAU * 3.2, 60)
    rope(bone, "cordage", np.stack([0.05 + np.cos(t) * (0.17 - 0.010 * t / TAU), 0.165 + 0.012 * t, -1.22 + np.sin(t) * (0.17 - 0.010 * t / TAU)], -1), 0.017, 6, 54)


def lerp_y(a, b, v):
    return a * (1 - v) + b * v


def rive():
    M.detail = 1.0
    tones = [WOOD, dark(WOOD, 0.08), light(WOOD, 0.05)]
    # Un tronçon de ponton monté, tel que le jeu l'assemblera, puis les barques.
    for k in range(6):
        M.bone(f"planche_{k}", None, (0, 0.555, 0.83 - 0.33 * k))
        nails = [(x, 0.045, z) for x in (-0.80, 0.80) for z in (-0.06, 0.06)]
        add_bar(f"planche_{k}", f"planche_{k}", 1.90, 0.29, 0.09, timber(tones[k % 3], 0, nails=nails, seed=k * 3), seed=k, warp=0.012, bevel=0.018, density=1.6)
    for k in range(2):
        M.bone(f"poutre_{k}", None, (1.6 * k - 0.8, 0.41, 0), (0, 90, 0))
        add_bar(f"poutre_{k}", "poutre", 2.2, 0.14, 0.18, timber(dark(WOOD, 0.25), 0, seed=20 + k), warp=0.010, bevel=0.02, density=0.8, seed=k)
    for k in range(2):
        b = M.bone(f"poteau_{k}", None, (2.06 * k - 1.03, 0.6, 0.75 - 1.4 * k))
        limb(b, "poteau", [(0, -4.0, 0), (0.01, -2.2, 0), (0, -0.8, 0.01), (0, 0.20, 0)], [0.125, 0.125, 0.120, 0.105], timber(dark(WOOD, 0.20), 1, seed=30 + k, wet=algae(-0.62)), 14, 10, (0, 0.045),
             lambda u, v, k=k: 0.007 * np.sin(u * TAU * 5 + k) + 0.006 * np.sin(v * 31 + u * 9), density=1.0)
        if k:
            t = np.linspace(0, TAU * 4, 64)
            rope(b, "tours", np.stack([np.cos(t) * 0.138, -0.10 + 0.036 * t / TAU, np.sin(t) * 0.138], -1), 0.020, 7, 56)
            rope(b, "bout", [(0.138, 0.04, 0), (0.17, -0.02, 0.05), (0.165, -0.20, 0.06), (0.17, -0.34, 0.04)], 0.018, 7, 10)
    M.bone("barque_rouge", None, (-3.0, 0.17, 0))
    M.bone("barque_bleue", None, (-5.2, 0.17, 0))
    boat("barque_rouge", lerp(C["accent"], C["folk_paint"], 0.35), 1)
    boat("barque_bleue", lerp(C["water_shallow"], C["water_deep"], 0.4) * 0.95, 2)


def finish(folder="decor"):
    """Peint, écrit le fichier Blockbench (et la texture du jeu si une carte d'ombres est donnée)."""
    size = int(sys.argv[2]) if len(sys.argv) > 2 else 2048
    out = os.path.join(ROOT, "art", folder)
    os.makedirs(out, exist_ok=True)
    M.paint(size)
    shade = None
    if len(sys.argv) > 3 and sys.argv[3] != "-":
        from PIL import Image
        shade = 0.45 + 0.55 * (np.asarray(Image.open(sys.argv[3]).convert("L").resize((size, size)), float)[..., None] / 255) ** 1.1
    n, faces = M.save(os.path.join(out, WHAT + ".bbmodel"), shade)
    if len(sys.argv) > 3:
        with open(os.path.join(ROOT, "assets", "models", f"decor_{WHAT}.png"), "wb") as f:
            f.write(M.png)
    print(f"{WHAT} : {n} pièces, {faces} faces, {M.triangles} triangles")
    import json
    doc = json.load(open(os.path.join(out, WHAT + ".bbmodel"), encoding="utf-8"))
    own = {e["uuid"]: sum(len(f["vertices"]) - 2 for f in e["faces"].values()) for e in doc["elements"]}
    names = {g["uuid"]: g["name"] for g in doc["groups"]}
    print(", ".join(f"{names[g['uuid']]} {sum(own[c] for c in g['children'] if isinstance(c, str))}" for g in doc["outliner"]))


if __name__ == "__main__":
    {"nature": nature, "rive": rive}[WHAT]()
    finish()
