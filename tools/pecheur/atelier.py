"""Atelier du pêcheur : des volumes et des nappes, un maillage d'un seul tenant sur squelette, une peau peinte au relief près.

`Solid` : volume donné par une distance signée (négative dedans), maillé par OpenVDB puis allégé et déplié par Blender (deplier.py).
`Sheet` : nappe paramétrée f(u, v), pour ce qui a un fil : écharpe, cordes, courroies, boutons.
Chaque point de la texture est ramené sur la forme exacte ; la peinture (`paint(c)`) y pose couleur, rugosité, matière et relief.

Repère : celui du pêcheur debout dans le jeu, en mètres, pieds à y = 0, regard vers -Z, bras écartés (pose de pose, `BIND`).
"""
import json
import os
import struct
import sys

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "poissons"))
from sculpture import bell, blur, cellules, chance, curve, load_vdb, mix, noise, polyline, ramp, smax, smin, smooth_path, step, unit  # noqa: E402,F401

F = np.float32
TAU = 2 * np.pi
ROOT = os.path.dirname(os.path.dirname(HERE))
TETRA = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)


def v3(*a):
    return np.array(a, F)


# --- Squelette ---------------------------------------------------------------------------------------------------

def rot(axis, a):
    c, s = np.cos(a), np.sin(a); i = "xyz".index(axis); m = np.eye(4); j, k = (i + 1) % 3, (i + 2) % 3
    m[j, j] = m[k, k] = c; m[j, k], m[k, j] = -s, s
    return m


def at(x, y, z):
    m = np.eye(4); m[:3, 3] = x, y, z
    return m


SIDES = (("d", 1), ("g", -1))
ARM_OUT, LEG_OUT = .46, .13                      # bras et jambes écartés dans la pose de pose
CAP_FOLLOW = .7                                  # comme dans scripts/fishing/fisher.gd
PHALANX, FINGERS = (.030, .025, .021), (.95, 1.06, 1.0, .82)
EYE, BROW, STACHE = v3(.036, .172, -.0835), v3(.040, .200, -.101), v3(.003, .1065, -.120)      # recopiés dans fisher_body.gd
JAW, MOUTH, HAT = v3(0, .125, -.005), v3(0, .088, -.104), v3(0, .223, .008)


BEARD, HOOK, SCARF_1, SCARF_2 = v3(0, .040, -.070), v3(-.085, .015, .205), v3(-.034, .545, -.202), v3(-.040, .406, -.222)     # pièces qui pendent


def skeleton():
    """Place de chaque os dans la pose de pose. Mêmes articulations que Fisher ; les « _mi » suivent leur joint à moitié."""
    b = {"bassin": at(0, .975, .02)}; b["buste"] = b["bassin"]; b["pan_d"] = b["pan_g"] = b["buste"]
    b["tete"] = b["buste"] @ at(0, .6, -.06)
    b["chapeau"], b["machoire"], b["bouche"] = (b["tete"] @ at(*p) for p in (HAT, JAW, MOUTH)); b["barbe"] = b["tete"] @ at(*BEARD)
    b["lanterne"], b["echarpe_1"], b["echarpe_2"] = (b["buste"] @ at(*p) for p in (HOOK, SCARF_1, SCARF_2))
    for n, sx in SIDES:
        for part, p in (("oeil", EYE), ("paupiere", EYE), ("sourcil", BROW), ("moustache", STACHE)):
            b[f"{part}_{n}"] = b["tete"] @ at(sx * p[0], p[1], p[2])
        hip = b["bassin"] @ at(sx * .1, -.02, 0)
        b["hanche_mi_" + n], b["cuisse_" + n] = hip @ rot("z", sx * LEG_OUT * .5), hip @ rot("z", sx * LEG_OUT)
        b["tibia_" + n] = b["genou_mi_" + n] = b["cuisse_" + n] @ at(0, -.43, 0); b["pied_" + n] = b["tibia_" + n] @ at(0, -.43, 0)
        sh = b["buste"] @ at(sx * .214, .5, -.04)
        b["epaulette_" + n], b["epaule_" + n] = sh @ rot("z", sx * ARM_OUT * CAP_FOLLOW), sh @ rot("z", sx * ARM_OUT)
        b["coude_" + n] = b["coude_mi_" + n] = b["epaule_" + n] @ at(0, -.29, 0); hand = b["main_" + n] = b["coude_" + n] @ at(0, -.245, 0)
        for k in range(4):
            m = hand @ at(0, -.082, -.0295 + .0197 * k) @ rot("x", (k - 1.5) * -.16)
            for j in range(3):
                b[f"doigt_{n}_{k}_{j}"] = m; m = m @ at(0, -PHALANX[j] * FINGERS[k], 0)
        m = hand @ at(-sx * .008, -.022, -.034) @ rot("y", 0) @ rot("x", .75) @ rot("z", -sx * .2)
        b[f"pouce_{n}_0"] = m; b[f"pouce_{n}_1"] = m @ at(0, -.036, 0)
    return b


