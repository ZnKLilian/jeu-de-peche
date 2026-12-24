"""Zone 1 de l'Étang, Les Roseaux : un vrai bord d'étang vu en coupe. Écrit assets/models/descente/roseaux.glb et .json.

  "C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" tools/descente/roseaux.py

Le lieu : à gauche, une berge haute que le saule tient par ses racines, les pieds dans l'eau ; à droite, une berge plus basse avec les pieux du
ponton et une barque amarrée ; au fond, l'étang continue. Tout descend par terrasses vers un trou, là où va la ligne.
Sur la première terrasse, la lumière : roseaux, nénuphars. Sur la seconde, l'ombre : herbes longues, moules, branches
tombées. Rien ne flotte et tout pousse vers la surface.
"""
import inspect
import os
import sys
import time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from atelier import F, Place, Shape, Volume, lattice, noise, ramp, rgb, rock, seen, smax, smin, spline, step, tube, unit  # noqa: E402
from kit import curtain, dead_leaf, leaf_colors, lettuce, mussel, potamot, ribbons, snail, typha  # noqa: E402

SURFACE = 2.6
R = np.random.default_rng(41)
T0 = time.time()
# Terrasses, par côté : bords du trou, de la terrasse haute et de la berge (m depuis l'axe), hauteurs.
LEFT = (3.5, 4.7, 6.7, -7.2, -2.7)
RIGHT = (3.8, 5.6, 9.0, -8.1, -4.2)
BACK = (4.8, 8.6, 60.0, -7.7, -4.9)


def log(*a):
    print("%5.1f s" % (time.time() - T0), *a, flush=True)


def sides(p):
    """Distance au trou, et part de chaque côté."""
    x, z = p[..., 0], p[..., 2]
    flat = np.stack([x, 0 * x, z], -1)
    dx = x / 1.15 + 0.75 * noise(flat, 0.17, 1); back = np.maximum(-1.5 - z + 0.6 * noise(flat, 0.2, 2), 0)
    rho = np.hypot(dx, back) + 1e-4
    b = (back / rho) ** 2; s = 1 - b; l = step(-0.8, 0.8, -dx)
    return rho, s * l, s * (1 - l), b


def ground(p):
    y = p[..., 1]; flat = p * np.array([1, 0, 1], F)
    rho, l, r, b = sides(p)
    e1, e2, e3, h1, h2 = (l * LEFT[i] + r * RIGHT[i] + b * BACK[i] for i in range(5))
    rho = rho + 0.34 * noise(p, 0.5, 3, 3) + 0.07 * noise(p, 2.1, 4, 2)
    bed = y * 1.15 + 0.22 * noise(p, 0.45, 5, 2); k = np.floor(bed); f = bed - k     # lits de terre : chacun avance ou recule, le haut usé
    jut = noise(np.stack([k * 3.7, flat[..., 0] * 0.25, flat[..., 2] * 0.25], -1), 1.0, 6)
    rho = rho + (0.30 * jut + 0.10) * step(0.0, 0.16, f) * step(1.0, 0.72, f) - 0.10
    bump = 0.30 * noise(flat, 0.42, 7, 2) + 0.07 * noise(flat, 1.7, 8)
    hang = 0.55 + 0.5 * noise(flat, 0.33, 9)

    def shelf(h, low, e, slope):
        t = np.clip((h - y) / np.maximum(h - low, 0.1), 0, 1)
        under = 0.95 * step(0.05, 0.30, t) * step(1.0, 0.5, t) * hang
        return smax(y - (h + bump + slope * np.maximum(rho - e, 0)), e + under - rho, 0.30)
    d = smin(shelf(h1, np.full_like(h1, -13.5), e1, 0.10), shelf(h2, h1, e2, 0.09), 0.55)
    d = smin(d, shelf(3.8 - 2.9 * l * step(-9.0, -6.5, p[..., 2]), h2, e3, 0.0), 0.6)
    return smax(d, (-11.4 + 0.5 * noise(flat, 0.3, 10, 2)) - y, 0.4)          # dessous : le plafond de la Vase


