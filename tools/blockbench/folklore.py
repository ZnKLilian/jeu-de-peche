"""Folklore et personnages : effigies, totems, autels, séchoirs, choses qui pendent, linge, présence, marchand et
lavandières (voir batiments.py). Avant = -Z, sol = y 0. Cotes et points d'articulation repris de scripts/world/."""
import math

import numpy as np

import decor as D
from batiments import BACK, BONE_COL, FRONT, ROPE_COL, bone_rod, candle, cloth, lay, rag, rope, rubble, skull
from bbkit import TAU, ell, capsule, fbm, noise, rot, rows, smax, smin, smooth, star, tube, v3
from charpente import METALS, TINTS, add, ashlar, beam, frame_of, iron_bar, iron_rod, post, ring, staves, turned
from decor import C, MOSS, ROCK, WOOD, dark, lerp, light, mix, mul
from village import fish

SACK, STRAW, PAINT, ROBE, FACE, RED = C["folk_sack"], C["folk_straw"], C["folk_paint"], C["folk_robe"], C["folk_face"], C["folk_cloth"]


# --- Matières ----------------------------------------------------------------------------------------------------
def burlap(col=SACK, scale=1.0, seed=0, dirt=0.5):
    """Toile de sac : trame visible, taches, bas crotté."""
    def f(u, v, P):
        q = P * scale + seed
        weave = np.sin((P[..., 0] + P[..., 2]) * 420) * np.sin(P[..., 1] * 420)
        out = mul(np.asarray(col) * 1.25, 0.92 + 0.10 * weave + 0.26 * fbm(q, 6, 4, 2))
        out = mix(out, light(np.asarray(col) * 1.3, 0.10), 0.45 * smooth(0.15, 0.5, fbm(q, 11, 4, 9)))
        out = mix(out, np.asarray(col) * 0.42, 0.55 * smooth(0.12, 0.5, fbm(q, 3.4, 4, 15)))
        return mix(out, C["hamlet_soil"], dirt * smooth(0.25, 0.0, v))
    return f


def wool_cloth(col, seed=0, fold=5, hem=0.35):
    """Drap épais : plis marqués dans la peinture, usure claire sur les crêtes, ourlet poussiéreux."""
    def f(u, v, P):
        crease = np.sin(u * TAU * fold + 2.2 * noise(P * [1, 0.6, 1] + seed, 2.2, 3) + v * 2)
        out = mul(col, 0.95 + 0.24 * crease + 0.22 * fbm(P + seed, 5, 4, 2) + 0.05 * noise(P, 160, 4))
        out = mix(out, light(np.asarray(col) * 1.8, 0.05), 0.30 * smooth(0.5, 1.0, crease) * smooth(-0.1, 0.4, fbm(P, 9, 3, 7)))
        return mix(out, lerp(C["hamlet_soil"], ROCK, 0.25), hem * smooth(0.22, 0.0, v + 0.06 * fbm(P, 9, 3, 5)))
    return f


def almond(x, y, s):
    """Œil peint en amande : (blanc rouge, pupille), masques de 0 à 1."""
    lid = 0.44 * s * np.clip(1 - np.abs(x / s) ** 1.7, 0, 1)
    white = smooth(0.0, 0.12 * s, lid - np.abs(y)) * (np.abs(x) < s)
    return white, smooth(0.17 * s, 0.11 * s, np.abs(x)) * smooth(0.0, 0.05 * s, lid * 0.95 - np.abs(y))


def eye_on(out, x, y, s, col=None):
    w, p = almond(x, y, s)
    k = 0.85 + 0.3 * noise(np.stack([x * 60, y * 60, x * 0], -1), 1.0, 4)
    run = smooth(0.05 * s, 0.02 * s, np.abs(x - 0.35 * s)) * (y < 0) * (y > -0.95 * s) + smooth(0.04 * s, 0.015 * s, np.abs(x + 0.2 * s)) * (y < 0) * (y > -0.7 * s)
    out = mix(out, np.asarray(PAINT if col is None else col) * 1.15 * k[..., None], np.maximum(w, 0.75 * run) * smooth(-0.55, -0.15, noise(np.stack([x * 90, y * 90, x * 0 + 3], -1), 1.0, 8)))
    return mix(out, ROBE, p)


def eye_plate(bone, P, w, h, s, base, name, mesh="oeil", px=(160, 112)):
    """Panneau plat peint d'un œil ; P : repère d'une façade."""
    def paint(u, v, Q):
        x, y = (u - 0.5) * w, (v - 0.5) * h
        return eye_on(base(u, v, np.stack([x, y, x * 0], -1)), x, y, s)
    beam.n += 1
    add(bone, f"{name}_{beam.n}", lambda u, v: P(0, 0, 0) + (P(1, 0) - P(0, 0)) * ((u - 0.5) * w)[..., None] + (P(0, 1) - P(0, 0)) * ((v - 0.5) * h)[..., None], 1, 1, paint, closed=False,
        share=name, px=px, mesh=mesh, inside=P(0, 0, -1))


def tufts(bone, groups, col=STRAW, key="paille", w=0.010, mesh="paille"):
    """Brins : groupes (origine, direction, longueur, écart, nombre)."""
    V, F, T = [], [], []
    R = D.RNG
    for at, way, ln, spread, n in groups:
        for _ in range(n):
            d = np.asarray(way, float) + R.normal(size=3) * spread
            d /= np.linalg.norm(d)
            a = np.asarray(at, float) + R.normal(size=3) * 0.022
            s = np.cross(d, R.normal(size=3))
            s = s / np.linalg.norm(s) * w
            L = ln * R.uniform(0.6, 1.15)
            m, e = a + d * L * 0.55, a + d * L - [0, 0.16 * L, 0]
            b = len(V)
            V += [a - s, a + s, m - s * 0.8, m + s * 0.8, e - s * 0.15, e + s * 0.15]
            F += [[b, b + 1, b + 3, b + 2], [b + 2, b + 3, b + 5, b + 4]]
            T += [[(0, 0), (1, 0), (1, 0.55), (0, 0.55)], [(0, 0.55), (1, 0.55), (1, 1), (0, 1)]]
    D.M.add_raw(bone, "brins_" + key, V, F, T, lambda u, v, P: mul(np.asarray(col) * 1.2, 0.62 + 0.55 * v + 0.12 * np.sin(u * 9)), "brin_" + key, (16, 64), mesh=mesh)


def windings(bone, c, r, y0, y1, turns, w=0.012, tilt=0.0):
    t = np.linspace(0, TAU * turns, int(turns * 12) + 1)
    rope(bone, np.asarray(c, float) + np.stack([np.cos(t) * r, y0 + (y1 - y0) * t / t[-1] + tilt * np.cos(t), np.sin(t) * r], -1), w, int(turns * 10))


def horns(bone, base, spread, h, r):
    for s in (-1, 1):
        bone_rod(bone, [np.asarray(base, float) + v3(s * a * spread, b * h, c) for a, b, c in ((0.05, 0, 0), (0.26, 0.16, 0.02), (0.44, 0.46, 0.05), (0.42, 0.78, 0.08), (0.28, 1.0, 0.13))],
                 [r, r * 0.88, r * 0.66, r * 0.40, r * 0.08], 9, 9, (0.02, 0.04))


