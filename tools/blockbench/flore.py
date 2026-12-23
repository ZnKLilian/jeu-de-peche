"""Sous-bois, haies, potagers et plantes de pied de mur (voir batiments.py). Tout ondule au vent dans le jeu.
Les éléments semés en nombre ont aussi une version « _loin », allégée."""
import math

import numpy as np

import decor as D
from bbkit import TAU, fbm, noise, rot, rows, smooth, spline, tube, v3
from decor import C, GRASS, MOSS, ROCK, WOOD, dark, element, lerp, light, mix, mul

U = lambda a, b: D.RNG.uniform(a, b)
STRAW = C["folk_straw"]
few = lambda n: max(3, n // 3) if D.M.low else n


def strips(bone, name, items, color, key, px, mesh="feuilles"):
    """Lanières : liste de (points, demi-largeurs, côté). Dessin : u en travers, v de la base à la pointe."""
    V, F, T = [], [], []
    for pts, ws, side in items:
        b, n = len(V), len(pts)
        for p, w in zip(pts, ws):
            p, s = np.asarray(p, float), np.asarray(side, float) * w
            V += [p - s, p + s]
        for j in range(n - 1):
            q0, q1 = j / (n - 1), (j + 1) / (n - 1)
            F.append([b + 2 * j, b + 2 * j + 1, b + 2 * j + 3, b + 2 * j + 2])
            T.append([(0, q0), (1, q0), (1, q1), (0, q1)])
    D.M.add_raw(bone, name, V, F, T, color, key, px, mesh=mesh)


def leafs(bone, name, items, col, key):
    """Feuilles pliées : (attache, direction, normale, taille)."""
    V, F, T = [], [], []
    for p, way, up, s in items:
        p, way, up = (np.asarray(q, float) for q in (p, way, up))
        way = way / np.linalg.norm(way)
        side = np.cross(way, up)
        side /= max(np.linalg.norm(side), 1e-6)
        out = np.cross(side, way)
        b = len(V)
        V += [p, p + way * s * 0.45 - side * s * 0.32 + out * s * 0.09, p + way * s, p + way * s * 0.45 + side * s * 0.32 + out * s * 0.09]
        F.append([b, b + 1, b + 2, b + 3])
        k = D.RNG.integers(8)
        T.append([((k + a) / 8, t) for a, t in ((0.5, 0.98), (0.04, 0.55), (0.5, 0.02), (0.96, 0.55))])
    D.M.add_raw(bone, name, V, F, T, D.leaf_card(col), "feuille_" + key, (256, 64), mesh="feuilles")


def blade_col(col, tip, turn=0.72):
    def f(u, v, P):
        x = np.abs(u - 0.5) * 2
        out = mul(col, (0.50 + 0.60 * v) * (1 - 0.18 * x))
        out = mix(out, light(np.asarray(col) * 1.2, 0.08), 0.5 * smooth(0.18, 0.05, x))
        return mix(out, tip, 0.75 * smooth(turn, 1.0, v + 0.1 * np.sin(u * 9)))
    return f


def tuft(bone, n, h, spread, bend, w, col, tip, key, heads=0, center=(0, 0), headcol=None):
    items, hs = [], []
    for k in range(few(n)):
        a = U(0, TAU)
        r = spread * U(0, 1) ** 0.6
        base = v3(center[0] + math.cos(a) * r, -0.04, center[1] + math.sin(a) * r)
        d = v3(math.cos(a + U(-0.6, 0.6)), 0, math.sin(a + U(-0.6, 0.6)))
        H, B = h * U(0.6, 1.1), bend * U(0.4, 1.2)
        qs = (0, 0.6, 1.0) if D.M.low else (0, 0.4, 0.72, 1.0)
        pts = [base + d * B * q ** 2.2 + [0, H * (q - 0.16 * B * q ** 3), 0] for q in qs]
        ws = [w * np.interp(q, [0, 0.4, 0.72, 1.0], [0.85, 1.0, 0.7, 0.05]) * (2.0 if D.M.low else 1) for q in qs]
        items.append((pts, ws, v3(-d[2], 0, d[0])))
    strips(bone, "brins_" + key, items, blade_col(col, tip), "lame_" + key, (32, 160))
    for k in range(0 if D.M.low else heads):
        a, r = U(0, TAU), spread * 0.7 * U(0, 1)
        p = v3(center[0] + math.cos(a) * r, 0, center[1] + math.sin(a) * r)
        e = p + v3(math.cos(a) * 0.18, h * U(1.0, 1.3), math.sin(a) * 0.18)
        d = (e - p) / np.linalg.norm(e - p)
        s = v3(-math.sin(a), 0, math.cos(a))
        hs.append(([p, (p + e) / 2, e], [0.004, 0.003, 0.002], s))
        for q in (s, np.cross(d, s)):
            hs.append(([e - d * 0.17, e - d * 0.09, e + d * 0.03], [0.005, 0.014, 0.002], q))
    if hs:
        hc = headcol if headcol is not None else lerp(STRAW, col, 0.2) * 1.15
        strips(bone, "epis_" + key, hs, lambda u, v, P: mul(hc, 0.72 + 0.30 * v + 0.10 * np.sin(v * 24)), "epi_" + key, (16, 64))


# --- Sous-bois ---------------------------------------------------------------------------------------------------
def tall_grass(bone, k):
    green = lerp(GRASS, C["sand"], 0.12)
    if k == 0:
        tuft(bone, 46, 0.85, 0.42, 0.42, 0.015, dark(green, 0.05), lerp(STRAW, green, 0.3), "haute", 9)
    elif k == 1:
        tuft(bone, 40, 0.95, 0.36, 0.55, 0.012, lerp(green, STRAW, 0.55), STRAW * 1.1, "seche", 14)
    else:
        tuft(bone, 60, 0.80, 0.30, 0.62, 0.011, dark(lerp(GRASS, C["water_shallow"], 0.25), 0.18), lerp(STRAW, GRASS, 0.4), "jonc", 7, headcol=dark(WOOD, 0.2))


def fern(bone, k):
    col = [dark(lerp(GRASS, C["flower_yellow"], 0.10), 0.10), lerp(lerp(GRASS, C["accent"], 0.35), STRAW, 0.35)][k]
    items, ribs = [], []
    n = 7 if D.M.low else 11
    for j in range(n):
        a = TAU * j / n + U(-0.2, 0.2)
        d, s = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a))
        ln, h = U(0.70, 1.0), U(0.42, 0.68)
        at = lambda t: d * ln * (t ** 1.1) + v3(0, h * math.sin(min(t * 1.25, 1.0) * math.pi * 0.62) * (1 - 0.35 * t ** 3) - 0.04 + 0.04 * t, 0)
        ts = np.linspace(0, 1, 4 if D.M.low else 6)
        ribs.append(([at(t) for t in ts], [0.008 * (1 - 0.8 * t) for t in ts], s))
        m = 5 if D.M.low else 11
        for i in range(m):
            t = 0.16 + 0.82 * i / m
            p, q = at(t), at(min(t + 0.04, 1))
            f = q - p
            w = 0.24 * math.sin(math.pi * min(t * 1.05, 1) ** 0.62) + 0.02
            for sgn in (-1, 1):
                way = s * sgn * 0.92 + f / np.linalg.norm(f) * 0.42 - v3(0, 0.12, 0)
                items.append(([p, p + way * w * 0.5 + [0, 0.012, 0], p + way * w], [0.020 if not D.M.low else 0.04, 0.026 if not D.M.low else 0.05, 0.003], f / np.linalg.norm(f)))

    def paint(u, v, P):
        x = np.abs(u - 0.5) * 2
        teeth = np.abs(np.sin(v * 24 * 1.0 + np.sign(u - 0.5) * 0.6))
        out = mul(col, 0.62 + 0.40 * v + 0.16 * teeth)
        out = out * (1 - 0.55 * smooth(0.45, 0.95, x) * (1 - teeth))[..., None]
        return mix(out, light(np.asarray(col) * 1.25, 0.08), 0.5 * smooth(0.16, 0.05, x))
    strips(bone, "pennes", items, paint, f"fougere_{k}", (32, 96))
    strips(bone, "rachis", ribs, lambda u, v, P: mul(lerp(col, WOOD, 0.45), 0.8 + 0.3 * v), f"rachis_{k}", (8, 32))


