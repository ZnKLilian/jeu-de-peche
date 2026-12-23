"""Bâtiments et objets, lisses et texturés, dans le style du pêcheur : un modèle Blockbench par famille.

  python tools/blockbench/batiments.py hameau|village|folklore|animaux|abords|flore [taille de texture] [-]   (« - » : écrit aussi la texture du jeu)

« hameau » : maisons, chapelle, grange, cimetière, calvaires, et les ouvrages de la Rivière (lavoir, moulin, pont).
« village » : étal, cabane, lieux du village, lanternes, clôtures, bancs, feu de camp, petits objets.
Avant = -Z, sol = y 0. Cotes reprises de scripts/world/ (hamlet_decor, river_folk, pond_decor, market_stand, village_places).
Les vitres et flammes lumineuses, les lampes et les textes restent gérés par le jeu. Écrit art/batiments/<nom>.bbmodel.
"""
import math

import numpy as np

import decor as D
from bbkit import TAU, capsule, ell, fbm, noise, rot, rows, smax, smin, smooth, star, tube, v3
from charpente import (METALS, PAINTS, TINTS, add, ashlar, beam, boards, dark_panel, door, frame_of, gable_roof, iron_bar, iron_rod, lantern, masonry, plaster, post, ring, rubble,
                       slope, stack, staves, stone_rect, thatch, turned, wall, window, wood_rect)
from decor import C, MOSS, ROCK, WOOD, dark, element, light, lerp, mix, mul

BONE_COL, ROPE_COL = C["folk_bone"], C["folk_rope"]
FRONT, BACK, LEFT, RIGHT = (0, -1), (0, 1), (-1, 0), (1, 0)


def rope(bone, pts, r=0.014, nv=10):
    beam.n += 1
    add(bone, f"corde_{beam.n}", tube(pts, [r, r]), 6, nv, lambda u, v, P: mul(ROPE_COL * 1.35, 0.70 + 0.45 * np.abs(np.sin((u + v * 40) * math.pi * 2))), share="corde", px=(32, 320), mesh="corde")


def cloth(col, seed=0):
    def f(u, v, P):
        q = np.stack([u * 5, v * 5, u * 0 + seed], -1)
        out = mul(col, 0.88 + 0.22 * fbm(q, 1.0, 4, 2) + 0.05 * np.sin(u * 420) + 0.05 * np.sin(v * 420))
        return mix(out, np.asarray(col) * 0.55, 0.5 * smooth(0.1, 0.5, fbm(q, 0.8, 4, 7)) + 0.35 * smooth(0.25, 0.0, v))
    return f