# --- Effigie -----------------------------------------------------------------------------------------------------
def effigy(bone):
    """Corps de l'épouvantail ; la tête, à part, pivote à y = 1,86."""
    post(bone, (0, -0.35, 0.02), (0.03, 1.9, 0.02), 0.052, "noir", 0.042)
    post(bone, (-0.88, 1.73, 0.0), (0.88, 1.77, 0.0), 0.036, "noir", 0.030)
    folds = lambda u, v: 0.030 * np.sin(u * TAU * 6 + 1.5 * np.sin(v * 5)) * (1 - v) ** 1.3 + 0.012 * np.sin(u * TAU * 9 + 3 * v)
    D.M.add(bone, "sac", tube([(0, 0.58, 0), (0, 0.92, 0.01), (0, 1.14, 0), (0, 1.42, -0.01), (0, 1.66, 0), (0, 1.86, 0)], [0.34, 0.275, 0.205, 0.235, 0.255, 0.085], [0.29, 0.24, 0.185, 0.200, 0.190, 0.080], folds, (0, 0.05)),
            30, 0, burlap(), vs=rows(20, 0, 0.05), density=1.1, mesh="toile")
    for k in range(9):                                                                             # ourlet en lambeaux
        a, b = TAU * k / 9, TAU * (k + 0.8) / 9
        rag(bone, (math.cos(a) * 0.34, 0.62, math.sin(a) * 0.29), (math.cos(b) * 0.34, 0.62, math.sin(b) * 0.29), D.RNG.uniform(0.10, 0.30), SACK * 0.95, "sac", k, 3, 3)
    windings(bone, (0, 0, 0), 0.215, 1.08, 1.17, 3, 0.013)
    rope(bone, [(0.10, 1.10, -0.19), (0.13, 0.95, -0.24), (0.12, 0.80, -0.27)], 0.012, 5)
    for s in (-1, 1):
        D.M.add(bone, f"manche_{s}", tube([(s * 0.10, 1.735, 0), (s * 0.34, 1.725, 0), (s * 0.60, 1.735, 0)], [0.125, 0.100, 0.115], None, lambda u, v: 0.012 * np.sin(u * TAU * 4 + v * 9), (0.12, 0)), 16, 0,
                burlap(SACK, seed=3 + s), vs=rows(7, 0.12, 0), mesh="toile")
        rag(bone, (s * 0.24, 1.66, 0.02), (s * 0.60, 1.65, 0.02), 0.34, SACK * 0.9, "sac", 5 + s, 5, 4)
    D.M.add(bone, "piece", lambda u, v: np.stack([-0.10 + 0.17 * u, 1.24 + 0.17 * v, -0.222 + 0.02 * (u - 0.5) ** 2 - 0.006 * np.sin(u * 9)], -1), 3, 3, burlap(RED * 1.1, seed=7, dirt=0), closed=False, inside=(0, 1.3, 0), mesh="toile")
    for k in range(5):
        for x in (-0.108, 0.078):
            iron_bar(bone, (x - 0.014, 1.255 + 0.034 * k, -0.226), (x + 0.014, 1.262 + 0.034 * k, -0.226), 0.005, 0.005, metal="fer")
    tufts(bone, [((s * 0.66, 1.74, 0), (s * 0.9, -0.55, 0), 0.40, 0.20, 26) for s in (-1, 1)] + [((math.cos(a) * 0.24, 0.72, math.sin(a) * 0.2), (math.cos(a) * 0.22, -1, math.sin(a) * 0.22), 0.36, 0.12, 5) for a in np.linspace(0, TAU, 12)[:-1]]
          + [((0, 1.80, 0), (0, 0.5, 0), 0.16, 0.7, 14)])


def effigy_head(bone, horned):
    def sdf(p):
        d = ell(p, (0, 0.20, 0), (0.185, 0.235, 0.18))
        d = smin(d, capsule(p, (0, 0.40, 0), (0.04, 0.60, 0.03), 0.075, 0.022), 0.09)
        d = smin(d, capsule(p, (0, 0.02, 0), (0, -0.05, 0), 0.085, 0.115), 0.05)
        return d + 0.008 * np.sin(p[..., 0] * 40 + p[..., 1] * 18) * smooth(0.12, 0.0, np.abs(p[..., 1] - 0.03)) + 0.010 * noise(p, 9, 3)

    def face(u, v, P):
        x, y = P[..., 0], P[..., 1]
        front = smooth(0.0, -0.05, P[..., 2])
        out = burlap(SACK * 1.12, 1.6, 4, 0)(u, v, P)
        out = mix(out, SACK * 0.5, 0.45 * front * (smooth(0.12, 0.03, np.hypot(x - 0.075, y - 0.245)) + smooth(0.11, 0.03, np.hypot(x + 0.075, y - 0.245))))
        eyed = eye_on(out, x - 0.075, y - 0.25, 0.078)
        out = mix(out, eyed, front)
        for a in (0.75, -0.75):                                                                     # œil cousu en croix
            d = np.abs((x + 0.075) * math.sin(a) - (y - 0.25) * math.cos(a))
            ln = np.abs((x + 0.075) * math.cos(a) + (y - 0.25) * math.sin(a))
            out = mix(out, ROBE, front * smooth(0.007, 0.004, d) * (ln < 0.05))
        line = 0.10 + 0.05 * x * x * 30 * 0.2 + 0.012 * np.sin(x * 34)
        out = mix(out, ROBE, front * smooth(0.0065, 0.003, np.abs(y - line)) * (np.abs(x) < 0.098))
        st = smooth(0.0055, 0.003, np.abs((x + 0.5) % 0.026 - 0.013)) * (np.abs(y - line) < 0.022) * (np.abs(x) < 0.095)
        out = mix(out, ROBE, front * st)
        seam = smooth(0.005, 0.002, np.abs(x + 0.005 * np.sin(y * 60))) * (y > 0.33)
        return mix(out, SACK * 0.4, seam)
    D.M.add(bone, "tete", star(sdf, (0, 0.20, 0), 0.1, 0.7), 34, 26, face, density=2.6, mesh="tete")
    windings(bone, (0, 0, 0), 0.107, 0.0, 0.055, 3, 0.012)
    tufts(bone, [((0, -0.02, 0), (0, -0.6, 0), 0.16, 0.7, 22), ((0.04, 0.58, 0.03), (0.2, 0.9, 0.1), 0.12, 0.35, 7)])
    if horned:
        horns(bone, (0, 0.36, 0), 0.75, 0.60, 0.030)
        for s in (-1, 1):
            windings(bone, (s * 0.115, 0, 0.012), 0.030, 0.40, 0.44, 2, 0.007)


# --- Totem -------------------------------------------------------------------------------------------------------
def totem(bone):
    post(bone, (0, -0.4, 0), (0.0, 3.2, 0), 0.105, "gris", 0.070, nu=12, nv=8)
    post(bone, (-0.78, 2.36, -0.02), (0.78, 2.39, -0.02), 0.042, "gris", 0.034)
    post(bone, (-0.52, 1.61, -0.02), (0.52, 1.58, -0.02), 0.036, "gris", 0.030)
    old = lerp(TINTS["gris"], BONE_COL, 0.22)
    for k in range(3):
        beam(bone, (-0.26 + 0.01 * k, 2.665 + 0.118 * k, -0.095), (0.26 - 0.015 * (k % 2), 2.668 + 0.118 * k, -0.095), 0.045, 0.114, "gris")
    eye_plate(bone, frame_of((0, 2.785, -0.121), FRONT), 0.46, 0.30, 0.185, lambda u, v, P: D.timber(old, 0, seed=5, cracks=0.6)(u, v, P), "oeil_totem")
    for y in (1.12, 2.02, 2.98):
        windings(bone, (0, 0, 0), 0.105 - 0.008 * y / 1.5, y, y + 0.13, 4, 0.013, 0.01)
    for x in (-0.05, 0.05):                                                                           # croisillons de corde aux traverses
        rope(bone, [(-0.09 + x, 2.28, -0.075), (0.02 + x, 2.38, -0.11), (0.09 + x, 2.48, -0.075)], 0.012, 5)
    horns(bone, (0, 3.10, 0), 1.5, 1.0, 0.070)
    skull(bone, (0, 1.42, -0.115), 0.085, 0, False)
    # Entailles comptées, en travers du mât.
    for k in range(9):
        iron_bar(bone, (-0.06, 0.55 + 0.045 * k, -0.092), (0.05, 0.558 + 0.045 * k, -0.095), 0.008, 0.007)
    rubble(bone, (0.14, 0.02, -0.10), (0.17, 0.12, 0.15), 1)
    rubble(bone, (-0.15, 0.01, 0.06), (0.15, 0.10, 0.16), 2)
    rubble(bone, (0.05, 0.0, 0.17), (0.13, 0.10, 0.12), 3)
    for a, b, l in ((-0.62, -0.50, 0.42), (0.40, 0.50, 0.50)):
        rag(bone, (a, 2.34, -0.03), (b, 2.34, -0.03), l, RED * 1.15, "rouge", a * 9, 3, 6)


# --- Choses qui pendent (origine au crochet) ----------------------------------------------------------------------
def hung_chime(bone):
    rope(bone, [(0, 0, 0), (0.004, -0.08, 0), (0, -0.15, 0)], 0.006, 4)
    post(bone, (-0.15, -0.155, 0), (0.15, -0.15, 0), 0.013, "gris", nu=7, nv=2)
    for k in range(5):
        x, drop = -0.12 + 0.06 * k, 0.09 + 0.10 * abs(math.sin(k * 2.1))
        rope(bone, [(x, -0.15, 0), (x, -0.15 - drop, 0)], 0.004, 2)
        ln = 0.13 + 0.03 * (k % 2)
        y = -0.15 - drop
        bone_rod(bone, [(x, y, 0), (x + 0.004, y - ln * 0.2, 0), (x, y - ln * 0.8, 0), (x + 0.004, y - ln, 0)], [0.016, 0.009, 0.009, 0.017], 7, 6, (0.12, 0.12))
    bone_rod(bone, [(0, -0.36, 0.05), (0.02, -0.40, 0.055)], [0.018, 0.014], 7, 3, (0.3, 0.3))


