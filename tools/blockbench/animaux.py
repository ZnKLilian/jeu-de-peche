"""Animaux de la rive et du ciel, lisses et texturés (voir batiments.py). Tous regardent vers -Z.
Les ailes sont des modèles séparés, articulés à l'origine par scripts/world/pond_life.gd (« _g » : côté -X)."""
import math

import numpy as np

import decor as D
from batiments import BONE_COL, lay
from bbkit import TAU, capsule, ell, fbm, noise, rot, rows, smax, smin, smooth, star, tube, v3
from decor import C, ROCK, WOOD, dark, lerp, light, mix, mul

BLACK = C["crow_feather"]


def plumage(back, belly, split=0.0, scale=1.0, sheen=None, seed=0, soft=0.25):
    """Plumes en écailles couchées vers l'arrière ; ventre clair sous `split` (hauteur relative au centre)."""
    def f(u, v, P):
        a = P[..., 2] * 34 / scale
        row = np.floor(a)
        b = np.arctan2(P[..., 0], P[..., 1] - 0.0) * 5.5 + 0.5 * (row % 2)
        fx, fy = (b % 1.0) - 0.5, a % 1.0
        edge = smooth(0.30, 0.02, np.abs(fy - 0.15 - 1.8 * fx * fx))
        tone = 0.88 + 0.16 * noise(P * 60 / scale + seed, 1.0, 3) + 0.16 * fbm(P + seed, 14 / scale, 4, 5)
        k = smooth(split - soft * 0.1 * scale, split + soft * 0.1 * scale, P[..., 1] + 0.02 * noise(P, 30 / scale, 9))
        out = mix(mul(belly, tone), mul(back, tone), k)
        out = out * (1 - (0.30 if scale < 1.6 else 0.13) * edge)[..., None]
        out = mix(out, light(np.asarray(back) * 1.4, 0.10), 0.22 * smooth(0.55, 0.85, fy) * smooth(0.4, 0.1, np.abs(fx)))
        if sheen is not None:
            out = mix(out, np.asarray(sheen), 0.26 * smooth(0.0, 0.5, noise(P * [1, 1, 0.5], 9 / scale, 12)) * k)
        return out
    return f


def body(bone, name, sdf, c, paint, nu=30, nv=20, reach=0.8, density=2.2, mesh="corps"):
    D.M.add(bone, name, star(sdf, c, 0.0, reach), nu, nv, paint, density=density, mesh=mesh)


def eye(bone, p, r, col=(0.03, 0.03, 0.035), ring=None):
    """Œil bombé, reflet clair en haut."""
    for s in (-1, 1):
        q = np.asarray(p, float) * [s, 1, 1]
        D.M.add(bone, f"oeil_{s}", D.sphere(q, (r, r, r), 0, 1, 1.0), 10, 7,
                lambda u, v, P, q=q: mix(mix(mul(np.asarray(ring if ring is not None else col), np.ones_like(u)), np.asarray(col), smooth(1.05, 0.95, np.abs(P[..., 0] - q[0]) * 0 + np.linalg.norm((P - q)[..., 1:], axis=-1) / (r * 0.62)) if ring is not None else np.ones_like(u)),
                                         v3(0.95, 0.97, 1.0), smooth(0.45 * r, 0.25 * r, np.linalg.norm(P - (q + [s * r * 0.6, r * 0.62, -r * 0.35]), axis=-1))), density=6.0, mesh="yeux")