def rag(bone, a, b, drop, col, key, seed=0, nu=5, nv=5):
    """Linge pendu entre a et b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = np.cross(b - a, v3(0, 1, 0))
    n /= np.linalg.norm(n)

    def f(u, v):
        d = drop * (1 - 0.22 * np.sin(u * 9 + seed) ** 2)
        p = a * (1 - u)[..., None] + b * u[..., None]
        p = p + n * (0.05 * np.sin(u * TAU * 1.5 + seed) * (1 - v))[..., None]
        p[..., 1] -= 0.04 * np.sin(np.pi * u) + d * (1 - v)
        return p
    beam.n += 1
    add(bone, f"linge_{beam.n}", f, nu, nv, cloth(col), closed=False, share="toile_" + key, px=(128, 128), mesh="linge", inside=(a + b) / 2 - n)


def box_walls(bone, hx, hz, h, kind, y=0.0, z0=0.0, skip=(), nu=6, nv=4, rough=0.02):
    """Quatre murs autour de (0, z0). skip : côtés à laisser ouverts parmi 'avant', 'arriere', 'gauche', 'droite'."""
    at = (0, y + h / 2, z0)
    for name, a, b in (("avant", (-hx, z0 - hz), (hx, z0 - hz)), ("arriere", (hx, z0 + hz), (-hx, z0 + hz)), ("gauche", (-hx, z0 + hz), (-hx, z0 - hz)), ("droite", (hx, z0 - hz), (hx, z0 + hz))):
        if name not in skip:
            wall(bone, a, b, h, kind, y, None, nu, nv, inside=at, rough=rough)


def footing(bone, hx, hz, y0, y1, z0=0.0):
    """Soubassement de pierre, dessus en dalles."""
    box_walls(bone, hx, hz, y1 - y0, "socle", y0, z0, nv=2)
    for s in (-1, 1):
        ashlar(bone, (-hx, y1 - 0.03, z0 + s * (hz - 0.09)), (hx, y1 - 0.03, z0 + s * (hz - 0.09)), 0.22, 0.08)
        ashlar(bone, (s * (hx - 0.09), y1 - 0.03, z0 - hz), (s * (hx - 0.09), y1 - 0.03, z0 + hz), 0.22, 0.08)


def gables(bone, hx, hz, y, rise, kind, along="x", z0=0.0):
    tri = lambda u: rise * (1 - np.abs(2 * u - 1))
    if along == "x":
        for s in (-1, 1):
            wall(bone, (s * hx, z0 - s * hz), (s * hx, z0 + s * hz), rise, kind, y, tri, 6, 3, inside=(0, y, z0))
    else:
        for s in (-1, 1):
            wall(bone, (s * hx, z0 + s * hz), (-s * hx, z0 + s * hz), rise, kind, y, tri, 6, 3, inside=(0, y, z0))


# --- Maisons -----------------------------------------------------------------------------------------------------
def house(bone, w, d, wh, state):
    """state : 'allumee', 'sombre' ou 'ruine'."""
    hw, hd, base = w / 2, d / 2, 0.25
    top, rise, ruin = base + wh, hd, state == "ruine"
    footing(bone, hw + 0.15, hd + 0.15, -0.55, base)
    box_walls(bone, hw, hd, wh, "enduit", base, skip=("droite",) if ruin else ())
    gables(bone, hw, hd, top, rise, "enduit")
    if ruin:                                                                                   # pignon crevé
        jag = lambda u: 0.55 + 0.75 * np.abs(np.sin(u * 7 + 1)) * (1 - 0.6 * u) + 0.25 * noise(np.stack([u * 9, u * 0, u * 0], -1), 1.0, 3)
        wall(bone, (hw, -hd), (hw, hd), 1.2, "pierre", base, jag, 14, 3, inside=(0, 1, 0))
        wall(bone, (hw - 0.22, hd), (hw - 0.22, -hd), 1.2, "pierre", base, lambda u: jag(1 - u), 14, 3, inside=(9, 1, 0))
        for k in range(8):
            rubble(bone, (hw + D.RNG.uniform(0.1, 1.4), 0.08, D.RNG.uniform(-hd, hd)), D.RNG.uniform(0.14, 0.32) * v3(1, 0.7, 0.9), k)
        beam(bone, (hw - 0.2, top, -hd), (hw + 1.1, 0.05, hd * 0.6), 0.17, 0.17, "charpente")
    for sx in (-1, 1):
        for sz in (-1, 1):
            if not (ruin and sx > 0 and sz > 0):
                beam(bone, (sx * hw, base, sz * hd), (sx * hw, top + 0.05, sz * hd), 0.24, 0.24, "charpente", up=(1, 0, 0))
    for s in (-1, 1):
        beam(bone, (-hw - 0.05, top - 0.06, s * (hd + 0.04)), (hw + 0.05, top - 0.06, s * (hd + 0.04)), 0.17, 0.18, "charpente")
        beam(bone, (-hw if s > 0 else -0.38 * hw + 0.56, base + 0.48 * wh, s * (hd + 0.03)), (hw, base + 0.48 * wh, s * (hd + 0.03)), 0.10, 0.13, "charpente")
        beam(bone, (-hw * 0.95, base + 0.05, s * (hd + 0.03)), (hw * 0.95, base + 0.05, s * (hd + 0.03)), 0.12, 0.14, "charpente")
        for k in ((-1, 1) if s > 0 else (1,)):                                                  # écharpes
            beam(bone, (k * 0.90 * hw, base + 0.10, s * (hd + 0.03)), (k * 0.36 * hw, base + 0.47 * wh, s * (hd + 0.03)), 0.09, 0.12, "charpente")
        if not (ruin and s > 0):                                                               # pan de bois du pignon
            x = s * (hw + 0.03)
            beam(bone, (x, top + 0.02, -hd), (x, top + 0.02, hd), 0.10, 0.16, "charpente")
            beam(bone, (x, top, 0), (x, top + rise - 0.1, 0), 0.10, 0.14, "charpente", up=(0, 0, 1))
            for k in (-1, 1):
                beam(bone, (x, top + 0.05, k * hd * 0.55), (x, top + rise * 0.52, 0.02 * k), 0.09, 0.12, "charpente")
                beam(bone, (x, base, k * hd * 0.33), (x, top, k * hd * 0.33), 0.09, 0.13, "charpente", up=(0, 0, 1))
    P = frame_of((-0.38 * hw, base, -hd - 0.03), FRONT)
    if ruin:
        dark_panel(bone, lambda x, y, z=0.0: P(x, y, z + 0.02), 0.85, 1.8)
        for s in (-1, 1):
            beam(bone, P(s * 0.50, 0, 0.03), P(s * 0.50, 1.92, 0.03), 0.13, 0.13, "charpente", up=(1, 0, 0))
        beam(bone, P(-0.62, 1.90, 0.04), P(0.60, 1.82, 0.04), 0.16, 0.16, "charpente")
        G = lambda x, y, z=0.0: v3(-0.38 * hw + 0.3 + x, 0.10 + z + 0.02 * y, -hd - 0.35 - y)             # battant tombé
        door(bone, G, 0.85, 1.75, framed=False)
    else:
        door(bone, P, 0.85, 1.8, ajar=0.5)
        ashlar(bone, P(-0.62, -0.08, 0.32), P(0.62, -0.08, 0.32), 0.42, 0.16)
    for (o, f, ww, hh, lit) in (((0.42 * hw, base + 0.62 * wh, -hd - 0.11), FRONT, 0.7, 0.6, state == "allumee"), ((-hw - 0.11, base + 0.62 * wh, 0), LEFT, 0.6, 0.55, False)):
        Q = frame_of(o, f)
        if not lit:
            dark_panel(bone, lambda x, y, z=0.0, Q=Q, hh=hh: Q(x, y - hh / 2, z + 0.02), ww, hh)
        window(bone, Q, ww, hh, shutters="vert" if state != "ruine" else "sombre")
    if ruin:
        lo, r = top - 0.5 * rise / hd, top + rise
        L = hw + 0.4
        slope(bone, (-L, lo, -hd - 0.5), (L, lo, -hd - 0.5), (L, r, 0), (-L, r, 0), "chaume", 0.16)
        slope(bone, (0.12 * hw, lo, hd + 0.5), (-L, lo, hd + 0.5), (-L, r, 0), (-0.05 * hw, r, 0), "chaume", 0.05)
        for x in (0.15, 0.40, 0.65, 0.92):
            post(bone, (x * hw, lo + 0.05 + 0.5 * (x == 0.65), hd + 0.45 - 0.5 * (x == 0.65)), (x * hw, r + 0.05, 0.02), 0.055, "charpente", 0.045)
        beam(bone, (-L, r + 0.10, 0), (L, r - 0.02, 0), 0.16, 0.16, "charpente")
        for k in (0.33, 0.68):
            beam(bone, (0.05 * hw, lerp(lo, r, k) + 0.07, lerp(hd + 0.5, 0, k)), (hw * 1.05, lerp(lo, r, k) + 0.02, lerp(hd + 0.5, 0, k)), 0.09, 0.05, "charpente")
    else:
        gable_roof(bone, hw, hd, top, top + rise, 0.4, 0.5, "chaume")
        c = v3(-hw + 0.55, 0, 0.35 * hd)
        stack(bone, c + [0, 0.2, 0], c + [0, 4.72, 0], 0.35, nv=5)
        for s in (-1, 1):
            ashlar(bone, c + [-0.44, 4.72, s * 0.32], c + [0.44, 4.72, s * 0.32], 0.24, 0.14)
            ashlar(bone, c + [s * 0.32, 4.725, -0.22], c + [s * 0.32, 4.725, 0.22], 0.24, 0.13)
        turned(bone, np.array([(0.20, 4.78), (0.17, 4.95), (0.15, 5.05), (0.11, 5.05), (0.11, 4.80)]), c, lambda u, v, P: mul(lerp(C["accent"], WOOD, 0.45) * 0.62, 0.85 + 0.3 * fbm(np.stack([u * 5, v * 3, u * 0], -1), 1.0, 3, 2)), "terre", 12, (96, 64))


# --- Chapelle ----------------------------------------------------------------------------------------------------
def bell(bone, c, s=1.0, metal="laiton"):
    turned(bone, np.array([(0, -0.44), (0.36, -0.46), (0.42, -0.50), (0.43, -0.47), (0.36, -0.30), (0.29, -0.10), (0.24, 0.05), (0.14, 0.18), (0, 0.20)]) * s, c, METALS[metal], "cloche", 18, (128, 128), mesh="cloche")
    ring(bone, np.asarray(c) + [0, 0.25 * s, 0], 0.07 * s, 0.018 * s, (1, 0, 0), (0, 1, 0))
    iron_rod(bone, [np.asarray(c) + [0, 0.1 * s, 0], np.asarray(c) + [0.02, -0.55 * s, 0]], 0.025 * s, nv=3)


def bone_paint(u, v, P):
    q = np.stack([np.cos(u * TAU), np.sin(u * TAU), v * 6], -1)
    out = mul(BONE_COL * 1.05, 0.90 + 0.22 * fbm(q, 1.2, 4, 3))
    return mix(out, BONE_COL * 0.45, 0.7 * smooth(0.2, 0.55, fbm(q, 2.0, 4, 8)))


def bone_rod(bone, pts, r, nu=6, nv=4, caps=(0.1, 0.1)):
    beam.n += 1
    add(bone, f"os_{beam.n}", tube(pts, r if np.ndim(r) else [r, r], caps=caps), nu, 0, bone_paint, vs=rows(nv, *caps), share="os", px=(64, 128), mesh="os")


def fish_cross(bone, base, h=1.0):
    """Arête de poisson en guise de croix."""
    b = np.asarray(base, float)
    bone_rod(bone, [b, b + [0, h, 0]], [0.045 * h, 0.03 * h])
    for k in range(4):
        w, y = (0.32 - 0.06 * k) * h, (0.25 + 0.18 * k) * h
        for s in (-1, 1):
            bone_rod(bone, [b + [0, y, 0], b + [s * w * 0.6, y - 0.02 * h, 0], b + [s * w, y - 0.10 * h, 0]], [0.026 * h, 0.018 * h, 0.006 * h], 5, 3)


def chapel(bone):
    hw, hd, h, tz = 2.4, 3.6, 3.4, -4.6
    footing(bone, 2.6, 3.8, -0.5, 0.3)
    box_walls(bone, hw, hd, h, "pierre", 0, nu=8, nv=5, rough=0.03)
    gables(bone, hw, hd, h, 2.7, "pierre", "z")
    for sx in (-1, 1):
        for z in (-1.8, 1.8):
            stack(bone, (sx * 2.65, 0, z), (sx * 2.62, 2.15, z), 0.24, 0.26, nv=3)
            ashlar(bone, (sx * 2.42, 2.42, z), (sx * 2.96, 2.12, z), 0.60, 0.12)
        W = frame_of((sx * 2.42, 1.42, -0.18), (sx, 0))                                              # baie en ogive
        if sx > 0:
            dark_panel(bone, lambda x, y, z=0.0, W=W: W(x, y, z + 0.10), 0.36, 1.12)
        for s in (-1, 1):
            ashlar(bone, W(s * 0.26, -0.05, 0.10), W(s * 0.26, 0.95, 0.10), 0.22, 0.16, up=W(1, 0) - W(0, 0))
            ashlar(bone, W(s * 0.30, 0.92, 0.10), W(s * 0.02, 1.28, 0.10), 0.22, 0.15)
        ashlar(bone, W(-0.40, -0.10, 0.14), W(0.40, -0.10, 0.14), 0.30, 0.12)
    gable_roof(bone, hw, hd, h, 6.1, 0.4, 0.5, "ardoise", 0.04, "z", verge=False)
    box_walls(bone, 1.1, 1.05, 6.0, "pierre", 0, tz, nu=5, nv=7, rough=0.03)
    for sx in (-1, 1):                                                                              # chaînes d'angle
        for sz in (-1, 1):
            for k in range(10):
                w = 0.30 if k % 2 else 0.42
                ashlar(bone, (sx * 1.10 - sx * w + sx * 0.06, 0.32 + 0.6 * k, tz + sz * 1.02), (sx * 1.16, 0.32 + 0.6 * k, tz + sz * 1.02), 0.20 + 0.02 * (k % 2), 0.36)
    for y in (3.55, 5.98):
        for s in (-1, 1):
            ashlar(bone, (-1.24, y, tz + s * 1.10), (1.24, y, tz + s * 1.10), 0.24, 0.16)
            ashlar(bone, (s * 1.15, y, tz - 1.0), (s * 1.15, y, tz + 1.0), 0.24, 0.16)
    P = frame_of((0, 0, tz - 1.06), FRONT)
    door(bone, P, 1.0, 2.05, "fonce", ajar=0.7, n=5, framed=False)
    for s in (-1, 1):
        for k in range(4):
            ashlar(bone, P(s * 0.64, 0.05 + 0.5 * k, 0.05), P(s * 0.64, 0.53 + 0.5 * k, 0.05), 0.22, 0.26 + 0.05 * (k % 2), up=(1, 0, 0))
    for k in range(5):                                                                                # arc de la porte
        a0, a1 = math.pi * k / 5, math.pi * (k + 0.94) / 5
        ashlar(bone, P(math.cos(a0) * 0.66, 2.05 + math.sin(a0) * 0.40, 0.06), P(math.cos(a1) * 0.66, 2.05 + math.sin(a1) * 0.40, 0.06), 0.24, 0.22, up=v3(math.cos(a0) * -1, 1, 0))
    for k in range(3):
        ashlar(bone, (-0.95 - 0.1 * k, 0.17 - 0.09 * k, tz - 1.25 - 0.30 * k), (0.95 + 0.1 * k, 0.17 - 0.09 * k, tz - 1.25 - 0.30 * k), 0.36, 0.18)

    def eye(u, v, P):
        x, y = np.sin((u - 0.5) * TAU) * 1.0, (v - 0.5) * 2
        r = np.hypot(x, y * 0.75)
        out = mul(C["folk_paint"] * 1.15, 0.85 + 0.25 * noise(np.stack([u * 20, v * 14, u * 0], -1), 1.0, 2))
        out = mix(out, light(C["folk_paint"], 0.12), smooth(0.60, 0.50, r) * smooth(0.22, 0.30, r) * 0.6)
        return mix(out, C["folk_robe"], smooth(0.30, 0.22, np.hypot(x * 1.9, y * 0.6)))
    add(bone, "oeil", lambda u, v: v3(0, 2.85, tz - 1.07) + np.stack([np.sin(u * TAU) * 0.46 * np.sin(v * math.pi) ** 0.8, -np.cos(v * math.pi) * 0.24, -np.cos(u * TAU) * -0.07 * np.sin(v * math.pi)], -1),
        18, 10, eye, share="oeil", px=(160, 96), mesh="oeil")
    for sx in (-1, 1):
        for sz in (-1, 1):
            stack(bone, (sx * 0.86, 6.0, tz + sz * 0.81), (sx * 0.86, 7.62, tz + sz * 0.81), 0.17, nv=3)
    ashlar(bone, (-1.18, 7.68, tz), (1.18, 7.68, tz), 2.26, 0.20)
    beam(bone, (-0.85, 7.42, tz), (0.85, 7.42, tz), 0.16, 0.16, "charpente")
    bell(bone, (0, 7.12, tz))
    q = 1.32
    for a, b in (((-q, -q), (q, -q)), ((q, -q), (q, q)), ((q, q), (-q, q)), ((-q, q), (-q, -q))):
        slope(bone, (a[0], 7.74, tz + a[1]), (b[0], 7.74, tz + b[1]), (0.02, 11.15, tz), (-0.02, 11.15, tz), "ardoise", 0.0, 5, rows_=8, inside=(0, 7.5, tz))
    fish_cross(bone, (0, 11.10, tz), 1.05)


# --- Ferme -------------------------------------------------------------------------------------------------------
def barn(bone):
    hw, hd, h = 4.0, 3.0, 3.3
    footing(bone, 4.15, 3.15, -0.35, 0.18)
    box_walls(bone, hw, hd, h, "planches", 0.1, nu=8, nv=4)
    gables(bone, hw, hd, h + 0.1, 2.8, "planches")
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam(bone, (sx * hw, 0.1, sz * hd), (sx * hw, h + 0.1, sz * hd), 0.26, 0.26, "charpente", up=(1, 0, 0))
        beam(bone, (sx * (hw + 0.04), h + 0.05, -hd), (sx * (hw + 0.04), h + 0.05, hd), 0.12, 0.20, "charpente")
    for s in (-1, 1):
        beam(bone, (-hw, h, s * (hd + 0.05)), (hw, h, s * (hd + 0.05)), 0.16, 0.22, "charpente")
        for k in range(13):
            x = -3.7 + 0.617 * k
            if s > 0 or abs(x) > 1.45:
                beam(bone, (x, 0.12, s * (hd + 0.05)), (x + D.RNG.uniform(-0.05, 0.05), h - 0.1, s * (hd + 0.05)), 0.05, 0.11, "gris", up=(1, 0, 0))
    P = frame_of((0, 0, -hd - 0.03), FRONT)
    dark_panel(bone, lambda x, y, z=0.0: P(x, y, z + 0.03), 2.6, 2.7)
    for s in (-1, 1):
        beam(bone, P(s * 1.38, 0, 0.05), P(s * 1.38, 2.95, 0.05), 0.18, 0.18, "charpente", up=(1, 0, 0))
    beam(bone, P(-1.6, 2.80, 0.07), P(1.6, 2.80, 0.07), 0.20, 0.22, "charpente")
    ca, sa = math.cos(1.1), math.sin(1.1)
    G = lambda x, y, z=0.0: v3(-1.30 - (x + 0.65) * ca * -1 * -1 - z * sa, y + 0.02, -3.08 - (x + 0.65) * sa - z * ca)       # vantail ouvert
    door(bone, lambda x, y, z=0.0: G(-x, y, z), 1.3, 2.6, "gris", n=6, framed=False)
    F = lambda x, y, z=0.0: v3(1.0 + x * 0.97 + y * 0.06, 0.09 + z + 0.02 * y, -3.35 - y + x * 0.24)                                  # vantail tombé
    door(bone, F, 1.3, 2.6, "gris", n=6, framed=False)
    gable_roof(bone, hw, hd, h, 6.2, 0.4, 0.5, "bardeau", 0.10)
    Q = frame_of((0, 3.85, -3.40), FRONT)                                                               # lucarne à foin et potence
    for s in (-1, 1):
        beam(bone, Q(s * 0.62, -0.1, 0), Q(s * 0.62, 1.15, 0), 0.60, 0.12, "charpente", up=(1, 0, 0))
    beam(bone, Q(-0.72, -0.08, 0), Q(0.72, -0.08, 0), 0.60, 0.12, "charpente")
    dark_panel(bone, lambda x, y, z=0.0: Q(x, y, z + 0.02), 1.12, 1.15)
    slope(bone, (-0.95, 1.02 + 3.85, -3.85), (0, 1.62 + 3.85, -3.85), (0, 1.62 + 3.85, -1.6), (-0.95, 1.02 + 3.85, -2.4), "bardeau", 0.0, 4, rows_=4, inside=(0, 4, -3))
    slope(bone, (0, 1.62 + 3.85, -3.85), (0.95, 1.02 + 3.85, -3.85), (0.95, 1.02 + 3.85, -2.4), (0, 1.62 + 3.85, -1.6), "bardeau", 0.0, 4, rows_=4, inside=(0, 4, -3))
    beam(bone, (0, 5.32, -4.25), (0, 5.32, -2.6), 0.14, 0.14, "charpente")
    rope(bone, [(0, 5.28, -4.10), (0.03, 3.0, -4.12), (0.05, 0.9, -4.15)], 0.02, 14)
    iron_rod(bone, [(0.05, 0.92, -4.15), (0.05, 0.72, -4.15), (0.12, 0.62, -4.15), (0.18, 0.70, -4.15)], 0.02)
    for k, (x, y, z) in enumerate(((2.6, 0.28, -4.1), (3.0, 0.28, -5.0), (3.4, 0.80, -4.1))):
        bale(bone, (x, y, z), 0.3 * (k - 1))


def hay(u, v, P):
    q = np.stack([u * 34, v * 34, u * 0], -1)
    s = np.abs(noise(q * [1, 0.22, 1], 1.4, 2)) + np.abs(noise(q * [0.25, 1, 1], 1.4, 5))
    return mul(C["hamlet_thatch"] * 1.25, 0.62 + 0.55 * s + 0.12 * noise(q, 0.15, 7))


def bale(bone, c, yaw):
    B = rot("y", yaw)
    f = D.bar(1.12, 0.66, 0.52, c, B, 0.06, 0.05, 5.0, seed=int(abs(c[0]) * 10))
    beam.n += 1
    add(bone, f"botte_{beam.n}", f, 0, 0, hay, us=D.CORNERS, vs=D.BAR_V, share="foin", px=(192, 192), mesh="foin")
    for s in (-0.28, 0.28):
        t = np.linspace(0, TAU, 9)
        n = (np.abs(np.cos(t)) ** 6 + np.abs(np.sin(t)) ** 6) ** (-1 / 6)
        rope(bone, np.asarray(c) + np.stack([np.full(9, s), np.sin(t) * n * 0.272, np.cos(t) * n * 0.342], -1) @ B.T, 0.012, 16)


def wheel(bone, c, r, axis="x", spokes=8, basis=None):
    """Roue à rayons, cerclée de fer."""
    B = basis if basis is not None else (np.eye(3) if axis == "x" else rot("y", math.pi / 2))
    c = np.asarray(c, float)
    t = np.linspace(0, TAU, 21)
    rim = np.stack([t * 0, np.sin(t) * (r - 0.05), np.cos(t) * (r - 0.05)], -1)
    beam.n += 1
    add(bone, f"jante_{beam.n}", tube(c + rim @ B.T, [0.045, 0.045], [0.045, 0.045], power=5.0), 8, 20, wood_rect(TINTS["gris"], 3), share="bois_gris_0", px=(64, 320), mesh="bois")
    add(bone, f"cercle_{beam.n}", tube(c + (rim * (r + 0.005) / (r - 0.05)) @ B.T, [0.012, 0.012], [0.035, 0.035], power=5.0), 6, 20, METALS["fer"], share="metal_fer", px=(64, 128), mesh="fer")
    for k in range(spokes):
        a = TAU * k / spokes
        d = v3(0, math.sin(a), math.cos(a))
        post(bone, c + B @ (d * 0.05), c + B @ (d * (r - 0.07)), 0.026, "gris", 0.02, nu=5, nv=1)
    turned(bone, np.array([(0, -0.10), (0.06, -0.10), (0.085, -0.05), (0.085, 0.05), (0.06, 0.10), (0, 0.10)]), c, staves(TINTS["fonce"], 8), "moyeu", 10, (64, 64), basis=B @ rot("z", math.pi / 2))


def cart(bone, tipped):
    B = rot("z", 0.35) @ rot("x", 0.12) if tipped else np.eye(3)
    o = v3(0, -0.15 if tipped else 0, 0)
    P = lambda x, y, z: o + B @ v3(x, y, z)
    for k in range(5):
        beam(bone, P(-0.52 + 0.26 * k, 0.70, -1.05), P(-0.52 + 0.26 * k, 0.70, 1.05), 0.245, 0.06, "gris", up=B @ v3(0, 1, 0))
    for z in (-0.85, 0.0, 0.85):
        beam(bone, P(-0.64, 0.62, z), P(0.64, 0.62, z), 0.10, 0.10, "fonce", up=B @ v3(0, 1, 0))
    for s in (-1, 1):
        for k in range(2):
            beam(bone, P(s * 0.64, 0.84 + 0.18 * k, -1.05), P(s * 0.64, 0.84 + 0.18 * k, 1.05), 0.04, 0.14, "gris", up=B @ v3(0, 1, 0))
        for z in (-0.95, 0.0, 0.95):
            beam(bone, P(s * 0.68, 0.62, z), P(s * 0.68, 1.12, z), 0.06, 0.07, "fonce", up=B @ v3(1, 0, 0))
        post(bone, P(s * 0.42, 0.68, 0.8), P(s * 0.35, 0.45, 2.45), 0.042, "gris", 0.034)
    post(bone, P(-0.80, 0.55, -0.2), P(0.80, 0.55, -0.2), 0.045, "fonce")
    wheel(bone, P(-0.75, 0.55, -0.2), 0.55, basis=B)
    if tipped:
        wheel(bone, (1.6, 0.09, 0.6), 0.55, basis=rot("z", math.pi / 2 - 0.05))
    else:
        wheel(bone, P(0.75, 0.55, -0.2), 0.55)


def haystack(bone):
    prof = D.disc([(1.25, -0.2), (1.38, 0.3), (1.36, 0.8), (1.18, 1.4), (0.85, 1.9), (0.45, 2.3), (0, 2.48)])
    f = lambda u, v: prof[0](u, v) * (1 + 0.05 * noise(np.stack([np.cos(u * TAU) * 2, np.sin(u * TAU) * 2, v * 7], -1), 1.0, 3))[..., None]
    add(bone, "meule", f, 20, 0, thatch(C["hamlet_thatch"] * 1.25, 3), vs=prof[1], share="meule", px=(256, 176), mesh="foin")
    post(bone, (0, 2.2, 0), (0.02, 2.95, 0.01), 0.05, "gris", 0.035)
    post(bone, (0.7, 1.6, -0.6), (1.4, 2.9, -1.1), 0.026, "gris", 0.022)
    for k in range(3):
        iron_rod(bone, [(0.7, 1.62, -0.6), (0.62 + 0.09 * k, 1.42, -0.50 - 0.05 * k), (0.58 + 0.09 * k, 1.08, -0.42 - 0.08 * k)], 0.013, nv=4)


def split_log(bone, a, b, r, k):
    """Bûche : écorce, bouts sciés."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    beam.n += 1
    n = beam.n
    brown = dark(WOOD, 0.10)
    f = tube([a, (a + b) / 2, b], [r, r * 1.02, r * 0.97], disp=lambda u, v: r * 0.07 * np.sin(u * TAU * 3 + k))
    add(bone, f"buche_{n}", f, 8, 2, lambda u, v, P: D.bark(brown, 0.0, 1.8, 2.0)(u, v, P * 0), share="buche", px=(128, 128), mesh="buches")
    cut = light(WOOD, 0.26)
    for e, p in ((0.0, a), (1.0, b)):
        add(bone, f"bout_{n}_{e:.0f}", lambda u, v, e=e, p=p: p * (1 - v)[..., None] + f(u, np.full_like(v, e)) * v[..., None], 8, 1,
            lambda u, v, P: mul(cut, 0.84 + 0.18 * np.sin(v * 26 + np.sin(u * TAU * 2)) - 0.25 * smooth(0.9, 1.0, v)), share="bout_buche", px=(64, 32), mesh="buches", inside=(a + b) / 2)


