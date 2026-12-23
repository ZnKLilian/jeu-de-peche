"""Petite boîte à outils pour écrire des modèles lisses et texturés au format Blockbench (.bbmodel).

Un modèle est une suite de « nappes » : des grilles de points (tubes, volumes sculptés, pans de tissu) rattachées à
un os. Chaque nappe reçoit son rectangle dans une texture unique, peinte par une fonction de couleur.
Unités : mètres, Y en haut, le personnage regarde vers -Z (comme dans le jeu). 1 m = 16 unités Blockbench.
"""
import base64
import io
import json
import math
import re
import uuid

import numpy as np
from PIL import Image

UNIT = 16.0
TAU = math.tau


# --- Outils de calcul -------------------------------------------------------------------------------------------

def v3(*a):
    return np.array(a, dtype=float)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def spline(points, t):
    """Catmull-Rom passant par `points` (n, k), pour t de 0 à 1."""
    p = np.asarray(points, float)
    if p.ndim == 1:
        p = p[:, None]
    n = len(p) - 1
    x = np.clip(np.asarray(t, float), 0.0, 1.0) * n
    i = np.minimum(x.astype(int), n - 1)
    f = (x - i)[..., None]
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f**2 + (3 * b - a - 3 * c + d) * f**3)


def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + iz.astype(np.int64) * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def noise(p, freq=1.0, seed=0):
    """Bruit de valeur 3D, de -1 à 1."""
    q = np.asarray(p, float) * freq
    i = np.floor(q)
    f = q - i
    f = f * f * (3 - 2 * f)
    i = i.astype(np.int64)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out * 2.0 - 1.0


def fbm(p, freq=1.0, octaves=4, seed=0):
    out, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        out = out + amp * noise(p, freq * 2**o, seed + o * 17)
        tot += amp
        amp *= 0.5
    return out / tot


def rot(axis, a):
    c, s = math.cos(a), math.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]],
                     "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis], float)


# --- Champs de distance, pour les volumes sculptés ---------------------------------------------------------------

def ell(p, c, r):
    q = p - np.asarray(c, float)
    r = np.asarray(r, float)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def capsule(p, a, b, ra, rb):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def star(sdf, center, front_dense=0.0, reach=0.6, steps=46, v0=0.0, v1=1.0):
    """Nappe fermée : on part du centre dans toutes les directions jusqu'à la surface du champ de distance."""
    center = np.asarray(center, float)

    def f(u, v):
        t = (u - 0.5) * TAU
        a = t - front_dense * np.sin(t)
        b = (v0 + (v1 - v0) * v) * math.pi
        d = np.stack([np.sin(a) * np.sin(b), -np.cos(b), -np.cos(a) * np.sin(b)], -1)
        # Recherche de la sortie, de l'extérieur vers le centre.
        r = np.full(u.shape, reach)
        for _ in range(steps):
            r = np.maximum(r - np.maximum(sdf(center + d * r[..., None]), 0.0) * 0.8, 0.0)
        return center + d * r[..., None]
    return f


# --- Nappes -----------------------------------------------------------------------------------------------------

