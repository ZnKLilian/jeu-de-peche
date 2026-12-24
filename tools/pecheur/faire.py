"""Fabrique le pêcheur : volumes, dépliage, peinture, modèle du jeu.

  python tools/pecheur/faire.py [--vers <dossier>] [--brouillon] [--seulement <pièce,pièce>]
Demande numpy, opencv et Blender (variable BLENDER). Sans --vers, écrit dans assets/models/pecheur/.
"""
import importlib
import os
import subprocess
import sys
import time
from multiprocessing import Pool

import numpy as np

from atelier import BONES, F, HERE, ROOT, Brush, Sheet, Solid, cv2, load_vdb, raster, spill, tangents, to, unit, weigh, write_glb

BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe")
MODULES = ("corps", "tete", "mains", "accessoires", "poils")
SIZE = {"corps": 3072, "tete": 2048, "verre": 64}
BLOCK = 120000
_P = []


def everything(only=()):
    out = []
    for m in MODULES:
        if os.path.exists(os.path.join(HERE, m + ".py")) and m != "poils":
            out += importlib.import_module(m).pieces()
    return [p for p in out if not only or any(p.name.startswith(o) for o in only)]


def start(only):
    cv2.setNumThreads(1); _P[:] = everything(only)


def build_mesh(job):
    i, coarse = job; load_vdb(); p = _P[i]; P, f, uv = p.mesh(coarse); return i, P, f, uv, getattr(p, "flip", False)


def paint_block(job):
    i, P, u, v, flip = job; p = _P[i]; p.flip = flip; c = Brush(p, P, u, v); p.paint(c); R = p.frame[:3, :3].astype(F)
    n = np.where((c.normal * c.N).sum(-1, keepdims=True) < .05, c.N, c.normal)
    return np.clip(c.col, 0, 1).astype(F), (n @ R.T).astype(F), np.stack([np.clip(c.rough, .05, 1), np.clip(c.metal, 0, 1), np.clip(c.cloth, 0, 1), np.clip(c.skin, 0, 1)], -1).astype(F)


