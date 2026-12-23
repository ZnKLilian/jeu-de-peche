"""Matières et pièces de construction partagées par les bâtiments et les objets (voir batiments.py).

Les matières sont des dessins partagés : toutes les poutres d'une même teinte lisent la même image, tous les murs
d'enduit aussi. Les ombres de contact sont calculées par sommet à l'export du jeu.
"""
import math

import numpy as np

import decor as D
from bbkit import TAU, _hash, fbm, noise, rows, smooth, spline, tube, v3
from decor import BAR_V, C, CORNERS, MOSS, ROCK, WOOD, bar, dark, disc, lerp, light, mix, mul, timber

# --- Teintes de bois ----------------------------------------------------------------------------------------------
TINTS = {"bois": WOOD, "clair": light(WOOD, 0.16), "fonce": dark(WOOD, 0.28), "charpente": C["hamlet_timber"] * 1.25, "noir": C["folk_wood"] * 1.15,
         "gris": lerp(WOOD, ROCK, 0.45) * 0.95}


def add(bone, name, f, nu, nv, color, **kw):
    """Nappe d'une matière partagée : le dessin ne dépend que de (u, v)."""
    D.M.add(bone, name, f, nu, nv, color, flat=True, **kw)


def _i(x):
    return np.asarray(x).astype(np.int64)


def wood_rect(col, seed, paint=None, wear=0.42):
    grain = timber(col, 0, paint=paint, wear=wear, seed=seed, cracks=0.35)

    def f(u, v, P):
        Q = np.stack([v * 2.4, 0.07 * np.sin(u * TAU), 0.07 * np.cos(u * TAU)], -1)
        out = grain(u, v, Q)
        # Arêtes frottées, bouts sombres.
        out = mix(out, light(col, 0.18), 0.30 * smooth(0.09, 0.02, np.abs(((u * 4) % 1.0) - 0.5)))
        return out * (1 - 0.30 * smooth(0.06, 0.0, np.minimum(v, 1 - v)))[..., None]
    return f


def beam(bone, a, b, w, h, tint="bois", up=(0, 1, 0), mesh="bois", paint=None, warp=0.006, name=None, bevel=None):
    """Poutre ou planche de `a` à `b` : largeur w (à l'horizontale), hauteur h (vers `up`)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    x = b - a
    ln = np.linalg.norm(x)
    x = x / ln
    y = np.asarray(up, float) - x * (np.asarray(up, float) @ x)
    if np.linalg.norm(y) < 1e-3:
        y = v3(0, 0, 1) - x * x[2]
    y /= np.linalg.norm(y)
    B = np.stack([x, y, np.cross(x, y)], 1)
    beam.n += 1
    k = beam.n % 3
    key = f"bois_{tint}_{k}" + (f"_{paint}" if paint else "")
    col = TINTS[tint]
    add(bone, name or f"piece_{beam.n}", bar(ln, w, h, (a + b) / 2, B, bevel or min(w, h) * 0.16, warp, seed=beam.n % 23), 0, 0,
            turned_u(wood_rect(col, k * 7 + 1, None if paint is None else PAINTS[paint])), us=OCTO, vs=BAR_LONG if ln > 1.4 else BAR_LITE, share=key, px=(64, 320), mesh=mesh, place=(OCTO_AT, BAR_LONG if ln > 1.4 else BAR_LITE))


beam.n = 0
BAR_LITE = [0, 0.04, 0.08, 0.92, 0.96, 1]
BAR_LONG = [0, 0.04, 0.08, 0.5, 0.92, 0.96, 1]
OCTO = [0.10, 0.15, 0.35, 0.40, 0.60, 0.65, 0.85, 0.90, 1.10]        # huit pans : un biseau à chaque coin
OCTO_AT = [round(u - 0.10, 3) for u in OCTO]                         # leur place dans le dessin, de 0 à 1


def turned_u(paint):
    """Le tour d'une pièce à huit pans commence à u = 0,10 : le dessin aussi, pour ne pas déborder sur son voisin."""
    return lambda u, v, P: paint(u + 0.10, v, P)
