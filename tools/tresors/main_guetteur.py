"""La main du Guetteur, dernier degré de chance : une patte d'ours aux doigts trop longs, avec un œil dans la paume.

Pièces articulées par le jeu (scripts/descent/watcher_hand.gd) : paume, trois phalanges (les mêmes pour tous les doigts), deux paupières,
un globe. Chaque phalange pousse vers +Y depuis son articulation ; la paume regarde -Z. Le poil est en mèches (`poils`), qui pendent vers le
poignet et cachent les articulations.
"""
import os
import sys

from assemblage import (F, HERE, TAU, Objet, Part, at, bell, blob, bois, box, cellules, chain, chair, corde, ell, fer, line, lueur, mix, noise, np, oeil, os_, rot, smax, smin, step, to, tone, unit, v3)

DARK = np.array([.105, .078, .062], F)
FINGERS = [(-.44, .47, .10), (-.155, .57, .02), (.150, .56, -.03), (.43, .44, -.12)]       # base et inclinaison ; recopié dans watcher_hand.gd
LENGTHS = (.56, .44, .36)


def _strand(q, s):
    r = q * F([1, .10, 1]) + .02 * noise(q, 4, 3)[..., None]; return .6 * noise(r, 70, s % 40, 3) + .4 * noise(r, 170, (s + 5) % 40, 2)


def poil(q, w, s, k):
    n = _strand(q, s); c = tone(DARK, 1 + .75 * n); return mix(c, DARK * 2.4, .35 * step(.05, .3, w)), .62, 0, 0


poil.h = lambda q, s, k: .012 * _strand(q, s)


def coussin(q, w, s, k):
    """Cuir des coussinets : noir, crevassé, et quelque chose de rouge au fond des crevasses."""
    e = cellules(q + .03 * noise(q, 7, 3, 2)[..., None], 13, s % 40)[1]; big = cellules(q, 4.2, (s + 9) % 40)[1]; c = tone(np.array([.085, .062, .060], F), 1 + .4 * noise(q, 9, s % 40, 3)); c = mix(c, np.array([.26, .19, .17], F), .45 * step(.03, .25, w)); crack = np.maximum(step(.10, .02, e), step(.08, .015, big)); c = mix(c, np.array([.42, .05, .03], F), .85 * crack); return c, .40, 0, .50 * step(.05, .01, big) + .12 * step(.05, .01, e)


coussin.h = lambda q, s, k: -.010 * step(.12, .02, cellules(q + .03 * noise(q, 7, 3, 2)[..., None], 13, s % 40)[1]) - .016 * step(.10, .015, cellules(q, 4.2, (s + 9) % 40)[1]) + .004 * noise(q, 40, 3, 2)


def griffe(q, w, s, k):
    r = q * F([1, .12, 1]); n = noise(r, 60, 5, 3); t = np.clip((q[:, 1] - .30) / .55, 0, 1); c = mix(tone(np.array([.055, .045, .042], F), 1 + .5 * n), np.array([.34, .28, .22], F), .6 * t); return mix(c, np.array([.45, .40, .33], F), .4 * step(.06, .3, w)), .28, 0, 0


griffe.h = lambda q, s, k: .004 * noise(q * F([1, .12, 1]), 60, 5, 3)


def little_eye(c, r, seed, tilt=0.0):
    """Petit œil enfoncé dans la peau, sous ses plis."""
    M = at(*c) @ rot("z", tilt); lid = lambda p: smax(ell(p, (0, 0, 0), (r * 1.75, r * 1.25, r * 1.0)), .9 * r * (1 - np.hypot(p[..., 0] / (r * 1.25), p[..., 1] / (r * .62))) * (p[..., 2] < 0) - r * .02, r * .2)
    return [blob(lambda p: np.linalg.norm(p, axis=-1) - r, oeil, (-r * 1.1,) * 3, (r * 1.1,) * 3, M @ at(0, 0, -r * .12), seed, r=.75, slit=2.6), blob(lid, chair, (-r * 1.9, -r * 1.5, -r * 1.2), (r * 1.9, r * 1.5, r * 1.2), M, seed + 1, col=(.13, .075, .07))]


