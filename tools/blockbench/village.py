"""Étal, cabane, lieux du village et objets de la rive (voir batiments.py). Avant = -Z."""
import math

import numpy as np

import decor as D
from batiments import (BACK, BONE_COL, FRONT, LEFT, RIGHT, axe, barrel, bell, bone_rod, box_walls, bucket, cloth, footing, gables, lay, rope, rubble, skull, split_log)
from bbkit import TAU, noise, fbm, rot, rows, smooth, tube, v3
from charpente import (METALS, PAINTS, TINTS, add, ashlar, beam, dark_panel, door, frame_of, gable_roof, iron_bar, iron_rod, lantern, post, ring, slope, stack, staves, turned, wall, window)
from decor import C, ROCK, WOOD, dark, lerp, light, mix, mul

FISH = C["folk_dead_fish"]


def fins(bone, quads, col, key):
    V, F, T = [], [], []
    for q in quads:
        b = len(V)
        V += [np.asarray(p, float) for p in q]
        F.append([b, b + 1, b + 2, b + 3])
        T.append([(0, 0), (0, 1), (1, 1), (1, 0)])
    D.M.add_raw(bone, "nageoires", V, F, T, lambda u, v, P: mul(col, 0.62 + 0.45 * np.abs(np.sin(v * 38 + u * 2)) + 0.2 * u), "nageoire_" + key, (32, 32), mesh="poisson")


def scales(col):
    def f(u, v, P):
        """v = 0 à la queue, 1 au museau ; u = 0,25 sur le dos."""
        back = 0.5 + 0.5 * np.sin(u * TAU)
        k = np.abs(np.sin((v * 26 + 0.5 * (np.floor(u * 22) % 2)) * math.pi)) * np.abs(np.sin(u * 22 * math.pi))
        out = mul(col, 0.70 + 0.45 * k + 0.25 * (1 - back))
        out = mix(out, light(col, 0.35), 0.6 * smooth(0.35, 0.05, back))
        out = mix(out, np.asarray(col) * 0.45, 0.65 * smooth(0.65, 1.0, back))
        gill = smooth(0.015, 0.006, np.abs(v - 0.76 + 0.05 * np.cos(u * TAU * 2)))
        out = out * (1 - 0.55 * gill)[..., None]
        for c in (0.02, 0.48):
            r = np.hypot((u - c - 0.0) * 2.2, (v - 0.88))
            out = mix(mix(out, light(BONE_COL, 0.2), smooth(0.050, 0.042, r)), v3(0.05, 0.05, 0.06), smooth(0.026, 0.020, r))
        return out
    return f


def fish(bone, c, ln, way=(1, 0, 0), up=(0, 1, 0), col=None, key="mort", flat=0.55):
    """Poisson de longueur `ln`, museau vers `way`."""
    col = FISH if col is None else col
    c, x, y = np.asarray(c, float), np.asarray(way, float), np.asarray(up, float)
    x = x / np.linalg.norm(x)
    y = y - x * (x @ y)
    y /= np.linalg.norm(y)
    z = np.cross(x, y)
    prof = np.array([(-0.34, 0.030), (-0.20, 0.075), (0.02, 0.150), (0.22, 0.150), (0.40, 0.090), (0.50, 0.012)])

    def f(u, v):
        a = u * TAU
        q = np.interp(v, np.linspace(0, 1, 6), prof[:, 0]) * ln
        r = D.spline(prof[:, 1], v)[..., 0] * ln
        return c + x * q[..., None] + y * (np.sin(a) * r)[..., None] + z * (np.cos(a) * r * flat)[..., None]
    beam.n += 1
    add(bone, f"corps_{beam.n}", f, 12, 9, scales(col), share="ecailles_" + key, px=(160, 128), mesh="poisson")
    P = lambda a, b, d=0.0: c + (x * a + y * b + z * d) * ln
    fins(bone, [[P(-0.32, 0.03), P(-0.32, -0.03), P(-0.50, -0.02), P(-0.52, 0.17)], [P(-0.32, 0.03), P(-0.32, -0.03), P(-0.52, -0.17), P(-0.50, 0.02)],
                [P(0.18, 0.13), P(-0.12, 0.10), P(-0.16, 0.19), P(0.08, 0.23)], [P(0.05, -0.13), P(-0.10, -0.11), P(-0.16, -0.18), P(-0.02, -0.18)]], np.asarray(col) * 0.75, key)


def painted_fish(bone, P, s, col, key):
    """Poisson découpé dans le bois et peint, posé sur une façade P(x, y, z)."""
    way, up = P(-1, 0) - P(0, 0), P(0, 1) - P(0, 0)
    fish(bone, P(-0.08 * s, 0, 0.012), 0.95 * s, way, up, col, key, 0.14)


