"""Boîte à outils des lieux sculptés de la descente (voir roseaux.py). S'exécute avec le Python de Blender, pour OpenVDB.

Un lieu est un volume : `Volume` garde la distance au sol (négative dans la terre) sur une grille. On y taille des
terrasses, on en tire un maillage lisse, et on y lit la clarté qui descend de la surface et l'ombre des creux. Tout le
reste (racines, pierres, plantes) est posé contre ce volume : rien ne flotte.

Repère de Godot : x à droite, y en haut, z vers la caméra ; mètres ; la ligne descend en x = 0, z = 0.
"""
import hashlib
import inspect
import json
import os
import struct
import tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np

F = np.float32


# --- Bruits et mélanges ----------------------------------------------------------------------

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


_TABLES = {}


def noise(p, freq, seed=0, octaves=1, gain=0.5):
    """Bruit de valeur lisse, de -1 à 1, aux points p (…, 3)."""
    if seed not in _TABLES:
        _TABLES[seed] = np.random.default_rng(9000 + seed).uniform(-1, 1, (32, 32, 32)).astype(F)
    t = _TABLES[seed]; out = 0.0; amp = 1.0; total = 0.0
    for o in range(octaves):
        q = np.asarray(p, F) * freq * 2 ** o + o * 7.31
        i = np.floor(q).astype(np.int32); f = q - i; f = f * f * f * (f * (f * 6 - 15) + 10)
        x0, y0, z0 = i[..., 0] & 31, i[..., 1] & 31, i[..., 2] & 31
        x1, y1, z1 = (x0 + 1) & 31, (y0 + 1) & 31, (z0 + 1) & 31
        fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
        a = t[x0, y0, z0] * (1 - fx) + t[x1, y0, z0] * fx; b = t[x0, y1, z0] * (1 - fx) + t[x1, y1, z0] * fx
        c = t[x0, y0, z1] * (1 - fx) + t[x1, y0, z1] * fx; d = t[x0, y1, z1] * (1 - fx) + t[x1, y1, z1] * fx
        out = out + amp * ((a * (1 - fy) + b * fy) * (1 - fz) + (c * (1 - fy) + d * fy) * fz)
        total += amp; amp *= gain
    return out * 1.7 / total


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def rgb(h):
    """Couleur écrite comme à l'écran, rendue en valeurs linéaires (couleurs de sommets)."""
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def ramp(t, *cols):
    t = np.clip(np.asarray(t, float), 0, 1) * (len(cols) - 1)
    i = np.clip(t.astype(int), 0, len(cols) - 2); c = np.stack([rgb(x) for x in cols])
    return c[i] + (c[i + 1] - c[i]) * (t - i)[..., None]


# --- Volume --------------------------------------------------------------------------------------

def box(a, r, axis):
    """Moyenne glissante de rayon r (cellules) le long d'un axe."""
    if r < 1:
        return a
    pad = [(0, 0)] * 3; pad[axis] = (r + 1, r)
    c = np.cumsum(np.pad(a, pad, mode='edge'), axis=axis, dtype=np.float64)
    n = a.shape[axis]; w = 2 * r + 1
    hi = np.take(c, np.arange(w, w + n), axis=axis); lo = np.take(c, np.arange(0, n), axis=axis)
    return ((hi - lo) / w).astype(F)


def soften(a, r):
    for ax in (0, 1, 2):
        a = box(a, r, ax)
    return a


