"""Atelier des choses arrachées : un objet est un assemblage de morceaux (`Part`), chacun avec sa forme et sa matière.

Un objet tient dans un cube d'environ 1,6 ; le jeu le met à sa taille (scripts/descent/haul_treasures.gd). +Y : le haut, où mord la
ligne ; -Z : la face montrée. Le maillage, le dépliage et les ombres viennent de l'atelier du pêcheur (tools/pecheur/).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "pecheur"))
from atelier import F, ROOT, TAU, Brush, Solid, at, bell, capsule, cellules, chain, chance, ell, froisse, mix, noise, np, ramp, rot, smax, smin, smooth_path, step, to, unit, v3  # noqa: E402,F401
from matieres import BONE, BOOTS, BRASS, C, LEATHER, MUD, ROPE, SCARF, SKIN, tone  # noqa: E402,F401


# --- Formes ------------------------------------------------------------------------------------------------------

def box(p, h, r=.006):
    q = np.abs(p) - np.asarray(h, F) + F(r); return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - F(r)


def cyl(p, r, h, k=.006):
    """Cylindre d'axe Y, demi-hauteur h."""
    q = np.stack([np.hypot(p[..., 0], p[..., 2]) - r + k, np.abs(p[..., 1]) - h + k], -1); return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - F(k)


def ring(p, R, r, axis=2):
    a = [i for i in range(3) if i != axis]; return np.hypot(np.hypot(p[..., a[0]], p[..., a[1]]) - R, p[..., axis]) - F(r)


def lathe(p, prof, thick=None):
    """Révolution autour de Y d'un profil [(rayon, hauteur)] ; `thick` : coque de cette épaisseur, sinon plein."""
    r, y = np.hypot(p[..., 0], p[..., 2]), p[..., 1]; q = np.asarray(prof, F); best = np.full(r.shape, 9.0, F); sgn = np.zeros(r.shape, F)
    for a, b in zip(q[:-1], q[1:]):
        e = b - a; w = np.stack([r - a[0], y - a[1]], -1); h = np.clip((w @ e) / (e @ e + 1e-9), 0, 1); d = np.linalg.norm(w - h[..., None] * e, axis=-1); near = d < best; best = np.where(near, d, best); sgn = np.where(near, e[0] * w[..., 1] - e[1] * w[..., 0], sgn)
    if thick:
        return best - F(thick)
    R = np.interp(y, q[:, 1], q[:, 0]); return np.where((r < R) & (y > q[0, 1]) & (y < q[-1, 1]), -best, best)


def bbox_chain(pts, r):
    q = np.asarray(pts, float); r = float(np.max(r)); return q.min(0) - r, q.max(0) + r


class Part:
    """`f(p)` : distance dans le repère `m` ; `mat` : matière ; `lo`, `hi` : boîte dans ce repère."""

    def __init__(self, f, mat, lo, hi, m=None, seed=0, **k):
        self.f, self.mat, self.lo, self.hi, self.seed, self.k = f, mat, np.asarray(lo, F), np.asarray(hi, F), seed, k; self.m = np.eye(4) if m is None else m; self.inv = np.linalg.inv(self.m)

    def d(self, p):
        q = to(self.inv, p); e = np.linalg.norm(np.maximum(np.maximum(self.lo - q, q - self.hi), 0), axis=-1); near = e < .05; out = (e + .02).astype(F)
        if near.any():
            out[near] = self.f(q[near])
        return out


def plank(h, m, mat, seed=0, r=.005, warp=.004, **k):
    """Planche : `h` demi-tailles, fil du bois selon X."""
    h = np.asarray(h, float); return Part(lambda p: box(p + np.stack([p[..., 0] * 0, warp * np.sin(p[..., 0] * 7 + seed), p[..., 0] * 0], -1), h, r) + .0025 * noise(p * F([.6, 2, 2]), 14, seed % 40, 2), mat, -h - .02, h + .02, m, seed, **k)


def line(pts, r, mat, seed=0, k=0.0, knots=8, bump=0.0, **kw):
    """Corde, racine, algue, os long : une chaîne de rayons le long d'une courbe."""
    path = smooth_path(pts, knots); rr = np.interp(np.linspace(0, 1, len(path)), np.linspace(0, 1, len(np.atleast_1d(r))), np.atleast_1d(r)).astype(F); lo, hi = bbox_chain(path, rr)
    return Part(lambda p: chain(p, path, rr, k) - (bump * noise(p, 30, seed % 40, 2) if bump else 0), mat, lo - .015, hi + .015, None, seed, path=path, **kw)


