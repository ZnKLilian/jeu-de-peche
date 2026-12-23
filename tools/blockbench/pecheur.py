"""Vieux pêcheur de nuit, lisse et texturé, pour Blockbench et pour le jeu.

  python tools/blockbench/pecheur.py [taille de texture] [ombres.png]   (demande numpy et pillow)

Mêmes os, mêmes longueurs et mêmes accessoires que scripts/fishing/fisher.gd et fisher_body.gd ; couleurs de
resources/palette.tres. Écrit art/pecheur/pecheur.bbmodel.
Mise à jour complète (ombres, modèle du jeu) : tools/blockbench/README.md.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bbkit import (TAU, Model, capsule, decal, ell, fbm, noise, rbox, rot, rows, smax, smin, smooth, spline, star, tube, v3)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
M = Model("pecheur", os.path.join(ROOT, "resources", "palette.tres"))
M.detail = 0.55
C = M.pal
RNG = np.random.default_rng(42)

SKIN, HAIR, COAT, WOOL = C["fisher_skin"] * v3(0.93, 0.89, 0.87), C["fisher_hair"] * 0.95, C["fisher_coat"] * 1.12, C["fisher_sweater"] * 1.15
PANTS, BOOTS, LEATHER, SCARF = C["fisher_trousers"] * 1.22, C["fisher_boots"] * 1.25, C["fisher_leather"] * 1.2, C["fisher_scarf"] * 1.1
FELT, BRASS, ROPE, BONE, MUD = C["fisher_hat"] * 1.2, C["fisher_brass"], C["folk_rope"], C["folk_bone"], C["hamlet_soil"]

EYE = v3(0.049, 0.176, -0.1115)
PHALANX, FINGERS, BENDS = (0.03, 0.025, 0.021), (0.95, 1.06, 1.0, 0.82), (0.78, 0.9, 0.72)

# --- Os (mêmes cotes que le jeu) ---------------------------------------------------------------------------------
M.bone("bassin", None, (0, 0.975, 0.02))
M.bone("buste", "bassin", (0, 0, 0), (-6, 0, 0))
M.bone("tete", "buste", (0, 0.6, -0.06), (2, 0, 0))
M.bone("chapeau", "tete", (0, 0.25, 0))
for side, sx in (("d", 1), ("g", -1)):
    M.bone("cuisse_" + side, "bassin", (sx * 0.1, -0.02, 0), (0, 0, sx * 2.5))
    M.bone("tibia_" + side, "cuisse_" + side, (0, -0.43, 0), (0, 0, -sx * 1.0))
    M.bone("pied_" + side, "tibia_" + side, (0, -0.43, 0), (0, -sx * 8, -sx * 1.5))
    M.bone("pan_" + side, "buste", (sx * 0.14, 0.07, -0.08))
    M.bone("epaule_" + side, "buste", (sx * 0.214, 0.5, -0.04), (9, 0, sx * 9))
    M.bone("coude_" + side, "epaule_" + side, (0, -0.29, 0), (14, 0, -sx * 2))
    M.bone("main_" + side, "coude_" + side, (0, -0.245, 0), (4, 0, -sx * 3))
    M.bone("epaulette_" + side, "buste", (sx * 0.214, 0.5, -0.04))
    # Doigts : articulations de FisherBody.build_hand, repliées comme au repos dans le jeu.
    for k in range(4):
        up = "main_" + side
        for j in range(3):
            at = (0, -0.082, -0.0295 + 0.0197 * k) if j == 0 else (0, -PHALANX[j - 1] * FINGERS[k], 0)
            up = M.bone(f"doigt_{side}_{k}_{j}", up, at, (0, 0, -sx * math.degrees(0.42 * BENDS[j])))
    M.bone(f"pouce_{side}_0", "main_" + side, (-sx * 0.008, -0.022, -0.034), (30, 0, -sx * 25))
    M.bone(f"pouce_{side}_1", f"pouce_{side}_0", (0, -0.036, 0), (0, 0, -sx * 18))
    # Visage mobile : paupières autour de l'œil, sourcils, moitiés de moustache.
    M.bone("paupiere_" + side, "tete", EYE * [sx, 1, 1])
    M.bone("sourcil_" + side, "tete", (sx * 0.054, 0.216, -0.143))
    M.bone("moustache_" + side, "tete", (sx * 0.004, 0.104, -0.155))
M.bone("machoire", "tete", (0, 0.130, -0.010))
M.bone("bouche", "tete", (0, 0.074, -0.142))


# --- Matières peintes --------------------------------------------------------------------------------------------
def mul(col, k):
    return np.asarray(col)[None, None] * np.asarray(k)[..., None]


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def wool(col, ribs=0, cols=34, rows_=40, wear=0.0):
    """Tricot : mailles en V, côtes en option."""
    def f(u, v, P):
        s = (u * cols) % 1.0
        t = (v * rows_ + np.abs(s - 0.5) * 0.9) % 1.0
        k = 0.80 + 0.26 * np.sin(math.pi * t) * (0.55 + 0.45 * np.abs(np.sin(TAU * s)))
        if ribs:
            k = k * (0.80 + 0.26 * (0.5 + 0.5 * np.cos(TAU * ribs * u)))
        k = k * (1 + 0.10 * fbm(P, 16, 3, 5))
        return mix(mul(col, k), mul(np.asarray(col) * 1.35, k), wear * smooth(0.1, 0.6, fbm(P, 9, 3, 9)))
    return f


def cloth(col, scale=1.0, dirt=None, edge=None, weave=0.05):
    """Toile : sergé fin, usure claire, salissures vers `dirt(P)`."""
    def f(u, v, P):
        k = 1 + weave * np.sin((P[..., 1] * 900 + (P[..., 0] + P[..., 2]) * 600) * scale)
        k = k * (1 + 0.16 * fbm(P, 7, 4, 2) + 0.06 * fbm(P, 60, 2, 3))
        out = mul(col, k)
        out = mix(out, np.asarray(col) * 1.5 + 0.03, 0.35 * smooth(0.15, 0.6, fbm(P, 12, 4, 21)))
        if edge:
            out = edge(out, u, v, P)
        if dirt:
            out = mix(out, MUD * 1.15, np.clip(dirt(P), 0, 1) * smooth(-0.35, 0.35, fbm(P, 22, 4, 8)))
        return out
    return f


def hide(col, stitch=False, shine=0.0):
    """Cuir : grain, bords assombris, points de couture clairs près du bord (pièces rapportées)."""
    def f(u, v, P):
        g = np.abs(noise(P, 170, 4)) * 0.5 + np.abs(noise(P, 330, 6)) * 0.35
        out = mul(col, 0.94 + 0.22 * g + 0.20 * fbm(P, 14, 4, 12))
        out = mix(out, np.asarray(col) * 1.6 + 0.02, 0.4 * smooth(0.25, 0.6, fbm(P, 20, 3, 31)))
        return seam(out, u, v) if stitch else out
    return f


def seam(out, u, v, col=None, n=30, at=0.60):
    """Bord d'une pièce : ourlet sombre et points de fil."""
    out = out * (1 - 0.35 * smooth(0.72, 0.86, v))[..., None]
    line = smooth(0.05, 0.02, np.abs(v - at)) * smooth(0.30, 0.22, np.abs((u * n) % 1.0 - 0.5))
    return mix(out, ROPE * 1.25 if col is None else col, line * 0.9)


def rubber(u, v, P):
    out = mul(BOOTS, 1 + 0.16 * fbm(P, 9, 3, 7))
    return mix(out, BOOTS * 1.9 + 0.02, 0.3 * smooth(0.3, 0.6, fbm(P * [1, 0.35, 1], 40, 3, 17)))


def metal(col, patina=0.35):
    def f(u, v, P):
        out = mul(col, 1.05 + 0.18 * fbm(P, 50, 3, 3))
        return mix(out, np.asarray(col) * 0.45, patina * smooth(0.0, 0.5, fbm(P, 70, 3, 13)))
    return f


def plain(col, amount=0.08, freq=40):
    return lambda u, v, P: mul(col, 1 + amount * fbm(P, freq, 3, 1))


def lock(col, tip=0.10, seed=0):
    """Mèche : filets sur la longueur, pointe plus claire."""
    def f(u, v, P):
        q = np.stack([u * 9, v * 0.7, np.full_like(u, seed * 3.7)], -1)
        return mul(col, (0.84 + 0.20 * smooth(0, 0.6, v)) * (1 + 0.30 * noise(q, 1.6, seed)) + tip * v)
    return f


def felt(u, v, P):
    out = mul(FELT, 1 + 0.20 * fbm(P, 9, 4, 3) + 0.10 * noise(P * [1, 2, 1], 210, 5))
    return mix(out, FELT * 1.45 + 0.02, 0.45 * smooth(0.12, 0.5, fbm(P, 14, 4, 44)))


# --- Aides ------------------------------------------------------------------------------------------------------
def lathe(profile, center=(0, 0, 0), basis=None, squash=1.0, soft=False):
    """Révolution autour de Y ; profil (rayon, hauteur). soft : profil lissé."""
    pr, c, B = np.asarray(profile, float), np.asarray(center, float), np.eye(3) if basis is None else basis
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))])
    d /= d[-1]

    def f(u, v):
        q = spline(pr, v) if soft else np.stack([np.interp(v, d, pr[:, 0]), np.interp(v, d, pr[:, 1])], -1)
        a = u * TAU
        return c + np.stack([np.cos(a) * q[..., 0], q[..., 1], np.sin(a) * q[..., 0] * squash], -1) @ B.T
    return f, d


def add_lathe(bone, name, profile, nu, color, center=(0, 0, 0), basis=None, mesh=None, density=1.0, squash=1.0):
    f, d = lathe(profile, center, basis, squash)
    M.add(bone, name, f, nu, 0, color, vs=d, mesh=mesh, density=density)


def rod(bone, name, pts, r, color, nu=8, nv=8, mesh=None, caps=(0.06, 0.06), density=1.0, rz=None, disp=None, power=2.0):
    M.add(bone, name, tube(pts, r if np.ndim(r) else [r, r], rz, disp, caps, power=power), nu, 0, color,
          vs=rows(nv, *caps), mesh=mesh, density=density)