class Volume:
    def __init__(self, lo, hi, cell, shape, recipe=""):
        """`recipe` : tout ce dont dépend la forme ; tant qu'elle ne change pas, le volume est relu d'un fichier temporaire."""
        self.lo, self.cell = np.array(lo, F), cell
        self.n = tuple(int(round((hi[i] - lo[i]) / cell)) + 1 for i in range(3))
        key = hashlib.md5((inspect.getsource(shape) + inspect.getsource(noise) + recipe + str((lo, hi, cell))).encode()).hexdigest()[:12]
        store = os.path.join(tempfile.gettempdir(), "lieu_" + key + ".npy"); self.sky = self.ao = None
        if os.path.exists(store):
            self.d = np.load(store)
            return
        noise(np.zeros((1, 3), F), 1.0)
        axes = [np.arange(self.n[i]) * cell + lo[i] for i in range(3)]; k = 5
        rough = [np.append(a[::k], a[-1]) for a in axes]
        c = shape(np.stack(np.meshgrid(*rough, indexing='ij'), -1).astype(F))
        d = c.astype(F)
        for ax in range(3):   # la version grossière, étirée à la taille finale
            at = np.interp(axes[ax], rough[ax], np.arange(len(rough[ax]))); i0 = np.minimum(at.astype(int), len(rough[ax]) - 2); f = (at - i0).astype(F)
            f = f.reshape([-1 if q == ax else 1 for q in range(3)])
            d = np.take(d, i0, ax) * (1 - f) + np.take(d, i0 + 1, ax) * f
        close = np.abs(d) < 1.6          # les détails ne comptent que près de la surface
        ix = np.argwhere(close); out = np.empty(len(ix), F)

        def part(s):
            q = ix[s:s + 200000]
            out[s:s + 200000] = shape(np.stack([axes[a][q[:, a]] for a in range(3)], -1).astype(F))
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(part, range(0, len(ix), 200000)))
        d[close] = out
        g = np.stack(np.gradient(d, cell), 0)
        self.d = (d / np.clip(np.sqrt((g * g).sum(0)), 0.6, 4.0)).astype(F)
        del g
        np.save(store, self.d)

    def light(self, lean=(0.10, 0.06), covers=(), mouth=None, rising=False, floor=0.002):
        """Clarté tombant de la surface (elle s'étale et contourne les saillies) et ombre des creux.
        `covers` : (x, z, demi-longueurs, y) de ce qui flotte au-dessus et fait de l'ombre ; `mouth` : rayon du passage par
        où la clarté entre (None : tout le ciel) ; `rising` : elle monte d'en bas ; `floor` : clarté qui ne manque jamais."""
        k = 2; solid = np.clip(0.5 - self.d[::k, ::k, ::k] / (self.cell * k), 0, 1)
        c = self.cell * k; nx, ny, nz = solid.shape
        ao = 0.55 * soften(solid, int(round(0.5 / c))) + 0.45 * soften(solid, int(round(1.5 / c)))
        self.ao = np.clip(1.28 - 1.25 * ao, 0, 1)
        sky = np.empty_like(solid); beam = np.ones((nx, nz), F)
        X = (np.arange(nx) * c + self.lo[0])[:, None]; Z = (np.arange(nz) * c + self.lo[2])[None]
        sx = sz = 0.0
        if mouth is not None:
            beam = step(mouth + 1.6, mouth - 1.2, np.hypot(X / 1.15, np.maximum(-1.5 - Z, 0))).astype(F) * np.ones((nx, nz), F) * 0.92 + 0.08
        for j in (range(ny) if rising else range(ny - 1, -1, -1)):
            y = self.lo[1] + j * c
            for x, z, a, b, h in covers:
                if abs(y - h) < c * 0.51:
                    beam = beam * (1 - 0.85 * step(1.15, 0.85, ((X - x) / a) ** 2 + ((Z - z) / b) ** 2))
            sx += lean[0]; sz += lean[1]
            if abs(sx) >= 1:
                beam = np.roll(beam, int(sx), 0); sx -= int(sx)
            if abs(sz) >= 1:
                beam = np.roll(beam, int(sz), 1); sz -= int(sz)
            p = np.pad(beam, 1, mode='edge')
            spread = (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) * 0.25
            beam = (beam * 0.62 + spread * 0.38) * (1 - solid[:, j]) + floor
            sky[:, j] = beam
        self.sky, self.k = np.clip(sky, 0, 1), k

    def _read(self, a, p, cell):
        q = (np.asarray(p, F) - self.lo) / cell
        lim = np.array(a.shape) - 1.001
        q = np.clip(q, 0, lim); i = q.astype(np.int32); f = (q - i)
        x, y, z = i[..., 0], i[..., 1], i[..., 2]; fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
        r = 0.0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    r = r + a[x + dx, y + dy, z + dz] * (fx if dx else 1 - fx) * (fy if dy else 1 - fy) * (fz if dz else 1 - fz)
        return r

    def dist(self, p):
        return self._read(self.d, p, self.cell)

    def normal(self, p, e=None):
        e = e or self.cell; p = np.asarray(p, F); o = np.eye(3, dtype=F) * e
        return unit(np.stack([self.dist(p + o[i]) - self.dist(p - o[i]) for i in range(3)], -1))

    def clarity(self, p, off=0.25):
        """(ombre des creux, clarté du ciel) juste au-dessus de la surface en p."""
        q = np.asarray(p, F) + self.normal(p) * off
        return self._read(self.ao, q, self.cell * self.k), self._read(self.sky, q, self.cell * self.k)

    def edge(self, p):
        """Arête (1), plat (0,5) ou creux (0), à l'échelle d'une main : la terre qu'on voit autour du point."""
        if getattr(self, "near", None) is None:
            self.near = soften(np.clip(0.5 - self.d / self.cell, 0, 1), 3)
        return np.clip(0.5 + (0.5 - self._read(self.near, p, self.cell)) * 2.6, 0, 1)

    def ground(self, x, z, top, low=-13.0):
        """Première surface rencontrée en descendant depuis `top` (nan s'il n'y en a pas)."""
        x, z = np.broadcast_arrays(np.asarray(x, F), np.asarray(z, F)); y = np.full(x.shape, top, F); hit = np.full(x.shape, np.nan, F)
        while y.max() > low:
            d = self.dist(np.stack([x, y, z], -1))
            new = np.isnan(hit) & (d <= 0.01)
            hit[new] = y[new]
            if not np.isnan(hit).any():
                break
            y = y - np.clip(d * 0.7, 0.02, 0.5)
        return hit

    def mesh(self, keep, adapt=0.12):
        """Maillage lisse, plus lâche là où c'est plat (`adapt`). `keep(p)` : ce qui peut être vu ; le reste n'est pas gardé."""
        import openvdb
        band = self.cell * 3
        g = openvdb.FloatGrid(band)
        g.copyFromArray(np.clip(self.d, -band, band))
        pts, three, quads = g.convertToPolygons(isovalue=0.0, adaptivity=adapt)
        pts = pts * self.cell + self.lo
        tri = np.concatenate([three.reshape(-1, 3), quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]]).astype(np.int64)
        mid = pts[tri].mean(1)
        n = np.cross(pts[tri[:, 1]] - pts[tri[:, 0]], pts[tri[:, 2]] - pts[tri[:, 0]])
        if (n * self.normal(mid)).sum(1).mean() < 0:
            tri = tri[:, ::-1]
        tri = tri[keep(mid, self.normal(mid))]
        return compact(pts.astype(F), tri)


def compact(p, tri, *more):
    used = np.zeros(len(p), bool); used[tri] = True
    new = np.cumsum(used) - 1
    return (p[used], new[tri]) + tuple(m[used] for m in more)


def normals(p, tri):
    f = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    n = np.zeros_like(p, dtype=np.float64)
    for k in range(3):
        for a in range(3):
            n[:, a] += np.bincount(tri[:, k], f[:, a], len(p))
    return unit(n).astype(F)


# --- Formes ----------------------------------------------------------------------------------------