def blob(f, mat, lo, hi, m=None, seed=0, **k):
    return Part(f, mat, lo, hi, m, seed, **k)


# --- Matières ----------------------------------------------------------------------------------------------------
# Chaque matière : m(q, w, s, k) -> (couleur, rugosité, métal, lueur), et m.h(q, s, k) -> relief. q : repère du morceau, w : saillie.

H = lambda *a: np.array(a, F)


def matter(h):
    def deco(f):
        f.h = h; return f
    return deco


def _grain(q, s):
    r = q * F([.10, 1, 1]); return noise(r + .02 * noise(q, 5, 3)[..., None], 62, s % 40, 3), noise(r, 190, (s + 7) % 40, 2)


@matter(lambda q, s, k: .0022 * _grain(q, s)[0] + .0012 * _grain(q, s)[1] - .004 * step(.55, .75, noise(q * F([.12, 1, 1]), 34, (s + 3) % 40, 2)))
def bois(q, w, s, k):
    a, b = _grain(q, s); base = np.asarray(k.get("col", (.34, .25, .165)), F) * (.88 + .24 * chance(s, 3)); c = tone(base, 1 + .34 * a + .16 * b); c = mix(c, base * 1.7 + .05, .55 * step(.03, .25, w)); c = mix(c, base * .30, .75 * step(.03, .25, -w)); c = mix(c, base * .25, .8 * step(.55, .75, noise(q * F([.12, 1, 1]), 34, (s + 3) % 40, 2)))
    return c, .82 - .1 * a, 0, 0


@matter(lambda q, s, k: .006 * noise(q, 26, s % 40, 4) - .004 * step(.09, .02, cellules(q, 9, s % 40)[1]) - .003 * step(.5, .8, noise(q, 70, 9, 2)))
def pierre(q, w, s, k):
    base = np.asarray(k.get("col", (.40, .40, .37)), F); n = noise(q, 6, s % 40, 4); c = tone(base, .95 + .28 * n + .10 * noise(q, 60, 8, 3)); c = mix(c, base * 1.5 + .04, .5 * step(.03, .25, w)); c = mix(c, base * .30, .8 * step(.02, .22, -w)); c = mix(c, base * .45, .7 * step(.09, .02, cellules(q, 9, s % 40)[1])); return c, .92, 0, 0


@matter(lambda q, s, k: .0016 * noise(q, 90, s % 40, 3) - .0022 * step(.05, .01, cellules(q, 22, s % 40)[1]) * step(0, .4, noise(q, 7, 5, 2)))
def os_(q, w, s, k):
    base = np.asarray(k.get("col", (.76, .69, .53)), F); c = tone(base, .96 + .16 * noise(q, 9, s % 40, 4)); c = mix(c, base * F([.48, .38, .26]), .75 * step(.02, .2, -w) + .35 * step(.1, .6, noise(q, 13, 6, 3))); c = mix(c, base * 1.22, .5 * step(.04, .25, w)); return mix(c, base * .3, .6 * step(.05, .01, cellules(q, 22, s % 40)[1]) * step(0, .4, noise(q, 7, 5, 2))), .58, 0, 0


@matter(lambda q, s, k: .0022 * noise(q, 40, s % 40, 3))
def bronze(q, w, s, k):
    base = np.asarray(k.get("col", (.50, .36, .19)), F); n = noise(q, 9, s % 40, 4) + .5 * noise(q * F([1, .25, 1]), 24, 4, 3); v = np.clip(step(-.15, .45, n) + step(.02, .2, -w), 0, 1); v = v * (1 - .85 * step(.04, .2, w)); c = tone(base, 1 + .15 * noise(q, 50, 3, 2)); c = mix(c, tone(H(.20, .43, .36), 1 + .3 * noise(q, 40, 7, 3)), .88 * v); return mix(c, base * 1.6 + .04, .6 * step(.06, .25, w)), .36 + .5 * v, .85 * (1 - .9 * v), 0


@matter(lambda q, s, k: .0035 * noise(q, 46, s % 40, 4))
def fer(q, w, s, k):
    n = noise(q, 14, s % 40, 4); c = tone(H(.15, .14, .14), 1 + .3 * n); rust = np.clip(step(-.3, .3, n), 0, 1); c = mix(c, tone(H(.42, .19, .08), 1 + .4 * noise(q, 60, 3, 3)), .85 * rust); return mix(c, H(.50, .46, .42), .5 * step(.06, .25, w)), .55 + .4 * rust, .6 * (1 - rust), 0