def patch(bone, name, surf, uc, vc, du, dv, h, color, mesh=None, nu=24, density=1.2, power=5.0):
    M.add(bone, name, decal(surf, uc, vc, du, dv, h, power), nu, 0, color, vs=[0, 0.35, 0.62, 0.70, 0.80, 0.90, 0.96, 1.0],
          mesh=mesh, density=density)


def folds(items):
    """Plis de tissu : bourrelets obliques. (hauteur, largeur, force, tours, phase)"""
    def d(u, v):
        out = 0.0
        for at, w, k, turns, ph in items:
            x = (v - at - 0.35 * w * np.sin(TAU * u * turns + ph)) / w
            out = out + k * np.exp(-x * x * 4) * (0.55 + 0.45 * np.cos(TAU * u + ph * 1.7))
        return out
    return d


TILT = rot("x", -0.12)


def moved(bone, parent, f):
    """Nappe écrite dans le repère de `parent`, rattachée à `bone`."""
    d = M.bones[bone]["origin"] - M.bones[parent]["origin"]
    return lambda u, v: f(u, v) - d


def tilted(f):
    return lambda u, v: f(u, v) @ TILT.T


# --- Bassin et jambes --------------------------------------------------------------------------------------------
def pelvis_sdf(p):
    d = ell(p, (0, 0.0, 0), (0.172, 0.115, 0.146))
    for sx in (-1, 1):
        d = smin(d, capsule(p, (sx * 0.085, 0, 0.0), (sx * 0.1, -0.13, 0.0), 0.094, 0.092), 0.05)
        d = smin(d, ell(p, (sx * 0.07, -0.03, 0.075), (0.085, 0.09, 0.08)), 0.04)
    return smax(d, p[..., 1] - 0.014, 0.02)


def pelvis_paint(out, u, v, P):
    fly = smooth(0.004, 0.0015, np.abs(P[..., 0] - 0.012)) * (P[..., 2] < 0) * (P[..., 1] > -0.09)
    side = smooth(0.004, 0.0015, np.abs(P[..., 2])) * (np.abs(P[..., 0]) > 0.1)
    return out * (1 - 0.45 * np.maximum(fly, side))[..., None]


M.add("bassin", "bassin", star(pelvis_sdf, (0, -0.03, 0)), 40, 24, cloth(PANTS, edge=pelvis_paint), ao=0.35)

for side, sx in (("d", 1), ("g", -1)):
    hip, knee, ankle = "cuisse_" + side, "tibia_" + side, "pied_" + side

    def side_seam(out, u, v, P, sx=sx):
        s = smooth(0.0045, 0.0015, np.abs(P[..., 2])) * (P[..., 0] * sx > 0)
        th = smooth(0.0035, 0.0015, np.abs(np.abs(P[..., 2]) - 0.009)) * (P[..., 0] * sx > 0) * ((P[..., 1] * 110) % 1.0 < 0.6)
        return mix(out * (1 - 0.5 * s)[..., None], PANTS * 1.8 + 0.04, 0.7 * th)
    thigh = tube([(0, 0.055, 0), (0, -0.13, -0.006), (0, -0.31, -0.010), (0, -0.505, 0.002)], [0.082, 0.099, 0.087, 0.081],
                 [0.086, 0.104, 0.090, 0.083],
                 folds([(0.20, 0.10, 0.005, 1, 0.5), (0.33, 0.08, 0.004, 1, 2.4), (0.62, 0.08, 0.004, 1, 5.0), (0.78, 0.07, 0.008, 1, 4.0), (0.88, 0.06, 0.009, 2, 1.0),
                        (0.96, 0.05, 0.004, 1, 3.0)]), caps=(0.12, 0.13))
    M.add(hip, "cuisse_" + side, thigh, 28, 0, cloth(PANTS, dirt=lambda P: smooth(-0.30, -0.5, P[..., 1]) * 0.25, edge=side_seam), ao=0.22, vs=rows(12, 0.12, 0.13))
    front = 0.75 if False else None
    # Direction « avant » du tube : angle où -Z est atteint.
    ring = thigh(np.linspace(0, 1, 128, endpoint=False), np.full(128, 0.8))
    uf = float(np.argmin(ring[:, 2])) / 128
    uo = float(np.argmax(ring[:, 0] * sx)) / 128
    patch(hip, "genouillere_" + side, thigh, uf, 0.80, 0.10, 0.095, 0.007,
          lambda u, v, P: seam(cloth(PANTS * 1.45, weave=0)(u, v, P), u, v, n=26), density=1.5)
    if sx > 0:
        patch(hip, "poche_cuisse", thigh, uo, 0.47, 0.095, 0.115, 0.022, lambda u, v, P: seam(cloth(PANTS * 1.15, weave=0)(u, v, P), u, v, n=30, at=0.5), nu=28)
        patch(hip, "rabat_cuisse", thigh, uo, 0.380, 0.102, 0.038, 0.030, lambda u, v, P: seam(cloth(PANTS * 0.95, weave=0)(u, v, P), u, v, n=26, at=0.5), nu=28)
        P0 = thigh(np.array([uo]), np.array([0.396]))[0]
        M.add(hip, "bouton_cuisse", rbox(P0 + v3(0.032, 0, 0), (0.008, 0.015, 0.015), power=2.4), 12, 6, metal(BRASS))

    # Bas du pantalon, bouffant au-dessus de la botte.
    M.add(knee, "pantalon_bas_" + side, tube([(0, 0.074, 0), (0, -0.02, -0.002), (0, -0.09, 0), (0, -0.135, 0)], [0.076, 0.082, 0.091, 0.074], None,
          folds([(0.45, 0.10, 0.005, 1, 1.0), (0.68, 0.09, 0.007, 2, 0.3), (0.85, 0.08, 0.006, 1, 3.5)]), caps=(0.34, 0)), 28, 0, cloth(PANTS, edge=side_seam), vs=rows(8, 0.34, 0), ao=0.25)

    # Botte de caoutchouc : tige, revers retourné, sangle, boucle.
    def splash(P):
        return smooth(-0.20, -0.46, P[..., 1])

    def boot_col(u, v, P, sx=sx):
        m = 0.75 * smooth(0.0, 0.30, fbm(P * [1, 0.6, 1], 30, 4, 3 + sx) - 0.50 + 0.62 * splash(P) ** 2)
        return mix(rubber(u, v, P), MUD * (0.95 + 0.3 * fbm(P, 60, 2, 2))[..., None], m)
    shaft = tube([(0, -0.10, 0), (0, -0.20, 0.002), (0, -0.31, 0.006), (0, -0.40, 0.0), (0, -0.47, -0.012)],
                 [0.083, 0.081, 0.077, 0.070, 0.070], [0.086, 0.086, 0.083, 0.076, 0.082],
                 folds([(0.62, 0.07, 0.0035, 1, 0.0), (0.74, 0.07, 0.0045, 1, 2.6), (0.86, 0.06, 0.004, 1, 0.8)]))
    M.add(knee, "botte_" + side, shaft, 28, 20, boot_col)
    add_lathe(knee, "revers_" + side, [(0.080, -0.092), (0.086, -0.082), (0.094, -0.084), (0.099, -0.094), (0.100, -0.140), (0.098, -0.150),
              (0.092, -0.153), (0.082, -0.148)], 28, lambda u, v, P: mix(rubber(u, v, P) * 1.35, BOOTS * 2.3, 0.35 * smooth(0.012, 0.0, np.abs(P[..., 1] + 0.088))),
              squash=1.04)
    add_lathe(knee, "sangle_" + side, [(0.078, -0.172), (0.0885, -0.174), (0.0895, -0.178), (0.0895, -0.194), (0.0885, -0.198), (0.078, -0.20)], 28,
              hide(LEATHER), squash=1.05, density=1.2)
    t = np.linspace(0, TAU, 21)
    rod(knee, "boucle_" + side, np.stack([np.full(21, sx * 0.092), -0.186 + 0.019 * np.clip(1.35 * np.sin(t), -1, 1), 0.016 * np.clip(1.35 * np.cos(t), -1, 1)], -1),
        0.0032, metal(BRASS), 6, 20, caps=(0, 0))

    # Pied : volume sculpté, puis semelle épaisse à talon et crampons.
    def foot_sdf(p):
        d = capsule(p, (0, 0.05, 0.0), (0, -0.03, 0.005), 0.071, 0.066)
        d = smin(d, ell(p, (0, -0.045, 0.030), (0.060, 0.048, 0.055)), 0.04)
        d = smin(d, capsule(p, (0, -0.035, -0.04), (0, -0.050, -0.145), 0.060, 0.058), 0.045)
        d = smin(d, ell(p, (0, -0.048, -0.165), (0.068, 0.052, 0.066)), 0.03)
        return smax(d, -0.078 - p[..., 1], 0.012)

    def foot_col(u, v, P):
        out = rubber(u, v, P)
        toe = smooth(0.004, 0.001, np.abs(P[..., 2] + 0.115 + 0.8 * P[..., 0] ** 2 * 6))
        out = out * (1 - 0.4 * toe)[..., None]
        m = 0.85 * smooth(0.0, 0.32, fbm(P, 30, 4, 5 + sx) + 0.60 * smooth(-0.01, -0.080, P[..., 1]) - 0.30)
        return mix(out, MUD * (0.95 + 0.3 * fbm(P, 60, 2, 2))[..., None], m)
    M.add(ankle, "pied_" + side, star(foot_sdf, (0, -0.03, -0.06)), 40, 24, foot_col)

    def outline(a, grow):
        """Contour de semelle vu de dessus : talon rond, cambrure, avant large."""
        z = -0.063 - 0.158 * np.cos(a)
        w = 0.056 + 0.017 * smooth(-0.05, -0.15, z) - 0.006 * np.exp(-((z + 0.01) / 0.035) ** 2)
        s = np.sin(a)
        x = w * np.sign(s) * np.abs(s) ** 0.62
        return x * (1 + grow / 0.07), -0.063 + (z + 0.063) * (1 + grow / 0.158)

    def sole(u, v):
        a = u * TAU
        pr = np.array([(-0.07, -0.070), (0.004, -0.070), (0.007, -0.074), (0.007, -0.086), (0.004, -0.0885), (0.004, -0.100), (0.0, -0.103), (-0.07, -0.103)])
        d = np.linspace(0, 1, 8)
        g, y = np.interp(v, d, pr[:, 0]), np.interp(v, d, pr[:, 1])
        x, z = outline(a, 0.0)
        lug = (v > 0.6) * (v < 0.9) * 0.004 * np.sign(np.sin(a * 22))
        k = np.clip(1 + (g - lug) / 0.07, 0, 2)
        x2, z2 = x * k, -0.063 + (z + 0.063) * np.clip(1 + (g - lug) / 0.158 if False else np.where(g < -0.05, 0, 1 + (g - lug) / 0.158), 0, 2)
        arch = 0.008 * np.exp(-((z2 - 0.0) / 0.022) ** 2) * (v > 0.7)
        return np.stack([x2, y + arch, z2], -1)
    M.add(ankle, "semelle_" + side, sole, 66, 7, lambda u, v, P: mix(mul(BOOTS * 0.62, 1 + 0.2 * fbm(P, 30, 3, 2)), MUD * 1.1,
          0.6 * smooth(-0.05, 0.4, fbm(P, 24, 3, 6))), fixed=True)