def frames(path):
    """Repères le long d'une ligne (transport parallèle)."""
    t = np.gradient(path, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    ref = v3(0, 0, 1) if abs(t[0][2]) < 0.9 else v3(1, 0, 0)
    x = np.cross(ref, t[0])
    x /= np.linalg.norm(x)
    xs = [x]
    for k in range(1, len(t)):
        x = xs[-1] - t[k] * (xs[-1] @ t[k])
        xs.append(x / np.linalg.norm(x))
    xs = np.array(xs)
    return t, xs, np.cross(t, xs)


def tube(path, rx, rz=None, disp=None, caps=(0.0, 0.0), twist=0.0, power=2.0):
    """Tube lisse le long de `path`. rx, rz : rayons (listes interpolées). caps : part de la longueur arrondie à chaque
    bout (0 = bout ouvert). disp(u, v) : relief ajouté au rayon, en mètres. power > 2 : section plus carrée."""
    path = np.asarray(path, float)
    rz = rx if rz is None else rz
    fine = spline(path, np.linspace(0, 1, 200))
    T, X, Z = frames(fine)

    def f(u, v):
        s, cap = v, np.ones_like(v)
        for q, w in ((v, caps[0]), (1 - v, caps[1])):
            if w > 0:
                cap = cap * np.sqrt(np.clip(1 - (1 - np.clip(q / w, 0, 1)) ** 2, 0, 1))
        k = np.clip(s, 0, 1) * 199
        i = np.minimum(k.astype(int), 198)
        g = (k - i)[..., None]
        P = fine[i] * (1 - g) + fine[i + 1] * g
        x = X[i] * (1 - g) + X[i + 1] * g
        z = Z[i] * (1 - g) + Z[i + 1] * g
        a = u * TAU + twist * s
        ax, az = np.cos(a), np.sin(a)
        if power != 2.0:
            n = (np.abs(ax) ** power + np.abs(az) ** power) ** (-1 / power)
            ax, az = ax * n, az * n
        r1 = spline(rx, s)[..., 0]
        r2 = spline(rz, s)[..., 0]
        d = disp(u, v) if disp else 0.0
        return P + (x * (ax * (r1 + d))[..., None] + z * (az * (r2 + d))[..., None]) * cap[..., None]
    return f


def rows(n, c0=0.0, c1=0.0):
    """Répartition des anneaux d'un tube, resserrés dans les bouts arrondis."""
    e0 = c0 * (1 - np.cos(np.linspace(0, math.pi / 2, 5)))[:-1] if c0 else np.zeros(0)
    e1 = 1 - c1 * (1 - np.cos(np.linspace(math.pi / 2, 0, 5)))[1:] if c1 else np.zeros(0)
    return np.concatenate([e0, np.linspace(c0, 1 - c1, n + 1), e1])


def rbox(center, size, basis=None, power=5.0):
    """Pavé très arrondi (superellipsoïde)."""
    c, h = np.asarray(center, float), np.asarray(size, float) / 2
    basis = np.eye(3) if basis is None else basis

    def f(u, v):
        a, b = u * TAU + math.pi / 4, (v - 0.5) * math.pi
        d = np.stack([np.cos(a) * np.cos(b), np.sin(b), np.sin(a) * np.cos(b)], -1)
        n = (np.abs(d) ** power).sum(-1) ** (-1 / power)
        return c + (d * n[..., None] * h) @ basis.T
    return f


def decal(surf, uc, vc, du, dv, height, power=5.0, sink=0.004):
    """Pièce cousue sur une nappe (poche, coudière) : épouse la surface, bords arrondis. v = 0 au centre."""
    def f(u, v):
        a = u * TAU
        rr = np.minimum(v * 1.25, 1.0)
        n = (np.abs(np.cos(a)) ** power + np.abs(np.sin(a)) ** power) ** (-1 / power)
        uu, vv = uc + du * np.cos(a) * n * rr, vc + dv * np.sin(a) * n * rr
        e = 1e-3
        P = surf(uu, vv)
        N = np.cross(surf(uu + e, vv) - surf(uu - e, vv), surf(uu, vv + e) - surf(uu, vv - e))
        N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-12)
        side = decal_side(surf, uc, vc)
        h = height * np.sqrt(np.clip(1 - np.clip((v - 0.66) / 0.34, 0, 1) ** 2, 0, 1)) - sink * smooth(0.9, 1.0, v)
        return P + N * (h * side)[..., None]
    return f


def decal_side(surf, uc, vc):
    e = 1e-3
    U, V = np.array([uc]), np.array([vc])
    N = np.cross(surf(U + e, V) - surf(U - e, V), surf(U, V + e) - surf(U, V - e))[0]
    ring = surf(np.linspace(0, 1, 24, endpoint=False), np.full(24, vc)).mean(0)
    return 1.0 if N @ (surf(U, V)[0] - ring) > 0 else -1.0