BIND = skeleton()
BONES = list(BIND)
INV = {k: np.linalg.inv(m) for k, m in BIND.items()}


def to(m, p):
    return (p @ m[:3, :3].T.astype(F) + m[:3, 3].astype(F)).astype(F)


def pose(p, w, moved):
    """Déforme des points comme le fera le jeu : `moved` donne la nouvelle place de quelques os."""
    out = np.zeros_like(p)
    for i, b in enumerate(BONES):
        k = w[:, i:i + 1]
        if k.any():
            out += k * to(moved.get(b, BIND[b]) @ INV[b], p)
    return out


# --- Formes de base ----------------------------------------------------------------------------------------------

def ell(p, c, r):
    q = (p - np.asarray(c, F)) / np.asarray(r, F); l = np.sqrt((q * q).sum(-1)); g = np.sqrt(((q / np.asarray(r, F)) ** 2).sum(-1))
    return l * (l - 1) / np.maximum(g, 1e-6)


def capsule(p, a, b, ra, rb):
    a, b = np.asarray(a, F), np.asarray(b, F); ab = b - a; h = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - h[..., None] * ab, axis=-1) - (ra + (rb - ra) * h)


def chain(p, pts, radii, k=0.0):
    d = None
    for a, b, ra, rb in zip(pts[:-1], pts[1:], radii[:-1], radii[1:]):
        c = capsule(p, a, b, ra, rb); d = c if d is None else smin(d, c, k) if k else np.minimum(d, c)
    return d


def sym(p):
    return np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)


def box2(x, y, hx, hy, r):
    qx, qy = np.abs(x) - hx + r, np.abs(y) - hy + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def oval(p, rx, front, back, n=2.2):
    """Section d'un membre : (distance à la peau, angle depuis l'avant, rayon). `rx`, `front`, `back` : demi-axes en ce point."""
    x, z = p[..., 0], p[..., 2]; rho = np.sqrt(x * x + z * z) + 1e-6; rz = np.where(z < 0, front, back); c, s = np.abs(x) / rho, np.abs(z) / rho
    r = ((c / rx) ** n + (s / rz) ** n) ** (-1 / n)
    return (rho - r) * .92, np.arctan2(x, -z), r


def pli(s, th, c, w, amp, tilt=0.0, ph=0.0, face=0.0, span=1.0, sharp=.55):
    """Un pli d'étoffe qui fait le tour d'un membre : bourrelet, puis creux net dessous."""
    x = (s - c - tilt * np.sin(th - ph)) / w; k = np.clip((np.cos(th - face) - 1 + 2 * span) / (2 * span), 0, 1) if span < 1 else 1.0
    return amp * k * (np.exp(-x * x) - .85 * np.exp(-((x - 1.25) / sharp) ** 2))