def bramble(bone, k):
    """Ronces : tiges en arceaux, feuilles, quelques mûres."""
    col = dark(lerp(GRASS, C["folk_cloth"], 0.10), 0.22)
    cane = lerp(C["folk_cloth"], WOOD, 0.55)
    items, arcs = [], []
    for j in range(6 if D.M.low else 11):
        a = U(0, TAU)
        p, e = v3(U(-0.5, 0.5), -0.05, U(-0.4, 0.4)), None
        d = v3(math.cos(a), 0, math.sin(a))
        ln, h = U(0.8, 1.5), U(0.55, 1.05)
        at = lambda t: p + d * ln * t + v3(0, h * math.sin(min(1.08 * t, 1) * math.pi) ** 0.8 + 0.02, 0)
        ts = np.linspace(0, 1, 4 if D.M.low else 8)
        arcs.append(([at(t) for t in ts], [0.012 * (1 - 0.6 * t) for t in ts], v3(-d[2], 0.3, d[0])))
        arcs.append(([at(t) for t in ts], [0.012 * (1 - 0.6 * t) for t in ts], v3(0, 1, 0)))
        for i in range(9 if D.M.low else 38):
            t = U(0.12, 1.0)
            q = at(t)
            w = v3(U(-1, 1), U(-0.3, 0.7), U(-1, 1))
            items.append((q, w, v3(U(-0.4, 0.4), 1, U(-0.4, 0.4)), (0.17 if not D.M.low else 0.30) * U(0.7, 1.25)))
    leafs(bone, "feuilles", items, col, "ronce")
    strips(bone, "tiges", arcs, lambda u, v, P: mul(cane, 0.7 + 0.4 * v), "tige_ronce", (8, 32))
    for j in range(0 if D.M.low else 9):
        q = v3(U(-0.9, 0.9), U(0.25, 0.85), U(-0.8, 0.8))
        D.M.add(bone, f"mure_{j}", D.sphere(q, (0.022, 0.026, 0.022), 0.25, j, 1.0), 7, 5, lambda u, v, P: mul(lerp(C["folk_paint"], C["folk_robe"], 0.6) * 1.1, 0.6 + 0.7 * np.abs(np.sin(u * 40) * np.sin(v * 20))), share="mure", px=(24, 16), mesh="mures")