def _twist(q, k):
    path = k["path"]; i = np.argmin(((q[:, None, :] - path[None, ::3]) ** 2).sum(-1), axis=1) * 3; L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); d = q - path[np.minimum(i, len(path) - 1)]; return L[np.minimum(i, len(L) - 1)] + (d * unit(np.gradient(path, axis=0))[np.minimum(i, len(path) - 1)]).sum(-1), np.arctan2(d[:, 0] + d[:, 1] * .5, d[:, 2])


@matter(lambda q, s, k: .004 * np.abs(np.sin(_twist(q, k)[0] * 95 + _twist(q, k)[1] * 1.5)))
def corde(q, w, s, k):
    l, a = _twist(q, k); t = np.abs(np.sin(l * 95 + a * 1.5)); c = tone(ROPE * 1.25, .45 + .75 * t + .15 * noise(q, 120, 3, 2)); return c, .95, 0, 0


@matter(lambda q, s, k: .003 * noise(q * F([1, .15, 1]), 90, s % 40, 2))
def algue(q, w, s, k):
    c = tone(H(.13, .21, .08), 1 + .5 * noise(q * F([1, .15, 1]), 50, s % 40, 3)); return mix(c, H(.34, .42, .14), .5 * step(.1, .6, noise(q, 16, 3, 2))), .38, 0, 0


@matter(lambda q, s, k: .008 * noise(q * F([1, .22, 1]), 26, s % 40, 3) + .003 * noise(q, 90, 4, 2))
def ecorce(q, w, s, k):
    base = np.asarray(k.get("col", (.27, .21, .15)), F); n = noise(q * F([1, .22, 1]), 26, s % 40, 3); c = tone(base, 1 + .45 * n); c = mix(c, base * 1.8 + .04, .45 * step(.04, .25, w)); return mix(c, base * .3, .7 * step(.03, .2, -w)), .9, 0, 0


@matter(lambda q, s, k: .010 * noise(q, 12, s % 40, 4) + .004 * noise(q, 60, 5, 3))
def terre(q, w, s, k):
    c = tone(MUD * 1.0, 1 + .4 * noise(q, 11, s % 40, 4)); peb = cellules(q, 26, s % 40); c = mix(c, tone(H(.42, .40, .36), .7 + .6 * peb[2]), .8 * step(.36, .28, peb[0]) * step(.62, .7, peb[2])); return mix(c, H(.07, .055, .04), .6 * step(.02, .2, -w)), .88, 0, 0


@matter(lambda q, s, k: .004 * noise(q, 18, s % 40, 3) + .0035 * np.exp(-(noise(q + .02 * noise(q, 12, 2)[..., None], 8, s % 40 + 1, 2) / .07) ** 2) + .0008 * noise(q, 160, 4, 2))
def chair(q, w, s, k):
    base = np.asarray(k.get("col", (.50, .20, .17)), F); n = noise(q, 6, s % 40, 4); c = tone(base, .95 + .3 * n); v = np.exp(-(noise(q + .02 * noise(q, 12, 2)[..., None], 8, s % 40 + 1, 2) / .07) ** 2); c = mix(c, H(.20, .05, .10), .75 * v); c = mix(c, H(.80, .55, .42), .4 * step(.04, .25, w)); c = mix(c, base * .35, .7 * step(.02, .2, -w)); return c, .30 + .15 * n, 0, k.get("glow", 0) * np.clip(.35 + .5 * n - v * .4, 0, 1)


@matter(lambda q, s, k: .004 * np.sin(np.linalg.norm(q * F([1, 1.3, 1]) - F(k.get("eye", (0, -.4, 0))), axis=-1) * 90 + 2 * noise(q, 5, 3, 2)))
def coquille(q, w, s, k):
    g = np.linalg.norm(q * F([1, 1.3, 1]) - F(k.get("eye", (0, -.4, 0))), axis=-1); b = np.sin(g * 45 + 2 * noise(q, 5, 3, 2)); c = mix(tone(H(.12, .13, .17), 1 + .3 * noise(q, 20, 4, 3)), H(.40, .36, .30), .45 * step(-.2, .9, b)); return mix(c, H(.62, .60, .55), .5 * step(.04, .25, w)), .48, .05, 0