def main(a):
    draft = "--brouillon" in a; dest = a[a.index("--vers") + 1] if "--vers" in a else os.path.join(ROOT, "assets", "models", "pecheur"); only = tuple(a[a.index("--seulement") + 1].split(",")) if "--seulement" in a else ()
    os.makedirs(dest, exist_ok=True); t0 = time.time(); start(only); say = lambda *x: print(f"[{time.time() - t0:5.0f} s]", *x, flush=True)
    with Pool(8, start, (only,)) as pool:
        data = {"count": len(_P)}; flips = {}
        for i, P, f, uv, flip in pool.imap_unordered(build_mesh, [(i, 1.35 if draft else 1.0) for i in range(len(_P))]):
            p = _P[i]; flips[i] = flip; data[f"v{i}"] = to(p.frame, P); data[f"f{i}"] = f; data[f"target{i}"] = getattr(p, "tris", 0); data[f"dens{i}"] = p.density; data[f"grp{i}"] = p.group; data[f"name{i}"] = p.name
            if getattr(p, "keep", None):
                data[f"keep{i}"] = p.keep(P)
            if uv is not None:
                data[f"uv{i}"] = uv
        say("volumes"); a_, b_ = os.path.join(dest, "_a.npz"), os.path.join(dest, "_b.npz"); np.savez(a_, **data)
        r = subprocess.run([BLENDER, "-b", "--factory-startup", "-P", os.path.join(HERE, "deplier.py"), "--", a_, b_, "6" if draft else "64"], capture_output=True, text=True, encoding="utf-8", errors="replace")
        if not os.path.exists(b_) or "Traceback" in r.stdout + r.stderr:
            print(r.stdout[-3000:], r.stderr[-3000:]); raise SystemExit("Blender a échoué")
        for l in r.stdout.splitlines():
            if l.startswith("texture") or (l.startswith("piece") and not draft):
                say(l)
        B = dict(np.load(b_)); meshes = {}
        for grp in [g for g in SIZE if f"p_{g}" in B]:
            size = SIZE[grp] // (4 if draft and grp != "verre" else 1); P, T, UV, PC = B["p_" + grp], B["t_" + grp].astype(np.int64), B["uv_" + grp], B["pc_" + grp]
            # Sommets de Blender : ramenés sur la forme exacte, puis dédoublés aux coutures de la texture.
            who = np.zeros(len(P), int); who[T.ravel()] = np.repeat(PC, 3); N = np.zeros_like(P); W = np.zeros((len(P), len(BONES)), F)
            for i in np.unique(PC):
                p = _P[i]; m = who == i; q = to(p.inv, P[m])
                if isinstance(p, Solid):
                    q = p.snap(q, 2)[0]; n = p.normal(q, p.cell * .8); P[m] = to(p.frame, q); N[m] = n @ p.frame[:3, :3].T.astype(F)
                W[m] = weigh(p, P[m])
            fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); G = np.zeros_like(P, dtype=float)
            for k in range(3):
                for x in range(3):
                    G[:, x] += np.bincount(T[:, k], fn[:, x], len(P))
            sheet = np.array([isinstance(_P[i], Sheet) for i in range(len(_P))])[who]; N = np.where(sheet[:, None], unit(G + 1e-15), N).astype(F)
            key = np.concatenate([T.reshape(-1, 1), np.round(UV.reshape(-1, 2) * 65536).astype(np.int64)], 1); _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
            vi = T.ravel()[first]; p2, n2, w2, uv2, t2 = P[vi], N[vi], W[vi], UV.reshape(-1, 2)[first], back.reshape(-1, 3); tg = tangents(p2, n2, uv2, t2)
            say(grp, len(p2), "sommets", len(t2), "triangles"); ys, xs, tri, L = raster(uv2[t2], None, size); say("points", len(ys)); l = np.concatenate([1 - L.sum(1, keepdims=True), L], 1).astype(F)
            pos = np.einsum("ij,ijk->ik", l, p2[t2[tri]]); pid = PC[tri]; raw = {}
            for i in np.unique(PC):
                if isinstance(_P[i], Sheet):                     # coordonnées propres de la nappe, retrouvées par ses sommets
                    p = _P[i]; U, V = np.meshgrid(p.us, p.vs, indexing="ij"); raw[i] = np.stack([U.ravel(), V.ravel()], -1).astype(F)
            base = {i: np.nonzero(who == i)[0].min() for i in raw}; uvs = np.zeros((len(ys), 2), F)
            for i in raw:
                m = pid == i; loc = T[tri[m]] - base[i]; uvs[m] = np.clip(np.einsum("ij,ijk->ik", l[m], raw[i][loc]), raw[i].min(0), raw[i].max(0))
            jobs, spots = [], []
            for i in np.unique(pid):
                idx = np.nonzero(pid == i)[0]; q = to(_P[i].inv, pos[idx])
                for s in range(0, len(idx), BLOCK):
                    jobs.append((int(i), q[s:s + BLOCK], uvs[idx[s:s + BLOCK], 0], uvs[idx[s:s + BLOCK], 1], flips[i])); spots.append(idx[s:s + BLOCK])
            col, nrm, mat = np.zeros((len(ys), 3), F), np.zeros((len(ys), 3), F), np.zeros((len(ys), 4), F)
            for idx, (c, n, m) in zip(spots, pool.imap(paint_block, jobs)):
                col[idx], nrm[idx], mat[idx] = c, n, m
            say("peinture", len(jobs), "blocs")
            nn = unit(np.einsum("ij,ijk->ik", l, n2[t2[tri]])); tt = np.einsum("ij,ijk->ik", l, tg[t2[tri]][..., :3]); sg = tg[t2[tri[:]], 3][:, 0]; bb = np.cross(nn, tt) * sg[:, None]
            tn = np.stack([(nrm * unit(tt)).sum(-1), (nrm * unit(bb)).sum(-1), np.maximum((nrm * nn).sum(-1), .12)], -1); tn = unit(tn)
            ao = B["ao_" + grp] if f"ao_{grp}" in B else np.ones((8, 8), F); ao = cv2.resize(cv2.GaussianBlur(ao, (0, 0), 1.0), (size, size), interpolation=cv2.INTER_CUBIC)[ys, xs]; ao = np.clip(ao, 0, 1) ** .9
            done = np.zeros((size, size), np.uint8); done[ys, xs] = 1
            def sheet_of(vals, ch):
                im = np.zeros((size, size, ch), F); im[ys, xs] = vals; return spill(im, done)
            A = sheet_of(col * (.45 + .55 * ao)[:, None], 3); Nm = sheet_of(tn * .5 + .5, 3); M = sheet_of(np.stack([mat[:, 0], mat[:, 1], ao], -1), 3); K = sheet_of(np.stack([mat[:, 2], mat[:, 3]], -1), 2)
            b = lambda x: np.round(np.clip(x, 0, 1) * 255).astype(np.uint8); half = lambda x: cv2.resize(x, (size // 2, size // 2), interpolation=cv2.INTER_AREA); path = os.path.join(dest, grp)
            if grp == "verre":                               # le jeu lui donne sa matière
                meshes[grp] = (p2, n2, tg, uv2, w2, t2, None); continue
            cv2.imwrite(path + ".webp", b(A)[..., ::-1], [cv2.IMWRITE_WEBP_QUALITY, 92]); cv2.imwrite(path + "_n.webp", b(Nm)[..., ::-1], [cv2.IMWRITE_WEBP_QUALITY, 92])
            # r rugosité, g métal, b ombres de contact ; laine et peau partagent le canal alpha : 0-0,5 étoffe, 0,5-1 peau.
            al = np.where(K[..., 1:] > .05, .5 + .5 * K[..., 1:], .49 * K[..., :1]); m4 = half(np.concatenate([M, al], -1)); cv2.imwrite(path + "_m.webp", b(m4)[..., [2, 1, 0, 3]], [cv2.IMWRITE_WEBP_QUALITY, 92])
            meshes[grp] = (p2, n2, tg, uv2, w2, t2, None); say("images", grp)
        if os.path.exists(os.path.join(HERE, "poils.py")) and (not only or "poils" in only):
            h = importlib.import_module("poils"); meshes["poils"] = h.build(dest, draft); say("poils", len(meshes["poils"][5]), "triangles")
    write_glb(os.path.join(dest, "pecheur.glb"), meshes); say("total", sum(len(m[5]) for m in meshes.values()), "triangles")
    for f in (a_, b_):
        os.remove(f)


if __name__ == "__main__":
    main(sys.argv[1:])