PAINTS = {"rouge": lerp(C["accent"], C["folk_paint"], 0.45) * 0.9, "bleu": lerp(lerp(C["water_shallow"], C["water_deep"], 0.6), ROCK, 0.38) * 0.80, "creme": C["panel"] * 0.82,
          "sombre": C["text"] * 0.9, "vert": lerp(C["water_shallow"], C["grass"], 0.4) * 0.75}


def post(bone, a, b, r, tint="fonce", r2=None, mesh="bois", nu=9, nv=4):
    """Poteau rond, à peine tordu."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    beam.n += 1
    k = beam.n % 2
    s = beam.n
    add(bone, f"poteau_{s}", tube([a, a + (b - a) * 0.5 + [0.012, 0, -0.008], b], [r, (r + (r2 or r)) / 2, r2 or r], disp=lambda u, v: r * 0.05 * np.sin(u * TAU * 3 + s + v * 5), caps=(0, 0.04)),
            nu, 0, wood_rect(TINTS[tint], 40 + k), vs=rows(nv, 0, 0.04), share=f"rond_{tint}_{k}", px=(64, 320), mesh=mesh)


# --- Murs ---------------------------------------------------------------------------------------------------------
def plaster(col, seed=0):
    """Enduit à la chaux : taches, coulures, plaques tombées qui montrent la pierre."""
    def f(u, v, P):
        q = np.stack([u * 4, v * 3, u * 0 + seed], -1)
        out = mul(col, 0.94 + 0.16 * fbm(q, 1.1, 5, 1) + 0.05 * noise(q, 14, 2))
        out = mix(out, np.asarray(col) * 0.60, 0.55 * smooth(0.10, 0.5, fbm(q * [3.5, 0.5, 1], 1.0, 4, 5)) * smooth(0.2, 1.0, v))      # coulures
        fall = fbm(q, 1.25, 5, 9)
        hole = smooth(0.34, 0.40, fall + 0.22 * smooth(0.35, 0.0, v))
        out = mix(out, out * 0.62, smooth(0.28, 0.35, fall + 0.22 * smooth(0.35, 0.0, v)) - hole)
        out = mix(out, masonry(C["hamlet_stone"] * 0.85, 9, 9)(u, v, P), hole)
        return mix(out, MOSS * 0.9, 0.55 * smooth(0.16, 0.0, v + 0.10 * fbm(q, 3, 3, 12)))
    return f


def masonry(col, cu=9, cv=8, seed=0):
    """Pierres à bâtir : lits irréguliers, joints creux, teintes variées."""
    def f(u, v, P):
        y = v * cv + 0.05 * noise(np.stack([u * 9, v * 2, u * 0], -1), 1.0, 3 + seed)
        j = np.floor(y)
        x = u * cu + _hash(_i(j), _i(j) * 0, _i(j) * 0, 5 + seed) + 0.05 * noise(np.stack([u * 7, v * 9, u * 0], -1), 1.0, 7)
        # Largeurs inégales : une pierre sur trois est fendue en deux.
        i = np.floor(x)
        fx, fy = x - i, y - j
        two = _hash(_i(i), _i(j), _i(j) * 0, 11 + seed) > 0.62
        half = fx > 0.5
        fx = np.where(two, (fx * 2) % 1.0, fx)
        t = _hash(_i(i) * 2 + half * two, _i(j), _i(j) * 0, 13 + seed)
        w = np.where(two, 0.5, 1.0)
        edge = np.minimum(np.minimum(fx, 1 - fx) * w * 1.15, np.minimum(fy, 1 - fy))
        q = np.stack([u * 5, v * 5, t * 9], -1)
        out = mul(col, 0.72 + 0.46 * t + 0.16 * fbm(q, 2.2, 4, 3))
        out = mix(out, light(col, 0.20), 0.35 * smooth(0.10, 0.22, edge) * smooth(0.45, 0.9, fy))
        out = mix(out, np.asarray(col) * 0.44, smooth(0.075, 0.03, edge))
        moss = smooth(0.12, 0.5, fbm(np.stack([u * 4, v * 4, u * 0], -1), 1.2, 4, 21) + 0.35 * smooth(0.4, 0.0, v))
        return mix(out, mul(MOSS, 0.9 + 0.3 * noise(q, 14, 5)), 0.75 * moss)
    return f


def boards(col, n=16, seed=0, paint=None):
    """Bardage de planches verticales, une teinte par planche, bas pourri."""
    def f(u, v, P):
        k = np.floor(u * n)
        s = (u * n) % 1.0
        t = _hash(_i(np.mod(k, n)), _i(k) * 0, _i(k) * 0, seed)
        Q = np.stack([v * 3.2 + t * 9, s * 0.16 + t * 3, u * 0 + t], -1)
        out = timber(col, 0, paint=paint, wear=0.18, seed=seed, cracks=0.4)(u, v, Q) * (0.80 + 0.36 * t)[..., None]
        out = out * (1 - 0.70 * smooth(0.06, 0.02, np.minimum(s, 1 - s)))[..., None]
        out = out * (1 - 0.45 * smooth(0.20, 0.0, v + 0.10 * noise(np.stack([u * 22, v * 3, u * 0], -1), 1.0, 4)))[..., None]
        return mix(out, MOSS, 0.5 * smooth(0.10, 0.0, v + 0.08 * noise(np.stack([u * 14, v * 3, u * 0], -1), 1.0, 8)))
    return f


def stone_rect(col, seed=0):
    """Pierre de taille, vue le long d'une barre."""
    g = D.stone(col, 0.45, seed, 0.25)
    return lambda u, v, P: g(u, v, np.stack([v * 1.6, 0.25 * np.sin(u * TAU), 0.25 * np.cos(u * TAU)], -1))