vol = Volume((-15, -13.8, -28), (15, 4.0, 8.5), 0.1, ground, str((LEFT, RIGHT, BACK)) + inspect.getsource(sides))
log("volume", vol.n)
COVERS = [(4.4, -3.4, 0.75, 2.0, SURFACE), (8.3, -4.0, 1.9, 2.6, SURFACE)]
place = Place("roseaux", vol)


# --- Sol -----------------------------------------------------------------------------------------------

vol.light(covers=COVERS)
log("lumière")
p, tri = vol.mesh(seen(9.6, 3.1, True))
n = vol.normal(p)
p = p + n * (0.045 * noise(p, 2.8, 11, 2) + 0.018 * noise(p, 7.0, 12))[:, None]
ao, sky = vol.clarity(p)
moss = np.clip(0.42 + 0.95 * noise(p, 0.38, 13, 2), 0, 1) * step(0.05, 0.40, sky)
wet = vol.edge(p)
place.shapes["sol"] = Shape().add(p, tri, np.stack([ao, sky, moss, wet], 1))
log("sol", len(tri))


# --- Racines du saule ------------------------------------------------------------------------------------

roots = Shape(); TIPS = []


def creep(at, heading, length, r0, r1, seed, cling=0.55, wander=0.5):
    """Trace une racine : elle descend en suivant la berge, saute les creux et pend quand la terre se dérobe."""
    rnd = np.random.default_rng(seed); q = np.array(at, float); d = unit(np.array(heading, float)); out = [q.copy()]; ds = 0.16
    lean = rnd.normal(size=3) * 0.25
    for i in range(int(length / ds)):
        u = i * ds / length; r = r0 + (r1 - r0) * u
        nn = vol.normal(q[None])[0]; near = float(vol.dist(q[None])[0])
        lean = lean * 0.93 + rnd.normal(size=3) * 0.16 * wander
        want = np.array([0, -0.75, 0]) + lean
        if near < 0.9:
            want = want - nn * (want @ nn) * 0.9
        d = unit(d * 0.80 + unit(want) * 0.20); q = q + d * ds
        near = float(vol.dist(q[None])[0])
        q = q - vol.normal(q[None])[0] * (near - r * 0.45) * (cling if near < 0.8 else 0.06)
        out.append(q.copy())
    return np.array(out)


def root(at, heading, length, r0, seed, depth=0, sides_=14):
    path = creep(at, heading, length, r0, r0 * 0.22, seed)
    m = len(path); u = np.linspace(0, 1, m); r = (r0 * (1 - u) ** 0.75 + r0 * 0.13) * (1 + 0.16 * noise(path, 1.3, seed % 9))
    ao_, sky_ = vol.clarity(path, 0.3)
    c = np.stack([np.clip(ao_ * 1.1, 0, 1), sky_, np.clip(0.55 + 0.7 * noise(path, 0.6, 15), 0, 1), np.full(m, 0.5)], 1)
    tube(roots, path, r, sides_, c, 0.20, seed, 1.25, 0.86, 0.35)
    rnd = np.random.default_rng(seed + 500)
    if depth < 2:
        for k in range((4, 3)[depth]):
            i = int(m * rnd.uniform(0.18, 0.80)); t = unit(path[min(i + 1, m - 1)] - path[i - 1]); nn = vol.normal(path[i][None])[0]
            side = unit(np.cross(t, nn)) * rnd.choice([-1, 1])
            root(path[i], t * 0.6 + side * 0.9 + nn * 0.15, length * rnd.uniform(0.32, 0.6), r[i] * rnd.uniform(0.45, 0.65), seed * 7 + k + 1, depth + 1, 10 if depth == 0 else 7)
    TIPS.append((path[-1], unit(path[-1] - path[-3]), depth))


def bank_x(side, y, z):
    """Où commence la terre, à cette hauteur, du côté `side`."""
    x = np.arange(3.0, 14.5, 0.1); q = np.stack([side * x, np.full_like(x, y), np.full_like(x, z)], -1)
    s = vol.dist(q) < 0
    return side * float(x[np.argmax(s)]) if s.any() else side * 14.0