def nettle(bone):
    col = dark(lerp(GRASS, C["water_shallow"], 0.12), 0.20)
    items, stems = [], []
    for j in range(5 if D.M.low else 13):
        p = v3(U(-0.42, 0.42), -0.04, U(-0.42, 0.42))
        e = p + v3(U(-0.12, 0.12), U(0.6, 1.05), U(-0.12, 0.12))
        stems.append(([p, (p + e) / 2, e], [0.006, 0.005, 0.002], v3(1, 0, 0)))
        stems.append(([p, (p + e) / 2, e], [0.006, 0.005, 0.002], v3(0, 0, 1)))
        for i in range(4 if D.M.low else 8):
            t = 0.22 + 0.78 * i / 8 * (2 if D.M.low else 1)
            q = p + (e - p) * min(t, 1)
            for s in (-1, 1):
                a = i * math.pi / 2 + j
                items.append((q, v3(math.cos(a) * s, 0.05 - 0.45 * (1 - t), math.sin(a) * s), (0, 1, 0), (0.17 if not D.M.low else 0.28) * (1.15 - 0.65 * t)))
    leafs(bone, "feuilles", items, col, "ortie")
    strips(bone, "tiges", stems, lambda u, v, P: mul(col, 0.7 + 0.3 * v), "tige_ortie", (8, 32))