WALLS = {"planches": lambda: boards(lerp(C["hamlet_timber"], WOOD, 0.45) * 1.15), "planches_noires": lambda: boards(C["folk_wood"] * 1.25, 14, 3), "socle": lambda: masonry(C["hamlet_stone"] * 0.86, 10, 2, 4),
         "enduit": lambda: plaster(C["hamlet_plaster"] * 0.92), "enduit_gris": lambda: plaster(lerp(C["hamlet_plaster"], ROCK, 0.45) * 0.85, 4), "pierre": lambda: masonry(C["hamlet_stone"])}


def _repeat(n, steps):
    """Découpe 0-1 pour une matière répétée n fois en miroir : lignes de grille et place dans le dessin."""
    g = np.unique(np.round(np.concatenate([np.linspace(0, 1, steps + 1), np.arange(1, math.ceil(n)) / n if n > 1 else []]), 6))
    x = g * n
    return g, np.abs(((x + 1) % 2) - 1)


def wall(bone, a, b, h, kind="enduit", y=0.0, top=None, nu=6, nv=4, mesh="murs", rough=0.02, inside=(0, 1, 0)):
    """Pan de mur de `a` à `b` (x, z), de y à y + h. `top(t)` : hauteur variable (pignon)."""
    beam.n += 1
    s = beam.n
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = v3(-(b - a)[1], 0, (b - a)[0]) / np.linalg.norm(b - a)

    def f(u, v):
        hh = h if top is None else top(u)
        p = np.stack([a[0] + (b[0] - a[0]) * u, y + hh * v, a[1] + (b[1] - a[1]) * u], -1)
        k = rough * noise(p * 1.7 + s, 1.0, 3) * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.3
        return p + n * k[..., None]
    ln = np.linalg.norm(b - a)
    us, pu = _repeat(ln / 3.6, nu)
    vs, pv = (np.linspace(0, 1, nv + 1),) * 2 if kind == "socle" or kind.startswith("planches") else _repeat(h / 3.0, nv)
    add(bone, f"mur_{s}", f, 0, 0, WALLS[kind](), us=us, vs=vs, place=(pu, pv), closed=False, share="mur_" + kind, px=(384, 88) if kind == "socle" else (448, 384), mesh=mesh, inside=inside)


