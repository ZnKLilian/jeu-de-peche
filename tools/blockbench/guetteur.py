"""Le Guetteur : ce qui se tient derrière les montagnes. Un ours, presque.

  python tools/blockbench/guetteur.py [taille de texture] [--jeu]

Repère : tête centrée sur l'origine, rayon 1 ; il regarde vers -Z. Os : corps, tete, machoire (pivot de la mâchoire),
patte (paume à l'origine, avant-bras vers +Z, doigts vers -Z qui se recourbent vers le bas).
Écrit art/guetteur/guetteur.bbmodel et affiche la place des yeux (à recopier dans scripts/world/watcher_body.gd).
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bbkit import TAU, Model, capsule, ell, rot, rows, smax, smin, star, tube, v3
from poissons import fbm, full, lay, mix, noise, smooth

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
class Geant(Model):
    """Unités du modèle dix fois plus grandes que d'habitude : la texture est répartie en conséquence."""
    def add(self, *a, density=1.0, **kw):
        return super().add(*a, density=density * .1, **kw)


M = Geant("guetteur", os.path.join(ROOT, "resources", "palette.tres"))
C = M.pal
R = np.random.default_rng(66)
FUR, FROST, MOSS = v3(.115, .095, .090), v3(.30, .28, .29), v3(.17, .21, .13)
SKIN, BONE, GUM = v3(.075, .060, .062), C["folk_bone"], v3(.26, .06, .06)


# --- Matières ------------------------------------------------------------------------------------------------------
def fur(moss=0.4, along=9.0, across=26.0, seed=0):
    """Poil en mèches, givré sur le dessus, moussu par plaques."""
    def f(u, v, P):
        q = lay(P[..., 0] * across * .16, P[..., 1] * along * .16, P[..., 2] * across * .16) + seed
        warp = q + .9 * lay(noise(q, .35, 1), noise(q, .35, 2), noise(q, .35, 3))
        lock = 1 - np.abs(noise(warp * [1.0, .22, 1.0], 1.6, seed + 4))
        fine = noise(warp * [1.0, .16, 1.0], 6.0, seed + 5)
        out = full(FUR, u) * (.62 + .55 * lock + .22 * fine)[..., None]
        out = mix(out, FUR * .25, smooth(.55, .15, lock))
        out = mix(out, FROST, .42 * smooth(.62, .98, lock) * smooth(-.2, .5, fbm(q, .5, 3, 8)))
        return mix(out, MOSS * (.8 + .4 * lock[..., None]) / 1.0, moss * smooth(.08, .42, fbm(q, .45, 4, 12)))
    return f


def hide(u, v, P):
    """Peau nue et fendillée : museau, doigts."""
    q = lay(P[..., 0] * 5, P[..., 1] * 5, P[..., 2] * 5)
    crack = np.abs(noise(q, 1.6, 3))
    out = full(SKIN * 1.25, u) * (.85 + .5 * fbm(q, 1.0, 4, 2))[..., None]
    out = mix(out, SKIN * .35, smooth(.10, .02, crack))
    return mix(out, FROST * .8, .30 * smooth(.25, .6, fbm(q, 2.2, 3, 6)))


def ivory(u, v, P):
    out = full(BONE * .86, u) * (.62 + .46 * v + .10 * np.sin(u * TAU * 3))[..., None]
    return mix(out, v3(.20, .13, .09), .8 * smooth(.35, .0, v + .10 * np.sin(u * 19)))