# --- Étal --------------------------------------------------------------------------------------------------------
def stall(bone):
    U = D.RNG.uniform
    for k in range(7):
        a = U(-0.02, 0.02)
        z = -0.55 + 0.4 * k
        beam(bone, (-1.7, 0.02, z - 1.7 * a), (1.7, 0.02, z + 1.7 * a), 0.375, 0.12, "charpente")
    for k in range(11):
        x, h = -1.55 + 0.31 * k, 2.4 - 0.12 * (k % 3)
        beam(bone, (x, 0.02, 2.0), (x + U(-0.015, 0.015), 1.2 + h / 2, 2.0), 0.055, 0.295, "charpente" if k % 2 else "fonce", up=(1, 0, 0))
    for y in (0.55, 1.35, 2.05):
        beam(bone, (-1.58, y, 1.95), (1.58, y, 1.95), 0.06, 0.11, "charpente")
    for sx in (-1, 1):
        for k in range(6):
            if (sx > 0 and k == 2) or (sx < 0 and k == 4):
                continue
            z, h = 0.35 + 0.29 * k, 2.1 - 0.15 * (k % 3)
            beam(bone, (sx * 1.62, 0.02, z), (sx * 1.62 + U(-0.03, 0.03), 1.08 + h / 2, z), 0.27, 0.055, "charpente" if k % 2 else "fonce", up=(1, 0, 0))
        for y in (0.6, 1.7):
            beam(bone, (sx * 1.57, y, 0.2), (sx * 1.57, y, 1.95), 0.06, 0.10, "charpente")
        post(bone, (sx * 1.6, -0.2, -0.75), (sx * 1.55 + 0.04, 2.5, -0.78), 0.085, "charpente", 0.072)
        post(bone, (sx * 1.6, -0.2, 2.05), (sx * 1.6, 2.25, 2.05), 0.085, "charpente", 0.072)
        beam(bone, (sx * 1.6, 2.42, -0.95), (sx * 1.6, 2.18, 2.15), 0.10, 0.12, "charpente")
        beam(bone, (sx * 1.57, 1.90, -0.77), (sx * 1.05, 2.36, -0.79), 0.07, 0.08, "charpente")
    beam(bone, (-1.8, 2.43, -0.8), (1.8, 2.39, -0.8), 0.13, 0.15, "charpente")
    # Toit de bardeaux affaissé, en appentis.
    slope(bone, (-1.95, 2.26, 2.35), (1.95, 2.24, 2.35), (1.95, 2.58, -1.12), (-1.95, 2.62, -1.12), "bardeau", 0.10, 14, rows_=7, inside=(0, 0, 0))
    beam(bone, (-1.98, 2.60, -1.13), (1.98, 2.56, -1.13), 0.05, 0.14, "charpente")
    # Filet et flotteurs.
    prev = None
    for k in range(9):
        x, d = -1.7 + 0.42 * k, 0.28 + 0.42 * abs(math.sin(k * 2.3))
        rope(bone, [(x, 2.56, -1.17), (x + 0.02, 2.56 - d * 0.5, -1.19), (x + 0.01, 2.56 - d, -1.17)], 0.007, 4)
        if prev:
            for q in (0.35, 0.8):
                a, b = v3(prev[0], 2.56 - prev[1] * q, -1.18), v3(x, 2.56 - d * q, -1.18)
                rope(bone, [a, (a + b) / 2 - [0, 0.05, 0], b], 0.006, 4)
        prev = (x, d)
        if k in (1, 4, 7):
            turned(bone, np.array([(0, -0.05), (0.035, -0.04), (0.052, 0), (0.035, 0.04), (0, 0.05)]), (x + 0.01, 2.56 - d - 0.03, -1.17), staves(C["accent"] * 0.75, 4), "flotteur", 10, (48, 32))
    # Comptoir : plateau épais sur deux tonneaux.
    for sx in (-1, 1):
        base = len(D.M.patches)
        barrel(bone, 0.90, 0.27, 0.33)
        for p in D.M.patches[base:]:
            p["P"] = p["P"] + v3(sx * 0.9, 0.06, 0.02)
    for k in range(3):
        beam(bone, (-1.46, 0.985, -0.27 + 0.27 * k), (1.46, 0.985, -0.27 + 0.27 * k), 0.262, 0.11, "bois", warp=0.008)
    beam(bone, (-1.48, 0.93, -0.41), (1.48, 0.93, -0.41), 0.05, 0.17, "charpente")
    for k in range(8):
        x = -1.05 + 0.30 * k
        beam(bone, (x, 0.16, -0.33), (x, 0.92, -0.33), 0.045, 0.29, "bois" if k % 2 else "fonce", up=(1, 0, 0))
    # Billot, poissons, hachoir.
    def block(u, v, P):
        r = v
        out = mul(light(WOOD, 0.28), 0.84 + 0.18 * np.sin(r * 34 + np.sin(u * TAU * 3)))
        return mix(out, C["folk_paint"] * 0.75, 0.75 * smooth(0.50, 0.30, np.hypot(r * np.cos(u * TAU) - 0.1, r * np.sin(u * TAU)) + 0.12 * noise(np.stack([u * 9, v * 5, u * 0], -1), 1.0, 3)))
    turned(bone, np.array([(0.245, 0), (0.255, 0.08), (0.245, 0.165)]), (-0.55, 1.04, -0.05), D.bark(dark(WOOD, 0.10), 0, 2, 2), "billot", 16, (128, 32))
    turned(bone, np.array([(0, 0.168), (0.246, 0.165)]), (-0.55, 1.04, -0.05), block, "billot_dessus", 16, (96, 48))
    fish(bone, (0.10, 1.105, 0.05), 0.75, (-0.98, 0, 0.2), (0, 0.15, 1))
    iron_bar(bone, (-0.50, 1.19, -0.16), (-0.50, 1.22, 0.07), 0.016, 0.16, up=(0.25, 1, 0), metal="zinc")
    post(bone, (-0.49, 1.27, 0.06), (-0.45, 1.33, 0.23), 0.017, "fonce", nu=6)
    # Seau de têtes, caisse de poissons.
    turned(bone, np.array([(0, 0), (0.18, 0), (0.22, 0.38), (0.235, 0.39), (0.20, 0.39), (0.17, 0.04)]), (1.85, 0, -0.55), METALS["zinc"], "zinc_tour", 16, (128, 64))
    for k in range(4):
        fish(bone, (1.85 + 0.08 * math.cos(k * 1.7), 0.32 + 0.02 * k, -0.55 + 0.08 * math.sin(k * 1.7)), 0.30, (math.cos(k * 1.7) * 0.5, 1.0, math.sin(k * 1.7) * 0.5), (1, 0, 0.2))
    crate(bone, (-1.9, 0, -0.5), 0.25, 0.75, 0.36, 0.5)
    for k in range(5):
        fish(bone, v3(-1.9, 0.37, -0.5) + rot("y", 0.25) @ v3(-0.25 + 0.125 * k, 0.012 * (k % 2), 0), 0.36, rot("y", 0.25 + U(-0.2, 0.2)) @ v3(0.1, 0.05, 1), (1, 0.6, 0))
    # Étagère et bocaux.
    beam(bone, (-0.22, 1.55, 1.83), (1.42, 1.55, 1.83), 0.28, 0.05, "charpente")
    for x in (-0.1, 0.6, 1.3):
        beam(bone, (x, 1.30, 1.93), (x, 1.53, 1.72), 0.05, 0.05, "charpente")
    murk = lerp(C["water_deep"], C["grass"], 0.35) * 0.85
    for k in range(4):
        c = (0.05 + 0.36 * k, 1.578, 1.83)
        turned(bone, np.array([(0, 0), (0.095, 0), (0.108, 0.02), (0.108, 0.20), (0.072, 0.235), (0.072, 0.262)]), c, lambda u, v, P: mix(mul(murk, 0.70 + 0.55 * v), v3(0.75, 0.85, 0.80), 0.55 * smooth(0.05, 0.02, np.abs(u - 0.62)) * (v > 0.2)),
               "bocal", 14, (96, 64), mesh="bocaux")
        turned(bone, np.array([(0.072, 0.255), (0.085, 0.258), (0.088, 0.285), (0.05, 0.30), (0, 0.30)]), c, cloth(C["folk_sack"] * 1.4), "bouchon", 12, (48, 32), mesh="bocaux")
        t = np.linspace(0, 1, 7)
        add(bone, f"anguille_{k}", tube(np.stack([c[0] - 0.05 + 0.10 * t, c[1] + 0.03 + 0.17 * t, c[2] - 0.106 + 0.004 * np.sin(t * 9) - 0.004 * (1 - np.abs(2 * t - 1))], -1) + np.stack([0.03 * np.sin(t * 8 + k), t * 0, t * 0], -1), [0.008, 0.015, 0.006]), 6, 7,
            lambda u, v, P: mul(C["folk_face"] * 0.95, 0.8 + 0.3 * v), share="pale", px=(24, 24), mesh="bocaux")
    # Ardoise des prix.
    B = rot("y", -0.35) @ rot("x", 0.22)
    o = v3(-1.75, 0.38, -1.2)
    Q = lambda x, y, z=0.0: o + B @ v3(x, y, -z)
    for s in (-1, 1):
        beam(bone, Q(s * 0.26, -0.40), Q(s * 0.26, 0.40), 0.05, 0.06, "charpente", up=B @ v3(1, 0, 0))
        beam(bone, Q(-0.29, s * 0.36), Q(0.29, s * 0.36), 0.05, 0.07, "charpente", up=B @ v3(0, 1, 0))
        post(bone, Q(s * 0.24, 0.34, -0.02), o + B @ v3(s * 0.24, 0, 0) + [0.10, -0.40, 0.42], 0.018, "charpente", nu=5)

    def chalk(u, v, P):
        out = mul(C["ui_paper"] * 1.3, 0.85 + 0.35 * np.abs(fbm(np.stack([u * 4, v * 4, u * 0], -1), 1.0, 4, 3)))
        lines = 0.0
        for k in range(4):
            y = 0.80 - 0.18 * k
            lines = np.maximum(lines, smooth(0.020, 0.010, np.abs(v - y - 0.012 * np.sin(u * 60 + k * 9))) * (u > 0.14) * (u < 0.62 - 0.05 * k))
            lines = np.maximum(lines, smooth(0.030, 0.018, np.abs(np.hypot((u - 0.80) * 0.8, v - y) - 0.030)))
        return mix(out, BONE_COL, 0.85 * lines)
    add(bone, "ardoise", lambda u, v: o + np.stack([(0.5 - u) * 0.48, (v - 0.5) * 0.68, u * 0 - 0.012], -1) @ B.T, 1, 1, chalk, closed=False, share="ardoise_prix", px=(128, 176), mesh="ardoise", inside=o + B @ v3(0, 0, 1))