def eventail(s, th, c, face, amp, count=3, spread=.030, reach=1.5):
    """Plis en éventail : serrés au creux du coude ou du genou (`face`), ils s'ouvrent et s'effacent en faisant le tour."""
    a = np.abs((th - face + np.pi) % TAU - np.pi); fade = np.exp(-(a / reach) ** 2); k = (s - c) / (spread * (.42 + .9 * (1 - np.cos(a))))
    wave = np.cos(np.pi * k) ; return amp * fade * np.exp(-(k / count) ** 4) * (np.maximum(wave, 0) ** .7 - .75 * np.maximum(-wave, 0) ** 2.2)


def froisse(p, freq, seed, oct=2):
    """Froissement : bosses molles, quelques creux plus nets."""
    q = p + .010 * np.stack([noise(p, 14, seed + 1), noise(p, 14, seed + 2), noise(p, 14, seed + 3)], -1); n = noise(q, freq, seed, oct, .4)
    return .75 * n - .55 * np.exp(-(noise(q, np.asarray(freq) * 1.3, seed + 9) / .16) ** 2) * step(-.1, .5, n)


def knit(a, b, seed=0):
    """Maille jersey : colonnes de V. `a` en colonnes, `b` en rangs ; (relief de 0 à 1, hasard de la maille)."""
    b = b + .06 * np.sin(a * 1.7) ; x = a % 1 - .5; ax = np.abs(x); y = b + .95 * ax
    leg = np.exp(-((ax - .24) / .165) ** 2); bead = .5 + .5 * np.cos(TAU * y)
    return leg * (.45 + .55 * bead ** .8), chance(np.floor(a), np.floor(y + .5), seed)


# --- Pièces ------------------------------------------------------------------------------------------------------

class Piece:
    def __init__(self, name, group, weights, paint, density=1.0, frame="", **k):
        self.name, self.group, self.weights, self.paint, self.density = name, group, weights, paint, density
        self.frame = BIND[frame] if isinstance(frame, str) and frame else (np.eye(4) if isinstance(frame, str) else frame)
        self.inv = np.linalg.inv(self.frame); self.__dict__.update(k)


class Solid(Piece):
    """`sdf(p)` dans le repère `frame` ; `lo`, `hi` : boîte ; `cell` : finesse du volume ; `tris` : triangles gardés."""

    def mesh(self, coarse=1.0):
        import openvdb
        c = self.cell * (coarse if self.cell > .0025 else 1); ax = [np.arange(self.lo[i], self.hi[i] + c, c, F) for i in range(3)]
        d = np.concatenate([self.sdf(np.stack(np.meshgrid(ax[0][i:i + 24], ax[1], ax[2], indexing="ij"), -1)) for i in range(0, len(ax[0]), 24)])
        g = openvdb.FloatGrid(c * 3); g.copyFromArray(np.nan_to_num(np.clip(d, -c * 3, c * 3)).astype(F)); P, tri, quad = g.convertToPolygons(isovalue=0.0, adaptivity=0.0)
        P = np.stack([np.interp(P[:, i], np.arange(len(ax[i])), ax[i]) for i in range(3)], -1).astype(F)
        f = np.concatenate([tri.reshape(-1, 3), quad[:, [0, 1, 2]], quad[:, [0, 2, 3]]]).astype(np.int64)
        P = self.snap(P, 2)[0]; n = self.normal(P); q = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]])
        if (q * n[f[:, 0]]).sum() < 0:
            f = f[:, ::-1]
        return P, f, None

    def grad(self, p, e):
        return sum(self.sdf(p + q * F(e))[..., None] * q for q in TETRA) / (4 * F(e))

    def normal(self, p, e=None):
        return unit(self.grad(p, e or self.cell * .5)).astype(F)

    def snap(self, p, n=2):
        e = self.cell * .5; g = None; start = p
        for _ in range(n):
            g = self.grad(p, e); d = np.clip(self.sdf(p), -.004, .004); p = p - g * (d / np.maximum((g * g).sum(-1), .3))[..., None]
        far = np.linalg.norm(p - start, axis=-1, keepdims=True)
        return np.where(far > .008, start, p).astype(F), g


