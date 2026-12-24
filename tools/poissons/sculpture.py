"""Atelier des poissons : corps sculpté en volume, peau peinte au relief près, nageoires à rayons.

Un poisson est d'abord une distance (`Fish.skin`) : profils du corps, plis des ouïes, orbites, gueule creusée, attaches des
nageoires. On en tire un maillage (OpenVDB, livré avec Blender), puis chaque point de la peau est retrouvé par un rayon : la
couleur, le relief et l'éclat sont peints exactement là où la forme les demande.

Repère du jeu : tête vers +X, dos vers +Y. Le corps mesure 1 : t = 0 à l'attache de la queue, t = 1 au museau, x = t - 0,5.
Une seule moitié est peinte ; l'autre flanc la lit en miroir (couleur de sommet, voir shaders/fish.gdshader) :
  rouge : flanc de droite (1) ou de gauche (0) ; vert : part de nageoire (laisse passer la lumière) ;
  bleu : 1 si la normale est lue dans la texture ; alpha : 0 pour la face interne d'une nageoire.
"""
import glob
import json
import os
import re
import struct
import sys

import cv2
import numpy as np

F = np.float32
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DRAFT = 2 if os.environ.get("BROUILLON") else 1       # essais : deux fois moins fin
WIDE, BODY, STRIP = 2048 // DRAFT, 768 // DRAFT, 512 // DRAFT          # texture : le flanc en haut, le reste dessous


# --- Outils ------------------------------------------------------------------------------------------------------

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bell(x, w):
    return np.exp(-(x / w) ** 2)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def mix(a, b, t):
    t = np.clip(np.asarray(t, F), 0, 1)[..., None]
    return a * (1 - t) + np.asarray(b, F) * t


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def curve(points):
    """Courbe lisse sans dépassement (cubique monotone) par des points (x, y) ; rendue en table pour être lue vite."""
    X, Y = np.array(points, float).T
    h, d = np.diff(X), np.diff(Y) / np.diff(X)
    m = np.zeros(len(X)); m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(X) - 1):
        if d[i - 1] * d[i] > 0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
    x = np.linspace(X[0], X[-1], 1500)
    i = np.clip(np.searchsorted(X, x, side="right") - 1, 0, len(h) - 1); f = (x - X[i]) / h[i]
    y = (2 * f**3 - 3 * f**2 + 1) * Y[i] + (f**3 - 2 * f**2 + f) * h[i] * m[i] + (3 * f**2 - 2 * f**3) * Y[i + 1] + (f**3 - f**2) * h[i] * m[i + 1]
    return lambda q: np.interp(q, x, y).astype(F)


_T = {}


def noise(p, freq, seed=0, octaves=1, gain=0.5):
    """Bruit lisse de -1 à 1 aux points p (…, 3) ; `freq` peut être un triplet."""
    if seed not in _T:
        _T[seed] = np.random.default_rng(4100 + seed).uniform(-1, 1, (32, 32, 32)).astype(F)
    t = _T[seed]; out, amp, total = 0.0, 1.0, 0.0
    for o in range(octaves):
        q = np.asarray(p, F) * np.asarray(freq, F) * 2**o + o * 7.31
        i = np.floor(q).astype(np.int32); f = q - i; f = f * f * (3 - 2 * f)
        a, b = i & 31, (i + 1) & 31
        r = 0.0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                    r = r + w * t[(b if dx else a)[..., 0], (b if dy else a)[..., 1], (b if dz else a)[..., 2]]
        out = out + amp * r; total += amp; amp *= gain
    return out * 1.6 / total


def chance(ix, iy, seed=0):
    """Nombre au hasard (0 à 1) par case."""
    h = (np.asarray(ix, np.int64) * 73856093) ^ (np.asarray(iy, np.int64) * 19349663) ^ (seed * 83492791 + 12345)
    h = (h ^ (h >> 13)) * 1274126177 & 0x7FFFFFFF
    return ((h ^ (h >> 16)) % 65536 / 65535.0).astype(F)


def cellules(p, freq, seed=0):
    """Pavage irrégulier : (distance au centre, distance au bord, hasard de la case)."""
    q = np.asarray(p, F) * np.asarray(freq, F); i = np.floor(q).astype(np.int32); a = np.full(q.shape[:-1], 9.0, F); b = a.copy(); who = np.zeros(q.shape[:-1], F)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + np.array([dx, dy, dz]); k = c[..., 0] + 57 * c[..., 2]; o = np.stack([chance(k, c[..., 1], seed + j) for j in (0, 1, 2)], -1); d = np.linalg.norm(c + o - q, axis=-1); near = d < a; b = np.where(near, a, np.minimum(b, d)); who = np.where(near, chance(k, c[..., 1], seed + 5), who); a = np.where(near, d, a)
    return a, b - a, who


def hexa(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], F)


def ramp(t, *cols):
    c = np.stack([hexa(x) if isinstance(x, str) else np.asarray(x, F) for x in cols])
    t = np.clip(t, 0, 1) * (len(cols) - 1); i = np.clip(t.astype(int), 0, len(cols) - 2)
    return c[i] + (c[i + 1] - c[i]) * (t - i)[..., None]


def lattice(rows, cols, flip=False):
    a = np.arange(rows * cols).reshape(rows, cols); q = np.stack([a[:-1, :-1], a[1:, :-1], a[1:, 1:], a[:-1, 1:]], -1).reshape(-1, 4)
    t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    return t[:, ::-1] if flip else t


def facing(p, tri):
    f = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]]); n = np.zeros_like(p, dtype=np.float64)
    for k in range(3):
        for a in range(3):
            n[:, a] += np.bincount(tri[:, k], f[:, a], len(p))
    return unit(n).astype(F)


def polyline(x, y, pts):
    """Distance à une ligne brisée, et avancée (0 à 1) du point le plus proche."""
    pts = np.asarray(pts, F); best = np.full(np.shape(x), 1e9, F); at = np.zeros(np.shape(x), F); n = len(pts) - 1
    for i in range(n):
        a, b = pts[i], pts[i + 1]; ab = b - a
        h = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1]) / (ab @ ab + 1e-12), 0, 1)
        d = np.hypot(x - a[0] - h * ab[0], y - a[1] - h * ab[1]); m = d < best
        best = np.where(m, d, best); at = np.where(m, (i + h) / n, at)
    return best, at


def smooth_path(pts, n=14):
    """Passe une courbe souple par des points du plan ou de l'espace."""
    p = np.asarray(pts, float); q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); out = []
    for i in range(1, len(q) - 2):
        for f in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * q[i] + (q[i + 1] - q[i - 1]) * f + (2 * q[i - 1] - 5 * q[i] + 4 * q[i + 1] - q[i + 2]) * f**2 + (3 * q[i] - q[i - 1] - 3 * q[i + 1] + q[i + 2]) * f**3))
    return np.array(out + [p[-1]], F)


def blur(a, s):
    return cv2.GaussianBlur(a, (0, 0), s, borderType=cv2.BORDER_REPLICATE)


# --- Le poisson --------------------------------------------------------------------------------------------------

def card(id, key):
    """Nombre lu dans la fiche du jeu (resources/fish/)."""
    for path in glob.glob(os.path.join(ROOT, "resources", "fish", "*", "*.tres")):
        text = open(path, encoding="utf-8").read()
        if f'id = &"{id}"' in text:
            return float(re.search(rf"^{key} = ([\d.]+)$", text, re.M)[1])
    raise SystemExit(f"{id} : pas de fiche dans resources/fish")