def crate(bone, at, yaw, w, h, d, lid=False):
    """Caisse à claire-voie, posée au sol en `at`."""
    B, o = rot("y", yaw), np.asarray(at, float)
    P = lambda x, y, z: o + B @ v3(x, y, z)
    n = 3 if h > 0.3 else 2
    for s in (-1, 1):
        for k in range(n):
            y = h * (k + 0.5) / n
            beam(bone, P(-w / 2, y, s * d / 2), P(w / 2, y, s * d / 2), 0.03, h / n * 0.86, "clair")
            beam(bone, P(s * (w / 2 - 0.02), y, -d / 2 + 0.02), P(s * (w / 2 - 0.02), y, d / 2 - 0.02), 0.03, h / n * 0.86, "clair")
        for e in (-1, 1):
            beam(bone, P(e * (w / 2 - 0.05), 0, s * (d / 2 + 0.022)), P(e * (w / 2 - 0.05), h, s * (d / 2 + 0.022)), 0.03, 0.07, "bois", up=B @ v3(1, 0, 0))
    for k in range(4):
        z = -d / 2 + d * (k + 0.5) / 4
        beam(bone, P(-w / 2 + 0.03, h - 0.02 if lid else 0.03, z), P(w / 2 - 0.03, h - 0.02 if lid else 0.03, z), d / 4 * 0.94, 0.03, "clair")


def stall_sign(bone):
    """Enseigne suspendue, origine au pivot : planche de 2,0 × 0,48 centrée à y = -0,45."""
    for k in range(2):
        beam(bone, (-1.0, -0.565 + 0.235 * k, 0), (1.0, -0.565 + 0.235 * k, 0), 0.06, 0.232, "bois", warp=0.004)
    for s in (-1, 1):
        iron_bar(bone, (s * 0.75, -0.70, -0.033), (s * 0.75, -0.20, -0.033), 0.012, 0.05, up=(1, 0, 0))
        for k in range(4):
            ring(bone, (s * 0.75, -0.03 - 0.058 * k, 0), 0.032, 0.008, (1, 0, 0) if k % 2 else (0, 0, 1), (0, 1, 0), nv=8)


def hung_fish(bone):
    """Poisson pendu par la queue, longueur 0,45, corde de 0,22 (origine au crochet)."""
    rope(bone, [(0, 0, 0), (0.004, -0.11, 0), (0, -0.25, 0)], 0.007, 4)
    fish(bone, (0, -0.46, 0), 0.48, (0, -1, 0), (0, 0, 1))


def hung_bones(bone):
    rope(bone, [(0, 0, 0), (0.004, -0.10, 0), (0, -0.22, 0)], 0.007, 4)
    bone_rod(bone, [(0, -0.20, 0), (0.01, -0.45, 0), (0, -0.74, 0)], [0.010, 0.013, 0.012], nv=6)
    for k in range(7):
        y, w = -0.28 - 0.065 * k, 0.045 + 0.05 * math.sin(math.pi * (k + 1) / 8)
        for s in (-1, 1):
            bone_rod(bone, [(0, y, 0), (s * w * 0.7, y - 0.015, 0), (s * w, y - 0.055, 0)], [0.007, 0.005, 0.002], 5, 3)
    skull(bone, (0, -0.80, 0), 0.038)
    for s in (-1, 1):
        bone_rod(bone, [(0, -0.21, 0), (s * 0.05, -0.17, 0), (s * 0.075, -0.13, 0)], [0.006, 0.004, 0.002], 5, 3)


def hung_eel(bone):
    rope(bone, [(0, 0, 0), (0.004, -0.10, 0), (0, -0.20, 0)], 0.007, 4)
    t = np.linspace(0, 1, 11)
    add(bone, "anguille", tube(np.stack([0.035 * np.sin(t * 8.5), -0.18 - 0.78 * t, 0.015 * np.cos(t * 7)], -1), [0.010, 0.026, 0.028, 0.026, 0.024, 0.010], caps=(0.02, 0.05)), 9, 0,
        lambda u, v, P: mix(mul(light(C["folk_robe"], 0.10), 0.8 + 0.5 * np.abs(noise(np.stack([u * 9, v * 40, u * 0], -1), 1.0, 2))), BONE_COL * 0.6, 0.6 * smooth(0.35, 0.10, np.abs(u - 0.75))), vs=rows(14, 0.02, 0.05), share="anguille", px=(48, 192), mesh="poisson")


# --- Cabane du pêcheur -------------------------------------------------------------------------------------------
def cabin(bone):
    hw, hd, eave, ridge = 2.7, 2.1, 2.68, 4.43
    footing(bone, 2.85, 2.25, -0.80, 0.30)
    # Terrasse sur pilotis, marches.
    for k in range(6):
        beam(bone, (-2.8, 0.20, -2.45 - 0.30 * k), (2.8, 0.20, -2.45 - 0.30 * k), 0.285, 0.10, "bois" if k % 2 else "clair", warp=0.01)
    for x in (-2.6, 0, 2.6):
        post(bone, (x, -0.9, -3.85), (x, 0.15, -3.85), 0.12, "fonce")
        beam(bone, (x, 0.09, -2.2), (x, 0.09, -3.95), 0.14, 0.14, "fonce")
    for y, z in ((0.12, -4.25), (-0.02, -4.53)):
        beam(bone, (-1.55, y, z), (-0.25, y, z), 0.30, 0.10, "bois")
    # Rondins croisés aux angles.
    for k in range(6):
        y = 0.50 + 0.40 * k
        for s in (-1, 1):
            log(bone, (-hw - 0.24, y, s * hd), (hw + 0.24, y, s * hd), 0.205, k)
            if y + 0.2 < 2.75:
                log(bone, (s * hw, y + 0.13, -hd - 0.24), (s * hw, y + 0.13, hd + 0.24), 0.205, k + 7)
    gables(bone, hw, hd, eave, ridge - eave, "planches")
    for s in (-1, 1):
        beam(bone, (s * (hw + 0.04), eave + 0.03, -hd), (s * (hw + 0.04), eave + 0.03, hd), 0.12, 0.18, "fonce")
        L = frame_of((s * (hw + 0.03), 3.23, 0), (s, 0))
        dark_panel(bone, lambda x, y, z=0.0, L=L: L(x, y - 0.22, z + 0.02), 0.44, 0.44)
        window(bone, L, 0.44, 0.44, "bois")
    gable_roof(bone, hw, hd, eave, ridge, 0.50, 0.65, "bardeau_rouge", 0.06, tint="fonce")
    # Auvent.
    slope(bone, (-2.95, 2.18, -4.05), (2.95, 2.18, -4.05), (2.95, 2.66, -2.25), (-2.95, 2.66, -2.25), "bardeau_rouge", 0.05, rows_=5, inside=(0, 0, -3))
    for s in (-1, 1):
        post(bone, (s * 2.65, 0.2, -3.8), (s * 2.65, 2.24, -3.8), 0.09, "fonce", 0.08)
        beam(bone, (s * 2.65, 1.78, -3.8), (s * 2.12, 2.20, -3.8), 0.07, 0.08, "fonce")
        beam(bone, (s * 2.65, 2.20, -3.95), (s * 2.65, 2.60, -2.2), 0.09, 0.11, "fonce")
    beam(bone, (-2.9, 2.20, -3.82), (2.9, 2.20, -3.82), 0.13, 0.14, "fonce")
    door(bone, frame_of((-0.9, 0.26, -2.31), FRONT), 1.0, 1.90, "bois", paint="bleu")
    for o, f in (((1.2, 1.55, -2.31), FRONT), ((-2.91, 1.55, 0), LEFT), ((2.91, 1.55, -0.4), RIGHT)):
        P = frame_of(o, f)
        window(bone, P, 0.9, 0.8, "clair", shutters="bleu")
        planter(bone, P)
    # Cheminée de pierre contre le pignon droit.
    c = v3(3.12, 0, 1.1)
    stack(bone, c + [0, -0.45, 0], c + [0, 2.55, 0], 0.44, 0.49, nv=5)
    ashlar(bone, c + [-0.44, 2.60, 0], c + [0.44, 2.60, 0], 0.92, 0.14)
    stack(bone, c + [0, 2.6, 0], c + [0, 4.72, 0], 0.31, 0.33, nv=4)
    ashlar(bone, c + [-0.42, 4.78, 0], c + [0.42, 4.78, 0], 0.84, 0.13)
    turned(bone, np.array([(0.20, 4.84), (0.17, 5.02), (0.15, 5.10), (0.11, 5.10), (0.11, 4.86)]), c, lambda u, v, P: mul(lerp(C["accent"], WOOD, 0.45) * 0.62, 0.9 + 0.2 * v), "terre", 12, (96, 64))
    for r, n in enumerate((5, 4, 3)):
        for k in range(n):
            y, z = 0.14 + 0.2 * r, -1.7 + 0.23 * k + 0.115 * r
            split_log(bone, (-3.62, y, z), (-2.95, y, z), 0.112, k + r * 5)
    base = len(D.M.patches)
    barrel(bone)
    for p in D.M.patches[base:]:
        p["P"] = p["P"] + v3(2.2, 0.25, -2.65)
    for k, col in enumerate(("rouge", "creme", "bleu")):
        a, b = v3(0.15 + 0.12 * k, 0.25, -2.62), v3(0.05 + 0.20 * k, 2.12, -2.34)
        rod_(bone, a, b, col)
    iron_rod(bone, [(-0.10, 1.95, -2.32), (-0.10, 1.95, -2.42), (-0.10, 2.0, -2.44)], 0.012, nv=4)