@matter(lambda q, s, k: .002 * noise(q, 9, s % 40, 3))
def nacre(q, w, s, k):
    a = noise(q, 5, s % 40, 3) * 3 + q[:, 1] * 9; c = .74 + .13 * np.stack([np.sin(a), np.sin(a + 2.1), np.sin(a + 4.2)], -1); return c.astype(F) * F([1.0, .96, .97]), .14, .25, k.get("glow", .12)


@matter(lambda q, s, k: .0015 * noise(q, 30, s % 40, 2))
def cristal(q, w, s, k):
    col = np.asarray(k.get("col", (.55, .83, .90)), F); g = np.clip(.5 + .5 * noise(q, 7, s % 40, 3) + 1.1 * step(.02, .25, w), 0, 1.3); return tone(col, .45 + .60 * g), .10 + .1 * noise(q, 40, 3, 2), .05, k.get("glow", .55) * g


@matter(lambda q, s, k: .003 * froisse(q * F([1, .5, 1]), 14, s % 30, 2) + .0006 * np.sin(q[..., 0] * 900) * np.sin(q[..., 1] * 900))
def toile(q, w, s, k):
    base = np.asarray(k.get("col", (.66, .64, .57)), F); c = tone(base, .92 + .22 * noise(q, 7, s % 40, 4)); c = mix(c, base * F([.45, .42, .32]), .65 * step(.02, .2, -w) + .4 * step(.1, .6, noise(q, 10, 6, 3))); return c, .85, 0, 0


@matter(lambda q, s, k: .0015 * np.sin(q[..., 1] * 420))
def papier(q, w, s, k):
    base = H(.74, .67, .48); c = tone(base, .92 + .18 * noise(q, 8, s % 40, 4)); c = mix(c, base * F([.5, .42, .3]), .6 * step(.1, .6, noise(q, 6, 6, 3))); g = 0
    if k.get("ecrit"):
        ln = q[:, 2] * 26; row = np.floor(ln); word = noise(np.stack([q[:, 0] * 46, row * 3.7, row * 0], -1), 1, 5, 2); ink = step(.22, .10, np.abs(ln - row - .5 + .22 * noise(np.stack([q[:, 0] * 130, row * 5, row * 0], -1), 1, 6, 2))) * step(-.05, .05, word) * step(.36, .33, np.abs(np.abs(q[:, 0]) - .40)); c = mix(c, H(.45, .05, .03), .9 * ink); g = .9 * ink
    return c, .9, 0, g


@matter(lambda q, s, k: .002 * noise(q, 40, s % 40, 3))
def cuir(q, w, s, k):
    base = np.asarray(k.get("col", (.24, .12, .08)), F); d, e, _ = cellules(q, 46, s % 40); c = tone(base, .9 + .25 * noise(q, 8, s % 40, 4) - .2 * step(.12, .02, e)); c = mix(c, base * 1.9 + .04, .5 * step(.04, .25, w)); return mix(c, base * .35, .7 * step(.02, .2, -w)), .55, 0, 0


@matter(lambda q, s, k: 0 * q[..., 0])
def lueur(q, w, s, k):
    """Ce qui éclaire : flamme, vitre, eau de source."""
    col = np.asarray(k.get("col", (1.0, .72, .34)), F); n = noise(q, 8, s % 40, 3); return tone(col, .9 + .15 * n), .2, 0, k.get("glow", 1.0) * (.85 + .2 * n)


@matter(lambda q, s, k: -.004 * step(.03, .006, cellules(q * F([1, 1, .001]), 7, s % 40)[1]))
def verre(q, w, s, k):
    e = cellules(q * F([1, 1, .001]), 7, s % 40)[1]; n = noise(q * F([1, 1, 0]), 4, 3, 4); c = tone(H(.10, .15, .19), 1 + .7 * n); c = mix(c, H(.75, .88, .92), .85 * step(.03, .006, e)); return c, .06, .7, .18 * np.clip(n + .3, 0, 1) + .5 * step(.03, .006, e)