def hung_ribbon(bone):
    def strip(u, v):
        t = 1 - v
        a = 1.1 * np.sin(t * 5)
        x = (u - 0.5) * 0.052 * (1 - 0.35 * t)
        return np.stack([x * np.cos(a) + 0.035 * np.sin(t * 6), -0.50 * t - 0.03 * np.sin(u * 14) * (t > 0.95), x * np.sin(a) + 0.02 * np.sin(t * 8)], -1)
    add(bone, "ruban", strip, 3, 12, cloth(RED * 1.2), closed=False, share="toile_rouge", px=(128, 128), mesh="linge", inside=(0, -0.25, 1))
    add(bone, "bout", lambda u, v: strip(u, v * 0.7 + 0.3) * [0.8, 0.62, 0.8] + [0.02, 0, 0.012], 3, 8, cloth(RED * 1.2), closed=False, share="toile_rouge", px=(128, 128), mesh="linge", inside=(0, -0.25, 1))
    D.M.add(bone, "noeud", D.sphere((0, -0.01, 0), (0.024, 0.020, 0.018), 0.3, 2), 8, 6, wool_cloth(RED * 1.1, hem=0), mesh="linge")


def hung_doll(bone):
    """Poupée de brindilles : crochet au sommet de la tête (y = 0)."""
    twig = D.bark(lerp(C["folk_wood"], STRAW, 0.35), 0.25, 2.0, 6.0, 5)

    def stick(a, b, r, r2=None, bend=0.012):
        beam.n += 1
        a, b = np.asarray(a, float), np.asarray(b, float)
        add(bone, f"brindille_{beam.n}", tube([a, (a + b) / 2 + [bend, 0, bend], b], [r, r * 0.9, r2 or r * 0.7], caps=(0.04, 0.04)), 6, 0, lambda u, v, P: twig(u, v, P * 0 + 1), vs=rows(4, 0.04, 0.04), share="brindille", px=(32, 96), mesh="brindilles")
    for k in range(3):
        stick((-0.008 + 0.008 * k, -0.10, 0.004 * k), (0.006 * k, -0.42, 0), 0.0085)
        stick((-0.18, -0.165 - 0.006 * k, 0.004 * k), (0.18, -0.195 + 0.004 * k, 0), 0.0065)
    for s in (-1, 1):
        for k in range(2):
            stick((0.004 * k, -0.40, 0.006 * k), (s * (0.115 + 0.01 * k), -0.62, 0.02 * k), 0.0075)
        stick((s * 0.02, -0.055, 0), (s * 0.055, 0.04, 0.01), 0.0065, 0.002, s * 0.012)
        stick((s * 0.045, 0.0, 0.006), (s * 0.085, 0.045, 0.01), 0.004, 0.0015, 0.0)
    D.M.add(bone, "tete", D.sphere((0, -0.07, 0), (0.056, 0.066, 0.050), 0.22, 4, 1.0), 14, 10, lambda u, v, P: eye_on(burlap(SACK * 1.1, 3, 2, 0)(u, v, P), P[..., 0], P[..., 1] + 0.07, np.where(P[..., 2] < 0, 0.034, 0.0001)), density=3.0, mesh="tete")
    windings(bone, (0, 0, 0), 0.020, -0.145, -0.125, 2, 0.006)
    t = np.linspace(0, TAU * 4, 40)
    add(bone, "fil", tube(np.stack([np.cos(t) * 0.024, -0.23 - 0.075 * t / t[-1], np.sin(t) * 0.022], -1), [0.0055, 0.0055]), 5, 34, cloth(RED * 1.3), share="toile_rouge", px=(128, 128), mesh="linge")
    tufts(bone, [((s * 0.17, -0.18, 0), (s, -0.4, 0), 0.07, 0.4, 7) for s in (-1, 1)] + [((s * 0.11, -0.61, 0), (s * 0.4, -1, 0), 0.06, 0.4, 6) for s in (-1, 1)], w=0.004)


def cordlet(bone):
    """Corde d'un mètre pendue sous l'origine, étirée par le jeu."""
    rope(bone, [(0, 0, 0), (0.0, -0.5, 0), (0, -1, 0)], 0.006, 8)


def line_rope(bone):
    """Corde à linge d'un mètre le long de X, étirée par le jeu."""
    rope(bone, [(-0.5, 0, 0), (0, 0, 0), (0.5, 0, 0)], 0.011, 4)


# --- Autel, séchoir, pierres levées, barque ------------------------------------------------------------------------
CANDLES = [(-0.50, 0.17), (-0.17, 0.10), (0.16, 0.20), (0.49, 0.13)]


def altar(bone):
    for s in (-1, 1):
        rubble(bone, (s * 0.42, 0.17, 0.02), (0.26, 0.32, 0.29), 4 + s)
        rubble(bone, (s * 0.66, 0.05, -0.16), (0.15, 0.12, 0.13), 7 + s)
    g = D.stone(C["hamlet_stone"] * 0.82, 0.7, 6)
    D.M.add(bone, "dalle", D.bar(1.30, 0.66, 0.145, (0, 0.485, 0), None, 0.030, 0.022, 5.0, seed=4), 0, 0, g, us=D.CORNERS, vs=[0, 0.04, 0.08, 0.22, 0.36, 0.5, 0.64, 0.78, 0.92, 0.96, 1], density=1.3, mesh="pierre")
    eye_plate(bone, frame_of((0, 0.485, -0.334), FRONT), 0.34, 0.115, 0.115, lambda u, v, P: g(u, v, P + [0, 0.2, 0]), "oeil_autel", px=(192, 72))
    def blood(u, v, P):
        r = np.hypot((u - 0.5) * 1.0, v - 0.5) + 0.09 * noise(np.stack([u * 5, v * 5, u * 0], -1), 1.0, 5)
        return mix(g(u, v, np.stack([u - 0.5, u * 0 + 0.1, (v - 0.5) * 0.4], -1)), PAINT * 0.42, smooth(0.40, 0.30, r))
    add(bone, "tache", lambda u, v: np.stack([(u - 0.5) * 0.82 - 0.05, u * 0 + 0.5635, (v - 0.5) * 0.34 - 0.05], -1), 1, 1, blood, closed=False, share="tache_autel", px=(192, 96), mesh="oeil", inside=(0, 0, 0))
    for k in range(3):
        a = (-0.25, 0.12, 0.3)[k]
        fish(bone, (-0.36 + 0.34 * k, 0.60, -0.08 + 0.03 * (k % 2)), 0.36, (math.cos(a), 0, math.sin(a)), (0.1, 0.25, 1))
    turned(bone, np.array([(0, 0), (0.055, 0), (0.05, 0.018), (0.095, 0.045), (0.125, 0.10), (0.112, 0.10), (0.085, 0.055), (0, 0.04)]), (0.02, 0.558, 0.16), staves(C["folk_wood"] * 1.5, 7), "coupe_autel", 16, (96, 48))
    turned(bone, np.array([(0, 0.078), (0.103, 0.078)]), (0.02, 0.558, 0.16), lambda u, v, P: mul(PAINT * 0.45, 0.8 + 0.5 * smooth(0.6, 1.0, v)), "sang_coupe", 12, (32, 16))
    for x, h in CANDLES:
        candle(bone, (x, 0.555, 0.23), h, 0.030)
    bone_rod(bone, [(0.40, 0.575, -0.20), (0.50, 0.577, -0.17), (0.58, 0.575, -0.12)], [0.012, 0.008, 0.012], 6, 4)
    for k in range(3):
        rubble(bone, (-0.55 + 0.07 * k, 0.575 + 0.035 * (k == 1), -0.20 + 0.04 * (k % 2)), (0.035, 0.025, 0.030), k)


def ground_candle(bone, h):
    candle(bone, (0, 0, 0), h, 0.034)
    add(bone, "cire", D.sphere((0.01, 0.0, 0.0), (0.085, 0.014, 0.075), 0.35, 5), 10, 5, lambda u, v, P: mul(C["folk_wax"] * 0.75, 0.8 + 0.2 * v), share="cire", px=(32, 16), mesh="cierges")