def log(bone, a, b, r, k):
    """Rondin écorcé, bouts sciés."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    beam.n += 1
    n = beam.n
    col = light(WOOD, 0.15) if k % 2 else WOOD * 1.04
    f = tube([a, (a + b) / 2 + [0, 0.012, 0], b], [r, r * 0.98, r], disp=lambda u, v: r * 0.05 * np.sin(u * TAU * 2 + k + v * 4))
    add(bone, f"rondin_{n}", f, 9, 3, D.timber(col, 0, seed=k) and (lambda u, v, P: D.timber(col, 0, seed=k % 2)(u, v, np.stack([v * 5.5, 0.2 * np.sin(u * TAU), 0.2 * np.cos(u * TAU)], -1)) * (1 - 0.35 * smooth(0.55, 0.95, np.abs(np.cos((u - 0.25) * math.pi))))[..., None]),
        share=f"rondin_{k % 2}", px=(96, 448), mesh="rondins")
    cut = light(WOOD, 0.26)
    for e, p in ((0.0, a), (1.0, b)):
        add(bone, f"bout_{n}_{e:.0f}", lambda u, v, e=e, p=p: p * (1 - v)[..., None] + f(u, np.full_like(v, e)) * v[..., None], 9, 1,
            lambda u, v, P: mul(cut, 0.84 + 0.18 * np.sin(v * 26 + np.sin(u * TAU * 2)) - 0.25 * smooth(0.9, 1.0, v)), share="bout_buche", px=(64, 32), mesh="rondins", inside=(a + b) / 2)


def rod_(bone, a, b, col):
    """Canne à pêche appuyée : poignée de liège, brin peint, anneaux."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    beam.n += 1
    paint = PAINTS[col]
    add(bone, f"canne_{beam.n}", tube([a, a + (b - a) * 0.5, b], [0.018, 0.013, 0.006], caps=(0.01, 0.01)), 7, 0,
        lambda u, v, P: np.where((v < 0.16)[..., None], mul(C["sand"] * 1.25, 0.85 + 0.3 * np.abs(noise(np.stack([u * 9, v * 60, u * 0], -1), 1.0, 2))), mul(paint, 0.85 + 0.2 * np.abs(np.sin(u * TAU)))) * (1 - 0.5 * smooth(0.012, 0.004, np.abs((v * 5) % 1.0 - 0.5)))[..., None],
        vs=rows(8, 0.01, 0.01), share="canne_" + col, px=(24, 192), mesh="cannes")
    d = (b - a) / np.linalg.norm(b - a)
    for q in (0.4, 0.6, 0.8):
        ring(bone, a + (b - a) * q + [0, 0, -0.022], 0.014, 0.003, (1, 0, 0), d, nv=7)


def planter(bone, P):
    """Jardinière sous la fenêtre, touffes et fleurs."""
    for z in (0.10, 0.28):
        beam(bone, P(-0.55, -0.60, z), P(0.55, -0.60, z), 0.03, 0.20, "bois")
    for s in (-1, 1):
        beam(bone, P(s * 0.54, -0.60, 0.10), P(s * 0.54, -0.60, 0.28), 0.03, 0.20, "bois")
    beam(bone, P(-0.52, -0.53, 0.19), P(0.52, -0.53, 0.19), 0.16, 0.03, "noir")
    cols = [C["accent"], C["flower_yellow"], C["panel"]]
    clumps = [(P(-0.42 + 0.17 * k, -0.47, 0.19), (0.10, 0.085, 0.10)) for k in range(6)]
    for k, (c, r) in enumerate(clumps):
        D.M.add(bone, f"touffe_{k}", D.sphere(c, r, 0.4, k), 8, 5, D.foliage(dark(C["grass"], 0.05), 20, 10, 3), share="touffe", px=(128, 64), mesh="fleurs")
        for j in range(3):
            q = c + v3(D.RNG.uniform(-0.06, 0.06), 0.075 + 0.02 * j, D.RNG.uniform(-0.05, 0.05))
            add(bone, f"fleur_{beam.n}_{k}_{j}", D.sphere(q, (0.032, 0.022, 0.032), 0.3, k + j), 7, 4, lambda u, v, P, k=k: mix(mul(cols[k % 3], 0.65 + 0.4 * np.abs(np.cos(u * TAU * 2.5))), C["flower_yellow"], smooth(0.78, 0.92, v)),
                share=f"corolle_{k % 3}", px=(32, 24), mesh="fleurs")


# --- Objets de la rive -------------------------------------------------------------------------------------------
def bench(bone):
    for k in range(3):
        beam(bone, (-0.80, 0.46, -0.16 + 0.15 * k), (0.80, 0.46, -0.16 + 0.15 * k), 0.135, 0.06, "clair" if k % 2 else "bois")
    for k in range(2):
        beam(bone, (-0.80, 0.70 + 0.17 * k, 0.26 + 0.03 * k), (0.80, 0.70 + 0.17 * k, 0.26 + 0.03 * k), 0.05, 0.135, "clair" if k else "bois")
    for s in (-1, 1):
        ashlar(bone, (s * 0.62, 0.10, -0.24), (s * 0.62, 0.10, 0.20), 0.18, 0.24)
        ashlar(bone, (s * 0.62, 0.33, -0.21), (s * 0.62, 0.33, 0.18), 0.15, 0.20)
        beam(bone, (s * 0.62, 0.42, 0.27), (s * 0.62, 0.95, 0.335), 0.055, 0.07, "fonce", up=(1, 0, 0))