class Sheet(Piece):
    """`f(u, v)` dans le repère `frame` ; `us`, `vs` : rangs ; `loop` : u fait le tour."""

    def grid(self, u, v):
        return np.asarray(self.f(u, v), F)

    def mesh(self, coarse=1.0):
        U, V = np.meshgrid(self.us, self.vs, indexing="ij"); P = self.grid(U.ravel().astype(F), V.ravel().astype(F)); nu, nv = U.shape
        a = np.arange(nu * nv).reshape(nu, nv); q = np.stack([a[:-1, :-1], a[1:, :-1], a[1:, 1:], a[:-1, 1:]], -1).reshape(-1, 4); f = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        area = np.linalg.norm(np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]]), axis=1); f = f[area > 1e-11]
        n = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]]); m = P[f].mean(1)
        out = (n * (m - np.asarray(self.core(m) if callable(getattr(self, "core", None)) else getattr(self, "core", P.mean(0)), F))).sum()
        self.flip = out < 0
        if self.flip:
            f = f[:, ::-1]
        # Dépliage naturel : la longueur et le tour, mesurés sur la pièce.
        G = P.reshape(nu, nv, 3)
        along = lambda d: np.concatenate([[0], np.cumsum(np.maximum(d, 1e-5))])
        wide, long = along(np.percentile(np.linalg.norm(np.diff(G, axis=0), axis=2), 75, axis=1)), along(np.linalg.norm(np.diff(G, axis=1), axis=2).mean(0))
        uv = np.stack([np.repeat(wide, nv), np.tile(long, nu)], -1)
        return P, f, uv[f]


class Brush:
    """Points d'une pièce en cours de peinture (repère de la pièce)."""

    def __init__(self, piece, P, u, v):
        self.piece, self.u, self.v = piece, u, v
        if isinstance(piece, Solid):
            self.P, g = piece.snap(P, 3); self.N = piece.normal(self.P, piece.cell * .35); self.solid = True
        else:
            self.solid = False; e = 2e-4; self.P = piece.grid(u, v)
            uu, vv = np.where(u > .5, u - e, u + e), np.where(v > .5, v - e, v + e); self.du, self.dv = (uu - u)[:, None], (vv - v)[:, None]
            self.Pu, self.Pv = (piece.grid(uu, v) - self.P) / self.du, (piece.grid(u, vv) - self.P) / self.dv
            n = np.cross(self.Pu, self.Pv); bad = np.linalg.norm(n, axis=-1) < 1e-9; n = unit(n + 1e-12) * (-1 if piece.flip else 1); n[bad] = v3(0, 1, 0); self.N = n.astype(F); self.uu, self.vv = uu, vv
        n = len(P); self.col = np.ones((n, 3), F) * .5; self.rough = np.full(n, .85, F); self.cloth = np.zeros(n, F); self.metal = np.zeros(n, F); self.skin = np.zeros(n, F)
        self.normal = self.N

    def __getattr__(self, k):
        if k in "xyz" and len(k) == 1:
            return self.P[..., "xyz".index(k)]
        raise AttributeError(k)

    def wear(self, e=.004):
        """Saillie locale : positive sur les arêtes, négative dans les creux (volumes seulement)."""
        a = unit(np.cross(self.N, np.where(np.abs(self.N[:, 1:2]) < .8, v3(0, 1, 0), v3(1, 0, 0)))); b = np.cross(self.N, a); s = self.piece.sdf
        return sum(s(self.P + q * F(e)) for q in (a, -a, b, -b)) / (4 * F(e))

    def bump(self, h, e=3.5e-4):
        """Creuse la normale par le relief `h(P, u, v)`, en mètres."""
        P, u, v = self.P, self.u, self.v; h0 = h(P, u, v)
        if self.solid:
            a = unit(np.cross(self.N, np.where(np.abs(self.N[:, 1:2]) < .8, v3(0, 1, 0), v3(1, 0, 0)))).astype(F); b = np.cross(self.N, a)
            g = ((h(P + a * e, u, v) - h0) / e)[:, None] * a + ((h(P + b * e, u, v) - h0) / e)[:, None] * b
        else:
            hu = (h(self.piece.grid(self.uu, v), self.uu, v) - h0) / self.du[:, 0]; hv = (h(self.piece.grid(u, self.vv), u, self.vv) - h0) / self.dv[:, 0]
            E, G, K = (self.Pu**2).sum(-1) + 1e-10, (self.Pv**2).sum(-1) + 1e-10, (self.Pu * self.Pv).sum(-1); det = np.maximum(E * G - K * K, E * G * .05)
            g = ((G * hu - K * hv) / det)[:, None] * self.Pu + ((E * hv - K * hu) / det)[:, None] * self.Pv
        m = np.linalg.norm(g, axis=-1, keepdims=True); self.normal = unit(self.normal - g * np.minimum(1, 1.5 / np.maximum(m, 1e-6))).astype(F)
        return h0