# Le saule : son tronc sort de l'eau, sa souche s'évase, et ses racines passent le bord de la berge.
TRUNK = np.array([bank_x(-1, 0.3, -3.4) - 0.25, 0.0, -3.4]); base = float(vol.ground(TRUNK[0], TRUNK[2], 2.4)); TRUNK[1] = base
path = spline([TRUNK - [0, 0.7, 0], TRUNK + [0.05, 0.4, 0], TRUNK + [-0.15, 1.6, 0.1], TRUNK + [-0.55, 3.4, 0.2]], 26); u = np.linspace(0, 1, 26)
ao_, sky_ = vol.clarity(path, 0.6)
tube(roots, path, 0.62 + 0.55 * np.exp(-u * 7), 26, np.stack([np.clip(ao_ + 0.2, 0, 1), 0 * u + 0.8, 0.35 + 0.5 * u, 0 * u + 0.5], 1), 0.22, 3, 1.5, 1.0, 0.15)
for i in range(11):
    a = -1.35 + i * 0.29 + R.normal() * 0.06; o = np.array([np.cos(a), 0, np.sin(a)]); big = i % 3 == 1
    root(TRUNK + o * 0.45 + [0, 0.45, 0], o * 0.9 + [0, -0.35, 0], (11.0 if big else 7.5) * R.uniform(0.85, 1.15), R.uniform(0.34, 0.42) if big else R.uniform(0.17, 0.27), 60 + i, 0 if big else 1, 14 if big else 10)
for i, (z, r0, L) in enumerate([(-6.4, 0.20, 5.0), (0.2, 0.17, 4.5)]):   # à droite, un aulne plus discret
    root((bank_x(1, 1.4, z) + 0.5, 2.4, z), (-0.7, -0.6, 0.2), L, r0, 90 + i, 1, 9)
log("racines", roots.triangles)
# Radicelles qui pendent des surplombs.
hair = Shape()
cand = p[(n[:, 1] < -0.35) & (p[:, 1] > -8.5) & (p[:, 2] > -13)]
for q in cand[R.permutation(len(cand))[:230]]:
    L = R.uniform(0.25, 1.1); a = R.normal(size=2) * 0.16
    path = spline([q + np.array([0, 0.08, 0]), q + np.array([a[0], -L * 0.5, a[1]]), q + np.array([a[0] * 2.2, -L, a[1] * 0.6])], 6)
    col = np.concatenate([ramp(np.linspace(0.2, 1, 6), '4a3826', '8c7048'), np.linspace(0, 0.9, 6)[:, None]], 1)
    tube(hair, path, np.linspace(0.016, 0.004, 6), 4, col)
place.shapes["racines"] = roots
place.shapes["radicelles"] = hair


# --- Modèles répétés ----------------------------------------------------------------------------------------

def pads_and_stems():
    """Nénuphars entiers : chaque feuille à la surface est au bout d'une tige qui part du fond."""
    s = Shape(); r = np.random.default_rng(5); crowns = []
    spots = [(-7.4, -4.6), (-8.8, -8.0), (-3.4, -11.5), (2.6, -12.8), (6.2, -9.4), (8.6, -7.6), (-6.4, -1.6), (-0.6, -15.5), (7.4, -14.5), (-9.5, -13.0)]
    for x, z in spots:
        y = float(vol.ground(x, z, 2.0)); crowns.append((x, y, z)); k0 = r.random() * 6.28
        if not -9 < y < 0:
            continue
        for k in range(r.integers(2, 5)):
            a = k0 + k * 1.9; d = r.uniform(0.5, 1.9); q = np.array([x + np.cos(a) * d, SURFACE - 0.07, z + np.sin(a) * d])
            if abs(q[0]) < 1.5 and q[2] > -4:
                continue
            H = q[1] - y; path = spline([[x, y - 0.1, z], [x + 0.1 * np.cos(a), y + H * 0.35, z + 0.1 * np.sin(a)], [q[0] * 0.8 + x * 0.2, y + H * 0.8, q[2] * 0.8 + z * 0.2], q], 14)
            col = np.concatenate([ramp(np.linspace(0, 1, 14), '5c4c2e', '6f6a38', '8a7444'), (np.sin(np.linspace(0, np.pi, 14)) * 0.5)[:, None]], 1)
            tube(s, path, np.linspace(0.030, 0.020, 14), 6, col)
            rad = r.uniform(0.55, 1.05); m, w = 7, 41; u = np.linspace(0, 1, m)[:, None]; t = np.linspace(0.10, 2 * np.pi - 0.10, w)[None] + a
            edge = 1 + 0.025 * np.sin(t * 7 + k)
            pt = q + np.stack([np.cos(t) * u * rad * edge, 0.05 * u ** 6 + 0.012 * np.sin(t * 5) * u + 0 * t, np.sin(t) * u * rad * edge], -1)
            vein = np.abs(np.sin((t - a) * 7)) ** 10; rib = np.clip(vein * (1.1 - u * 0.5), 0, 1)
            c = ramp(np.broadcast_to(0.35 + 0.35 * u + 0.3 * rib, (m, w)), '435a28', '647c36', 'a3ae62')
            red = step(0.62, 1.0, u); c = c * (1 - 0.45 * red[..., None]) + rgb('8a5a3a') * 0.45 * red[..., None]
            s.add(pt.reshape(-1, 3), lattice(m, w), np.concatenate([c, np.zeros((m, w, 1))], -1).reshape(-1, 4))
    return s, crowns