def campfire(bone):
    U = D.RNG.uniform
    for k in range(9):
        a = TAU * k / 9
        rubble(bone, (math.cos(a) * 0.52, 0.05, math.sin(a) * 0.52), v3(0.17, 0.13, 0.15) * U(0.9, 1.15), k)
    add(bone, "cendres", D.sphere((0, 0, 0), (0.44, 0.075, 0.44), 0.25, 3), 14, 6, lambda u, v, P: mix(mul(v3(0.20, 0.19, 0.19), 0.7 + 0.6 * np.abs(noise(np.stack([u * 16, v * 9, u * 0], -1), 1.0, 2))), C["folk_flame"] * 0.8, 0.6 * smooth(0.45, 0.6, noise(np.stack([u * 11, v * 7, u * 0], -1), 1.0, 5)) * smooth(0.5, 0.9, v)),
        share="cendres", px=(96, 64), mesh="cendres")
    burnt = D.bark(v3(0.10, 0.085, 0.08), 0, 2.2, 3.0, 4)
    for k in range(5):
        a = TAU * k / 5 + 0.3
        d = v3(math.cos(a), 0, math.sin(a))
        beam.n += 1
        add(bone, f"tison_{k}", tube([d * 0.38 + [0, 0.05, 0], d * 0.18 + [0, 0.22, 0], d * -0.05 + [0, 0.42, 0]], [0.062, 0.056, 0.040], caps=(0.06, 0.10)), 8, 0, lambda u, v, P: burnt(u, v, P * 0 + 1), vs=rows(4, 0.06, 0.10), share="tison", px=(64, 96), mesh="cendres")
    for k in range(3):
        a = TAU * k / 3 + 0.9
        c, t = v3(math.cos(a) * 1.75, 0.20, math.sin(a) * 1.75), v3(-math.sin(a), 0, math.cos(a))
        split_log(bone, c - t * 0.75, c + t * 0.75, 0.225, k)


def dock_gear(bone):
    crate(bone, (0, 0, 0), 0, 0.72, 0.42, 0.50, True)
    bucket(bone, (0.10, 0.42, 0), 0.13, 0.17, 0.28)
    turned(bone, np.array([(0, 0.20), (0.155, 0.20)]), (0.10, 0.42, 0), lambda u, v, P: mul(C["water_shallow"] * 0.55, 0.8 + 0.4 * v), "eau_seau", 12, (32, 32))
    t = np.linspace(0, TAU * 2.6, 40)
    rope(bone, np.stack([-0.20 + np.cos(t) * (0.12 - 0.008 * t / TAU), 0.445 + 0.009 * t, 0.02 + np.sin(t) * (0.12 - 0.008 * t / TAU)], -1), 0.014, 34)


def buoy(bone):
    """Bouée dans le plan (Z, Y), centrée sur l'origine, avec sa cordelette."""
    t = np.linspace(0, TAU, 25)
    red, white = PAINTS["rouge"], C["panel"] * 0.86
    add(bone, "bouee", tube(np.stack([t * 0, np.sin(t) * 0.22, np.cos(t) * 0.22], -1), [0.062, 0.062]), 10, 24,
        lambda u, v, P: np.where((((v * 4) % 1.0) < 0.5)[..., None], mul(red, 0.85 + 0.25 * fbm(np.stack([u * 5, v * 14, u * 0], -1), 1.0, 4, 2)), mul(white, 0.82 + 0.25 * fbm(np.stack([u * 5, v * 14, u * 0], -1), 1.0, 4, 6))) * (1 - 0.3 * smooth(0.02, 0.005, np.abs((v * 8) % 1.0 - 0.5) * 0.25))[..., None],
        share="bouee", px=(64, 256), mesh="bouee")
    for k in range(4):
        a = TAU * k / 4 + 0.39
        p = v3(0, math.sin(a) * 0.29, math.cos(a) * 0.29)
        q = v3(0, math.sin(a + TAU / 4) * 0.29, math.cos(a + TAU / 4) * 0.29)
        rope(bone, [p, (p + q) * 0.62 + [0.02, 0, 0], q], 0.010, 6)
        s = np.linspace(0, TAU, 9)
        n = v3(0, math.sin(a), math.cos(a))
        rope(bone, n * 0.22 + np.outer(np.cos(s), n) * 0.070 + np.outer(np.sin(s), v3(1, 0, 0)) * 0.070, 0.010, 8)


def signpost(bone):
    """Panneau d'un spot de pêche : planchette de 0,62 × 0,34 à y = 1,22, poisson peint des deux côtés."""
    post(bone, (0, -0.25, 0), (0.01, 1.32, 0), 0.058, "bois", 0.050)
    for k in range(2):
        beam(bone, (-0.32, 1.135 + 0.17 * k, -0.055), (0.32, 1.135 + 0.17 * k + 0.01, -0.055), 0.045, 0.168, "clair")
        beam(bone, (-0.32, 1.135 + 0.17 * k + 0.01, 0.055), (0.32, 1.135 + 0.17 * k, 0.055), 0.045, 0.168, "clair")
    painted_fish(bone, frame_of((0, 1.22, -0.080), FRONT), 0.46, PAINTS["rouge"] * 1.1, "rouge")
    painted_fish(bone, frame_of((0, 1.22, 0.080), BACK), 0.46, PAINTS["rouge"] * 1.1, "rouge")
    rope(bone, np.stack([np.cos(np.linspace(0, TAU * 3, 31)) * 0.066, 0.98 + np.linspace(0, 0.07, 31), np.sin(np.linspace(0, TAU * 3, 31)) * 0.066], -1), 0.012, 26)