# --- Fabrication -------------------------------------------------------------------------------------------------

def weigh(piece, P):
    """Poids des os aux points P (pose de pose) : quatre au plus."""
    w = np.zeros((len(P), len(BONES)), F)
    for b, k in (piece.weights(P) if callable(piece.weights) else {piece.weights: 1.0}).items():
        w[:, BONES.index(b)] += np.broadcast_to(np.asarray(k, F), len(P))
    w = np.clip(w, 0, None); low = np.sort(w, axis=1)[:, -4][:, None]; w = np.where(w >= low, w, 0)
    return w / np.maximum(w.sum(1, keepdims=True), 1e-6)


def raster(uv, tri_id, size):
    """Points de la texture couverts par chaque triangle, avec une marge : (ligne, colonne, triangle, coordonnées dans le triangle)."""
    T = np.full((size, size), -1, np.int32); L = np.zeros((size, size, 2), F); q = uv * size - .5
    for grow in (2.2, 0.02):
        for i in range(len(q)):
            a, b, c = q[i]; d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(d) < 1e-9:
                continue
            x0, y0 = np.maximum(np.floor(q[i].min(0) - grow).astype(int), 0); x1, y1 = np.minimum(np.ceil(q[i].max(0) + grow).astype(int), size - 1)
            if x1 < x0 or y1 < y0:
                continue
            X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); l1 = ((X - a[0]) * (c[1] - a[1]) - (Y - a[1]) * (c[0] - a[0])) / d; l2 = ((b[0] - a[0]) * (Y - a[1]) - (b[1] - a[1]) * (X - a[0])) / d; l0 = 1 - l1 - l2
            e = [np.linalg.norm(b - c), np.linalg.norm(c - a), np.linalg.norm(a - b)]; out = np.maximum(np.maximum(-l0 * abs(d) / max(e[0], 1e-6), -l1 * abs(d) / max(e[1], 1e-6)), -l2 * abs(d) / max(e[2], 1e-6)); hit = out <= grow
            if grow > 1:
                hit &= T[y0:y1 + 1, x0:x1 + 1] < 0
            T[y0:y1 + 1, x0:x1 + 1][hit] = i; L[y0:y1 + 1, x0:x1 + 1][hit] = np.stack([l1, l2], -1)[hit]
    ys, xs = np.nonzero(T >= 0)
    return ys, xs, T[ys, xs], L[ys, xs]


def spill(img, done, n=8):
    """Étale les bords des morceaux dans le vide, pour que les réductions de la texture ne bavent pas."""
    img = img.copy(); k = np.ones((3, 3), F); done = done.astype(F)
    for _ in range(n):
        s = cv2.filter2D(img * done[..., None], -1, k, borderType=cv2.BORDER_CONSTANT); c = cv2.filter2D(done, -1, k, borderType=cv2.BORDER_CONSTANT); new = (done == 0) & (c > 0)
        img[new] = s[new] / c[new][:, None]; done[new] = 1
    mean = img[done > 0].mean(0); img[done == 0] = mean
    return img