def ashlar(bone, a, b, w, h, up=(0, 1, 0), mesh="pierre", tone=0, bevel=None):
    """Bloc de pierre taillée de `a` à `b`."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    x = b - a
    ln = np.linalg.norm(x)
    x = x / ln
    y = np.asarray(up, float) - x * (np.asarray(up, float) @ x)
    y /= np.linalg.norm(y)
    beam.n += 1
    k = beam.n % 3
    add(bone, f"bloc_{beam.n}", bar(ln, w, h, (a + b) / 2, np.stack([x, y, np.cross(x, y)], 1), bevel or min(w, h, ln) * 0.12, 0.012, seed=beam.n % 19), 0, 0,
        turned_u(stone_rect([C["hamlet_stone"], C["hamlet_stone"] * 0.88, light(C["hamlet_stone"], 0.05)][k], k)), us=OCTO, vs=BAR_LITE, share=f"taille_{k}", px=(96, 160), mesh=mesh, place=(OCTO_AT, BAR_LITE))


def rubble(bone, at, r, k=0, mesh="gravats"):
    """Pierre brute posée en `at`."""
    beam.n += 1
    s = beam.n
    g = D.stone(C["hamlet_stone"] * 0.95, 0.5, 5)
    add(bone, f"gravat_{s}", D.sphere(at, np.asarray(r, float) * np.ones(3), 0.30, s, 0.9), 9, 6, lambda u, v, P: g(u, v, np.stack([np.cos(u * TAU) * 0.6, v - 0.4, np.sin(u * TAU) * 0.6], -1)),
        share="gravat", px=(128, 96), mesh=mesh)


def stack(bone, a, b, rx, rz=None, kind="cheminee", nu=None, nv=6, mesh="pierre", rough=0.03):
    """Pile maçonnée à section carrée, de `a` à `b` (cheminée, pilier, pile de pont)."""
    beam.n += 1
    s = beam.n
    a, b = np.asarray(a, float), np.asarray(b, float)
    f = tube([a, (a + b) / 2, b], [rx, rx], [rz or rx, rz or rx], power=14.0)
    vv, pv = _repeat(np.linalg.norm(b - a) / 2.2, nv)
    add(bone, f"pile_{s}", lambda u, v: f(u, v) + rough * noise(np.stack([np.cos(u * TAU) * 2, v * 6 + s, np.sin(u * TAU) * 2], -1), 1.0, 4)[..., None] * [1, 0, 1], 0, nv,
        masonry(C["hamlet_stone"], 10, 9, 2), us=[0, 0.11, 0.14, 0.25, 0.36, 0.39, 0.5, 0.61, 0.64, 0.75, 0.86, 0.89, 1], vs=vv, place=([0, 0.11, 0.14, 0.25, 0.36, 0.39, 0.5, 0.61, 0.64, 0.75, 0.86, 0.89, 1], pv), share="mur_" + kind, px=(320, 320), mesh=mesh)


def dark_panel(bone, P, w, h):
    """Ouverture noire : porte entrebâillée, fenêtre éteinte."""
    beam.n += 1
    add(bone, f"noir_{beam.n}", lambda u, v: P(0, 0) * 1.0 + (P(1, 0) - P(0, 0)) * ((u - 0.5) * w)[..., None] + (P(0, 1) - P(0, 0)) * (v * h)[..., None], 1, 1,
        lambda u, v, p: mul(C["folk_robe"], 0.8 + 0.4 * v), closed=False, share="noir", px=(16, 16), mesh="noir", inside=P(0, h / 2, -1))


# --- Toits --------------------------------------------------------------------------------------------------------
def thatch(col, seed=0):
    """Chaume peigné vers le bas, lits superposés, mousse."""
    def f(u, v, P):
        q = np.stack([u * 95, v * 3.2, u * 0 + seed], -1)
        lay = (v * 5 + 0.10 * noise(np.stack([u * 9, v, u * 0], -1), 1.0, 2)) % 1.0
        out = mul(col, 0.78 + 0.30 * noise(q, 1.0, 3) + 0.22 * noise(q * [2.3, 1, 1], 1.0, 5) + 0.16 * lay)
        out = out * (1 - 0.42 * smooth(0.10, 0.0, lay))[..., None]
        g = np.stack([u * 5, v * 4, u * 0], -1)
        out = mix(out, np.asarray(col) * 0.55, 0.45 * smooth(0.05, 0.5, fbm(g, 1.0, 4, 8)))
        return mix(out, mul(MOSS * 1.05, 0.8 + 0.4 * noise(q * [0.5, 6, 1], 1.0, 9)), 0.85 * smooth(0.12, 0.42, fbm(g, 0.9, 5, 15) + 0.10 * (1 - v)))
    return f


def shingles(col, cu=16, cv=9, seed=0, round_=0.0):
    """Bardeaux ou ardoises : rangs décalés, quelques pièces manquantes ou de travers."""
    def f(u, v, P):
        y = v * cv
        j = np.floor(y)
        x = u * cu + 0.5 * (j % 2) + 0.25 * _hash(_i(j), _i(j) * 0, _i(j) * 0, seed)
        i = np.floor(x)
        fx, fy = x - i, y - j
        t = _hash(_i(np.mod(i, cu)), _i(j), _i(j) * 0, 3 + seed)
        drop = 0.10 * _hash(_i(np.mod(i, cu)), _i(j), _i(j) * 0 + 1, 3 + seed) + round_ * (np.abs(fx - 0.5) * 2) ** 2.5
        q = np.stack([u * 60, v * 14, t * 11], -1)
        out = mul(col, 0.70 + 0.52 * t + 0.14 * noise(q, 1.0, 5))
        out = out * (1 - 0.55 * smooth(0.06, 0.02, np.minimum(fx, 1 - fx)))[..., None]                        # joints
        out = out * (1 - 0.60 * smooth(drop + 0.02, drop - 0.03, fy))[..., None]                             # ombre du bord bas
        out = mix(out, light(col, 0.22), 0.35 * smooth(drop + 0.16, drop + 0.04, fy) * smooth(drop, drop + 0.04, fy))
        gone = _hash(_i(np.mod(i, cu)), _i(j), _i(j) * 0 + 2, 9 + seed) > 0.965
        out = np.where(gone[..., None], np.asarray(col) * 0.28, out)
        g = np.stack([u * 5, v * 4, u * 0], -1)
        return mix(out, mul(MOSS, 0.85 + 0.35 * noise(q, 0.6, 9)), 0.8 * smooth(0.16, 0.46, fbm(g, 1.0, 5, 15 + seed)))
    return f


ROOFS = {"chaume": (lambda: thatch(C["hamlet_thatch"] * 1.12), 0.22), "ardoise": (lambda: shingles(C["hamlet_slate"] * 1.05, 18, 10, 2), 0.07),
         "bardeau": (lambda: shingles(lerp(WOOD, ROCK, 0.30) * 0.82, 15, 8, 5, 0.12), 0.08), "bardeau_rouge": (lambda: shingles(lerp(C["accent"], WOOD, 0.45) * 0.72, 15, 8, 6, 0.12), 0.08)}


def slope(bone, e0, e1, r1, r0, kind, sag=0.05, nu=10, nv=None, mesh="toit", rows_=None, inside=(0, 0.5, 0)):
    """Versant : égout e0 → e1, faîte r0 → r1 (points 3D, vus de face, de gauche à droite)."""
    paint, thick = ROOFS[kind]
    e0, e1, r0, r1 = (np.asarray(p, float) for p in (e0, e1, r0, r1))
    n = np.cross(e1 - e0, r0 - e0)
    n /= np.linalg.norm(n)
    if n[1] < 0:
        n = -n
    beam.n += 1
    s = beam.n
    laps = rows_ or (5 if kind == "chaume" else 8)
    # v : 0 à 0,08 dessous du bord, puis le versant ; chaque rang recouvre le précédent.
    vs = [0, 0.04, 0.08] + [0.08 + 0.92 * (k + e) / laps for k in range(laps) for e in ((0.5, 1.0) if kind == "chaume" else (0.94, 1.0))]
    if kind != "chaume":
        vs = vs[:-1] + [1.0]

    def f(u, v):
        t = np.clip((v - 0.08) / 0.92, 0, 1)
        base = (e0 * (1 - u)[..., None] + e1 * u[..., None]) * (1 - t)[..., None] + (r0 * (1 - u)[..., None] + r1 * u[..., None]) * t[..., None]
        lap = 1 - (t * laps - 1e-6) % 1.0
        lift = thick * (1 + (0.22 if kind == "chaume" else 0.55) * lap)
        lift = np.where(v < 0.08, np.interp(v, [0, 0.04, 0.08], [-0.02, thick * 0.35, thick * 1.0]), lift)
        p = base + n * lift[..., None]
        p = p + n * (0.030 * noise(np.stack([u * 5 + s, t * 3, u * 0], -1), 1.0, 5))[..., None]
        p[..., 1] -= sag * np.sin(np.pi * u) * (0.35 + 0.65 * t)
        edge = np.where(v < 0.06, 0.04 * noise(np.stack([u * 14 + s, u * 0, u * 0], -1), 1.0, 8), 0)
        p[..., 1] += edge
        return p
    add(bone, f"versant_{s}", f, nu, 0, paint(), closed=False, vs=vs, share="toit_" + kind, px=(448, 384), mesh=mesh, inside=inside)
    # Tranches de rive.
    for u0 in (0.0, 1.0):
        g = lambda u, v, u0=u0: f(np.full_like(u, u0), 0.05 + 0.95 * v) - n * (thick * 1.25 * u)[..., None]
        add(bone, f"rive_{s}_{u0:.0f}", g, 1, 10, paint(), closed=False, share="toit_" + kind, px=(448, 384), mesh=mesh, inside=inside)


def gable_roof(bone, hx, hz, y, ridge, over=0.35, eave=0.30, kind="chaume", sag=0.05, along="x", verge=True, tint="charpente", center=(0, 0)):
    """Toit à deux pans. hx, hz : demi-tailles des murs ; faîte dans l'axe `along`, à la hauteur `ridge`."""
    L, W = (hx, hz) if along == "x" else (hz, hx)
    slope_ = (ridge - y) / W
    P = (lambda a, h, b: v3(center[0] + a, h, center[1] + b)) if along == "x" else (lambda a, h, b: v3(center[0] + b, h, center[1] + a))
    lo = y - eave * slope_
    thick = ROOFS[kind][1]
    for s in (-1, 1):
        slope(bone, P(-L - over, lo, s * (W + eave)), P(L + over, lo, s * (W + eave)), P(L + over, ridge, 0), P(-L - over, ridge, 0), kind, sag)
    top = ridge + thick * 1.25
    line = [P(a, top - sag * math.sin(math.pi * (a / (L + over) + 1) / 2), 0) for a in np.linspace(-L - over - 0.03, L + over + 0.03, 9)]
    if kind == "chaume":
        add(bone, "faitage", tube(line, [0.13, 0.15, 0.13], [0.20, 0.22, 0.20], disp=lambda u, v: 0.018 * np.sin(v * 60), caps=(0.02, 0.02)), 10, 0, ROOFS[kind][0](), vs=rows(14, 0.02, 0.02),
                share="toit_" + kind, px=(448, 384), mesh="toit")
    else:
        line = [p - [0, thick * 0.45, 0] for p in line]
        add(bone, "faitiere", tube(line, [0.045, 0.045], [0.105, 0.105], caps=(0.01, 0.01), power=4.0), 10, 0, wood_rect(TINTS[tint], 5), vs=rows(10, 0.01, 0.01), share=f"bois_{tint}_0", px=(64, 320), mesh="toit")
    if verge:                                                                                  # planches de rive
        for a in (-1, 1):
            for s in (-1, 1):
                q = a * (L + over - 0.03)
                beam(bone, P(q, lo - 0.02, s * (W + eave)), P(q, ridge + 0.01, 0), 0.05, 0.16, tint)