# --- Lieux du village --------------------------------------------------------------------------------------------
def talent_tree(bone):
    skin = lambda k: D.bark(dark(WOOD, 0.18), 0.55, 3.0, 4.0, seed=80 + k)
    prof = [(1.35, -0.3), (1.02, 0.5), (0.86, 1.6), (0.84, 2.6), (0.92, 3.5), (0.70, 4.7), (0.30, 5.6)]
    t = np.array([(0, y, 0) for _, y in prof], float) + np.array([(0.10 * math.sin(k * 1.4), 0, 0.10 * math.cos(k * 1.9)) for k in range(7)]) * np.array([0, 0.5, 1, 1, 0.6, 0.4, 0.2])[:, None]
    D.M.add(bone, "tronc", tube(t, [r for r, _ in prof], disp=lambda u, v: 0.10 * np.sin(u * TAU * 5 + v * 7) * (0.4 + 0.6 * np.exp(-v * 3)) + 0.05 * np.sin(u * TAU * 9 - v * 11), caps=(0, 0.05)), 30, 0, skin(0), vs=rows(16, 0, 0.05), density=1.2, mesh="ecorce")
    for k in range(7):
        a = TAU * k / 7 + 0.35
        d, r = v3(math.cos(a), 0, math.sin(a)), D.RNG.uniform(2.0, 2.6)
        side = v3(-d[2], 0, d[0]) * D.RNG.uniform(-0.4, 0.4)
        D.limb(bone, f"racine_{k}", [d * 0.50 + [0, 0.95, 0], d * 1.05 + [0, 0.42, 0], d * 1.65 + side * 0.6 + [0, 0.10, 0], d * r + side + [0, -0.22, 0]], [0.42, 0.33, 0.22, 0.10], skin(1), 11, 8, mesh="ecorce", density=0.6)
    hues = [(0.95, "pecheur", lerp(C["grass"], C["water_shallow"], 0.30)), (0.50, "fortune", lerp(C["grass"], C["flower_yellow"], 0.42)), (0.05, "marchand", lerp(C["grass"], C["accent"], 0.38) * 0.97)]
    for k, (h, key, col) in enumerate(hues):
        a = math.pi * h
        o, s = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a))
        e = o * 3.1 + [0, 6.3, 0]
        D.limb(bone, f"maitresse_{k}", [(0, 3.4, 0), o * 0.9 + [0, 4.6, 0], o * 2.0 + [0, 5.4, 0] + s * 0.12, e], [0.52, 0.43, 0.33, 0.20], skin(k + 2), 12, 9, mesh="ecorce", density=0.7)
        m = o * 1.7 + [0, 5.15, 0]
        D.limb(bone, f"rameau_{k}", [m, m + o * 0.8 + s * 0.45 + [0, 1.0, 0], o * 3.7 + s * 0.9 + [0, 7.7, 0]], [0.20, 0.15, 0.08], skin(k + 2), 8, 6, mesh="ecorce", density=0.5)
        D.limb(bone, f"rameau_b{k}", [m + o * 0.3, m + o * 1.1 - s * 0.6 + [0, 0.8, 0], o * 3.9 - s * 1.2 + [0, 7.3, 0]], [0.16, 0.12, 0.06], skin(k + 2), 8, 6, mesh="ecorce", density=0.5)
        clumps = [(o * 3.4 + [0, 7.3, 0], (2.5, 1.85, 2.4)), (o * 5.0 + [0, 7.8, 0], (1.6, 1.35, 1.55))]
        for j in range(4):
            q = TAU * j / 4 + k
            clumps.append((o * 3.7 + v3(math.cos(q) * 1.75, 7.1 + 0.55 * math.sin(j * 2.1), math.sin(q) * 1.75), (1.45, 1.10, 1.45)))
        D.crown(bone + "_houppier", clumps, col, key, 240, 0.42, 14, 9, seed=k * 9 + 60)
    D.crown(bone + "_houppier", [((0, 8.5, 0), (2.4, 1.9, 2.4)), ((0.9, 9.4, 0.5), (1.4, 1.1, 1.4)), ((-0.8, 9.1, -0.6), (1.5, 1.1, 1.5))], C["grass"], "cime", 160, 0.42, 14, 9, seed=99)
    for k in range(16):                                                                           # cercle de dalles, ouvert devant
        a = TAU * k / 16
        if math.cos(a + math.pi / 2) > 0.90:
            continue
        c, t = v3(math.cos(a) * 3.4, 0.05, math.sin(a) * 3.4), v3(-math.sin(a), 0, math.cos(a))
        ashlar(bone, c - t * 0.24, c + t * 0.24, 0.34, 0.15)
    ashlar(bone, (-0.36, 0.08, -2.5), (0.36, 0.08, -2.5), 0.56, 0.20)                                # pupitre
    stack(bone, (0, 0.12, -2.5), (0, 0.92, -2.5), 0.25, 0.20, nv=2)
    up = v3(0, math.cos(0.35), -math.sin(0.35))
    ashlar(bone, (-0.42, 0.98, -2.52), (0.42, 0.98, -2.52), 0.60, 0.09, up=up)
    turned(bone, np.array([(0.05, 0.0), (0.14, 0.01), (0.175, 0.085), (0.16, 0.095), (0.12, 0.05), (0, 0.035)]), (0, 0.985, -2.42), METALS["laiton"], "coupelle", 16, (96, 48), mesh="laiton")


def museum(bone):
    hw, hd = 2.8, 2.2
    footing(bone, 3.15, 2.55, -0.45, 0.31)
    footing(bone, 1.70, 0.76, -0.45, 0.31, -3.25)
    for k in range(4):                                                                            # dallage du perron
        ashlar(bone, (-1.62 + 0.81 * k + 0.01, 0.27, -3.25), (-0.81 + 0.81 * k - 0.01, 0.27, -3.25), 1.40, 0.11)
    for y, z in ((-0.02, -4.18), (-0.18, -4.48)):
        ashlar(bone, (-1.05, y, z), (1.05, y, z), 0.40, 0.24)
    box_walls(bone, hw, hd, 2.62, "enduit_clair", 0.30)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(6):
                w = 0.26 if k % 2 else 0.38
                ashlar(bone, (sx * (hw + 0.05 - w), 0.52 + 0.43 * k, sz * (hd - 0.06)), (sx * (hw + 0.05), 0.52 + 0.43 * k, sz * (hd - 0.06)), 0.20, 0.40)
    P = frame_of((0, 0.31, -hd - 0.03), FRONT)
    door(bone, P, 1.05, 2.0, "fonce")
    glass = lambda u, v, p: mix(mul(lerp(C["water_shallow"], C["water_deep"], 0.35) * 0.62, 0.75 + 0.5 * v), v3(0.75, 0.88, 0.88), 0.35 * smooth(0.10, 0.02, np.abs((u + v * 0.6) % 0.55 - 0.3)))
    for s in (-1, 1):
        W = frame_of((s * 1.75, 1.6, -hd - 0.09), FRONT)
        add(bone, f"vitrine_{s}", lambda u, v, W=W: W(0, 0, 0.02) + (W(1, 0) - W(0, 0)) * ((u - 0.5) * 1.4)[..., None] + v3(0, 1, 0) * ((v - 0.5) * 1.0)[..., None], 1, 1, glass, closed=False, share="vitre", px=(96, 96), mesh="vitres", inside=(0, 1.5, 0))
        window(bone, W, 1.4, 1.0, "clair", bars=False)
        for k, (dx, y, t, c) in enumerate(((-0.4, -0.25, 0.42, "creme"), (0, 0.15, 0.52, "rouge"), (0.4, -0.25, 0.42, "bleu"))):
            painted_fish(bone, lambda x, yy, z=0.0, W=W, dx=dx, y=y: W(dx + x, y + yy, 0.05 + z), t, PAINTS[c] * 1.1, c)
        V = frame_of((s * (hw + 0.05), 1.7, 0), (s, 0))
        add(bone, f"vitre_{s}", lambda u, v, V=V: V(0, 0, 0.02) + (V(1, 0) - V(0, 0)) * ((u - 0.5) * 1.1)[..., None] + v3(0, 1, 0) * ((v - 0.5) * 0.9)[..., None], 1, 1, glass, closed=False, share="vitre", px=(96, 96), mesh="vitres", inside=(0, 1.5, 0))
        window(bone, V, 1.1, 0.9, "clair")
        turned(bone, np.array([(0.27, 0), (0.27, 0.12), (0.22, 0.16), (0.19, 0.24), (0.165, 0.6), (0.155, 1.4), (0.140, 2.30), (0.17, 2.36), (0.17, 2.42), (0.24, 2.50), (0.24, 2.60)]), (s * 1.55, 0.31, -3.75),
               lambda u, v, P: mul(light(C["panel"] * 0.80, 0.02), 0.80 + 0.22 * np.abs(np.sin(u * TAU * 6)) + 0.18 * fbm(np.stack([u * 5, v * 4, u * 0], -1), 1.0, 4, 3)), "colonne", 18, (160, 224), mesh="pierre")
    beam(bone, (-3.0, 3.01, -4.32), (3.0, 3.01, -4.32), 0.20, 0.24, "clair")
    for s in (-1, 1):
        beam(bone, (s * 2.95, 3.01, -4.3), (s * 2.95, 3.01, 2.4), 0.20, 0.24, "clair")
    beam(bone, (-3.0, 3.01, 2.42), (3.0, 3.01, 2.42), 0.18, 0.24, "clair")
    for k in range(6):
        beam(bone, (-2.9, 2.94, -4.05 + 0.32 * k), (2.9, 2.94, -4.05 + 0.32 * k), 0.31, 0.05, "clair")
    gables(bone, 3.0, 3.30, 3.12, 1.18, "enduit_clair", "z", -0.88)
    gable_roof(bone, 3.0, 3.36, 3.12, 4.34, 0.22, 0.35, "ardoise_bleue", 0.03, "z", tint="clair", center=(0, -0.88))
    painted_fish(bone, frame_of((0, 3.55, -4.26), FRONT), 1.0, PAINTS["rouge"] * 1.1, "rouge")
    ring(bone, (0, 2.90, -3.4), 0.03, 0.008, (1, 0, 0), (0, 1, 0), nv=8)