# --- Poils dressés ---------------------------------------------------------------------------------------------------
def tufts(bone, f, n, length, width, seed, droop=.75, keep=None, u0=0., u1=1., v0=.06, v1=.96):
    """Mèches libres semées sur une nappe : elles effilochent la silhouette."""
    r = np.random.default_rng(seed)
    u, v = r.uniform(u0, u1, n), r.uniform(v0, v1, n)
    e = 2e-3
    P = f(u, v)
    N = np.cross(f(u + e, v) - P, f(u, np.minimum(v + e, 1.0)) - P)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    mid = f(np.linspace(0, 1, 40), np.full(40, .5)).mean(0)
    N *= np.sign(((P - mid) * N).sum(1))[:, None]
    ok = np.isfinite(P).all(1) & (np.ones(n, bool) if keep is None else keep(P, N))
    P, N = P[ok], N[ok]
    V, F, T = [], [], []
    for p, k in zip(P, N):
        l, w = length * r.uniform(.55, 1.35), width * r.uniform(.7, 1.4)
        d = k * .62 + v3(0, -droop, 0) + r.normal(0, .22, 3)
        d /= np.linalg.norm(d)
        side = np.cross(d, k + r.normal(0, .25, 3))
        side /= max(np.linalg.norm(side), 1e-6)
        b = len(V)
        for j, (t, ww) in enumerate(((0, 1.0), (.4, .85), (.75, .5), (1.0, .06))):
            c = p - k * .05 + d * l * t + k * l * .20 * math.sin(t * 2.2) + v3(0, -droop * .35 * l * t * t, 0)
            V += [c - side * w * ww, c + side * w * ww]
            if j:
                F.append([b + 2 * j - 2, b + 2 * j - 1, b + 2 * j + 1, b + 2 * j])
                T.append([(0, (j - 1) / 3), (1, (j - 1) / 3), (1, j / 3), (0, j / 3)])
    M.add_raw(bone, "poils", V, F, T, lambda u, v, P: mix(full(FUR * .55, u) * (.8 + .5 * np.abs(np.sin(u * 19)))[..., None], FROST * .85, .62 * smooth(.35, 1.0, v)), "meche", (48, 96), mesh="poils")


def cone(bone, o, d, l, r, bend=(0, 0, 0), nu=7, mesh="dents"):
    o, d = np.asarray(o, float), np.asarray(d, float) / np.linalg.norm(d)
    M.add(bone, "croc", tube([o - d * l * .12, o + d * l * .5 + np.asarray(bend) * l * .3, o + d * l + np.asarray(bend) * l], [r, r * .78, r * .05]), nu, 4, ivory, share="ivoire", px=(64, 128), flat=True, mesh=mesh)