for k in range(4):
    place.shapes["massette_%d" % k] = typha(200 + k)
for k in range(2):
    place.shapes["vallisnerie_%d" % k] = ribbons(220 + k, 24, 1.5, 0.020, [('3f4c28', '436632', '7a9450'), ('3f4c28', '506f3a', '8f9c55')])
    place.shapes["potamot_%d" % k] = potamot(230 + k)
    place.shapes["laitue_%d" % k] = lettuce(240 + k)
    place.shapes["filasse_%d" % k] = curtain(250 + k)
    place.shapes["feuille_%d" % k] = dead_leaf(260 + k, k == 0)
place.shapes["moule"], place.shapes["limnee"] = mussel(), snail()
for k in range(5):
    q, t = rock(270 + k, 3 if k < 2 else 2, [0.62, 0.75, 0.55, 0.7, 0.8][k])
    place.shapes["pierre_%d" % k] = Shape().add(q, t, (1, 1, 0.6, 0.5))
place.shapes["nenuphars"], crowns = pads_and_stems()
log("modèles")


# --- Où poser -------------------------------------------------------------------------------------------------

def candidates(count, z0=-24.0, z1=5.5):
    z = R.uniform(z0, z1, count); x = R.uniform(-1, 1, count) * (0.95 * (12.0 - z)); y = vol.ground(x, z, 2.2)
    q = np.stack([x, y, z], -1); q = q[np.isfinite(y) & (y < 1.8) & (y > -9.5)]
    nn = vol.normal(q); rho, l, r, b = sides(q); a, s = vol.clarity(q)
    return q, nn, rho, l, r, b, a, s


Q, N, RHO, WL, WR, WB, AO, SKY = candidates(26000)
UPPER = Q[:, 1] > np.where(WB > 0.5, -6.3, np.where(WL > WR, -4.6, -6.1))     # terrasse haute, ou basse
log("candidats", len(Q))


def scatter(weight, count, gap, clump=0.0, freq=0.4, seed=0, taken=None):
    """Tire des emplacements : `weight` (0 à 1), écart minimal `gap`, regroupés par taches (`clump`)."""
    w = weight * (1 - clump + clump * step(-0.05, 0.45, noise(Q, freq, 30 + seed)) * 1.6)
    order = R.permutation(len(Q))[: 26000]; order = order[R.random(len(order)) < w[order]]; out = []
    got = [] if taken is None else taken
    for i in order:
        g = gap * (0.75 + 0.5 * R.random())
        if all((Q[i, 0] - q[0]) ** 2 + (Q[i, 2] - q[2]) ** 2 > g * g for q in got):
            got.append(Q[i]); out.append(i)
            if len(out) >= count:
                break
    return out