def hook(c, s, seed):
    c = np.array(c); return [line([c, c + (.0, -.05 * s, -.03 * s), c + (.05 * s, -.09 * s, -.035 * s), c + (.09 * s, -.05 * s, -.03 * s), c + (.08 * s, .0, -.02 * s)], [.009 * s, .010 * s, .010 * s, .008 * s, .002], fer, seed), line([c, c + (-.03, .16, -.03), c + (.02, .32, .0)], .0055, corde, seed + 1)]


def paume():
    def flesh(p):
        d = ell(p, (0, .02, .02), (.60, .60, .215)); d = smin(d, ell(p, (0, -.45, .05), (.46, .40, .23)), .14); d = smin(d, chain(p, [(0, -.55, .06), (.02, -1.15, .10), (.0, -1.75, .14)], [.36, .345, .40]), .16); d = smin(d, ell(p, (-.52, -.18, -.02), (.22, .26, .19)), .12)
        for x, y, _ in FINGERS:
            d = smin(d, chain(p, [(x * .6, .12, .05), (x, y - .02, .0)], [.17, .150]), .08)
        d = smin(d, chain(p, [(-.50, -.14, 0), (-.68, -.02, -.02)], [.18, .15]), .08); return smax(d, -(np.linalg.norm(p - v3(0, -.02, -.135), axis=-1) - .285), .04) + .02 * noise(p, 4, 3, 3)
    def rim(p):                                                                 # bourrelet autour de l'œil
        q = p - v3(0, -.02, -.155); r = np.hypot(q[..., 0], q[..., 1] * 1.08); a = np.arctan2(q[..., 1], q[..., 0]); return np.hypot(r - .335 - .018 * np.sin(a * 3 + 1), q[..., 2] * .9) - .080 - .012 * np.sin(a * 17 + r * 30)
    pads = [((x * 1.02, y - .10, -.15), (.135, .115, .085)) for x, y, _ in FINGERS] + [((.02, -.52, -.17), (.33, .17, .10)), ((-.56, -.16, -.15), (.15, .17, .09)), ((.40, -.12, -.17), (.13, .20, .08))]
    ps = [blob(flesh, poil, (-.95, -2.0, -.45), (.75, .85, .55), None, 1), blob(rim, coussin, (-.5, -.5, -.30), (.5, .46, -.02), None, 2)] + [blob(lambda p, r=r: ell(p, (0, 0, 0), r) - .010 * noise(p, 9, 3, 2), coussin, tuple(-x * 1.15 for x in r), tuple(x * 1.15 for x in r), at(*c), 3 + i) for i, (c, r) in enumerate(pads)]
    for i, (c, r, t) in enumerate((((-.36, .27, -.215), .038, .4), ((.33, .24, -.225), .046, -.5), ((-.20, -.40, -.235), .034, .2), ((.22, -.37, -.245), .040, -.2), ((.02, -.66, -.275), .050, 0), ((-.44, -.06, -.245), .032, 1.0), ((.44, -.02, -.245), .030, 1.3), ((.0, .37, -.235), .036, .1))):
        ps += little_eye(c, r, 20 + i * 2, t)
    ps += hook((-.12, .40, -.24), 1.5, 50) + hook((.30, -.52, -.27), 1.7, 52) + hook((-.62, -.10, -.22), 1.3, 54); ps += [line([(-.42, -.62, -.10), (-.15, -.70, -.33), (.20, -.66, -.33), (.42, -.60, -.08), (.40, -.66, .25), (0, -.74, .42), (-.40, -.70, .28), (-.42, -.62, -.10)], .022, corde, 60), line([(.20, -.66, -.33), (.24, -.95, -.36), (.18, -1.2, -.32)], .016, corde, 61)]
    return Objet("main_paume", ps, (0, 0, 0), .16, 12000, .0125)


