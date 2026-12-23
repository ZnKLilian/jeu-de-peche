"""Abords des lieux : ce qui entoure les bâtiments et remplit la carte (voir batiments.py). Avant = -Z, sol = y 0.
Constructions (maison de pierre, moulin à vent, ruines, remises), clôtures, matériel de ferme, de cour et de rive."""
import math

import numpy as np

import decor as D
from batiments import (BACK, BONE_COL, FRONT, LEFT, RIGHT, axe, barrel, bucket, box_walls, cloth, footing, gables, lay, rag, rope, rubble, split_log, wheel)
from bbkit import TAU, fbm, noise, rot, rows, smooth, tube, v3
from charpente import (METALS, PAINTS, ROOFS, TINTS, _repeat, add, ashlar, beam, dark_panel, door, frame_of, gable_roof, iron_bar, iron_rod, masonry, plaster, post, ring, shingles, slope, stack, staves,
                       thatch, turned, wall, window, wood_rect)
from decor import C, MOSS, ROCK, WOOD, dark, lerp, light, mix, mul
from village import crate, fish

U = lambda a, b: D.RNG.uniform(a, b)


def shift(start, offset, basis=None):
    """Déplace (et tourne) les nappes ajoutées depuis `start`."""
    B = np.eye(3) if basis is None else basis
    for p in D.M.patches[start:]:
        if "raw" in p:
            V, F, T = p["raw"]
            p["raw"] = (V @ B.T + offset, F, T)
        else:
            p["P"] = p["P"] @ B.T + offset
            if p["inside"] is not None:
                p["inside"] = B @ np.asarray(p["inside"], float) + offset


def at(build, offset, yaw=0.0, *args):
    n = len(D.M.patches)
    build(at.bone, *args)
    shift(n, np.asarray(offset, float), rot("y", yaw))


# --- Murs ronds --------------------------------------------------------------------------------------------------
def round_wall(bone, r0, r1, y0, h, top=None, inner=False, nu=28, nv=8, c=(0, 0), arc=(0.0, 1.0), rough=0.035, kind="pierre", key="mur_pierre"):
    """Mur circulaire de rayon r0 en bas à r1 en haut ; `top(u)` : hauteur variable (ruine)."""
    beam.n += 1
    n = beam.n
    turn = TAU * (arc[1] - arc[0])
    us, pu = _repeat(turn * (r0 + r1) / 2 / 3.6, nu)
    vs, pv = _repeat(h / 3.0, nv)

    def f(u, v):
        a = (arc[0] + (arc[1] - arc[0]) * u) * TAU
        hh = h * v if top is None else np.minimum(h * v, top(u))
        r = r0 + (r1 - r0) * hh / h
        r = r + rough * noise(np.stack([np.cos(a) * 3 + n, hh * 1.7, np.sin(a) * 3], -1), 1.0, 4)
        return np.stack([c[0] + np.cos(a) * r, y0 + hh, c[1] + np.sin(a) * r], -1)
    add(bone, f"mur_rond_{n}", f, 0, 0, masonry(C["hamlet_stone"]), closed=False, us=us, vs=vs, place=(pu, pv), share=key, px=(448, 384), mesh="murs", inside=(c[0], y0 + h / 2, c[1]))
    if inner:
        D.M.patches[-1]["flip"] = True


def broken_wall(bone, a, b, h, top, y=-0.3, nu=22, nv=6, rough=0.05):
    """Pan de mur droit au sommet écroulé, les deux faces et la crête : les lits de pierre restent d'aplomb."""
    for z, flip in ((-0.27, False), (0.27, True)):
        beam.n += 1
        n = beam.n
        us, pu = _repeat((b - a) / 3.6, nu)
        vs, pv = _repeat(h / 3.0, nv)

        def f(u, v, z=z, n=n):
            hh = np.minimum(h * v, top(u) - y - 0.30)
            return np.stack([a + (b - a) * u, y + hh, z + rough * noise(np.stack([u * 7 + n, hh * 1.5, u * 0], -1), 1.0, 3)], -1)
        add(bone, f"pan_{n}", f, 0, 0, masonry(C["hamlet_stone"]), closed=False, us=us, vs=vs, place=(pu, pv), share="mur_pierre", px=(448, 384), mesh="murs", inside=((a + b) / 2, 0, -z * 9))
    add(bone, "crete", lambda u, v: np.stack([a + (b - a) * u, top(u) - 0.30 + 0.03 * np.sin(v * math.pi), -0.28 + 0.56 * v], -1), nu * 2, 2, masonry(C["hamlet_stone"] * 0.9, 30, 1, 5), closed=False, share="crete", px=(320, 32), mesh="murs", inside=((a + b) / 2, -9, 0))


def cone(bone, r, y0, y1, kind="ardoise", c=(0, 0), nu=20, laps=7, sag=0.05):
    paint, thick = ROOFS[kind]
    vs = [0, 0.03] + [0.03 + 0.97 * (k + e) / laps for k in range(laps) for e in (0.93, 1.0)]
    us, pu = _repeat(max(1.0, r * TAU / 3.6), nu)

    def f(u, v):
        a = u * TAU
        t = np.clip((v - 0.03) / 0.97, 0, 1)
        lap = 1 - (t * laps - 1e-6) % 1.0
        rr = r * (1 - t) * (1 - sag * np.sin(t * math.pi)) + thick * (0.4 + 0.8 * lap) * (1 - 0.85 * t)
        y = y0 + (y1 - y0) * t - np.where(v < 0.02, 0.10, 0)
        return np.stack([c[0] + np.cos(a) * rr, y, c[1] + np.sin(a) * rr], -1)
    add(bone, f"cone_{beam.n}", f, 0, 0, paint(), closed=False, us=us, vs=vs, place=(pu, vs), share="toit_" + kind, px=(448, 384), mesh="toit", inside=(c[0], y0, c[1]))
    add(bone, f"dessous_{beam.n}", lambda u, v: np.stack([c[0] + np.cos(u * TAU) * r * v, u * 0 + y0 - 0.06, c[1] + np.sin(u * TAU) * r * v], -1), nu, 1, wood_rect(TINTS["fonce"], 2), closed=False, share="bois_fonce_0", px=(64, 320), mesh="toit", inside=(c[0], y1, c[1]))


# --- Constructions -----------------------------------------------------------------------------------------------
def stone_house(bone):
    """Maison de pêcheur en pierre, 5,6 × 4,4 m, murs de 2,5 m ; mêmes cotes de fenêtre que les maisons du hameau."""
    hw, hd, base, wh = 2.8, 2.2, 0.25, 2.5
    top, rise = base + wh, 2.3
    footing(bone, hw + 0.14, hd + 0.14, -0.55, base)
    box_walls(bone, hw, hd, wh, "pierre", base, nu=8, nv=4, rough=0.03)
    gables(bone, hw, hd, top, rise, "pierre")
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(6):
                w = 0.28 if k % 2 else 0.42
                ashlar(bone, (sx * (hw + 0.05 - w), base + 0.21 + 0.42 * k, sz * (hd - 0.05)), (sx * (hw + 0.05), base + 0.21 + 0.42 * k, sz * (hd - 0.05)), 0.24, 0.39)
    gable_roof(bone, hw, hd, top, top + rise, 0.30, 0.42, "ardoise", 0.05)
    P = frame_of((-0.38 * hw, base, -hd - 0.04), FRONT)
    door(bone, P, 0.92, 1.9, "bois", paint="bleu", framed=False)
    for s in (-1, 1):
        for k in range(4):
            ashlar(bone, P(s * 0.60, 0.02 + 0.49 * k, 0.04), P(s * 0.60, 0.48 + 0.49 * k, 0.04), 0.20, 0.22 + 0.06 * (k % 2), up=(1, 0, 0))
    ashlar(bone, P(-0.80, 2.08, 0.05), P(0.80, 2.08, 0.05), 0.22, 0.28)
    ashlar(bone, P(-0.70, -0.09, 0.34), P(0.70, -0.09, 0.34), 0.48, 0.18)
    for (o, f, ww, hh, lit) in (((0.42 * hw, base + 0.62 * wh, -hd - 0.11), FRONT, 0.7, 0.6, True), ((-hw - 0.11, base + 0.62 * wh, 0), LEFT, 0.6, 0.55, False), ((0, base + 0.62 * wh, hd + 0.11), BACK, 0.6, 0.55, False)):
        Q = frame_of(o, f)
        if not lit:
            dark_panel(bone, lambda x, y, z=0.0, Q=Q, hh=hh: Q(x, y - hh / 2, z + 0.02), ww, hh)
        window(bone, Q, ww, hh, "bois", shutters="bleu")
        ashlar(bone, Q(-ww / 2 - 0.22, hh / 2 + 0.20, 0.03), Q(ww / 2 + 0.22, hh / 2 + 0.20, 0.03), 0.16, 0.20)
    c = v3(hw - 0.45, 0, 0.2)
    stack(bone, c + [0, top + 0.6, 0], c + [0, top + rise + 0.95, 0], 0.34, nv=3)
    ashlar(bone, c + [-0.44, top + rise + 1.0, 0], c + [0.44, top + rise + 1.0, 0], 0.86, 0.13)
    turned(bone, np.array([(0.19, 0), (0.16, 0.2), (0.14, 0.3), (0.10, 0.3), (0.10, 0.02)]), c + [0, top + rise + 1.05, 0], lambda u, v, P: mul(lerp(C["accent"], WOOD, 0.45) * 0.62, 0.9 + 0.2 * v), "terre", 12, (96, 64))
    # Appentis à bois contre le pignon droit.
    for z in (-1.5, 1.6):
        post(bone, (hw + 1.75, -0.2, z), (hw + 1.75, 1.75, z), 0.075, "fonce", 0.06)
        beam(bone, (hw + 0.02, 2.28, z), (hw + 1.95, 1.68, z), 0.10, 0.12, "fonce")
    beam(bone, (hw + 1.75, 1.74, -1.75), (hw + 1.75, 1.74, 1.85), 0.11, 0.12, "fonce")
    slope(bone, (hw + 2.0, 1.68, 1.95), (hw + 2.0, 1.68, -1.85), (hw + 0.02, 2.40, -1.85), (hw + 0.02, 2.40, 1.95), "bardeau", 0.05, 10, rows_=5, inside=(hw + 1, 0, 0))
    for r in range(4):
        for k in range(8 - r % 2):
            split_log(bone, (hw + 0.35, 0.13 + 0.215 * r, -1.15 + 0.27 * k + 0.13 * (r % 2)), (hw + 1.35, 0.13 + 0.215 * r + U(-0.01, 0.01), -1.15 + 0.27 * k + 0.13 * (r % 2)), U(0.105, 0.125), k + r * 9)
    # Banc de pierre et filet pendu près de la porte.
    ashlar(bone, (0.35, 0.42, -hd - 0.42), (1.95, 0.42, -hd - 0.42), 0.36, 0.13)
    for x in (0.60, 1.70):
        ashlar(bone, (x, 0.17, -hd - 0.56), (x, 0.17, -hd - 0.28), 0.24, 0.38)