def rack(bone):
    for s in (-1, 1):
        post(bone, (s * 1.1, -0.3, 0), (s * 1.09, 2.08, 0.01), 0.064, "gris", 0.050, nu=9, nv=5)
        post(bone, (s * 1.42, -0.1, 0.42), (s * 1.12, 1.55, 0.04), 0.036, "gris", 0.030)
        beam(bone, (s * 1.10, 1.32, 0), (s * 0.74, 1.92, 0), 0.05, 0.055, "gris")
        windings(bone, (s * 1.09, 0, 0.005), 0.062, 1.88, 2.00, 4, 0.012, 0.03)
    post(bone, (-1.36, 1.95, 0), (1.36, 1.985, 0), 0.047, "gris", 0.038, nv=6)
    cols, lines = 9, 7
    pt = lambda c, r: v3(-1.02 + 0.94 * c / cols, 1.925 - 0.15 * r - math.sin(c / cols * math.pi) * 0.24 * (r / lines) ** 1.2 - 0.05 * math.sin(c * 2.1) * (r / lines), -0.055 + 0.03 * r + 0.03 * math.sin(c * 1.4 + r))
    for r in range(1, lines + 1):
        rope(bone, [pt(c, r) for c in range(cols + 1) if not (r > 4 and c in (3, 4))], 0.0045, 9)
    for c in range(cols + 1):
        n = lines + 1 if c not in (3, 4) else 5
        rope(bone, [pt(c, r) for r in range(n)], 0.0045, 5)
    for c in (1, 5, 8):
        p = pt(c, lines)
        turned(bone, np.array([(0, -0.045), (0.032, -0.036), (0.046, 0), (0.032, 0.036), (0, 0.045)]), p - [0, 0.03, 0], staves(C["accent"] * 0.62, 4), "flotteur_vieux", 10, (48, 32))
    rubble(bone, (1.13, 0.02, -0.08), (0.17, 0.12, 0.15), 3)
    rubble(bone, (-1.12, 0.02, 0.10), (0.16, 0.11, 0.17), 6)


def standing_stone(bone, k):
    """Pierre levée : œil peint tourné vers -Z sur les variantes 0 et 2 ; haute de 1,5 m."""
    g = D.stone(dark(ROCK, 0.10), 0.95, 20 + k)
    lean = (0.05, -0.07, 0.02)[k]
    rx, rz = (0.30, 0.34, 0.26)[k], (0.19, 0.17, 0.21)[k]

    def paint(u, v, P):
        out = g(u, v, P * [1.4, 0.55, 1.4] + [0, -0.45, 0])
        if k != 1:
            out = mix(out, eye_on(out, P[..., 0] - lean * 0.72, P[..., 1] - 1.05, 0.19), smooth(-0.02, -0.07, P[..., 2]))
            ringed = smooth(0.016, 0.006, np.abs(np.hypot(P[..., 0] - lean * 0.7, (P[..., 1] - 0.55)) - 0.085)) + smooth(0.014, 0.006, np.abs(P[..., 0] - lean * 0.6)) * (np.abs(P[..., 1] - 0.55) < 0.17)
            out = mix(out, np.asarray(ROCK) * 0.35, 0.8 * np.clip(ringed, 0, 1) * smooth(-0.02, -0.07, P[..., 2]))
        return out
    f = tube([(0, -0.35, 0), (lean * 0.2, 0.25, 0), (lean * 0.6, 0.9, 0.01), (lean, 1.5, 0.03)], [rx * 1.05, rx * 1.1, rx * 0.96, rx * 0.62], [rz * 1.1, rz * 1.08, rz * 0.95, rz * 0.6],
             lambda u, v: 0.030 * noise(np.stack([np.cos(u * TAU) * 1.6, v * 5 + k * 9, np.sin(u * TAU) * 1.6], -1), 1.0, 3) + 0.018 * noise(np.stack([np.cos(u * TAU) * 4, v * 13, np.sin(u * TAU) * 4 + k], -1), 1.0, 5), (0, 0.14), power=3.4)
    D.M.add(bone, "pierre", f, 24, 0, paint, vs=rows(16, 0, 0.14), density=1.5, mesh="pierre")
    for j in range(3):
        a = 2.1 * j + k
        rubble(bone, (math.cos(a) * rx * 1.25, 0.02, math.sin(a) * rz * 1.7), (0.13, 0.09, 0.11), j + k)


def bark_boat(bone):
    """Petite barque d'écorce ; bougie de 0,09 m au milieu, posée à y = 0,005."""
    skin = D.bark(dark(WOOD, 0.05), 0.15, 2.4, 2.0, 9)

    def hull(u, v, inn=0.0):
        z = (v - 0.5) * 2
        w = 0.078 * np.sqrt(np.clip(1 - np.abs(z) ** 2.4, 0, 1)) - inn * 0.5
        a = (u - 0.5) * math.pi
        rise = 0.030 * z ** 2
        return np.stack([np.sin(a) * np.maximum(w, 0.001), 0.030 + rise - (0.062 - inn) * np.cos(a) * (1 - 0.35 * z ** 2) + inn * 0.1, z * (0.165 - inn)], -1)
    us = np.linspace(0, 1, 11)
    D.M.add(bone, "coque", hull, 0, 0, lambda u, v, P: skin(u, v, P * 6 + 1), closed=False, us=us, vs=np.linspace(0, 1, 15), inside=(0, 0.06, 0), density=2.4, mesh="coque")
    D.M.add(bone, "dedans", lambda u, v: hull(u, v, 0.007), 0, 0, lambda u, v, P: D.timber(light(WOOD, 0.18), 2, seed=3)(u, v, P * 5) * 0.85, closed=False, us=us, vs=np.linspace(0, 1, 15), inside=(0, 0.06, 0), density=2.0, mesh="coque")
    D.M.patches[-1]["flip"] = True
    for s in (-1, 1):
        rope(bone, [(-0.012, 0.055, s * 0.150), (0, 0.066, s * 0.156), (0.012, 0.055, s * 0.150)], 0.005, 4)
    candle(bone, (0, -0.012, 0), 0.10, 0.026)
    D.M.add(bone, "feuille", lambda u, v: np.stack([(u - 0.5) * 0.05 * np.sin(v * math.pi) + 0.02, 0.012 + 0.02 * v, 0.05 + 0.075 * v], -1), 4, 5, lambda u, v, P: mul(lerp(C["accent"], WOOD, 0.4), 0.7 + 0.4 * v), closed=False, inside=(0, -1, 0), mesh="coque")


def footprint(bone):
    """Empreinte de pied nu dans la vase, longue de 0,24 m, orteils vers -Z."""
    mud = C["hamlet_soil"] * 0.62
    wet = lambda u, v, P: mix(mul(mud, 0.8 + 0.35 * noise(np.stack([u * 9, v * 9, u * 0], -1), 1.0, 2)), C["murk_deep"] * 0.9, 0.5 * smooth(0.6, 1.0, v))
    for k, (x, z, a, b) in enumerate([(0.004, 0.075, 0.032, 0.040), (0.012, 0.02, 0.026, 0.055), (0.0, -0.045, 0.042, 0.042), (-0.032, -0.098, 0.014, 0.017), (-0.009, -0.108, 0.0105, 0.013), (0.010, -0.105, 0.0095, 0.012), (0.027, -0.096, 0.0085, 0.011), (0.041, -0.084, 0.0075, 0.010)]):
        add(bone, f"creux_{k}", D.sphere((x, 0, z), (a, 0.004, b), 0.12, k), 10, 4, wet, share="vase", px=(48, 32), mesh="empreinte")


# --- Linge -------------------------------------------------------------------------------------------------------
def sheet(bone, k):
    """Drap pendu par son bord haut (y = 0), le long de X, 1,2 × 1,45 m ; pinces de bois."""
    w, h = (1.25, 1.10, 1.32)[k], (1.45, 1.55, 1.28)[k]
    linen = lerp(C["folk_bone"], C["foam"], 0.45)

    def f(u, v):
        t = 1 - v
        sag = 0.045 * np.sin(np.pi * ((u * 3) % 1.0)) * (1 - 0.7 * t)
        fold = (0.035 + 0.06 * t) * np.sin(u * TAU * 2.5 + k * 2 + 0.8 * t) + 0.02 * np.sin(u * TAU * 6 + k) * t
        torn = np.where(v < 0.02, 0.05 * noise(np.stack([u * 9 + k, u * 0, u * 0], -1), 1.0, 5), 0)
        return np.stack([(u - 0.5) * w * (1 - 0.05 * t), -h * t - sag + torn, fold], -1)

    def paint(u, v, P):
        q = np.stack([u * 5, v * 5, u * 0 + k * 3], -1)
        out = mul(linen, 0.90 + 0.14 * np.sin(u * TAU * 2.5 + k * 2 + 1.2) + 0.14 * fbm(q, 1.0, 4, 2) + 0.03 * np.sin(u * 500) + 0.03 * np.sin(v * 500))
        out = mix(out, lerp(linen, WOOD, 0.55), 0.55 * smooth(0.12, 0.5, fbm(q, 0.7, 4, 11)))
        out = mix(out, C["murk_deep"] * 1.6, 0.55 * smooth(0.28, 0.0, v + 0.10 * fbm(q, 1.4, 4, 6)))
        out = mix(out, PAINT * 0.55, 0.75 * smooth(0.30, 0.42, fbm(q, 0.8, 4, 31 + k)) * (k == 1))
        return out * (1 - 0.30 * smooth(0.025, 0.018, np.abs(np.minimum(np.minimum(u, 1 - u), v) - 0.03)))[..., None]
    D.M.add(bone, "drap", f, 26, 14, paint, closed=False, inside=(0, -0.7, 1), density=0.55, mesh="drap")
    for j in range(4):
        x = (-0.5 + j / 3) * w * 0.97
        beam(bone, (x, -0.075, 0.012), (x, 0.045, 0.004), 0.016, 0.022, "clair", up=(1, 0, 0))