def woodpile(bone):
    for r, n in enumerate((6, 5, 4, 3)):
        for k in range(n):
            x, y = -0.65 + 0.26 * k + 0.13 * r, 0.13 + 0.225 * r
            z = D.RNG.uniform(-0.05, 0.05)
            split_log(bone, (x, y, z - 0.45), (x, y, z + 0.45), D.RNG.uniform(0.108, 0.128), k + r * 7)
    for s in (-1, 1):
        post(bone, (s * 0.85, -0.2, 0.0), (s * 0.83, 0.95, 0.0), 0.045, "gris")
    axe(bone, (1.0, 0.28, 0.2), (1.07, 0.80, 0.26))


def axe(bone, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    post(bone, a, b, 0.018, "clair", 0.022, nu=7)
    d = (b - a) / np.linalg.norm(b - a)
    iron_bar(bone, b - d * 0.06 + [-0.05, 0, 0], b - d * 0.06 + [0.17, 0.01, 0], 0.03, 0.13)


def barrel(bone, h=0.8, r0=0.27, r1=0.33):
    turned(bone, np.array([(0, 0.03), (r0 - 0.03, 0.03), (r0 - 0.02, 0.0), (r0, 0.0), (r0 + (r1 - r0) * 0.72, h * 0.22), (r1, h * 0.5), (r0 + (r1 - r0) * 0.72, h * 0.78), (r0, h), (r0 - 0.025, h), (r0 - 0.03, h - 0.035), (0, h - 0.035)]),
           (0, 0, 0), staves(light(WOOD, 0.08)), "tonneau", 20, (256, 192))
    for y, k in ((0.10, 0.36), (0.27, 0.80), (0.73, 0.80), (0.90, 0.36)):
        r = r0 + (r1 - r0) * k + 0.008
        turned(bone, np.array([(r - 0.012, -0.022), (r, -0.022), (r + 0.004 * (1 if y < 0.5 else -1), 0.022), (r - 0.012, 0.022)]), (0, y * h, 0), METALS["fer"], "cercle", 20, (128, 32), mesh="fer")


def bucket(bone, c, r0=0.13, r1=0.17, h=0.28, key="seau", col=None, water=False):
    col = light(WOOD, 0.04) if col is None else col
    turned(bone, np.array([(0, 0), (r0, 0), (r1, h), (r1 - 0.02, h), (r0 - 0.02, 0.05), (0, 0.05)]), c, staves(col, 10), key, 14, (128, 96))
    for y in (0.22, 0.78):
        r = r0 + (r1 - r0) * y + 0.004
        turned(bone, np.array([(r - 0.01, -0.012), (r + 0.002, -0.012), (r + 0.004, 0.012), (r - 0.01, 0.012)]), np.asarray(c, float) + [0, y * h, 0], METALS["fer"], "cercle", 14, (128, 32), mesh="fer")
    t = np.linspace(0, math.pi, 9)
    iron_rod(bone, np.asarray(c, float) + np.stack([np.cos(t) * r1, h * 0.92 + np.sin(t) * r1 * 0.95, t * 0], -1), 0.007, nu=5, nv=9)


def well(bone):
    prof = D.disc([(0.70, 0.30), (0.72, 0.86), (0.80, 0.90), (0.95, 0.88), (1.00, 0.82), (0.97, 0.45), (1.0, -0.2)])
    add(bone, "margelle", lambda u, v: prof[0](u, v) * (1 + 0.02 * noise(np.stack([np.cos(u * TAU) * 4, np.sin(u * TAU) * 4, v * 5], -1), 1.0, 2)[..., None] * [1, 0.5, 1]), 24, 0,
        lambda u, v, P: masonry(C["hamlet_stone"], 12, 7, 6)(u, 1 - v, P), vs=prof[1], share="margelle", px=(384, 192), mesh="pierre")
    turned(bone, np.array([(0, 0.32), (0.71, 0.32)]), (0, 0, 0), lambda u, v, P: mul(C["murk_deep"] * 0.7, 0.8 + 0.3 * v), "eau_noire", 14, (32, 32))
    for s in (-1, 1):
        beam(bone, (s * 0.85, 0.2, 0), (s * 0.85, 2.30, 0), 0.15, 0.15, "charpente", up=(1, 0, 0))
        beam(bone, (s * 0.85, 1.95, -0.02), (s * 0.85, 2.42, -0.55), 0.09, 0.09, "charpente")
        beam(bone, (s * 0.85, 1.95, 0.02), (s * 0.85, 2.42, 0.55), 0.09, 0.09, "charpente")
    post(bone, (-0.98, 1.65, 0), (0.98, 1.65, 0), 0.055, "gris")
    t = np.linspace(0, TAU * 6, 60)
    rope(bone, np.stack([-0.14 + 0.045 * t / TAU, 1.65 + np.sin(t) * 0.07, np.cos(t) * 0.07], -1), 0.016, 48)
    rope(bone, [(0.12, 1.60, 0.06), (0.12, 1.3, 0.05), (0.12, 1.02, 0.02)], 0.014, 4)
    iron_rod(bone, [(0.96, 1.65, 0), (1.10, 1.65, 0), (1.12, 1.45, 0.04), (1.26, 1.44, 0.04)], 0.02, nv=9)
    bucket(bone, (0.12, 0.70, 0))
    gable_roof(bone, 0.95, 0.62, 2.28, 2.85, 0.12, 0.12, "bardeau", 0.02, verge=False)


def fence_post(bone):
    post(bone, (0, -0.25, 0), (0, 1.1, 0), 0.07, "gris", 0.055, nu=8, nv=3)


def fence_rail(bone):
    """Lisse de 1 m le long de X, étirée par le jeu."""
    beam(bone, (-0.5, 0, 0), (0.5, 0, 0), 0.045, 0.095, "gris", warp=0.012)


def laundry_post(bone):
    post(bone, (0, -0.25, 0), (0.02, 2.1, 0), 0.06, "noir", 0.045, nu=8)
    beam(bone, (0.02, 1.98, -0.30), (0.02, 1.98, 0.30), 0.06, 0.06, "noir")


def crop(bone):
    """Sillon de 7,9 m et ses chaumes."""
    soil = C["hamlet_soil"] * 1.15
    beam.n += 1
    add(bone, "sillon", D.bar(7.9, 0.55, 0.24, (0, 0.02, 0), rot("y", math.pi / 2), 0.08, 0.10, 3.0, seed=4), 0, 0,
        lambda u, v, P: mul(soil, 0.75 + 0.5 * np.abs(fbm(np.stack([u * 8, v * 40, u * 0], -1), 1.0, 4, 3))), us=D.CORNERS, vs=[0, 0.03, 0.06] + list(np.linspace(0.1, 0.9, 14)) + [0.94, 0.97, 1], share="terre_labour", px=(48, 384), mesh="terre")
    V, F, T = [], [], []
    for k in range(30):
        p = v3(D.RNG.uniform(-0.12, 0.12), 0.08, D.RNG.uniform(-3.8, 3.8))
        a, h = D.RNG.uniform(0, TAU), D.RNG.uniform(0.3, 0.8)
        s = v3(math.cos(a), 0, math.sin(a)) * 0.012
        e = p + [D.RNG.uniform(-0.12, 0.12), h, D.RNG.uniform(-0.12, 0.12)]
        b = len(V)
        V += [p - s, p + s, e + s * 0.4, e - s * 0.4]
        F.append([b, b + 1, b + 2, b + 3])
        T.append([(0, 0), (1, 0), (1, 1), (0, 1)])
    D.M.add_raw(bone, "chaumes", V, F, T, lambda u, v, P: mul(C["hamlet_thatch"] * 1.2, 0.7 + 0.4 * v), "tige_chaume", (16, 64), mesh="paille")


# --- Cimetière ---------------------------------------------------------------------------------------------------
def low_wall(bone):
    """Muret de 2,2 m le long de X, étiré par le jeu : pierres sèches et couvertine."""
    f = D.bar(2.2, 0.45, 0.80, (0, 0.30, 0), None, 0.05, 0.05, 6.0, seed=3)
    m = masonry(C["hamlet_stone"] * 0.92, 7, 14, 8)
    add(bone, "muret", f, 0, 0, lambda u, v, P: m(v, u, P), us=D.CORNERS, vs=D.BAR_V, share="muret", px=(256, 176), mesh="pierre")
    for k in range(4):
        x = -0.82 + 0.55 * k
        ashlar(bone, (x - 0.26, 0.74 + 0.02 * (k % 2), 0), (x + 0.25, 0.74 - 0.01 * k, 0.01), 0.54, 0.11)


def gate(bone):
    for s in (-1, 1):
        stack(bone, (s * 1.3, -0.1, 0), (s * 1.3, 1.55, 0), 0.25, nv=3)
        ashlar(bone, (s * 1.3 - 0.33, 1.61, 0), (s * 1.3 + 0.33, 1.61, 0), 0.66, 0.13)
        rubble(bone, (s * 1.3, 1.82, 0), 0.17)
    t = np.linspace(0, math.pi, 17)
    for r in (0.0, 0.22):
        iron_rod(bone, np.stack([np.cos(t) * (1.3 - 0.02), 1.60 + r + np.sin(t) * 0.80, t * 0], -1), 0.026, nv=16)
    for k in range(1, 9):
        a = math.pi * k / 9
        p = v3(math.cos(a) * 1.28, 1.60 + math.sin(a) * 0.80, 0)
        iron_rod(bone, [p, p + [0, 0.22, 0]], 0.014, nv=2)
        if k in (3, 4, 5, 6):
            iron_rod(bone, [p + [0, 0.22, 0], p + [0, 0.42, 0]], 0.012, nv=2)
    ring(bone, (0, 2.10, 0), 0.16, 0.016, (1, 0, 0), (0, 1, 0))


def mound(bone, r=(0.45, 0.16, 0.85), c=(0, 0, 1.0)):
    add(bone, "tertre", D.sphere(c, r, 0.22, 5, 0.5), 14, 7, lambda u, v, P: mix(mul(C["hamlet_soil"] * 1.1, 0.75 + 0.5 * np.abs(fbm(np.stack([u * 12, v * 7, u * 0], -1), 1.0, 4, 3))), MOSS * 0.9,
        0.7 * smooth(0.05, 0.4, fbm(np.stack([u * 7, v * 5, u * 0], -1), 1.0, 4, 9))), share="tertre", px=(192, 96), mesh="terre")


def grave_cross(bone):
    beam(bone, (0, -0.25, 0), (0, 1.35, 0), 0.11, 0.13, "gris", up=(1, 0, 0))
    beam(bone, (-0.36, 1.05, -0.01), (0.36, 1.05, 0.01), 0.10, 0.12, "gris")
    rope(bone, [(-0.09, 0.96, -0.075), (0.09, 1.14, -0.075)], 0.012, 3)
    rope(bone, [(0.09, 0.96, -0.08), (-0.09, 1.14, -0.08)], 0.012, 3)
    mound(bone)


def grave_stone(bone, seed, heap=True):
    g = D.stone(C["hamlet_stone"], 0.55, seed + 2)

    def carved(u, v, P):
        out = g(u, v, P - [0, 0.55, 0])
        front = P[..., 2] < -0.05
        x, y = P[..., 0], P[..., 1]
        mark = np.maximum(smooth(0.022, 0.010, np.abs(x)) * (np.abs(y - 0.70) < 0.20), smooth(0.022, 0.010, np.abs(y - 0.77)) * (np.abs(x) < 0.13)) if seed == 0 else \
            np.maximum(smooth(0.020, 0.008, np.abs(np.hypot(x * 0.8, (y - 0.74) * 1.5) - 0.13)), smooth(0.05, 0.035, np.hypot(x, y - 0.74)))
        for k in range(3):
            mark = np.maximum(mark, 0.7 * smooth(0.012, 0.005, np.abs(y - 0.42 + 0.07 * k)) * (np.abs(x + 0.02 * k) < 0.20 - 0.03 * k) * (noise(np.stack([x * 40, y * 9, x * 0], -1), 1.0, 3) > -0.35))
        return out * (1 - 0.55 * mark * front)[..., None]
    f = tube([(0, -0.20, 0), (0, 0.45, 0), (0, 1.12, 0)], [0.31, 0.31] if seed else [0.29, 0.33], [0.085, 0.08], disp=lambda u, v: 0.010 * noise(np.stack([np.cos(u * TAU) * 3, np.sin(u * TAU) * 3, v * 5], -1), 1.0, seed), caps=(0, 0.26 if seed else 0.14), power=5.0)
    D.M.add(bone, "stele", f, 18, 0, carved, vs=rows(5, 0, 0.26 if seed else 0.14), density=1.4, mesh="pierre")
    ashlar(bone, (-0.40, 0.03, 0), (0.40, 0.03, 0), 0.34, 0.16)
    if heap:
        mound(bone)


def open_grave(bone):
    grave_stone(bone, 1, False)
    dark_panel(bone, lambda x, y, z=0.0: v3(x, 0.03, 2.1 - y), 0.95, 1.9)
    for s in (-1, 1):
        for k in range(4):
            rubble(bone, (s * 0.52, 0.02, 0.45 + 0.45 * k), v3(0.13, 0.08, 0.20) * D.RNG.uniform(0.8, 1.2))
    mound(bone, (0.45, 0.32, 0.95), (0.98, 0.10, 1.1))
    post(bone, (0.9, 0.2, 0.6), (1.05, 1.3, 0.4), 0.02, "clair")
    iron_bar(bone, (0.90, 0.22, 0.60), (0.855, -0.08, 0.655), 0.03, 0.22, up=(1, 0, 0))
    beam(bone, (0.98, 1.30, 0.40), (1.12, 1.31, 0.40), 0.035, 0.035, "clair")


def ossuary(bone):
    hw, hd = 1.5, 1.1
    footing(bone, 1.6, 1.2, -0.3, 0.12)
    box_walls(bone, hw, hd, 1.85, "pierre", 0, nu=5)
    gables(bone, hw, hd, 1.85, 0.9, "pierre")
    gable_roof(bone, hw, hd, 1.85, 2.75, 0.25, 0.25, "ardoise", 0.02, verge=False)
    P = frame_of((0, 0.1, -hd - 0.02), FRONT)
    dark_panel(bone, lambda x, y, z=0.0: P(x, y, z + 0.02), 0.9, 1.4)
    for s in (-1, 1):
        ashlar(bone, P(s * 0.55, 0, 0.05), P(s * 0.55, 1.42, 0.05), 0.20, 0.20, up=(1, 0, 0))
    ashlar(bone, P(-0.72, 1.52, 0.06), P(0.72, 1.52, 0.06), 0.24, 0.22)
    ca, sa = math.cos(0.6), math.sin(0.6)
    G = lambda x, y: P(-0.45 + x * ca, y, 0.08 + x * sa)
    for k in range(5):
        iron_rod(bone, [G(0.02 + 0.105 * k, 0.03), G(0.02 + 0.105 * k, 1.36)], 0.012, nv=2)
    for y in (0.12, 0.75, 1.25):
        iron_rod(bone, [G(0, y), G(0.45, y)], 0.013, nv=2)
    for k in range(5):
        skull(bone, (-0.9 + 0.4 * k, 0.08, -1.42 - 0.10 * (k % 2)), 0.085, 0.4 * k)


def skull(bone, c, s, yaw=0.0, horns=False):
    """Crâne ; s = demi-largeur, face vers -Z."""
    B = rot("y", yaw)
    c = np.asarray(c, float)

    def sdf(p):
        q = p.copy()
        ax = np.abs(q[..., 0])
        a = np.stack([ax, q[..., 1], q[..., 2]], -1)
        d = ell(q, (0, 0.15, 0.15), (1.0, 0.92, 1.25))
        d = smin(d, ell(q, (0, -0.35, -0.95 if horns else -0.65), (0.55, 0.42, 1.0 if horns else 0.55)), 0.30)
        d = smin(d, ell(a, (0.62, -0.10, -0.62), (0.32, 0.20, 0.30)), 0.18)
        d = smax(d, -ell(a, (0.46, 0.12, -1.02), (0.30, 0.27, 0.36)), 0.10)
        return smax(d, -ell(a, (0.10, -0.28, -1.85 if horns else -1.20), (0.13, 0.20, 0.25)), 0.06)

    def paint(u, v, P):
        q = np.stack([np.cos(u * TAU), np.sin(u * TAU), v * 4], -1)
        out = mul(BONE_COL * 1.05, 0.88 + 0.26 * fbm(q, 1.6, 4, 3))
        a = (u - 0.5) * TAU
        hole = smooth(0.34, 0.22, np.hypot(np.abs(a) - 0.40, (v - 0.55) * 3.0)) if horns else smooth(0.36, 0.24, np.hypot(np.abs(a) - 0.42, (v - 0.56) * 3.0))
        return mix(out, v3(0.07, 0.05, 0.05), hole)
    g = star(sdf, (0, 0, -0.1), 0.3, 3.4)
    beam.n += 1
    add(bone, f"crane_{beam.n}", lambda u, v: c + (g(u, v) * s) @ B.T, 22, 14, paint, share="crane_cornu" if horns else "crane", px=(160, 96), mesh="os")
    if horns:
        for k in (-1, 1):
            bone_rod(bone, [c + v3(k * 0.7, 0.5, 0.2) * s, c + v3(k * 1.9, 1.0, 0.5) * s, c + v3(k * 2.7, 1.9, 0.5) * s, c + v3(k * 3.0, 3.3, 0.0) * s], [0.30 * s, 0.25 * s, 0.16 * s, 0.03 * s], 7, 7)


def shrine(bone, niche):
    if niche:
        post(bone, (0, -0.3, 0), (0.01, 1.55, 0), 0.075, "fonce", 0.065)
        for s in (-1, 1):
            beam(bone, (s * 0.29, 1.50, 0), (s * 0.29, 2.20, 0), 0.44, 0.045, "bois", up=(1, 0, 0))
        beam(bone, (-0.33, 1.51, 0), (0.33, 1.51, 0), 0.50, 0.05, "bois")
        for k in range(4):
            beam(bone, (-0.21 + 0.14 * k, 1.52, 0.20), (-0.21 + 0.14 * k, 2.20, 0.20), 0.03, 0.135, "fonce", up=(1, 0, 0))
        gable_roof(bone, 0.26, 0.24, 2.18, 2.50, 0.14, 0.14, "ardoise", 0.0, "z", verge=False)
        pale = lambda u, v, P: mul(C["folk_face"] * 1.05, 0.72 + 0.36 * v + 0.10 * np.sin(u * 60))
        turned(bone, np.array([(0, 0), (0.095, 0), (0.085, 0.08), (0.055, 0.22), (0.065, 0.28), (0.030, 0.33), (0.050, 0.37), (0.058, 0.43), (0.040, 0.49), (0, 0.51)]) * 0.95, (0, 1.54, 0.02), pale, "figurine", 12, (64, 96))
    else:
        ashlar(bone, (-0.36, 0.18, 0), (0.36, 0.18, 0), 0.72, 0.42)
        ashlar(bone, (-0.24, 0.45, 0), (0.24, 0.45, 0), 0.48, 0.14)
        ashlar(bone, (0, 0.48, 0), (0, 2.10, 0), 0.22, 0.24, up=(1, 0, 0))
        ashlar(bone, (-0.46, 1.70, 0), (0.46, 1.70, 0), 0.20, 0.22)
        for y in (0.9, 1.35):
            t = np.linspace(0, TAU * 2, 25)
            rope(bone, np.stack([np.cos(t) * 0.165, y + 0.022 * t / TAU, np.sin(t) * 0.165], -1), 0.014, 20)
    for k in range(3):
        candle(bone, (-0.2 + 0.2 * k, 0, -0.45), 0.10 + 0.05 * k, 0.032)


def candle(bone, c, h, r=0.035):
    turned(bone, np.array([(r * 1.5, 0), (r * 1.25, 0.012), (r * 1.02, 0.03), (r, h * 0.7), (r * 1.08, h - 0.01), (r * 0.8, h), (0, h - 0.012)]), c, lambda u, v, P: mul(C["folk_wax"] * 0.88, 0.78 + 0.28 * v + 0.10 * np.sin(u * TAU * 5 + v * 5)), "cierge", 9, (48, 64), mesh="cierges")
    iron_rod(bone, [np.asarray(c, float) + [0, h - 0.01, 0], np.asarray(c, float) + [0.004, h + 0.022, 0]], 0.003, nu=4, nv=1)


def gibbet(bone):
    post(bone, (0, -0.4, 0), (0.05, 4.25, 0.03), 0.14, "noir", 0.11, nu=10, nv=6)
    beam(bone, (-0.25, 3.92, 0.02), (1.65, 3.96, 0), 0.16, 0.16, "noir")
    beam(bone, (0.02, 2.95, 0.02), (0.85, 3.90, 0), 0.11, 0.11, "noir")
    iron_bar(bone, (-0.02, 3.72, -0.12), (-0.02, 4.1, -0.12), 0.02, 0.16, up=(1, 0, 0))
    for k in range(9):
        ring(bone, (1.45, 3.84 - 0.088 * k, 0), 0.045, 0.011, (1, 0, 0) if k % 2 else (0, 0, 1), (0, 1, 0), nv=8)
    o = v3(1.45, 1.6, 0)
    prof = [(0.36, 0.0), (0.40, 0.45), (0.38, 0.95), (0.24, 1.30), (0.05, 1.48)]
    for k in range(8):
        a = TAU * k / 8
        iron_rod(bone, [o + v3(math.cos(a) * r, y, math.sin(a) * r) for r, y in prof], 0.013, nu=5, nv=7)
    for r, y in ((0.36, 0.0), (0.405, 0.60), (0.33, 1.12)):
        ring(bone, o + [0, y, 0], r, 0.016, (1, 0, 0), (0, 0, 1), nv=16)
    for k in range(4):
        iron_rod(bone, [o + v3(math.cos(k * 0.785) * 0.36, 0, math.sin(k * 0.785) * 0.36), o - v3(math.cos(k * 0.785) * 0.36, 0, math.sin(k * 0.785) * 0.36)], 0.012, nu=5, nv=2)
    skull(bone, o + [0.05, 0.12, -0.05], 0.10, 0.5)
    for k in range(5):
        a = k * 1.3
        p = o + v3(math.cos(a) * 0.17, 0.04 + 0.02 * k, math.sin(a) * 0.17)
        bone_rod(bone, [p - v3(math.sin(a), 0, -math.cos(a)) * 0.15, p, p + v3(math.sin(a), 0.1, -math.cos(a)) * 0.15], [0.026, 0.014, 0.024])


def skull_pike(bone):
    post(bone, (0, -0.3, 0), (0.02, 1.95, 0), 0.052, "noir", 0.036)
    skull(bone, (0.02, 2.02, -0.05), 0.135, 0, True)
    red = C["folk_cloth"] * 1.15
    rag(bone, (0.05, 1.72, -0.06), (-0.05, 1.70, -0.07), 0.55, red, "rouge", 2, 3, 5)
    rag(bone, (0.07, 1.70, 0.02), (0.0, 1.70, -0.07), 0.40, red, "rouge", 4, 3, 5)
    t = np.linspace(0, TAU * 2, 17)
    rope(bone, np.stack([np.cos(t) * 0.055, 1.66 + 0.02 * t, np.sin(t) * 0.055], -1), 0.012, 14)


def cairn(bone):
    y = 0.0
    for k in range(5):
        r = 0.45 - 0.07 * k
        rubble(bone, (D.RNG.uniform(-0.05, 0.05), y + r * 0.36, D.RNG.uniform(-0.05, 0.05)), (r, r * 0.42, r * 0.9), k)
        y += r * 0.62


# --- Ouvrages de la Rivière ----------------------------------------------------------------------------------------
def washhouse(bone):
    ashlar(bone, (-3.2, -0.15, 0.1), (3.2, -0.15, 0.1), 1.6, 0.72)
    for k in range(4):
        for j in range(2):
            ashlar(bone, (-3.2 + 1.6 * k + 0.01, 0.30, 0.95 + 1.1 * j), (-1.6 + 1.6 * k - 0.01, 0.30, 0.95 + 1.1 * j), 1.08, 0.20)
        c = v3(-2.25 + 1.5 * k, 0.14, -0.75)
        a = math.sin(0.28) * 0.42
        ashlar(bone, c + [-0.70, 0, 0], c + [0.70, 0, 0], 0.86, 0.13, up=(0, math.cos(0.28), -math.sin(0.28)))
    for sx in (-1, 1):
        for z in (-0.25, 2.3):
            ashlar(bone, (sx * 2.9 - 0.17, 0.44, z), (sx * 2.9 + 0.17, 0.44, z), 0.34, 0.12)
            post(bone, (sx * 2.9, 0.42, z), (sx * 2.9, 2.55, z), 0.105, "charpente", 0.095, nu=9)
            beam(bone, (sx * 2.9, 2.02, z), (sx * 2.35, 2.48, z), 0.09, 0.09, "charpente")
        beam(bone, (sx * 2.9, 2.52, -0.45), (sx * 2.9, 2.52, 2.5), 0.15, 0.16, "charpente")
        beam(bone, (sx * 2.9, 2.55, 1.02), (sx * 2.9, 3.25, 1.02), 0.13, 0.13, "charpente", up=(1, 0, 0))
    for z in (-0.25, 2.3):
        beam(bone, (-3.3, 2.60, z), (3.3, 2.60, z), 0.14, 0.14, "charpente")
    gable_roof(bone, 3.05, 1.28, 2.62, 3.32, 0.45, 0.40, "ardoise", 0.06, center=(0, 1.02), verge=True)
    straw = C["folk_straw"] * 1.2
    for x in (-1.6, 1.4):
        for s in (-1, 1):
            beam(bone, (x + s * 0.30, 0.40, -0.05), (x + s * 0.30, 0.68, -0.05), 0.48, 0.03, "clair", up=(1, 0, 0))
        for z in (-0.28, 0.0, 0.2):
            beam(bone, (x - 0.31, 0.41, z), (x + 0.31, 0.41, z), 0.15, 0.03, "clair")
        beam(bone, (x - 0.31, 0.54, -0.29), (x + 0.31, 0.54, -0.29), 0.03, 0.28, "clair")
        add(bone, f"paille_{x}", D.sphere((x, 0.46, 0), (0.25, 0.06, 0.19), 0.2, 3), 10, 6, hay, share="foin", px=(192, 192), mesh="foin")
    for k in range(3):
        p, a = v3(-0.4 + 0.55 * k, 0.43, 0.7 + 0.1 * k), 0.4 * k - 0.3
        d = v3(math.sin(a), 0, math.cos(a))
        beam(bone, p - d * 0.17, p + d * 0.17, 0.13, 0.03, "clair")
        post(bone, p + d * 0.16, p + d * 0.42, 0.016, "clair", nu=6)
    turned(bone, np.array([(0, 0), (0.29, 0), (0.38, 0.32), (0.40, 0.35), (0.36, 0.35), (0.28, 0.05), (0, 0.05)]), (2.2, 0.40, 1.4), lambda u, v, P: mul(straw, 0.62 + 0.5 * np.abs(np.sin(v * 38 + np.floor(u * 30) * math.pi / 2)) * (0.7 + 0.3 * np.abs(np.sin(u * 95)))), "panier", 18, (192, 128))
    for k in range(3):
        add(bone, f"linge_panier_{k}", D.sphere((2.2 + 0.08 * (k - 1), 0.70 + 0.05 * k, 1.4 - 0.05 * k), (0.28 - 0.04 * k, 0.09, 0.25), 0.4, k + 2), 12, 6, cloth(BONE_COL * 1.05), share="toile_claire", px=(128, 128), mesh="linge")


def mill(bone):
    c = 6.6
    footing(bone, 2.75, 2.45, -0.75, 0.0, c)
    box_walls(bone, 2.6, 2.3, 3.75, "pierre", -0.05, c, nu=8, nv=5, rough=0.03)
    gables(bone, 2.6, 2.3, 3.7, 1.72, "pierre", z0=c)
    gable_roof(bone, 2.6, 2.3, 3.7, 5.42, 0.32, 0.36, "ardoise", 0.10, center=(0, c))
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(6):
                w = 0.30 if k % 2 else 0.46
                ashlar(bone, (sx * (2.66 - w), 0.30 + 0.62 * k, c + sz * 2.28), (sx * 2.68, 0.30 + 0.62 * k, c + sz * 2.28), 0.22, 0.38)
    P = frame_of((1.4, -0.05, c - 2.33), FRONT)
    door(bone, P, 0.95, 1.7, "fonce")
    ashlar(bone, P(-0.75, -0.02, 0.28), P(0.75, -0.02, 0.28), 0.5, 0.16)
    W = frame_of((-1.0, 2.3, c - 2.31), FRONT)
    window(bone, W, 0.6, 0.55)
    for y in (3.05,):
        beam(bone, (-2.6, y, c - 2.33), (2.6, y, c - 2.33), 0.10, 0.18, "charpente")
    for x in (-0.6,):                                                                            # palier de l'axe
        ashlar(bone, (x - 0.35, 1.0, c - 2.40), (x + 0.35, 1.0, c - 2.40), 0.30, 0.42)


def mill_race(bone):
    """Coursier de 4,3 m le long de Z, origine à mi-longueur."""
    beam(bone, (0, -0.10, -2.15), (0, -0.10, 2.15), 0.40, 0.05, "gris")
    for s in (-1, 1):
        beam(bone, (s * 0.20, 0.02, -2.15), (s * 0.20, 0.02, 2.15), 0.05, 0.24, "gris")
    for z in (-1.7, -0.6, 0.6, 1.7):
        beam(bone, (-0.27, -0.16, z), (0.27, -0.16, z), 0.09, 0.08, "fonce")


def mill_wheel(bone):
    """Roue à aubes, axe Z, rayon 2."""
    for z in (-0.35, 0.35):
        t = np.linspace(0, TAU, 25)
        beam.n += 1
        add(bone, f"jante_{beam.n}", tube(np.stack([np.cos(t) * 1.86, np.sin(t) * 1.86, np.full(25, z)], -1), [0.10, 0.10], [0.045, 0.045], power=6.0), 8, 24, wood_rect(TINTS["noir"], 3), share="bois_noir_0", px=(64, 320), mesh="bois")
        for k in range(6):
            a = TAU * k / 6
            beam(bone, (0, 0, z), (math.cos(a) * 1.84, math.sin(a) * 1.84, z), 0.08, 0.12, "noir", up=(-math.sin(a), math.cos(a), 0))
    for k in range(12):
        a = TAU * k / 12 + 0.26
        d = v3(math.cos(a), math.sin(a), 0)
        beam(bone, d * 1.62 + [0, 0, 0], d * 2.10, 0.78, 0.05, "gris" if k % 3 else "noir", up=(-d[1], d[0], 0))
    post(bone, (0, 0, -0.55), (0, 0, 4.7), 0.12, "noir", nu=10)
    for z in (-0.42, 0.42):
        turned(bone, np.array([(0, -0.05), (0.20, -0.05), (0.20, 0.05), (0, 0.05)]), (0, 0, z), METALS["fer"], "metal_tour", 14, (128, 64), basis=rot("x", math.pi / 2), mesh="fer")


def bridge_abutment(bone):
    """Culée 3,4 × 4,4 × 3,4 : dessus à y = 3,2 ; origine au centre, au niveau 0."""
    box_walls(bone, 1.7, 1.7, 4.4, "pierre", -1.2, nu=6, nv=6, rough=0.05)
    for z in (-1.14, 0.0, 1.14):
        for x in (-1.14, 0.0, 1.14):
            ashlar(bone, (x - 0.56, 3.17, z), (x + 0.56, 3.17, z), 1.12, 0.14)


def bridge_pier(bone):
    """Pile 3,3 × 6,2 × 1,5, avec son bec d'amont."""
    box_walls(bone, 1.65, 0.75, 6.2, "pierre", -3.1, nu=6, nv=7, rough=0.05)
    beak = D.disc([(0.78, -3.1), (0.80, -0.4), (0.74, 0.5), (0.45, 1.0), (0, 1.25)])
    add(bone, "bec", lambda u, v: beak[0](u, v) * [1.15, 1, 0.95] + [-1.65, 0, 0], 14, 0, masonry(C["hamlet_stone"], 10, 9, 2), vs=beak[1], share="mur_cheminee", px=(320, 320), mesh="pierre")
    ashlar(bone, (-1.75, 3.05, 0), (1.75, 3.05, 0), 1.66, 0.22)


def bridge_span(bone):
    """Travée de 6 m le long de Z (étirée par le jeu), tablier à y = 3,2 ; l'arc part de y = 0,2."""
    half = 3.0
    arc = lambda z: 0.2 + 2.3 * np.sqrt(np.clip(1 - (z / half) ** 2, 0, 1))
    m = masonry(C["hamlet_stone"], 12, 8, 6)
    for s in (-1, 1):
        def side(u, v, s=s):
            z = (u - 0.5) * 2 * half
            lo = arc(z)
            return np.stack([np.full_like(u, s * 1.48), lo + (2.95 - lo) * v, z], -1)
        add(bone, f"tympan_{s}", side, 18, 3, m, closed=False, share="tympan", px=(384, 192), mesh="pierre", inside=(0, 2.9, 0))
        for k in range(11):                                                                     # claveaux
            a0, a1 = math.pi * k / 11, math.pi * (k + 0.95) / 11
            p0, p1 = (v3(s * 1.45, 0.2 + 2.36 * math.sin(a), -math.cos(a) * half * 1.0) for a in (a0, a1))
            ashlar(bone, p0, p1, 0.24, 0.34, up=(0, math.sin((a0 + a1) / 2), -math.cos((a0 + a1) / 2)))
        for k in range(4):                                                                      # parapet
            ashlar(bone, (s * 1.35, 3.42, -half + 1.5 * k + 0.02), (s * 1.35, 3.42, -half + 1.5 * k + 1.48), 0.28, 0.46)
            ashlar(bone, (s * 1.35, 3.72, -half + 1.5 * k + 0.0), (s * 1.35, 3.72, -half + 1.5 * k + 1.5), 0.38, 0.13)
    add(bone, "intrados", lambda u, v: np.stack([(v - 0.5) * 2.9, arc((u - 0.5) * 2 * half) - 0.02, (u - 0.5) * 2 * half], -1), 18, 1, m, closed=False, share="tympan", px=(384, 192), mesh="pierre", inside=(0, 9, 0))
    for k in range(6):
        for x in (-0.72, 0.72):
            ashlar(bone, (x - 0.71, 3.12, -half + 0.5 + k), (x + 0.71, 3.12, -half + 0.5 + k), 0.98, 0.18)


def bridge_parapet(bone):
    """Bout de parapet de 1,5 m le long de Z."""
    ashlar(bone, (0, 3.42, -0.74), (0, 3.42, 0.74), 0.28, 0.46)
    ashlar(bone, (0, 3.72, -0.75), (0, 3.72, 0.75), 0.38, 0.13)


def ex_voto(bone):
    """Mur du souvenir : chaînes d'angle, plaques, croix, couronne. Origine au sol, face au -Z."""
    for s in (-1, 1):
        for r in range(7):
            w = 0.35 if r % 2 else 0.55
            ashlar(bone, (s * (1.72 - w), -0.2 + 0.42 * r, -0.05), (s * 1.72, -0.2 + 0.42 * r, -0.05), 0.16, 0.39)
    ashlar(bone, (-1.9, 0.05, 0), (1.9, 0.05, 0), 0.32, 0.30)
    for k, (x, y) in enumerate(((-0.9, 1.5), (-0.25, 1.75), (0.45, 1.45), (1.05, 1.7), (-0.6, 0.95), (0.2, 1.05), (0.95, 1.0))):
        w, h, a = D.RNG.uniform(0.28, 0.42), D.RNG.uniform(0.20, 0.30), D.RNG.uniform(-0.08, 0.08)
        d = v3(math.cos(a), math.sin(a), 0)
        up = v3(-math.sin(a), math.cos(a), 0)
        ashlar(bone, v3(x, y, -0.03) - d * w / 2, v3(x, y, -0.03) + d * w / 2, 0.05, h, up=up, mesh="plaques")
        for j in range(2):
            iron_bar(bone, v3(x, y + 0.04 - 0.07 * j, -0.058) - d * w * (0.34 - 0.06 * j), v3(x, y + 0.04 - 0.07 * j, -0.058) + d * w * (0.34 - 0.06 * j), 0.006, 0.014, up=up)
    for k in range(3):
        c = v3(-1.2 + 1.1 * k, 0, -0.55 - 0.15 * (k % 2))
        beam(bone, c + [0, -0.1, 0], c + [0.02, 0.85, 0], 0.05, 0.06, "noir", up=(1, 0, 0))
        beam(bone, c + [-0.2, 0.61, 0], c + [0.2, 0.61, 0], 0.045, 0.055, "noir")
    petals = [C["flower_violet"] * 0.75, C["folk_paint"] * 1.05, C["grass"] * 0.75]
    for k in range(18):
        a = TAU * k / 18
        add(bone, f"fleur_{k}", D.sphere((0.05 + math.cos(a) * 0.28, 0.55 + math.sin(a) * 0.28, -0.12), (0.060, 0.060, 0.045), 0.5, k), 8, 5, lambda u, v, P, k=k: mul(petals[k % 3], 0.55 + 0.6 * np.abs(np.sin(u * TAU * 3) * np.cos(v * 9))),
            share=f"petale_{k % 3}", px=(48, 32), mesh="couronne")
    for k in range(6):
        candle(bone, (-0.9 + 0.36 * k, 0, -0.30 - 0.12 * (k % 2)), 0.12 + 0.036 * ((k * 3) % 6))


def bollard(bone):
    post(bone, (0, -1.2, 0), (0.05, 0.45, 0.02), 0.115, "noir", 0.085, nu=10, nv=5)
    t = np.linspace(0, TAU * 3, 37)
    rope(bone, np.stack([0.045 + np.cos(t) * 0.105, 0.12 + 0.032 * t / TAU, 0.015 + np.sin(t) * 0.105], -1), 0.017, 32)


def lantern_post(bone):
    """Poteau du chemin de halage : bras vers -Z, crochet à (0, 2,02, -0,43)."""
    post(bone, (0, -0.2, 0), (0, 2.18, 0), 0.075, "fonce", 0.058, nu=9, nv=4)
    beam(bone, (0, 2.06, 0.12), (0, 2.10, -0.52), 0.07, 0.08, "fonce")
    beam(bone, (0, 1.68, -0.03), (0, 2.05, -0.32), 0.05, 0.055, "fonce")
    ring(bone, (0, 2.03, -0.43), 0.028, 0.007, (0, 0, 1), (0, 1, 0), nv=8)


def hameau():
    items = [("maison_0", house, 5.0, 4.0, 2.4, "allumee"), ("maison_1", house, 4.6, 4.0, 2.3, "sombre"), ("maison_ruine", house, 5.5, 4.2, 2.5, "ruine"), ("cabane_ruine", house, 3.4, 2.8, 2.0, "ruine"),
             ("chapelle", chapel), ("grange", barn), ("puits", well), ("charrette", cart, False), ("charrette_renversee", cart, True), ("meule", haystack), ("tas_bois", woodpile), ("tonneau", barrel),
             ("cloture_poteau", fence_post), ("cloture_lisse", fence_rail), ("perche_linge", laundry_post), ("sillon", crop), ("muret", low_wall), ("portail", gate), ("tombe_croix", grave_cross),
             ("tombe_stele_0", grave_stone, 0), ("tombe_stele_1", grave_stone, 1), ("tombe_ouverte", open_grave), ("ossuaire", ossuary), ("calvaire_niche", shrine, True), ("calvaire_croix", shrine, False),
             ("gibet", gibbet), ("crane_pieu", skull_pike), ("cairn", cairn), ("lavoir", washhouse), ("moulin", mill), ("moulin_coursier", mill_race), ("moulin_roue", mill_wheel), ("pont_culee", bridge_abutment),
             ("pont_pile", bridge_pier), ("pont_travee", bridge_span), ("pont_parapet", bridge_parapet), ("ex_voto", ex_voto), ("borne", bollard), ("lanterne", lambda b: lantern(b, (0, 0, 0))), ("poteau_lanterne", lantern_post)]
    lay(items, {"maison": 0, "cabane": 0, "chapelle": 16, "grange": 16, "lavoir": 32, "moulin": 32, "pont": 48})


def lay(items, lines, step_small=2.7):
    """Pose les grands éléments par rangées et les petits devant."""
    x = {}
    for name, build, *args in items:
        z = next((v for k, v in lines.items() if name.startswith(k)), -9)
        step = 10.0 if z >= 0 else step_small
        if z < 0:
            n = x.get("petits", 0)
            x["petits"] = n + 1
            z, px = -8 - 4.0 * (n // 9), (n % 9 - 4) * step
        else:
            n = x.get(z, 0)
            x[z] = n + 1
            px = (n - 1.5) * step
        D.M.bone(name, None, (px, 1.2 if name.startswith("moulin_roue") else 0, z))
        element(name, build, *args, far=False)


if __name__ == "__main__":
    # Les autres modèles ont leur propre script : fonction build() (village.py garde son nom d'origine).
    if D.WHAT == "hameau":
        hameau()
    elif D.WHAT == "village":
        __import__("village").village()
    else:
        __import__(D.WHAT).build()
    D.finish({"folklore": "folklore", "animaux": "folklore", "abords": "abords", "flore": "abords"}.get(D.WHAT, "batiments"))