# --- Buste : pull, veste, écharpe ---------------------------------------------------------------------------------
Y_T = np.array([0.012, 0.10, 0.22, 0.34, 0.44, 0.52, 0.575, 0.615])


def torso_r(y, dx=0.0):
    rx = spline([0.163, 0.170, 0.176, 0.186, 0.188, 0.168, 0.110, 0.074], np.interp(y, Y_T, np.linspace(0, 1, 8)))[..., 0]
    rz = spline([0.138, 0.146, 0.152, 0.158, 0.150, 0.124, 0.090, 0.068], np.interp(y, Y_T, np.linspace(0, 1, 8)))[..., 0]
    return rx + dx, rz + dx


def hunch(y, back):
    """Dos rond des vieux pêcheurs."""
    return 0.026 * np.exp(-((y - 0.43) / 0.11) ** 2) * np.clip(back, 0, 1) ** 1.5


def torso(u, v):
    y = np.interp(v, np.linspace(0, 1, 8), Y_T)
    rx, rz = torso_r(y)
    a = u * TAU
    belly = 0.012 * np.exp(-((y - 0.17) / 0.09) ** 2) * np.clip(-np.sin(a), 0, 1) ** 2 + hunch(y, np.sin(a))
    return np.stack([np.cos(a) * (rx + belly), y, np.sin(a) * (rz + belly)], -1)


M.add("buste", "pull", tilted(torso), 48, 26, wool(WOOL, ribs=22, cols=88, rows_=62), density=1.1)

GAP = 0.30          # demi-ouverture devant
SPLIT = 1.25        # angle des coutures de côté, mesuré depuis l'avant


def coat_at(a, y, off=0.0):
    """Veste : a = angle depuis l'avant (positif vers la droite du personnage), y = hauteur."""
    rx, rz = torso_r(y, 0.017 + off)
    flare = 0.016 * smooth(0.22, 0.03, y)
    fold = 0.0055 * np.sin(a * 5 + y * 9) * smooth(0.30, 0.05, y) + 0.004 * np.sin(a * 3 - y * 34 + 1) * smooth(0.10, 0.3, y) * smooth(0.5, 0.36, y)
    pull = 0.006 * np.exp(-((y - 0.40) / 0.05) ** 2) * np.sin(a * 2 + y * 60) * smooth(0.6, 1.4, np.abs(a))
    belly = 0.012 * np.exp(-((y - 0.17) / 0.09) ** 2) * np.clip(np.cos(a), 0, 1) ** 2 + hunch(y, -np.cos(a))
    r = flare + fold + pull + belly
    return np.stack([np.sin(a) * (rx + r), y, -np.cos(a) * (rz + r)], -1)


def coat_piece(a0, a1):
    """Pan de veste épais : dehors, tranche arrondie, doublure."""
    def f(u, v):
        a = a0 + (a1 - a0) * u
        y0, y1 = 0.052, 0.585
        w = np.interp(v, [0, 0.12, 0.17, 0.20, 1.0], [0.16, 0.0, 0.0, 0.0, 1.0])
        off = np.interp(v, [0, 0.12, 0.15, 0.17, 0.20, 1.0], [-0.011, -0.011, -0.007, 0.0, 0.002, 0.0])
        lip = np.interp(v, [0, 0.12, 0.15, 0.18, 0.22, 1.0], [0, 0.0, -0.005, -0.004, 0.0, 0.0])
        # L'encolure s'ouvre devant : le haut du pan descend vers l'ouverture.
        top = y1 - 0.075 * smooth(0.85, GAP, np.abs(a))
        return coat_at(a, y0 + (top - y0) * w + lip, off)
    return f


def coat_col(u, v, P, k=1.0):
    y = P[..., 1]
    out = mul(COAT * k, 1 + 0.22 * fbm(P, 6, 4, 3) + 0.06 * fbm(P, 75, 2, 6))
    out = mix(out, COAT * 1.75 + 0.03, 0.42 * smooth(0.08, 0.5, fbm(P, 11, 5, 27)))            # cire usée
    out = mix(out, COAT * 0.55, 0.5 * smooth(0.18, 0.55, fbm(P * [1, 0.5, 1], 9, 4, 61)))     # taches sombres
    out = mix(out, MUD * 1.2, 0.45 * smooth(0.20, 0.04, y + 0.05 * fbm(P, 14, 3, 71)) * smooth(-0.2, 0.4, fbm(P, 20, 4, 72)))   # bas crotté
    out = out * (1 - 0.30 * smooth(0.012, 0.0, np.abs(fbm(P * [1, 0.45, 1], 7, 3, 33))) )[..., None]     # cassures de la cire
    hem = smooth(0.0022, 0.0009, np.abs(y - 0.082)) * ((np.arctan2(P[..., 0], P[..., 2]) * 60) % 1.0 < 0.62)
    return mix(out, ROPE * 1.05, 0.65 * hem) * np.where(v < 0.13, 0.6, 1.0)[..., None]


VC = [0, 0.12, 0.15, 0.17, 0.20] + list(np.linspace(0.24, 1, 19))
M.add("buste", "veste_dos", tilted(coat_piece(SPLIT, TAU - SPLIT)), 40, 0, coat_col, closed=False, vs=VC, density=1.15, inside=(0, 0.3, 0))
for side, sx in (("d", 1), ("g", -1)):
    bone = "pan_" + side
    org = M.bones[bone]["origin"] - M.bones["buste"]["origin"]
    piece = coat_piece(GAP * sx, SPLIT * sx)
    local = lambda u, v, piece=piece, org=org: piece(u, v) @ TILT.T - org
    M.add(bone, "pan_" + side, local, 15, 0, coat_col, closed=False, vs=VC, density=1.15, inside=TILT @ v3(0, 0.3, 0) - org)

    def edge_line(a, y0, y1, off, n=24, org=org):
        y = np.linspace(y0, y1, n)
        return coat_at(np.full(n, a), y, off) @ TILT.T - org
    aa = np.linspace(GAP, SPLIT, 14)
    neck = coat_at(aa * sx, 0.585 - 0.075 * smooth(0.85, GAP, aa), -0.002) @ TILT.T - org
    trim = np.vstack([edge_line(GAP * sx, 0.047, 0.50, -0.003), neck])
    rod(bone, "bordure_" + side, trim, 0.0075, lambda u, v, P: mul(COAT * 0.72, 1 + 0.15 * fbm(P, 30, 3, 2)), 10, 40, caps=(0.02, 0.02))
    rod("buste", "couture_" + side, edge_line(SPLIT * sx, 0.055, 0.56, 0.0, org=v3(0, 0, 0)), 0.0042, plain(COAT * 0.62), 8, 22, caps=(0.02, 0.02))
    # Poches à soufflet et rabats boutonnés.
    surf = lambda u, v, sx=sx, org=org: coat_at((GAP + (SPLIT - GAP) * u) * sx, 0.05 + 0.5 * v) @ TILT.T - org
    for k, (uc, vc, du, dv) in enumerate([(0.47, 0.20, 0.32, 0.115), (0.43, 0.61, 0.25, 0.095)]):
        patch(bone, f"poche_{k}_{side}", surf, uc, vc, du, dv, 0.017, lambda u, v, P: seam(coat_col(np.ones_like(u), np.ones_like(v), P, 1.12), u, v, n=30), nu=28)
        patch(bone, f"rabat_{k}_{side}", surf, uc, vc + dv * 0.74, du * 1.07, dv * 0.38, 0.025,
              lambda u, v, P: seam(coat_col(np.ones_like(u), np.ones_like(v), P, 0.92), u, v, n=30), nu=28)
        q = surf(np.array([uc]), np.array([vc + dv * 0.55]))[0]
        n = q + org - v3(0, q[1] + org[1], 0)
        n /= np.linalg.norm(n)
        M.add(bone, f"bouton_{k}_{side}", rbox(q + n * 0.027, (0.016, 0.016, 0.009), rot("y", -math.atan2(n[0], -n[2])), 2.5), 12, 6, metal(BRASS))
    # Brandebourgs : olives de bois à gauche, boucles de corde à droite.
    for k in range(3):
        y = 0.16 + 0.125 * k
        q = coat_at(np.array([GAP * sx]), np.array([y]), 0.008)[0] @ TILT.T - org
        if sx < 0:
            rod(bone, f"olive_{k}", [q + v3(-0.010, 0, -0.002), q + v3(0.010, 0, -0.008), q + v3(0.030, 0, -0.008)], [0.006, 0.0085, 0.006], hide(LEATHER * 1.7), 10, 5, caps=(0.2, 0.2))
        for j, dy in enumerate((-0.007, 0.007)):
            rod(bone, f"corde_{side}_{k}_{j}", [q + v3(sx * 0.05, dy * 0.6, 0.004), q + v3(sx * 0.02, dy, -0.004), q + v3(-sx * 0.012, dy, -0.006)], 0.0028,
                plain(ROPE * 1.2, 0.3, 260), 6, 5, caps=(0.1, 0.1))
    # Emmanchure : épaulette souple qui coiffe la manche.
    B = M.bones["epaule_" + side]["origin"] - M.bones["buste"]["origin"]
    cap = tube([B + v3(-sx * 0.105, 0.026, 0.0), B + v3(-sx * 0.060, 0.018, 0.0), B + v3(-sx * 0.014, -0.006, 0), B + v3(sx * 0.010, -0.050, 0), B + v3(sx * 0.021, -0.092, -0.003)],
               [0.044, 0.060, 0.067, 0.071, 0.076], [0.058, 0.074, 0.077, 0.077, 0.081], folds([(0.62, 0.10, 0.005, 2, 1.0), (0.82, 0.08, 0.005, 1, 2.0)]))
    M.add("epaulette_" + side, "epaulette_" + side, moved("epaulette_" + side, "buste", cap), 28, 16, lambda u, v, P: coat_col(np.ones_like(u), np.ones_like(v), P) * (1 - 0.35 * smooth(0.02, 0.0, np.abs(v - 0.93)))[..., None])
    ring = np.array([cap(np.array([x]), np.array([0.985]))[0] for x in np.linspace(0, 1, 25)])
    rod("epaulette_" + side, "ourlet_" + side, ring - B, 0.0065, plain(COAT * 0.72), 8, 24, caps=(0, 0))

