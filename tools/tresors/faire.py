"""Fabrique les choses arrachées au fond.

  python tools/tresors/faire.py [nom ...] [--vers dossier] [--brouillon]
Sans nom : tout. Quatre à la fois. Demande numpy, opencv et Blender (variable BLENDER). Écrit dans assets/models/tresors/.
"""
import json
import os
import struct
import subprocess
import sys
import time
from multiprocessing import Pool

import numpy as np

from assemblage import F, HERE, ROOT, TAU  # noqa: F401
from atelier import Brush, cv2, load_vdb, raster, spill, tangents, unit

BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe")


def catalogue():
    import choses_etang
    import choses_riviere
    import main_guetteur
    return {**choses_etang.OBJETS, **choses_riviere.OBJETS, **main_guetteur.OBJETS}


def volume(o, coarse):
    """Maillage par blocs : seuls ceux que traverse la peau sont calculés finement."""
    import openvdb
    s = o.solid; c = s.cell * coarse; n = [int(np.ceil((s.hi[i] - s.lo[i]) / c)) + 1 for i in range(3)]; B = 8; nb = [int(np.ceil(k / B)) for k in n]; g = [s.lo[i] + (np.arange(nb[i]) * B + B / 2) * c for i in range(3)]
    mid = np.stack(np.meshgrid(*g, indexing="ij"), -1).astype(F).reshape(-1, 3); far = np.concatenate([s.sdf(mid[i:i + 60000]) for i in range(0, len(mid), 60000)]); near = np.nonzero(np.abs(far) < B * c * .95 + .012)[0]; D = np.repeat(np.repeat(np.repeat(np.clip(far.reshape(nb), -c * 3, c * 3), B, 0), B, 1), B, 2).astype(F); off = np.stack(np.meshgrid(*[np.arange(B)] * 3, indexing="ij"), -1).reshape(-1, 3)
    ix = np.stack(np.unravel_index(near, nb), -1) * B
    for i in range(0, len(ix), 160):
        q = ix[i:i + 160, None] + off[None]; d = s.sdf((s.lo + q.reshape(-1, 3) * c).astype(F)); q = q.reshape(-1, 3); D[q[:, 0], q[:, 1], q[:, 2]] = np.clip(d, -c * 3, c * 3)
    v = openvdb.FloatGrid(c * 3); v.copyFromArray(D); P, tri, quad = v.convertToPolygons(isovalue=0.0, adaptivity=0.0); P = (s.lo + P * c).astype(F); f = np.concatenate([tri.reshape(-1, 3), quad[:, [0, 1, 2]], quad[:, [0, 2, 3]]]).astype(np.int64)
    nn = s.normal(P); q = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]]); return P, (f[:, ::-1] if (q * nn[f[:, 0]]).sum() < 0 else f)


def creux(s, pos, nn):
    """Lumière reçue (0 à 1), lue dans la sculpture. Elle classe les faces qui se partagent une place dans la texture."""
    occ = np.zeros(len(pos), F)
    for h, k in ((.02, .30), (.06, .30), (.14, .25), (.28, .15)):
        q = (pos + nn * h).astype(F); d = np.concatenate([s.sdf(q[i:i + 60000]) for i in range(0, len(q), 60000)]); occ += k * np.clip(1 - d / (h * .8), 0, 1)
    return 1 - occ