def sapling(bone, k):
    """Arbrisseau de lisière, 2,4 m."""
    skin = D.bark(dark(WOOD, 0.10), 0.3, 2.4, 5.0, seed=15 + k)
    col = [dark(GRASS, 0.12), lerp(GRASS, C["flower_yellow"], 0.30)][k]
    top = v3(0.12, 2.2, -0.05)
    D.limb(bone, "tronc", [(0, -0.15, 0), (0.05, 0.8, 0.03), top], [0.055, 0.040, 0.014], skin, 8, 6, density=0.6)
    clumps = [(top + [0, 0.05, 0], (0.42, 0.42, 0.40))]
    for j in range(4):
        a, h = TAU * j / 4 + k, 0.85 + 0.32 * j
        e = v3(math.cos(a) * 0.55, h + 0.42, math.sin(a) * 0.55)
        D.limb(bone, f"branche_{j}", [(0.05, h, 0.02), e * [0.5, 1, 0.5] - [0, 0.12, 0], e], [0.026, 0.020, 0.008], skin, 6, 4, density=0.5)
        clumps.append((e, (0.40, 0.30, 0.38)))
    D.crown(bone, clumps, col, f"arbuste_{k}", 170, 0.17, 10, 6, seed=k * 5 + 200)


def young_fir(bone):
    skin = D.bark(dark(WOOD, 0.15), 0.3, 2.4, 5.0, seed=30)
    col = dark(lerp(GRASS, C["water_deep"], 0.12), 0.20)
    D.limb(bone, "tronc", [(0, -0.12, 0), (0.02, 0.8, 0), (0, 1.75, 0)], [0.050, 0.034, 0.008], skin, 7, 4, density=0.5)
    laps = 5
    for j in range(laps):
        r, y0, y1 = 0.62 * (1 - j / laps) + 0.10, 0.16 + 0.31 * j, 0.68 + 0.31 * j + 0.05 * (j == laps - 1)

        def f(u, v, r=r, y0=y0, y1=y1, j=j):
            a = u * TAU
            zig = 1 + 0.16 * np.sign(np.sin(a * 9 + j)) * np.abs(np.sin(a * 9 + j)) ** 0.7 * (1 - v)
            rr = r * (1 - v) ** 0.85 * zig + 0.012
            return np.stack([np.cos(a) * rr, y0 + (y1 - y0) * v - 0.06 * (1 - v) * np.sin(a * 9 + j), np.sin(a) * rr], -1)
        D.M.add(bone, f"jupe_{j}", f, 27, 4, D.needles(col, 3), share="jupe_jeune", px=(256, 96), mesh="feuilles", inside=(0, y0, 0))


def leaf_litter(bone):
    """Feuilles mortes éparpillées, 2,4 m."""
    items = []
    for j in range(20 if D.M.low else 85):
        a, r = U(0, TAU), 1.2 * U(0, 1) ** 0.6
        b = U(0, TAU)
        items.append(((math.cos(a) * r, 0.015 + U(0, 0.03), math.sin(a) * r), (math.cos(b), U(-0.05, 0.30), math.sin(b)), (U(-0.3, 0.3), 1, U(-0.3, 0.3)), U(0.10, 0.17) * (1.8 if D.M.low else 1)))
    leafs(bone, "feuilles", items, lerp(lerp(C["accent"], WOOD, 0.50), STRAW, 0.25) * 0.85, "morte")


def fungi(bone):
    """Ronde de champignons pâles et rouges."""
    for j in range(3):
        a = TAU * j / 3
        D.mushrooms(bone, (math.cos(a) * 0.30, 0.0, math.sin(a) * 0.30), 4)
        D.M.patches[-1]["name"] += f"_{j}"