# Mouche piquée sur la poche de poitrine gauche, pièce de toile en bas du pan droit.
org = M.bones["pan_g"]["origin"] - M.bones["buste"]["origin"]
fly_at = coat_at(np.array([-0.62]), np.array([0.437]), 0.027)[0] @ TILT.T - org
rod("pan_g", "mouche_poche_corps", [fly_at + v3(0, -0.013, 0), fly_at + v3(0, 0, -0.004), fly_at + v3(0, 0.014, 0)], [0.004, 0.0085, 0.005],
    lambda u, v, P: mul(C["folk_cloth"], 0.7 + 0.5 * ((v * 7) % 1.0)), 10, 6, caps=(0.2, 0.2), mesh="mouche_poche")
for j in range(5):
    s = (j - 2) * 0.008
    M.add("pan_g", f"mouche_poche_{j}", tube([fly_at + v3(0, 0.008, 0), fly_at + v3(s * 0.8, 0.024, -0.007), fly_at + v3(s * 1.7, 0.040, -0.008)], [0.003, 0.005, 0.0006], [0.0012, 0.0016, 0.0004]), 6, 4,
          plain((C["crow_feather"] + 0.10) if j % 2 else C["owl_feather"] * 1.2, 0.3, 200), mesh="mouche_poche")
org = M.bones["pan_d"]["origin"] - M.bones["buste"]["origin"]
patch("pan_d", "piece_pan", lambda u, v, org=org: coat_at(0.36 + 0.9 * u, 0.05 + 0.5 * v) @ TILT.T - org, 0.80, 0.385, 0.085, 0.060, 0.005,
      lambda u, v, P: seam(cloth(COAT * 1.55, weave=0)(u, v, P), u, v, n=20), density=1.4)

# Pièce cousue dans le dos.
back = lambda u, v: coat_at(math.pi + (u - 0.5) * 1.6, 0.05 + 0.5 * v) @ TILT.T
patch("buste", "piece_dos", back, 0.33, 0.46, 0.15, 0.105, 0.005, lambda u, v, P: seam(cloth(COAT * 1.4, weave=0)(u, v, P), u, v, n=24), density=1.4)
# Capuche roulée sous le col, qui file en revers jusqu'à l'ouverture.
a = np.linspace(-2.35, 2.35, 15) + math.pi
hood = np.stack([0.112 * np.sin(a), 0.572 + 0.018 * np.cos((a - math.pi) * 0.9) - 0.060 * smooth(1.2, 2.35, np.abs(a - math.pi)),
                 -0.103 * np.cos(a) - 0.006 - 0.030 * smooth(1.3, 2.35, np.abs(a - math.pi))], -1) @ TILT.T
M.add("buste", "capuche", tube(hood, [0.010, 0.026, 0.040, 0.050, 0.052, 0.050, 0.040, 0.026, 0.010], [0.012, 0.024, 0.034, 0.041, 0.043, 0.041, 0.034, 0.024, 0.012],
      lambda u, v: 0.0045 * np.sin(v * 46 + 3 * np.sin(u * TAU)) + 0.003 * np.sin(u * TAU * 3 + v * 9), caps=(0.05, 0.05)), 20, 0,
      lambda u, v, P: coat_col(np.ones_like(u), np.ones_like(v), P, 0.9), vs=rows(40, 0.05, 0.05))

# Cou, col roulé, écharpe.
M.add("buste", "cou", tilted(tube([(0, 0.55, 0), (0, 0.72, -0.012)], [0.062, 0.060])), 20, 4, plain(SKIN * 0.85))
add = [(0.070, 0.575), (0.088, 0.580), (0.097, 0.600), (0.096, 0.630), (0.088, 0.648), (0.075, 0.652), (0.066, 0.640)]
f, d = lathe(add, squash=0.95, soft=True)
M.add("buste", "col_roule", lambda u, v: (f(u, v) * (1 + 0.02 * np.cos(u * TAU * 26)[..., None] * [1, 0, 1])) @ TILT.T, 78, 9, wool(WOOL * 1.12, ribs=26, cols=52, rows_=9), fixed=True)


def scarf_col(cols, rows_):
    base = wool(SCARF, cols=cols, rows_=rows_, wear=0.3)
    return lambda u, v, P: base(u, v, P) * (1 - 0.32 * smooth(0.32, 0.18, np.abs((v * rows_ / 11) % 1.0 - 0.5)))[..., None]


for k, (r, y, tk, ph) in enumerate([(0.116, 0.600, 0.026, 0.3), (0.106, 0.634, 0.023, 1.9)]):
    t = np.linspace(0, TAU, 33)
    loop = np.stack([r * np.cos(t), y + 0.010 * np.sin(t + ph) + 0.004 * np.sin(3 * t), r * 0.95 * np.sin(t)], -1) @ TILT.T
    M.add("buste", f"echarpe_{k}", tube(loop, [tk * 0.72] * 2, [tk] * 2, lambda u, v, ph=ph: 0.0035 * np.sin(u * TAU * 4 + v * 17 + ph) + 0.003 * np.sin(v * 40 + 2 * np.sin(u * TAU))),
          16, 48, scarf_col(12, 88))
knot = v3(-0.052, 0.590, -0.121) @ TILT.T
M.add("buste", "echarpe_noeud", star(lambda p: smin(ell(p, knot, (0.033, 0.030, 0.026)), ell(p, knot + v3(0.012, -0.016, -0.006), (0.021, 0.024, 0.020)), 0.012), knot, reach=0.09),
      18, 12, scarf_col(12, 14))
for k, (x, y, ph) in enumerate([(-0.072, 0.335, 0.0), (-0.024, 0.285, 1.6)]):
    pts = np.array([knot, knot + v3(-0.004 + 0.012 * k, -0.045, -0.014), TILT @ v3(x * 0.95, 0.46, -0.183), TILT @ v3(x, y + 0.05, -0.196 - 0.004 * k), TILT @ v3(x + 0.004, y, -0.196 - 0.004 * k)])
    tail = tube(pts, [0.016, 0.024, 0.029, 0.031, 0.031], [0.012, 0.008, 0.006, 0.0055, 0.005], lambda u, v, ph=ph: 0.0022 * np.sin(v * 13 + ph) * np.cos(u * TAU * 2), power=2.6)
    # Section large tournée vers l'avant.
    ring = tail(np.linspace(0, 1, 64, endpoint=False), np.full(64, 0.7))
    if np.ptp(ring[:, 2]) > np.ptp(ring[:, 0]):
        tail = tube(pts, [0.012, 0.008, 0.006, 0.0055, 0.005], [0.016, 0.024, 0.029, 0.031, 0.031], power=2.6)
    M.add("buste", f"echarpe_pan_{k}", tail, 16, 16, scarf_col(18, 40))
    for j in range(8):
        p = TILT @ v3(x - 0.022 + 0.0075 * j, y + 0.004, -0.196 - 0.004 * k)
        rod("buste", f"frange_{k}_{j}", [p, p + v3(0.001 * (j - 3), -0.018, -0.001), p + v3(0.0022 * (j - 3) + RNG.uniform(-.003, .003), -0.036 - RNG.uniform(0, .01), 0.002)],
            [0.0032, 0.0034, 0.0015], plain(SCARF * 0.9, 0.3, 200), 5, 3, mesh=f"franges_{k}", caps=(0, 0.2))

# Talisman : poisson d'os au bout d'une cordelette.
ch = TILT @ v3(0.036, 0.352, -0.186)
rod("buste", "cordelette", [TILT @ v3(0.052, 0.585, -0.118), TILT @ v3(0.047, 0.50, -0.166), TILT @ v3(0.040, 0.42, -0.181), ch + v3(0, 0.030, 0)], 0.0022, plain(ROPE * 1.3, 0.3, 300), 6, 12)
M.add("buste", "talisman", star(lambda p: smin(ell(p, ch, (0.0125, 0.031, 0.0065)), ell(p, ch - v3(0, 0.038, 0), (0.015 , 0.009, 0.004)), 0.010), ch - v3(0, 0.012, 0), reach=0.07), 20, 18,
      lambda u, v, P: mix(mix(mul(BONE * 1.1, 1 + 0.12 * fbm(P, 120, 3, 2)), BONE * 0.5, 0.6 * smooth(0.0016, 0.0006, np.abs((P[..., 1] * 150 + np.abs(P[..., 0] - ch[0]) * 160) % 1.0 - 0.5) * 0.004) * (P[..., 1] < ch[1])),
                          C["folk_paint"], smooth(0.0045, 0.0032, np.hypot(P[..., 0] - ch[0], P[..., 1] - ch[1] - 0.017))), density=2.2)