def write(path, p, n, tg, uv, t, hook):
    blob, views, accs = bytearray(), [], []
    for a, kind, target, comp in ((p, "VEC3", 34962, 5126), (n, "VEC3", 34962, 5126), (tg, "VEC4", 34962, 5126), (uv, "VEC2", 34962, 5126), (t.astype(np.uint32).ravel(), "SCALAR", 34963, 5125)):
        a = a.astype(F) if comp == 5126 else a; views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target}); blob.extend(a.tobytes()); d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if not accs:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        accs.append(d)
    doc = {"asset": {"version": "2.0", "generator": "tools/tresors"}, "scene": 0, "scenes": [{"nodes": [0, 1]}], "nodes": [{"name": "maille", "mesh": 0}, {"name": "prise", "translation": [float(x) for x in hook]}], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}], "meshes": [{"name": "maille", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TANGENT": 2, "TEXCOORD_0": 3}, "indices": 4}]}]}
    j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def one(job):
    name, dest, draft = job; t0 = time.time(); cv2.setNumThreads(1); load_vdb(); o = catalogue()[name]; s = o.solid; size = 512 if draft else 1024; P, f = volume(o, 1.5 if draft else 1.0); a, b = (os.path.join(dest, f"_{name}_{k}.npz") for k in "ab"); np.savez(a, count=1, v0=P, f0=f, target0=s.tris, dens0=1.0, grp0="o", name0=name)
    r = subprocess.run([BLENDER, "-b", "--factory-startup", "-P", os.path.join(os.path.dirname(HERE), "pecheur", "deplier.py"), "--", a, b, "8" if draft else "19"], capture_output=True, text=True, encoding="utf-8", errors="replace", env={**os.environ, "AO_DISTANCE": "0.30"})
    if not os.path.exists(b):
        return f"{name} : Blender a échoué\n{r.stdout[-1500:]}{r.stderr[-1500:]}"
    with np.load(b) as z:
        P, T, UV, ao = z["p_o"], z["t_o"].astype(np.int64), z["uv_o"], z["ao_o"]
    P = s.snap(P, 2)[0]; N = s.normal(P, s.cell); key = np.concatenate([T.reshape(-1, 1), np.round(UV.reshape(-1, 2) * 65536).astype(np.int64)], 1); _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True); vi = T.ravel()[first]; p, n, uv, t = P[vi], N[vi], UV.reshape(-1, 2)[first], back.reshape(-1, 3); tg = tangents(p, n, uv, t)
    # Le dépliage superpose parfois une face cachée et une face visible : la plus exposée est peinte en dernier.
    t = t[np.argsort(creux(s, p[t].mean(1), unit(n[t].mean(1))), kind="stable")]
    ys, xs, tri, L = raster(uv[t], None, size); l = np.concatenate([1 - L.sum(1, keepdims=True), L], 1).astype(F); pos = np.einsum("ij,ijk->ik", l, p[t[tri]]).astype(F); out = []
    for i in range(0, len(pos), 60000):
        c = Brush(s, pos[i:i + 60000], None, None); s.paint(c); nn = np.where((c.normal * c.N).sum(-1, keepdims=True) < .05, c.N, c.normal); out.append(np.concatenate([np.clip(c.col, 0, 1), nn, np.clip(np.stack([c.rough, c.metal, c.glow], -1), 0, 1)], 1))
    q = np.concatenate(out); nn = unit(np.einsum("ij,ijk->ik", l, n[t[tri]])); tt = np.einsum("ij,ijk->ik", l, tg[t[tri]][..., :3]); bb = np.cross(nn, tt) * tg[t[tri], 3][:, :1]; g = q[:, 3:6]; tn = unit(np.stack([(g * unit(tt)).sum(-1), (g * unit(bb)).sum(-1), np.maximum((g * nn).sum(-1), .12)], -1)); ao = np.clip(cv2.resize(cv2.GaussianBlur(ao, (0, 0), 1.2), (size, size), interpolation=cv2.INTER_CUBIC)[ys, xs], 0, 1); ao = np.maximum(ao, .75 * creux(s, pos, nn))
    done = np.zeros((size, size), np.uint8); done[ys, xs] = 1

    def sheet(v):
        im = np.zeros((size, size, v.shape[1]), F); im[ys, xs] = v; return spill(im, done)
    w = lambda x: np.round(np.clip(x, 0, 1) * 255).astype(np.uint8); path = os.path.join(dest, name); dark = np.maximum(.30 + .70 * ao, np.minimum(q[:, 8], 1))
    cv2.imwrite(path + ".webp", w(sheet(q[:, :3] * dark[:, None]))[..., ::-1], [cv2.IMWRITE_WEBP_QUALITY, 90]); cv2.imwrite(path + "_n.webp", w(sheet(tn * .5 + .5))[..., ::-1], [cv2.IMWRITE_WEBP_QUALITY, 90]); m = sheet(np.concatenate([q[:, 6:8], ao[:, None], q[:, 8:9]], 1)); cv2.imwrite(path + "_m.webp", w(cv2.resize(m, (size // 2, size // 2), interpolation=cv2.INTER_AREA))[..., [2, 1, 0, 3]], [cv2.IMWRITE_WEBP_QUALITY, 90])
    write(path + ".glb", p, n, tg, uv, t, o.hook); os.remove(a); os.remove(b); return f"{name} : {len(t)} triangles, {time.time() - t0:.0f} s"


def main(a):
    draft = "--brouillon" in a; dest = a[a.index("--vers") + 1] if "--vers" in a else os.path.join(ROOT, "assets", "models", "tresors"); names = [x for i, x in enumerate(a) if not x.startswith("--") and (i == 0 or a[i - 1] != "--vers")] or list(catalogue()); os.makedirs(dest, exist_ok=True)
    with Pool(min(5, len(names))) as pool:
        for line in pool.imap_unordered(one, [(n, dest, draft) for n in names]):
            print(line, flush=True)


if __name__ == "__main__":
    main(sys.argv[1:])