def tatters(bone, k):
    """Haillon pendu par son bord haut : chemise sans tête, torchon ou jupon."""
    col = [lerp(C["hamlet_plaster"], SACK, 0.35), lerp(C["hamlet_plaster"], SACK, 0.75), lerp(C["cloth_dark"], SACK, 0.6)][k] * 0.95
    w, h = (0.46, 0.38, 0.52)[k], (0.72, 0.62, 0.85)[k]

    def f(u, v):
        t = 1 - v
        x = (u - 0.5) * w * (1 + (0.25 * t if k == 2 else -0.05 * t))
        torn = np.where(v < 0.03, 0.12 * np.abs(noise(np.stack([u * 11 + k * 5, u * 0, u * 0], -1), 1.0, 5)), 0)
        return np.stack([x, -h * t - 0.02 * np.sin(np.pi * u) + torn, (0.02 + 0.045 * t) * np.sin(u * TAU * 2 + k)], -1)
    D.M.add(bone, "toile", f, 18, 9, burlap(col, 1.3, k * 3, 0.55), closed=False, inside=(0, -0.4, 1), density=0.9, mesh="linge")
    if k == 0:
        for s in (-1, 1):
            D.M.add(bone, f"manche_{s}", tube([(s * 0.20, -0.05, 0.0), (s * 0.31, -0.20, 0.03), (s * 0.35, -0.44, 0.02)], [0.075, 0.066, 0.075], [0.020, 0.024, 0.030], lambda u, v: 0.008 * np.sin(u * TAU * 3 + v * 7)), 12, 7, burlap(col, 1.3, 2, 0.2), mesh="linge")
    for x in (-0.42, 0.42):
        beam(bone, (x * w, -0.07, 0.012), (x * w, 0.04, 0.004), 0.015, 0.020, "clair", up=(1, 0, 0))


# --- La présence -------------------------------------------------------------------------------------------------
def pale_face(col, sockets, mouth, seed=0):
    """Peau blafarde : veines, creux sombres autour des yeux et de la bouche."""
    def f(u, v, P):
        out = mul(np.asarray(col) * 1.02, 0.92 + 0.18 * fbm(P + seed, 9, 4, 2))
        out = mix(out, np.asarray(col) * [0.62, 0.60, 0.70], 0.45 * smooth(0.95, 0.99, 1 - np.abs(noise(P + seed, 16, 6))))
        for c, r in sockets:
            d = np.linalg.norm((P - np.asarray(c)) / np.asarray(r), axis=-1)
            out = mix(out, np.asarray(col) * 0.42, 0.8 * smooth(1.9, 1.0, d))
            out = mix(out, ROBE * 0.5, smooth(1.12, 0.92, d))
        if mouth is not None:
            d = np.linalg.norm((P - np.asarray(mouth[0])) / np.asarray(mouth[1]), axis=-1)
            out = mix(out, ROBE * 0.5, smooth(1.25, 0.8, d))
        return out
    return f


def hand(bone, at, way, ln, side, col=FACE, r=0.011, mesh="mains"):
    """Main aux doigts trop longs, pendante vers `way`."""
    at, way, side = (np.asarray(q, float) for q in (at, way, side))
    way = way / np.linalg.norm(way)
    out = np.cross(way, side)
    skin = lambda u, v, P: mul(np.asarray(col) * 0.98, 0.78 + 0.22 * np.abs(np.sin(v * 9)) + 0.10 * np.sin(u * TAU)) * np.where((v > 0.90)[..., None], 0.55, 1.0)
    D.M.add(bone, f"paume_{at[0]:.2f}", tube([at - way * 0.05, at + way * 0.02, at + way * ln * 0.30], [r * 1.7, r * 2.6, r * 3.0], [r * 1.5, r * 1.4, r * 1.2], caps=(0.1, 0.25)), 12, 0, lambda u, v, P: mul(np.asarray(col) * 0.95, 0.85 + 0.2 * v), vs=rows(4, 0.1, 0.25), mesh=mesh, density=1.6)
    for k in range(4):
        a = at + way * ln * 0.24 + side * (k - 1.5) * r * 1.55
        L = ln * (0.72, 0.82, 0.78, 0.62)[k]
        beam.n += 1
        add(bone, f"doigt_{beam.n}", tube([a, a + way * L * 0.40 + side * (k - 1.5) * r * 0.5 + out * r * 0.9, a + way * L * 0.72 + side * (k - 1.5) * r * 0.6 + out * r * 0.4, a + way * L + side * (k - 1.5) * r * 0.4 - out * r * 0.8],
                                         [r * 0.95, r * 0.90, r * 0.72, r * 0.30], caps=(0.05, 0.08)), 7, 0, skin, vs=rows(6, 0.05, 0.08), share="doigt", px=(24, 96), mesh=mesh)
    a = at + side * r * -2.2 + way * ln * 0.05
    beam.n += 1
    add(bone, f"doigt_{beam.n}", tube([a, a + way * ln * 0.22 - side * r * 1.8 + out * r, a + way * ln * 0.48 - side * r * 1.6 + out * r], [r, r * 0.85, r * 0.3], caps=(0.05, 0.1)), 7, 0, skin, vs=rows(4, 0.05, 0.1), share="doigt", px=(24, 96), mesh=mesh)


def presence(bone):
    """Silhouette encapuchonnée, 2,25 m, masque pâle aux orbites noires."""
    robe = wool_cloth(light(ROBE, 0.03) * 1.25, 2, 7, 0.30)
    drape = lambda u, v: 0.040 * np.sin(u * TAU * 7 + 2.0 * np.sin(v * 3)) * (1 - v) ** 1.2 + 0.016 * np.sin(u * TAU * 11 + v * 6) * (1 - v)
    D.M.add(bone, "robe", tube([(0, -0.7, 0.06), (0, 0.0, 0.03), (0, 0.6, 0), (0, 1.15, 0), (0, 1.55, 0.02), (0, 1.76, 0.03), (0, 1.90, 0.02)], [0.46, 0.38, 0.28, 0.20, 0.225, 0.20, 0.09], [0.42, 0.33, 0.24, 0.17, 0.155, 0.14, 0.09], drape, (0, 0.06)), 40, 0, robe, vs=rows(24, 0, 0.06), density=0.9, mesh="robe")
    for k in range(11):
        a, b = TAU * k / 11, TAU * (k + 0.7) / 11
        rag(bone, (math.cos(a) * 0.40, 0.10, 0.03 + math.sin(a) * 0.35), (math.cos(b) * 0.40, 0.10, 0.03 + math.sin(b) * 0.35), D.RNG.uniform(0.25, 0.55), light(ROBE, 0.04), "noire", k, 3, 4)

    def hood(p):
        d = ell(p, (0, 2.02, 0.05), (0.185, 0.245, 0.215))
        d = smin(d, capsule(p, (0, 2.20, 0.10), (0.02, 2.24, 0.24), 0.10, 0.03), 0.10)
        d = smin(d, ell(p, (0, 1.80, 0.03), (0.21, 0.10, 0.16)), 0.09)
        d = smax(d, -ell(p, (0, 1.985, -0.20), (0.118, 0.172, 0.15)), 0.03)
        return d + 0.006 * np.sin(p[..., 1] * 40 + p[..., 0] * 12) * (p[..., 2] > 0)
    D.M.add(bone, "capuche", star(hood, (0, 2.0, 0.10), 0.35, 0.7), 40, 28, lambda u, v, P: robe(u, np.ones_like(v), P) * (1 - 0.75 * smooth(0.150, 0.085, np.linalg.norm((P - [0, 1.985, -0.13]) * [1, 0.72, 1], axis=-1)))[..., None], density=1.4, mesh="robe")

    def mask(p):
        a = p * [0, 1, 1] + np.stack([np.abs(p[..., 0]), p[..., 0] * 0, p[..., 0] * 0], -1)
        d = ell(p, (0, 1.985, -0.055), (0.092, 0.145, 0.088))
        d = smin(d, capsule(p, (0, 2.02, -0.135), (0, 1.955, -0.150), 0.010, 0.014), 0.025)
        d = smax(d, -ell(a, (0.040, 2.015, -0.150), (0.024, 0.036, 0.040)), 0.012)
        return smax(d, -ell(p, (0, 1.892, -0.128), (0.017, 0.030, 0.025)), 0.010)
    D.M.add(bone, "masque", star(mask, (0, 1.98, -0.06), 0.55, 0.5), 40, 30, pale_face(FACE * 1.05, [((s * 0.040, 2.015, -0.128), (0.024, 0.036, 0.05)) for s in (-1, 1)], ((0, 1.892, -0.128), (0.017, 0.032, 0.05))), density=3.2, mesh="masque")
    for s in (-1, 1):
        D.M.add(bone, f"manche_{s}", tube([(s * 0.155, 1.70, 0.02), (s * 0.265, 1.50, 0.03), (s * 0.295, 1.18, 0.0), (s * 0.305, 0.80, -0.05)], [0.085, 0.078, 0.072, 0.095], [0.075, 0.070, 0.062, 0.110], lambda u, v: 0.012 * np.sin(u * TAU * 4 + v * 11), (0.12, 0)), 18, 0, robe, vs=rows(11, 0.12, 0), mesh="robe")
        rag(bone, (s * 0.24, 0.84, -0.13), (s * 0.36, 0.84, 0.04), 0.30, light(ROBE, 0.04), "noire", s + 3, 3, 4)
        hand(bone, (s * 0.300, 0.80, -0.055), (s * -0.03, -1, -0.10), 0.42, (s * 0.35, 0, 0.94), FACE * 0.92, 0.0115)