flat = step(0.72, 0.92, N[:, 1]); clear = 1 - (np.abs(Q[:, 0]) < 2.4) * (Q[:, 2] > -4)
near = step(-23, -9, Q[:, 2])
reeds = []
# Les roseaux tiennent la terrasse haute, en rideaux ; ils dépassent toujours la surface.
side_reed = np.where(WB > 0.5, 0.55, 1.0) * np.where((WR > 0.5) & (Q[:, 2] > -5.5), 0.15, 1.0) * np.where((WL > 0.5) & (Q[:, 2] > 1.0), 0.2, 1.0)
for i in scatter(flat * UPPER * clear * side_reed * step(0.05, 0.2, SKY + 0.1), 62, 0.75, 0.85, 0.30, 1, reeds):
    H = SURFACE - Q[i, 1] + R.uniform(0.8, 2.2)
    place.put("massette_%d" % R.integers(4), Q[i], R.random() * 6.28, np.clip(H / 6.2, 0.75, 1.5), unit(np.array([0, 1, 0]) + 0.12 * R.normal(size=3)), stretch=1.0)
low = list(reeds)
for x, y, z in crowns:
    if -9 < y < 0:
        for k in range(2):
            a = R.random() * 6.28; g = float(vol.ground(x + np.cos(a) * 0.3 * k, z + np.sin(a) * 0.3 * k, 2.0))
            place.put("laitue_%d" % k, (x + np.cos(a) * 0.3 * k, g, z + np.sin(a) * 0.3 * k), a, R.uniform(0.9, 1.35))
        low.append(np.array([x, y, z]))
for i in scatter(flat * clear * np.where(UPPER, 0.5, 0.9) * near, 95, 0.42, 0.9, 0.35, 2, list(low)):
    place.put("vallisnerie_%d" % R.integers(2), Q[i], R.random() * 6.28, R.uniform(0.7, 1.35), unit(N[i] * 0.4 + [0, 1, 0]))
for i in scatter(flat * clear * step(0.05, 0.25, SKY) * near, 26, 0.9, 0.6, 0.5, 3, low):
    place.put("potamot_%d" % R.integers(2), Q[i], R.random() * 6.28, R.uniform(0.75, 1.15), unit(N[i] * 0.3 + [0, 1, 0]))
# Pierres : les grosses au pied des marches, les petites autour d'elles.
foot = 1 - AO
for i in scatter(step(0.55, 0.85, N[:, 1]) * step(0.10, 0.40, foot) * near, 34, 0.95, 0.4, 0.3, 4, []):
    s = R.uniform(0.28, 0.85); base = Q[i] - N[i] * s * 0.18
    place.put("pierre_%d" % R.integers(2), base, R.random() * 6.28, s, unit(N[i] + R.normal(size=3) * 0.25))
    for k in range(R.integers(2, 6)):
        a = R.random() * 6.28; d = s * R.uniform(1.0, 1.9); x, z = Q[i, 0] + np.cos(a) * d, Q[i, 2] + np.sin(a) * d; y = float(vol.ground(x, z, Q[i, 1] + 0.8))
        if np.isfinite(y) and abs(y - Q[i, 1]) < 0.9:
            t = R.uniform(0.06, 0.20); place.put("pierre_%d" % R.integers(2, 5), (x, y - t * 0.15, z), R.random() * 6.28, t, vol.normal(np.array([[x, y, z]]))[0])
wall = p[(np.abs(n[:, 1]) < 0.45) & (p[:, 1] < 1.0) & (p[:, 1] > -9.5) & (p[:, 2] > -13) & (p[:, 2] < 4)]   # prises dans la berge, comme on les y trouve : par lits
bed = 1 - np.abs(((wall[:, 1] * 1.15 + 0.22 * noise(wall, 0.45, 5, 2)) % 1.0) - 0.35) * 3
for q in wall[np.flatnonzero(R.random(len(wall)) < np.clip(bed, 0, 1) * step(-0.1, 0.4, noise(wall, 0.5, 19)) * 0.02)][:90]:
    t = R.uniform(0.08, 0.34) ** 1.0; m = vol.normal(q[None])[0]
    place.put("pierre_%d" % (R.integers(2) if t > 0.24 else R.integers(2, 5)), q - m * t * 0.35, R.random() * 6.28, t, unit(np.array([0, 1, 0]) + R.normal(size=3) * 0.2))