def foxglove(bone):
    """Digitales : hampes de clochettes pourpres."""
    col = dark(GRASS, 0.12)
    tuft(bone, 20, 0.30, 0.26, 0.5, 0.030, col, col * 1.1, "digitale")
    bell = lerp(C["flower_violet"], C["folk_paint"], 0.40)
    items, stems = [], []
    for j in range(3 if D.M.low else 5):
        p = v3(U(-0.22, 0.22), 0, U(-0.22, 0.22))
        e = p + v3(U(-0.10, 0.10), U(0.85, 1.25), U(-0.10, 0.10))
        for s in ((1, 0, 0), (0, 0, 1)):
            stems.append(([p, (p + e) / 2, e], [0.008, 0.006, 0.002], v3(*s)))
        for i in range(7 if D.M.low else 15):
            t = 0.38 + 0.60 * i / 15 * (15 / 7 if D.M.low else 1)
            q, a, s = p + (e - p) * t, i * 2.4, 0.095 * (1.25 - t) * (1.5 if D.M.low else 1)
            d = v3(math.cos(a), -0.75, math.sin(a))
            for w in (v3(-math.sin(a), 0, math.cos(a)), np.cross(d / np.linalg.norm(d), v3(-math.sin(a), 0, math.cos(a)))):
                items.append(([q, q + d * s * 0.6, q + d * s], [0.006, 0.020 * (1.3 - t), 0.026 * (1.3 - t)], w))
    strips(bone, "clochettes", items, lambda u, v, P: mix(mul(bell, 0.65 + 0.55 * v), light(bell, 0.6), 0.5 * smooth(0.75, 0.95, v)), "clochette", (16, 32))
    strips(bone, "hampes", stems, lambda u, v, P: mul(col, 0.8 + 0.3 * v), "hampe", (8, 32))


# --- Haies, lierre, vergers ----------------------------------------------------------------------------------------
def hedge(bone, k):
    """Haie de 2 m le long de X, 1,2 m de haut ; les bouts se recouvrent."""
    col = [dark(GRASS, 0.20), dark(lerp(GRASS, C["flower_yellow"], 0.12), 0.16)][k]
    clumps = []
    for j in range(4):
        x = -0.84 + 0.56 * j
        clumps.append((v3(x, 0.46 + U(-0.03, 0.03), U(-0.05, 0.05)), (0.50, 0.52, 0.42)))
        if j % 2 == k:
            clumps.append((v3(x + 0.2, 0.92 + U(-0.05, 0.05), U(-0.05, 0.05)), (0.42, 0.30, 0.34)))
    D.crown(bone, clumps, col, f"haie_{k}", 260, 0.15, 12, 7, seed=k * 7 + 300)


def ivy(bone, k):
    """Lierre grimpant sur un mur (plan z = 0, feuilles vers -Z), 2,6 × 2,8 m."""
    col = dark(lerp(GRASS, C["water_deep"], 0.05), 0.20)
    items, stems = [], []
    paths = []
    for j in range(7):
        x0 = -1.0 + 0.33 * j + U(-0.1, 0.1)
        top = (2.7 if k == 0 else 1.9) * U(0.45, 1.0)
        ph = U(0, 6)
        at = lambda t, x0=x0, top=top, ph=ph: v3(x0 + 0.22 * math.sin(t * 5 + ph) * t + 0.10 * math.sin(t * 13 + ph), top * t - 0.05, -0.02)
        paths.append(at)
        ts = np.linspace(0, 1, 9)
        stems.append(([at(t) for t in ts], [0.014 * (1 - 0.75 * t) for t in ts], v3(1, 0, 0)))
    for j in range(520):
        at = paths[D.RNG.integers(len(paths))]
        t = U(0, 1) ** 0.85
        q = at(t) + v3(D.RNG.normal() * 0.13 * (1.25 - t), D.RNG.normal() * 0.08, 0)
        q[1] = max(q[1], 0.02)
        items.append((q + [0, 0, U(-0.07, -0.01)], (U(-0.8, 0.8), -1, U(-0.35, 0.0)), (U(-0.3, 0.3), 0.35, -1), U(0.11, 0.19) * (1.1 - 0.35 * t)))
    leafs(bone, "feuilles", items, col, "lierre")
    strips(bone, "lianes", stems, lambda u, v, P: mul(dark(WOOD, 0.25), 0.8 + 0.3 * v), "liane", (8, 64))