class Shape:
    """Maillage qu'on assemble : points, normales, uv, couleurs (rvb + souplesse, ou masques)."""
    def __init__(self):
        self.p, self.n, self.uv, self.c, self.t, self.count = [], [], [], [], [], 0

    def add(self, p, tri, c, uv=None, n=None):
        p = np.asarray(p, F).reshape(-1, 3)
        c = np.broadcast_to(np.asarray(c, F), (len(p), 4))
        self.p.append(p); self.c.append(c); self.t.append(np.asarray(tri, np.int64).reshape(-1, 3) + self.count)
        self.n.append(normals(p, np.asarray(tri).reshape(-1, 3)) if n is None else np.asarray(n, F))
        self.uv.append(np.zeros((len(p), 2), F) if uv is None else np.asarray(uv, F))
        self.count += len(p)
        return self

    def merge(self, other, m=np.eye(3), at=(0, 0, 0)):
        for p, n, uv, c, in zip(other.p, other.n, other.uv, other.c):
            self.p.append((p @ m.T + np.asarray(at)).astype(F)); self.n.append(unit(n @ m.T).astype(F)); self.uv.append(uv); self.c.append(c)
        self.t += [t + self.count for t in other.t]; self.count += other.count
        return self

    def arrays(self):
        return tuple(np.concatenate(x) for x in (self.p, self.n, self.uv, self.c, self.t))

    @property
    def triangles(self):
        return sum(len(t) for t in self.t)


def lattice(rows, cols, flip=False):
    """Triangles d'une nappe de rows × cols points."""
    r, c = np.meshgrid(np.arange(rows - 1), np.arange(cols - 1), indexing='ij'); a = (r * cols + c).ravel(); b = a + cols
    t = np.concatenate([np.stack([a, b, a + 1], 1), np.stack([a + 1, b, b + 1], 1)])
    return t[:, ::-1] if flip else t


def spline(pts, n):
    """Courbe lisse passant par des points (Catmull-Rom), échantillonnée régulièrement."""
    p = np.asarray(pts, float); q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, len(p) - 1, max(n * 4, 16)); i = np.minimum(t.astype(int), len(p) - 2); f = (t - i)[:, None]
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    s = 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)
    l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(s, axis=0), axis=1))])
    u = np.linspace(0, l[-1], n)
    return np.stack([np.interp(u, l, s[:, k]) for k in range(3)], 1)


def frames(path):
    """Repère qui suit une courbe sans vriller : tangentes, normales, binormales."""
    t = unit(np.gradient(path, axis=0)); n = np.empty_like(t)
    a = np.array([0, 1, 0]) if abs(t[0][1]) < 0.9 else np.array([1, 0, 0])
    v = unit(np.cross(np.cross(t[0], a), t[0]))
    for i in range(len(t)):
        v = unit(v - t[i] * np.dot(v, t[i])); n[i] = v
    return t, n, np.cross(t, n)


def tube(shape, path, radius, sides, color, ridges=0.0, seed=0, tile=1.3, squash=1.0, twist=0.0, cap=True):
    """Racine, tige ou corde : tube le long de `path`, côtelé et tordu. `color` : (n, 4) ou une valeur."""
    path = np.asarray(path, float); m = len(path); radius = np.broadcast_to(np.asarray(radius, float), (m,))
    t, n, b = frames(path); a = np.linspace(0, 2 * np.pi, sides + 1)
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    A = a[None] + twist * along[:, None]
    r = np.ones((m, sides + 1))
    if ridges > 0:
        r = 1 + ridges * (np.abs(np.sin(a * 2.5 + seed + along[:, None] * 0.7)) - 0.5) + ridges * 0.8 * noise(
            np.stack([np.cos(a)[None] * 1.0 + seed + 0 * A, along[:, None] * 0.9 + 0 * A, np.sin(a)[None] + 0 * A], -1), 1.6, seed % 7, 2)
        r[:, -1] = r[:, 0]
    d = np.cos(A)[..., None] * n[:, None] + np.sin(A)[..., None] * b[:, None] * squash
    p = path[:, None] + d * (radius[:, None] * r)[..., None]
    # Le motif garde son échelle : il fait un nombre entier de tours.
    turns = max(1, round(2 * np.pi * radius.max() / tile))
    uv = np.stack([np.broadcast_to(a / (2 * np.pi) * turns, (m, sides + 1)), np.broadcast_to(along[:, None] / tile, (m, sides + 1))], -1)
    c = np.asarray(color, float); c = np.broadcast_to(c, (m, 4)) if c.ndim < 2 or len(c) == m else c
    c = np.repeat(c[:, None], sides + 1, 1)
    tri = lattice(m, sides + 1)
    nn = normals(p.reshape(-1, 3), tri); nn = nn.reshape(m, sides + 1, 3)
    nn[:, 0] = nn[:, -1] = unit(nn[:, 0] + nn[:, -1])
    if (nn * d).sum() < 0:
        tri = tri[:, ::-1]; nn = -nn
    shape.add(p.reshape(-1, 3), tri, c.reshape(-1, 4), uv.reshape(-1, 2), nn.reshape(-1, 3))
    return shape


def ribbon(shape, path, width, color, face=None, fold=0.25, ripple=0.0, phase=0.0):
    """Feuille en ruban, pliée le long de sa nervure ; `ripple` : bords ondulés. `color` : (n, 4)."""
    path = np.asarray(path, float); m = len(path); t, n, b = frames(path)
    if face is not None:
        n = unit(np.asarray(face, float) - t * (t * face).sum(1, keepdims=True)); b = np.cross(t, n)
    w = np.broadcast_to(np.asarray(width, float), (m,))[:, None]; s = np.arange(m)[:, None]
    wave = ripple * np.sin(s * 1.9 + phase) * w
    L = path + b * w + n * (w * fold + wave); R = path - b * w + n * (w * fold - wave)
    p = np.stack([L, path, R], 1).reshape(-1, 3)
    c = np.asarray(color, float); c3 = np.repeat(c[:, None], 3, 1); c3[:, 1, :3] *= 1.25; c3 = c3.reshape(-1, 4)
    shape.add(p, lattice(m, 3), c3, np.stack([np.tile([0, 0.5, 1], m), np.repeat(np.linspace(0, 1, m), 3)], 1))
    return shape