for i in scatter(step(0.5, 0.8, N[:, 1]) * near, 120, 0.25, 0.7, 0.6, 5, []):
    t = R.uniform(0.05, 0.15); place.put("pierre_%d" % R.integers(2, 5), Q[i] - N[i] * t * 0.2, R.random() * 6.28, t, N[i])
for i in scatter(flat * (~UPPER) * step(-12, -8, Q[:, 2]), 30, 0.22, 0.95, 0.7, 6, []):
    place.put("moule", Q[i] - N[i] * 0.02, R.random() * 6.28, R.uniform(0.9, 1.6), unit(N[i] + R.normal(size=3) * 0.35))
for i in scatter(step(0.3, 0.6, N[:, 1]) * step(-10, -6, Q[:, 2]), 22, 0.5, 0.5, 0.5, 7, []):
    place.put("limnee", Q[i], R.random() * 6.28, R.uniform(0.8, 1.5), unit(N[i] + R.normal(size=3) * 0.9))
for i in scatter(flat * step(-14, -9, Q[:, 2]), 330, 0.10, 0.9, 0.55, 8, []):
    place.put("feuille_%d" % R.integers(2), Q[i] + N[i] * 0.012, R.random() * 6.28, R.uniform(0.7, 1.4), unit(N[i] + R.normal(size=3) * 0.18))
# Filasses sous les surplombs et le long des racines.
lip = p[(n[:, 1] < 0.1) & (n[:, 1] > -0.6) & (p[:, 1] > -8.6) & (p[:, 2] > -12) & (ao > 0.45)]
for q in lip[R.permutation(len(lip))[:26]]:
    m = vol.normal(q[None])[0]; place.put("filasse_%d" % R.integers(2), q + m * 0.05, float(np.arctan2(-m[0], m[2])), R.uniform(0.7, 1.2))