class Fish:
    """`s` : fiche de l'espèce (voir especes.py)."""

    def __init__(self, s):
        if "length" not in s:
            s["length"] = card(s["id"], "length")
        self.s = s; self.k = s.get("fine", 1.0); self.seed = sum(map(ord, s["id"])) % 97; self.rng = np.random.default_rng(self.seed)
        self.top, self.bot, self.wid = curve(s["top"]), curve(s["bot"]), curve(s["wid"])
        self.pow = curve(s.get("pow", [(-.1, 2.1), (.5, 2.2), (1, 2.3)]))
        self.eye = s.get("eye"); self.gill = s.get("gill"); self.mouth = s.get("mouth")
        self.fold = smooth_path(self.gill["cheek"], 4) if self.gill else None
        # Axe de la peinture : au milieu du corps, puis à hauteur de la gueule, où il ressort.
        cx = s.get("cap", .94); my = self.mouth["tip"][1] if self.mouth else 0.0
        self.tc, self.tail = cx, s.get("tail_end", -.045)
        mid = lambda t: (self.top(t) + self.bot(t)) / 2
        ts = np.linspace(self.tail, 1, 400); w = step(cx - .30, cx, ts)
        self.axis = curve(list(zip(ts[::20], (mid(ts) * (1 - w) + my * w)[::20])))
        self.capl = (s.get("reach", 1.0) - cx) * 1.15
        self.span = (cx + np.pi / 2 * self.capl) - self.tail
        self.shape = Mesh()
        self.slots, self.paints = [], []

    # --- Forme ---

    def side(self, t, y):
        """Demi-épaisseur du corps nu à cette hauteur (0 hors du corps)."""
        c = (self.top(t) + self.bot(t)) / 2; h = (self.top(t) - self.bot(t)) / 2; n = self.pow(t)
        return self.wid(t) * np.clip(1 - np.abs((y - c) / h) ** n, 0, 1) ** (1 / n)

    def skin(self, p, whole=False):
        """Distance signée à la peau (négative dedans), pour des points p (…, 3). `whole` : sans creuser la gueule."""
        s = self.s; t, y, z = p[..., 0] + F(.5), p[..., 1], np.abs(p[..., 2])
        top, bot, w, n = self.top(t), self.bot(t), np.maximum(self.wid(t), 1e-3), self.pow(t)
        h = np.maximum((top - bot) / 2, 1e-3); a = np.maximum(np.abs(y - (top + bot) / 2) / h, 1e-4); b = np.maximum(z / w, 1e-4)
        q = (a**n + b**n) ** (1 / n)
        g = q ** (1 - n) * np.sqrt((a ** (n - 1) / h) ** 2 + (b ** (n - 1) / w) ** 2)
        d = (q - 1) / g
        d = np.where(q < .5, -np.minimum(h, w) * (1 - q), d)
        flank = step(.12, .55, z / w)                       # les reliefs de la tête s'effacent sur la ligne du dos
        if self.gill:
            d = d - self._gill(t, y)[0] * flank
        if self.eye:
            ex, ey, r = self.eye[:3]; ez = self.eye_z(); rho = np.hypot(t - ex, y - ey)
            d = d - r * s.get("orbit", .20) * bell(rho - r * 1.12, r * .22) * flank
            if s.get("brow"):
                q, at = polyline(t, y, [(ex - r * 1.7, ey + r * .9), (ex, ey + r * 1.32), (ex + r * 1.7, ey + r * .8)]); d = d - r * s["brow"] * bell(q, r * .42) * np.clip(4.6 * at * (1 - at), 0, 1)
            d = smax(d, r * 1.03 - np.sqrt(rho**2 + (z - ez) ** 2), .0025)
        for nx, ny, r in s.get("nostrils", ()):
            rho = np.hypot(t - nx, (y - ny) * 1.3); d = d - r * .5 * bell(rho - r * 1.2, r * .5) * flank + r * 1.5 * bell(rho, r * .75) * flank
        for f in self._ridges():
            d = smin(d, f(t, y, z), .010 * self.k)
        if "sculpt" in s:
            d = s["sculpt"](self, t, y, z, d)
        if self.mouth and not whole:
            d = self._bite(t, y, z, d)
        if not self.mouth and "hollow" not in s:             # museau sans gueule : arrondi
            d = smax(d, t - .995 + 7.0 * np.minimum(np.abs(y - self.axis(np.float32(1.0))), .055) ** 2, .020)
        if "hollow" in s and not whole:
            d = smax(d, -s["hollow"](self, t, y, z), .004)
        return d.astype(F)

    def cavity(self, p):
        """Vrai sur les parois de la gueule."""
        t, y, z = p[..., 0] + F(.5), p[..., 1], np.abs(p[..., 2])
        near = np.full(t.shape, 1.0, F)
        if "hollow" in self.s:
            near = self.s["hollow"](self, t, y, z)
        if self.mouth:
            c = self.mouth["corner"][0]; up, lo = self.gape(t); near = np.minimum(near, np.where(t > c - .002, np.maximum(y - up, lo - y), np.where(t > c - .12, -1, 1)) - .002)
        return (near < .007 * self.k) & (self.skin(p, True) < -self.s.get("lip_in", .0045 * self.k)) & (t > self.s.get("cavity_from", 0))

    def eye_z(self):
        ex, ey, r = self.eye[:3]
        return float(self.side(np.array(ex), np.array(ey))) - r * self.s.get("eye_in", .62)

    def _gill(self, t, y):
        """Plaques de la joue : (relief, distance au bord de l'ouïe, distance au pli de la joue)."""
        g, k = self.gill, self.k; x0, y1, y0 = g["at"], g["high"], g["low"]; v = np.clip((y - y0) / (y1 - y0), -.4, 1.4)
        edge = x0 + g.get("lean", .055) * (1 - v) ** 2 - g.get("bulge", .035) * np.sin(np.pi * np.clip(v * .92 + .08, 0, 1)) + np.maximum(v - 1, 0) * .25
        sd = (t - edge) / k; keep = step(1.22, .98, v) * step(-.30, .02, v)
        h = g.get("lift", .0075 * k) / k * step(-.0015, .0035, sd) * np.exp(-np.maximum(sd, 0) / .085) - .0045 * bell(sd + .0055, .0050) + .0022 * bell(sd + .015, .006)
        fold, at = polyline(t, y, self.fold); fold = fold / k
        soft = np.maximum(np.sin(np.pi * np.clip(at, 0, 1)), 0) ** .5 * g.get("ridge", 1)
        h = h * keep + (.0024 * bell(fold, .0075) - .0016 * bell(fold - .012, .008)) * soft
        return h * k, sd, fold

    def _ridges(self):
        """Attaches charnues des nageoires : elles sortent du corps au lieu d'y être collées."""
        out = []
        for f in self.s["fins"]:
            if f["kind"] in ("dorsal", "anal"):
                up = 1 if f["kind"] == "dorsal" else -1; a, b = f["to"], f["from"]; high, th = f.get("root", .016 * self.k), f.get("thick", .0075 * self.k)

                def ridge(t, y, z, up=up, a=a, b=b, high=high, th=th):
                    line = self.top(t) if up > 0 else -self.bot(t); v = (y * up - line) / high
                    tall = step(b + .004, b - .035, t) * step(a - .004, a + .03, t)     # l'attache naît et meurt en douceur
                    return np.maximum(np.maximum(z - th * (1 - v * .85), (v - tall) * high), np.maximum(np.maximum(a - t, t - b), (-1.6 - v) * high)) * .9
                out.append(ridge)
            elif f["kind"] in ("pect", "pelv"):
                x, y0 = f["at"]; r = f.get("knob", (.022, .013, .011)); z0 = float(self.side(np.array(x), np.array(y0)))
                out.append(lambda t, y, z, x=x, y0=y0, r=r, z0=z0: (np.sqrt(((t - x) / r[0]) ** 2 + ((y - y0) / r[1]) ** 2 + ((z - z0) / r[2]) ** 2) - 1) * min(r))
        return out

    def gape(self, t):
        """Bords de la gueule : (hauteur de la lèvre du haut, de celle du bas)."""
        m = self.mouth; (cx, cy), (ux, uy) = m["corner"], m["tip"]; lx, ly = m["low"]; f = np.clip((t - cx) / (ux - cx), 0, 1.3); g = np.clip((t - cx) / (lx - cx), 0, 1.3)
        up = cy + (uy - cy) * f + m.get("arch", 0) * np.sin(np.pi * np.clip(f, 0, 1)); lo = cy + (ly - cy) * g - m.get("sag", 0) * np.sin(np.pi * np.clip(g, 0, 1))
        return up + .0008, lo - .0008

    def _bite(self, t, y, z, d):
        m = self.mouth; cx, cy = m["corner"]; up, lo = self.gape(t); mid = (up + lo) / 2
        ux, uy = m["tip"]; lx, ly = m["low"]; r = m.get("round", 5.0)
        end = np.where(y > mid, ux + m.get("lip", .006) - r * np.minimum(np.abs(y - uy), m.get("front", .055)) ** 2, lx + m.get("lip", .006) - r * np.minimum(np.abs(y - ly), .055) ** 2)
        d = smax(d, t - end, m.get("blunt", .016 * self.k))
        gap = np.maximum(np.maximum(y - up, lo - y), cx - t)
        lip = m.get("lip", .006); front = step(cx - .012, cx + .010, t)
        d = d - lip * bell(np.maximum(gap, 0) - lip * .35, lip * .85) * front
        if "jaw" in m:                                       # os de la mâchoire, posé sur la joue
            q, at = polyline(t, y, m["jaw"]); w = m.get("jaw_w", .008) * (.6 + .6 * at)
            d = d - .0042 * step(w * 1.15, w * .75, q) * step(.0, .25, z / np.maximum(self.wid(t), 1e-3))
        d = smax(d, -gap, .0035 * self.k)
        k = m.get("throat", (.05, .012, .5)); dd = np.sqrt(((t - cx) / k[0]) ** 2 + ((y - cy) / k[1]) ** 2 + (z / (k[2] * np.maximum(self.wid(t), .004))) ** 2) - 1
        return smax(d, -dd * k[1], .004)

    # --- Peinture : va-et-vient entre la texture et la peau ---

    def _frame(self, t):
        q = np.minimum(t, self.tc)
        return self.axis(q), np.maximum((self.top(q) - self.bot(q)) / 2, .012), np.maximum(self.wid(q), .010)

    def to_uv(self, p):
        """Point de la peau -> (colonne, ligne) de 0 à 1 sur le flanc, et sa distance à l'axe."""
        t = p[..., 0] + .5; c, h, w = self._frame(t); Y, Z = (p[..., 1] - c) / h, np.abs(p[..., 2]) / w
        a = np.arctan2(Z, Y); R = np.hypot(Y, Z); X = np.maximum(t - self.tc, 0) / self.capl; phi = np.arctan2(X, np.maximum(R, 1e-6))
        return (np.minimum(t, self.tc) + phi * self.capl - self.tail) / self.span, a / np.pi, np.hypot(R, X)

    def ray(self, u, v, r):
        tt = u * self.span + self.tail; phi = np.clip((tt - self.tc) / self.capl, 0, np.pi / 2); t0 = np.minimum(tt, self.tc); c, h, w = self._frame(t0); a = v * np.pi
        return np.stack([t0 + self.capl * r * np.sin(phi) - .5, c + h * r * np.cos(phi) * np.cos(a), w * r * np.cos(phi) * np.sin(a)], -1).astype(F)

    def cast(self, W, H):
        """Peau vue de dehors, pour chaque point de la texture : positions, et ce qui tombe dans la gueule."""
        u, v = np.meshgrid((np.arange(W) + .5) / W, (np.arange(H) + .5) / H); u, v = u.ravel().astype(F), v.ravel().astype(F)
        r = np.full(u.shape, 2.6, F); live = np.arange(len(u)); one = np.linalg.norm(self.ray(u, v, r) - self.ray(u, v, r * 0), axis=1) / 2.6
        for k in range(46):
            d = self.skin(self.ray(u[live], v[live], r[live])); r[live] = r[live] - np.clip(d * .72, .0004, .2) / one[live] * (d > 0)
            live = live[(d > .00025) & (r[live] > .02)]
            if len(live) == 0:
                break
        self.hit = np.maximum(r, 0).reshape(H, W)
        return self.ray(u, v, r).reshape(H, W, 3), self.hit < .06

    def paint_body(self):
        W, H = WIDE, BODY; P, hole = self.cast(W // 2, H // 2); cave = self.cavity(P).astype(F)
        e = .0011 * self.k; k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F); flat = P.reshape(-1, 3)
        N = unit(sum(self.skin(flat + q * e)[:, None] * q for q in k)); ao = 1.0
        for dist, part in ((.008, .30), (.025, .32), (.06, .30)):
            dist = dist * max(self.k, .5); ao = ao - part * np.clip(1 - self.skin(flat + N * dist) / dist, 0, 1)
        big = lambda a: cv2.resize(a, (W, H), interpolation=cv2.INTER_LINEAR)
        P, N, ao = big(P), unit(big(N.reshape(P.shape))), big(ao.reshape(P.shape[:2]).astype(F)); hole, cave = big(hole.astype(F)), blur(big(cave), 1.2)
        c = Skin(); c.P, c.N, c.ao, c.hole = P, N, ao, hole; c.t, c.y, c.z = P[..., 0] + .5, P[..., 1], P[..., 2]
        c.u, c.v = np.meshgrid((np.arange(W) + .5) / W, (np.arange(H) + .5) / H); c.u, c.v = c.u.astype(F), c.v.astype(F)
        q = np.minimum(c.t, .999); top, bot = self.top(q), self.bot(q); c.s = np.clip((top - c.y) / (top - bot), 0, 1)      # 0 au dos, 1 au ventre
        A = self.ray(c.u[:, ::8].ravel(), c.v[:, ::8].ravel(), np.ones(c.u[:, ::8].size, F)).reshape(H, -1, 3)     # tour du corps, mesuré sur la forme simple : ni l'œil ni la gueule ne le tordent
        c.arc = cv2.resize(np.concatenate([np.zeros((1, A.shape[1]), F), np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=-1), 0)]).astype(F), (W, H), interpolation=cv2.INTER_LINEAR); c.half = c.arc[-1:]
        c.gill, c.cheek = (self._gill(c.t, c.y)[1:] if self.gill else (np.full(c.t.shape, -1, F), np.full(c.t.shape, 1, F)))
        c.k = self.k; c.head = step(-.001, .003, c.gill); c.h = np.zeros((H, W), F); c.rough = np.full((H, W), .42, F); c.sheen = np.zeros((H, W), F); c.glow = np.zeros((H, W), F)
        c.eye = np.hypot(c.t - self.eye[0], c.y - self.eye[1]) / self.eye[2] if self.eye else np.full((H, W), 9, F)
        c.lips = np.zeros((H, W), F)
        if self.mouth:
            up, lo = self.gape(c.t); c.lips = bell(np.maximum(np.maximum(c.y - up, lo - c.y), self.mouth["corner"][0] - c.t), self.mouth.get("lip", .006) * 1.25)
        self.s["paint"](self, c)
        # Fond de la gueule et creux de l'orbite : mats et sombres.
        c.col = mix(c.col, ramp(np.clip(.5 + .5 * noise(P, 40, 77, 3), 0, 1), "120406", "3A1214", "5E2A28"), cave); pit = step(1.10, 1.02, c.eye); c.col = mix(c.col, hexa("0C0807"), pit * .92); dull = 1 - np.maximum(cave, pit); c.sheen = c.sheen * dull; c.glow = c.glow * dull; c.rough = c.rough * dull + .62 * (1 - dull)
        c.normal = relief(P, N, c.h)
        return c

    # --- Nageoires ---

    def fin_point(self, f, s, v):
        """Point de la nageoire : s le long de la base (avant -> arrière, ou haut -> bas), v le long du rayon."""
        kind = f["kind"]; size = f["size"] * f["_len"](s); bend = np.radians(f.get("bend", 18)); a0, a1 = np.radians(f["angle"]); ang = a0 + (a1 - a0) * s
        ruffle = f.get("ruffle", .010) * v**1.6 * np.sin(np.pi * 2 * (s * f.get("waves", 1.6) + v * .25) + f.get("phase", 0)) + f.get("lean", 0) * v**2 * size
        if kind in ("dorsal", "anal"):
            up = 1 if kind == "dorsal" else -1; t = f["from"] + (f["to"] - f["from"]) * s; line = (self.top(t) if up > 0 else -self.bot(t)) - .004
            q = ang + bend * v / 2
            return np.stack([t - .5 - np.sin(q) * v * size, up * (line + np.cos(q) * v * size), ruffle], -1).astype(F)
        if kind == "tail":
            hp = f.get("base", .045); mid = (self.top(np.array(self.tail)) + self.bot(np.array(self.tail))) / 2; q = ang * (1 - f.get("close", .30) * v)
            x0 = self.tail + f.get("inset", .030) - f.get("arc", .012) * (1 - (2 * s - 1) ** 2)
            return np.stack([x0 - .5 - np.cos(q) * v * size, mid + hp * (1 - 2 * s) + np.sin(q) * v * size, ruffle], -1).astype(F)
        # Nageoires paires : la base est un trait sur le flanc, les rayons s'ouvrent en éventail.
        x, y = f["at"]; z = float(self.side(np.array(x), np.array(y))) + f.get("off", .004); wide = f.get("base", .020); tip = np.radians(f.get("base_tilt", 60)); out = np.radians(f.get("out", 35))
        cup = f.get("cup", .22) * size * (v * (1.25 - v)) ; q = ang + bend * v / 2
        lx = -np.cos(q) * v * size - np.cos(tip) * wide * (s - .5); ly = np.sin(q) * v * size - np.sin(tip) * wide * (s - .5)
        return np.stack([x - .5 + lx * np.cos(out) , y + ly, z + np.sin(out) * v * size * .95 - cup * np.sin(np.pi * s) + ruffle], -1).astype(F)

    def paint_fin(self, f, w, h):
        """Texture d'une nageoire (w le long de la base, h le long des rayons) : rayons qui se divisent, membrane, bord usé."""
        s, v = np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h); s, v = s.astype(F), v.astype(F); n = f["rays"]; seed = self.seed + f["_i"] * 5
        P = self.fin_point(f, s, v); x = s * n + .10 * noise(np.stack([s * 3, v * 2, s * 0 + seed], -1), 1.0, seed) * v; i = np.floor(x); q = x - i - .5
        spiny = f.get("spiny", 0); hard = (i < spiny * n).astype(F) if spiny else np.zeros_like(s)
        spread = .27 * step(.22, .95, v) * (1 - hard); sub = .115 * step(.52, 1.0, v) * (1 - hard); thick = f.get("ray", .105) * (1 - .52 * v)
        k = np.abs(np.abs(np.abs(q) - spread) - sub); ray = bell(k, thick) * (1 - .35 * v * (1 - hard)); ray = np.maximum(ray, hard * bell(q, thick * 1.25))
        length = f["_len"](s) * f["size"]; joint = .5 + .5 * np.cos(np.pi * 2 * v * length / .0085); wear = f.get("wear", .5)
        # Bord : festons entre les rayons, et quelques déchirures qui descendent le long d'un rayon.
        edge = 1 - f.get("scallop", .06) * ((np.abs(q) * 2) ** 2.4 if not spiny else 1 - np.abs(q) * 2) - .05 * wear * (.5 + .5 * noise(np.stack([s * n * 1.7, s * 0, s * 0], -1), 1, seed + 1, 2))
        for j in range(int(round(wear * f.get("tears", 5)))):
            at = (np.floor(self.rng.uniform(.08, .95) * n) + self.rng.choice((.02, .98))) / n; deep = self.rng.uniform(.18, .52) * wear ** .5
            edge = np.minimum(edge, 1 - deep + np.abs(s - at - .015 * (1 - v)) * n / self.rng.uniform(.22, .60) * deep)
        cover = step(.012, -.012, v - edge); web = noise(np.stack([s * 9, v * 5, s * 0 + seed], -1), 1, seed + 2, 3)
        c = Skin(); c.P, c.t, c.y, c.z, c.s, c.v, c.ray, c.hard, c.web, c.fin, c.edge = P, P[..., 0] + .5, P[..., 1], P[..., 2], s, v, ray, hard, web, f, np.clip((edge - v) / .12, 0, 1)
        c.x = x; c.cover = cover; c.h = .0021 * ray * (1 - .5 * v) + .0005 * ray * joint * (1 - hard) + .0004 * web; c.rough = .50 - .10 * ray; c.sheen = .10 * ray; c.glow = np.zeros_like(s); c.ao = .62 + .38 * step(0, .16, v)
        self.s["paint_fin"](self, c)
        dP = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); N = unit(dP); f["_flip"] = 1.0
        if N[h // 2, w // 2, 2] < 0:
            N = -N; f["_flip"] = -1.0
        c.normal = relief(P, N, c.h)
        return c

    def mesh_fin(self, f, rect):
        n = f["rays"]; cols, rows = min(n * 2 + 1, f.get("cols", 23)), f.get("rows", 7); s, v = np.meshgrid(np.linspace(0, 1, cols), np.linspace(0, 1, rows) ** .9); s, v = s.astype(F), v.astype(F)
        P = self.fin_point(f, s, v); tri = lattice(rows, cols); n0 = facing(P.reshape(-1, 3), tri).reshape(P.shape)
        if n0[rows // 2, cols // 2, 2] < 0:
            n0 = -n0; tri = tri[:, ::-1]
        x0, y0, w, h = rect; uv = np.stack([(x0 + 1 + s * (w - 2)) / WIDE, (y0 + 1 + v * (h - 2)) / (BODY + STRIP)], -1).reshape(-1, 2)
        half = f.get("thick", .0075 * self.k) * .55 * (1 - v) ** 1.5 + .0005 * self.k; g = step(.02, .30, v).ravel()
        for sign in ((1, -1) if f["kind"] in ("pect", "pelv") else (1,)):
            for face in (1, -1):
                q = (P + n0 * (half * face)[..., None]).reshape(-1, 3); nn = (n0 * face).reshape(-1, 3); t = tri if face > 0 else tri[:, ::-1]
                side, inner = sign, face < 0
                if f["kind"] not in ("pect", "pelv"):         # nageoire du milieu : l'autre face est le miroir de la première
                    side, inner = face, False
                if sign < 0:
                    q, nn, t = q * (1, 1, -1), nn * (1, 1, -1), t[:, ::-1]
                col = np.stack([np.full(len(q), side > 0), g, np.ones(len(q)), np.full(len(q), not inner)], -1).astype(F)
                self.shape.add(q, nn, uv, col, t)

    # --- Assemblage ---

    def mesh_body(self, cell, adapt):
        import openvdb
        lo = np.array([self.tail - .5 - .012, float(self.bot(np.linspace(0, 1, 300)).min()) - .05, -float(self.wid(np.linspace(0, 1, 300)).max()) - self.s.get("room", .04)], F)
        hi = np.array([self.s.get("reach", 1.0) - .5 + .03, float(self.top(np.linspace(0, 1, 300)).max()) + .05, -lo[2]], F)
        lo[1] -= self.s.get("room_y", 0); hi[1] += self.s.get("room_y", 0)
        ax = [np.arange(lo[i], hi[i] + cell, cell, F) for i in range(3)]; half = ax[2][ax[2] <= cell * .5]        # une moitié suffit
        ax[2] = np.concatenate([half, -half[::-1][1:]]) if abs(half[-1]) < 1e-5 else np.concatenate([half, -half[::-1]])
        d = np.concatenate([self.skin(np.stack(np.meshgrid(ax[0][i:i + 40], ax[1], half, indexing="ij"), -1)) for i in range(0, len(ax[0]), 40)])
        d = np.concatenate([d, d[:, :, ::-1][:, :, 1:] if abs(half[-1]) < 1e-5 else d[:, :, ::-1]], 2)
        g = openvdb.FloatGrid(cell * 3); g.copyFromArray(np.clip(d, -cell * 3, cell * 3).astype(F)); P, tri, quad = g.convertToPolygons(isovalue=0.0, adaptivity=adapt)
        P = np.stack([np.interp(P[:, i], np.arange(len(ax[i])), ax[i]) for i in range(3)], -1).astype(F)
        tri = np.concatenate([tri.reshape(-1, 3), quad[:, [0, 1, 2]], quad[:, [0, 2, 3]]]).astype(np.int64)
        for _ in range(2):                                    # ramène les points exactement sur la peau
            e = .0012 * self.k; k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F); G = sum(self.skin(P + q * e)[:, None] * q for q in k) / (4 * e)
            P = P - G * np.clip(self.skin(P), -.003, .003)[:, None] / np.maximum((G * G).sum(1, keepdims=True), .3)
        N = unit(G); f = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
        if (f * N[tri].mean(1)).sum() < 0:
            tri = tri[:, ::-1]
        return P, N, tri

    def place_body(self):
        P, N, tri = self.mesh_body(self.s.get("cell", .0050 * max(self.k, .45)), self.s.get("adapt", .22)); u, v, _ = self.to_uv(P); deep = self.cavity(P)[tri].all(1)
        uv = np.stack([np.clip(u, .5 / WIDE, 1 - .5 / WIDE), np.clip(v, .5 / BODY, 1 - .5 / BODY) * BODY / (BODY + STRIP)], -1)
        out = tri[~deep]; self.shape.add(P, N, uv, np.stack([P[:, 2] >= 0, P[:, 2] * 0, P[:, 2] * 0 + 1, P[:, 2] * 0 + 1], -1).astype(F), out)
        if deep.any():
            x0, y0, w, h = self.rect("gueule"); cx = self.s.get("cavity_from", self.mouth["corner"][0] if self.mouth else .8)
            a = np.clip((P[:, 0] + .5 - cx + .05) / (1.05 - cx + .05), .02, .98); b = np.clip(.5 + P[:, 2] / self.s.get("cavity_wide", .16), .02, .98)
            self.shape.add(P, N, np.stack([(x0 + a * w) / WIDE, (y0 + b * h) / (BODY + STRIP)], -1), np.tile(F([1, 0, 0, 1]), (len(P), 1)), tri[deep])

    def rect(self, name):
        return next(r for k, r in self.slots if k == name)

    def swatch(self, name, a, b):
        """Coordonnées de texture dans une petite case de matière (a, b de 0 à 1)."""
        x, y, w, h = self.rect(name)
        return np.stack([(x + 2 + np.clip(a, 0, 1) * (w - 4)) / WIDE, (y + 2 + np.clip(b, 0, 1) * (h - 4)) / (BODY + STRIP)], -1).astype(F)

    def put_eye(self):
        ex, ey, r = self.eye[:3]; ez = self.eye_z(); rows, cols = 7, 21; a, b = np.meshgrid(np.linspace(0, np.pi * 2, cols), np.linspace(0, 1, rows) * np.radians(84)); rr = np.sin(b)
        aim = np.radians(self.s.get("eye_aim", 8)); n = np.stack([rr * np.cos(a), rr * np.sin(a), np.cos(b)], -1); m = np.array([[np.cos(aim), 0, np.sin(aim)], [0, 1, 0], [-np.sin(aim), 0, np.cos(aim)]])
        uv = self.swatch("oeil", .5 + .5 * rr / np.sin(np.radians(84)) * np.cos(a), .5 - .5 * rr / np.sin(np.radians(84)) * np.sin(a)).reshape(-1, 2); tri = lattice(rows, cols); n = (n @ m.T).reshape(-1, 3)
        bulge = 1 + .07 * np.clip(1 - rr / .75, 0, 1).reshape(-1, 1) ** .5
        for side in (1, -1):
            q = (n * r * bulge + (ex - .5, ey, ez)) * (1, 1, side); t = tri if side > 0 else tri[:, ::-1]
            self.shape.add(q, n * (1, 1, side), uv, np.tile(F([side > 0, 0, 0, 1]), (len(q), 1)), t)

    def tube(self, path, radius, name, sides=7, both=False, stretch=1.0, tilt=0.0):
        """Tige ronde (barbillon, hameçon, fil) le long de points de l'espace (t, y, z)."""
        p = np.asarray(path, float) - (.5, 0, 0); n = len(p); rad = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(np.atleast_1d(radius))), np.atleast_1d(radius)) if np.size(radius) > 1 else np.full(n, float(radius))
        d = unit(np.gradient(p, axis=0)); u = np.cross(d[0], (0, 1, 0) if abs(d[0][1]) < .9 else (1, 0, 0)); u = u / np.linalg.norm(u); ring = []
        for i in range(n):
            u = u - d[i] * (u @ d[i]); u = u / np.linalg.norm(u); w = np.cross(d[i], u); a = np.linspace(0, np.pi * 2, sides + 1)
            ring.append(np.cos(a)[:, None] * u + np.sin(a)[:, None] * w)
        ring = np.array(ring); q = (p[:, None] + ring * rad[:, None, None]).reshape(-1, 3); tri = lattice(n, sides + 1)
        aa, bb = np.meshgrid(np.linspace(0, 1, sides + 1), np.linspace(0, stretch, n)); uv = self.swatch(name, bb.ravel(), aa.ravel()); nn = ring.reshape(-1, 3)
        if (np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]]) * nn[tri[:, 0]]).sum() < 0:
            tri = tri[:, ::-1]
        for side in ((1, -1) if both else (1,)):
            self.shape.add(q * (1, 1, side), nn * (1, 1, side), uv, np.tile(F([1, 0, 0, 1]), (len(q), 1)), tri if side > 0 else tri[:, ::-1])

    def lump(self, at, radius, name, both=True, squash=(1, 1, 1), rows=7, cols=11, rough=0.0):
        """Petite boule (perle, œuf, caillou), éventuellement aplatie ou cabossée."""
        a, b = np.meshgrid(np.linspace(0, np.pi * 2, cols), np.linspace(0, np.pi, rows)); n = np.stack([np.sin(b) * np.cos(a), np.cos(b), np.sin(b) * np.sin(a)], -1).reshape(-1, 3); k = 1 + rough * noise(n + np.asarray(at) * 40, 1.7, 5)[:, None]
        q = n * k * radius * np.asarray(squash) + np.asarray(at) - (.5, 0, 0); tri = lattice(rows, cols); nn = unit(n / np.asarray(squash)); uv = self.swatch(name, a.ravel() / (np.pi * 2), b.ravel() / np.pi)
        if (np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]]) * nn[tri[:, 0]]).sum() < 0:
            tri = tri[:, ::-1]
        for side in ((1, -1) if both else (1,)):
            self.shape.add(q * (1, 1, side), nn * (1, 1, side), uv, np.tile(F([1, 0, 0, 1]), (len(q), 1)), tri if side > 0 else tri[:, ::-1])

    def tooth(self, at, aim, long, wide, both=True, name="dent", hook=.25):
        d = unit(np.asarray(aim, float)); base = np.asarray(at, float); path = [base + d * long * f - np.array((1, 0, 0)) * hook * long * f**2 for f in np.linspace(0, 1, 5)]
        self.tube(path, np.array([1, .86, .62, .34, .03]) * wide, name, 6, both)

    def weed(self, at, count, long, name="algue", spread=.02, down=True):
        """Touffe d'algues accrochée à la peau, tirée vers l'arrière."""
        for _ in range(count):
            r = self.rng.uniform; b = np.asarray(at, float) + (r(-spread, spread), r(-.004, .004), r(-.004, .004)); l = long * r(.5, 1.1); a = r(-.5, .5)
            self.tube([b + (-l * f, (-.45 * f * f if down else .25 * f) * l + np.sin(f * 5 + a) * l * .08, np.sin(f * 4 + a * 6) * l * .10) for f in np.linspace(0, 1, 7)], np.array([1, 1.1, .9, .6, .15]) * r(.0011, .0020), name, 4)

    def hook(self, at, size=.045, line=.10, side=1):
        """Vieil hameçon rouillé resté dans la lèvre, avec un bout de fil."""
        x, y, z = at; a = np.linspace(-.25, np.pi * 1.12, 15); r = size * .30
        bend = [(x + r - r * np.cos(q), y - r * np.sin(q) * 1.05, z) for q in a]; shank = [(bend[-1][0] - size * .10 * f, bend[-1][1] + size * f, z + size * .12 * f) for f in np.linspace(.1, 1, 6)]
        self.tube(bend + shank, np.array([.05, .8, 1, 1, 1, 1, 1, 1.0]) * size * .042, "rouille", 6)
        e = np.array(shank[-1]); self.lump(e, size * .085, "rouille", False, (1, 1, .4), 5, 8)
        self.tube([e + (-line * .5 * f + .012 * np.sin(f * 9), -line * f * f * .9 + .01 * np.sin(f * 6), .012 * np.sin(f * 7)) for f in np.linspace(0, 1, 16)], .00075, "fil", 4)

    def spot(self, t, a, side=1):
        """Point de la peau à l'angle `a` (radians, 0 au dos, pi au ventre) : (position (t, y, z), normale)."""
        u = np.array([(t - self.tail) / self.span], F); v = np.array([a / np.pi], F); r = np.array([2.6], F); one = float(np.linalg.norm(self.ray(u, v, r) - self.ray(u, v, r * 0))) / 2.6
        for _ in range(60):
            r = r - np.maximum(self.skin(self.ray(u, v, r), True) * .8, 0) / one
        p = self.ray(u, v, r)[0]; e = .002 * self.k; k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F); n = unit((self.skin(p + k * e, True)[:, None] * k).sum(0))
        return p * (1, 1, side) + (.5, 0, 0), n * (1, 1, side)

    def add(self, q, n, uv, tri, both=False):
        """Ajoute des triangles donnés en (t, y, z), tournés vers leurs normales."""
        q = np.asarray(q, F).reshape(-1, 3) - F([.5, 0, 0]); n = np.asarray(n, F).reshape(-1, 3); f = np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]]); tri = np.where(((f * n[tri].mean(1)).sum(1) < 0)[:, None], tri[:, ::-1], tri)
        for side in ((1, -1) if both else (1,)):
            self.shape.add(q * F([1, 1, side]), n * F([1, 1, side]), uv, np.tile(F([1, 0, 0, 1]), (len(q), 1)), tri if side > 0 else tri[:, ::-1])

    def leaf(self, path, width, name, up=(0, 0, 1), both=False, curl=0.0, clear=True, span=(0, 1), across=3):
        """Feuille, page ou lambeau : une bande souple à deux faces. `width` : demi-largeurs le long du chemin ; `up` : son dessus."""
        p = np.asarray(path, float); n = len(p); w = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(width)), width); d = unit(np.gradient(p, axis=0)); up = np.asarray(up, float); u = unit(up - d * (d @ up)[:, None]); s = np.cross(d, u); j = np.linspace(-1, 1, across)
        q = p[:, None] + s[:, None] * (w[:, None] * j)[..., None] + u[:, None] * (curl * w[:, None] * j**2)[..., None]; tri = lattice(n, across); nn = facing(q.reshape(-1, 3).astype(F), tri); a, b = np.meshgrid(np.linspace(0, 1, across), np.linspace(*span, n)); uv = self.swatch(name, b.ravel(), a.ravel())
        for face in (1, -1):
            self.add(q.reshape(-1, 3) + nn * .0004 * face, nn * face, uv, tri, both)

    def crystal(self, at, aim, long, r, name, sides=6, both=False, tip=.30):
        """Prisme à facettes, taillé en pointe."""
        d = unit(np.asarray(aim, float)); at = np.asarray(at, float); u = unit(np.cross(d, (0, 0, 1) if abs(d[2]) < .9 else (0, 1, 0))); v = np.cross(d, u); a = np.arange(sides) * 2 * np.pi / sides + self.rng.uniform(0, 1); ring = np.cos(a)[:, None] * u + np.sin(a)[:, None] * v; P, N, UV, T = [], [], [], []
        for i in range(sides):
            j = (i + 1) % sides; b0, b1, m0, m1, top = at + ring[i] * r * .8, at + ring[j] * r * .8, at + ring[i] * r + d * long * (1 - tip), at + ring[j] * r + d * long * (1 - tip), at + d * long; k = len(P); shade = self.rng.uniform(0, .8)
            for quad, tris in (((b0, b1, m1, m0), ((0, 1, 2), (0, 2, 3))), ((m0, m1, top), ((0, 1, 2),))):
                n = unit(np.cross(quad[1] - quad[0], quad[2] - quad[0])); n = n * np.sign(n @ (ring[i] + ring[j])); k = len(P); P += list(quad); N += [n] * len(quad); T += [[k + x for x in t] for t in tris]; UV += [((0 if len(quad) == 4 and q < 2 else .7 if len(quad) == 4 or q < 2 else 1), shade + .1 * (q % 2)) for q in range(len(quad))]
        UV = np.array(UV, F); self.add(P, N, self.swatch(name, UV[:, 0], UV[:, 1]), np.array(T), both)

    def disc(self, at, normal, r, thick, name, sides=16, both=False, tilt=0.0):
        """Pièce, plateau : un disque avec sa tranche ; la face est lue en entier dans la case de matière."""
        n = unit(np.asarray(normal, float)); at = np.asarray(at, float); u = unit(np.cross((0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0), n)); v = np.cross(n, u); a = np.linspace(0, np.pi * 2, sides + 1) + tilt; ring = np.cos(a)[:, None] * u + np.sin(a)[:, None] * v; x, y = np.cos(a - tilt) * .47 + .5, np.sin(a - tilt) * .47 + .5
        for z, face in ((thick, 1), (-thick, -1)):
            q = np.vstack([[at + n * z], at + ring * r * .94 + n * z]); self.add(q, np.tile(n * face, (len(q), 1)), self.swatch(name, np.r_[.5, x], np.r_[.5, y]), np.array([[0, i, i + 1] for i in range(1, sides + 1)]), both)
        q = np.stack([at + ring * r * .94 + n * thick, at + ring * r + n * thick * .5, at + ring * r - n * thick * .5, at + ring * r * .94 - n * thick]); nn = np.stack([unit(ring + n), ring, ring, unit(ring - n)]); self.add(q, nn, self.swatch(name, np.tile(x * .06 + .02, 4), np.tile(y, 4)), lattice(4, sides + 1), both)

    def scute(self, t, a, long, wide, high, name="ecusson", lean=.35, both=True):
        """Plaque osseuse en écusson, plantée dans la peau."""
        o, n = self.spot(t, a); x = unit(np.array([1.0, 0, 0]) - n * n[0]); y = np.cross(n, x); g = np.linspace(0, np.pi * 2, 11); rows = np.array([(1.0, -.22), (.78, .22), (.42, .72), (.03, 1.0)]); k = (np.abs(np.cos(g)) ** 1.35 + np.abs(np.sin(g)) ** 1.35) ** (-1 / 1.35)
        q = np.array([o + x * ((r * k * np.cos(g)) * long - lean * high * max(z, 0) * 1.6)[:, None] + y * (r * k * np.sin(g) * wide)[:, None] + n * z * high for r, z in rows]).reshape(-1, 3); tri = lattice(4, 11); nn = facing(q.astype(F), tri); nn = nn * np.sign((nn * n).sum(1, keepdims=True) + 1e-6); self.add(q, nn, self.swatch(name, np.repeat(rows[:, 1] * .8 + .2, 11), np.tile(g / 6.3, 4)), tri, both and a > .05)

    def ball_eye(self, at, aim, r, name="oeil", both=False):
        """Œil de plus, posé n'importe où."""
        aim = unit(np.asarray(aim, float)); u = unit(np.cross((0, 1, 0) if abs(aim[1]) < .9 else (1, 0, 0), aim)); v = np.cross(aim, u); a, b = np.meshgrid(np.linspace(0, np.pi * 2, 17), np.linspace(0, 1, 6) * np.radians(84)); s = np.sin(b); n = (s * np.cos(a))[..., None] * u + (s * np.sin(a))[..., None] * v + np.cos(b)[..., None] * aim; n = n.reshape(-1, 3)
        self.add(np.asarray(at, float) + n * r, n, self.swatch(name, (.5 + .5 * s * np.cos(a)).ravel(), (.5 - .5 * s * np.sin(a)).ravel()), lattice(6, 17), both)

    def pack(self):
        """Range nageoires, œil, gueule et matières sous le flanc."""
        s = self.s; want = []
        for i, f in enumerate(s["fins"]):
            f["_i"] = i; f["_len"] = curve(f["len"]); q = np.linspace(0, 1, 30).astype(F); B, E = self.fin_point(f, q, q * 0), self.fin_point(f, q, q * 0 + 1)
            wide = max(np.linalg.norm(np.diff((B + E * 2) / 3, axis=0), axis=1).sum(), .05); want.append([f"n{i}", wide * WIDE * .95, max(np.linalg.norm(E - B, axis=1).max(), .04) * WIDE * .95])
        e = s.get("eye_px", 210) // DRAFT; want += [["oeil", e, e], ["gueule", 150 // DRAFT, 150 // DRAFT]]; mats = {**MATTERS, **s.get("matters", {})}
        for k in range(20):
            box, x, y, row, ok = [], 0, BODY + 4, 0, True
            for n, w, h in sorted(want, key=lambda q: -q[2]) + [[m, 60 // DRAFT, 60 // DRAFT] for m in mats]:
                w, h = int(min(w, WIDE - 8)), int(h)
                if x + w + 4 > WIDE:
                    x, y, row = 0, y + row + 4, 0
                ok &= y + h <= BODY + STRIP; box.append((n, (x, y, w, h))); x += w + 4; row = max(row, h)
            if ok:
                break
            want = [[n, w * .93, h * .93] for n, w, h in want]
        self.slots = box; self.mats = mats

    def build(self):
        self.pack(); H = BODY + STRIP; col, nrm, mask = np.zeros((H, WIDE, 4), F), np.full((H, WIDE, 3), .5, F), np.zeros((H, WIDE, 3), F); mask[..., 0] = .5; col[..., 3] = 1
        body = self.paint_body(); col[:BODY, :, :3] = body.col * body.ao[..., None] ** .8; nrm[:BODY] = body.normal * .5 + .5; mask[:BODY] = np.stack([body.rough, body.sheen, body.glow], -1)
        for i, f in enumerate(self.s["fins"]):
            x, y, w, h = self.rect(f"n{i}"); c = self.paint_fin(f, w, h); at = np.s_[y:y + h, x:x + w]
            col[at] = np.concatenate([c.col * c.ao[..., None], c.cover[..., None]], -1); nrm[at] = c.normal * .5 + .5; mask[at] = np.stack([c.rough, c.sheen, c.glow], -1); self.mesh_fin(f, self.rect(f"n{i}"))
        for name, make in [("oeil", self.s.get("paint_eye", eye)), ("gueule", self.s.get("paint_mouth", flesh))] + list(self.mats.items()):
            x, y, w, h = self.rect(name); b, a = np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, h)); c = make(self, b.astype(F), a.astype(F)); at = np.s_[y:y + h, x:x + w]; col[at][..., :3] = c[0]
            mask[at] = np.stack(np.broadcast_arrays(np.asarray(c[1], F), np.asarray(c[2], F), np.asarray(c[3], F), a)[:3], -1)
        self.place_body()
        if self.eye:
            self.put_eye()
        if "extras" in self.s:
            self.s["extras"](self)
        self.maps = np.clip(col, 0, 1), np.clip(nrm, 0, 1), np.clip(mask, 0, 1)
        return self

    def save(self, folder, game=False):
        os.makedirs(folder, exist_ok=True); base = os.path.join(folder, self.s["id"]); col, nrm, mask = self.maps; b = lambda a: np.round(a * 255).astype(np.uint8)
        cv2.imwrite(base + ".webp", cv2.cvtColor(b(col), cv2.COLOR_RGBA2BGRA), [cv2.IMWRITE_WEBP_QUALITY, 90])
        cv2.imwrite(base + "_n.webp", b(nrm)[..., ::-1], [cv2.IMWRITE_WEBP_QUALITY, 88])
        cv2.imwrite(base + "_m.webp", b(cv2.resize(mask, (WIDE // 2, (BODY + STRIP) // 2), interpolation=cv2.INTER_AREA))[..., ::-1], [cv2.IMWRITE_WEBP_QUALITY, 86])
        self.shape.write(base + ".glb", self.s["length"]); print(self.s["id"], self.shape.count, "points", sum(len(t) for t in self.shape.t), "triangles", flush=True)
        for p, up in getattr(self, "wicks", ()):             # repères des flammes ou de la lanterne, pour scripts/fx/boss_*.gd
            print("   repère", *(f"{x:.4f}" for x in (p - (.5, 0, 0)) * self.s["length"]), " vers", *(f"{x:.4f}" for x in up), flush=True)
        if game:
            self.note(col)

    def note(self, col):
        """Écrit dans la fiche du jeu la clarté moyenne du flanc, dont les mutations ont besoin."""
        part = col[BODY // 5:BODY * 3 // 4, WIDE // 8:WIDE * 2 // 3, :3]; tone = float((part ** 2.2 @ F([.2126, .7152, .0722])).mean())
        for path in glob.glob(os.path.join(ROOT, "resources", "fish", "*", "*.tres")):
            text = open(path, encoding="utf-8").read()
            if f'id = &"{self.s["id"]}"' in text:
                text = re.sub(r"\ntone = .*", "", text); text = re.sub(r"(\ncolor_pattern = .*)", rf"\1\ntone = {tone:.4f}", text)
                open(path, "w", encoding="utf-8", newline="\n").write(text)


class Skin:
    """Champs en cours de peinture (position, couleur, relief, éclat…)."""


class Mesh:
    def __init__(self):
        self.p, self.n, self.uv, self.c, self.t, self.count = [], [], [], [], [], 0

    def add(self, p, n, uv, c, tri):
        used = np.zeros(len(p), bool); used[tri] = True; new = np.cumsum(used) - 1; tri = new[tri]
        for store, a in zip((self.p, self.n, self.uv, self.c), (p, n, uv, c)):
            store.append(np.asarray(a, F)[used])
        self.t.append(tri + self.count); self.count += int(used.sum())

    def write(self, path, length):
        p, n, uv, c = (np.concatenate(x).astype(F) for x in (self.p, self.n, self.uv, self.c)); t = np.concatenate(self.t).astype(np.uint32).ravel(); p = p * F(length); n = unit(n).astype(F)
        blob, views, accs = bytearray(), [], []
        for a, kind, target, comp in ((p, "VEC3", 34962, 5126), (n, "VEC3", 34962, 5126), (uv, "VEC2", 34962, 5126), (c, "VEC4", 34962, 5126), (t, "SCALAR", 34963, 5125)):
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target}); blob.extend(a.tobytes()); d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
            if len(accs) == 0:
                d["min"], d["max"] = p.min(0).tolist(), p.max(0).tolist()
            accs.append(d)
        doc = {"asset": {"version": "2.0", "generator": "tools/poissons/sculpture.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "poisson", "mesh": 0}], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}],
               "meshes": [{"name": "poisson", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "COLOR_0": 3}, "indices": 4}]}]}
        j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def relief(P, N, h):
    """Normale de la peau, creusée par le relief `h` (dans la même unité que la forme)."""
    Pu, Pv = np.gradient(P, axis=1), np.gradient(P, axis=0); hu, hv = np.gradient(h, axis=1), np.gradient(h, axis=0)
    E, G, K = (Pu * Pu).sum(-1) + 1e-10, (Pv * Pv).sum(-1) + 1e-10, (Pu * Pv).sum(-1); det = np.maximum(E * G - K * K, E * G * .05)
    a, b = (G * hu - K * hv) / det, (E * hv - K * hu) / det; g = a[..., None] * Pu + b[..., None] * Pv; m = np.linalg.norm(g, axis=-1, keepdims=True)
    return unit(N - g * np.minimum(1, 1.6 / np.maximum(m, 1e-6)))


# --- Matières communes -------------------------------------------------------------------------------------------

def scales(c, rows, seed=0, aspect=1.0, warp=.10):
    """Écailles en tuiles, serrées vers la queue : (relief de 0 à 1, rayon dans l'écaille, hasard par écaille, bord libre)."""
    col = np.cumsum(rows / np.maximum(c.half[0], .03) * np.gradient(c.t[c.t.shape[0] // 2])) * aspect
    wob = noise(c.P, 9.0, seed, 2) * warp; x = col[None] + wob; y = c.arc / np.maximum(c.half, .03) * rows + wob * .6
    j0 = np.floor(y); best = np.full(x.shape, -9.0, F); rad = np.ones(x.shape, F); tone = np.zeros(x.shape, F); high = np.zeros(x.shape, F)
    for dj in (-1, 0, 1):
        j = j0 + dj; off = .5 * (j % 2)
        for di in (-1, 0, 1, 2):
            i = np.floor(x - off) + di; cx, cy = i + off, j + .5; r = np.hypot((x - cx) * .92, (y - cy) * 1.02) / .78; hit = (r < 1) & (cx > best)
            best = np.where(hit, cx, best); rad = np.where(hit, r, rad); tone = np.where(hit, chance(i, j, seed), tone); high = np.where(hit, (cx - x + .8) / 1.6, high)
    dome = np.sqrt(np.clip(1 - rad**2, 0, 1)); free = step(.70, .97, rad)
    return np.clip(.35 * dome + .75 * np.clip(high, 0, 1) - .55 * step(.86, 1.0, rad), 0, 1.2), rad, tone, free


def wound(c, a, b, wide=.010):
    """Cicatrice entre deux points du flanc (t, y) : (sillon, bourrelet, points de couture)."""
    path = smooth_path([a, ((a[0] + b[0]) / 2 + .012, (a[1] + b[1]) / 2 + .010), b], 8); d, at = polyline(c.t + .004 * noise(c.P, 40, 7), c.y, path); w = wide * np.sin(np.pi * np.clip(at, .03, .97)) ** .6
    return bell(d, w * .45), bell(d - w, w * .55), at


def eye(fish, x, y):
    """Œil : pupille, iris fibreux, voile blanchâtre. Réglages dans la fiche : `iris` (3 teintes), `veil`, `pupil`."""
    s = fish.s; X, Y = x * 2 - 1, y * 2 - 1; r = np.hypot(X, Y); a = np.arctan2(Y, X); p = s.get("pupil", (.47, .50)); rp = np.hypot(X / p[0], Y / p[1]); fib = noise(np.stack([np.cos(a) * 9, np.sin(a) * 9, r * 2.2], -1), 1, 11, 3)
    iris = ramp(np.clip((r - .36) / .46 + fib * .22, 0, 1), *s.get("iris", ("2A1B08", "A87A2C", "E8C878"))); iris = iris * (1 - .55 * step(.76, .92, r)[..., None]); iris = iris * ((.42 + .44 * step(-.9, .6, -Y)) * (1 - .30 * step(.55, .80, r)))[..., None]; col = mix(iris, hexa("050505"), step(1.06, .94, rp)); col = mix(col, hexa("F4DFA8"), .7 * bell(rp - 1.13, .06) * s.get("ring", 1))
    col = mix(col, hexa("15110E"), step(.86, .96, r)); veil = s.get("veil", .0); cloud = np.clip(.62 + .55 * noise(np.stack([X * 2.3, Y * 2.3, X * 0 + 3], -1), 1, 12, 4), 0, 1) * step(.98, .55, r); col = mix(col, s.get("veil_col", hexa("B9C6C8")), veil * cloud)
    return col, .07 + .20 * veil * cloud, 0.0, s.get("eye_glow", .10) * (step(1.1, .7, rp) * veil + .35 * step(.9, .5, r))


def flesh(fish, x, y):
    n = noise(np.stack([x * 6, y * 6, x * 0], -1), 1, 14, 4); c = ramp(np.clip(x * 1.15 + n * .12, 0, 1), "070203", "190607", "3A1414", "5A2A26"); fold = .5 + .5 * np.sin(y * 70 + n * 3)
    return c * (.72 + .28 * fold)[..., None], .55, 0.0, 0.0


def plain(low, mid, high, rough, sheen=0.0, glow=0.0, freq=7, stretch=1.0):
    """Petite case de matière : trois tons, du creux à la lumière."""
    def make(fish, x, y):
        n = noise(np.stack([x * freq / stretch, y * freq, x * 0 + 1], -1), 1, 15, 4)
        return ramp(np.clip(.5 + n * .55, 0, 1), low, mid, high), rough + .12 * n, sheen, glow
    return make


def along(*cols, rough=.4, sheen=0.0, glow=0.0):
    """Dégradé de la racine à la pointe."""
    def make(fish, x, y):
        return ramp(np.clip(x + .06 * noise(np.stack([x * 5, y * 5, x * 0], -1), 1, 16, 3), 0, 1), *cols), rough, sheen, glow
    return make


MATTERS = {"dent": along("8E7A58", "DCCDA4", "F3EBD2", rough=.25), "rouille": plain("2A130B", "6E3216", "A85A28", .75, .10), "fil": plain("8A9088", "B8BEB2", "DDE2D6", .35),
           "algue": along("20301A", "3F5A2A", "6E8A3E", rough=.7), "barbe": along("4A4030", "7A6A4C", "A89468", rough=.45)}


def load_vdb():
    """OpenVDB vient avec Blender (même version de Python)."""
    try:
        import openvdb  # noqa: F401
    except ImportError:
        base = os.environ.get("BLENDER_PYTHON", r"C:\Program Files\Blender Foundation\Blender 5.2\5.2\python"); os.add_dll_directory(os.path.join(os.path.dirname(os.path.dirname(base)), "blender.shared")); sys.path.append(os.path.join(base, "Lib", "site-packages"))
        import openvdb  # noqa: F401