def tangents(p, n, uv, t):
    e1, e2 = p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]; d1, d2 = uv[t[:, 1]] - uv[t[:, 0]], uv[t[:, 2]] - uv[t[:, 0]]; r = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]; r = np.where(np.abs(r) < 1e-14, 1e-14, r)
    T, B = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) / r[:, None], (e2 * d1[:, :1] - e1 * d2[:, :1]) / r[:, None]; area = np.abs(r)[:, None]; ta, ba = np.zeros_like(p, float), np.zeros_like(p, float)
    for k in range(3):
        for a in range(3):
            ta[:, a] += np.bincount(t[:, k], (T * area)[:, a], len(p)); ba[:, a] += np.bincount(t[:, k], (B * area)[:, a], len(p))
    ta = unit(ta - n * (ta * n).sum(-1, keepdims=True) + 1e-12); w = np.where((np.cross(n, ta) * ba).sum(-1) < 0, -1, 1)
    return np.concatenate([ta, w[:, None]], -1).astype(F)


def quat(m):
    w = np.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    return [float((m[2, 1] - m[1, 2]) / (4 * w)), float((m[0, 2] - m[2, 0]) / (4 * w)), float((m[1, 0] - m[0, 1]) / (4 * w)), float(w)]


def write_glb(path, meshes):
    """meshes : {nom: (p, n, tangente, uv, poids, triangles, couleur ou None)}, tous sur le même squelette."""
    blob, views, accs = bytearray(), [], []

    def put(a, kind, comp, target=None, lim=False):
        while len(blob) % 4:
            blob.append(0)
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes}
        if target:
            view["target"] = target
        views.append(view); blob.extend(a.tobytes()); d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if lim:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        accs.append(d); return len(accs) - 1

    nodes = [{"name": b, "translation": BIND[b][:3, 3].tolist(), "rotation": quat(BIND[b])} for b in BONES]; joints = list(range(len(BONES)))
    inv = put(np.stack([INV[b].T for b in BONES]).astype(F).reshape(-1, 16), "MAT4", 5126); root = len(nodes); nodes.append({"name": "Squelette", "children": joints + list(range(root + 1, root + 1 + len(meshes)))}); out = []
    for i, (name, (p, n, tg, uv, w, t, c)) in enumerate(meshes.items()):
        o = np.argsort(-w, axis=1)[:, :4]; ww = np.take_along_axis(w, o, 1); ww = ww / ww.sum(1, keepdims=True); o = np.where(ww > 0, o, 0)
        a = {"POSITION": put(p.astype(F), "VEC3", 5126, 34962, True), "NORMAL": put(n.astype(F), "VEC3", 5126, 34962), "TANGENT": put(tg.astype(F), "VEC4", 5126, 34962), "TEXCOORD_0": put(uv.astype(F), "VEC2", 5126, 34962),
             "JOINTS_0": put(o.astype(np.uint8), "VEC4", 5121, 34962), "WEIGHTS_0": put(ww.astype(F), "VEC4", 5126, 34962)}
        if c is not None:
            a["COLOR_0"] = put(c.astype(F), "VEC4", 5126, 34962)
        out.append({"name": name, "primitives": [{"attributes": a, "indices": put(t.astype(np.uint32).ravel(), "SCALAR", 5125, 34963)}]}); nodes.append({"name": "maille_" + name, "mesh": i, "skin": 0})
    doc = {"asset": {"version": "2.0", "generator": "tools/pecheur"}, "scene": 0, "scenes": [{"nodes": [root]}], "nodes": nodes, "meshes": out, "skins": [{"inverseBindMatrices": inv, "joints": joints, "skeleton": root}], "accessors": accs, "bufferViews": views}
    while len(blob) % 4:
        blob.append(0)
    doc["buffers"] = [{"byteLength": len(blob)}]; j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