def apple_tree(bone, k):
    """Vieux pommier tordu, 3,8 m, pommes rouges."""
    skin = lambda j: D.bark(dark(lerp(WOOD, ROCK, 0.45), 0.10), 0.85, 2.8, seed=50 + k * 5 + j)
    lean = 0.25 if k else -0.20
    fork = v3(lean, 1.25, 0.05)
    D.limb(bone, "tronc", [(0, -0.25, 0), (lean * 0.15, 0.45, 0.08), fork, fork + [lean * 0.4, 0.35, 0]], [0.27, 0.19, 0.17, 0.12], skin(0), 13, 8, density=0.9, disp=lambda u, v: 0.05 * np.sin(u * TAU * 3 + v * 6) * (1 - 0.4 * v) + 0.015 * np.sin(u * TAU * 7 - v * 12))
    col = dark(lerp(GRASS, C["flower_yellow"], 0.10), 0.08)
    clumps = []
    for j in range(5):
        a = TAU * j / 5 + k * 0.7
        e = fork + v3(math.cos(a) * 1.15, 0.95 + 0.35 * math.sin(j * 2.3), math.sin(a) * 1.15)
        D.limb(bone, f"branche_{j}", [fork, (fork + e) / 2 + [math.cos(a) * 0.15, -0.12, math.sin(a) * 0.15], e], [0.11, 0.075, 0.03], skin(j + 1), 8, 5, density=0.5)
        clumps.append((e + [0, 0.12, 0], (0.82, 0.58, 0.80)))
    clumps.append((fork + [0, 1.55, 0], (0.95, 0.62, 0.92)))
    D.crown(bone, clumps, col, "pommier", 230, 0.22, 12, 8, seed=k * 11 + 400)
    red = lerp(C["accent"], C["folk_paint"], 0.45)
    apple = lambda u, v, P: mix(mul(red, 0.75 + 0.35 * v), C["flower_yellow"] * 0.9, 0.45 * smooth(0.3, 0.8, np.sin(u * TAU)))
    for j in range(16):
        c, r = clumps[j % len(clumps)]
        a = U(0, TAU)
        q = np.asarray(c) + v3(math.cos(a) * r[0] * 0.85, -r[1] * U(0.35, 0.65), math.sin(a) * r[2] * 0.85)
        D.M.add(bone, f"tige_pomme_{j}", D.sphere(q, (0.062, 0.058, 0.062), 0.05, j, 1.0), 9, 6, apple, share="pomme", px=(48, 32), mesh="pommes")
    for j in range(5):
        a = U(0, TAU)
        D.M.add(bone, f"tige_chute_{j}", D.sphere((math.cos(a) * U(0.5, 1.4), 0.04, math.sin(a) * U(0.5, 1.4)), (0.060, 0.055, 0.060), 0.08, j, 1.0), 8, 5, lambda u, v, P: apple(u, v, P) * 0.65, share="pomme_tombee", px=(48, 32), mesh="pommes")


# --- Potager (rangs de 3 m le long de Z) -----------------------------------------------------------------------------
def soil_ridge(bone, w=0.62, h=0.20):
    soil = C["hamlet_soil"] * 1.1
    D.M.add(bone, "terre", D.bar(3.1, w, h, (0, 0.01, 0), rot("y", math.pi / 2), 0.07, 0.07, 3.0, seed=4), 0, 0, lambda u, v, P: mul(soil, 0.70 + 0.55 * np.abs(fbm(np.stack([u * 8, v * 18, u * 0], -1), 1.0, 4, 3))),
            us=D.CORNERS, vs=[0, 0.03, 0.06] + list(np.linspace(0.1, 0.9, 9)) + [0.94, 0.97, 1], share="terre_potager", px=(64, 192), mesh="terre")