def shed(bone):
    """Remise de planches, 3,2 × 2,4 m, porte entrouverte, outils contre le mur."""
    hw, hd = 1.6, 1.2
    for k in range(4):
        beam(bone, (-hw - 0.05, 0.02, -0.9 + 0.6 * k), (hw + 0.05, 0.02, -0.9 + 0.6 * k), 0.56, 0.10, "fonce")
    hi, lo = 2.45, 1.95
    for s, h in ((-1, hi), (1, lo)):
        for k in range(8):
            x = -hw + 0.2 + 0.4 * k
            if s < 0 and 1 <= k <= 2:
                continue
            beam(bone, (x, 0.03, s * hd), (x + U(-0.015, 0.015), h + U(-0.03, 0.02), s * hd), 0.05, 0.385, ("charpente", "gris", "fonce")[k % 3], up=(1, 0, 0))
    for s in (-1, 1):
        for k in range(6):
            z = -hd + 0.2 + 0.4 * k
            beam(bone, (s * hw, 0.03, z), (s * hw, hi + (lo - hi) * (z + hd) / (2 * hd), z), 0.385, 0.05, ("gris", "charpente", "fonce")[k % 3], up=(1, 0, 0))
        for z in (-hd, hd):
            post(bone, (s * hw, -0.2, z), (s * hw, hi if z < 0 else lo, z), 0.075, "noir", 0.065)
    P = frame_of((-1.0, 0.05, -hd - 0.02), FRONT)
    door(bone, lambda x, y, z=0.0: P(-x, y, z), 0.80, 1.95, "gris", ajar=0.6, n=4, framed=False)
    beam(bone, (-hw, 2.05, -hd - 0.03), (hw, 2.05, -hd - 0.03), 0.06, 0.12, "noir")
    slope(bone, (-hw - 0.28, lo - 0.03, hd + 0.32), (hw + 0.28, lo - 0.03, hd + 0.32), (hw + 0.28, hi + 0.12, -hd - 0.40), (-hw - 0.28, hi + 0.12, -hd - 0.40), "bardeau", 0.06, 10, rows_=6, inside=(0, 0, 0))
    beam(bone, (-hw - 0.28, hi + 0.10, -hd - 0.41), (hw + 0.28, hi + 0.10, -hd - 0.41), 0.05, 0.14, "noir")
    for k, x in enumerate((0.35, 0.62, 0.90)):                                                       # râteau, bêche, fourche
        post(bone, (x, 0.02, -hd - 0.34), (x + 0.05, 1.62, -hd - 0.08), 0.017, "clair", nu=6)
        if k == 1:
            iron_bar(bone, (x - 0.002, 0.30, -hd - 0.295), (x, 0.02, -hd - 0.335), 0.012, 0.19, up=(1, 0, 0))
        else:
            iron_bar(bone, (x - 0.16, 0.10, -hd - 0.33), (x + 0.16, 0.10, -hd - 0.33), 0.02, 0.02)
            for j in range(5):
                iron_rod(bone, [(x - 0.15 + 0.075 * j, 0.10, -hd - 0.33), (x - 0.15 + 0.075 * j, 0.01, -hd - (0.40 if k else 0.36))], 0.006, nu=4, nv=2)
    ring(bone, (1.25, 1.35, -hd - 0.06), 0.16, 0.014, (1, 0, 0), (0, 1, 0))


def henhouse(bone):
    """Poulailler sur pilotis, échelle à poules."""
    for x in (-0.65, 0.65):
        for z in (-0.45, 0.45):
            post(bone, (x, -0.2, z), (x, 0.62, z), 0.055, "fonce")
    for k in range(4):
        beam(bone, (-0.78, 0.60, -0.42 + 0.28 * k), (0.78, 0.60, -0.42 + 0.28 * k), 0.27, 0.06, "gris")
    for s in (-1, 1):
        for k in range(3):
            beam(bone, (-0.70, 0.76 + 0.22 * k, s * 0.50), (0.70, 0.76 + 0.22 * k, s * 0.50), 0.04, 0.215, "charpente" if k % 2 else "gris")
            beam(bone, (s * 0.70, 0.76 + 0.22 * k, -0.48), (s * 0.70, 0.76 + 0.22 * k, 0.48), 0.04, 0.215, "gris" if k % 2 else "charpente")
        beam(bone, (s * 0.70, 1.38, -0.30), (s * 0.70, 1.38, 0.30), 0.04, 0.18, "gris")
        beam(bone, (s * 0.70, 1.55, -0.14), (s * 0.70, 1.55, 0.14), 0.04, 0.16, "gris")
    dark_panel(bone, lambda x, y, z=0.0: frame_of((-0.2, 0.68, -0.53), FRONT)(x, y, z), 0.34, 0.42)
    gable_roof(bone, 0.74, 0.54, 1.28, 1.78, 0.14, 0.14, "chaume", 0.02, verge=False)
    for s in (-1, 1):
        beam(bone, (-0.2 + s * 0.13, 0.02, -1.45), (-0.2 + s * 0.13, 0.64, -0.55), 0.04, 0.05, "gris")
    for k in range(6):
        t = (k + 0.5) / 6
        beam(bone, (-0.36, 0.05 + 0.60 * t, -1.45 + 0.90 * t), (-0.04, 0.05 + 0.60 * t, -1.45 + 0.90 * t), 0.04, 0.03, "clair")


def dovecote(bone):
    """Pigeonnier rond, 5,6 m, rangs de trous sous le toit."""
    round_wall(bone, 1.45, 1.25, -0.4, 4.4, nu=24, nv=7)
    for y, r in ((2.75, 1.36), (3.95, 1.30)):
        t = np.linspace(0, TAU, 17)
        add(bone, f"bandeau_{y}", tube(np.stack([np.cos(t) * (r + 0.02), t * 0 + y, np.sin(t) * (r + 0.02)], -1), [0.07, 0.07], [0.06, 0.06], power=4.0), 8, 24, lambda u, v, P: masonry(C["hamlet_stone"], 20, 1, 3)(v, u, P), share="bandeau", px=(192, 48), mesh="pierre")
    for ring_ in range(2):
        for k in range(9):
            a = TAU * (k + 0.5 * ring_) / 9
            o = v3(math.cos(a), 0, math.sin(a))
            P = frame_of(o * 1.30 + [0, 3.08 + 0.42 * ring_, 0], (o[0], o[2]))
            dark_panel(bone, lambda x, y, z=0.0, P=P: P(x, y, z + 0.03), 0.17, 0.22)
            ashlar(bone, P(-0.14, -0.03, 0.08), P(0.14, -0.03, 0.08), 0.16, 0.045)
    cone(bone, 1.72, 4.02, 5.75, "ardoise", laps=6)
    post(bone, (0, 5.6, 0), (0, 6.35, 0), 0.030, "noir", 0.015, nu=6)
    fish(bone, (0, 6.28, 0), 0.52, (1, 0, 0.2), (0, 1, 0), C["fisher_brass"] * 0.55, "girouette", 0.10)
    P = frame_of((0, 0, -1.43), FRONT)
    door(bone, P, 0.72, 1.55, "fonce", n=4)