def phalange(k):
    L = LENGTHS[k]; r0, r1 = ((.150, .118), (.122, .100), (.104, .080))[k]
    def bone(p):
        d = chain(p, [(0, 0, 0), (0, L * .5, .012), (0, L, 0)], [r0, r0 * .80, r1 * 1.05]); d = smin(d, ell(p, (0, L * .98, .03), (r1 * 1.12, r1 * .8, r1 * 1.05)), .04); d = d - .012 * np.maximum(np.cos(np.arctan2(p[..., 0], p[..., 2]) * 3), 0) * step(.0, .1, p[..., 2]); return d + .012 * noise(p, 7, 3 + k, 3)
    ps = [blob(bone, poil, (-.22, -.2, -.22), (.22, L + .16, .22), None, 1 + k)]
    ps.append(blob(lambda p: ell(p, (0, 0, 0), (r0 * .82, L * .36, r0 * .50)) - .008 * noise(p, 12, 3, 2), coussin, (-r0, -L * .42, -r0 * .7), (r0, L * .42, r0 * .7), at(0, L * .50, -r0 * .72), 10 + k))
    ps += little_eye((0.0, L * (.52, .50, .40)[k], -r0 * 1.16), (.040, .034, .030)[k], 20 + k * 2, (.2, -.3, .1)[k])
    if k == 1:
        ps += [line([(-.12, .10, -.06), (0, .13, -.14), (.12, .11, -.05), (.10, .14, .09), (-.10, .10, .10), (-.12, .10, -.06)], .013, corde, 30), line([(.12, .11, -.05), (.19, .0, -.10), (.17, -.20, -.12)], .010, corde, 31)] + hook((.06, .32, -.13), 1.2, 32)
    if k == 2:
        ps += [Part(lambda p: chain(p, np.array([(0, 0, 0), (0, .16, -.010), (0, .33, -.060), (0, .47, -.150), (0, .55, -.255)], F), np.array([.078, .066, .046, .024, .003], F)) - .006 * np.abs(p[..., 0] * 0), griffe, (-.12, -.10, -.33), (.12, .60, .12), at(0, L * .92, 0), 40), blob(lambda p: ell(p, (0, 0, 0), (.110, .075, .105)) - .010 * noise(p, 14, 4, 2), coussin, (-.14, -.1, -.14), (.14, .1, .14), at(0, L * .93, .01), 41)] + hook((-.05, .20, -.10), 1.0, 42)
    return Objet(f"main_phalange_{k}", ps, (0, 0, 0), .10, (4200, 4200, 5200)[k], .0085)


def paupiere(up):
    s = 1 if up else -1
    def shell(p):
        r = np.linalg.norm(p, axis=-1); d = np.maximum(np.abs(r - .272) - .022, -p[..., 1] * s + .004 * np.sin(p[..., 0] * 60)); return np.maximum(d, p[..., 2] - .06) - .007 * np.abs(np.sin(np.arctan2(p[..., 1] * s, -p[..., 2]) * 13 + p[..., 0] * 3)) + .004 * noise(p, 14, 3, 2)
    ps = [blob(shell, chair, (-.32, -.04 if up else -.32, -.32), (.32, .32 if up else .04, .10), None, 1, col=(.19, .085, .080))]
    for i in range(13):
        a = np.pi * (i + .5) / 13; x = .275 * np.cos(a); z = -np.sqrt(max(.285**2 - x * x, 0)); c = np.array((x, s * .004, z)); ps.append(line([c, c + (x * .08, s * .030, -.045), c + (x * .20, s * (.085 if up else .05), -.075)], [.011, .008, .002], griffe, 10 + i))
    return Objet("main_paupiere_" + ("h" if up else "b"), ps, (0, 0, 0), .04, 2600, .0065)


def globe():
    return Objet("main_globe", [blob(lambda p: np.linalg.norm(p, axis=-1) - .245 - .012 * np.exp(-((np.hypot(p[..., 0], p[..., 1]) / .11) ** 2)) * (p[..., 2] < 0), oeil, (-.27,) * 3, (.27,) * 3, None, 1, r=.60, slit=3.8, col=(.95, .10, .03))], (0, 0, 0), 0.0, 2600, .0065)