# --- Lavandière --------------------------------------------------------------------------------------------------
def washer(bone):
    """À genoux au bord de l'eau, penchée ; le bras droit (0,2, 0,74, -0,12) est un modèle à part."""
    skirt = wool_cloth(light(ROBE, 0.06) * 1.3, 4, 9, 0.35)

    def sk(p):
        d = ell(p, (0, 0.10, 0.12), (0.46, 0.27, 0.52))
        d = smin(d, ell(p, (0, 0.40, 0.10), (0.23, 0.24, 0.22)), 0.16)
        d = smax(d, -0.03 - p[..., 1], 0.03)
        a = np.arctan2(p[..., 0], p[..., 2] - 0.1)
        return d + 0.022 * np.sin(a * 13) * smooth(0.42, 0.05, p[..., 1])
    D.M.add(bone, "jupe", star(sk, (0, 0.18, 0.1), 0, 1.1), 44, 18, skirt, density=0.9, mesh="jupe")
    B = rot("x", -0.42)
    o = v3(0, 0.44, 0.10)
    S = lambda x, y, z: o + B @ v3(x, y, z)
    shawl = lerp(lerp(C["cloth_dark"], ROCK, 0.45), ROBE, 0.45)
    D.M.add(bone, "buste", tube([S(0, -0.06, 0), S(0, 0.16, 0.01), S(0, 0.32, 0.02), S(0, 0.44, 0.0)], [0.175, 0.170, 0.190, 0.075], [0.145, 0.140, 0.130, 0.070], lambda u, v: 0.006 * np.sin(u * TAU * 5 + v * 6), (0.05, 0.06)), 24, 0, wool_cloth(shawl, 6, 4, 0), vs=rows(10, 0.05, 0.06), mesh="jupe")

    def sh(u, v):
        a = (u - 0.5) * 5.2 + math.pi / 2
        r = 0.205 + 0.11 * (1 - v) + 0.012 * np.sin(u * 40) * (1 - v)
        y = 0.40 - 0.26 * (1 - v) - 0.16 * (1 - v) * np.exp(-((u - 0.5) * 4) ** 2)
        P = np.stack([np.cos(a) * r, y, np.sin(a) * r * 0.80], -1)
        return o + P @ B.T
    D.M.add(bone, "chale", sh, 26, 7, lambda u, v, P: mix(wool_cloth(shawl * 1.15, 8, 6, 0)(u, v, P), BONE_COL * 0.6, 0.55 * smooth(0.10, 0.04, v) * (np.sin(u * 300) > 0)), closed=False, inside=(0, 0.6, 0.05), mesh="jupe")
    h = v3(0, 0.95, -0.22)
    face = lambda p: smin(ell(p, h, (0.088, 0.118, 0.098)), capsule(p, h + [0, 0.0, -0.092], h + [0, -0.030, -0.100], 0.010, 0.013), 0.02)
    D.M.add(bone, "visage", star(face, h, 0.4, 0.5), 28, 20, pale_face(FACE, [(h + [s * 0.034, 0.018, -0.088], (0.022, 0.016, 0.05)) for s in (-1, 1)], (h + [0, -0.062, -0.082], (0.020, 0.004, 0.04))), density=2.6, mesh="visage")
    linen = lerp(BONE_COL, C["foam"], 0.45) * 0.95

    def bonnet(p):
        q = p - h
        d = ell(q, (0, 0.035, 0.035), (0.132, 0.145, 0.135))
        d = smin(d, ell(q, (0, -0.085, 0.075), (0.115, 0.050, 0.080)), 0.04)
        d = smax(d, -ell(q, (0, -0.015, -0.13), (0.092, 0.122, 0.11)), 0.012)
        return d + 0.004 * np.sin(np.arctan2(q[..., 0], q[..., 1]) * 26) * smooth(0.02, -0.05, q[..., 2])
    D.M.add(bone, "coiffe", star(bonnet, h + [0, 0.03, 0.06], 0.3, 0.5), 36, 22, lambda u, v, P: burlap(linen * 0.8, 2, 3, 0)(u, np.ones_like(v), P), density=2.0, mesh="coiffe")
    D.M.add(bone, "bras", tube([S(-0.17, 0.35, 0), (-0.255, 0.62, -0.20), (-0.215, 0.36, -0.42), (-0.17, 0.17, -0.58)], [0.066, 0.058, 0.048, 0.034], None, lambda u, v: 0.005 * np.sin(v * 40 + u * 9), (0.10, 0.05)), 14, 0, wool_cloth(shawl, 9, 3, 0), vs=rows(9, 0.10, 0.05), mesh="jupe")
    hand(bone, (-0.17, 0.18, -0.58), (0.10, -0.45, -0.9), 0.15, (0.95, 0.1, 0.1), FACE, 0.0095)
    wet = D.sphere((-0.10, 0.075, -0.70), (0.34, 0.075, 0.24), 0.45, 8, 0.5)
    D.M.add(bone, "linge", lambda u, v: wet(u, v) + np.stack([u * 0, 0.022 * np.sin(u * TAU * 5 + v * 9) * np.sin(v * math.pi), u * 0], -1), 26, 12, lambda u, v, P: mix(burlap(linen, 1, 5, 0)(u, np.ones_like(v), P), C["murk_deep"], 0.35 * smooth(0.06, 0.0, P[..., 1])), density=0.8, mesh="linge")


def washer_arm(bone):
    """Bras droit et battoir, origine à l'épaule."""
    shawl = lerp(lerp(C["cloth_dark"], ROCK, 0.45), ROBE, 0.45)
    D.M.add(bone, "bras", tube([(0, 0.0, 0), (0.035, -0.16, -0.07), (0.01, -0.29, -0.24)], [0.066, 0.056, 0.042], None, lambda u, v: 0.005 * np.sin(v * 30 + u * 9), (0.15, 0.05)), 14, 0, wool_cloth(shawl, 9, 3, 0), vs=rows(8, 0.15, 0.05), mesh="jupe")
    hand(bone, (0.01, -0.29, -0.25), (0, -0.55, -0.85), 0.13, (0.9, 0.2, 0.2), FACE, 0.0105)
    B = rot("x", -0.75)
    P = lambda x, y, z: v3(0, -0.45, -0.52) + B @ v3(x, y, z)
    post(bone, P(0, 0, 0.27), P(0, 0, 0.12), 0.016, "clair", nu=8, nv=2)
    beam(bone, P(0, 0, 0.14), P(0, 0, -0.20), 0.13, 0.032, "clair", up=B @ v3(0, 1, 0))


# --- Marchand ----------------------------------------------------------------------------------------------------
COAT = lerp(lerp(ROBE, ROCK, 0.30), C["cloth_dark"], 0.18) * 0.95