rp = np.concatenate([x[len(x) // 5:] for x in roots.p])
for q in rp[R.permutation(len(rp))[:22]]:
    if q[1] < 1.6:
        place.put("filasse_%d" % R.integers(2), q - [0, 0.04, 0], R.random() * 6.28, R.uniform(0.5, 0.9))


# --- Les traces des gens --------------------------------------------------------------------------------------------

def foot_of(x, z, top=2.0):
    return float(vol.ground(x, z, top))


# Le ponton : des pieux plantés dans la terrasse de droite, son platelage au ras de l'eau.
posts = [(7.2, -2.6), (7.2, -5.4), (9.6, -2.6), (9.6, -5.4), (8.4, -8.0)]
timber = Shape()
for i, (x, z) in enumerate(posts):
    y = foot_of(x, z, 1.5); rnd = np.random.default_rng(i)
    path = spline([[x + rnd.normal() * 0.05, y - 0.7, z], [x + rnd.normal() * 0.05, (y + SURFACE) / 2, z], [x, SURFACE + 0.6, z]], 14)
    ao_, sky_ = vol.clarity(path, 0.3); u = np.linspace(0, 1, 14)
    tube(timber, path, 0.17 * (1 + 0.08 * noise(path, 1.5, i)), 12, np.stack([np.clip(ao_ + 0.15, 0, 1), sky_, 0.35 + 0.6 * u, 0 * u + 0.5], 1), 0.10, i, 1.0)
for a, b in ((0, 1), (2, 3), (1, 4)):   # jambes de force
    A, B = np.array([posts[a][0], 1.7, posts[a][1]]), np.array([posts[b][0], -0.9, posts[b][1]])
    tube(timber, spline([A, (A + B) / 2, B], 6), 0.075, 7, (0.9, 0.6, 0.7, 0.5), 0.08, a, 1.0)
for x in (7.2, 9.6):   # longerons, puis les planches du jeu, vues d'en dessous
    tube(timber, spline([[x, SURFACE - 0.22, -1.7], [x, SURFACE - 0.24, -5.0], [x, SURFACE - 0.22, -8.4]], 8), 0.12, 8, (0.8, 0.35, 0.5, 0.5), 0.08, 1, 1.0)
for k in range(12):
    place.thing("planche_%d" % (k % 6), (8.4 + R.uniform(-0.08, 0.08), SURFACE - 0.06, -1.9 - k * 0.56), R.normal() * 0.03, 1.75)
# La branche tombée de la berge droite, prise dans la seconde terrasse.
bx, bz = 8.6, -6.6
A, B = np.array([8.9, foot_of(8.9, -7.2) + 0.35, -7.2]), np.array([4.7, foot_of(4.7, -4.4) + 0.18, -4.4])
path = spline([A, A * 0.62 + B * 0.38 + [0, 0.55, 0], A * 0.3 + B * 0.7 + [0, 0.35, 0.2], B], 34); u = np.linspace(0, 1, 34)
ao_, sky_ = vol.clarity(path, 0.3); C = np.stack([np.clip(ao_ + 0.1, 0, 1), sky_, 0 * u + 0.9, 0 * u + 0.5], 1)
wood = Shape(); tube(wood, path, 0.21 * (1 - u) ** 0.6 + 0.035, 12, C, 0.16, 3, 1.1)
for k, (at, L) in enumerate([(9, 1.5), (14, 1.9), (18, 1.2), (22, 1.5), (26, 0.9), (29, 0.8)]):
    d = unit(np.array([R.normal() * 0.5 - 0.5, 0.9 if k % 3 else 0.35, R.normal() * 0.7])); q = path[at]
    tw = spline([q, q + d * L * 0.5 + R.normal(size=3) * 0.08, q + d * L + [0, 0.15, 0]], 12)
    tube(wood, tw, np.linspace(0.07, 0.014, 12), 7, C[at], 0.12, k, 0.8)
    for j in range(3):
        e = unit(d + R.normal(size=3) * 0.7); s0 = tw[4 + j * 3]
        tube(wood, spline([s0, s0 + e * 0.25, s0 + e * 0.5 + [0, 0.06, 0]], 6), np.linspace(0.022, 0.006, 6), 5, C[at])
place.shapes["bois"] = timber.merge(wood)
# La barque amarrée : une corde va de l'étrave au pieu, une autre à la pierre d'ancrage posée au fond.
rope = Shape(); hemp = np.array([*rgb('9c8558'), 0.0])
tube(rope, spline([[5.0, SURFACE - 0.02, -5.0], [6.1, SURFACE - 0.55, -5.2], [7.05, SURFACE - 0.35, -5.4]], 14), 0.035, 6, hemp)
for k in range(4):
    a = np.linspace(0, 2 * np.pi, 15); tube(rope, np.stack([7.2 + np.cos(a) * 0.20, SURFACE - 0.42 + k * 0.065 + a * 0.006, -5.4 + np.sin(a) * 0.20], 1), 0.034, 6, hemp)
sx, sz = 5.2, -6.0; sy = foot_of(sx, sz, 1.5)
line = spline([[4.6, SURFACE - 0.1, -5.6], [4.9, (SURFACE + sy) * 0.55, -5.7], [sx, sy + 0.42, sz]], 20)
tube(rope, line, 0.028, 6, np.concatenate([np.tile(hemp[:3], (20, 1)), (np.sin(np.linspace(0, np.pi, 20)) * 0.25)[:, None]], 1))
place.shapes["cordes"] = rope
place.put("pierre_0", (sx, sy + 0.16, sz), 0.4, 0.42)
place.thing("barque_rouge", (4.4, SURFACE - 0.28, -3.4), 1.35, 1.25)
nx, nz = -6.2, -1.2; place.thing("nasses", (nx, foot_of(nx, nz) - 0.05, nz), 0.7, 1.0)
for name in ("racines", "bois"):   # l'alpha de ces matières dit la lueur reçue : aucune ici (ces matières ne reçoivent que la lune)
    for c in range(len(place.shapes[name].c)):
        place.shapes[name].c[c] = np.concatenate([place.shapes[name].c[c][:, :3], np.zeros((len(place.shapes[name].c[c]), 1), F)], 1)
log("posés")
place.write()
log("écrit")