# --- Tête ------------------------------------------------------------------------------------------------------------
def fold(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    return q


def skull(p):
    a = fold(p)
    d = ell(p, (0, .10, .10), (.98, .84, 1.00))
    d = smin(d, ell(a, (.62, -.30, .05), (.46, .52, .62)), .30)                       # bajoues
    d = smin(d, ell(a, (.30, .34, -.62), (.34, .15, .30)), .18)                       # arcades
    d = smin(d, capsule(p, (0, -.10, -.55), (0, -.30, -1.62), .43, .285), .24)        # museau, trop long
    d = smin(d, ell(p, (0, -.17, -1.72), (.25, .17, .17)), .10)
    d = smax(d, -ell(a, (.40, .10, -.98), (.17, .13, .20)), .10)                      # orbites
    d = smax(d, -capsule(fold(p), (.0, -.66, -1.75), (.62, -.44, -.10), .15, .10), .08)   # gueule fendue jusqu'aux joues
    return d + .035 * noise(p * [3.2, 1.2, 3.2], 1.6, 5) + .018 * noise(p * [7, 2.0, 7], 1.7, 6)


def head():
    M.bone("tete", None, (0, 0, 0))
    f = star(skull, (0, -.05, -.25), .15, 2.4, 60)
    nose = lambda P: smooth(-1.18, -1.50, P[..., 2])
    paint = fur(.18)

    def col(u, v, P):
        out = mix(paint(u, v, P), hide(u, v, P), nose(P))
        return mix(out, GUM * .8, .9 * smooth(.09, .03, np.abs(P[..., 1] + .50 - .13 * smooth(-1.6, -.2, P[..., 2]))) * smooth(.75, .55, np.abs(P[..., 0])) * smooth(-.05, -.30, P[..., 2]))
    M.add("tete", "crane", f, 72, 54, col, density=1.7)
    M.add("tete", "truffe", star(lambda p: smax(ell(p, (0, -.14, -1.88), (.19, .13, .11)), -ell(fold(p), (.09, -.15, -1.99), (.045, .035, .08)), .02), (0, -.14, -1.86), .3, .5), 26, 16,
          lambda u, v, P: full(v3(.03, .028, .032), u) * (1 + .8 * smooth(-.10, -.03, P[..., 1]))[..., None], density=1.6)
    for s in (-1, 1):                                                                 # oreilles rondes, la droite déchirée
        c = v3(s * .74, .80, .18)

        def ear(p, s=s, c=c):
            q = (p - c) @ rot("z", s * .35)
            d = smax(ell(q, (0, 0, 0), (.33, .36, .16)), -ell(q, (0, .03, -.15), (.22, .25, .14)), .05)
            if s > 0:
                d = smax(d, -ell(q, (.20, .28, 0), (.15, .22, .4)), .03)
            return d + .02 * noise(p * 6, 1.0, 3)
        M.add("tete", f"oreille_{s}", star(ear, c + [0, -.10, .06], .2, .8), 26, 18, fur(.1, seed=3), density=1.4)
    tufts("tete", f, 1500, .30, .030, 3, keep=lambda P, N: (P[:, 2] > -.75) & (np.hypot(np.abs(P[:, 0]) - .40, P[:, 1] - .10) > .20))
    tufts("tete", f, 700, .55, .040, 4, keep=lambda P, N: (P[:, 2] > -.45) & (P[:, 1] < -.05))
    r = np.random.default_rng(5)
    for s in (-1, 1):                                                                 # crocs du haut, du museau à la joue
        for k in range(13):
            t = k / 12
            p = v3(s * (.13 + .44 * t ** .8), -.44 + .10 * t, -1.74 + 1.52 * t)
            big = 1.75 if k == 1 else 1.0
            cone("tete", p, (s * .10 + r.uniform(-.12, .12), -1, r.uniform(-.15, .15)), r.uniform(.15, .24) * big * (1 - .35 * t), .036 * (1.3 if big > 1 else 1), (0, 0, .15))
    for k in range(5):
        cone("tete", (-.10 + .05 * k, -.42, -1.80), (0, -1, -.1), .11, .022)
    return f


def jaw():
    M.bone("machoire", None, (0, -.42, -.20))

    def sdf(p):
        d = capsule(p, (0, -.74, -1.50), (0, -.66, -.10), .19, .46)
        d = smax(d, ell(p, (0, -.10, -.8), (1.1, .48, 1.5)) * -1, .06)
        return d + .03 * noise(p * [3.5, 1.4, 3.5], 1.6, 9)
    f = star(sdf, (0, -.80, -.70), 0, 1.8, 56)
    paint = fur(.1, seed=7)
    M.add("machoire", "mandibule", f, 44, 28, lambda u, v, P: mix(paint(u, v, P), GUM * .7, smooth(-.62, -.55, P[..., 1]) * smooth(.45, .30, np.abs(P[..., 0]))), density=1.3)
    tufts("machoire", f, 520, .42, .034, 8, keep=lambda P, N: (N[:, 1] < .25) & (P[:, 2] > -1.35))
    r = np.random.default_rng(6)
    for s in (-1, 1):
        for k in range(12):
            t = k / 11
            p = v3(s * (.10 + .42 * t ** .8), -.60 + .02 * t, -1.60 + 1.40 * t)
            cone("machoire", p, (s * .12 + r.uniform(-.12, .12), 1, r.uniform(-.15, .15)), r.uniform(.13, .22) * (1.7 if k == 1 else 1) * (1 - .35 * t), .033, (0, 0, .12))
    for k in range(3):                                                                # filets de bave
        x = (-.22, .05, .30)[k]
        M.add("machoire", f"bave_{k}", tube([(x, -.72, -1.5 + .3 * k), (x + .01, -1.0, -1.5 + .3 * k), (x, -1.35 - .2 * k, -1.48 + .3 * k)], [.014, .007, .013]), 5, 6, lambda u, v, P: full(v3(.45, .42, .42), u), share="bave", px=(8, 32), flat=True, mesh="bave")


# --- Corps -------------------------------------------------------------------------------------------------------------
def torso(p):
    a = fold(p)
    d = ell(p, (0, -3.6, 1.9), (3.5, 2.9, 2.1))
    d = smin(d, ell(p, (.25, -1.30, 2.3), (2.0, 1.6, 1.5)), .9)                         # bosse
    d = smin(d, ell(a, (3.1, -2.55, 1.3), (1.55, 1.35, 1.35)), .8)                    # épaules
    d = smin(d, capsule(p, (0, -.35, .45), (0, -2.0, 1.5), .86, 1.35), .55)           # cou
    return d + .10 * noise(p * [1.7, .7, 1.7], 1.0, 2) + .045 * noise(p * [4, 1.2, 4], 1.3, 3)


def body():
    M.bone("corps", None, (0, 0, 0))
    f = star(torso, (0, -2.6, 1.7), .1, 7.5, 70)
    M.add("corps", "masse", f, 84, 60, fur(.75), density=.62)
    near = lambda P, N: N[:, 2] < .55
    tufts("corps", f, 3400, .62, .060, 11, keep=near, v0=.25, v1=.97)
    tufts("corps", f, 900, 1.15, .080, 12, keep=lambda P, N: near(P, N) & (P[:, 1] > -3.4), v0=.4, v1=.97)
    return f


# --- Patte -------------------------------------------------------------------------------------------------------------
def paw():
    M.bone("patte", None, (0, 0, 0))
    arm = tube([(0, .10, .1), (0, .25, 1.4), (0, .15, 3.4), (0, -.2, 6.5)], [.52, .62, .80, 1.05], [.40, .55, .75, 1.0], disp=lambda u, v: .05 * noise(lay(np.cos(u * TAU) * 3, np.sin(u * TAU) * 3, v * 9), 1.3, 4), caps=(.05, 0))
    M.add("patte", "avant_bras", arm, 26, 30, fur(.45, seed=20), density=.8)
    tufts("patte", arm, 900, .55, .050, 21, v0=.03, v1=.98)
    f = star(lambda p: smin(ell(p, (0, .05, -.10), (.88, .34, .62)), ell(p, (0, .08, .35), (.55, .36, .5)), .2) + .03 * noise(p * 4, 1, 2), (0, .05, 0), 0, 1.6)
    M.add("patte", "paume", f, 34, 22, lambda u, v, P: mix(fur(.2, seed=22)(u, v, P), hide(u, v, P), smooth(.05, -.12, P[..., 1])), density=1.0)
    tufts("patte", f, 320, .34, .038, 23, keep=lambda P, N: N[:, 1] > .1)
    for k in range(5):                                                                # cinq doigts trop longs, presque humains
        x, l = (-.74, -.38, .02, .42, .78)[k], (1.35, 1.75, 1.90, 1.70, 1.25)[k]
        a = (x * .32)
        d = v3(math.sin(a), 0, -math.cos(a))
        p0 = v3(x, .10, -.45)
        p1 = p0 + d * l * .42 + v3(0, .30, 0)
        p2 = p1 + d * l * .36 + v3(0, -.10, 0)
        p3 = p2 + d * l * .20 + v3(0, -.48, 0)
        bump = lambda v: .045 * (np.exp(-((v - .40) / .06) ** 2) + np.exp(-((v - .72) / .05) ** 2))
        g = tube([p0 - d * .25, p0, p1, p2, p3], [.17, .175, .135, .115, .085], disp=lambda u, v: bump(v) + .010 * noise(lay(np.cos(u * TAU) * 3, np.sin(u * TAU) * 3, v * 14), 1.2, k), caps=(0, .06))
        M.add("patte", f"doigt_{k}", g, 14, 22, hide, density=1.4)
        tufts("patte", g, 70, .20, .022, 30 + k, v0=.10, v1=.45, keep=lambda P, N: N[:, 1] > .2)
        t = (p3 - p2) / np.linalg.norm(p3 - p2)
        M.add("patte", f"griffe_{k}", tube([p3 - t * .10, p3 + t * .30 + d * .05, p3 + t * .72 - d * .12, p3 + t * .98 - d * .40], [.075, .070, .042, .004]), 9, 8, lambda u, v, P: full(v3(.10, .085, .080), u) * (.7 + 1.3 * v + .25 * np.sin(u * TAU * 2))[..., None], share="griffe", px=(48, 128), flat=True, mesh="griffes")


# --- Yeux --------------------------------------------------------------------------------------------------------------
def on(sdf, c, d, reach):
    """Point de la surface depuis le centre c dans la direction d, et normale."""
    c, d = np.asarray(c, float), np.asarray(d, float) / np.linalg.norm(d)
    r = reach
    for _ in range(90):
        r = max(r - max(float(sdf((c + d * r)[None])[0]), 0) * .7, 0)
    p, e = c + d * r, 2e-2
    n = v3(*[float(sdf((p + e * a)[None])[0] - sdf((p - e * a)[None])[0]) for a in np.eye(3)])
    return p, n / np.linalg.norm(n)


def eyes():
    """(os, place, normale, taille), du premier ouvert au dernier. Les deux premiers sont ceux d'un ours."""
    out = []
    H = lambda x, y, z=-1.0: ("tete", skull, (0, .05, -.15), v3(x, y, z), 2.2)
    B = lambda x, y, z=-1.0: ("corps", torso, (0, -2.4, 1.2), v3(x, y, z), 7.0)
    spec = [(H(-.44, .10), .155), (H(.44, .10), .155), (H(-.10, .52), .10), (H(.26, .60), .075), (H(-.42, .50), .085), (B(-.62, .62), .17), (H(.66, .32), .07), (B(.42, .40), .21),
            (H(-.72, .24), .06), (H(.05, .85), .065), (B(1.45, .28), .19), (B(-1.35, .20), .22), (H(-.64, -.22), .065), (H(.62, -.16), .075), (B(-.25, .16), .18), (B(.95, .02), .15), (B(-.95, -.10), .13),
            (H(.46, .86), .05), (H(-.30, .92), .055), (B(.20, -.05), .12), (B(-1.9, .42), .14), (B(1.95, .48), .13), (B(-.48, .92), .12), (B(.55, .86), .14), (B(-.60, .22), .10), (B(.62, .22), .11)]
    for (bone, sdf, c, d, reach), s in spec:
        p, n = on(sdf, c, d, reach)
        n = n * .55 + v3(0, 0, -1) * .75
        out.append((bone, p + v3(0, 0, -1) * s * .25, n / np.linalg.norm(n), s))
    return out


if __name__ == "__main__":
    size = next((int(a) for a in sys.argv[1:] if a.isdigit()), 2048)
    body()
    head()
    jaw()
    paw()
    for p in M.patches:                                                               # la mâchoire est dessinée en place, puis ramenée à son pivot
        if p["bone"] == "machoire":
            o = M.bones["machoire"]["origin"]
            if "raw" in p:
                p["raw"] = (p["raw"][0] - o, *p["raw"][1:])
            else:
                p["P"] = p["P"] - o
    M.paint(size)
    out = os.path.join(ROOT, "art", "guetteur")
    os.makedirs(out, exist_ok=True)
    open(os.path.join(out, ".gdignore"), "w").close()
    M.save(os.path.join(out, "guetteur.bbmodel"))
    if "--jeu" in sys.argv:
        open(os.path.join(ROOT, "assets", "models", "guetteur.png"), "wb").write(M.png)
    print(M.triangles, "triangles")
    vec = lambda v: "Vector3(%.3f, %.3f, %.3f)" % tuple(v)
    for b, p, n, s in eyes():
        print(f'\t[&"{b}", {vec(p)}, {vec(n)}, {s}],')