# --- Ouvertures, ferronnerie --------------------------------------------------------------------------------------
def frame_of(origin, facing):
    """Repère d'une façade : renvoie P(x, y, z) avec z vers l'extérieur. `facing` : direction (x, z)."""
    o, f = np.asarray(origin, float), np.asarray(facing, float)
    f = v3(f[0], 0, f[1]) / math.hypot(*f)
    r = np.cross(v3(0, 1, 0), f)
    return lambda x, y, z=0.0: o + r * x + v3(0, y, 0) + f * z


def window(bone, P, w, h, tint="charpente", bars=True, shutters=None, sill=True):
    """Encadrement autour d'une vitre de w × h centrée en P(0, 0) ; la vitre lumineuse reste gérée par le jeu."""
    t = 0.09
    beam(bone, P(-w / 2 - t, h / 2 + t / 2, 0.03), P(w / 2 + t, h / 2 + t / 2, 0.03), 0.10, t, tint)
    beam(bone, P(-w / 2 - t, -h / 2 - t / 2, 0.04), P(w / 2 + t, -h / 2 - t / 2, 0.04), 0.15 if sill else 0.10, t * 0.9, tint)
    for s in (-1, 1):
        beam(bone, P(s * (w / 2 + t / 2), -h / 2, 0.03), P(s * (w / 2 + t / 2), h / 2, 0.03), 0.10, t, tint, up=P(1, 0) - P(0, 0))
    if bars:
        beam(bone, P(0, -h / 2, 0.035), P(0, h / 2, 0.035), 0.035, 0.035, tint, up=P(1, 0) - P(0, 0), warp=0)
        beam(bone, P(-w / 2, 0.02, 0.035), P(w / 2, 0.02, 0.035), 0.035, 0.035, tint, warp=0)
    if shutters:
        for s in (-1, 1):
            x0 = s * (w / 2 + t + 0.03)
            sw = w * 0.52
            tilt = 0.10
            for k in range(3):
                x = x0 + s * sw * (k + 0.5) / 3
                z = 0.05 + tilt * (k + 0.5) / 3
                beam(bone, P(x, -h / 2 - 0.02, z), P(x, h / 2 + 0.02, z), 0.035, sw / 3 * 0.96, "bois", up=P(1, 0) - P(0, 0), paint=shutters)
            for y in (-0.3, 0.3):
                beam(bone, P(x0, y * h, 0.09), P(x0 + s * sw, y * h, 0.09 + tilt), 0.03, 0.07, "bois", paint=shutters)