# Ceinture, boucle, couteau, bourse.
t = np.linspace(0, TAU, 41)
belt = lambda u, v: np.stack([np.cos(u * TAU) * (0.170 + np.interp(v, [0, .1, .2, .8, .9, 1], [0, .011, .013, .013, .011, 0])), np.interp(v, [0, .1, .2, .8, .9, 1], [0.0, 0.0, 0.004, 0.046, 0.05, 0.05]),
                              np.sin(u * TAU) * (0.145 + np.interp(v, [0, .1, .2, .8, .9, 1], [0, .011, .013, .013, .011, 0]))], -1) @ TILT.T


def belt_col(u, v, P):
    out = hide(LEATHER)(u, v, P)
    line = smooth(0.05, 0.02, np.abs(np.abs(v - 0.5) - 0.24)) * ((u * 120) % 1.0 < 0.6)
    hole = smooth(0.0040, 0.0028, np.hypot((P[..., 0] - 0.055 - 0.02 * np.round((P[..., 0] - 0.055) / 0.02)), P[..., 1] - 0.043)) * (P[..., 2] < 0) * (np.abs(P[..., 0] - 0.075) < 0.032)
    return mix(mix(out, ROPE * 1.2, 0.7 * line), LEATHER * 0.2, hole)


M.add("buste", "ceinture", belt, 44, 0, belt_col, vs=[0, .1, .2, .5, .8, .9, 1], density=1.2)
bk = TILT @ v3(0, 0.025, -0.163)
rod("buste", "boucle_ceinture", np.stack([bk[0] + 0.033 * np.clip(1.4 * np.cos(t), -1, 1), bk[1] + 0.028 * np.clip(1.4 * np.sin(t), -1, 1), np.full(41, bk[2])], -1), 0.0052, metal(BRASS * 1.1), 8, 40, caps=(0, 0))
rod("buste", "ardillon", [bk + v3(-0.033, 0, -0.004), bk + v3(0, 0, -0.008), bk + v3(0.034, 0, -0.005)], 0.0032, metal(BRASS * 1.1), 6, 6)
kb = rot("z", 0.16) @ rot("y", 0.0)
kp = TILT @ v3(0.196, -0.035, 0.045)
rod("buste", "etui", [kp + kb @ v3(0, 0.085, 0), kp + kb @ v3(0, 0.0, 0), kp + kb @ v3(0, -0.10, 0.006)], [0.012, 0.012, 0.007], hide(LEATHER * 0.85), 16, 14, rz=[0.027, 0.025, 0.012], caps=(0.03, 0.12), power=2.6)
rod("buste", "manche_couteau", [kp + kb @ v3(0, 0.080, 0), kp + kb @ v3(0, 0.12, -0.002), kp + kb @ v3(0, 0.185, 0.004)], [0.0125, 0.0145, 0.0155], plain(BONE * 0.82, 0.35, 30), 14, 10, rz=[0.015, 0.0165, 0.018], caps=(0.04, 0.1))
add_lathe("buste", "garde_couteau", [(0, 0.082), (0.018, 0.082), (0.020, 0.086), (0.018, 0.091), (0, 0.091)], 16, metal(BRASS), kp, kb)
pb = rot("y", 2.70)
pp = TILT @ v3(0.092, 0.000, 0.172)
M.add("buste", "bourse", rbox(pp, (0.098, 0.092, 0.052), pb, 3.6), 24, 14, hide(LEATHER * 1.15))
M.add("buste", "bourse_rabat", rbox(pp + pb @ v3(0, 0.018, -0.006), (0.104, 0.060, 0.052), pb, 3.6), 24, 12, hide(LEATHER * 0.95))
M.add("buste", "bourse_bouton", rbox(pp + pb @ v3(0, 0.002, -0.034), (0.015, 0.015, 0.009), pb, 2.5), 12, 6, metal(BRASS))

# Lanterne accrochée au dos de la ceinture, côté gauche.
L = v3(-0.085, -0.135, 0.205)
iron = metal(BRASS * 0.62, 0.6)
add_lathe("buste", "lanterne_base", [(0, -0.006), (0.040, -0.006), (0.044, -0.002), (0.044, 0.010), (0.037, 0.018), (0, 0.018)], 24, iron, L)
add_lathe("buste", "lanterne_toit", [(0, 0.094), (0.044, 0.094), (0.047, 0.098), (0.040, 0.108), (0.024, 0.118), (0.017, 0.121), (0.017, 0.130), (0.009, 0.137), (0, 0.138)], 24, iron, L)
f, _ = lathe([(0, 0.017), (0.027, 0.018), (0.034, 0.035), (0.036, 0.056), (0.033, 0.080), (0.026, 0.095), (0, 0.096)], L, soft=True)
M.add("buste", "lanterne_verre", f, 24, 12, lambda u, v, P: mix(mul(C["folk_flame"], np.ones_like(u)), v3(1.0, 0.90, 0.62), np.exp(-((P[..., 1] - L[1] - 0.045) / 0.020) ** 2)), ao=0.0)
for k in range(4):
    a = TAU * k / 4 + 0.78
    c, s = math.cos(a), math.sin(a)
    rod("buste", f"lanterne_barre_{k}", [L + v3(c * 0.040, 0.008, s * 0.040), L + v3(c * 0.042, 0.055, s * 0.042), L + v3(c * 0.040, 0.10, s * 0.040)], 0.0032, iron, 6, 6, mesh="lanterne_barres")
t2 = np.linspace(0.15, math.pi - 0.15, 13)
rod("buste", "lanterne_anse", np.stack([L[0] + 0.040 * np.cos(t2), L[1] + 0.105 + 0.048 * np.sin(t2), np.full(13, L[2])], -1), 0.0028, iron, 6, 14)
rod("buste", "lanterne_crochet", [TILT @ v3(-0.08, 0.030, 0.145), v3(-0.083, 0.045, 0.180), v3(-0.085, 0.036, 0.206), v3(-0.085, 0.014, 0.206), v3(-0.085, 0.012, 0.196)], 0.004, iron, 8, 12)

# --- Bras et mains -----------------------------------------------------------------------------------------------
GLOVE = LEATHER * 1.1
for side, sx in (("d", 1), ("g", -1)):
    sh, el, ha = "epaule_" + side, "coude_" + side, "main_" + side
    sleeve = tube([(-sx * 0.012, 0.030, 0), (0, -0.075, 0), (0, -0.20, 0.002), (0, -0.345, 0)], [0.046, 0.057, 0.060, 0.056], [0.052, 0.060, 0.062, 0.057],
                  folds([(0.62, 0.08, 0.006, 1, 2.2), (0.74, 0.07, 0.009, 2, 0.9), (0.88, 0.07, 0.006, 1, 4.1)]), caps=(0.13, 0.13))
    M.add(sh, "manche_haut_" + side, sleeve, 26, 0, wool(WOOL, cols=44, rows_=46, wear=0.2), vs=rows(12, 0.13, 0.13), ao=0.25)
    fore = tube([(0, 0.054, 0), (0, -0.03, 0.002), (0, -0.12, 0), (0, -0.205, 0)], [0.055, 0.060, 0.054, 0.049], None,
                folds([(0.14, 0.08, 0.007, 1, 1.0), (0.30, 0.08, 0.008, 1, 3.4), (0.52, 0.08, 0.005, 2, 1.2), (0.72, 0.07, 0.007, 1, 0.2), (0.88, 0.07, 0.008, 2, 2.0)]), caps=(0.2, 0))
    M.add(el, "manche_bas_" + side, fore, 26, 0, wool(WOOL, cols=42, rows_=36, wear=0.2), vs=rows(10, 0.2, 0), ao=0.25)
    ring = fore(np.linspace(0, 1, 128, endpoint=False), np.full(128, 0.24))
    patch(el, "coudiere_" + side, fore, float(np.argmax(ring[:, 2])) / 128, 0.26, 0.135, 0.15, 0.006, hide(LEATHER * 1.15, True), density=1.5, power=2.6)
    f, d = lathe([(0.040, -0.184), (0.050, -0.186), (0.0535, -0.194), (0.0525, -0.214), (0.0485, -0.228), (0.040, -0.231)], soft=True)
    M.add(el, "poignet_" + side, lambda u, v, f=f: f(u, v) * (1 + 0.035 * np.cos(u * TAU * 20)[..., None] * [1, 0, 1]), 60, 7, wool(WOOL * 1.12, ribs=20, cols=40, rows_=10), fixed=True)
    if sx < 0:
        add_lathe(el, "montre_bracelet", [(0.046, -0.140), (0.0590, -0.142), (0.0605, -0.146), (0.0605, -0.162), (0.0590, -0.166), (0.046, -0.168)], 24, hide(LEATHER), density=1.2)
        B = rot("z", math.pi / 2)
        add_lathe(el, "montre_boitier", [(0, 0), (0.021, 0), (0.0225, 0.004), (0.0215, 0.010), (0.0185, 0.012), (0.0175, 0.0095), (0, 0.0095)], 24, metal(BRASS * 1.15), (-0.058, -0.154, 0), B)

        def dial(u, v, P):
            r, a = np.hypot(P[..., 1] + 0.154, P[..., 2]), np.arctan2(P[..., 2], P[..., 1] + 0.154)
            tick = smooth(0.09, 0.05, np.abs((a / TAU * 12 + 0.5) % 1.0 - 0.5)) * (r > 0.0125) * (r < 0.0155)
            hand = np.maximum((np.abs(np.sin(a - 0.6)) * r < 0.0010) * (np.cos(a - 0.6) > 0) * (r < 0.012), (np.abs(np.sin(a - 2.6)) * r < 0.0012) * (np.cos(a - 2.6) > 0) * (r < 0.008))
            return mix(mul(BONE * 1.15, np.ones_like(u)), v3(0.08, 0.06, 0.05), np.maximum(tick, hand))
        add_lathe(el, "montre_cadran", [(0, 0.0100), (0.0178, 0.0100)], 24, dial, (-0.0582, -0.154, 0), B, density=5.0)

    # Paume gantée sculptée, base du pouce comprise.
    def palm_sdf(p):
        q = p * [sx, 1, 1]
        d = capsule(q, (0, 0.012, 0), (0, -0.02, 0), 0.033, 0.031)
        d = smin(d, ell(q, (0.001, -0.052, 0.002), (0.0245, 0.048, 0.044)), 0.018)
        for k in range(4):
            d = smin(d, ell(q, (0.004, -0.080, -0.0295 + 0.0197 * k), (0.0160, 0.016, 0.0125)), 0.010)
        return smin(d, capsule(q, (-0.006, -0.018, -0.022), (-0.010, -0.034, -0.038), 0.020, 0.0165), 0.015)

    def palm_col(u, v, P):
        out = hide(GLOVE)(u, v, P)
        for z in (-0.020, 0.0, 0.021):
            out = mix(out, GLOVE * 0.45, 0.8 * smooth(0.0022, 0.0008, np.abs(P[..., 2] - z)) * (P[..., 0] * sx > 0.004) * (P[..., 1] < -0.030) * (P[..., 1] > -0.074))
        return out
    M.add(ha, "paume_" + side, star(palm_sdf, (0, -0.045, 0), reach=0.16), 36, 24, palm_col)
    f, d = lathe([(0.030, 0.022), (0.043, 0.021), (0.0465, 0.012), (0.0455, -0.006), (0.040, -0.012), (0.030, -0.013)], soft=True)
    M.add(ha, "manchette_" + side, f, 26, 7, lambda u, v, P: mix(hide(GLOVE * 0.85)(u, v, P), ROPE * 1.2, 0.7 * smooth(0.05, 0.02, np.abs(v - 0.62)) * ((u * 34) % 1 < 0.6)))

    def phalanx(bone, length, rad, first, last, n, sx=sx, side=side):
        """Phalange droite vers -Y, bouts en boule pour se plier sans trou ; gant sur la première."""
        total = length + 2 * rad
        w = rad / total

        def col(u, v, P):
            out = mul(SKIN, 1 + 0.07 * fbm(P + n, 60, 3, 4))
            out = mix(out, SKIN * v3(1.02, 0.80, 0.74), 0.55 * smooth(0.35, 0.9, v) * last)
            crease = np.minimum(np.abs(P[..., 1]), np.abs(P[..., 1] + length))
            return out * (1 - 0.20 * smooth(0.0030, 0.0008, np.abs(crease - 0.0022)))[..., None]
        M.add(bone, bone, tube([(0, rad, 0), (0, -length / 2, 0), (0, -length - rad * (0.8 if last else 1.0), 0)], [rad * 1.02, rad * 0.98, rad * 0.96], caps=(w, w)), 12, 0, col,
              vs=rows(3, w, w), density=1.3, ao=0.3)
        if first:
            M.add(bone, bone + "_gant", tube([(0, rad * 0.9, 0), (0, -length * 0.4, 0), (0, -length * 0.86, 0)], [rad * 1.17, rad * 1.17, rad * 1.20], caps=(0.25, 0)), 12, 0,
                  lambda u, v, P: hide(GLOVE)(u, v, P) * (1 - 0.4 * smooth(0.80, 0.9, v) * smooth(1.0, 0.94, v))[..., None], vs=rows(4, 0.25, 0), density=1.2)
        if last:
            M.add(bone, bone + "_ongle", rbox((sx * rad * 0.70, -length * 0.92, 0), (rad * 0.60, rad * 1.45, rad * 1.30), power=2.6), 10, 6, plain(SKIN * 1.10 + 0.05, 0.05))
    for k in range(4):
        for j in range(3):
            phalanx(f"doigt_{side}_{k}_{j}", PHALANX[j] * FINGERS[k], (0.0116 if k < 3 else 0.0104) - 0.0006 * j, j == 0, j == 2, k * 3 + j)
    phalanx(f"pouce_{side}_0", 0.036, 0.0150, True, False, 20)
    phalanx(f"pouce_{side}_1", 0.027, 0.0128, False, True, 21)