def workshop(bone):
    U = D.RNG.uniform
    for k in range(9):
        beam(bone, (-2.5, 0.03, -1.52 + 0.38 * k), (2.5, 0.03, -1.52 + 0.38 * k), 0.365, 0.10, "bois" if k % 2 else "clair", warp=0.01)
    for k in range(9):
        x = -2.12 + 0.53 * k
        beam(bone, (x, 0, 1.6), (x + U(-0.01, 0.01), 2.5, 1.6), 0.08, 0.515, "clair" if k % 2 else "bois", up=(1, 0, 0))
    for sx in (-1, 1):
        for k in range(6):
            z = -1.32 + 0.53 * k
            beam(bone, (sx * 2.4, 0, z), (sx * 2.4, 2.52 + 0.05 * (5 - k) / 5, z), 0.515, 0.08, "clair" if k % 2 else "bois", up=(1, 0, 0))
        post(bone, (sx * 2.4, -0.1, -1.68), (sx * 2.4, 2.78, -1.68), 0.11, "fonce", 0.095)
        beam(bone, (sx * 2.36, 2.15, -1.68), (sx * 1.85, 2.62, -1.68), 0.09, 0.09, "fonce")
        beam(bone, (sx * 2.42, 2.76, -2.0), (sx * 2.42, 2.44, 1.8), 0.12, 0.14, "fonce")
    beam(bone, (-2.6, 2.72, -1.68), (2.6, 2.72, -1.68), 0.18, 0.20, "fonce")
    slope(bone, (-2.78, 2.42, 1.98), (2.78, 2.42, 1.98), (2.78, 2.86, -2.28), (-2.78, 2.86, -2.28), "bardeau", 0.06, 14, rows_=9, inside=(0, 0, 0))
    beam(bone, (-2.8, 2.84, -2.29), (2.8, 2.84, -2.29), 0.05, 0.16, "fonce")
    for k in range(3):                                                                             # établi
        beam(bone, (-1.8, 0.95, 0.80 + 0.25 * k), (1.8, 0.95, 0.80 + 0.25 * k), 0.245, 0.10, "clair")
    beam(bone, (-1.75, 0.82, 0.72), (1.75, 0.82, 0.72), 0.05, 0.15, "bois")
    for sx in (-1, 1):
        for z in (0.77, 1.33):
            beam(bone, (sx * 1.68, 0.05, z), (sx * 1.68, 0.90, z), 0.10, 0.10, "bois", up=(1, 0, 0))
        beam(bone, (sx * 1.68, 0.28, 0.77), (sx * 1.68, 0.28, 1.33), 0.06, 0.09, "bois")
    beam(bone, (-1.68, 0.24, 1.05), (1.68, 0.24, 1.05), 0.40, 0.04, "bois")
    # Étau, marteau, moulinet, outils au mur.
    for z in (0.98, 1.16):
        iron_bar(bone, (-1.30, 1.10, z), (-1.10, 1.10, z), 0.06, 0.17)
    iron_rod(bone, [(-1.20, 1.07, 0.80), (-1.20, 1.07, 1.20)], 0.022, nv=2)
    iron_rod(bone, [(-1.30, 1.07, 0.82), (-1.10, 1.07, 0.82)], 0.010, nv=2)
    post(bone, (0.10, 1.022, 0.85), (0.56, 1.03, 1.0), 0.019, "clair", nu=7)
    iron_bar(bone, (0.555, 1.045, 1.10), (0.625, 1.045, 0.93), 0.075, 0.075)
    turned(bone, np.array([(0, 0), (0.13, 0), (0.13, 0.015), (0.09, 0.02), (0.09, 0.055), (0.13, 0.06), (0.13, 0.075), (0.03, 0.08), (0, 0.08)]), (1.1, 1.0, 1.05), METALS["laiton"], "coupelle", 16, (96, 48), mesh="laiton")
    beam(bone, (-2.15, 2.05, 1.52), (-1.0, 2.05, 1.52), 0.07, 0.08, "fonce")
    for k, col in enumerate(("rouge", "creme", "bleu")):
        rod_(bone, (-1.9 + 0.32 * k, 1.02, 1.40), (-1.72 + 0.32 * k, 2.38, 1.46), col)
    beam(bone, (0.1, 1.75, 1.54), (2.0, 1.75, 1.54), 0.04, 0.12, "fonce")
    axe(bone, (0.45, 1.35, 1.48), (0.47, 1.80, 1.50))
    for k in range(3):
        x = 0.95 + 0.33 * k
        post(bone, (x, 1.45, 1.49), (x, 1.70, 1.49), 0.017, "clair", nu=6)
        iron_bar(bone, (x, 1.25 - 0.06 * k, 1.49), (x, 1.46, 1.49), 0.012, 0.03 + 0.015 * k, up=(1, 0, 0))
    # Meule sur ses supports.
    for z in (-0.52, -0.08):
        beam(bone, (3.12, -0.05, z), (3.36, 0.88, z), 0.09, 0.09, "fonce", up=(0, 0, 1))
        beam(bone, (3.68, -0.05, z), (3.44, 0.88, z), 0.09, 0.09, "fonce", up=(0, 0, 1))
    for x in (3.20, 3.60):
        beam(bone, (x, 0.30, -0.56), (x, 0.30, -0.04), 0.07, 0.07, "fonce")
    g = D.stone(light(ROCK, 0.08), 0.1, 4)
    turned(bone, np.array([(0, -0.075), (0.40, -0.075), (0.45, -0.05), (0.455, 0.0), (0.45, 0.05), (0.40, 0.075), (0, 0.075)]), (3.4, 0.85, -0.3), lambda u, v, P: g(u, v, np.stack([np.cos(u * TAU) * 0.4, v, np.sin(u * TAU) * 0.4], -1)), "meule_pierre", 22, (192, 64), basis=rot("x", math.pi / 2), mesh="pierre")
    iron_rod(bone, [(3.4, 0.85, -0.58), (3.4, 0.85, 0.02), (3.4, 0.85, 0.08), (3.52, 0.72, 0.09), (3.53, 0.71, 0.24)], 0.016, nv=9)
    base = len(D.M.patches)
    barrel(bone, 0.84, 0.30, 0.36)
    for p in D.M.patches[base:]:
        p["P"] = p["P"] + v3(-3.15, 0, -0.6)
    ring(bone, (0, 2.64, -1.68), 0.03, 0.008, (1, 0, 0), (0, 1, 0), nv=8)