def rock(seed, detail=3, flat=0.7, cuts=9):
    """Pierre roulée : une boule rabotée par quelques plans, aux arêtes adoucies."""
    p, tri = icosphere(detail); r = np.random.default_rng(seed)
    d = np.full(len(p), 1.25)
    for _ in range(cuts):
        n = unit(r.normal(size=3)); h = r.uniform(0.62, 0.95); c = p @ n
        d = smin(d, np.where(c > 0.05, h / np.maximum(c, 0.05), 9.0), 0.10)
    q = p * (d * (1 + 0.05 * noise(p, 2.2, seed % 11, 3)))[:, None] * np.array([1.0, flat, r.uniform(0.7, 0.95)])
    return q.astype(F), tri


def icosphere(level):
    g = (1 + 5 ** 0.5) / 2
    p = [(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)]
    t = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2),
         (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    p = [tuple(unit(np.array(v, float))) for v in p]
    for _ in range(level):
        mid, out = {}, []

        def half(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                mid[k] = len(p); p.append(tuple(unit(np.array(p[a]) + np.array(p[b]))))
            return mid[k]
        for a, b, c in t:
            x, y, z = half(a, b), half(b, c), half(c, a)
            out += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        t = out
    return np.array(p), np.array(t)


# --- Écriture ----------------------------------------------------------------------------------------

def write_glb(path, shapes):
    """Un nœud par forme : positions, normales, uv, couleurs."""
    blob = bytearray(); views, accs, meshes, nodes = [], [], [], []

    def acc(a, kind, target, comp):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target}); blob.extend(a.tobytes())
        d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if kind == "VEC3":
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        accs.append(d)
        return len(accs) - 1
    for name, s in shapes.items():
        p, n, uv, c, t = s.arrays()
        at = {"POSITION": acc(p.astype(F), "VEC3", 34962, 5126), "NORMAL": acc(n.astype(F), "VEC3", 34962, 5126),
              "TEXCOORD_0": acc(uv.astype(F), "VEC2", 34962, 5126), "COLOR_0": acc(np.clip(c, 0, 1).astype(F), "VEC4", 34962, 5126)}
        meshes.append({"name": name, "primitives": [{"attributes": at, "indices": acc(t.astype(np.uint32).reshape(-1), "SCALAR", 34963, 5125)}]})
        nodes.append({"name": "maille_" + name, "mesh": len(meshes) - 1})
    doc = {"asset": {"version": "2.0", "generator": "tools/descente/atelier.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
           "nodes": nodes, "meshes": meshes, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4); blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


_DECOR = {}


def model(id_):
    """Triangles d'un modèle du jeu (assets/models/decor_*.glb)."""
    if not _DECOR:
        import glob
        for path in glob.glob("assets/models/decor_*.glb"):
            d = open(path, "rb").read(); n = struct.unpack("<I", d[12:16])[0]; _DECOR.update({x["name"][7:]: (d, 28 + n, json.loads(d[20:20 + n]), x["mesh"]) for x in json.loads(d[20:20 + n])["nodes"] if "mesh" in x})
    d, base, j, m = _DECOR[id_]; out = []

    def read(a, kind, width):
        a = j["accessors"][a]; v = j["bufferViews"][a["bufferView"]]; o = base + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(d, kind, a["count"] * width, o).reshape(-1, width)
    for q in j["meshes"][m]["primitives"]:
        kind = {5123: np.uint16, 5125: np.uint32}[j["accessors"][q["indices"]]["componentType"]]
        out.append(read(q["attributes"]["POSITION"], F, 3)[read(q["indices"], kind, 1).ravel()].reshape(-1, 3, 3))
    return np.concatenate(out)


def front(id_, x, y):
    """Profondeur (z) de la face avant d'un modèle, vue de devant en (x, y)."""
    t = model(id_); a, b, c = t[:, 0], t[:, 1], t[:, 2]; k = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1]); k = np.where(np.abs(k) < 1e-9, 1e-9, k)
    u = ((x - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (y - a[:, 1])) / k; v = ((b[:, 0] - a[:, 0]) * (y - a[:, 1]) - (x - a[:, 0]) * (b[:, 1] - a[:, 1])) / k
    ok = (u >= 0) & (v >= 0) & (u + v <= 1); z = a[:, 2] + u * (b[:, 2] - a[:, 2]) + v * (c[:, 2] - a[:, 2])
    return float(z[ok].max()) if ok.any() else float("nan")


def basin(left, right, back, out=(9.6, 9.8, 60.0), high=9.6, warp=0.75, rough=0.34, fine=0.07, bed=0.30, bed_freq=1.15, bump=0.30, hang=0.95,
          slope=0.10, soft=0.30, join=0.55, roof=0.5, crest=1.4, extra=None):
    """Un lieu en terrasses autour du passage. `left`, `right`, `back` : terrasses de bas en haut, (bord depuis l'axe, hauteur) ;
    `out` : paroi du dehors, par côté ; `high` : hauteur de la zone ; `bed` : lits qui avancent et reculent ; `hang` : creux sous
    les bords ; `roof` : irrégularité du plafond de la zone d'en dessous ; `extra(p, d)` : ce qu'on y taille en plus."""
    def shape(p):
        y = p[..., 1]; flat = p * np.array([1, 0, 1], F)
        rho, l, r, b = sides(p, warp)
        rho = rho + rough * noise(p, 0.5, 3, 3) + fine * noise(p, 2.1, 4, 2)
        if bed > 0:
            q = y * bed_freq + 0.22 * noise(p, 0.45, 5, 2); k = np.floor(q); f = q - k
            jut = noise(np.stack([k * 3.7, flat[..., 0] * 0.25, flat[..., 2] * 0.25], -1), 1.0, 6)
            rho = rho + (bed * jut + 0.33 * bed) * step(0.0, 0.16, f) * step(1.0, 0.72, f) - 0.33 * bed
        lift = bump * noise(flat, 0.42, 7, 2) + bump * 0.23 * noise(flat, 1.7, 8); over = 0.55 + 0.5 * noise(flat, 0.33, 9)
        d = None; low = -high - 3.0
        steps = [(l * a[0] + r * c[0] + b * e[0], l * a[1] + r * c[1] + b * e[1]) for a, c, e in zip(left, right, back)]
        steps.append((l * out[0] + r * out[1] + b * out[2], np.full_like(rho, crest)))
        for i, (e, h) in enumerate(steps):
            t = np.clip((h - y) / np.maximum(h - low, 0.1), 0, 1); last = i == len(steps) - 1
            under = hang * step(0.05, 0.30, t) * step(1.0, 0.5, t) * over
            s = smax(y - (h + (0 if last else lift + slope * np.maximum(rho - e, 0))), e + under - rho, soft)
            d = s if d is None else smin(d, s, join); low = h
        if extra is not None:
            d = extra(p, d)
        return smax(d, (-high - 1.8 + roof * noise(flat, 0.3, 10, 2)) - y, 0.4)
    return shape


def sides(p, warp=0.75):
    """Distance au passage, et part de chaque côté : gauche, droite, fond."""
    x, z = p[..., 0], p[..., 2]; flat = np.stack([x, 0 * x, z], -1)
    dx = x / 1.15 + warp * noise(flat, 0.17, 1); back = np.maximum(-1.5 - z + 0.8 * warp * noise(flat, 0.2, 2), 0)
    rho = np.hypot(dx, back) + 1e-4; b = (back / rho) ** 2; s = 1 - b; l = step(-0.8, 0.8, -dx)
    return rho, s * l, s * (1 - l), b


def seen(high=9.6, top=1.2, first=False):
    """Ce que la caméra peut voir pendant la descente : dans le champ, et pas de dos."""
    def keep(p, n):
        eyes = np.linspace(1.5 if not first else -0.5, -high - 3.0, 6)
        faces = np.any([(n * (np.array([0, y, 11.8]) - p)).sum(1) > -0.15 * np.linalg.norm(p - [0, y, 11.8], axis=1) for y in eyes], axis=0)
        return faces & (np.abs(p[:, 0]) < 1.02 * (12.4 - p[:, 2]) + 0.4) & (p[:, 1] < top) & (p[:, 2] > -27)
    return keep


class Place:
    """Le lieu qu'on écrit : formes uniques, modèles répétés et leurs emplacements, objets du jeu, vide où l'on nage."""
    def __init__(self, name, vol):
        self.name, self.vol = name, vol
        self.shapes, self.sets, self.decor = {}, {}, []
        self.lamps, self.more, self.solid, self.alive = [], {}, {}, {}

    def lamp(self, at, power=1.0, reach=4.0, color="lueur", energy=0.0, halo=0.8, beat=1):
        """Une lueur. Sa lumière est peinte d'avance sur le décor (`power`, `reach`) ; `energy` > 0 ajoute une vraie lampe pour
        ce qui bouge. `color` : lueur (de la zone), lampe, fenetre, flamme, pale, froide. `beat` : voir DescentLayer.Beat."""
        self.lamps.append((np.asarray(at, float), power, reach))
        self.more.setdefault("lampes", []).append([*[round(float(v), 3) for v in at], color, energy, reach, halo, beat])

    def glow(self, p, n):
        """Lumière des lampes déjà posées, reçue en p sur une face tournée vers n."""
        out = np.zeros(len(p))
        for at, power, reach in self.lamps:
            v = at - p; d = np.linalg.norm(v, axis=1); near = d < reach
            if near.any():
                w = np.clip((n[near] * v[near]).sum(1) / np.maximum(d[near], 0.05), -1, 1)
                out[near] += power * (1 - d[near] / reach) ** 2 * (0.30 + 0.70 * np.clip(w * 0.8 + 0.2, 0, 1))
        return np.clip(out, 0, 1.6) / 1.6

    def ground(self, name="sol", keep=None, adapt=0.12, moss=0.42, moss_low=0.05, moss_high=0.40, swell=0.045):
        """Le sol : à appeler une fois les lampes posées. Renvoie points et normales."""
        v = self.vol; p, tri = v.mesh(keep, adapt); n = v.normal(p)
        p = p + n * (swell * noise(p, 2.8, 11, 2) + swell * 0.4 * noise(p, 7.0, 12))[:, None]
        ao, sky = v.clarity(p); green = np.clip(moss + 0.95 * noise(p, 0.38, 13, 2), 0, 1) * step(moss_low, moss_high, sky)
        g = self.glow(p, n) * np.clip(ao * 1.2, 0, 1)
        self.shapes[name] = Shape().add(p, tri, np.stack([ao, sky, green, v.edge(p)], 1), np.stack([g, 0 * g], 1))
        return p, n

    def put(self, kit, at, yaw=0.0, size=1.0, up=(0, 1, 0), light=None, tone=None, stretch=1.0, box=None):
        """Pose un exemplaire de `kit`. `size` : taille ; `stretch` : hauteur en plus ; `box` : trois demi-tailles ; `tone` : teinte."""
        at = np.asarray(at, float); u = unit(np.asarray(up, float))
        a = np.array([np.cos(yaw), 0, np.sin(yaw)]); x = unit(a - u * (a @ u)); z = np.cross(x, u)
        ao, sky = light if light is not None else (float(v) for v in self.vol.clarity(at[None], 0.4))
        rnd = np.random.default_rng(int(abs(at[0] * 7919 + at[2] * 104729 + yaw * 31)) % (2 ** 31))
        bx, by, bz = box if box is not None else (size, size * stretch, size)
        glow = float(self.glow(at[None] + u * 0.1, np.array([[0, 0.4, 0.9]]))[0]) if self.lamps else 0.0
        tone = rnd.random() if tone is None else tone     # la même valeur porte la teinte (décimales) et la lueur reçue (0 à 15)
        row = [*(x * bx), *(u * by), *(z * bz), *at, float(ao), float(sky), rnd.random(), round(glow * 15) + min(tone, 0.98)]
        self.sets.setdefault(kit, []).append([round(float(v), 3) for v in row])

    def thing(self, id_, at, yaw=0.0, size=1.0, tilt=0.0, roll=0.0):
        """Pose un modèle du jeu (DecorModels)."""
        self.decor.append([id_] + [round(float(v), 3) for v in (*at, yaw, size, tilt, roll)])

    def write(self, folder="assets/models/descente/"):
        v = self.vol; ys = np.arange(1.0, float(v.lo[1]) + 0.6, -0.8); zs = np.arange(1.0, -13.1, -1.0); room = {}
        for side, key in ((-1, "gauche"), (1, "droite")):
            rows = []
            for y in ys:
                x = np.arange(0, 13.6, 0.2); p = np.stack(np.broadcast_arrays(side * x[:, None], F(y), zs[None]), -1)
                solid = v.dist(p) < 0.25
                rows.append([round(float(x[np.argmax(solid[:, k])]) if solid[:, k].any() else 13.5, 1) for k in range(len(zs))])
            room[key] = rows
        doc = {"poses": self.sets, "objets": self.decor, "solides": self.solid, "vivants": self.alive, **self.more, "vide": {"haut": 1.0, "pas_y": 0.8, "devant": 1.0, "pas_z": 1.0, **room}}
        with open(folder + self.name + ".json", "w", encoding="utf-8", newline="\n") as f:
            json.dump(doc, f, allow_nan=False, separators=(",", ":"), ensure_ascii=False)
        write_glb(folder + self.name + ".glb", self.shapes)
        n = {k: s.triangles for k, s in self.shapes.items()}
        print("triangles :", n, "\nposés :", {k: len(s) for k, s in self.sets.items()},
              "\ntotal :", sum(n[k] * len(self.sets.get(k, [0])) for k in n))


class Scene(Place):
    """Un lieu en terrasses, avec de quoi le garnir : terrain (`basin`), clarté, tirage d'emplacements, racines, murs de pierre."""
    def __init__(self, name, seed, high=9.6, cell=0.11, mouth=5.2, rising=False, floor=0.05, lean=(0.10, 0.06), first=False, covers=(), **form):
        self.r = np.random.default_rng(seed); self.high = high; self.first = first
        import inspect as look
        recipe = repr({k: v for k, v in form.items() if k != "extra"}) + look.getsource(basin) + look.getsource(sides) + (look.getsource(form["extra"]) if form.get("extra") else "")
        if first:
            form["crest"] = 3.8; mouth = None
        vol = Volume((-15, -high - 3.2, -28), (15, 4.0 if first else 1.9, 8.5), cell, basin(high=high, **form), recipe)
        super().__init__(name, vol); self.warp = form.get("warp", 0.75)
        vol.light(lean, covers, mouth, rising, floor); self.top = 2.2 if first else -1.6

    def sol(self, **k):
        self.p, self.n = self.ground("sol", seen(self.high, 3.1 if self.first else 1.0, self.first), **k)
        return self

    def y(self, x, z, top=None):
        """Hauteur du sol sous (x, z)."""
        top = self.top if top is None else top
        for out in np.arange(0, 3.0, 0.25):   # au-dessus du vide : on cherche le bord le plus proche, vers le dehors
            h = float(self.vol.ground(x + np.sign(x) * out, z, top, -self.high - 1.4))
            if np.isfinite(h):
                return h
        raise ValueError("pas de sol en (%.1f, %.1f)" % (x, z))

    def spots(self, count=16000, z0=-24.0, z1=5.0, top=None):
        """Tire des points du sol, de haut en bas ; la suite s'en sert."""
        top = self.top if top is None else top; r = self.r; z = r.uniform(z0, z1, count); x = r.uniform(-1, 1, count) * 0.95 * (12.0 - z); y = self.vol.ground(x, z, top, -self.high - 1.4)
        ok = np.isfinite(y) & (y < top - 0.15) & (y > -self.high - 0.6); self.Q = np.stack([x, y, z], -1)[ok]
        self.N = self.vol.normal(self.Q); self.AO, self.SKY = self.vol.clarity(self.Q); self.flat = step(0.72, 0.92, self.N[:, 1])
        self.clear = 1 - (np.abs(self.Q[:, 0]) < 2.3) * (self.Q[:, 2] > -4); self.close = step(-22, -9, self.Q[:, 2])
        return self

    def scatter(self, weight, count, gap, clump=0.0, freq=0.4, seed=0, taken=None):
        """Emplacements tirés : `weight` (0 à 1), écart `gap`, regroupés par taches (`clump`)."""
        r, Q = self.r, self.Q; w = weight * (1 - clump + clump * step(-0.05, 0.45, noise(Q, freq, 30 + seed)) * 1.6)
        order = r.permutation(len(Q)); order = order[r.random(len(order)) < w[order]]; out = []; got = [] if taken is None else taken
        for i in order:
            g = gap * (0.75 + 0.5 * r.random())
            if all((Q[i, 0] - q[0]) ** 2 + (Q[i, 2] - q[2]) ** 2 > g * g for q in got):
                got.append(Q[i]); out.append(i)
                if len(out) >= count:
                    break
        return out

    def rocks(self, big=20, small=70, size=(0.25, 0.75), kit="pierre"):
        """Pierres au pied des marches, et leurs éclats."""
        r = self.r
        for k in range(5):
            q, t = rock(270 + k, 3 if k < 2 else 2, [0.62, 0.75, 0.55, 0.7, 0.8][k]); self.shapes["%s_%d" % (kit, k)] = Shape().add(q, t, (1, 1, 0.6, 0.5))
        for i in self.scatter(step(0.55, 0.85, self.N[:, 1]) * step(0.10, 0.40, 1 - self.AO) * self.close, big, 1.0, 0.4, 0.3, 4):
            s = r.uniform(*size); self.put("%s_%d" % (kit, r.integers(2)), self.Q[i] - self.N[i] * s * 0.18, r.random() * 6.28, s, unit(self.N[i] + r.normal(size=3) * 0.25))
        for i in self.scatter(step(0.5, 0.8, self.N[:, 1]) * self.close, small, 0.3, 0.7, 0.6, 5):
            t = r.uniform(0.06, 0.20); self.put("%s_%d" % (kit, r.integers(2, 5)), self.Q[i] - self.N[i] * t * 0.2, r.random() * 6.28, t, self.N[i])

    def creep(self, at, heading, length, r0, r1, seed, cling=0.55, wander=0.5, pull=0.75):
        """Trace une racine qui suit le relief, saute les creux et pend quand la terre se dérobe."""
        vol = self.vol; rnd = np.random.default_rng(seed); q = np.array(at, float); d = unit(np.array(heading, float)); out = [q.copy()]; ds = 0.18; lean = rnd.normal(size=3) * 0.25
        for i in range(int(length / ds)):
            u = i * ds / length; r = r0 + (r1 - r0) * u; nn = vol.normal(q[None])[0]; near = float(vol.dist(q[None])[0])
            lean = lean * 0.93 + rnd.normal(size=3) * 0.16 * wander; want = np.array([0, -pull, 0]) + lean
            if near < 0.9:
                want = want - nn * (want @ nn) * 0.9
            d = unit(d * 0.80 + unit(want) * 0.20); q = q + d * ds; near = float(vol.dist(q[None])[0])
            q = q - vol.normal(q[None])[0] * (near - r * 0.45) * (cling if near < 0.8 else 0.06); out.append(q.copy())
        return np.array(out)

    def limb(self, shape, path, radius, sides_=12, ridges=0.18, seed=0, moss=0.6, tile=1.2, twist=0.3, squash=0.9):
        """Tube habillé d'une matière qui suit sa longueur ; ses masques (creux, clarté, mousse, lueur) sont lus dans le lieu."""
        path = np.asarray(path, float); m = len(path); ao, sky = self.vol.clarity(path, 0.35); radius = np.broadcast_to(radius, (m,))
        g = self.glow(path, np.tile([0, 0.3, 0.95], (m, 1)))
        c = np.stack([np.clip(ao * 1.1 + 0.05, 0, 1), sky, np.clip(moss + 0.5 * noise(path, 0.6, 15), 0, 1), g], 1)
        return tube(shape, path, radius, sides_, c, ridges, seed, tile, squash, twist)

    def root(self, shape, at, heading, length, r0, seed, depth=0, sides_=13, **k):
        path = self.creep(at, heading, length, r0, r0 * 0.22, seed, **k); m = len(path); u = np.linspace(0, 1, m)
        r = (r0 * (1 - u) ** 0.75 + r0 * 0.13) * (1 + 0.16 * noise(path, 1.3, seed % 9)); self.limb(shape, path, r, sides_, 0.20, seed)
        rnd = np.random.default_rng(seed + 500)
        if depth < 2:
            for j in range((3, 2)[depth]):
                i = int(m * rnd.uniform(0.18, 0.80)); t = unit(path[min(i + 1, m - 1)] - path[max(i - 1, 0)]); nn = self.vol.normal(path[i][None])[0]; side = unit(np.cross(t, nn)) * rnd.choice([-1, 1])
                self.root(shape, path[i], t * 0.6 + side * 0.9 + nn * 0.15, length * rnd.uniform(0.32, 0.6), r[i] * rnd.uniform(0.45, 0.65), seed * 7 + j + 1, depth + 1, 9 if depth == 0 else 6, **k)
        return path

    def tree(self, shape, at, height, r0, seed, lean=(0, 0), forks=7):
        """Arbre mort, debout sur ses racines : tronc noueux, branches cassées qui montent."""
        rnd = np.random.default_rng(seed); at = np.array(at, float); m = 18; u = np.linspace(0, 1, m)
        path = spline([at - [0, 0.6, 0], at + [lean[0] * 0.15, height * 0.25, lean[1] * 0.15], at + [lean[0] * 0.5 + rnd.normal() * 0.15, height * 0.6, lean[1] * 0.5], at + [lean[0], height, lean[1]]], m)
        self.limb(shape, path, r0 * (0.95 - 0.62 * u + 0.75 * np.exp(-u * 11)), 16, 0.22, seed)
        for k in range(forks):
            i = int(m * rnd.uniform(0.38, 0.95)); a = rnd.random() * 6.28 if k else 0.4; L = height * rnd.uniform(0.18, 0.42); d = np.array([np.cos(a), rnd.uniform(0.35, 0.95), np.sin(a) * 0.8])
            b = spline([path[i], path[i] + d * L * 0.45 + rnd.normal(size=3) * 0.08, path[i] + d * L * [0.85, 1.25, 0.85]], 12); rr = r0 * (0.95 - 0.62 * u[i]) * 0.48
            self.limb(shape, b, np.linspace(rr, rr * 0.18, 12), 8, 0.18, seed + k)
            for j in range(3):
                q = b[3 + j * 3]; e = unit(unit(d) + rnd.normal(size=3) * 0.6 + [0, 0.3, 0]); l = L * rnd.uniform(0.2, 0.4)
                self.limb(shape, spline([q, q + e * l * 0.5, q + e * l + [0, 0.05, 0]], 6), np.linspace(rr * 0.4, rr * 0.08, 6), 5, 0.1, seed + j)
        for k in range(6):   # empattement
            a = k * 1.05 + rnd.normal() * 0.2; o = np.array([np.cos(a), 0, np.sin(a)])
            self.root(shape, at + o * r0 * 0.9 + [0, 0.45, 0], o * 1.0 + [0, -0.45, 0], rnd.uniform(1.2, 2.4), r0 * rnd.uniform(0.35, 0.5), seed * 3 + k, 2, 8)
        return path

    def edge_x(self, side, y, z):
        """Où commence la terre à cette hauteur, du côté `side` (x)."""
        x = np.arange(1.0, 14.5, 0.08); s = self.vol.dist(np.stack([side * x, np.full_like(x, y), np.full_like(x, z)], -1)) < 0
        return side * float(x[np.argmax(s)]) if s.any() else side * 14.5

    def blocks(self, kits=4):
        for k in range(kits):
            self.shapes["bloc_%d" % k] = block(k + 1)

    def coping(self, side, y, z0, z1, size=(0.42, 0.17, 0.30), over=0.10):
        """Pierres de rive posées tout au long du bord d'une terrasse."""
        r = self.r; z = z0
        while z > z1:
            half = size[2] * r.uniform(0.8, 1.25); zc = z - half; x = self.edge_x(side, y - 0.25, zc); h = self.y(x + side * size[0] * 0.9, zc, y + 1.0)
            if np.isfinite(h) and abs(h - y) < 0.9 and abs(x) < 14:
                x2 = self.edge_x(side, y - 0.25, zc - half); yaw = np.arctan2(x2 - x, half) * 0.8
                self.put("bloc_%d" % r.integers(4), (x + side * (size[0] - over), h + size[1] * 0.55, zc), yaw + r.normal() * 0.03, box=(size[0] * r.uniform(0.9, 1.1), size[1], half * 0.96))
            z -= half * 2 + 0.02

    def wall(self, at, along, length, height, stone=(0.40, 0.20, 0.24), gone=0.06, ragged=0.6, seed=0):
        """Mur de pierres taillées : `at` son pied, `along` sa direction ; le haut est ruiné (`ragged`, m)."""
        r = np.random.default_rng(seed + 77); at = np.array(at, float); t = unit(np.array(along, float)); yaw = np.arctan2(t[2], t[0]); row = 0; y = 0.0
        while y < height:
            h = stone[1] * r.uniform(0.9, 1.12); x = -r.random() * stone[0]
            while x < length:
                w = stone[0] * r.uniform(0.65, 1.3); q = at + t * (x + w) + [0, y + h, 0]; top = height - ragged * (0.5 + 0.5 * float(noise(q[None], 0.7, 21)[0]))
                if y + h < top and r.random() > gone:
                    self.put("bloc_%d" % r.integers(4), q + r.normal(size=3) * 0.012, yaw + r.normal() * 0.015, box=(w * 0.97, h * 0.96, stone[2] * r.uniform(0.92, 1.1)))
                x += w * 2
            y += h * 2; row += 1

    def pile(self, kit, count, x, z, radius, size, top=None, tilt=0.5):
        """Tas : du plus large au plus haut."""
        r = self.r
        for i in range(count):
            u = i / count; a = i * 2.4; d = radius * np.sqrt(1 - u) * r.uniform(0.3, 1.0); q = (x + np.cos(a) * d, z + np.sin(a) * d * 0.8); g = self.y(*q, top)
            if np.isfinite(g):
                s = r.uniform(*size); self.put(kit if isinstance(kit, str) else kit[r.integers(len(kit))], (q[0], g + u * radius * 0.75, q[1]), r.uniform(-1.2, 1.2), s, unit(np.array([0, 1, 0]) + r.normal(size=3) * tilt * 0.4))


def block(seed):
    from kit import block as made
    return made(seed)


def arch(s, center, radius, depth, start=0.0, stop=np.pi, thick=0.34, z_half=1.2, seed=0):
    """Arche de voussoirs, dans le plan de l'écran : `start` et `stop` en radians (0 à droite)."""
    n = max(int(radius * abs(stop - start) / 0.46), 2); r = np.random.default_rng(seed + 9)
    for k in range(n):
        a = start + (stop - start) * (k + 0.5) / n; d = np.array([np.cos(a), np.sin(a), 0]); rows = max(int(round(z_half * 2 / 0.9)), 1)
        for j in range(rows):
            z = -z_half + (j + 0.5) * 2 * z_half / rows; q = np.asarray(center, float) + d * (radius + thick) + [0, 0, z]
            s.put("bloc_%d" % r.integers(4), q + r.normal(size=3) * 0.015, 0.0, box=(radius * abs(stop - start) / n * 0.49, thick * r.uniform(0.94, 1.06), z_half / rows * 0.97), up=d)