# --- Tête --------------------------------------------------------------------------------------------------------


def head_sdf(p):
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    d = ell(p, (0, 0.188, 0.012), (0.134, 0.150, 0.146))
    d = smin(d, ell(p, (0, 0.110, -0.040), (0.108, 0.115, 0.104)), 0.05)
    d = smin(d, ell(p, (0, 0.034, -0.100), (0.046, 0.034, 0.040)), 0.04)
    d = smin(d, ell(q, (0.032, 0.210, -0.126), (0.052, 0.017, 0.029)), 0.018)          # arcades
    d = smin(d, ell(q, (0.080, 0.142, -0.092), (0.032, 0.021, 0.036)), 0.022)          # pommettes
    d = smax(d, -ell(q, (0.092, 0.098, -0.118), (0.026, 0.026, 0.030)), 0.030)             # joues creuses
    d = smax(d, -ell(q, EYE + [0.001, -0.001, -0.034], (0.031, 0.021, 0.030)), 0.016)    # orbites
    d = smin(d, ell(q, EYE + [0.003, -0.029, -0.012], (0.025, 0.0085, 0.018)), 0.007)     # poches
    n = p - v3(0.0065, 0, 0) * (smooth(0.185, 0.160, p[..., 1]) - 0.45 * smooth(0.150, 0.120, p[..., 1]))[..., None]   # nez cassé
    d = smin(d, capsule(n, (0, 0.200, -0.128), (0, 0.160, -0.164), 0.0130, 0.0175), 0.013)
    d = smin(d, capsule(n, (0, 0.158, -0.158), (0, 0.127, -0.178), 0.0145, 0.0190), 0.010)
    d = smin(d, ell(n, (0, 0.119, -0.183), (0.0250, 0.0205, 0.0235)), 0.010)
    d = smin(d, ell(np.stack([np.abs(n[..., 0]), n[..., 1], n[..., 2]], -1), (0.0205, 0.116, -0.164), (0.0120, 0.0115, 0.0165)), 0.008)
    d = smin(d, ell(p, (0, 0.073, -0.140), (0.030, 0.0085, 0.013)), 0.008)               # lèvre
    y, front = p[..., 1], smooth(-0.06, -0.12, p[..., 2])
    for k, h in enumerate((0.236, 0.250, 0.263)):
        d = d + 0.0036 * front * np.exp(-((y - h - 0.004 * np.cos(p[..., 0] * 38 + k)) / 0.0028) ** 2) * smooth(0.085, 0.05, np.abs(p[..., 0]))
    # Sillons : du nez vers la barbe, et entre les sourcils.
    ax = q[..., 0]
    d = d + 0.0042 * front * np.exp(-((ax - 0.030 - 0.55 * (0.125 - y)) / 0.0045) ** 2) * smooth(0.140, 0.122, y)
    return d + 0.0035 * front * np.exp(-((ax - 0.0085 - 0.25 * (y - 0.215)) / 0.0028) ** 2) * smooth(0.020, 0.010, np.abs(y - 0.216))