@matter(lambda q, s, k: .001 * noise(q, 40, 4, 2))
def oeil(q, w, s, k):
    """Globe : iris vers -Z."""
    d = unit(q - F(k.get("c", (0, 0, 0)))); r = np.arccos(np.clip(-d[:, 2], -1, 1)); a = np.arctan2(d[:, 1], d[:, 0]); R = k.get("r", .62); slit = np.hypot(d[:, 0] * k.get("slit", 3.2), d[:, 1]) ; c = tone(H(.80, .72, .58), 1 - .25 * step(.6, 2.0, r)); vein = np.exp(-(noise(np.stack([np.cos(a) * 5, np.sin(a) * 5, r * 2], -1), 1, 5, 3) / .055) ** 2) * step(R, R + .5, r); c = mix(c, H(.50, .05, .04), .85 * vein)
    fib = noise(np.stack([np.cos(a) * 14, np.sin(a) * 14, r * 3], -1), 1, 6, 3); iris = np.asarray(k.get("col", (.90, .16, .05)), F); m = step(R, R - .05, r); ic = mix(tone(iris, .55 + .5 * fib + .5 * r / R), iris * F([1.1, 2.6, 2.0]) + .05, .6 * bell(slit - R * .52, .06)); c = mix(c, ic, m); c = mix(c, H(.10, .01, .01), .9 * bell(r - R, .035)); pup = step(R * .46, R * .40, slit); c = mix(c, H(.004, .002, .003), pup); return c, .07, 0, k.get("glow", .9) * m * (1 - pup) * (.55 + .5 * fib)


# --- Peinture ----------------------------------------------------------------------------------------------------

class Objet:
    """`parts` : morceaux ; `hook` : où mord la ligne ; `voile` : part d'algues et de vase déposées."""

    def __init__(self, name, parts, hook, voile=.35, tris=7000, cell=.0075, algae=()):
        self.name, self.hook, self.voile = name, hook, voile; self.parts = list(parts) + list(algae)
        corners = np.concatenate([to(p.m, np.array([[(p.lo, p.hi)[i >> k & 1][k] for k in range(3)] for i in range(8)], F)) for p in self.parts]); self.solid = Solid(name, name, None, self.paint, sdf=self.sdf, lo=corners.min(0) - .03, hi=corners.max(0) + .03, cell=cell, tris=tris, density=1.0)

    def sdf(self, p):
        s = p.shape[:-1]; q = p.reshape(-1, 3); d = np.full(len(q), 9.0, F)
        for part in self.parts:
            d = np.minimum(d, part.d(q))
        return d.reshape(s)

    def paint(self, c):
        P = c.P; D = np.stack([p.d(P) for p in self.parts]); who = D.argmin(0); w = np.clip(c.wear(.010) * 1.0, -1, 1); c.glow = np.zeros(len(P), F)
        for i in np.unique(who):
            m = who == i; p = self.parts[i]; col, r, me, g = p.mat(to(p.inv, P[m]), w[m], p.seed, p.k); c.col[m], c.rough[m], c.metal[m], c.glow[m] = col, r, me, g
        # Vase et algues : elles se posent sur le dessus et dans les creux, et coulent.
        up = c.N[:, 1]; drip = noise(P * F([1, .18, 1]), 22, 31, 3); v = self.voile * step(.05, .6, .55 * up + .55 * drip + .5 * noise(P, 6, 33, 3) - .4 * w) * (c.glow < .25); c.col = mix(c.col, tone(H(.17, .22, .09), 1 + .45 * noise(P, 60, 34, 3)), np.clip(v * 1.5, 0, .92)); c.rough = c.rough * (1 - v) + .75 * v; c.metal = c.metal * (1 - v)
        edge = np.sort(D, axis=0)[1] - D.min(0) if len(D) > 1 else np.full(len(P), 9.0, F); c.col = c.col * (1 - .45 * bell(edge, .010))[:, None]

        def h(Q, u, vv):
            out = np.zeros(len(Q), F)
            for i in np.unique(who):
                m = who == i; p = self.parts[i]; out[m] = p.mat.h(to(p.inv, Q[m]), p.seed, p.k)
            return out + self.voile * .004 * noise(Q, 70, 35, 2) * (v > .1)
        c.bump(h, 1.2e-3)


def weeds(spots, seed=0, long=.35, r=.0125):
    """Paquets d'algues qui pendent sous des points : trois brins inégaux par paquet."""
    g = np.random.default_rng(seed); out = []
    for i, s in enumerate(spots):
        for j in range(3):
            c = np.asarray(s, float) + (g.uniform(-.035, .035), .015, g.uniform(-.035, .035)); l = long * g.uniform(.45, 1.35); a = g.uniform(-.06, .06, 2); out.append(line([c, c + (a[0] * .6, -l * .35, a[1] * .6), c + (a[0] * 1.8, -l * .7, a[1]), c + (a[0], -l, a[1] * 1.8)], [r, r * 1.3, r, r * .35], algue, seed + i * 3 + j, knots=5))
    return out