def beak(bone, a, b, r, col, flat=0.7, hook=0.0, name="bec", tip=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    m = (a + b) / 2 + [0, r * 0.35, 0]
    D.M.add(bone, name, tube([a, m, b - [0, hook, 0]], [r, r * 0.72, r * 0.10], [r * flat, r * 0.60 * flat, r * 0.10], caps=(0, 0.06)), 12, 0,
            lambda u, v, P: mix(mul(col, 0.85 + 0.25 * np.sin(u * TAU + 1.2) * 0.5 + 0.12 * noise(P, 90, 3)), np.asarray(col if tip is None else tip) * 0.6, np.maximum(0.7 * smooth(0.75, 1.0, v), 0.65 * smooth(0.05, 0.015, np.abs(np.abs(u - 0.5) - 0.25)))), vs=rows(7, 0, 0.06), density=4.0, mesh="bec")


def leg(bone, pts, r, col, toes=True, ln=0.05):
    beam_n = len(D.M.patches)
    scaly = lambda u, v, P: mul(col, 0.80 + 0.25 * np.abs(np.sin(v * 70)) + 0.1 * np.sin(u * TAU))
    D.M.add(bone, f"patte_{beam_n}", tube(pts, [r * 1.25, r, r * 1.05]), 8, 8, scaly, density=3.0, mesh="pattes")
    if toes:
        e = np.asarray(pts[-1], float)
        for k, a in enumerate((-0.5, 0.0, 0.5, math.pi)):
            d = v3(math.sin(a), 0, -math.cos(a)) * (ln if k < 3 else ln * 0.6)
            D.M.add(bone, f"doigt_{beam_n}_{k}", tube([e, e + d * 0.55 + [0, r * 0.6, 0], e + d - [0, r * 0.4, 0]], [r * 0.9, r * 0.75, r * 0.15], caps=(0, 0.1)), 6, 5, scaly, density=3.0, mesh="pattes")


def fan(bone, name, root, tip, width, n, col, droop=0.0, mesh="queue"):
    """Queue : plumes étagées en éventail."""
    root, tip = np.asarray(root, float), np.asarray(tip, float)
    for k in range(n):
        t = k / max(n - 1, 1) - 0.5
        e = tip + [t * width * 2, -abs(t) * droop, 0.02 * math.cos(k * 2.3) - abs(t) * 0.05]
        a = root + [t * width * 0.5, 0.004 * (k % 2), 0]
        w = width * 1.5 / n
        D.M.add(bone, f"{name}_{k}", lambda u, v, a=a, e=e, w=w: a * (1 - v)[..., None] + e * v[..., None] + np.stack([(u - 0.5) * w * (0.75 + 0.6 * v) * np.sqrt(np.clip(1 - np.clip((v - 0.8) / 0.2, 0, 1) ** 2, 0.0, 1)), 0.010 * np.sin(np.pi * v) - 0.02 * (u - 0.5) ** 2, 0 * u], -1), 4, 8,
                lambda u, v, P, k=k: mul(np.asarray(col) * (1 + 0.10 * (k % 2)), 0.80 + 0.20 * v) * (1 - 0.45 * smooth(0.10, 0.03, np.abs(u - 0.5)) - 0.18 * (np.sin(v * 120 + np.abs(u - 0.5) * 40) > 0.6))[..., None], closed=False, inside=(0, -9, 0), density=2.5, mesh=mesh)


def wing(bone, s, span, chord, col, tip, seed=0, prim=7, bend=0.10):
    """Aile déployée du côté s : bras emplumé, couvertures, rémiges digitées au bout. Une seule feuille, visible des deux côtés."""
    n = 40

    def f(u, v):
        x = v
        lead = -chord * (0.42 + 0.30 * np.sin(np.clip(x * 1.9, 0, math.pi) ) - 0.35 * np.clip(x - 0.55, 0, 1) ** 1.3 * 2.0)
        trail = chord * (0.52 + 0.06 * np.sin(x * 40) - 0.30 * np.clip(x - 0.45, 0, 1))
        # Rémiges primaires : doigts séparés vers le bout.
        cut = np.clip((x - 0.62) / 0.38, 0, 1)
        saw = np.abs(((u * prim) % 1.0) - 0.5) * 2
        z = lead * (1 - u) + trail * u
        reach = span * (x + cut * (0.10 * (1 - np.abs(u - 0.25) * 1.6) - 0.20 * saw ** 2 * (0.4 + u) - 0.16 * u))
        y = bend * span * (np.sin(np.clip(x, 0, 1) * math.pi * 0.75) * 0.55) - 0.10 * chord * (u - 0.35) ** 2 * 2 + 0.012 * span * cut * (1 - saw)
        return np.stack([s * reach, y, z], -1)

    def paint(u, v, P):
        base = mix(mul(col, np.ones_like(u)), np.asarray(tip), smooth(0.45, 0.85, 0.65 * v + 0.45 * u))
        saw = np.abs(((u * prim) % 1.0) - 0.5) * 2
        sec = np.abs(((v * 13 + 0.3 * u) % 1.0) - 0.5) * 2
        q = np.stack([u * 9, v * 14, u * 0 + seed], -1)
        out = base * (0.88 + 0.22 * fbm(q, 1.0, 4, 3))[..., None]
        far = smooth(0.50, 0.62, v)
        gap = np.where(far > 0.5, smooth(0.80, 0.98, saw), smooth(0.84, 0.98, sec) * smooth(0.40, 0.52, u))
        shaft = np.where(far > 0.5, smooth(0.10, 0.03, saw), smooth(0.12, 0.04, sec) * smooth(0.40, 0.52, u))
        cover = smooth(0.14, 0.04, np.abs(u - 0.40 - 0.03 * np.abs(np.sin(v * 40)))) * (v < 0.8) + 0.8 * smooth(0.10, 0.03, np.abs(u - 0.22 - 0.03 * np.abs(np.sin(v * 52)))) * (v < 0.7)
        out = out * (1 - 0.55 * gap - 0.30 * np.clip(cover, 0, 1))[..., None]
        return mix(out, light(np.asarray(col) * 1.3, 0.12), 0.30 * shaft + 0.25 * smooth(0.10, 0.0, u))
    D.M.add(bone, "aile", f, 0, 0, paint, closed=False, us=np.linspace(0, 1, prim * 4 + 1), vs=np.concatenate([np.linspace(0, 0.6, 9), np.linspace(0.66, 1, 7)]), inside=(0, -9, 0), density=1.6)
    D.M.add(bone, "bras", tube([(0, 0, -chord * 0.36), (s * span * 0.28, bend * span * 0.38, -chord * 0.66), (s * span * 0.60, bend * span * 0.50, -chord * 0.62)], [chord * 0.085, chord * 0.060, chord * 0.012], [chord * 0.10, chord * 0.075, chord * 0.02], caps=(0.1, 0.05)), 8, 0,
            plumage(col, col, scale=span * 0.9), vs=rows(8, 0.1, 0.05), density=1.4)


def duck(bone):
    """Canard noir au bec et à la plaque d'os ; origine à la ligne de flottaison."""
    coat = light(BLACK, 0.035)
    sheen = lerp(BLACK, C["water_deep"], 0.55)

    def sdf(p):
        d = ell(p, (0, 0.055, 0.02), (0.165, 0.125, 0.285))
        d = smin(d, ell(p, (0, 0.085, -0.14), (0.125, 0.115, 0.145)), 0.07)
        d = smin(d, capsule(p, (0, 0.10, 0.22), (0, 0.165, 0.37), 0.075, 0.020), 0.08)
        d = smin(d, ell(p, (0, 0.115, 0.05), (0.145, 0.085, 0.22)), 0.03)
        return d
    body(bone, "corps", sdf, (0, 0.07, 0.02), plumage(coat, coat * 0.8, 0.03, 1.4, sheen, 1), 34, 24)
    for s in (-1, 1):
        D.M.add(bone, f"aile_{s}", tube([(s * 0.112, 0.105, -0.13), (s * 0.150, 0.105, 0.02), (s * 0.108, 0.125, 0.18), (s * 0.050, 0.165, 0.315)], [0.046, 0.072, 0.056, 0.008], [0.020, 0.026, 0.022, 0.004], caps=(0.10, 0.05)), 12, 0, plumage(coat * 1.25, coat, 0.0, 1.3, sheen, 4), vs=rows(12, 0.10, 0.05), density=2.0)
    fan(bone, "queue", (0, 0.13, 0.27), (0, 0.175, 0.42), 0.06, 5, coat)
    D.M.add(bone, "cou", tube([(0, 0.10, -0.17), (0, 0.20, -0.235), (0, 0.29, -0.225), (0, 0.355, -0.245)], [0.085, 0.060, 0.047, 0.050], caps=(0.05, 0.1)), 18, 0, plumage(coat, coat, 0, 0.8, sheen, 7), vs=rows(11, 0.05, 0.1), density=2.2)
    head = lambda p: smin(ell(p, (0, 0.368, -0.258), (0.060, 0.062, 0.078)), ell(p, (0, 0.352, -0.310), (0.042, 0.040, 0.050)), 0.03)

    def skin(u, v, P):
        out = plumage(coat, coat, 0, 0.5, sheen, 8)(u, v, P)
        d = np.hypot(P[..., 0] * 1.15, (P[..., 1] - 0.400) * 0.8)
        return mix(out, BONE_COL * 1.05, smooth(0.030, 0.024, d) * smooth(-0.275, -0.295, P[..., 2]))
    body(bone, "tete", head, (0, 0.366, -0.27), skin, 26, 18, 0.3, 3.5)
    D.M.add(bone, "bec", tube([(0, 0.360, -0.330), (0, 0.352, -0.375), (0, 0.338, -0.418), (0, 0.334, -0.440)], [0.030, 0.027, 0.032, 0.020], [0.027, 0.015, 0.009, 0.006], caps=(0, 0.12)), 14, 0,
            lambda u, v, P: mix(mul(BONE_COL * 0.98, 0.85 + 0.2 * fbm(P, 60, 3, 3)), BONE_COL * 0.40, 0.8 * smooth(0.04, 0.012, np.abs(np.abs(u - 0.5) - 0.25))), vs=rows(8, 0, 0.12), density=4, mesh="bec")
    eye(bone, (0.0475, 0.380, -0.288), 0.0095, ring=PALE)


PALE = v3(0.62, 0.14, 0.09)


def crow(bone, flying=False):
    """Corbeau ; en vol : sans ailes repliées, pattes rentrées."""
    coat = light(BLACK, 0.02)
    sheen = lerp(BLACK, C["water_deep"], 0.60)

    def sdf(p):
        d = ell(p @ rot("x", 0.32), v3(0, 0.195, 0.0) @ rot("x", 0.32), (0.092, 0.100, 0.185))
        d = smin(d, ell(p, (0, 0.255, -0.105), (0.066, 0.075, 0.080)), 0.06)
        return d + 0.004 * np.sin(p[..., 1] * 110) * smooth(-0.05, -0.12, p[..., 2]) * smooth(0.2, 0.28, p[..., 1])
    body(bone, "corps", sdf, (0, 0.20, -0.02), plumage(coat, coat, 0, 1.0, sheen, 3), 30, 22, 0.5)
    body(bone, "tete", lambda p: smin(ell(p, (0, 0.332, -0.155), (0.055, 0.056, 0.070)), ell(p, (0, 0.285, -0.125), (0.055, 0.050, 0.055)), 0.04), (0, 0.325, -0.150), plumage(coat, coat, 0, 0.55, sheen, 9), 26, 18, 0.3, 3.0)
    beak(bone, (0, 0.330, -0.200), (0, 0.312, -0.330), 0.030, C["folk_robe"] * 1.8, 0.95, 0.010)
    eye(bone, (0.0425, 0.345, -0.186), 0.0080, ring=BONE_COL * 0.6)
    fan(bone, "queue", (0, 0.165, 0.13), (0, 0.085, 0.38), 0.065, 7, coat, 0.02)
    for s in (-1, 1):
        if flying:
            leg(bone, [(s * 0.030, 0.125, 0.06), (s * 0.028, 0.105, 0.13), (s * 0.026, 0.110, 0.19)], 0.0070, light(C["folk_robe"], 0.08), False)
            continue
        D.M.add(bone, f"repli_{s}", tube([(s * 0.062, 0.265, -0.09), (s * 0.095, 0.225, 0.03), (s * 0.062, 0.165, 0.18), (s * 0.022, 0.120, 0.30)], [0.040, 0.062, 0.046, 0.008], [0.016, 0.020, 0.018, 0.004], caps=(0.1, 0.05)), 12, 0, plumage(coat * 1.2, coat, 0, 1.0, sheen, 5 + s), vs=rows(10, 0.1, 0.05), density=2.0)
        leg(bone, [(s * 0.038, 0.135, 0.01), (s * 0.044, 0.065, 0.020), (s * 0.045, 0.006, -0.012)], 0.0075, light(C["folk_robe"], 0.08), ln=0.055)
    for k in range(7):                                                                              # barbe de plumes sous le bec
        a = (k - 3) * 0.35
        p = v3(math.sin(a) * 0.045, 0.268, -0.165 - 0.018 * math.cos(a))
        D.M.add(bone, f"barbe_{k}", tube([p, p + v3(math.sin(a) * 0.012, -0.035, -0.012), p + v3(math.sin(a) * 0.016, -0.072, 0.004)], [0.012, 0.009, 0.001], caps=(0.1, 0.05)), 6, 5, plumage(coat * 1.15, coat, 0, 0.5, sheen, k), density=2.5, mesh="barbe")


def frog(bone):
    skin_c, pale = dark(lerp(C["grass"], C["water_deep"], 0.15), 0.18), light(lerp(C["grass"], C["flower_yellow"], 0.55), 0.10)

    def paint(u, v, P):
        out = mix(mul(pale, 0.9 + 0.2 * fbm(P, 30, 3, 3)), mul(skin_c, 0.85 + 0.3 * fbm(P, 24, 4, 5)), np.where(np.abs(P[..., 0]) > 0.062, smooth(0.0, 0.02, P[..., 1]), smooth(0.035, 0.065, P[..., 1] + 0.01 * noise(P, 60, 2))))
        spots = smooth(0.25, 0.40, noise(P, 42, 11)) * smooth(0.06, 0.08, P[..., 1])
        out = mix(out, skin_c * 0.38, 0.8 * spots)
        wart = smooth(0.55, 0.75, noise(P, 170, 6)) * smooth(0.05, 0.07, P[..., 1])
        out = mix(out, light(skin_c * 1.4, 0.10), 0.5 * wart)
        return mix(out, pale * 1.05, 0.7 * smooth(0.006, 0.002, np.abs(np.abs(P[..., 0]) - 0.052 + 0.10 * (P[..., 2] + 0.02) ** 2 * 3)) * (P[..., 1] > 0.08) * (P[..., 2] > -0.06))

    def sdf(p):
        a = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
        d = ell(p @ rot("x", 0.36), v3(0, 0.070, 0.015) @ rot("x", 0.36), (0.078, 0.052, 0.112))
        d = smin(d, ell(p, (0, 0.092, -0.080), (0.070, 0.036, 0.058)), 0.03)
        d = smin(d, ell(a, (0.046, 0.126, -0.066), (0.024, 0.024, 0.024)), 0.010)
        return d
    body(bone, "corps", sdf, (0, 0.078, -0.01), paint, 34, 24, 0.3, 4.0)
    eye(bone, (0.055, 0.131, -0.072), 0.0150, ring=C["owl_eye"] * 0.9)
    for s in (-1, 1):
        for name, pts, r in (("cuisse", [(s * 0.055, 0.050, 0.06), (s * 0.110, 0.060, 0.030), (s * 0.118, 0.042, -0.015)], [0.034, 0.036, 0.020]), ("jambe", [(s * 0.118, 0.040, -0.015), (s * 0.110, 0.022, 0.045), (s * 0.085, 0.012, 0.098)], [0.021, 0.022, 0.012]),
                             ("bras", [(s * 0.058, 0.066, -0.055), (s * 0.088, 0.042, -0.062), (s * 0.084, 0.008, -0.096)], [0.021, 0.016, 0.010])):
            D.M.add(bone, f"{name}_{s}", tube(pts, r, caps=(0.15, 0.1)), 10, 0, paint, vs=rows(6, 0.15, 0.1), density=3.0, mesh="pattes")
        for base, n, ln, back in (((s * 0.085, 0.008, 0.098), 4, 0.075, 1), ((s * 0.084, 0.008, -0.096), 4, 0.036, -1)):
            for k in range(n):
                a = (k - 1.5) * 0.42 + s * 0.35
                e = v3(*base) + v3(math.sin(a), 0, -math.cos(a)) * ln
                D.M.add(bone, f"doigt_{s}_{back}_{k}", tube([base, (v3(*base) + e) / 2 + [0, 0.006, 0], e], [0.0065, 0.0050, 0.0065], [0.005, 0.003, 0.003], caps=(0, 0.15)), 6, 4, paint, density=3.0, mesh="pattes")


GREY = light(lerp(C["ambient"], ROCK, 0.5), 0.10)


def heron(bone, flying):
    white = C["foam"] * 0.96
    tilt = 0.0 if flying else 0.42
    B = rot("x", tilt)
    o = v3(0, 0.76, 0.04)
    paint = plumage(GREY, white * 0.95, 0.72, 2.0, None, 2, 0.8)

    def sdf(p):
        q = (p - o) @ B
        d = ell(q, (0, 0, 0), (0.115, 0.130, 0.275))
        d = smin(d, ell(q, (0, 0.02, -0.20), (0.075, 0.085, 0.12)), 0.08)
        return smin(d, capsule(q, (0, -0.02, 0.20), (0, -0.02, 0.42), 0.070, 0.022), 0.08)
    body(bone, "corps", sdf, o, paint, 32, 24, 0.7, 1.3)
    neck = [(0, 0.80, -0.16), (0, 0.72, -0.31), (0, 0.79, -0.39), (0, 0.87, -0.36), (0, 0.885, -0.47)] if flying else [(0, 0.88, -0.16), (0, 0.96, -0.30), (0, 1.09, -0.315), (0, 1.22, -0.235), (0, 1.34, -0.235), (0, 1.40, -0.30)]

    def neck_col(u, v, P):
        out = plumage(white, white, 0, 1.0, None, 3)(u, v, P)
        s = smooth(0.012, 0.005, np.abs(np.abs(P[..., 0]) - 0.012)) * (np.sin(P[..., 1] * 260) > -0.2) * smooth(0.0, 0.05, v)
        return mix(out, C["cloth_dark"] * 0.45, 0.8 * s * (np.cos((u - 0.0) * TAU) * 0 + 1) * (v < 0.85))
    D.M.add(bone, "cou", tube(neck, [0.075, 0.052, 0.040, 0.034, 0.033, 0.036][:len(neck)] if not flying else [0.075, 0.058, 0.050, 0.044, 0.036], caps=(0.06, 0.06)), 14, 0, neck_col, vs=rows(18, 0.06, 0.06), density=1.6)
    h = v3(*neck[-1]) + [0, 0.012, -0.030]
    dark_ = C["cloth_dark"] * 0.40

    def head_col(u, v, P):
        out = mul(white, 0.92 + 0.14 * fbm(P, 40, 3, 2))
        q = P - h
        return mix(out, dark_, smooth(0.010, 0.004, np.abs(q[..., 1] - 0.024 - 0.10 * (q[..., 2] + 0.02))) * smooth(-0.045, -0.025, q[..., 2]))
    body(bone, "tete", lambda p: smin(ell(p, h, (0.034, 0.036, 0.070)), ell(p, h + [0, -0.004, -0.055], (0.022, 0.022, 0.035)), 0.02), h, head_col, 22, 16, 0.3, 3.0)
    beak(bone, h + [0, -0.004, -0.070], h + [0, -0.030, -0.315], 0.021, lerp(C["flower_yellow"], C["accent"], 0.35) * 0.9, 0.9, 0.0, tip=WOOD * 0.8)
    eye(bone, h + [0.029, 0.010, -0.034], 0.0095, ring=C["flower_yellow"])
    for s in (-1, 1):                                                                                # aigrette
        D.M.add(bone, f"aigrette_{s}", tube([h + [s * 0.010, 0.030, 0.0], h + [s * 0.012, 0.018, 0.10], h + [s * 0.016, -0.045, 0.235]], [0.009, 0.007, 0.001], caps=(0.1, 0.05)), 6, 7, lambda u, v, P: mul(dark_, 0.8 + 0.4 * v), density=2.0, mesh="aigrette")
    lc = lerp(WOOD, ROCK, 0.35) * 0.95
    for s in (-1, 1):
        if flying:
            leg(bone, [(s * 0.045, 0.73, 0.30), (s * 0.040, 0.72, 0.62), (s * 0.036, 0.69, 0.92)], 0.012, lc, False)
            for k in range(3):
                e = v3(s * 0.036, 0.69, 0.92)
                D.M.add(bone, f"doigt_{s}_{k}", tube([e, e + [0.018 * (k - 1), -0.01, 0.12]], [0.007, 0.002]), 5, 3, lambda u, v, P: mul(lc, 0.8 + 0.2 * v), mesh="pattes")
        else:
            leg(bone, [(s * 0.055, 0.68, 0.10), (s * 0.058, 0.50, 0.115), (s * 0.060, 0.33, 0.120)], 0.0145, lc, False)
            leg(bone, [(s * 0.060, 0.335, 0.120), (s * 0.060, 0.05, 0.085), (s * 0.060, -0.25, 0.040)], 0.0115, lc, True, 0.11)
            D.M.add(bone, f"genou_{s}", D.sphere((s * 0.060, 0.333, 0.120), (0.018, 0.022, 0.018), 0.1, 2, 1.0), 8, 6, lambda u, v, P: mul(lc * 0.9, 0.8 + 0.3 * v), mesh="pattes")
            W = lambda x, y, z, s=s: o + B @ v3(s * x, y, z)
            D.M.add(bone, f"aile_{s}", tube([W(0.075, 0.055, -0.21), W(0.120, 0.045, -0.02), W(0.090, 0.015, 0.22), W(0.030, -0.03, 0.46)], [0.026, 0.034, 0.026, 0.005], [0.075, 0.120, 0.085, 0.012], caps=(0.1, 0.05)), 14, 0, plumage(GREY * 0.92, GREY * 0.8, 0, 2.2, None, 6), vs=rows(12, 0.1, 0.05), density=1.4)
            for k in range(3):                                                                       # longues plumes pendantes du poitrail et du dos
                D.M.add(bone, f"plume_{s}_{k}", tube([W(0.02 + 0.025 * k, -0.02, -0.25), W(0.03 + 0.025 * k, -0.12, -0.22), W(0.03 + 0.02 * k, -0.24 - 0.02 * k, -0.15)], [0.012, 0.010, 0.001], caps=(0.1, 0.05)), 6, 6, lambda u, v, P: mul(white * 0.95, 0.75 + 0.3 * v), mesh="aigrette")
    fan(bone, "queue", o + B @ v3(0, -0.01, 0.30), o + B @ v3(0, -0.04, 0.56), 0.06, 5, C["cloth_dark"] * 0.6)


OWL = C["owl_feather"]


def barred(seed=0, face=False):
    """Plumage de hulotte : flammèches sombres, taches crème."""
    def f(u, v, P):
        out = plumage(OWL, light(OWL, 0.22), 0.0 if face else -9, 0.9, None, seed)(u, v, P)
        streak = smooth(0.20, 0.45, noise(P * [70, 16, 70] + seed, 1.0, 5))
        out = mix(out, OWL * 0.38, 0.75 * streak)
        return mix(out, light(OWL, 0.55), 0.6 * smooth(0.40, 0.58, noise(P * [46, 30, 46] + seed, 1.0, 8)))
    return f


def owl_body(bone):
    def sdf(p):
        d = ell(p, (0, 0.175, 0.0), (0.098, 0.150, 0.092))
        d = smin(d, ell(p, (0, 0.265, 0.0), (0.082, 0.060, 0.080)), 0.05)
        return smin(d, capsule(p, (0, 0.09, 0.05), (0, 0.0, 0.10), 0.055, 0.030), 0.05)
    base = barred(3)
    def paint(u, v, P):
        front = smooth(0.0, -0.05, P[..., 2])
        pale = mix(mul(light(OWL, 0.38), 0.9 + 0.2 * fbm(P, 30, 3, 2)), OWL * 0.45, 0.85 * smooth(0.10, 0.35, noise(P * [60, 14, 60], 1.0, 21)))
        return mix(base(u, v, P), pale, 0.85 * front * smooth(0.10, 0.06, np.abs(P[..., 0])))
    body(bone, "corps", sdf, (0, 0.17, 0.0), paint, 32, 26, 0.5, 3.0)
    for s in (-1, 1):
        D.M.add(bone, f"aile_{s}", tube([(s * 0.082, 0.265, -0.01), (s * 0.106, 0.185, 0.012), (s * 0.084, 0.080, 0.050), (s * 0.040, 0.005, 0.090)], [0.024, 0.026, 0.020, 0.004], [0.046, 0.066, 0.045, 0.008], caps=(0.12, 0.05)), 14, 0, barred(6), vs=rows(10, 0.12, 0.05), density=2.4)
        for k in range(3):
            x = s * (0.022 + 0.020 * k)
            D.M.add(bone, f"serre_{s}_{k}", tube([(x, 0.030, -0.045), (x, 0.012, -0.078), (x, -0.016, -0.084)], [0.012, 0.009, 0.0015], caps=(0.1, 0.05)), 7, 5, lambda u, v, P: mix(mul(light(OWL, 0.30), 0.85 + 0.2 * np.sin(v * 40)), C["folk_robe"], smooth(0.62, 0.72, v)), density=3.0, mesh="pattes")
    fan(bone, "queue", (0, 0.07, 0.085), (0, -0.075, 0.125), 0.045, 5, OWL * 0.8)


def owl_head(bone):
    """Tête, origine au cou ; les yeux qui luisent (±0,040, 0,090, -0,106) restent gérés par le jeu."""
    def sdf(p):
        a = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
        d = ell(p, (0, 0.080, 0.0), (0.102, 0.088, 0.090))
        d = smin(d, capsule(a, (0.050, 0.135, -0.03), (0.078, 0.205, -0.015), 0.024, 0.006), 0.03)
        d = smin(d, ell(a, (0.042, 0.082, -0.070), (0.050, 0.055, 0.026)), 0.015)
        return smax(d, -ell(a, (0.040, 0.090, -0.108), (0.030, 0.030, 0.018)), 0.010)

    def paint(u, v, P):
        out = barred(8)(u, v, P)
        front = smooth(-0.045, -0.060, P[..., 2])
        r = np.hypot((np.abs(P[..., 0]) - 0.042), P[..., 1] - 0.086)
        a = np.arctan2(P[..., 1] - 0.086, np.abs(P[..., 0]) - 0.042)
        disk = mix(mul(light(OWL, 0.42), 0.86 + 0.14 * np.sin(r * 700) + 0.12 * np.sin(a * 26)), OWL * 0.35, smooth(0.040, 0.050, r))
        disk = mix(disk, C["folk_robe"] * 1.2, smooth(0.030, 0.022, r))
        return mix(out, disk, front * smooth(0.062, 0.054, r))
    body(bone, "tete", sdf, (0, 0.08, -0.01), paint, 44, 30, 0.4, 4.0)
    beak(bone, (0, 0.074, -0.096), (0, 0.040, -0.120), 0.0125, BONE_COL * 0.55, 1.1, 0.010)


def bat_body(bone):
    fur = light(C["bat_wing"], 0.06)
    f = lambda u, v, P: mul(fur, 0.75 + 0.5 * np.abs(noise(P * [1, 1, 0.4], 260, 3)) + 0.3 * fbm(P, 50, 3, 5))
    a = lambda p: np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    body(bone, "corps", lambda p: smin(ell(p, (0, 0, 0.005), (0.027, 0.025, 0.052)), ell(p, (0, 0.006, -0.054), (0.022, 0.021, 0.024)), 0.018), (0, 0.002, -0.015), f, 20, 16, 0.2, 5.0)
    for s in (-1, 1):
        D.M.add(bone, f"oreille_{s}", tube([(s * 0.012, 0.020, -0.052), (s * 0.019, 0.040, -0.052), (s * 0.021, 0.058, -0.046)], [0.010, 0.010, 0.001], [0.005, 0.004, 0.001]), 8, 5, lambda u, v, P: mul(C["bat_wing"] * 1.5, 0.8 + 0.4 * v), density=4.0, mesh="oreilles")
        D.M.add(bone, f"oeil_{s}", D.sphere((s * 0.010, 0.012, -0.075), (0.003, 0.003, 0.003), 0, 1, 1.0), 6, 4, lambda u, v, P: mul(C["owl_eye"] * 0.8, 1 + u * 0), density=4.0, mesh="oreilles")


def bat_wing(bone, s):
    """Membrane festonnée tendue entre quatre doigts."""
    tips = [v3(0.13, 0.012, -0.075), v3(0.262, 0.0, -0.028), v3(0.205, -0.006, 0.088), v3(0.105, -0.004, 0.072), v3(0.0, 0.0, 0.052)]
    wrist = v3(0.115, 0.016, -0.060)

    def f(u, v):
        k = np.clip(u * 3, 0, 2.9999)
        i = k.astype(int)
        t = k - i
        P = np.array(tips[1:])
        e = P[i] * (1 - t)[..., None] + P[i + 1] * t[..., None]
        dip = 0.24 * np.sin(np.pi * t)
        root = wrist * (1 - u)[..., None] + v3(0, 0, -0.035) * u[..., None]
        q = root * (1 - v)[..., None] + (e * (1 - dip)[..., None] + root * dip[..., None]) * v[..., None]
        q[..., 1] -= 0.012 * np.sin(np.pi * t) * v
        return q * [s, 1, 1]
    skin = C["bat_wing"] * 1.5
    D.M.add(bone, "membrane", f, 18, 5, lambda u, v, P: mix(mul(skin, 0.75 + 0.25 * v + 0.25 * np.abs(fbm(P, 60, 3, 4))), C["bat_wing"] * 0.7, 0.7 * smooth(0.04, 0.01, np.abs(((u * 3 + 0.5) % 1.0) - 0.5)) + 0.35 * smooth(0.9, 0.96, 1 - np.abs(noise(P, 55, 9)))), closed=False, inside=(0, -9, 0), density=3.0)
    for k, e in enumerate([v3(0, 0, -0.03)] + tips[1:4]):
        D.M.add(bone, f"doigt_{k}", tube([wrist * [s, 1, 1], (wrist + e) / 2 * [s, 1, 1] + [0, 0.006, 0], e * [s, 1, 1]], [0.0045, 0.0032, 0.0015]), 5, 4, lambda u, v, P: mul(C["bat_wing"] * 1.9, 0.8 + 0.3 * v), density=3.0)


def moth_wing(bone, s, k):
    """Aile de papillon, quatre coloris pâles : ocelles et nervures."""
    col = [C["foam"] * 0.9, lerp(C["flower_yellow"], C["folk_bone"], 0.5), lerp(C["accent"], C["folk_bone"], 0.45), lerp(C["flower_violet"], C["folk_bone"], 0.35)][k]
    for j, (c, a, rx, rz) in enumerate((((0.066, -0.050), -0.55, 0.074, 0.046), ((0.050, 0.038), 0.60, 0.056, 0.040))):
        ca, sa = math.cos(a), math.sin(a)

        def f(u, v, c=c, ca=ca, sa=sa, rx=rx, rz=rz, j=j):
            t = u * TAU
            r = v * (1 + 0.07 * np.sin(t * 5 + j))
            x, z = np.cos(t) * rx * r, np.sin(t) * rz * r * (1 + 0.35 * np.cos(t))
            return np.stack([s * np.maximum(c[0] + x * ca - z * sa, 0.0), 0.004 * j - 0.02 * v * 0 + 0.006 * v * v, c[1] + x * sa + z * ca], -1)

        def paint(u, v, P, j=j):
            out = mul(col, 0.80 + 0.20 * (1 - v) + 0.10 * fbm(P, 60, 3, k))
            out = mix(out, np.asarray(col) * 0.35, 0.75 * smooth(0.80, 0.93, v) + 0.35 * smooth(0.12, 0.04, np.abs((u * 9) % 1.0 - 0.5)) * v)
            r = np.hypot(np.cos(u * TAU) * v - 0.35, np.sin(u * TAU) * v)
            return mix(mix(out, C["folk_robe"], smooth(0.22, 0.17, r)), light(col, 0.5), smooth(0.10, 0.06, r))
        D.M.add(bone, f"aile_{j}", f, 18, 5, paint, density=4.0, inside=(0, -9, 0))


def butterfly_body(bone):
    f = lambda u, v, P: mul(lerp(C["text"], WOOD, 0.4), 0.7 + 0.45 * np.abs(np.sin(v * 40)))
    D.M.add(bone, "corps", tube([(0, 0, -0.050), (0, 0.003, -0.020), (0, 0, 0.065)], [0.007, 0.011, 0.003], caps=(0.1, 0.1)), 9, 9, f, density=4.0)
    for s in (-1, 1):
        D.M.add(bone, f"antenne_{s}", tube([(s * 0.003, 0.004, -0.050), (s * 0.016, 0.018, -0.076), (s * 0.024, 0.022, -0.094)], [0.0010, 0.0008, 0.0022]), 5, 5, f, density=4.0)


def dragonfly(bone, k):
    col = [C["water_shallow"], C["accent"] * 0.9, light(C["water_deep"], 0.18)][k]
    shine = lambda u, v, P: mix(mul(col, 0.70 + 0.45 * np.abs(np.sin(P[..., 2] * 150)) + 0.20 * np.sin(u * TAU)), C["text"] * 0.6, 0.7 * smooth(0.20, 0.08, np.abs((P[..., 2] * 34) % 1.0 - 0.5) * 0 + np.abs((v * 9) % 1.0 - 0.5)) * (P[..., 2] > 0.03))
    D.M.add(bone, "thorax", D.sphere((0, 0, -0.012), (0.018, 0.020, 0.036), 0.06, 1, 1.0), 12, 9, shine, density=4.0)
    D.M.add(bone, "abdomen", tube([(0, 0.0, 0.015), (0, -0.002, 0.09), (0, -0.012, 0.22)], [0.0095, 0.0070, 0.0085], caps=(0.05, 0.1)), 9, 12, shine, density=3.0)
    for s in (-1, 1):
        D.M.add(bone, f"oeil_{s}", D.sphere((s * 0.011, 0.005, -0.056), (0.013, 0.014, 0.013), 0, 1, 1.0), 9, 7, lambda u, v, P: mul(lerp(C["text"], col, 0.4), 0.7 + 0.6 * smooth(0.6, 0.9, v)), density=4.0)


def dragonfly_wing(bone, s):
    glass = lerp(C["foam"], C["sky"], 0.3)
    for j, z0 in enumerate((-0.024, 0.012)):
        def f(u, v, z0=z0, j=j):
            w = 0.017 * np.sin(np.pi * np.clip(v * 0.93 + 0.05, 0, 1)) ** 0.6 * (1 + 0.25 * j)
            return np.stack([s * 0.178 * v, 0.010 + 0.004 * np.sin(v * 9 + j) * 0 + 0.002 * j, z0 + (j - 0.5) * 0.050 * v + (u - 0.5) * 2 * w], -1)
        D.M.add(bone, f"aile_{j}", f, 4, 10, lambda u, v, P: mix(mix(mul(glass, 0.85 + 0.1 * v), C["text"], 0.45 * smooth(0.12, 0.04, np.abs((v * 14 + np.floor(u * 4) * 0.5) % 1.0 - 0.5)) + 0.35 * smooth(0.14, 0.05, np.abs((u * 4) % 1.0 - 0.5))), C["text"], smooth(0.05, 0.03, np.abs(v - 0.90)) * (u < 0.35)), closed=False, inside=(0, -9, 0), density=3.0)


def build():
    items = [("canard", duck), ("corbeau", crow), ("corbeau_vol", crow, True), ("corbeau_aile_g", wing, -1, 0.38, 0.21, light(BLACK, 0.03), BLACK, 3), ("corbeau_aile_d", wing, 1, 0.38, 0.21, light(BLACK, 0.03), BLACK, 3), ("grenouille", frog), ("heron", heron, False), ("heron_vol", heron, True),
             ("heron_aile_g", wing, -1, 0.95, 0.42, GREY, C["cloth_dark"] * 0.55, 5, 8, 0.12), ("heron_aile_d", wing, 1, 0.95, 0.42, GREY, C["cloth_dark"] * 0.55, 5, 8, 0.12), ("chouette", owl_body), ("chouette_tete", owl_head), ("chauve_souris", bat_body), ("chauve_souris_aile_g", bat_wing, -1), ("chauve_souris_aile_d", bat_wing, 1), ("papillon", butterfly_body)]
    items += [(f"papillon_aile_{k}_{n}", moth_wing, s, k) for k in range(4) for n, s in (("g", -1), ("d", 1))]
    items += [(f"libellule_{k}", dragonfly, k) for k in range(3)] + [("libellule_aile_g", dragonfly_wing, -1), ("libellule_aile_d", dragonfly_wing, 1)]
    lay(items, {}, 2.6)