def door(bone, P, w, h, tint="fonce", paint=None, n=5, ajar=0.0, framed=True):
    """Porte en planches, encadrée, avec pentures et poignée. P(0, 0) = bas du milieu ; ajar : angle d'ouverture."""
    F = P
    if ajar:
        dark_panel(bone, lambda x, y, z=0.0: F(x, y, z + 0.012), w, h)
        ca, sa = math.cos(ajar), math.sin(ajar)
        P = lambda x, y, z=0.0: F(-w / 2 + (x + w / 2) * ca - z * sa, y, (x + w / 2) * sa + z * ca + 0.02)
    side = P(1, 0) - P(0, 0)
    for k in range(n):
        x = -w / 2 + w * (k + 0.5) / n
        beam(bone, P(x, 0.02, 0.03), P(x, h, 0.03), 0.05, w / n * 0.97, tint, up=side, paint=paint)
    if framed:
        for s in (-1, 1):
            beam(bone, F(s * (w / 2 + 0.07), 0, 0.03), F(s * (w / 2 + 0.07), h + 0.12, 0.03), 0.13, 0.13, "charpente", up=F(1, 0) - F(0, 0))
        beam(bone, F(-w / 2 - 0.18, h + 0.08, 0.04), F(w / 2 + 0.18, h + 0.08, 0.04), 0.16, 0.16, "charpente")
    for y in (0.22, 0.78):
        iron_bar(bone, P(-w / 2 + 0.02, y * h, 0.065), P(w * 0.30, y * h, 0.065), 0.045, 0.014, up=(0, 1, 0))
    ring(bone, P(w * 0.36, h * 0.48, 0.085), 0.045, 0.009, side, v3(0, 1, 0))