def bread_oven(bone):
    """Four à pain : dôme de pierre sous un petit auvent."""
    f, d = D.disc([(1.28, -0.2), (1.30, 0.35), (1.22, 0.75), (0.95, 1.25), (0.55, 1.55), (0, 1.66)])
    g = plaster(lerp(C["hamlet_plaster"], C["hamlet_soil"], 0.35), 3)
    add(bone, "dome", lambda u, v: f(u, v) * (1 + 0.025 * noise(np.stack([np.cos(u * TAU) * 3, v * 6, np.sin(u * TAU) * 3], -1), 1.0, 3))[..., None] + [0, 0, 0.45], 24, 0, g, vs=d, share="four", px=(320, 160), mesh="murs")
    ashlar(bone, (-1.15, 0.30, -0.85), (1.15, 0.30, -0.85), 0.62, 0.82)
    ashlar(bone, (-1.22, 0.76, -0.88), (1.22, 0.76, -0.88), 0.74, 0.11)
    P = frame_of((0, 0.82, -0.80), FRONT)
    dark_panel(bone, lambda x, y, z=0.0: P(x, y, z + 0.02), 0.66, 0.44)
    for k in range(7):
        a0, a1 = math.pi * k / 7, math.pi * (k + 0.92) / 7
        ashlar(bone, P(math.cos(a0) * 0.42, math.sin(a0) * 0.52, 0.0), P(math.cos(a1) * 0.42, math.sin(a1) * 0.52, 0.0), 0.34, 0.19, up=(math.cos(a0) * -1, 1.0, 0))
    for s in (-1, 1):
        post(bone, (s * 1.15, 0.78, -1.10), (s * 1.18, 2.12, -1.12), 0.065, "charpente")
        beam(bone, (s * 1.18, 2.12, -1.35), (s * 1.18, 2.12, 0.5), 0.09, 0.10, "charpente")
    gable_roof(bone, 1.25, 0.95, 2.14, 2.85, 0.16, 0.18, "bardeau", 0.03, center=(0, -0.42), verge=False)
    stack(bone, (0.55, 1.2, 0.35), (0.55, 3.15, 0.35), 0.20, nv=3)
    for k in range(6):
        split_log(bone, (-0.95 + 0.26 * (k % 3) + 0.12 * (k // 3), 0.10 + 0.19 * (k // 3), -1.75), (-0.95 + 0.26 * (k % 3) + 0.12 * (k // 3), 0.10 + 0.19 * (k // 3), -1.22), 0.10, k)
    post(bone, (0.78, 0.0, -1.28), (0.95, 1.75, -1.16), 0.018, "clair", nu=6)
    beam(bone, (0.945, 1.70, -1.165), (0.975, 2.08, -1.14), 0.24, 0.02, "clair", up=(0, 0, 1))


def windmill(bone):
    """Moulin à vent, 9 m : tour de pierre, calotte de bardeaux ; l'arbre des ailes est en (0, 6,75, -2,15)."""
    round_wall(bone, 2.45, 1.70, -0.8, 7.4, nu=30, nv=10)
    for y, r in ((0.0, 2.44), (6.55, 1.76)):
        t = np.linspace(0, TAU, 17)
        add(bone, f"bandeau_{y}", tube(np.stack([np.cos(t) * r, t * 0 + y, np.sin(t) * r], -1), [0.12, 0.12], [0.09, 0.09], power=4.0), 8, 26, lambda u, v, P: masonry(C["hamlet_stone"], 20, 1, 3)(v, u, P), share="bandeau", px=(192, 48), mesh="pierre")
    cone(bone, 1.98, 6.62, 9.0, "bardeau", laps=8, nu=22, sag=-0.55)
    P = frame_of((0, -0.1, -2.42), FRONT)
    dark_panel(bone, lambda x, y, z=0.0: P(x, y, z + 0.10), 1.0, 2.0)
    door(bone, lambda x, y, z=0.0: P(-0.5 + (x + 0.5) * 0.45, y, 0.12 + (x + 0.5) * 0.88 + z), 1.0, 2.0, "fonce", framed=False)
    for s in (-1, 1):
        for k in range(4):
            ashlar(bone, P(s * 0.64, 0.02 + 0.52 * k, 0.05), P(s * 0.64, 0.50 + 0.52 * k, 0.05), 0.30, 0.26, up=(1, 0, 0))
    ashlar(bone, P(-0.85, 2.18, 0.05), P(0.85, 2.18, 0.05), 0.34, 0.30)
    for y, a in ((3.1, -0.5), (4.6, 0.55), (3.6, 2.6), (5.2, 4.0)):
        r = 2.45 - 0.75 * (y + 0.8) / 7.4
        o = v3(math.sin(a), 0, -math.cos(a))
        Q = frame_of(o * (r - 0.02) + [0, y, 0], (o[0], o[2]))
        dark_panel(bone, lambda x, yy, z=0.0, Q=Q: Q(x, yy, z + 0.05), 0.46, 0.62)
        ashlar(bone, Q(-0.36, -0.06, 0.08), Q(0.36, -0.06, 0.08), 0.24, 0.12)
        ashlar(bone, Q(-0.36, 0.70, 0.06), Q(0.36, 0.70, 0.06), 0.22, 0.16)
    post(bone, (0, 6.95, 0.6), (0, 6.75, -2.05), 0.17, "fonce", 0.15)
    for k in range(6):
        rubble(bone, (math.cos(k * 1.1 + 0.6) * 2.8, 0.05, math.sin(k * 1.1 + 0.6) * 2.75), (0.28, 0.17, 0.24), k)
    beam(bone, (1.2, 6.5, 1.5), (2.6, 0.1, 4.3), 0.16, 0.16, "gris")                                     # queue d'orientation
    beam(bone, (-1.2, 6.5, 1.5), (2.5, 0.35, 4.1), 0.12, 0.12, "gris")


def windmill_sails(bone):
    """Quatre ailes en treillis, toiles déchirées ; origine au moyeu, dans le plan XY."""
    turned(bone, np.array([(0, -0.30), (0.12, -0.28), (0.22, -0.10), (0.22, 0.16), (0.12, 0.22), (0, 0.22)]), (0, 0, 0), staves(TINTS["fonce"], 9), "moyeu", 12, (64, 64), basis=rot("x", -math.pi / 2))
    for q in range(4):
        B = rot("z", TAU * q / 4 + 0.3)
        L = lambda x, y, z=0.0: B @ v3(x, y, z - 0.10)
        side, up = B @ v3(1, 0, 0), B @ v3(0, 1, 0)
        beam(bone, L(0, 0.1), L(0, 4.9), 0.13, 0.13, "fonce", up=side)
        broken = q == 2
        end = 3.3 if broken else 4.75
        beam(bone, L(0.95, 1.05, 0.10), L(0.95, end, 0.02), 0.05, 0.06, "gris", up=side)
        beam(bone, L(0.48, 1.05, 0.05), L(0.48, end, 0.0), 0.04, 0.045, "gris", up=side)
        for k in range(10):
            y = 1.10 + 0.40 * k
            if y > end or (q == 1 and k in (6, 7)):
                continue
            beam(bone, L(-0.10, y, 0.0), L(0.98, y + 0.02, 0.10 - 0.008 * k), 0.035, 0.045, "gris", up=up)
        rng = [(1.15, 4.5), (1.15, 2.9), (1.2, 2.2), (2.3, 4.6)][q]
        canvas = lerp(C["folk_sack"], C["folk_bone"], 0.45)

        def f(u, v, rng=rng, q=q):
            y = rng[0] + (rng[1] - rng[0]) * v
            x = 0.04 + 0.90 * u - 0.30 * smooth(0.8, 1.0, v) * np.abs(noise(np.stack([u * 0 + q, v * 0 + 1, u * 5], -1), 1.0, 3)) * u
            y = y - 0.35 * np.abs(noise(np.stack([u * 5 + q * 3, u * 0, u * 0], -1), 1.0, 7)) * smooth(0.75, 1.0, v)
            return (np.stack([x, y, -0.16 + 0.09 * u + 0.05 * np.sin(v * 9 + q) * np.sin(u * math.pi)], -1)) @ B.T
        add(bone, f"toile_{q}", f, 8, 12, cloth(canvas), closed=False, share="toile_moulin", px=(128, 128), mesh="toile", inside=B @ v3(0.5, 2.5, 5))


def ruined_tower(bone):
    """Tour de guet éventrée, 6 m d'un côté, 1,5 m de l'autre."""
    top = lambda u: 2.2 + 4.0 * smooth(0.10, 0.42, np.abs(((u + 0.25) % 1.0) - 0.5) * -1 + 0.5) + 0.55 * noise(np.stack([u * 16, u * 0, u * 0], -1), 1.0, 5) + 0.25 * np.sign(np.sin(u * 95))
    round_wall(bone, 2.45, 2.25, -0.5, 7.0, top, nu=52, nv=9)
    round_wall(bone, 1.85, 1.75, -0.5, 7.0, lambda u: top(u) - 0.05, True, nu=52, nv=9)
    add(bone, "crete", lambda u, v: np.stack([np.cos(u * TAU) * (1.80 + 0.55 * v), np.minimum(top(u), 7.0) - 0.52 + 0.05 * np.sin(v * math.pi), np.sin(u * TAU) * (1.80 + 0.55 * v)], -1), 52, 2, masonry(C["hamlet_stone"] * 0.9, 30, 1, 5), closed=False, share="crete", px=(320, 32), mesh="murs", inside=(0, -20, 0))
    P = frame_of((0, -0.05, -2.42), FRONT)
    dark_panel(bone, lambda x, y, z=0.0: P(x, y, z + 0.08), 0.95, 1.85)
    for k in range(7):
        a0, a1 = math.pi * k / 7, math.pi * (k + 0.92) / 7
        ashlar(bone, P(math.cos(a0) * 0.60, 1.45 + math.sin(a0) * 0.60, 0.06), P(math.cos(a1) * 0.60, 1.45 + math.sin(a1) * 0.60, 0.06), 0.30, 0.26, up=(math.cos(a0) * -1, 1.0, 0))
    for s in (-1, 1):
        for k in range(3):
            ashlar(bone, P(s * 0.62, 0.02 + 0.48 * k, 0.05), P(s * 0.62, 0.46 + 0.48 * k, 0.05), 0.28, 0.26, up=(1, 0, 0))
    for k in range(18):                                                                               # éboulis
        a = U(-0.7, 0.9)
        r = U(2.4, 4.6)
        rubble(bone, (math.sin(a) * -r, 0.05, math.cos(a) * r * 0.9), v3(1, 0.68, 0.85) * U(0.14, 0.42), k)
    beam(bone, (-1.5, 3.1, -1.0), (1.2, 2.2, 1.6), 0.18, 0.18, "charpente")
    beam(bone, (-1.7, 3.2, 0.0), (0.6, 0.1, 1.9), 0.16, 0.16, "charpente")


def _pointed(P, r, h):
    """Points d'un arc brisé de demi-largeur r, flèche h, au-dessus de P(0, 0)."""
    t = np.linspace(0, 1, 8)
    left = [(-r + (r * 1.0) * (1 - math.cos(a * math.pi / 2)) ** 1.15, h * math.sin(a * math.pi / 2)) for a in t]
    return left + [(-x, y) for x, y in left[::-1][1:]]


def ruined_arch(bone):
    """Arche d'une abbaye disparue, 6 m : deux piles, un arc brisé, un pan de mur."""
    for s in (-1, 1):
        stack(bone, (s * 1.75, -0.4, 0), (s * 1.70, 3.2, 0), 0.52, 0.48, nv=5, rough=0.05)
        ashlar(bone, (s * 1.72 - 0.64, 3.24, 0), (s * 1.72 + 0.64, 3.24, 0), 1.16, 0.18)
        ashlar(bone, (s * 1.75 - 0.68, 0.12, 0), (s * 1.75 + 0.68, 0.12, 0), 1.24, 0.30)
    pts = _pointed(None, 1.75, 2.35)
    for k in range(len(pts) - 1):
        if k == 9:
            continue
        a, b = v3(pts[k][0], 3.35 + pts[k][1], 0), v3(pts[k + 1][0], 3.35 + pts[k + 1][1], 0)
        m = (a + b) / 2 - [0, 3.0, 0]
        ashlar(bone, a, b, 0.72, 0.52, up=m / np.linalg.norm(m))
        ashlar(bone, a * [1.14, 1, 1] + [0, 0.42, 0], b * [1.14, 1, 1] + [0, 0.42, 0], 0.86, 0.16, up=m / np.linalg.norm(m))
    jag = lambda u: 5.4 - 3.9 * u + 0.5 * noise(np.stack([u * 11, u * 0, u * 0], -1), 1.0, 5) + 0.22 * np.sign(np.sin(u * 40))
    broken_wall(bone, 2.1, 5.6, 6.0, jag, nu=44, nv=12)
    ashlar(bone, (5.55, -0.1, -0.30), (5.55, -0.1, 0.30), 0.5, 0.7)
    for k in range(13):
        rubble(bone, (U(-3.0, 5.2), 0.05, U(-1.6, 1.6)), v3(1, 0.7, 0.85) * U(0.13, 0.36), k)


def ruined_wall(bone, k):
    """Pan de mur écroulé de 3,4 m, percé d'une fenêtre (variante 1)."""
    jag = lambda u: np.where(True, (2.5 - 1.7 * u if k == 0 else 1.2 + 1.7 * np.exp(-((u - 0.45) * 3.0) ** 2)) + 0.35 * noise(np.stack([u * 10 + k * 5, u * 0, u * 0], -1), 1.0, 5) + 0.14 * np.sign(np.sin(u * 37 + k)), 0)
    broken_wall(bone, -1.7, 1.7, 3.6, jag, nu=44, nv=10)
    for s in (-1, 1):
        h = float(jag(np.array([0.0 if s < 0 else 1.0]))[0])
        for j in range(max(1, int(h / 0.42))):
            ashlar(bone, (s * 1.68, -0.08 + 0.42 * j, -0.28), (s * 1.68, -0.08 + 0.42 * j, 0.28), 0.34 + 0.12 * (j % 2), 0.40)
    if k:
        for z in (-0.30, 0.30):
            P = frame_of((-0.15, 0.95, z), (0, 1 if z > 0 else -1))
            dark_panel(bone, lambda x, y, q=0.0, P=P: P(x, y, q + 0.03), 0.55, 0.85)
            for s in (-1, 1):
                ashlar(bone, P(s * 0.34, 0, 0.03), P(s * 0.34, 0.85, 0.03), 0.14, 0.15, up=(1, 0, 0))
            ashlar(bone, P(-0.46, -0.06, 0.05), P(0.46, -0.06, 0.05), 0.18, 0.13)
            ashlar(bone, P(-0.44, 0.92, 0.04), P(0.44, 0.92, 0.04), 0.16, 0.16)
    for j in range(8):
        rubble(bone, (U(-1.2, 2.2), 0.04, U(-0.9, 0.9)), v3(1, 0.7, 0.85) * U(0.10, 0.27), j)


def net_hut(bone):
    """Cabane à filets, haute et noire, 2,3 × 2,3 × 5,2 m."""
    hw = 1.15
    for s in (-1, 1):
        for k in range(6):
            x = -hw + 0.19 + 0.385 * k
            for a, b, up in (((x, -0.15, s * hw), (x + U(-0.01, 0.01), 4.0, s * hw), (1, 0, 0)), ((s * hw, -0.15, x), (s * hw, 4.0, x), (0, 0, 1))):
                if s < 0 and up[0] == 1 and k in (2, 3):
                    beam(bone, v3(*a) + [0, 2.35, 0], b, 0.05, 0.372, "noir", up=up)
                    continue
                beam(bone, a, b, 0.05, 0.372, ("noir", "noir", "fonce")[(k + (s > 0)) % 3], up=up)
        for z in (-hw, hw):
            post(bone, (s * hw, -0.3, z), (s * hw, 4.0, z), 0.075, "noir")
    gables(bone, hw + 0.01, hw + 0.01, 3.98, 1.15, "planches_noires", "z")
    gable_roof(bone, hw, hw, 3.95, 5.12, 0.18, 0.22, "bardeau", 0.02, "z", verge=False)
    P = frame_of((0.0, 0.0, -hw - 0.02), FRONT)
    door(bone, P, 0.74, 2.05, "fonce", n=4, paint="rouge")
    Q = frame_of((0.0, 3.0, -hw - 0.03), FRONT)
    door(bone, Q, 0.70, 0.90, "noir", n=4, framed=False)
    beam(bone, (0, 4.55, -hw - 0.75), (0, 4.55, -hw + 0.3), 0.10, 0.12, "noir")
    rope(bone, [(0, 4.50, -hw - 0.66), (0.02, 3.0, -hw - 0.68), (0.03, 1.4, -hw - 0.66)], 0.014, 10)
    iron_rod(bone, [(0.03, 1.42, -hw - 0.66), (0.03, 1.25, -hw - 0.66), (0.10, 1.17, -hw - 0.66), (0.15, 1.25, -hw - 0.66)], 0.014, nu=5, nv=6)
    fishing_net(bone, (hw + 0.10, 2.9, -0.75), (hw + 0.10, 2.9, 0.75), 1.9, (0.13, 0, 0))
    for k in range(3):
        z = -0.6 + 0.6 * k
        turned(bone, np.array([(0, -0.07), (0.05, -0.055), (0.075, 0), (0.05, 0.055), (0, 0.07)]), (hw + 0.26, 1.02, z), staves(PAINTS["rouge" if k % 2 else "creme"], 4), f"bouee_{k % 2}", 10, (48, 32))


def fishing_net(bone, a, b, drop, out, cols=9, lines=9):
    """Filet pendu entre a et b."""
    a, b, out = (np.asarray(q, float) for q in (a, b, out))
    pt = lambda c, r: a + (b - a) * (c / cols) - v3(0, drop * r / lines + 0.10 * math.sin(c / cols * math.pi) * (0.4 + r / lines) + 0.05 * math.sin(c * 2.2) * r / lines, 0) + out * (r / lines) * (1 + 0.35 * math.sin(c * 1.7 + r * 0.5))
    for r in range(lines + 1):
        rope(bone, [pt(c, r) for c in range(cols + 1)], 0.005 if r else 0.012, 9)
    for c in range(cols + 1):
        rope(bone, [pt(c, r) for r in range(lines + 1)], 0.005, 6)


# --- Clôtures (2 m le long de X, étirées par le jeu) -----------------------------------------------------------------
def pickets(bone):
    for y in (0.32, 0.78):
        beam(bone, (-1.0, y, 0.03), (1.0, y, 0.03), 0.04, 0.075, "gris")
    for k in range(9):
        x = -0.90 + 0.225 * k
        h = 1.02 + 0.05 * math.sin(k * 2.7)
        beam(bone, (x, -0.10, -0.01), (x + U(-0.012, 0.012), h, -0.012 + U(-0.01, 0.01)), 0.026, 0.115, "gris" if k % 3 else "clair", up=(1, 0, 0))
        beam(bone, (x, h - 0.04, -0.012), (x, h + 0.055, -0.012), 0.024, 0.060, "gris", up=(1, 0, 0))


def wattle(bone):
    """Clayonnage d'osier tressé."""
    for k in range(7):
        x = -0.96 + 0.32 * k
        post(bone, (x, -0.2, 0), (x + U(-0.02, 0.02), 1.0 + U(-0.06, 0.12), U(-0.02, 0.02)), 0.026, "noir", 0.020, nu=6, nv=2)
    twig = D.bark(lerp(C["folk_wood"], C["folk_straw"], 0.35), 0.2, 2.0, 6.0, 5)
    for r in range(13):
        y = 0.05 + 0.068 * r
        s = 1 if r % 2 else -1
        t = np.linspace(-1.0, 1.0, 15)
        beam.n += 1
        add(bone, f"osier_{r}", tube(np.stack([t, y + 0.012 * np.sin(t * 5 + r), s * 0.036 * np.cos((t + 0.96) / 0.32 * math.pi)], -1), [0.020, 0.024, 0.019]), 6, 18, lambda u, v, P: twig(u, v * 3, P * 0 + 1), share="osier", px=(32, 256), mesh="osier")


def garden_gate(bone):
    """Portillon de 1,2 m, entrouvert."""
    for s in (-1, 1):
        post(bone, (s * 0.66, -0.25, 0), (s * 0.66, 1.25, 0), 0.065, "fonce", 0.055)
    n = len(D.M.patches)
    for k in range(5):
        beam(bone, (0.10 + 0.25 * k, 0.12, 0), (0.10 + 0.25 * k, 0.98 + 0.10 * math.sin(k / 4 * math.pi), 0), 0.028, 0.13, "gris", up=(1, 0, 0))
    for y in (0.28, 0.80):
        beam(bone, (0.0, y, 0.03), (1.2, y, 0.03), 0.04, 0.075, "gris")
    beam(bone, (0.04, 0.28, 0.035), (1.14, 0.78, 0.035), 0.035, 0.065, "gris")
    shift(n, v3(-0.60, 0, 0), rot("y", 0.75))


# --- Cour et ferme -----------------------------------------------------------------------------------------------
def wheelbarrow(bone):
    for k in range(3):
        beam(bone, (-0.22 + 0.22 * k, 0.42, -0.42), (-0.22 + 0.22 * k, 0.46, 0.42), 0.215, 0.04, "gris")
    for s in (-1, 1):
        post(bone, (s * 0.12, 0.30, -0.85), (s * 0.34, 0.60, 1.10), 0.030, "fonce")
        beam(bone, (s * 0.36, 0.58, -0.42), (s * 0.38, 0.62, 0.42), 0.035, 0.24, "gris", up=(s * 0.4, 1, 0))
        post(bone, (s * 0.30, 0.46, 0.36), (s * 0.32, -0.02, 0.42), 0.026, "fonce")
    beam(bone, (-0.34, 0.58, -0.44), (0.34, 0.58, -0.44), 0.035, 0.26, "gris")
    wheel(bone, (0, 0.27, -0.82), 0.27, spokes=6)
    iron_rod(bone, [(-0.16, 0.28, -0.82), (0.16, 0.28, -0.82)], 0.014, nv=2)


def ladder(bone):
    """Échelle de 3,2 m, dressée contre un mur situé à z = 0,75."""
    A = lambda s, t: v3(s * (0.24 - 0.04 * t), 3.15 * t, 0.70 * t)
    for s in (-1, 1):
        post(bone, A(s, 0), A(s, 1), 0.032, "gris", 0.026)
    for k in range(9):
        t = (k + 0.7) / 9.6
        post(bone, A(-1.1, t), A(1.1, t), 0.018, "clair", nu=6, nv=1)


def trough(bone):
    """Auge de pierre pleine d'eau noire."""
    for s in (-1, 1):
        ashlar(bone, (-0.80, 0.27, s * 0.27), (0.80, 0.27, s * 0.27), 0.13, 0.52)
        ashlar(bone, (s * 0.74, 0.27, -0.24), (s * 0.74, 0.27, 0.24), 0.13, 0.52)
        ashlar(bone, (s * 0.55, -0.02, -0.28), (s * 0.55, -0.02, 0.28), 0.22, 0.16)
    add(bone, "eau", lambda u, v: np.stack([(u - 0.5) * 1.4, u * 0 + 0.44, (v - 0.5) * 0.46], -1), 1, 1, lambda u, v, P: mul(C["murk_deep"] * 1.1, 0.85 + 0.3 * noise(np.stack([u * 5, v * 4, u * 0], -1), 1.0, 3)), closed=False, share="eau_auge", px=(48, 24), mesh="eau", inside=(0, 0, 0))


def hives(bone):
    """Trois ruches de paille sur un banc."""
    for z in (-0.16, 0.16):
        beam(bone, (-1.15, 0.44, z), (1.15, 0.44, z), 0.30, 0.055, "gris")
    for s in (-1, 1):
        ashlar(bone, (s * 0.85, 0.20, -0.24), (s * 0.85, 0.20, 0.24), 0.26, 0.42)
    straw = lambda u, v, P: mul(C["folk_straw"] * 1.05, 0.62 + 0.55 * np.abs(np.sin(v * math.pi * 9)) + 0.12 * np.sin(u * 160 + v * 30))
    for k in range(3):
        c = (-0.76 + 0.76 * k, 0.47, 0)
        turned(bone, np.array([(0.25, 0), (0.275, 0.09), (0.268, 0.22), (0.225, 0.34), (0.14, 0.44), (0.05, 0.49), (0, 0.49)]) * [1, 1 + 0.06 * (k == 1)], c, straw, "ruche", 18, (160, 160), mesh="ruches")
        dark_panel(bone, frame_of(v3(*c) + [0, 0.02, -0.272], FRONT), 0.09, 0.06)
        post(bone, v3(*c) + [0, 0.46, 0], v3(*c) + [0, 0.62, 0], 0.020, "clair", 0.012, nu=6, nv=1)


def anvil(bone):
    turned(bone, np.array([(0.27, -0.1), (0.25, 0.30), (0.255, 0.52), (0, 0.525)]), (0, 0, 0), D.bark(dark(WOOD, 0.10), 0, 2, 2), "billot", 14, (128, 32))
    iron_bar(bone, (-0.13, 0.56, 0), (0.13, 0.56, 0), 0.22, 0.07)
    iron_bar(bone, (-0.07, 0.64, 0), (0.07, 0.64, 0), 0.11, 0.12)
    iron_bar(bone, (-0.17, 0.745, 0), (0.17, 0.745, 0), 0.15, 0.11)
    iron_rod(bone, [(0.16, 0.76, 0), (0.30, 0.765, 0), (0.42, 0.785, 0)], 0.045, nu=8, nv=4)
    post(bone, (-0.10, 0.82, 0.08), (0.20, 0.84, -0.16), 0.016, "clair", nu=6, nv=1)
    iron_bar(bone, (-0.14, 0.835, 0.04), (-0.05, 0.835, 0.14), 0.07, 0.065)


def barrels(bone):
    at.bone = bone
    at(barrel, (0, 0, 0))
    at(barrel, (0.72, 0, 0.18), 1.0, 0.72, 0.24, 0.30)
    n = len(D.M.patches)
    barrel(bone, 0.80, 0.27, 0.33)
    shift(n, v3(0.40, 0.33, -0.62), rot("y", 0.35) @ rot("z", math.pi / 2))
    bucket(bone, (-0.52, 0, -0.30))


def crates(bone):
    crate(bone, (0, 0, 0), 0.10, 0.85, 0.42, 0.55, True)
    crate(bone, (0.86, 0, 0.12), -0.25, 0.62, 0.36, 0.48)
    crate(bone, (0.06, 0.43, 0.02), -0.18, 0.66, 0.34, 0.46)
    t = np.linspace(0, TAU * 3, 44)
    rope(bone, np.stack([0.86 + np.cos(t) * (0.17 - 0.010 * t / TAU), 0.10 + 0.012 * t, 0.12 + np.sin(t) * (0.14 - 0.010 * t / TAU)], -1), 0.016, 38)
    for k in range(4):
        turned(bone, np.array([(0, -0.045), (0.034, -0.036), (0.048, 0), (0.034, 0.036), (0, 0.045)]), (-0.08 + 0.11 * k, 0.60 + 0.02 * (k % 2), -0.02 + 0.08 * (k % 2)), staves(PAINTS["rouge" if k % 2 else "creme"], 4), f"bouee_{k % 2}", 10, (48, 32))


def sacks(bone):
    for k, (x, y, z, s, a) in enumerate(((0, 0, 0, 1.0, 0), (0.46, 0, 0.10, 0.92, 0.6), (0.20, 0, -0.38, 0.85, 1.2), (0.24, 0.40, 0.02, 0.80, 0.3))):
        B = rot("y", a) @ rot("z", 0.35 if k == 3 else 0.06 * (k - 1))
        f = tube([(0, 0.0, 0), (0.01, 0.16, 0), (0, 0.36, 0), (0, 0.47, 0), (0.02, 0.56, 0)], [0.21, 0.24, 0.20, 0.07, 0.10], [0.17, 0.20, 0.16, 0.06, 0.06], lambda u, v: 0.012 * np.sin(u * TAU * 4 + v * 9) + 0.014 * np.sin(u * TAU * 9) * (v > 0.7), (0.10, 0.03))
        beam.n += 1
        add(bone, f"sac_{k}", lambda u, v, B=B, s=s, o=v3(x, y, z): (f(u, v) * s) @ B.T + o, 16, 0, cloth(C["folk_sack"] * 1.35), vs=rows(9, 0.10, 0.03), share="toile_sac", px=(128, 128), mesh="sacs")


def baskets(bone):
    weave = lambda u, v, P: mul(lerp(C["folk_straw"], WOOD, 0.35) * 1.05, 0.62 + 0.50 * np.abs(np.sin(u * math.pi * 18 + math.pi / 2 * np.floor(v * 12)) * np.sin(v * math.pi * 12)))
    for k, (x, z, s) in enumerate(((0, 0, 1.0), (0.52, 0.12, 0.8), (0.18, -0.46, 0.7))):
        turned(bone, np.array([(0, 0), (0.19, 0), (0.25, 0.16), (0.27, 0.30), (0.285, 0.31), (0.262, 0.315), (0.235, 0.17), (0.18, 0.05), (0, 0.05)]) * s, (x, 0, z), weave, "panier", 16, (160, 96), mesh="paniers")
        t = np.linspace(0, math.pi, 9)
        beam.n += 1
        add(bone, f"anse_{k}", tube(np.stack([x + np.cos(t) * 0.27 * s, 0.29 * s + np.sin(t) * 0.27 * s, z + t * 0], -1), [0.013, 0.013]), 6, 9, weave, share="panier", px=(160, 96), mesh="paniers")
    for k in range(5):
        fish(bone, (0.03 * math.cos(k * 2), 0.24 + 0.02 * k, 0.04 * math.sin(k * 2)), 0.30, (math.cos(k * 1.3), 0.25, math.sin(k * 1.3)), (0, 1, 0.3))


def jars(bone):
    clay = lambda col: (lambda u, v, P: mul(col, 0.82 + 0.14 * np.sin(v * 60) * 0.5 + 0.25 * fbm(np.stack([np.cos(u * TAU) * 2, v * 4, np.sin(u * TAU) * 2], -1), 1.0, 4, 3)))
    brown, grey = lerp(C["accent"], WOOD, 0.50) * 0.66, light(ROCK, 0.02) * 0.85
    for x, z, s, c, key in ((0, 0, 1.0, brown, "jarre_brune"), (0.44, 0.06, 0.74, grey, "jarre_grise"), (0.16, -0.36, 0.55, brown, "jarre_brune")):
        turned(bone, np.array([(0, 0), (0.13, 0), (0.22, 0.18), (0.24, 0.32), (0.19, 0.48), (0.105, 0.56), (0.125, 0.62), (0.10, 0.62), (0.085, 0.54), (0, 0.50)]) * s, (x, 0, z), clay(c), key, 18, (128, 128), mesh="jarres")


def firewood(bone):
    """Long bûcher sous un petit toit, 2,6 m."""
    for x in (-1.3, 1.3):
        for z in (-0.30, 0.30):
            post(bone, (x, -0.2, z), (x, 1.45 + 0.18 * (z < 0), z), 0.05, "fonce")
        beam(bone, (x, 1.62, -0.45), (x, 1.42, 0.45), 0.07, 0.08, "fonce")
    slope(bone, (-1.5, 1.42, 0.55), (1.5, 1.42, 0.55), (1.5, 1.70, -0.55), (-1.5, 1.70, -0.55), "bardeau", 0.04, 8, rows_=4, inside=(0, 0, 0))
    for r in range(5):
        for k in range(10 - r % 2):
            split_log(bone, (-1.12 + 0.248 * k + 0.12 * (r % 2), 0.13 + 0.215 * r, -0.33 + U(-0.04, 0.04)), (-1.12 + 0.248 * k + 0.12 * (r % 2), 0.13 + 0.215 * r, 0.33 + U(-0.04, 0.04)), U(0.100, 0.120), k + r * 7)


def chopping_block(bone):
    turned(bone, np.array([(0.33, -0.1), (0.30, 0.20), (0.31, 0.46), (0, 0.47)]), (0, 0, 0), D.bark(dark(WOOD, 0.10), 0, 2, 2), "billot", 16, (128, 32))
    turned(bone, np.array([(0, 0.475), (0.308, 0.462)]), (0, 0, 0), lambda u, v, P: mul(light(WOOD, 0.24), 0.84 + 0.18 * np.sin(v * 34 + np.sin(u * TAU * 3))), "billot_net", 16, (96, 48))
    axe(bone, (0.42, 0.98, 0.12), (0.06, 0.50, 0.0))
    for k in range(7):
        a = 0.9 * k + 0.3
        c, d = v3(math.cos(a) * 0.72, 0.06, math.sin(a) * 0.66), v3(math.cos(a * 2.3), 0, math.sin(a * 2.3)) * 0.24
        split_log(bone, c - d, c + d + [0, 0.03, 0], U(0.06, 0.095), k)


def log_stack(bone):
    """Troncs débardés, empilés entre des piquets."""
    skin = D.bark(dark(WOOD, 0.14), 0.45, 2.6, 6.0, 7)
    for r, n in enumerate((4, 3, 2)):
        for k in range(n):
            y, z, rr = 0.24 + 0.41 * r, -0.72 + 0.48 * k + 0.24 * r, U(0.21, 0.25)
            a, b = v3(-1.7 + U(-0.15, 0.15), y, z), v3(1.7 + U(-0.15, 0.15), y, z)
            f = tube([a, (a + b) / 2, b], [rr, rr * 0.98, rr * 0.94], disp=lambda u, v: 0.012 * np.sin(u * TAU * 5 + v * 9))
            D.M.add(bone, f"grume_{r}_{k}", f, 12, 6, skin, density=0.45, mesh="buches")
            for e, p in ((0.0, a), (1.0, b)):
                beam.n += 1
                add(bone, f"bout_{beam.n}", lambda u, v, e=e, p=p, f=f: p * (1 - v)[..., None] + f(u, np.full_like(v, e)) * v[..., None], 12, 1, lambda u, v, P: mul(light(WOOD, 0.26), 0.84 + 0.18 * np.sin(v * 26 + np.sin(u * TAU * 2)) - 0.25 * smooth(0.9, 1.0, v)), share="bout_buche", px=(64, 32), mesh="buches", inside=(a + b) / 2)
    for x in (-1.0, 1.0):
        for z in (-1.0, 1.0):
            post(bone, (x, -0.2, z), (x, 0.85, z * 1.05), 0.045, "gris", nu=7, nv=2)


def planks(bone):
    for r in range(5):
        for k in range(4):
            z = -0.33 + 0.22 * k + U(-0.02, 0.02)
            beam(bone, (-1.35 + U(-0.12, 0.12), 0.14 + 0.085 * r, z), (1.35 + U(-0.12, 0.12), 0.14 + 0.085 * r, z), 0.205, 0.05, ("clair", "bois", "gris")[(r + k) % 3])
    for x in (-0.9, 0.0, 0.9):
        beam(bone, (x, 0.05, -0.5), (x, 0.05, 0.5), 0.10, 0.10, "fonce")


def plough(bone):
    beam(bone, (0, 0.42, -1.15), (0, 0.50, 0.55), 0.09, 0.11, "gris")
    for s in (-1, 1):
        post(bone, (s * 0.05, 0.42, 0.40), (s * 0.30, 0.95, 1.25), 0.032, "gris", 0.026)
    beam(bone, (-0.22, 0.72, 0.93), (0.22, 0.72, 0.93), 0.04, 0.05, "gris")
    beam(bone, (0, 0.05, -0.05), (0, 0.46, 0.15), 0.08, 0.12, "fonce", up=(0, 0, 1))
    add(bone, "soc", lambda u, v: np.stack([0.02 + 0.30 * v ** 1.6 * u, 0.02 + 0.34 * u, -0.38 + 0.55 * v + 0.10 * u], -1), 5, 6, METALS["fer"], closed=False, share="metal_fer", px=(64, 128), mesh="fer", inside=(-1, 0.1, 0))
    iron_bar(bone, (0, 0.40, -0.55), (0, 0.02, -0.42), 0.02, 0.06, up=(0, 0, 1))
    wheel(bone, (0, 0.24, -1.05), 0.24, spokes=6)
    for k in range(4):
        ring(bone, (0, 0.44, -1.20 - 0.06 * k), 0.036, 0.009, (0, 0, 1), (1, 0, 0) if k % 2 else (0, 1, 0), nv=8)


def dung_heap(bone):
    g = thatch(lerp(C["hamlet_soil"], C["hamlet_thatch"], 0.45), 6)
    f = D.sphere((0, 0, 0), (1.25, 0.72, 1.0), 0.30, 5, 0.2)
    add(bone, "tas", f, 22, 12, g, share="fumier", px=(192, 128), mesh="foin")
    post(bone, (0.35, 0.40, -0.2), (0.75, 1.75, -0.55), 0.020, "clair", nu=6)
    for k in range(3):
        iron_rod(bone, [(0.35, 0.55, -0.22), (0.27 + 0.08 * k, 0.40, -0.18 - 0.03 * k), (0.22 + 0.08 * k, 0.12, -0.10 - 0.04 * k)], 0.010, nu=5, nv=4)


def sheaves(bone):
    """Moyettes : gerbes dressées les unes contre les autres."""
    for k in range(5):
        a = TAU * k / 5
        o = v3(math.cos(a), 0, math.sin(a))
        f = tube([o * 0.42, o * 0.30 + [0, 0.42, 0], o * 0.17 + [0, 0.72, 0], o * 0.10 + [0, 1.18, 0]], [0.20, 0.16, 0.10, 0.22], disp=lambda u, v: 0.018 * np.sin(u * TAU * 11 + v * 4))
        add(bone, f"gerbe_{k}", f, 14, 7, thatch(C["hamlet_thatch"] * 1.35, 4), share="gerbe", px=(128, 128), mesh="foin")
        t = np.linspace(0, TAU, 9)
        c = o * 0.17 + [0, 0.72, 0]
        rope(bone, c + np.stack([np.cos(t) * 0.112, t * 0, np.sin(t) * 0.112], -1), 0.014, 9)


# --- Chemins -----------------------------------------------------------------------------------------------------
def milestone(bone):
    f = tube([(0, -0.3, 0), (0, 0.35, 0), (0, 0.78, 0)], [0.24, 0.23, 0.19], [0.17, 0.165, 0.14], lambda u, v: 0.012 * noise(np.stack([np.cos(u * TAU) * 3, v * 7, np.sin(u * TAU) * 3], -1), 1.0, 3), (0, 0.22), power=4.0)
    g = D.stone(dark(ROCK, 0.05), 0.9, 31)

    def paint(u, v, P):
        out = g(u, v, P * [1.2, 0.7, 1.2] + [0, -0.2, 0])
        m = np.zeros_like(u)
        for x in (-0.06, 0.0, 0.06):
            m = np.maximum(m, smooth(0.011, 0.005, np.abs(P[..., 0] - x)) * (np.abs(P[..., 1] - 0.48) < 0.10))
        m = np.maximum(m, smooth(0.011, 0.005, np.abs(np.hypot(P[..., 0], P[..., 1] - 0.24) - 0.055)))
        return mix(out, ROCK * 0.30, 0.85 * m * (P[..., 2] < 0))
    D.M.add(bone, "borne", f, 20, 0, paint, vs=rows(10, 0, 0.22), density=1.8, mesh="pierre")
    rubble(bone, (0.22, 0.02, -0.10), (0.11, 0.07, 0.10), 2)


def signpost(bone):
    """Poteau indicateur aux flèches contradictoires."""
    post(bone, (0, -0.3, 0), (0.03, 2.35, 0), 0.072, "gris", 0.055, nv=5)
    for k, (y, a, col) in enumerate(((2.02, 0.35, "creme"), (1.74, 2.5, "sombre"), (1.46, -0.9, "creme"))):
        B = rot("y", a)
        P = lambda x, yy, z=0.0: v3(0.02, y, 0) + B @ v3(x, yy, z - 0.075)
        beam(bone, P(-0.18, 0), P(0.70, 0.01), 0.035, 0.20, "gris", paint=col)
        beam(bone, P(0.66, 0.0), P(0.84, 0.01), 0.033, 0.10, "gris", paint=col)
        for j in range(5):
            iron_bar(bone, P(0.0 + 0.11 * j, -0.05, -0.022), P(0.02 + 0.11 * j, 0.055, -0.022), 0.003, 0.012, up=B @ v3(1, 0, 0))
    for k in range(3):
        rubble(bone, (0.16 * math.cos(k * 2.1), 0.0, 0.15 * math.sin(k * 2.1)), (0.14, 0.10, 0.12), k)


def slabs(bone):
    """Pas de pierre : 3 m le long de Z."""
    g = D.stone(dark(ROCK, 0.02), 0.45, 12)
    for k in range(6):
        beam.n += 1
        s = beam.n
        c = v3(0.12 * math.sin(k * 2.4), 0.0, -1.3 + 0.52 * k)
        add(bone, f"pas_{k}", D.sphere(c, (U(0.30, 0.38), 0.055, U(0.19, 0.23)), 0.22, s, 0.3), 12, 5, lambda u, v, P: g(u, v, np.stack([np.cos(u * TAU) * 0.6, v * 0.4 - 0.15, np.sin(u * TAU) * 0.6], -1)), share="pas_pierre", px=(128, 64), mesh="pierre")


def cobbles(bone):
    """Plaque de pavés, 2,6 m."""
    g = [D.stone(c, 0.35, 14 + k) for k, c in enumerate((dark(ROCK, 0.02), light(ROCK, 0.06), dark(ROCK, 0.12)))]
    n = 0
    for i in range(9):
        for j in range(9):
            x, z = (i - 4 + 0.5 * (j % 2)) * 0.29 + U(-0.03, 0.03), (j - 4) * 0.28 + U(-0.03, 0.03)
            if math.hypot(x, z) > 1.28 + 0.12 * math.sin(math.atan2(z, x) * 5) or U(0, 1) < 0.07:
                continue
            n += 1
            add(bone, f"pave_{n}", D.sphere((x, 0.0, z), (U(0.125, 0.155), 0.045, U(0.115, 0.145)), 0.18, n, 0.2), 8, 3, lambda u, v, P, k=n % 3: g[k](u, v, np.stack([np.cos(u * TAU) * 0.5, v * 0.4 - 0.12, np.sin(u * TAU) * 0.5], -1)), share=f"pave_{n % 3}", px=(64, 32), mesh="pierre", us=np.linspace(0, 1, 9), vs=[0.45, 0.62, 0.8, 1.0])


def table(bone):
    for k in range(3):
        beam(bone, (-0.95, 0.76, -0.24 + 0.24 * k), (0.95, 0.76, -0.24 + 0.24 * k), 0.235, 0.055, "clair" if k % 2 else "bois")
    for s in (-1, 1):
        for q in (-1, 1):
            beam(bone, (s * 0.72, 0.0, q * 0.36), (s * 0.72, 0.73, q * -0.12), 0.07, 0.08, "fonce", up=(1, 0, 0))
        beam(bone, (-0.90, 0.44, s * 0.72), (0.90, 0.44, s * 0.72), 0.24, 0.055, "bois")
        for x in (-0.66, 0.66):
            beam(bone, (x, 0.0, s * 0.72), (x, 0.42, s * 0.72), 0.18, 0.06, "fonce", up=(1, 0, 0))
    turned(bone, np.array([(0, 0), (0.045, 0), (0.05, 0.10), (0.042, 0.105), (0.038, 0.02), (0, 0.02)]), (0.35, 0.79, 0.05), METALS["zinc"], "zinc_tour", 12, (128, 64))
    turned(bone, np.array([(0, 0), (0.075, 0), (0.085, 0.10), (0.05, 0.17), (0.022, 0.22), (0.022, 0.29), (0, 0.29)]), (-0.30, 0.79, -0.06), lambda u, v, P: mix(mul(lerp(C["water_deep"], C["grass"], 0.4) * 0.6, 0.7 + 0.5 * v), v3(0.7, 0.8, 0.75), 0.5 * smooth(0.05, 0.02, np.abs(u - 0.62))), "bouteille", 12, (48, 48), mesh="tourne")


def stone_bench(bone):
    ashlar(bone, (-0.85, 0.44, 0), (0.85, 0.44, 0), 0.42, 0.14)
    for s in (-1, 1):
        ashlar(bone, (s * 0.58, 0.16, -0.17), (s * 0.58, 0.16, 0.17), 0.28, 0.42)


def stone_heap(bone):
    for k in range(22):
        a, r = U(0, TAU), U(0, 0.95) ** 0.7
        rubble(bone, (math.cos(a) * r, 0.42 * (1 - r) + 0.04, math.sin(a) * r * 0.8), v3(1, 0.7, 0.85) * U(0.14, 0.27), k)


# --- Rive --------------------------------------------------------------------------------------------------------
def fish_traps(bone):
    """Nasses d'osier empilées."""
    twig = lambda u, v, P: mul(lerp(C["folk_wood"], C["folk_straw"], 0.45) * 1.1, 0.7 + 0.4 * np.abs(np.sin(v * 30)))
    for n, (o, yaw) in enumerate((((0, 0.27, 0), 0.1), ((0.05, 0.27, 0.62), -0.15), ((0.02, 0.74, 0.30), 0.05), ((1.35, 0.27, 0.2), 1.35))):
        B, o = rot("y", yaw), v3(*o)
        prof = lambda t: np.interp(t, [0, 0.15, 0.55, 0.85, 1.0], [0.20, 0.265, 0.25, 0.15, 0.06])
        for k in range(11):
            a = TAU * k / 11
            t = np.linspace(0, 1, 6)
            beam.n += 1
            add(bone, f"brin_{beam.n}", tube(o + np.stack([(t - 0.5) * 1.10, np.sin(a) * prof(t), np.cos(a) * prof(t)], -1) @ B.T, [0.010, 0.010]), 5, 6, twig, share="brin_nasse", px=(24, 96), mesh="nasses")
        for q in (0.0, 0.18, 0.38, 0.58, 0.78, 0.94):
            t = np.linspace(0, TAU, 13)
            r = float(prof(q)) + 0.006
            beam.n += 1
            add(bone, f"cercle_{beam.n}", tube(o + np.stack([t * 0 + (q - 0.5) * 1.10, np.sin(t) * r, np.cos(t) * r], -1) @ B.T, [0.012, 0.012]), 5, 12, twig, share="brin_nasse", px=(24, 96), mesh="nasses")
    rope(bone, [(0.55, 0.30, -0.10), (0.85, 0.04, -0.35), (1.25, 0.02, -0.45), (1.5, 0.03, -0.25)], 0.014, 12)


def net_poles(bone):
    """Filet mis à sécher sur quatre perches, 4 m."""
    for k in range(4):
        x = -1.95 + 1.3 * k
        post(bone, (x, -0.3, 0), (x + U(-0.05, 0.05), 1.95, U(-0.05, 0.05)), 0.045, "gris", 0.034)
    for k in range(3):
        fishing_net(bone, (-1.95 + 1.3 * k, 1.85, 0), (-0.65 + 1.3 * k, 1.85, 0), 1.30 + 0.12 * (k % 2), (0, 0, 0.22 * (1 if k % 2 else -1)), 7, 7)
    for k in range(5):
        turned(bone, np.array([(0, -0.045), (0.034, -0.036), (0.048, 0), (0.034, 0.036), (0, 0.045)]), (-1.6 + 0.8 * k, 1.72, 0.02), staves(C["accent"] * 0.62, 4), "flotteur_vieux", 10, (48, 32))


def upturned_boat(bone):
    """Barque retournée sur deux tréteaux, coque à recalfater."""
    n = len(D.M.patches)
    D.boat(bone, lerp(C["water_shallow"], ROCK, 0.5) * 0.8, 5)
    D.M.patches[n:] = [p for p in D.M.patches[n:] if p["name"].startswith(("coque", "tableau", "etrave", "plat_bord", "interieur", "banc"))]
    shift(n, v3(0, 0.98, 0), rot("z", math.pi + 0.05))
    for z in (-0.95, 0.95):
        beam(bone, (-0.85, 0.50, z), (0.85, 0.50, z), 0.11, 0.11, "fonce")
        for s in (-1, 1):
            beam(bone, (s * 0.70, 0.48, z), (s * 0.82, -0.05, z - 0.22), 0.06, 0.07, "fonce", up=(1, 0, 0))
            beam(bone, (s * 0.70, 0.48, z), (s * 0.82, -0.05, z + 0.22), 0.06, 0.07, "fonce", up=(1, 0, 0))
    bucket(bone, (1.15, 0, 0.35), key="seau_brai", col=ROCK * 0.4)
    post(bone, (1.15, 0.12, 0.35), (1.30, 0.62, 0.45), 0.014, "clair", nu=6, nv=1)


def wreck(bone):
    """Épave : quille, membrures et quelques bordages, à demi enfoncée (6 m)."""
    keel = [(0, 0.05, -2.9), (0, -0.05, -1.2), (0, -0.02, 1.0), (0, 0.35, 2.6), (0, 1.35, 3.3)]
    beam.n += 1
    add(bone, "quille", tube(keel, [0.11, 0.12, 0.09], power=4.0, caps=(0.02, 0.02)), 9, 0, wood_rect(TINTS["noir"], 41), vs=rows(14, 0.02, 0.02), share="rond_noir_1", px=(64, 320), mesh="bois")
    for k in range(9):
        z = -2.5 + 0.60 * k
        w = 1.25 * math.sqrt(max(0.05, 1 - (z / 3.4) ** 2))
        for s in (-1, 1):
            cut = (1.0, 0.72, 1.0, 0.45, 0.9, 1.0, 0.6, 0.95, 0.8)[(k * 2 + (s > 0)) % 9]
            t = np.linspace(0, cut, 7)
            pts = np.stack([s * w * np.sin(t * 1.45), 0.02 + 1.25 * (1 - np.cos(t * 1.45)) + 0.05 * k * 0.4, t * 0 + z], -1)
            beam.n += 1
            add(bone, f"membrure_{beam.n}", tube(pts, [0.065, 0.058, 0.040], power=3.0, caps=(0.02, 0.05)), 7, 0, wood_rect(TINTS["noir"], 41), vs=rows(7, 0.02, 0.05), share="rond_noir_1", px=(64, 320), mesh="bois")
    for s, j, z0, z1 in ((-1, 0, -2.6, 1.9), (-1, 1, -2.4, 0.4), (-1, 2, -2.5, -0.6), (1, 0, -2.5, 2.2), (1, 1, -0.4, 2.0)):
        a = 0.35 + 0.30 * j
        q = lambda z: v3(s * 1.30 * math.sqrt(max(0.05, 1 - (z / 3.4) ** 2)) * math.sin(a * 1.45), 0.02 + 1.25 * (1 - math.cos(a * 1.45)), z)
        for u in range(3):
            za, zb = z0 + (z1 - z0) * u / 3, z0 + (z1 - z0) * (u + 1.02) / 3
            beam(bone, q(za), q(zb), 0.035, 0.24, "gris", up=(s * -math.cos(a * 1.45) * -1, math.sin(a * 1.45) + 0.3, 0))


def stakes(bone):
    """Vieux pieux d'un ponton disparu."""
    for k, (x, z, h, r) in enumerate(((-0.9, 0, 0.75, 0.11), (0.1, 0.15, 1.15, 0.12), (1.05, -0.1, 0.45, 0.10), (-0.75, 1.2, 0.95, 0.10), (0.25, 1.35, 0.30, 0.12), (1.15, 1.15, 0.85, 0.11))):
        post(bone, (x, -2.2, z), (x + U(-0.12, 0.12), h, z + U(-0.12, 0.12)), r, "noir", r * 0.8, nu=9, nv=5)
    beam(bone, (-0.95, 0.55, 0.0), (0.12, 0.62, 0.15), 0.08, 0.10, "noir")
    t = np.linspace(0, TAU * 3, 34)
    rope(bone, np.stack([0.1 + np.cos(t) * 0.125, 0.55 + 0.035 * t / TAU, 0.15 + np.sin(t) * 0.125], -1), 0.018, 30)


def anchor(bone):
    n = len(D.M.patches)
    iron_rod(bone, [(0, 0.0, 0), (0, 0.6, 0), (0, 1.25, 0)], 0.045, nu=8, nv=4)
    t = np.linspace(-1.15, 1.15, 11)
    iron_rod(bone, np.stack([np.sin(t) * 0.55, 0.42 - np.cos(t) * 0.42, t * 0], -1), 0.045, nu=8, nv=12)
    for s in (-1, 1):
        iron_bar(bone, (s * 0.38, 0.16, 0), (s * 0.60, 0.40, 0), 0.03, 0.20, up=(0, 0, 1))
    beam(bone, (0, 1.12, -0.48), (0, 1.12, 0.48), 0.09, 0.09, "fonce")
    ring(bone, (0, 1.36, 0), 0.10, 0.020, (1, 0, 0), (0, 1, 0))
    shift(n, v3(0, 0.10, 0), rot("x", 1.15))
    rope(bone, [(0.02, 0.65, 1.25), (0.25, 0.10, 1.55), (0.75, 0.04, 1.35), (0.95, 0.04, 0.75), (0.55, 0.05, 0.45), (0.15, 0.06, 0.75), (0.50, 0.08, 1.15), (1.05, 0.05, 1.15)], 0.022, 34)


def driftwood(bone, k):
    skin = D.bark(light(C["dead_bark"] * 1.7, 0.08), 0.15, 2.6, 5.0, 60 + k)
    pts = [[(-1.4, 0.10, 0), (-0.5, 0.18, 0.15), (0.5, 0.12, -0.05), (1.5, 0.30, 0.2)], [(-0.9, 0.08, 0), (0.0, 0.14, -0.12), (0.9, 0.10, 0.05)]][k]
    D.limb(bone, "tronc", pts, [0.17, 0.14, 0.11, 0.05][:len(pts)], skin, 10, 9, (0.05, 0.05), mesh="bois_mort", disp=lambda u, v: 0.02 * np.sin(u * TAU * 3 + v * 14))
    for j, (x, dx, dy, dz) in enumerate(((-0.6, -0.25, 0.75, 0.35), (0.25, 0.35, 0.60, -0.45), (0.65, 0.55, 0.25, 0.5))[:3 - k]):
        s = v3(x, 0.15, 0.05)
        D.limb(bone, f"rameau_{j}", [s, s + v3(dx, dy, dz) * 0.55, s + v3(dx * 1.4, dy, dz)], [0.065, 0.045, 0.010], skin, 7, 5, mesh="bois_mort")


def buckets(bone):
    bucket(bone, (0, 0, 0))
    bucket(bone, (0.42, 0, 0.10), 0.11, 0.15, 0.25)
    n = len(D.M.patches)
    bucket(bone, (0, 0, 0))
    shift(n, v3(0.20, 0.14, -0.42), rot("y", 0.7) @ rot("z", 1.45))


def build():
    big = [("maison_pierre", stone_house), ("remise", shed), ("poulailler", henhouse), ("pigeonnier", dovecote), ("four_pain", bread_oven), ("moulin_vent", windmill), ("moulin_vent_ailes", windmill_sails), ("tour_ruine", ruined_tower),
           ("arche_ruine", ruined_arch), ("mur_ruine_0", ruined_wall, 0), ("mur_ruine_1", ruined_wall, 1), ("cabane_filets", net_hut)]
    small = [("palissade", pickets), ("clayonnage", wattle), ("portillon", garden_gate), ("brouette", wheelbarrow), ("echelle", ladder), ("auge", trough), ("ruches", hives), ("enclume", anvil), ("tonneaux", barrels), ("caisses", crates), ("sacs", sacks),
             ("paniers", baskets), ("jarres", jars), ("bucher", firewood), ("billot", chopping_block), ("grumes", log_stack), ("planches_tas", planks), ("charrue", plough), ("fumier", dung_heap), ("gerbes", sheaves), ("borne_chemin", milestone),
             ("indicateur", signpost), ("pas_pierre", slabs), ("paves", cobbles), ("table", table), ("banc_pierre", stone_bench), ("tas_pierres", stone_heap), ("nasses", fish_traps), ("filets_perches", net_poles), ("barque_retournee", upturned_boat),
             ("epave", wreck), ("pieux", stakes), ("ancre", anchor), ("bois_flotte_0", driftwood, 0), ("bois_flotte_1", driftwood, 1), ("seaux", buckets)]
    lay(big + small, {"maison_pierre": 0, "remise": 0, "poulailler": 0, "pigeonnier": 0, "four_pain": 14, "moulin_vent": 28, "tour": 14, "arche": 14, "mur_ruine": 42, "cabane_filets": 14}, 4.2)