def cabbages(bone):
    soil_ridge(bone)
    col = lerp(lerp(GRASS, C["water_shallow"], 0.30), C["foam"], 0.15) * 0.92
    items = []
    for j in range(6):
        c = v3(U(-0.04, 0.04), 0.13, -1.25 + 0.5 * j)
        s = U(0.8, 1.15)
        D.M.add(bone, f"pomme_{j}", D.sphere(c + [0, 0.10 * s, 0], (0.115 * s, 0.105 * s, 0.115 * s), 0.12, j, 1.0), 12, 8, lambda u, v, P: mul(light(col, 0.12), 0.72 + 0.35 * np.abs(np.sin(u * TAU * 3 + v * 4))), share="chou", px=(64, 48), mesh="legumes")
        for i in range(13):
            a = i * 2.4
            up = 0.95 - 0.055 * i
            items.append((c + v3(math.cos(a), 0, math.sin(a)) * 0.05 * s, (math.cos(a), up, math.sin(a)), (-math.cos(a), 1, -math.sin(a)), U(0.24, 0.31) * s))
    leafs(bone, "feuilles", items, col, "chou")


def leeks(bone):
    soil_ridge(bone)
    col = lerp(GRASS, C["water_shallow"], 0.32) * 0.95
    items, whites = [], []
    for j in range(13):
        p = v3(U(-0.05, 0.05), 0.08, -1.35 + 0.225 * j)
        whites.append(([p, p + [0, 0.09, 0], p + [0, 0.17, 0]], [0.020, 0.018, 0.018], v3(1, 0, 0)))
        whites.append(([p, p + [0, 0.09, 0], p + [0, 0.17, 0]], [0.020, 0.018, 0.018], v3(0, 0, 1)))
        for i in range(6):
            a = i * 2.6 + j
            d, h = v3(math.cos(a), 0, math.sin(a)), U(0.32, 0.55)
            q = p + [0, 0.15, 0]
            items.append(([q, q + d * 0.07 + [0, h * 0.6, 0], q + d * 0.19 + [0, h, 0], q + d * 0.33 + [0, h * 0.72, 0]], [0.018, 0.020, 0.015, 0.002], v3(-d[2], 0, d[0])))
    strips(bone, "feuilles", items, blade_col(col, STRAW, 0.85), "poireau", (32, 96))
    strips(bone, "futs", whites, lambda u, v, P: mul(C["foam"] * 0.85, 0.7 + 0.3 * v), "fut_poireau", (8, 16))


def beans(bone):
    """Haricots grimpants sur trois faisceaux de perches."""
    soil_ridge(bone, 0.75)
    col = dark(GRASS, 0.06)
    pole = D.bark(lerp(C["folk_wood"], STRAW, 0.3), 0.2, 2.0, 6.0, 5)
    items = []
    for j in range(3):
        c = v3(0, 0, -1.0 + 1.0 * j)
        for i in range(4):
            a = TAU * i / 4 + 0.5
            b, t = c + v3(math.cos(a) * 0.36, 0, math.sin(a) * 0.36), c + v3(math.cos(a) * -0.05, 2.0, math.sin(a) * -0.05)
            D.M.add(bone, f"tige_{j}_{i}", tube([b, (b + t) / 2, t], [0.016, 0.014, 0.010]), 5, 3, lambda u, v, P: pole(u, v, P * 0 + 1), share="tuteur", px=(24, 128), mesh="tuteurs")
            for q in range(40):
                s = U(0.03, 0.93)
                r = q * 1.9 + i
                items.append((b + (t - b) * s + v3(math.cos(r), 0, math.sin(r)) * 0.03, (math.cos(r), U(-0.5, 0.1), math.sin(r)), (0, 1, 0), U(0.13, 0.21)))
    leafs(bone, "feuilles", items, col, "haricot")
    pods = []
    for j in range(20):
        a = U(0, TAU)
        p = v3(math.cos(a) * 0.26, U(0.5, 1.4), -1.0 + (j % 3) + math.sin(a) * 0.26)
        pods.append(([p, p - [0, 0.07, 0], p - [0, 0.15, -0.01]], [0.005, 0.009, 0.002], v3(math.sin(a), 0, -math.cos(a))))
    strips(bone, "gousses", pods, lambda u, v, P: mul(lerp(GRASS, C["flower_yellow"], 0.35), 0.8 + 0.3 * v), "gousse", (8, 32))