def iron(col=None, rust=0.5):
    col = v3(0.17, 0.165, 0.17) if col is None else np.asarray(col)

    def f(u, v, P):
        q = np.stack([np.cos(u * TAU), np.sin(u * TAU), v * 9], -1)
        out = mul(col, 0.95 + 0.30 * fbm(q, 1.6, 4, 2))
        out = mix(out, light(col, 0.20), 0.35 * smooth(0.25, 0.5, noise(q, 2.2, 5)))
        return mix(out, v3(0.34, 0.18, 0.10), rust * smooth(0.0, 0.45, fbm(q, 1.2, 4, 9)))
    return f


METALS = {"fer": iron(), "laiton": iron(C["fisher_brass"], 0.25), "zinc": iron(light(ROCK, 0.05), 0.35)}


def iron_bar(bone, a, b, w, h, up=(0, 1, 0), metal="fer", mesh="fer"):
    a, b = np.asarray(a, float), np.asarray(b, float)
    x = (b - a) / np.linalg.norm(b - a)
    y = np.asarray(up, float) - x * (np.asarray(up, float) @ x)
    y /= np.linalg.norm(y)
    beam.n += 1
    add(bone, f"fer_{beam.n}", bar(np.linalg.norm(b - a), h, w, (a + b) / 2, np.stack([x, y, np.cross(x, y)], 1), min(w, h) * 0.2), 0, 0, METALS[metal],
            us=[0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1], vs=[0, 0.04, 0.96, 1], share="metal_" + metal, px=(64, 128), mesh=mesh)