OBJETS = {o.name: o for o in [paume()] + [phalange(k) for k in range(3)] + [paupiere(True), paupiere(False), globe()]}


# --- Poil --------------------------------------------------------------------------------------------------------

def poils(dest):
    """Mèches de chaque pièce : elles lisent l'image des mèches du pêcheur (assets/models/pecheur/poils.webp)."""
    sys.path.insert(0, os.path.join(os.path.dirname(HERE), "pecheur")); import poils as P; from atelier import tangents
    rng = np.random.default_rng(77); out = {}
    for name, n, long in (("main_paume", 900, .36), ("main_phalange_0", 190, .30), ("main_phalange_1", 160, .26), ("main_phalange_2", 120, .20)):
        o = OBJETS[name]; L = P.Locks(); fur = o.parts[0]; lo, hi = fur.lo, fur.hi; made = 0; tries = 0
        while made < n and tries < n * 30:
            m = 400; tries += m; q = rng.uniform(lo, hi, (m, 3)).astype(F); d = fur.d(q); g = P.grad(fur.f, q); q = q - g * d[:, None]; ok = (np.abs(fur.d(q)) < .02) & (o.sdf(q) > -.012); g = P.grad(fur.f, q); front = g[:, 2] < -.55
            for c, nn in zip(q[ok & ~front], g[ok & ~front]):
                if made >= n:
                    break
                y = c[1]; keep = 1.0 if name != "main_paume" else np.clip(1.2 - .25 * max(-y - .8, 0), .3, 1)
                if rng.random() > keep or (name != "main_paume" and y > LENGTHS[int(name[-1])] * 1.02):
                    continue
                made += 1; l = long * rng.uniform(.6, 1.35); way = unit(np.array((nn[0] * .35, -1.0, nn[2] * .35)) + rng.normal(0, .12, 3)); path, N = P.grow(fur.f, c.astype(F), way, l, 6, .010, .22, .16); col = DARK * rng.uniform(1.3, 3.1) * np.array((1.0, .96, .92)); L.ribbon(path, N, .060 * rng.uniform(.8, 1.3), rng.integers(0, 5), col, "bassin", dark=.40, hollow=.25, tip=.5)
        p, nn, uv, t, c = (np.concatenate(x) for x in (L.p, L.n, L.uv, L.t, L.c)); out[name] = (p.astype(F), nn.astype(F), tangents(p, nn, uv, t), uv.astype(F), c.astype(F), t); print(name, len(t), "triangles de poil", flush=True)
    write_many(os.path.join(dest, "main_poils.glb"), out)


def write_many(path, meshes):
    import json
    import struct
    blob_, views, accs, nodes, ms = bytearray(), [], [], [], []
    for i, (name, (p, n, tg, uv, c, t)) in enumerate(meshes.items()):
        base = len(accs)
        for a, kind, target, comp in ((p, "VEC3", 34962, 5126), (n, "VEC3", 34962, 5126), (tg, "VEC4", 34962, 5126), (uv, "VEC2", 34962, 5126), (c, "VEC4", 34962, 5126), (t.astype(np.uint32).ravel(), "SCALAR", 34963, 5125)):
            a = a.astype(F) if comp == 5126 else a; views.append({"buffer": 0, "byteOffset": len(blob_), "byteLength": a.nbytes, "target": target}); blob_.extend(a.tobytes()); d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
            if len(accs) == base:
                d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
            accs.append(d)
        ms.append({"name": name, "primitives": [{"attributes": {"POSITION": base, "NORMAL": base + 1, "TANGENT": base + 2, "TEXCOORD_0": base + 3, "COLOR_0": base + 4}, "indices": base + 5}]}); nodes.append({"name": "maille_" + name, "mesh": i})
    doc = {"asset": {"version": "2.0", "generator": "tools/tresors"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob_)}], "meshes": ms}; j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob_)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob_), b"BIN\0") + blob_)