def pumpkins(bone):
    soil_ridge(bone, 0.85, 0.16)
    orange = lerp(C["accent"], C["flower_yellow"], 0.40) * 0.88
    items, vines = [], []
    path = lambda t: v3(0.32 * math.sin(t * 9), 0.11 + 0.03 * math.sin(t * 23), -1.45 + 2.9 * t)
    ts = np.linspace(0, 1, 16)
    vines.append(([path(t) for t in ts], [0.014] * 16, v3(1, 0, 0)))
    for j in range(30):
        q = path(U(0, 1))
        a = U(0, TAU)
        items.append((q + [0, U(0.03, 0.16), 0], (math.cos(a), U(-0.1, 0.25), math.sin(a)), (0, 1, 0), U(0.22, 0.34)))
    leafs(bone, "feuilles", items, dark(GRASS, 0.10), "citrouille")
    strips(bone, "liane", vines, lambda u, v, P: mul(dark(GRASS, 0.2), 0.9 + 0 * v), "liane_citrouille", (8, 32))
    for j, (x, z, r) in enumerate(((0.18, -1.0, 0.21), (-0.24, -0.25, 0.27), (0.20, 0.55, 0.18), (-0.12, 1.15, 0.23))):
        f = lambda u, v, x=x, z=z, r=r: v3(x, 0.08 + r * 0.72, z) + np.stack([np.cos(u * TAU) * np.sin(v * math.pi) ** 0.8, -np.cos(v * math.pi) * 0.74 + 0.16 * np.exp(-((1 - v) * 7) ** 2) * -1, np.sin(u * TAU) * np.sin(v * math.pi) ** 0.8], -1) * (r * (1 - 0.10 * np.abs(np.cos(u * TAU * 4.5)) ** 4))[..., None]
        D.M.add(bone, f"courge_{j}", f, 27, 10, lambda u, v, P: mul(orange, (0.62 + 0.42 * np.abs(np.sin(u * TAU * 4.5)) ** 0.5) * (0.70 + 0.35 * v)), share="courge", px=(128, 64), mesh="legumes")
        D.M.add(bone, f"tige_{j}", tube([(x, 0.06 + r * 1.36, z), (x + 0.01, 0.10 + r * 1.55, z), (x + 0.05, 0.12 + r * 1.68, z + 0.02)], [0.028, 0.018, 0.022]), 6, 4, lambda u, v, P: mul(lerp(GRASS, WOOD, 0.5), 0.8 + 0.2 * v), share="queue_courge", px=(16, 16), mesh="legumes")


def build():
    near = [("herbes_0", tall_grass, 0), ("herbes_1", tall_grass, 1), ("herbes_2", tall_grass, 2), ("fougere_0", fern, 0), ("fougere_1", fern, 1), ("ronce_0", bramble, 0), ("ronce_1", bramble, 1), ("ortie", nettle), ("arbuste_0", sapling, 0), ("arbuste_1", sapling, 1),
            ("jeune_sapin", young_fir), ("feuilles_mortes", leaf_litter), ("digitale", foxglove), ("haie_0", hedge, 0), ("haie_1", hedge, 1), ("pommier_0", apple_tree, 0), ("pommier_1", apple_tree, 1)]
    alone = [("champignons", fungi), ("lierre_0", ivy, 0), ("lierre_1", ivy, 1), ("potager_choux", cabbages), ("potager_poireaux", leeks), ("potager_haricots", beans), ("potager_courges", pumpkins)]
    for n, (name, f, *args) in enumerate(near + alone):
        D.M.bone(name, None, ((n % 9 - 4) * 4.2, 0, -8 - 4.5 * (n // 9)))
        element(name, f, *args, far=n < len(near))