def iron_rod(bone, pts, r, metal="fer", nu=6, nv=8, mesh="fer"):
    beam.n += 1
    add(bone, f"tringle_{beam.n}", tube(pts, [r, r], caps=(0.03, 0.03)), nu, 0, METALS[metal], vs=rows(nv, 0.03, 0.03), share="metal_" + metal, px=(64, 128), mesh=mesh)


def ring(bone, c, radius, r, ax, ay, metal="fer", nv=14):
    t = np.linspace(0, TAU, nv + 1)
    beam.n += 1
    add(bone, f"anneau_{beam.n}", tube(np.asarray(c) + np.outer(np.cos(t), np.asarray(ax, float) * radius) + np.outer(np.sin(t), np.asarray(ay, float) * radius), [r, r]), 6, nv, METALS[metal],
            share="metal_" + metal, px=(64, 128), mesh="fer")


def turned(bone, profile, center, color, key, nu=16, px=(128, 128), basis=None, mesh="tourne"):
    """Pièce de révolution (tonneau, seau, pied, chapeau de lanterne)."""
    f, d = disc(profile, center, basis)
    beam.n += 1
    add(bone, f"tour_{beam.n}", f, nu, 0, color, vs=d, share=key, px=px, mesh=mesh)


def staves(col, n=14, seed=0):
    """Douelles de tonneau ou de seau."""
    def f(u, v, P):
        k = np.floor(u * n)
        s = np.abs((u * n) % 1.0 - 0.5) * 2
        t = _hash(_i(np.mod(k, n)), _i(k) * 0, _i(k) * 0, seed)
        q = np.stack([u * 60, v * 4, t * 5], -1)
        out = mul(col, 0.80 + 0.30 * t + 0.20 * fbm(q, 0.8, 4, 3))
        return out * (1 - 0.55 * smooth(0.86, 0.97, s))[..., None]
    return f


def lantern(bone, hook, size=1.0, mesh="lanterne"):
    """Lanterne de fer suspendue sous `hook`. Le verre lumineux (rayon 0,09, de -0,42 à -0,18) reste géré par le jeu."""
    c = np.asarray(hook, float)
    s = size
    turned(bone, np.array([(0, -0.48), (0.115, -0.48), (0.125, -0.465), (0.125, -0.44), (0.10, -0.425), (0, -0.425)]) * s, c, METALS["fer"], "metal_tour", 14, (128, 64), mesh=mesh)
    turned(bone, np.array([(0, -0.19), (0.13, -0.19), (0.145, -0.175), (0.12, -0.14), (0.06, -0.095), (0.05, -0.085), (0.05, -0.06), (0.03, -0.045), (0, -0.04)]) * s, c, METALS["fer"], "metal_tour", 14, (128, 64), mesh=mesh)
    for k in range(4):
        a = TAU * k / 4 + 0.78
        o = v3(math.cos(a), 0, math.sin(a)) * 0.108 * s
        iron_rod(bone, [c + o + [0, -0.44 * s, 0], c + o * 1.03 + [0, -0.31 * s, 0], c + o + [0, -0.17 * s, 0]], 0.008 * s, nu=5, nv=3, mesh=mesh)
    t = np.linspace(0, math.pi, 9)
    iron_rod(bone, np.stack([c[0] + np.cos(t) * 0.05 * s, c[1] - 0.05 * s + np.sin(t) * 0.05 * s, np.full(9, c[2])], -1), 0.007 * s, nu=5, nv=9, mesh=mesh)
