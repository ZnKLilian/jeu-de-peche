"""Matières du pêcheur : laine, toile cirée, gros drap, cuir, caoutchouc, laiton, feutre, peau. Couleurs de resources/palette.tres."""
import os
import re

from atelier import F, ROOT, TAU, bell, cellules, froisse, knit, mix, noise, np, step

C = {k: np.array([float(x) for x in v.split(",")[:3]], F) for k, v in re.findall(r"^(\w+) = Color\(([^)]*)\)", open(os.path.join(ROOT, "resources", "palette.tres"), encoding="utf-8").read(), re.M)}
SKIN, HAIR, COAT, WOOL, PANTS, BOOTS, LEATHER, SCARF, FELT, BRASS = (C["fisher_" + k] for k in ("skin", "hair", "coat", "sweater", "trousers", "boots", "leather", "scarf", "hat", "brass"))
BONE, ROPE = C["folk_bone"], C["folk_rope"]
MUD = np.array([.205, .165, .115], F)
THREAD = np.array([.60, .54, .40], F)


def tone(col, k):
    return np.asarray(col, F) * np.asarray(k, F)[..., None]


def fill(c, m, col=None, rough=None, cloth=None, metal=None, skin=None):
    """Pose une matière là où le masque `m` vaut 1."""
    m = np.clip(np.broadcast_to(np.asarray(m, F), c.rough.shape), 0, 1)
    if col is not None:
        c.col = mix(c.col, col, m)
    for name, val in (("rough", rough), ("cloth", cloth), ("metal", metal), ("skin", skin)):
        if val is not None:
            setattr(c, name, getattr(c, name) * (1 - m) + np.asarray(val, F) * m)


def wool_col(col, P, who, h, seed=0):
    """Laine : mailles inégales, creux sombres, zones passées."""
    k = (.62 + .52 * h) * (.92 + .20 * who) * (1 + .13 * noise(P, 9, seed, 3)); out = tone(col, k)
    return mix(out, np.asarray(col, F) * 1.45 + .035, .34 * step(.05, .75, noise(P, 6.5, seed + 5, 3)) * h)


def fuzz(P):
    """Duvet : poils fins couchés au hasard."""
    return noise(P, 620, 41) * .6 + noise(P * F([1, .35, 1]), 900, 42) * .4


def twill(a, b):
    """Gros drap : côtes obliques (a, b en mètres)."""
    return .5 + .5 * np.sin(TAU * (a + b * .62) / .0034)


def oilcloth(c, wear, base=None, seed=0):
    """Toile cirée vieillie : cire pleine dans les creux, passée et farineuse sur les arêtes, cassures fines."""
    P = c.P; base = COAT if base is None else base
    n = noise(P, 7, seed + 3, 4); fine = noise(P, 60, seed + 6, 3); col = tone(base, 1.10 * (1 + .20 * n + .09 * fine))
    old = np.clip(step(.05, .55, noise(P, 11, seed + 27, 4)) * .55 + step(.05, .22, wear) * .8, 0, 1); col = mix(col, np.asarray(base, F) * 1.62 + F([.045, .040, .022]), .62 * old)
    col = mix(col, np.asarray(base, F) * .42, .62 * step(.03, .16, -wear)); col = mix(col, np.asarray(base, F) * .60, .45 * step(.15, .6, noise(P * F([1, .45, 1]), 8, seed + 61, 4)))
    crack = 1 - np.abs(noise(P + .01 * noise(P, 20, 8)[..., None], 26, seed + 33, 3)) * 9; crack = np.clip(crack, 0, 1) * step(-.1, .4, noise(P, 9, seed + 9, 2)); col = mix(col, np.asarray(base, F) * 1.9 + .05, .28 * crack)
    c.col = col; c.rough = np.clip(.60 + .22 * old - .12 * n, .4, .95); c.cloth[:] = .25


def leather(c, col=None, wear=None, seed=0):
    P = c.P; col = LEATHER if col is None else np.asarray(col, F); w = np.zeros(len(P), F) if wear is None else wear
    d, e, who = cellules(P, 620, seed); k = 1.02 + .26 * noise(P, 16, seed + 12, 4) - .22 * step(.16, .02, e); c.col = tone(col, k)
    c.col = mix(c.col, col * 1.75 + .035, .6 * np.clip(step(.05, .25, w) + .5 * step(.2, .7, noise(P, 22, seed + 31, 3)), 0, 1)); c.col = mix(c.col, col * .38, .6 * step(.04, .2, -w)); c.rough = .56 + .14 * noise(P, 30, seed + 2, 2) + .12 * step(.05, .25, w)


def leather_h(P, seed=0):
    return -.00012 * step(.18, .02, cellules(P, 620, seed)[1]) + .0004 * noise(P, 90, seed + 1, 2)


def rubber(c, wear, seed=0):
    P = c.P; k = 1.15 + .16 * noise(P, 9, seed + 7, 3); c.col = tone(BOOTS, k); c.col = mix(c.col, BOOTS * 2.0 + .025, .5 * step(.06, .28, wear) + .22 * step(.2, .7, noise(P * F([1, .3, 1]), 34, seed + 17, 3))); c.rough = .40 + .12 * noise(P, 25, seed + 5, 3) + .2 * step(.06, .28, wear)


def mud(c, amount, seed=0):
    """Boue séchée : croûte claire et mate, éclaboussures. `amount` de 0 (rien) à 1 (couvert)."""
    P = c.P; n = noise(P, 24, seed + 71, 5); m = step(-.12, .22, n + 1.25 * amount - .95); drops = step(.30, .12, cellules(P, 85, seed + 4)[0]) * step(.62, .9, cellules(P, 85, seed + 4)[2]) * step(.02, .3, amount)
    m = np.maximum(m, drops * .85); fill(c, m, tone(MUD, 1.12 + .34 * noise(P, 70, seed + 2, 3)), .95, .1, 0)
    return m


def brass(c, col=None, wear=0.0, seed=0):
    P = c.P; col = BRASS if col is None else np.asarray(col, F); n = noise(P, 95, seed + 13, 4); c.col = tone(col, 1.15 + .15 * n); c.col = mix(c.col, col * F([.42, .44, .40]), .75 * np.clip(step(-.05, .45, n) - 2.5 * np.clip(wear, 0, .3), 0, 1)); c.rough = .34 + .28 * step(-.2, .5, n); c.metal[:] = .85


def stitches(along, off, pitch=.0070, wide=.00115):
    """Points de fil : (masque, relief) le long d'une ligne ; `off` : distance à la ligne, `along` : longueur (m)."""
    t = (along / pitch) % 1 - .5; m = step(wide, wide * .45, np.abs(off + .0006 * t)) * step(.36, .26, np.abs(t)); return m


def sew(c, along, off, col=None, pitch=.0066, dip=.45, reach=.0042):
    """Couture : le fil, et l'étoffe tirée autour."""
    m = stitches(along, off, pitch); c.col = c.col * (1 - dip * bell(off, reach) * (1 - m))[..., None]; fill(c, m, THREAD * .72 if col is None else col, .8, .5)
    return m