def board(bone):
    for s in (-1, 1):
        post(bone, (s * 1.15, -0.3, 0.02), (s * 1.15, 2.42, 0.02), 0.085, "fonce", 0.07)
        rubble(bone, (s * 1.15 + 0.10, 0.03, -0.08), (0.17, 0.12, 0.15), 3)
        beam(bone, (s * 1.15, 2.12, 0.02), (s * 1.15, 2.50, -0.26), 0.05, 0.06, "fonce")
        beam(bone, (s * 1.15, 2.12, 0.02), (s * 1.15, 2.50, 0.30), 0.05, 0.06, "fonce")
    for k in range(6):
        beam(bone, (-1.12, 0.885 + 0.226 * k, 0.02), (1.12, 0.885 + 0.226 * k, 0.02), 0.07, 0.224, "clair" if k % 2 else "bois", warp=0.004)
    for y in (0.74, 2.17):
        beam(bone, (-1.24, y, -0.01), (1.24, y, -0.01), 0.13, 0.11, "fonce")
    gable_roof(bone, 1.20, 0.10, 2.42, 2.62, 0.20, 0.28, "bardeau_rouge", 0.02, center=(0, 0.02), verge=False)

    def paper(k):
        ink = C["text"] * 0.9

        def f(u, v, P):
            q = np.stack([u * 4, v * 4, u * 0 + k], -1)
            out = mul(C["panel"] * 0.88, 0.92 + 0.14 * fbm(q, 1.0, 4, 2))
            out = mix(out, lerp(C["panel"], WOOD, 0.6), 0.6 * smooth(0.12, 0.0, np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) + 0.04 * noise(q, 3, 5)))
            for j in range(4):
                y = 0.40 - 0.085 * j
                out = mix(out, ink, 0.75 * smooth(0.018, 0.008, np.abs(v - y - 0.010 * np.sin(u * 70 + j * 5 + k))) * (u > 0.14) * (u < 0.86 - 0.11 * ((j + k) % 3)))
            x, y = (u - 0.5) * 1.3, v - 0.66
            if k == 0:                                                                            # croquis : poisson, crochet, étoile
                m = np.maximum(smooth(0.020, 0.008, np.abs(np.hypot(x * 0.55, y) - 0.10)), smooth(0.02, 0.008, np.abs(np.abs(y) - (x - 0.18) * 0.8)) * (x > 0.18) * (x < 0.30))
            elif k == 1:
                m = np.maximum(smooth(0.020, 0.010, np.abs(x - 0.04)) * (y > -0.05) * (y < 0.17), smooth(0.020, 0.010, np.abs(np.hypot(x + 0.03, y + 0.05) - 0.07)) * (y < -0.04))
            else:
                a = np.arctan2(y, x)
                m = smooth(0.022, 0.010, np.abs(np.hypot(x, y) - 0.10 - 0.035 * np.cos(a * 5 + 1.57)))
            return mix(out, lerp(ink, C["folk_paint"], 0.5), 0.85 * np.clip(m, 0, 1))
        return f
    pins = [C["accent"], C["water_shallow"] * 0.8, C["flower_yellow"] * 0.9]
    for k, (x, y) in enumerate(((-0.75, 1.75), (-0.05, 1.8), (0.7, 1.7), (-0.6, 1.15), (0.15, 1.12), (0.78, 1.2))):
        a = D.RNG.uniform(-0.10, 0.10)
        B = rot("z", a)
        add(bone, f"fiche_{k}", lambda u, v, x=x, y=y, B=B, k=k: v3(x, y, 0) + np.stack([(0.5 - u) * 0.44, (v - 0.5) * 0.50, -0.022 - 0.035 * (1 - v) ** 3 * np.abs(np.sin(u * 3 + k)) - 0.0 * u], -1) @ B.T, 4, 5, paper(k % 3),
            closed=False, share=f"fiche_{k % 3}", px=(160, 176), mesh="fiches", inside=(x, y, 1))
        p = v3(x, y, 0) + B @ v3(0, 0.21, -0.035)
        add(bone, f"punaise_{k}", D.sphere(p, (0.026, 0.026, 0.020), 0, k, 1.0), 8, 5, lambda u, v, P, k=k: mul(pins[k % 3], 0.75 + 0.4 * v), share=f"punaise_{k % 3}", px=(16, 16), mesh="fiches")


def arch(bone):
    for s in (-1, 1):
        post(bone, (s * 1.35, -0.3, 0), (s * 1.35, 3.72, 0), 0.135, "bois", 0.105, nu=11, nv=6)
        beam(bone, (s * 1.35, 2.85, 0), (s * 0.80, 3.48, 0), 0.10, 0.11, "bois")
        t = np.linspace(0, TAU * 4, 49)
        rope(bone, np.stack([s * 1.35 + np.cos(t) * 0.140, 0.75 + 0.030 * t / TAU, np.sin(t) * 0.140], -1), 0.017, 40)
        for k in range(5):
            ring(bone, (s * 0.7, 3.47 - 0.055 * k, 0), 0.030, 0.008, (1, 0, 0) if k % 2 else (0, 0, 1), (0, 1, 0), nv=8)
    beam(bone, (-1.75, 3.60, 0), (1.75, 3.60, 0), 0.24, 0.24, "fonce", warp=0.012)
    gable_roof(bone, 1.62, 0.08, 3.74, 3.92, 0.24, 0.22, "bardeau_rouge", 0.02, verge=False)
    for k in range(2):
        beam(bone, (-0.90, 2.885 + 0.24 * k, 0), (0.90, 2.885 + 0.24 * k, 0), 0.07, 0.235, "clair", warp=0.004)
    painted_fish(bone, frame_of((0, 3.0, -0.037), FRONT), 0.85, PAINTS["rouge"] * 1.1, "rouge")
    painted_fish(bone, frame_of((0, 3.0, 0.037), BACK), 0.85, PAINTS["rouge"] * 1.1, "rouge")
    beam(bone, (1.30, 3.13, 0), (2.18, 3.17, 0), 0.09, 0.10, "bois")
    beam(bone, (1.38, 2.72, 0), (1.85, 3.12, 0), 0.06, 0.07, "bois")
    beam(bone, (-1.30, 3.13, 0), (-1.82, 3.16, 0), 0.08, 0.09, "bois")
    beam(bone, (-1.38, 2.82, 0), (-1.62, 3.11, 0), 0.05, 0.06, "bois")
    ring(bone, (-1.7, 3.07, 0), 0.028, 0.007, (1, 0, 0), (0, 1, 0), nv=8)


def dock_bell(bone):
    """Cloche du départ, origine au pivot."""
    iron_rod(bone, [(0, 0.02, 0), (0, -0.16, 0)], 0.016, nv=2)
    bell(bone, (0, -0.24, 0), 0.52)
    rope(bone, [(0, -0.50, 0), (0.01, -1.0, 0), (0, -1.55, 0)], 0.012, 8)
    t = np.linspace(0, TAU, 9)
    add(bone, "noeud", D.sphere((0, -1.55, 0), (0.032, 0.045, 0.032), 0.2, 2), 8, 6, cloth(C["folk_rope"] * 1.3), share="noeud", px=(32, 32), mesh="corde")


def village():
    import charpente as K
    K.WALLS["enduit_clair"] = lambda: K.plaster(lerp(C["panel"] * 0.90, C["sand"], 0.25), 7)
    K.ROOFS["ardoise_bleue"] = (lambda: K.shingles(lerp(C["water_deep"], ROCK, 0.68) * 0.78, 18, 10, 2), 0.07)
    D.M.bone("arbre_talents_houppier", None, (0, 0, 16))
    items = [("etal", stall), ("cabane", cabin), ("musee", museum), ("atelier", workshop), ("arbre_talents", talent_tree), ("arche", arch), ("tableau", board), ("banc", bench), ("feu_camp", campfire),
             ("caisse", dock_gear), ("bouee", buoy), ("panneau", signpost), ("cloche", dock_bell), ("enseigne", stall_sign), ("pendu_poisson", hung_fish), ("pendu_squelette", hung_bones), ("pendu_anguille", hung_eel)]
    lay(items, {"etal": 0, "cabane": 0, "musee": 0, "atelier": 0, "arbre": 16, "arche": 32, "tableau": 32, "feu": 32}, 1.6)
    # L'arbre et son houppier (balancé par le vent) partagent la même origine.
    D.M.bones["arbre_talents_houppier"]["origin"] = D.M.bones["arbre_talents"]["origin"]