def oilskin(seed=0):
    """Ciré usé : cassures, reflets, salissures."""
    def f(u, v, P):
        out = mul(COAT, 0.95 + 0.25 * fbm(P + seed, 6, 4, 3))
        out = mix(out, light(COAT * 1.6, 0.06), 0.42 * smooth(0.08, 0.5, fbm(P + seed, 11, 5, 27)))
        out = out * (1 - 0.35 * smooth(0.016, 0.0, np.abs(fbm(P * [1, 0.45, 1] + seed, 7, 3, 33))))[..., None]
        return mix(out, C["hamlet_soil"], 0.5 * smooth(0.35, 0.02, P[..., 1]) * smooth(-0.2, 0.4, fbm(P, 14, 4, 7)) * (seed == 1))
    return f


def merchant_legs(bone):
    flap = lambda u, v: 0.020 * np.sin(u * TAU * 5 + 2 * v) * (1 - v) ** 1.2 + 0.008 * np.sin(u * TAU * 9 + v * 9)
    D.M.add(bone, "cire_bas", tube([(0, 0.16, 0), (0, 0.45, 0), (0, 0.80, 0), (0, 1.12, 0)], [0.335, 0.290, 0.240, 0.215], [0.275, 0.235, 0.200, 0.185], flap, (0, 0.05)), 32, 0, oilskin(1), vs=rows(12, 0, 0.05), density=1.1, mesh="cire")
    for s in (-1, 1):
        D.M.add(bone, f"botte_{s}", star(lambda p, s=s: smax(smin(capsule(p, (s * 0.12, 0.34, 0.02), (s * 0.12, 0.08, 0.02), 0.078, 0.070), capsule(p, (s * 0.12, 0.055, -0.04), (s * 0.135, 0.045, -0.17), 0.066, 0.062), 0.06), 0.0 - p[..., 1], 0.012), (s * 0.12, 0.10, -0.03), 0, 0.5), 24, 16,
                lambda u, v, P: mix(mul(light(ROBE, 0.05) * 1.3, 0.9 + 0.3 * fbm(P, 20, 3, 4)), C["hamlet_soil"], 0.6 * smooth(0.12, 0.0, P[..., 1] + 0.05 * fbm(P, 22, 3, 3))), mesh="cire")
    beam(bone, (0.0, 0.30, -0.262), (0.0, 1.08, -0.196), 0.014, 0.020, "noir", up=(1, 0, 0))


def merchant_torso(bone):
    """Buste penché, col relevé ; bras articulés en (±0,24, 0,6, 0), tête en (0, 0,76, -0,02)."""
    hump = lambda u, v: 0.030 * np.exp(-((v - 0.72) / 0.18) ** 2) * np.clip(np.sin(u * TAU), 0, 1) + 0.006 * np.sin(u * TAU * 6 + v * 9)
    f = tube([(0, -0.02, 0), (0, 0.16, 0.0), (0, 0.36, 0.005), (0, 0.54, 0.01), (0, 0.66, 0.0), (0, 0.74, -0.005)], [0.210, 0.215, 0.230, 0.245, 0.170, 0.085], [0.180, 0.175, 0.175, 0.170, 0.125, 0.080], hump, (0, 0.05))
    D.M.add(bone, "cire", f, 34, 0, oilskin(2), vs=rows(16, 0, 0.05), density=1.4, mesh="cire")

    def collar(u, v):
        a = (u - 0.5) * 5.4 + math.pi / 2
        r = 0.112 + 0.045 * v + 0.010 * np.sin(a * 3)
        return np.stack([np.cos(a) * r, 0.655 + 0.150 * v + 0.022 * np.sin(a), np.sin(a) * r * 0.92 - 0.004], -1)
    D.M.add(bone, "col", collar, 22, 4, oilskin(3), closed=False, inside=(0, 0.7, 0), mesh="cire")
    D.M.add(bone, "col_dedans", lambda u, v: collar(u, v) * [0.95, 1, 0.95], 22, 4, lambda u, v, P: oilskin(3)(u, v, P) * 0.6, closed=False, inside=(0, 0.7, 0), mesh="cire")
    D.M.patches[-1]["flip"] = True
    D.M.add(bone, "echarpe", tube([(math.cos(a) * 0.112, 0.700 + 0.010 * math.sin(a * 2), math.sin(a) * 0.100) for a in np.linspace(0, TAU, 13)], [0.030, 0.030], [0.038, 0.038], lambda u, v: 0.005 * np.sin(v * 60 + u * 12)), 10, 26, wool_cloth(RED * 0.95, 3, 9, 0), mesh="echarpe")
    D.M.add(bone, "echarpe_bout", tube([(0.045, 0.69, -0.115), (0.075, 0.55, -0.180), (0.070, 0.38, -0.192)], [0.040, 0.046, 0.050], [0.014, 0.012, 0.010], lambda u, v: 0.004 * np.sin(v * 50)), 10, 9, wool_cloth(RED * 0.95, 4, 5, 0.3), mesh="echarpe")
    front = lambda y: -float(np.interp(y, [0.16, 0.36, 0.54], [0.178, 0.178, 0.173]))
    for k in range(3):
        y = 0.12 + 0.15 * k
        D.M.add(bone, f"bouton_{k}", D.sphere((-0.05, y, front(y) - 0.002), (0.018, 0.018, 0.010), 0.1, k, 1.0), 9, 6, lambda u, v, P: mul(BONE_COL * 0.72, 0.8 + 0.3 * v), mesh="boutons")
    beam(bone, (-0.02, 0.0, -0.186), (-0.02, 0.56, -0.176), 0.010, 0.018, "noir", up=(1, 0, 0))
    # Tablier de cuir taché, trousseau de crochets à la ceinture.
    apron = lerp(WOOD, ROBE, 0.45)
    D.M.add(bone, "tablier", lambda u, v: np.stack([(u - 0.5) * (0.34 - 0.10 * v), -0.02 + 0.42 * v, -0.205 + 0.15 * (u - 0.5) ** 2 * 2.4 + 0.006 * np.sin(u * 13) * (1 - v)], -1), 10, 9,
            lambda u, v, P: mix(D.timber(apron, 1, seed=2, cracks=0.3)(u, v, P * 0.6), PAINT * 0.5, 0.7 * smooth(0.10, 0.35, fbm(P, 7, 4, 6))), closed=False, inside=(0, 0.2, 0), density=1.3, mesh="tablier")
    windings(bone, (0, 0, 0), 0.222, 0.05, 0.075, 2, 0.010)
    for k in range(3):
        x = 0.12 + 0.03 * k
        iron_rod(bone, [(x, 0.06, -0.205), (x, -0.06 - 0.02 * k, -0.225), (x + 0.02, -0.085 - 0.02 * k, -0.225), (x + 0.03, -0.055 - 0.02 * k, -0.222)], 0.0035, nu=5, nv=6)