def skin_col(u, v, P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    ax = np.abs(x)
    out = mul(SKIN * 1.02, 1 + 0.10 * fbm(P, 18, 4, 3) + 0.05 * noise(P, 260, 7))
    red = SKIN * v3(1.06, 0.66, 0.58)
    out = mix(out, red, 0.50 * np.exp(-((x - 0.0035) ** 2 + (y - 0.121) ** 2 + (z + 0.185) ** 2) / 0.026**2))
    out = mix(out, red, 0.38 * np.exp(-((ax - 0.080) ** 2 + (y - 0.135) ** 2) / 0.032**2) * (z < 0))
    shade_ = SKIN * v3(0.62, 0.50, 0.50)
    out = mix(out, shade_, 0.62 * np.exp(-(((ax - 0.050) / 0.034) ** 2 + ((y - 0.172) / 0.024) ** 2) * 1.3) * (z < -0.06))
    out = mix(out, shade_, 0.32 * smooth(0.0030, 0.0006, np.abs(y - 0.1490 - 7.0 * (ax - 0.05) ** 2)) * smooth(0.028, 0.017, np.abs(ax - 0.052)) * (z < -0.06))
    for k, h in enumerate((0.236, 0.250, 0.263)):
        out = mix(out, shade_, 0.60 * np.exp(-((y - h - 0.004 * np.cos(x * 38 + k)) / 0.0022) ** 2) * smooth(0.085, 0.05, ax) * (z < -0.05))
    for s in (-0.35, 0.0, 0.35):                                                          # pattes d'oie
        out = mix(out, shade_, 0.55 * smooth(0.0024, 0.0004, np.abs((y - 0.180) - s * (ax - 0.080))) * smooth(0.084, 0.090, ax) * smooth(0.112, 0.098, ax) * (z < -0.02))
    out = mix(out, shade_, 0.55 * smooth(0.0034, 0.0006, np.abs(ax - 0.0085 - 0.3 * (y - 0.215))) * (np.abs(y - 0.214) < 0.013) * (z < -0.1))     # froncement
    spots = smooth(0.52, 0.66, noise(P, 62, 77)) * (y > 0.10)
    out = mix(out, SKIN * v3(0.72, 0.60, 0.52), 0.40 * spots)
    out = mix(out, shade_, 0.45 * np.exp(-(((ax - 0.090) / 0.020) ** 2 + ((y - 0.106) / 0.022) ** 2)) * (z < -0.03))     # creux des joues
    out = mix(out, shade_, 0.45 * np.exp(-((ax - 0.030 - 0.55 * (0.125 - y)) / 0.004) ** 2) * smooth(0.140, 0.122, y) * (z < -0.08))
    out = mix(out, red * 0.9, 0.35 * smooth(0.35, 0.7, noise(P, 150, 15)) * np.exp(-((ax - 0.070) ** 2 + (y - 0.140) ** 2) / 0.035**2) * (z < 0))   # couperose
    # Ombre de barbe, narines, lèvre, cicatrice du sourcil gauche.
    out = mix(out, HAIR * 1.05, 0.55 * smooth(0.125, 0.085, y + 0.25 * np.maximum(0.05 - ax, 0)) * (0.7 + 0.3 * noise(P, 330, 3)))
    out = mix(out, v3(0.13, 0.06, 0.05), smooth(0.0075, 0.0045, np.hypot((ax - 0.012) * 0.9, z + 0.176)) * (y < 0.112) * (y > 0.095))
    out = mix(out, SKIN * v3(0.62, 0.45, 0.42), 0.8 * smooth(1.2, 0.7, np.hypot(x / 0.034, (y - 0.073) / 0.0095)) * (z < -0.12))
    scar = np.abs((x + 0.060) + 0.45 * (y - 0.205))
    return mix(out, SKIN * v3(1.25, 1.18, 1.18), 0.85 * smooth(0.0034, 0.0014, scar) * (np.abs(y - 0.205) < 0.030) * (z < -0.05))


M.add("tete", "visage", star(head_sdf, (0, 0.150, -0.020), 0.62, 0.34), 60, 46, skin_col, density=2.6, fixed=True)

for sx in (-1, 1):
    e = EYE * [sx, 1, 1]

    def eye_col(u, v, P, e=e, sx=sx):
        look = v3(-sx * 0.02, 0.0, -1.0)
        d = (P - e) / np.linalg.norm(P - e, axis=-1, keepdims=True)
        r = np.arccos(np.clip(d @ (look / np.linalg.norm(look)), -1, 1))
        out = mul(v3(0.78, 0.71, 0.64), 1 - 0.18 * smooth(0.5, 1.2, r))
        a = np.arctan2(d[..., 1], d[..., 0])
        iris = mul(v3(0.40, 0.47, 0.48), 0.75 + 0.35 * smooth(0.18, 0.42, r) + 0.18 * np.sin(a * 23))
        out = np.where((r < 0.47)[..., None], iris, out)
        out = mix(out, v3(0.07, 0.09, 0.10), smooth(0.06, 0.02, np.abs(r - 0.47)))
        out = mix(out, v3(0.02, 0.02, 0.025), smooth(0.23, 0.20, r))
        g = d - np.array([-0.17, 0.20, -0.96])
        return mix(out, v3(1, 1, 1), smooth(0.115, 0.085, np.linalg.norm(g, axis=-1)))
    M.add("tete", "oeil_" + ("d" if sx > 0 else "g"), rbox(e, (0.050, 0.050, 0.050), power=2.0), 24, 16, eye_col, mesh="yeux", density=4.0)

    def lid(lo, hi, r):
        """Paupière : calotte autour de l'œil, avec une tranche."""
        def f(u, v, sx=sx):
            a = (u - 0.5) * 2.5
            w = np.interp(v, [0, 0.12, 0.2, 1], [0.0, 0.0, 0.04, 1.0])
            rr = np.interp(v, [0, 0.12, 0.2, 1], [0.0245, r, r + 0.0008, r])
            arc = np.cos(a * 1.15)
            b = lo * arc - 0.16 * np.abs(np.clip(a * sx, 0, 2)) * 0.6 + (hi - lo * arc) * w
            return np.stack([np.sin(a) * np.cos(b), np.sin(b), -np.cos(a) * np.cos(b)], -1) * rr[..., None]
        return f
    lid_col = lambda u, v, P: mix(mul(SKIN * v3(0.90, 0.78, 0.73), 1 + 0.08 * fbm(P + 1, 70, 3, 5)), v3(0.16, 0.09, 0.08), 0.8 * smooth(0.22, 0.10, v))
    n = "d" if sx > 0 else "g"
    M.add("paupiere_" + n, "paupiere_haut_" + n, lid(0.17, 1.75, 0.0278), 18, 0, lid_col, closed=False, inside=(0, 0, 0), ao=0.6, vs=[0, .12, .2, .35, .5, .65, .8, 1], density=2.0)
    M.add("tete", "paupiere_bas_" + n, lambda u, v, e=e, f=lid(-0.36, -1.30, 0.0268): e + f(u, v), 18, 0, lid_col, closed=False, inside=e, vs=[0, .12, .2, .4, .6, .8, 1], mesh="paupieres", density=2.0)

    # Oreille : pavillon creusé.
    oc = v3(sx * 0.139, 0.150, 0.012)
    R = rot("y", sx * 0.42) @ rot("z", -sx * 0.10)

    def ear_sdf(p, oc=oc, R=R, sx=sx):
        q = (p - oc) @ R
        d = ell(q, (sx * 0.006, 0.004, 0), (0.0125, 0.041, 0.027))
        d = smin(d, ell(q, (sx * 0.004, -0.030, -0.006), (0.0095, 0.017, 0.014)), 0.010)
        d = smin(d, ell(q, (-sx * 0.012, 0, -0.008), (0.020, 0.030, 0.018)), 0.012)
        return smax(d, -ell(q, (sx * 0.020, 0.004, -0.004), (0.0125, 0.026, 0.0155)), 0.007)

    def ear_col(u, v, P, oc=oc, R=R, sx=sx):
        q = (P - oc) @ R
        out = mul(SKIN * v3(1.02, 0.84, 0.78), 1 + 0.08 * fbm(P, 40, 3, 5))
        return mix(out, SKIN * v3(0.55, 0.38, 0.36), 0.8 * np.exp(-((q[..., 1] - 0.002) / 0.018) ** 2 - ((q[..., 2] + 0.004) / 0.011) ** 2) * (q[..., 0] * sx > 0))
    M.add("tete", "oreille_" + n, star(ear_sdf, oc, reach=0.08), 26, 18, ear_col, mesh="oreilles", density=1.6)


def strand(bone, name, pts, r, flat, col, seed, mesh, nu=7, nv=6, tip=0.10):
    if bone in ("machoire", "sourcil_d", "sourcil_g"):
        pts = np.asarray(pts) - (M.bones[bone]["origin"] - M.bones["tete"]["origin"])
    M.add(bone, name, tube(pts, [r * 0.45, r * 0.95, r * 0.85, r * 0.08], [r * flat * 0.35, r * flat, r * flat * 0.9, r * 0.06], caps=(0.05, 0)), nu, nv, lock(col, tip, seed), mesh=mesh, density=1.1)


# Bouche ouverte : creux sombre, aplati par le jeu quand elle est fermée.
M.add("bouche", "bouche", rbox((0, 0, 0), (0.046, 0.026, 0.030), power=2.0), 16, 8, plain(v3(0.10, 0.035, 0.03)), ao=0.0, hidden=True)


# Barbe : masse sculptée striée, puis mèches qui la recouvrent.
def beard_sdf(p):
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    d = ell(p, (0, 0.040, -0.083), (0.098, 0.062, 0.080))
    d = smin(d, ell(q, (0.093, 0.092, -0.038), (0.032, 0.070, 0.050)), 0.035)
    d = smin(d, ell(p, (0, -0.012, -0.112), (0.058, 0.055, 0.046)), 0.035)
    return smax(d, -ell(p, (0, 0.078, -0.176), (0.046, 0.017, 0.032)), 0.012)


def beard_f(u, v):
    P = star(beard_sdf, (0, 0.045, -0.055), 0.35, 0.26)(u, v)
    n = P - v3(0, 0.045, -0.055)
    g = np.sin(u * TAU * 26 + 3 * np.sin(P[..., 1] * 60)) * 0.0022 + np.sin(u * TAU * 11 + P[..., 1] * 40) * 0.0018
    return P + n / np.linalg.norm(n, axis=-1, keepdims=True) * (g * np.sin(v * math.pi))[..., None]


def beard_col(u, v, P):
    P = P + M.bones["machoire"]["origin"] - M.bones["tete"]["origin"]
    s = np.stack([u * 80, P[..., 1] * 9, P[..., 1] * 0], -1)
    k = 0.90 + 0.30 * noise(s, 1.0, 3) + 0.16 * noise(s, 2.7, 9)
    out = mul(HAIR, k)
    return mix(out, HAIR * 1.55, 0.45 * smooth(0.02, 0.10, 0.065 - np.abs(P[..., 0])) * (P[..., 1] < 0.07))


M.add("machoire", "barbe", moved("machoire", "tete", beard_f), 64, 30, beard_col)
row = [(-0.030, 9, 0.066, 0), (-0.008, 12, 0.076, 0), (0.016, 14, 0.084, 0), (0.046, 14, 0.080, 0)]
seed = 0
for y0, cnt, ln, wide in row:
    for k in range(cnt):
        t = (k / (cnt - 1) - 0.5) * 2 * 1.12
        d = v3(math.sin(t), 0, -math.cos(t))
        o = v3(0, y0 + 0.030 * abs(t) ** 1.5, -0.055)
        r = 0.26
        for _ in range(50):
            r -= max(float(beard_sdf((o + d * r)[None])[0]), 0) * 0.8
        root = o + d * (r - 0.004)
        l_ = ln * RNG.uniform(0.85, 1.2) * (1 - 0.22 * abs(t))
        lat = v3(-d[2], 0, d[0])
        wave = RNG.uniform(-0.009, 0.009)
        # La mèche suit la barbe vers le bas, ondule, et sa pointe revient vers le menton.
        pts = [root + v3(0, 0.014, 0) - d * 0.004]
        for q in (0.35, 0.70, 1.0):
            h = root[1] - l_ * q
            c = v3(0, h, -0.055)
            r = 0.26
            for _ in range(40):
                r -= max(float(beard_sdf((c + d * r)[None])[0]), 0) * 0.8
            r = max(r, 0.050 - 0.030 * q)
            pts.append(c + d * (r + 0.0045 * (1 - q * 0.6)) + lat * wave * math.sin(q * 4.0) - lat * t * 0.010 * q)
        seed += 1
        strand("machoire", f"meche_barbe_{seed}", pts, 0.0115, 0.42, HAIR * (0.86 if seed % 5 == 0 else 0.96 + 0.20 * RNG.random()), seed, "meches_barbe", 6, 6)
for sx in (-1, 1):
    n = "d" if sx > 0 else "g"
    # Moustache tombante : une masse et des mèches.
    for k, (dy, dz, r, ln) in enumerate([(-0.002, 0.0, 0.0185, 1.0), (-0.009, -0.003, 0.0105, 0.92), (0.007, -0.004, 0.0095, 1.05), (-0.003, -0.009, 0.0095, 0.98), (-0.014, 0.002, 0.0080, 0.70)]):
        pts = [(sx * 0.003, 0.101 + dy * 0.6, -0.160 + dz), (sx * 0.022, 0.096 + dy, -0.165 + dz), (sx * 0.042 * ln, 0.076 + dy, -0.154 + dz), (sx * 0.055 * ln, 0.044 + dy * 1.4, -0.138 + dz), (sx * 0.058 * ln, 0.012 + dy * 1.6, -0.130 + dz)]
        M.add("moustache_" + n, f"moustache_{k}_{n}", tube(np.asarray(pts) - v3(sx * 0.004, 0.104, -0.155), [r * 0.7, r, r * 0.95, r * 0.6, r * 0.06], caps=(0.08, 0)), 10, 0, lock(HAIR * (1.08 if k % 2 else 0.95), 0.18, 40 + k), vs=rows(12, 0.08, 0), mesh="moustache_" + n, density=1.3)
    # Sourcils broussailleux.
    for k in range(9):
        t = k / 8
        root = v3(sx * (0.020 + 0.062 * t), 0.2010 + 0.018 * math.sin(t * 2.3) - 0.008 * t, -0.1535 + 0.042 * t**2)
        d = v3(sx * (0.013 + 0.012 * t), 0.012 - 0.019 * t, -0.005)
        strand("sourcil_" + n, f"sourcil_{k}_{n}", [root - d * 0.4, root + d * 0.3 + v3(0, 0, -0.005), root + d * 0.9 + v3(0, 0, -0.004), root + d * 1.7], 0.0072, 0.75, HAIR * (0.70 + 0.25 * (k % 3) / 2), 60 + k, "sourcils_" + n, 6, 5)
# Chevelure : calotte, puis mèches qui dépassent du chapeau.
hair_sdf = lambda p: smax(ell(p, (0, 0.182, 0.026), (0.144, 0.150, 0.142)), -(p[..., 2] + 0.032 - 0.35 * np.maximum(p[..., 1] - 0.20, 0)), 0.02)
M.add("tete", "cheveux", star(hair_sdf, (0, 0.18, 0.05), reach=0.3), 40, 22, lambda u, v, P: mul(HAIR, 0.85 + 0.3 * noise(np.stack([np.arctan2(P[..., 0], P[..., 2]) * 22, P[..., 1] * 8, P[..., 0] * 0], -1), 1.0, 3)))
for lay, (y0, cnt, ln) in enumerate([(0.150, 13, 0.075), (0.205, 15, 0.085)]):
    for k in range(cnt):
        t = (k / (cnt - 1) - 0.5) * 2 * (1.62 if lay else 1.35)
        d = v3(math.sin(t), 0, math.cos(t))
        root = v3(0, y0, 0.026) + d * v3(0.140, 0, 0.138)
        l_ = ln * RNG.uniform(0.8, 1.2)
        s = RNG.uniform(-0.012, 0.012)
        side_v = v3(d[2], 0, -d[0])
        seed += 1
        strand("tete", f"meche_{seed}", [root + v3(0, 0.02, 0) - d * 0.006, root + d * 0.010 + v3(0, -l_ * 0.35, 0), root + d * 0.012 + side_v * s * 0.6 + v3(0, -l_ * 0.75, 0), root + d * 0.022 + side_v * s * 1.6 + v3(0, -l_ * 1.05, 0)],
               0.0165, 0.45, HAIR * (0.82 + 0.38 * RNG.random()), seed, "meches", 6, 5)

# --- Chapeau de feutre -------------------------------------------------------------------------------------------
HT = rot("x", 0.08)
HP = np.array([(0.128, -0.012), (0.138, -0.012), (0.175, -0.017), (0.220, -0.029), (0.262, -0.045), (0.281, -0.050), (0.2855, -0.046), (0.281, -0.041), (0.260, -0.035),
               (0.218, -0.018), (0.178, -0.004), (0.157, 0.006), (0.150, 0.020), (0.149, 0.050), (0.147, 0.085), (0.141, 0.120), (0.128, 0.146), (0.105, 0.161), (0.070, 0.166), (0.035, 0.160), (0.0, 0.156)])


def hat_f(u, v):
    q = spline(HP, v)
    a = u * TAU
    r, y = q[..., 0], q[..., 1]
    brim = smooth(0.16, 0.285, r) * (v < 0.6)
    crown = smooth(0.06, 0.15, y)
    y = y + brim * (0.020 * np.cos(2 * a) - 0.012 * np.sin(a) + 0.007 * np.sin(3 * a + 1.0) + 0.004 * np.sin(7 * a))
    r = r * (1 + 0.018 * brim * np.sin(5 * a + 0.6))
    x, z = np.cos(a) * r, np.sin(a) * r * (1.05 - 0.02 * crown)
    # Pli central de la calotte et pincements devant.
    y = y - 0.040 * crown * np.exp(-(x / 0.034) ** 2) * smooth(0.13, 0.02, np.abs(z)) + 0.010 * crown * np.exp(-((np.abs(x) - 0.065) / 0.035) ** 2)
    pinch = smooth(0.05, 0.13, y) * np.exp(-((z + 0.085) / 0.05) ** 2)
    x = x * (1 - 0.17 * pinch)
    bump = 0.004 * noise(np.stack([x, y, z], -1), 16, 8)
    return np.stack([x + bump, y + bump, z + bump], -1) @ HT.T


def hat_col(u, v, P):
    Q = P @ HT
    r = np.hypot(Q[..., 0], Q[..., 2])
    out = felt(u, v, P)
    out = mix(out, FELT * 1.7 + 0.02, 0.45 * smooth(0.010, 0.0, np.abs(r - 0.283)))
    out = mix(out, FELT * 0.55, 0.45 * smooth(0.075, 0.04, Q[..., 1]) * (r < 0.165) * (v > 0.5))
    a = np.arctan2(Q[..., 2], Q[..., 0])
    for h in (2.25, 2.9, 0.5):                                                             # trous de mites
        dd = np.hypot((a - h) * 0.235, r - 0.236)
        out = mix(mix(out, FELT * 1.7, 0.6 * smooth(0.013, 0.009, dd)), FELT * 0.15, smooth(0.0085, 0.006, dd) * (v > 0.3))
    return out * np.where(v < 0.28, 0.72, 1.0)[..., None]


M.add("chapeau", "chapeau", hat_f, 44, 34, hat_col, fixed=True)


def band(u, v):
    P = hat_f(u, np.full_like(u, 0.605) + 0.085 * np.clip(v, 0, 1)) @ HT
    k = 1 + 0.030 * np.sin(np.clip(v, 0, 1) * math.pi) ** 0.35
    return (P * np.stack([k, np.ones_like(k), k], -1)) @ HT.T


M.add("chapeau", "ruban", band, 80, 6, lambda u, v, P: mix(hide(LEATHER * 0.95)(u, v, P), ROPE * 1.15, 0.75 * smooth(0.05, 0.02, np.abs(np.abs(v - 0.5) - 0.32)) * ((u * 90) % 1 < 0.6)), density=1.3)
patch("chapeau", "piece_chapeau", hat_f, 0.16, 0.755, 0.040, 0.042, 0.005, lambda u, v, P: seam(cloth(FELT * 1.35, weave=0)(u, v, P), u, v, n=20), density=1.8)
for k, (a, fc) in enumerate([(-1.05, C["folk_cloth"] * 1.0), (-0.55, C["owl_feather"] * 1.3), (2.5, SCARF * 1.05)]):
    P0 = band(np.array([(a / TAU) % 1.0]), np.array([0.5]))[0]
    out = v3(P0[0], 0, P0[2]) / math.hypot(P0[0], P0[2])
    side_v = v3(-out[2], 0, out[0])
    rod("chapeau", f"mouche_corps_{k}", [P0 + out * 0.004 + v3(0, -0.014, 0), P0 + out * 0.008, P0 + out * 0.006 + v3(0, 0.016, 0)], [0.004, 0.0085, 0.005], lambda u, v, P, fc=fc: mul(fc, 0.7 + 0.5 * ((v * 7) % 1.0)), 10, 6, caps=(0.2, 0.2), mesh="mouches")
    for j in range(6):
        s = (j - 2.5) * 0.010
        strand("chapeau", f"mouche_{k}_{j}", [P0 + out * 0.007 + v3(0, 0.008, 0), P0 + out * 0.014 + side_v * s * 0.7 + v3(0, 0.026, 0), P0 + out * 0.017 + side_v * s * 1.5 + v3(0, 0.044, 0), P0 + out * 0.014 + side_v * s * 2.2 + v3(0, 0.058 - abs(s) * 0.5, 0)],
               0.0052, 0.3, fc * (0.8 + 0.12 * j), 90 + j, "mouches", 6, 4, 0.12)
P0 = band(np.array([0.86]), np.array([0.5]))[0]
o = v3(P0[0], 0, P0[2]) / math.hypot(P0[0], P0[2])
sv = v3(-o[2], 0, o[0])
q = P0 + o * 0.007
rod("chapeau", "hamecon", [q + v3(0, 0.030, 0), q + v3(0, 0.005, 0), q + v3(0, -0.018, 0), q + sv * 0.008 + v3(0, -0.028, 0), q + sv * 0.018 + v3(0, -0.020, 0), q + sv * 0.019 + v3(0, -0.006, 0)], [0.0034, 0.0032, 0.0032, 0.003, 0.0026, 0.0006], plain(BONE * 1.1, 0.12, 80), 8, 16, caps=(0.04, 0))

# --- Écriture ----------------------------------------------------------------------------------------------------
if __name__ == "__main__":
    size = int(sys.argv[1]) if len(sys.argv) > 1 else 2048
    out = os.path.join(ROOT, "art", "pecheur")
    os.makedirs(out, exist_ok=True)
    M.paint(size)
    shade = None
    if len(sys.argv) > 2:
        from PIL import Image
        ao = np.asarray(Image.open(sys.argv[2]).convert("L").resize((size, size)), float)[..., None] / 255
        shade = 0.42 + 0.58 * ao ** 1.1
    n, faces = M.save(os.path.join(out, "pecheur.bbmodel"), shade)
    if shade is not None:
        os.makedirs(os.path.join(ROOT, "assets", "models"), exist_ok=True)
        with open(os.path.join(ROOT, "assets", "models", "pecheur.png"), "wb") as f:
            f.write(M.png)
    print(f"{n} pièces, {faces} faces, {M.triangles} triangles, texture {size} px")