class Model:
    def __init__(self, name, palette_path):
        self.name = name
        self.bones = {}
        self.patches = []
        self.pal = {}
        self.detail = 1.0      # finesse générale des grilles
        for m in re.finditer(r"^(\w+) = Color\(([^)]*)\)", open(palette_path, encoding="utf-8").read(), re.M):
            self.pal[m[1]] = np.array([float(x) for x in m[2].split(",")[:3]])

    def bone(self, name, parent, offset, rotation=(0, 0, 0)):
        base = self.bones[parent]["origin"] if parent else np.zeros(3)
        self.bones[name] = {"parent": parent, "origin": base + np.asarray(offset, float), "rotation": rotation}
        return name

    def add(self, bone, name, f, nu, nv, color, closed=True, density=1.0, inside=None, mesh=None, us=None, vs=None,
            fixed=False, ao=1.0, hidden=False, share=None, px=None, own=False,
            grid=None, flat=False, place=None):
        """Ajoute une nappe. `inside` : point intérieur, pour orienter les faces d'une nappe ouverte."""
        if not fixed:
            nu = max(min(nu, 8), round(nu * self.detail))
            nv = max(min(nv, 5), round(nv * self.detail))
        gu = np.linspace(0, 1, nu + 1) if us is None else np.asarray(us)
        gv = np.linspace(0, 1, nv + 1) if vs is None else np.asarray(vs)
        nu, nv = len(gu) - 1, len(gv) - 1
        U, V = np.meshgrid(gu, gv)
        P = f(U, V)
        if closed:
            P[:, -1] = P[:, 0]
        self.patches.append({"bone": bone, "name": name, "mesh": mesh or name, "P": P, "U": U, "V": V, "closed": closed,
                             "color": color, "density": density, "inside": inside, "ao": ao if own or not share else 0.0, "hidden": hidden, "share": share, "px": px,
                             # Place de chaque ligne dans le dessin ; `grid` : grille de la nappe qui l'a peint (versions allégées).
                             # `flat` : dessin en (u, v) réels, indépendant de la grille (matières partagées).
                             # `place` : (place des colonnes, des lignes) dans le dessin, pour répéter une matière à l'échelle.
                             "flat": flat, "fu": place[0] if place else gu if flat else np.linspace(0, 1, nu + 1) if grid is None else np.interp(gu, grid[0], np.linspace(0, 1, len(grid[0]))),
                             "fv": place[1] if place else gv if flat else np.linspace(0, 1, nv + 1) if grid is None else np.interp(gv, grid[1], np.linspace(0, 1, len(grid[1])))})
        return gu, gv

    def add_raw(self, bone, name, verts, faces, uvs, color, share, px, mesh=None, hidden=False):
        """Maillage libre (feuilles, brins) : faces (m, 3 ou 4) et uvs (m, 3 ou 4, 2) de 0 à 1 dans le dessin partagé `share`."""
        self.patches.append({"bone": bone, "name": name, "mesh": mesh or name, "raw": (np.asarray(verts, float), faces, uvs), "color": color,
                             "density": 1.0, "inside": None, "ao": 0.0, "hidden": hidden, "share": share, "px": px})

    # --- Texture ---

    def _pack(self, size):
        dims = []
        first, slot = {}, []
        for p in self.patches:
            key = p["share"] or id(p)
            if key in first:
                slot.append(first[key])
                continue
            first[key] = len(dims)
            slot.append(len(dims))
            if p["px"]:
                dims.append(("px", tuple(max(8, round(q * size / 2048)) for q in p["px"])))
                continue
            P = p["P"]
            lu = np.linalg.norm(np.diff(P, axis=1), axis=-1).sum(1).max()
            lv = np.linalg.norm(np.diff(P, axis=0), axis=-1).sum(0).max()
            dims.append((max(lu, 1e-3) * p["density"], max(lv, 1e-3) * p["density"]))

        def layout(scale):
            rects = [b if a == "px" else (max(6, int(a * scale)), max(6, int(b * scale))) for a, b in dims]
            rects = [(min(w, size - 8), min(h, size - 8)) for w, h in rects]
            order = sorted(range(len(rects)), key=lambda i: -rects[i][1])
            out, x, y, row = [None] * len(rects), 2, 2, 0
            for i in order:
                w, h = rects[i]
                if x + w + 4 > size:
                    x, y, row = 2, y + row + 4, 0
                if y + h + 2 > size:
                    return None
                out[i] = (x, y, w, h)
                x += w + 4
                row = max(row, h)
            return out
        lo, hi = 50.0, 20000.0
        for _ in range(26):
            mid = (lo + hi) / 2
            lo, hi = (mid, hi) if layout(mid) else (lo, mid)
        self.scale = lo
        out = layout(lo)
        if out is None:
            area = sum(b[0] * b[1] for a, b in dims if a == "px")
            raise SystemExit(f"Texture trop petite : {area / size ** 2:.0%} pris par les dessins à taille fixe ({len(dims)} dessins).")
        return [out[i] for i in slot]

    def paint(self, size=2048):
        self.size = size
        self.rects = self._pack(size)
        img = np.zeros((size, size, 3))
        done = set()
        for p, (x, y, w, h) in zip(self.patches, self.rects):
            if p["share"] in done:
                continue
            if p["share"]:
                done.add(p["share"])
            pad = 2
            gx = (np.arange(-pad, w + pad) + 0.5) / w
            gy = (np.arange(-pad, h + pad) + 0.5) / h
            s, t = np.meshgrid(np.clip(gx, 0, 1), np.clip(gy, 0, 1))
            if "raw" in p or p.get("flat"):
                img[y - pad:y + h + pad, x - pad:x + w + pad] = np.clip(p["color"](s, 1 - t, np.stack([s, 1 - t, s * 0], -1)), 0, 1)
                continue
            P = p["P"]
            nv, nu = P.shape[0] - 1, P.shape[1] - 1
            a, b = s * nu, (1 - t) * nv
            i, j = np.minimum(a.astype(int), nu - 1), np.minimum(b.astype(int), nv - 1)
            fa, fb = a - i, b - j

            def lerp2(A):
                e = (...,) + (None,) * (A.ndim - 2)
                return (A[j, i] * (1 - fa[e]) + A[j, i + 1] * fa[e]) * (1 - fb[e]) + (A[j + 1, i] * (1 - fa[e]) + A[j + 1, i + 1] * fa[e]) * fb[e]
            col = p["color"](lerp2(p["U"]), lerp2(p["V"]), lerp2(P))
            img[y - pad:y + h + pad, x - pad:x + w + pad] = np.clip(col, 0, 1)
        self.image = img

    # --- Fichier Blockbench ---

    def save(self, path, shade=None):
        img = self.image
        if shade is not None:
            img = img.copy()
            shaded = set()
            for p, (x, y, w, h) in zip(self.patches, self.rects):
                if (x, y) in shaded:
                    continue
                shaded.add((x, y))
                box = np.s_[max(y - 2, 0):y + h + 2, max(x - 2, 0):x + w + 2]
                img[box] = img[box] * (1 - p["ao"] * (1 - shade[box]))
        buf = io.BytesIO()
        Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(buf, "PNG", optimize=True)
        self.png = buf.getvalue()
        uid = lambda k: str(uuid.uuid5(uuid.NAMESPACE_URL, self.name + k))
        meshes, count = {}, 0
        for p, (x, y, w, h) in zip(self.patches, self.rects):
            key = (p["bone"], p["mesh"])
            m = meshes.setdefault(key, {"v": {}, "f": {}, "n": 0, "hidden": p["hidden"]})
            if "raw" in p:
                V, F, T = p["raw"]
                base = m["n"]
                for k, q in enumerate(V):
                    m["v"]["%04x" % (base + k)] = [round(float(c) * UNIT, 4) for c in q]
                m["n"] += len(V)
                for q, t in zip(F, T):
                    ks = ["%04x" % (base + i) for i in q]
                    m["f"]["%06x" % count] = {"uv": {k: [round(x + w * float(a), 3), round(y + h * (1 - float(b)), 3)] for k, (a, b) in zip(ks, t)},
                                              "vertices": ks, "texture": 0}
                    count += 1
                continue
            P = p["P"]
            nv, nu = P.shape[0] - 1, P.shape[1] - 1
            ids = np.empty((nv + 1, nu + 1), object)
            for j in range(nv + 1):
                pole = np.ptp(P[j], axis=0).max() < 1e-6
                for i in range(nu + 1):
                    if (pole and i > 0) or (p["closed"] and i == nu):
                        ids[j, i] = ids[j, 0]
                        continue
                    k = "%04x" % m["n"]
                    m["n"] += 1
                    ids[j, i] = k
                    m["v"][k] = [round(float(c) * UNIT, 4) for c in P[j, i]]
            # Orientation : vers l'extérieur de chaque anneau, ou à l'opposé du point intérieur donné.
            a, b, c = P[:-1, :-1], P[:-1, 1:], P[1:, 1:]
            d = P[1:, :-1]
            N = np.cross(c - a, d - b)
            mid = (a + b + c + d) / 4
            ref = mid.mean(1, keepdims=True) if p["inside"] is None else np.asarray(p["inside"], float)
            flip = ((N * (mid - ref)).sum() < 0) != p.get("flip", False)
            for j in range(nv):
                for i in range(nu):
                    q = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]
                    if flip:
                        q.reverse()
                    vs, uv = [], {}
                    for jj, ii in q:
                        k = ids[jj, ii]
                        if k in uv:
                            continue
                        vs.append(k)
                        uv[k] = [round(x + w * float(p["fu"][ii]), 3), round(y + h * (1 - float(p["fv"][jj])), 3)]
                    if len(vs) < 3:
                        continue
                    m["f"]["%06x" % count] = {"uv": uv, "vertices": vs, "texture": 0}
                    count += 1
        elements, children = [], {b: [] for b in self.bones}
        self.triangles = 0
        for n, ((bone, name), m) in enumerate(meshes.items()):
            self.triangles += sum(len(f["vertices"]) - 2 for f in m["f"].values())
            u = uid("mesh" + bone + name)
            elements.append({"name": name, "color": n % 10, "origin": [round(float(c) * UNIT, 4) for c in self.bones[bone]["origin"]],
                             "rotation": [0, 0, 0], "shading": "smooth", "export": True, "visibility": not m["hidden"], "locked": False,
                             "render_order": "default", "allow_mirror_modeling": True, "vertices": m["v"], "faces": m["f"],
                             "type": "mesh", "uuid": u})
            children[bone].append(u)
        groups = [{"name": b, "uuid": uid("bone" + b), "origin": [round(float(c) * UNIT, 4) for c in d["origin"]],
                   "rotation": list(d["rotation"]), "color": 0, "export": True, "visibility": True, "isOpen": False}
                  for b, d in self.bones.items()]

        def node(b):
            return {"uuid": uid("bone" + b), "isOpen": self.bones[b]["parent"] is None,
                    "children": children[b] + [node(c) for c, d in self.bones.items() if d["parent"] == b]}
        doc = {"meta": {"format_version": "5.0", "model_format": "free", "box_uv": False}, "name": self.name, "model_identifier": "",
               "visible_box": [4, 4, 0], "variable_placeholders": "", "resolution": {"width": self.size, "height": self.size},
               "elements": elements, "groups": groups, "outliner": [node(b) for b, d in self.bones.items() if d["parent"] is None],
               "textures": [{"name": self.name + ".png", "id": "0", "uuid": uid("tex"), "width": self.size, "height": self.size,
                             "uv_width": self.size, "uv_height": self.size, "particle": False, "render_mode": "default",
                             "render_sides": "front", "wrap_mode": "limited", "visible": True, "internal": True, "saved": True,
                             "source": "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()}]}
        with open(path, "w", encoding="utf-8", newline="\n") as out:
            json.dump(doc, out, ensure_ascii=False, separators=(",", ":"))
        return len(elements), count