def merchant_head(bone):
    """Tête, origine au cou ; visage étroit, orbites creuses où luit un point, barbe en filasse, suroît."""
    c = v3(0, 0.15, 0)

    def sdf(p):
        a = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
        d = ell(p, c + [0, 0.025, 0.012], (0.098, 0.132, 0.115))
        d = smin(d, ell(p, c + [0, -0.085, -0.020], (0.062, 0.070, 0.075)), 0.05)
        d = smin(d, capsule(p, c + [0, 0.045, -0.100], c + [0, -0.018, -0.138], 0.013, 0.021), 0.022)                         # nez busqué
        d = smin(d, capsule(a, c + [0.018, 0.068, -0.098], c + [0.070, 0.060, -0.078], 0.014, 0.012), 0.018)                     # arcades
        d = smin(d, ell(a, c + [0.060, -0.005, -0.080], (0.024, 0.018, 0.022)), 0.022)                                            # pommettes
        d = smax(d, -ell(a, c + [0.042, 0.035, -0.118], (0.026, 0.020, 0.030)), 0.012)
        d = smax(d, -ell(a, c + [0.078, -0.055, -0.060], (0.022, 0.040, 0.040)), 0.025)                                            # joues creuses
        d = smin(d, ell(a, c + [0.104, 0.020, 0.012], (0.014, 0.036, 0.024)), 0.012)
        return smin(d, capsule(p, (0, 0.06, 0.0), (0, -0.05, 0.01), 0.055, 0.060), 0.03)

    def skin(u, v, P):
        base = pale_face(lerp(FACE, WOOD, 0.10) * 1.05, [(c + [s * 0.042, 0.035, -0.112], (0.024, 0.017, 0.035)) for s in (-1, 1)], (c + [0, -0.068, -0.092], (0.032, 0.0045, 0.03)), 3)(u, v, P)
        base = mix(base, lerp(FACE, PAINT, 0.45), 0.35 * smooth(0.045, 0.01, np.linalg.norm(P - (c + [0, -0.018, -0.150]), axis=-1)))
        lines = smooth(0.0028, 0.001, np.abs((P[..., 1] - c[1] - 0.085 + 0.4 * P[..., 0] ** 2) % 0.013 - 0.0065)) * (P[..., 1] > c[1] + 0.075) * (P[..., 2] < -0.05)
        base = base * (1 - 0.35 * lines)[..., None]
        for s in (-1, 1):
            r = np.linalg.norm(P - (c + [s * 0.041, 0.034, -0.094]), axis=-1)
            base = mix(base, C["owl_eye"] * 1.1, smooth(0.0105, 0.0065, r))
        return base
    D.M.add(bone, "visage", star(sdf, c, 0.55, 0.5), 52, 38, skin, density=3.6, mesh="visage")
    # Barbe et cheveux : mèches vrillées.
    grey = BONE_COL * 0.70
    R = D.RNG
    strand = lambda u, v, P: mul(grey, 0.62 + 0.45 * np.abs(np.sin(u * TAU * 1.5 + v * 9)) + 0.18 * v)
    n = 0
    for ring_, (count, y, r, ln) in enumerate(((13, -0.075, 0.066, 0.21), (11, -0.092, 0.052, 0.26), (8, -0.10, 0.034, 0.29))):
        for k in range(count):
            a = -math.pi / 2 + (k / (count - 1) - 0.5) * (2.9 - 0.4 * ring_)
            d = v3(math.cos(a), 0, math.sin(a))
            p = c + [0, y + 0.050 * abs(math.cos(a)) ** 1.5, -0.028] + d * r * [1.05, 1, 1.0]
            w = R.uniform(-0.02, 0.02)
            L = ln * R.uniform(0.75, 1.1) * (1 - 0.35 * abs(math.cos(a)))
            n += 1
            add(bone, f"meche_{n}", tube([p, p + d * 0.022 - [0, L * 0.35, 0], p + d * 0.012 + [w, -L * 0.72, 0], p + d * 0.004 + [w * 1.6, -L, -0.01]], [0.013, 0.015, 0.010, 0.002], [0.010, 0.011, 0.008, 0.002], caps=(0.08, 0.04), twist=2.0), 7, 0, strand, vs=rows(6, 0.08, 0.04), share="meche_barbe", px=(32, 128), mesh="barbe")
    for s in (-1, 1):
        for k in range(3):
            p = c + [s * (0.010 + 0.014 * k), -0.040 - 0.006 * k, -0.122 + 0.012 * k]
            n += 1
            add(bone, f"meche_{n}", tube([p, p + [s * 0.030, -0.012, 0.002], p + [s * 0.055, -0.052, 0.016]], [0.011, 0.010, 0.002], caps=(0.1, 0.05)), 7, 0, strand, vs=rows(4, 0.1, 0.05), share="meche_barbe", px=(32, 128), mesh="barbe")
        for k in range(6):
            a = 0.25 + 0.42 * k
            p = c + [s * 0.103 * math.cos(a - 0.3), 0.045, 0.02 + 0.105 * math.sin(a - 0.3)]
            n += 1
            add(bone, f"meche_{n}", tube([p, p + [s * 0.018, -0.07, 0.012], p + [s * 0.012, -0.17 + 0.02 * (k % 3), 0.02]], [0.015, 0.014, 0.002], caps=(0.1, 0.05)), 7, 0, strand, vs=rows(5, 0.1, 0.05), share="meche_barbe", px=(32, 128), mesh="barbe")
    # Suroît : calotte et large bord, relevé devant, long derrière.
    B = rot("x", -0.10)
    o = c + [0, 0.085, 0.012]
    sou = lerp(SACK, C["flower_yellow"], 0.14) * 0.62

    def hat(u, v):
        a = u * TAU
        back = 0.5 + 0.5 * np.sin(a)
        r = np.interp(v, [0, 0.10, 0.20, 0.55, 0.62, 0.75, 0.90, 1.0], [0.092, 0.150, 1.0, 1.02, 0.128, 0.120, 0.075, 0.0])
        rim = 0.185 + 0.085 * back ** 1.5 + 0.010 * np.sin(a * 5)
        k = np.interp(v, [0, 0.10, 0.20, 0.27, 0.55, 0.62], [0, 0.35, 1, 1, 0.12, 0])
        rr = np.where(v < 0.62, 0.118 + (rim - 0.118) * k, r)
        y = np.interp(v, [0, 0.20, 0.27, 0.55, 0.62, 0.75, 0.90, 1.0], [0.0, -0.016, -0.010, 0.010, 0.020, 0.085, 0.140, 0.155]) - 0.055 * back * k + 0.018 * (1 - back) * k + 0.006 * np.sin(a * 4 + 1) * k
        return o + np.stack([np.cos(a) * rr, y, np.sin(a) * rr], -1) @ B.T
    D.M.add(bone, "suroit", hat, 36, 0, lambda u, v, P: mix(oilskin(5)(u, v, P) * 0 + mul(sou, 0.88 + 0.28 * fbm(P, 9, 4, 3)), light(sou * 1.4, 0.05), 0.4 * smooth(0.1, 0.5, fbm(P, 15, 4, 8))) * (1 - 0.40 * smooth(0.08, 0.02, np.abs((u * 6) % 1.0 - 0.5)) * (v > 0.62) - 0.55 * (v < 0.15))[..., None],
            vs=[0, 0.05, 0.10, 0.15, 0.20, 0.235, 0.27, 0.34, 0.41, 0.48, 0.55, 0.62, 0.68, 0.75, 0.82, 0.90, 0.95, 1.0], density=1.6, mesh="suroit")
    iron_rod(bone, [o + v3(0.125, 0.045, -0.03), o + v3(0.155, 0.040, -0.04), o + v3(0.165, 0.018, -0.045), o + v3(0.148, 0.010, -0.04)], 0.003, nu=5, nv=7)          # mouche piquée au chapeau
    tufts(bone, [(o + v3(0.128, 0.05, -0.03), (1, 0.4, -0.3), 0.045, 0.3, 9)], RED * 1.3, "plume_rouge", 0.0035, "suroit")


def merchant_arm(bone, s):
    """Bras, origine à l'épaule, main vers le bas."""
    D.M.add(bone, "manche", tube([(-s * 0.035, 0.03, 0), (s * 0.018, -0.04, 0), (s * 0.034, -0.30, 0.012), (s * 0.030, -0.44, -0.012), (s * 0.030, -0.585, -0.045)], [0.062, 0.080, 0.066, 0.060, 0.068], None, lambda u, v: 0.006 * np.sin(v * 34 + 2 * np.sin(u * TAU)), (0.12, 0)), 18, 0, oilskin(6), vs=rows(13, 0.12, 0), density=1.2, mesh="cire")
    D.M.add(bone, "poignet", tube([(s * 0.030, -0.55, -0.038), (s * 0.030, -0.66, -0.055)], [0.028, 0.025]), 10, 3, lambda u, v, P: mul(FACE * 0.9, 0.55 + 0.45 * smooth(1.0, 0.3, v)), mesh="mains")
    hand(bone, (s * 0.030, -0.655, -0.055), (0, -1, -0.12), 0.235, (s * 0.25, 0, 0.97), lerp(FACE, WOOD, 0.08), 0.0115)


def build():
    items = [("effigie_corps", effigy), ("effigie_tete", effigy_head, False), ("effigie_tete_cornue", effigy_head, True), ("totem", totem), ("pendu_carillon", hung_chime), ("pendu_ruban", hung_ribbon), ("pendu_poupee", hung_doll),
             ("cordelette", cordlet), ("corde_linge", line_rope), ("autel", altar), ("cierge_0", ground_candle, 0.07), ("cierge_1", ground_candle, 0.13), ("sechoir", rack), ("pierre_levee_0", standing_stone, 0), ("pierre_levee_1", standing_stone, 1),
             ("pierre_levee_2", standing_stone, 2), ("barque_ecorce", bark_boat), ("empreinte", footprint), ("drap_0", sheet, 0), ("drap_1", sheet, 1), ("drap_2", sheet, 2), ("haillon_0", tatters, 0), ("haillon_1", tatters, 1), ("haillon_2", tatters, 2),
             ("presence", presence), ("lavandiere", washer), ("lavandiere_bras", washer_arm), ("marchand_bas", merchant_legs), ("marchand_buste", merchant_torso), ("marchand_tete", merchant_head), ("marchand_bras_g", merchant_arm, -1), ("marchand_bras_d", merchant_arm, 1)]
    lay(items, {}, 2.6)
