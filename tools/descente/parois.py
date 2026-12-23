"""Peint les parois du gouffre (descente), une matière par zone : assets/textures/descente/<nom>_c.png et _n.png.

  python tools/descente/parois.py [nom …]      (toutes par défaut ; numpy, opencv et Pillow)

Chaque matière est d'abord sculptée en relief (pierres, os, racines, planches…), puis peinte d'après ce relief :
creux sombres, arêtes usées, mousse et dépôts sur ce qui regarde vers le haut. Tout se répète sans couture.
  _c : couleur ; alpha = ce qui produit sa propre lumière (champignons, moelle, sève, cierges…)
  _n : relief (x, y) ; bleu = rugosité
"""
import sys
from multiprocessing import Pool
import cv2
import numpy as np

N = 1024
OUT = 'assets/textures/descente/'
YY, XX = np.mgrid[0:N, 0:N].astype(np.float32)


# --- Outils ------------------------------------------------------------------------------

def norm(a):
    return (a - a.min()) / max(a.max() - a.min(), 1e-9)


def noise(rng, scale, rough=1.0, stretch=(1.0, 1.0)):
    """Bruit sans couture ; `scale` : taille des plus grosses taches (px) ; `stretch` : (n, 1) étire à la verticale."""
    f = np.fft.fft2(rng.standard_normal((N, N)))
    fy = np.fft.fftfreq(N)[:, None] * stretch[0]
    fx = np.fft.fftfreq(N)[None, :] * stretch[1]
    r = np.hypot(fx, fy)
    f *= 1.0 / np.maximum(r, 1.0 / scale) ** (1.0 + rough) * (r > 0)
    a = np.real(np.fft.ifft2(f)).astype(np.float32)
    a = (a - a.mean()) / a.std()
    return np.clip(0.5 + a * 0.2, 0, 1)


def blur(a, s):
    k = int(s * 3) + 1
    p = np.pad(a, k, mode='wrap')
    return cv2.GaussianBlur(p, (0, 0), s)[k:-k, k:-k]


def warp(a, dx, dy):
    return cv2.remap(a, ((XX + dx) % N).astype(np.float32), ((YY + dy) % N).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)


def cells(rng, nx, ny, jitter=0.9):
    """Cellules sans couture : distance au centre, écart au bord, numéro."""
    px, py = rng.random((ny, nx)), rng.random((ny, nx))
    cw, ch = N / nx, N / ny
    ix, iy = (XX / cw).astype(int), (YY / ch).astype(int)
    d1 = np.full((N, N), 1e9, np.float32); d2 = d1.copy(); ids = np.zeros((N, N), int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            jx, jy = ix + ox, iy + oy
            wx, wy = jx % nx, jy % ny
            cx = (jx + 0.5 + (px[wy, wx] - 0.5) * jitter) * cw
            cy = (jy + 0.5 + (py[wy, wx] - 0.5) * jitter) * ch
            d = np.hypot(XX - cx, YY - cy).astype(np.float32)
            closer = d < d1
            d2 = np.where(closer, d1, np.minimum(d2, d))
            ids = np.where(closer, wy * nx + wx, ids)
            d1 = np.minimum(d1, d)
    return d1, d2 - d1, ids


def stamp(h, tag, value, x, y, r, base, dome=1.0):
    """Pose une boule de rayon r (px) sur le relief, par-dessus ce qui est plus bas."""
    k = int(r) + 1
    xs, ys = np.arange(int(x) - k, int(x) + k + 1), np.arange(int(y) - k, int(y) + k + 1)
    d2 = ((xs - x)[None, :] ** 2 + (ys - y)[:, None] ** 2) / (r * r)
    z = np.where(d2 < 1, base + dome * r * np.sqrt(np.clip(1 - d2, 0, 1)), -1e9)
    w = np.ix_(ys % N, xs % N)
    old = h[w]; up = z > old
    h[w] = np.where(up, z, old)
    if tag is not None:
        tag[w] = np.where(up, value, tag[w])


def cord(h, tag, value, rng, x, y, ang, length, r0, r1, base, wander=0.05, pull=None, dome=1.0, dip=0.0):
    """Racine, veine ou os : une corde qui serpente. `pull` : angle vers lequel elle revient."""
    step = max(r1, 1.5) * 0.45
    n = int(length / step)
    turn = 0.0
    for i in range(n):
        u = i / max(n - 1, 1)
        r = r0 + (r1 - r0) * u
        stamp(h, tag, value, x, y, max(r, 1.2), base + dip * np.sin(u * np.pi * 3 + value), dome)
        turn = turn * 0.9 + rng.normal(0, wander)
        if pull is not None:
            turn += np.sin(pull - ang) * 0.02
        ang += turn * 0.35
        x += np.cos(ang) * step; y += np.sin(ang) * step
    return x, y, ang


def mix(a, b, t):
    t = t[..., None] if t.ndim == 2 else t
    return a * (1 - t) + b * t


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def ramp(t, *cols):
    t = np.clip(t, 0, 1) * (len(cols) - 1)
    i = np.clip(t.astype(int), 0, len(cols) - 2)
    c = np.stack([rgb(x) for x in cols])
    return c[i] + (c[i + 1] - c[i]) * (t - i)[..., None]


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def finish(name, h, col, glow=None, rough=0.75, power=1.0, moss=None, moss_amount=0.0, rng=None):
    """Ombres du relief, arêtes, dépôts, puis écriture. `h` en pixels de hauteur."""
    cav = np.clip((h - blur(h, 6)) / 9, -1, 1) * 0.5 + np.clip((h - blur(h, 28)) / 30, -1, 1) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    col = col * (0.30 + 0.70 * step(-0.9, 0.35, cav))[..., None]
    col = col * (1 + 0.35 * np.clip(cav, 0, 1))[..., None]
    if moss is not None:
        up = step(0.05, 0.9, blur(gy, 2) + (noise(rng, 90) - 0.5) * 1.6)
        m = up * moss_amount
        col = mix(col, ramp(noise(rng, 14, 0.6), *moss) * (0.55 + 0.45 * step(-0.6, 0.4, cav))[..., None], m)
    if glow is None:
        glow = np.zeros((N, N))
    nz = 1.0 / np.sqrt(1 + (gx * power) ** 2 + (gy * power) ** 2)
    nrm = np.dstack([-gx * power * nz * 0.5 + 0.5, gy * power * nz * 0.5 + 0.5, np.broadcast_to(np.clip(rough, 0, 1), (N, N))])
    rgba = np.dstack([np.clip(col, 0, 1), np.clip(glow, 0, 1)])
    cv2.imwrite(OUT + name + '_c.png', cv2.cvtColor((rgba * 255 + 0.5).astype(np.uint8), cv2.COLOR_RGBA2BGRA))
    cv2.imwrite(OUT + name + '_n.png', cv2.cvtColor((nrm * 255 + 0.5).astype(np.uint8), cv2.COLOR_RGB2BGR))
    print(name)


def empty():
    return np.full((N, N), -40.0, np.float32), np.zeros((N, N), int)


def tint(rng, ids, amount, n=4096):
    return (1 + (rng.random(n) - 0.5) * 2 * amount)[ids % n][..., None]


# --- Étang ---------------------------------------------------------------------------------

def terre(rng):
    lay = noise(rng, 260, 1.3)
    strata = np.sin((YY + lay * 260) / N * np.pi * 2 * 7) * 0.5 + 0.5
    h = noise(rng, 120, 0.9) * 46 + strata * 9 + noise(rng, 14, 0.4) * 7
    tag = np.zeros((N, N), int)
    base = blur(h, 20)
    for i in range(90):  # cailloux pris dans la berge
        x, y, r = rng.random() * N, rng.random() * N, rng.uniform(7, 26) ** 1.0
        stamp(h, tag, i + 1, x, y, r, base[int(y), int(x)] + 3, 0.6)
    for i in range(34):  # racines des roseaux qui pendent
        x = rng.random() * N
        cord(h, tag, 200 + i, rng, x, rng.random() * N, np.pi / 2, rng.uniform(260, 760), rng.uniform(5, 12), 2, base.mean() + 16, 0.09, np.pi / 2)
    col = ramp(noise(rng, 180) * 0.6 + strata * 0.4, '2b241b', '4a3a28', '5d4c35', '3a3a2c')
    col = np.where(((tag > 0) & (tag < 200))[..., None], ramp(noise(rng, 40), '5a625c', '848a80') * tint(rng, tag, 0.2), col)
    col = np.where((tag >= 200)[..., None], ramp(noise(rng, 30, 1, (4, 1)), '6b5636', '99804f'), col)
    finish('terre', h, col, None, 0.85, 1.0, ('2f4a2c', '4f7040', '6f8a4c'), 0.75, rng)


def vase(rng):
    flow = noise(rng, 220, 1.1, (3.2, 1))
    drip = warp(noise(rng, 120, 1.2, (6, 0.8)), (noise(rng, 200) - 0.5) * 120, 0)
    h = flow * 60 + drip * 50 + noise(rng, 24, 0.6) * 5
    tag = np.zeros((N, N), int); glow = np.zeros((N, N), np.float32)
    b = blur(h, 14)
    for i in range(46):  # coquilles et bulles prises dans la vase
        x, y = rng.random(2) * N
        stamp(h, tag, i + 1, x, y, rng.uniform(5, 15), b[int(y), int(x)] + 1, 0.45)
    caps = []
    for c in range(15):  # grappes de champignons qui luisent
        cx, cy = rng.random(2) * N
        for k in range(rng.integers(5, 13)):
            x, y, r = (cx + rng.normal(0, 34)) % N, (cy + rng.normal(0, 40)) % N, rng.uniform(6, 21)
            stamp(h, tag, 500 + len(caps), x, y, r, b[int(y), int(x)] + 6, 0.7); caps.append((x, y, r))
    for x, y, r in caps:
        d = np.hypot((XX - x + N / 2) % N - N / 2, (YY - y + N / 2) % N - N / 2)
        glow = np.maximum(glow, np.exp(-(d / r) ** 2 * 0.9) * 0.95)
        glow = np.maximum(glow, np.exp(-d / (r * 2.4)) * 0.16)
    col = ramp(blur(flow, 3) * 0.7 + noise(rng, 60) * 0.3, '1c2014', '34351f', '4d4a2a', '3b4326')
    col = np.where(((tag > 0) & (tag < 500))[..., None], ramp(noise(rng, 20), '8a8468', 'b0a888'), col)
    col = np.where((tag >= 500)[..., None], ramp(noise(rng, 12), 'a8a848', 'd8dc7c') * tint(rng, tag, 0.18), col)
    finish('vase', h, col, glow, 0.42 + 0.3 * noise(rng, 50), 0.9, ('39401f', '565b2c'), 0.4, rng)


def planches(rng, rows, vertical=False, gap=5):
    a, b = (XX, YY) if vertical else (YY, XX)
    edge = np.cumsum(np.concatenate([[0], rng.uniform(0.8, 1.25, rows)])); edge = edge / edge[-1] * N
    row = np.clip(np.searchsorted(edge, a, side='right') - 1, 0, rows - 1)
    lo, hi = edge[row], edge[row + 1]
    d = np.minimum(a - lo, hi - a)
    cut = rng.random(rows) * N; two = (cut + N * rng.uniform(0.35, 0.65, rows)) % N
    e1 = np.abs((b - cut[row] + N / 2) % N - N / 2); e2 = np.abs((b - two[row] + N / 2) % N - N / 2)
    d = np.minimum(d, np.minimum(e1, e2))
    half = ((b - cut[row]) % N) < ((two[row] - cut[row]) % N)
    ids = row * 2 + half
    return d, ids, step(0, gap, d), (e1, e2, a - lo, hi - a)


def epaves(rng):
    d, ids, body, (e1, e2, u0, u1) = planches(rng, 13)
    grain = warp(noise(rng, 90, 0.7, (0.5, 9)), 0, (noise(rng, 200) - 0.5) * 60)
    rot = step(0.60, 0.72, noise(rng, 110, 1.1) + 0.12 * (1 - step(0, 26, d)))
    lift = (rng.random(64) * 14)[ids]
    h = body * (26 + lift) + grain * 9 - rot * 30
    tag = np.zeros((N, N), int)
    nails = (np.minimum(e1, e2) < 24) & (np.minimum(e1, e2) > 12)
    for i in range(330):  # balanes
        x, y = rng.random(2) * N
        if rng.random() < 0.9:
            r = rng.uniform(3, 9)
            stamp(h, tag, i + 1, x, y, r, h[int(y), int(x)], 0.9); stamp(h, tag, i + 1, x, y, r * 0.4, h[int(y), int(x)] - r * 0.9, 0.2)
    col = ramp(grain * 0.7 + noise(rng, 160) * 0.3, '241a12', '4b3421', '6d4e30', '3a3227') * tint(rng, ids, 0.28)
    paint = step(0.50, 0.60, noise(rng, 130, 1.0) + grain * 0.12) * (1 - rot) * body
    side = (rng.random(64) < 0.45)[ids]
    col = mix(col, np.where(side[..., None], rgb('2f5a52'), rgb('6e2a20')) * (0.8 + 0.4 * grain[..., None]), paint * 0.72)
    col = mix(col, rgb('0d0b0a'), rot * 0.8)
    col = np.where((tag > 0)[..., None], ramp(noise(rng, 10), '8d8b7c', 'c2bfae'), col)
    col = mix(col, rgb('7a3f1f'), nails * step(0.4, 0.7, noise(rng, 20)) * 0.6)
    finish('epaves', h, col, None, 0.8, 0.9, ('24443a', '3c6a50'), 0.55, rng)


def pierres(rng, courses, gap, irregular=0.5):
    edge = np.cumsum(np.concatenate([[0], rng.uniform(1 - irregular * 0.5, 1 + irregular * 0.5, courses)])); edge = edge / edge[-1] * N
    wob = (noise(rng, 120) - 0.5) * 26
    y = (YY + wob) % N
    row = np.clip(np.searchsorted(edge, y, side='right') - 1, 0, courses - 1)
    d = np.minimum(y - edge[row], edge[row + 1] - y)
    ids = np.zeros((N, N), int); x = (XX + (noise(rng, 90) - 0.5) * 20) % N
    for r in range(courses):
        k = max(int(N / (edge[r + 1] - edge[r]) / rng.uniform(1.2, 2.0)), 3)
        e = np.cumsum(np.concatenate([[0], rng.uniform(0.6, 1.4, k)])); e = e / e[-1] * N + rng.random() * 60
        m = row == r
        xx = (x[m] - e[0]) % N
        c = np.clip(np.searchsorted(e - e[0], xx, side='right') - 1, 0, k - 1)
        d[m] = np.minimum(d[m], np.minimum(xx - (e - e[0])[c], (e - e[0])[c + 1] - xx)); ids[m] = r * 40 + c + 1
    return d, ids, step(0, gap, d)


def murs(rng):
    d, ids, body = pierres(rng, 15, 9)
    face = noise(rng, 40, 0.8)
    h = body * (24 + (rng.random(4096) * 16)[ids]) + face * 13 + noise(rng, 9, 0.3) * 3
    crack = 1 - step(0, 0.035, np.abs(noise(rng, 300, 1.0) - 0.5)); h -= crack * 12
    plaster = step(0.54, 0.58, noise(rng, 240, 1.1))
    h = np.where(plaster > 0.02, np.maximum(h, plaster * 46 + noise(rng, 60) * 9), h)
    col = ramp(face * 0.5 + noise(rng, 150) * 0.5, '3a3c42', '5b5a58', '77705f') * tint(rng, ids, 0.22)
    col = mix(rgb('201d1c') * np.ones((N, N, 1)), col, body)
    col = mix(col, ramp(noise(rng, 70), '7d7260', 'a3957a', '8a7a62'), plaster)
    d2, id2, b2, _ = planches(rng, 5, True)  # colombages
    beam = (id2 // 2 == 1) & (d2 > 2)
    h = np.where(beam, 62 + noise(rng, 60, 0.7, (9, 0.5)) * 12, h)
    col = np.where(beam[..., None], ramp(noise(rng, 60, 0.7, (9, 0.5)), '1f1610', '43301f'), col)
    finish('murs', h, col, None, 0.82, 0.85, ('26382c', '43593a'), 0.6, rng)


def os_(rng):
    h, tag = empty(); tag2 = np.zeros((N, N), int)
    h += noise(rng, 60) * 14 + 8
    n = 1
    for i in range(430):  # os longs, têtes doubles
        x, y, a = rng.random() * N, rng.random() * N, rng.random() * 6.28
        L, r, z = rng.uniform(50, 170), rng.uniform(5, 11), rng.uniform(-18, 34)
        X, Y, A = cord(h, tag, n, rng, x, y, a, L, r, r * 0.9, z, 0.008)
        for (ex, ey, s) in ((x, y, 1), (X, Y, -1)):
            for q in (-1, 1):
                stamp(h, tag, n, ex + np.cos(a + q * 1.57) * r * 0.75, ey + np.sin(a + q * 1.57) * r * 0.75, r * 1.25, z)
        n += 1
    skulls = []
    for i in range(34):
        x, y, r, z = rng.random() * N, rng.random() * N, rng.uniform(24, 46), rng.uniform(8, 34)
        stamp(h, tag, 5000 + i, x, y, r, z, 0.85); stamp(h, tag, 5000 + i, x, (y + r * 0.72) % N, r * 0.62, z, 0.8)
        skulls.append((x, y, r, z))
    glow = np.zeros((N, N), np.float32); hole = np.zeros((N, N), np.float32)
    for x, y, r, z in skulls:
        t = rng.uniform(-0.35, 0.35)
        for q, sy, sr in ((-0.4, 0.12, 0.27), (0.4, 0.12, 0.27), (0, 0.52, 0.13)):
            ox, oy = x + (q * np.cos(t) - sy * np.sin(t)) * r, y + (sy * np.cos(t) + q * np.sin(t)) * r
            dx, dy = (XX - ox + N / 2) % N - N / 2, (YY - oy + N / 2) % N - N / 2
            m = 1 - step(0.75, 1.0, np.hypot(dx, dy) / (r * sr)); m = np.where(tag >= 5000, m, 0)
            hole = np.maximum(hole, m)
            if sr > 0.2:
                glow = np.maximum(glow, m * np.exp(-(np.hypot(dx, dy) / (r * sr)) ** 2 * 1.4) * 0.9)
    h -= hole * 22
    deep = step(6, -26, h - blur(h, 40))
    glow = np.maximum(glow, deep * 0.55 * step(0.56, 0.78, noise(rng, 130)))
    age = noise(rng, 130)
    col = ramp(age * 0.7 + noise(rng, 18) * 0.3, '6b6247', 'a39a78', 'cfc6a4', '8f8a66') * tint(rng, tag, 0.16)
    col = np.where((tag == 0)[..., None], rgb('1c2119'), col)
    col = mix(col, rgb('0a0f0a'), hole * 0.85)
    finish('os', h, col, glow, 0.62, 0.8, ('3b4a30', '66734a'), 0.35, rng)


def racines(rng):
    h, tag = empty(); h += noise(rng, 80) * 26
    ground = h.copy(); n = 1
    for z, count, r in ((-14, 34, 13), (2, 26, 20), (20, 15, 30), (34, 7, 42)):
        for i in range(count):
            a = np.pi / 2 + rng.normal(0, 0.45)
            x, y = rng.random(2) * N
            rr = r * rng.uniform(0.7, 1.25)
            X, Y, A = cord(h, tag, n, rng, x, y, a, rng.uniform(500, 1100), rr, rr * 0.35, z, 0.05, np.pi / 2, 0.8, 6)
            for k in range(3):
                cord(h, tag, n, rng, (x + rng.normal(0, 60)) % N, (y + rng.uniform(80, 500)) % N, a + rng.choice([-1, 1]) * rng.uniform(0.5, 1.1), rng.uniform(120, 300), rr * 0.45, 2.5, z + 2, 0.07)
            n += 1
    bark = noise(rng, 26, 0.7, (5, 0.8)); h += bark * 8
    cav = h - blur(h, 12)
    sap = step(-11, -24, cav) * step(0.48, 0.68, noise(rng, 190, 1.0))
    vein = (1 - step(0.0, 0.028, np.abs(noise(rng, 120, 0.8, (1.8, 0.6)) - 0.5))) * step(0.52, 0.66, noise(rng, 200))
    glow = np.clip(np.maximum(sap, vein * 0.85), 0, 1); h -= vein * 5
    col = ramp(bark * 0.65 + noise(rng, 120) * 0.35, '1a100c', '3a2418', '5c3b26', '2e2320') * tint(rng, tag, 0.24)
    col = np.where((tag == 0)[..., None], rgb('140b08'), col)
    finish('racines', h, col, glow, 0.7, 0.8, ('2a2a1c', '47442a'), 0.25, rng)


def gorge(rng):
    fold = warp(noise(rng, 340, 1.5, (0.6, 1.8)), (noise(rng, 300, 1.4) - 0.5) * 160, (noise(rng, 260, 1.4) - 0.5) * 120)
    ridge = 1 - np.abs(np.sin(fold * np.pi * 2.6)); ridge = blur(ridge.astype(np.float32), 3)
    h = (1 - ridge) * 62 + fold * 40 + noise(rng, 60, 1.2) * 6
    tag = np.zeros((N, N), int); g = blur(h, 10)
    for i in range(70):  # papilles
        x, y = rng.random(2) * N
        stamp(h, tag, i + 1, x, y, rng.uniform(4, 15), g[int(y), int(x)] + 1, 0.7)
    vein = np.zeros((N, N), np.float32) - 40; vt = np.zeros((N, N), int)
    for i in range(26):
        x, y = rng.random(2) * N; a = rng.random() * 6.28; r = rng.uniform(4, 9)
        X, Y, A = cord(vein, vt, 1, rng, x, y, a, rng.uniform(300, 700), r, 2, 0, 0.12)
        for k in range(3):
            cord(vein, vt, 1, rng, (x + X) / 2 % N, (y + Y) / 2 % N, rng.random() * 6.28, rng.uniform(90, 260), r * 0.5, 1.4, 0, 0.14)
    v = step(-2, 4, vein); h += v * 5
    glow = v * 0.5 * step(0.45, 0.7, noise(rng, 150)) + step(0.90, 0.99, ridge) * 0.25 * step(0.5, 0.75, noise(rng, 160))
    col = ramp((1 - ridge) * 0.6 + noise(rng, 50) * 0.4, '1d0407', '4b0d10', '7d1f1c', '96423a')
    col = np.where((tag > 0)[..., None], ramp(noise(rng, 12), '8a3a34', 'b8685a'), col)
    col = mix(col, rgb('5e0c1c'), v * 0.6)
    finish('gorge', h, col, glow, 0.24 + 0.22 * noise(rng, 40), 0.85, None, 0, rng)


# --- Rivière -------------------------------------------------------------------------------

def galets(rng):
    h, tag = empty(); h += noise(rng, 50) * 10; n = 1
    for r0, count, z in ((9, 1300, -18), (18, 620, -8), (32, 230, 0), (52, 62, 6)):
        for i in range(count):
            x, y = rng.random(2) * N; r = r0 * rng.uniform(0.7, 1.35); a = rng.random() * 3.14
            for k in (-1, 0, 1):  # galet allongé : trois boules serrées
                stamp(h, tag, n, x + np.cos(a) * r * 0.32 * k, y + np.sin(a) * r * 0.32 * k, r, z + rng.uniform(-1, 1), 0.55)
            n += 1
    c = rng.random(8192); pal = ramp(c, '4d5f5b', '7f8b84', '98907a', '5d5148', '3f4c50', '8a9a92')
    vein = 1 - step(0, 0.02, np.abs(noise(rng, 70, 0.8) - 0.5))
    col = pal[tag % 8192] * (0.8 + 0.4 * noise(rng, 24)[..., None]) + (vein * 0.10)[..., None]
    col = np.where((tag == 0)[..., None], rgb('1d2421'), col)
    finish('galets', h, col, None, 0.35 + 0.35 * noise(rng, 60), 0.9, ('24503f', '4b7f5c'), 0.6, rng)


def lavoir(rng):
    d, ids, body = pierres(rng, 9, 14, 0.3)
    worn = noise(rng, 200, 1.4)
    h = body * (30 + (rng.random(4096) * 10)[ids]) + worn * 14 + noise(rng, 12, 0.4) * 2.5
    run = warp(noise(rng, 70, 0.8, (8, 0.35)), (noise(rng, 180) - 0.5) * 60, 0)  # coulures de savon
    soap = step(0.60, 0.78, run) * body
    col = ramp(worn * 0.6 + noise(rng, 50) * 0.4, '46504e', '6b7672', '8d958c') * tint(rng, ids, 0.14)
    col = mix(rgb('1b2322') * np.ones((N, N, 1)), col, body)
    col = mix(col, rgb('c9d4cc'), soap * 0.55)
    glow = soap * step(0.55, 0.8, noise(rng, 140)) * 0.5
    finish('lavoir', h, col, glow, 0.35 + 0.35 * noise(rng, 90), 0.85, ('27443d', '4f7463'), 0.55, rng)


def charpente(rng):
    d, ids, body, (e1, e2, u0, u1) = planches(rng, 7)
    grain = warp(noise(rng, 110, 0.8, (0.45, 8)), 0, (noise(rng, 180) - 0.5) * 90)
    h = body * (38 + (rng.random(64) * 26)[ids]) + grain * 12
    split = (1 - step(0, 0.03, np.abs(noise(rng, 180, 0.8, (0.4, 5)) - 0.5))); h -= split * 14
    dv, idv, bv, _ = planches(rng, 6, True)
    post = (idv // 2 == 1) & (dv > 3)
    gv = noise(rng, 110, 0.8, (8, 0.45))
    h = np.where(post, 88 + gv * 14, h)
    band = (np.abs((XX - 300) % 512 - 256) < 20) & ~post
    h = np.where(band, np.maximum(h, 74 + noise(rng, 20) * 4), h)
    tag = np.zeros((N, N), int)
    for y in range(18, N, 58):
        for x in (556, 44):
            stamp(h, tag, 1, x, y, 9, 76, 0.8)
    col = ramp(np.where(post, gv, grain) * 0.75 + noise(rng, 170) * 0.25, '20140c', '4a2f1a', '74502c', '3c2c1e') * tint(rng, np.where(post, idv + 40, ids), 0.2)
    iron = ramp(noise(rng, 30), '241c18', '5a3420', '8a5128'); col = np.where((band | (tag > 0))[..., None], iron, col)
    ember = split * step(0.5, 0.72, noise(rng, 150)) * (~band)
    finish('charpente', h, col, ember * 0.9, np.where(band, 0.45, 0.8), 0.8, ('2c3a26', '4c5a34'), 0.4, rng)


def pont(rng):
    d, ids, body = pierres(rng, 7, 16, 0.2)
    face = noise(rng, 60, 0.9)
    h = body * (44 + (rng.random(4096) * 14)[ids]) + face * 18 + noise(rng, 8, 0.3) * 4
    crack = 1 - step(0, 0.022, np.abs(warp(noise(rng, 260, 0.9), (noise(rng, 40) - 0.5) * 30, 0) - 0.5)); h -= crack * 20
    col = ramp(face * 0.55 + noise(rng, 170) * 0.45, '2b323c', '48525e', '6c7680', '525a5c') * tint(rng, ids, 0.18)
    col = mix(rgb('11151b') * np.ones((N, N, 1)), col, body)
    glow = crack * step(0.46, 0.66, noise(rng, 190)) * 0.9
    finish('pont', h, col, glow, 0.7, 0.85, ('213d44', '3d6660'), 0.5, rng)


def coques(rng):
    d, ids, body, (e1, e2, u0, u1) = planches(rng, 10)
    lap = np.clip(u0 / np.maximum(u0 + u1, 1), 0, 1)  # bordés à clins : chaque planche recouvre la suivante
    grain = noise(rng, 100, 0.7, (0.4, 9))
    h = lap * 34 + body * 10 + grain * 7
    tag = np.zeros((N, N), int); b = h.copy()
    rows = np.unique(ids // 2)
    for i in range(150):  # clous de cuivre, et oboles clouées dans le bois
        x, y = rng.random(2) * N
        coin = i < 52
        r = rng.uniform(11, 16) if coin else 4.5
        stamp(h, tag, 2 if coin else 1, x, y, r, b[int(y), int(x)] + 2, 0.28 if coin else 0.8)
    col = ramp(grain * 0.7 + noise(rng, 150) * 0.3, '0f1214', '20262a', '39403f') * tint(rng, ids, 0.25)
    worn = step(0.6, 0.75, noise(rng, 120) + lap * 0.12); col = mix(col, ramp(grain, '3b2a1c', '6a4a2e'), worn * 0.7)
    col = np.where((tag == 1)[..., None], rgb('5a3b22'), col)
    col = np.where((tag == 2)[..., None], ramp(noise(rng, 16), '8a5a26', 'd59a44', '5f7a5a'), col)
    glow = (tag == 2) * 0.35 * step(0.35, 0.6, noise(rng, 30))
    finish('coques', h, col, glow, np.where(tag == 2, 0.35, 0.62), 0.9, ('1f3f3c', '3a6457'), 0.45, rng)


def exvoto(rng):
    d, ids, body = pierres(rng, 6, 12, 0.35)
    h = body * (32 + (rng.random(4096) * 16)[ids]) + noise(rng, 50, 0.9) * 8
    glow = np.zeros((N, N), np.float32); soot = np.zeros((N, N), np.float32); mark = np.zeros((N, N), np.float32)
    for i in range(120):  # croix, noms et encoches gravés
        x, y = int(rng.random() * N), int(rng.random() * N)
        m = np.zeros((N, N), np.uint8); s = int(rng.uniform(9, 24))
        if i % 3 == 0:
            cv2.line(m, (x, y - s), (x, y + s), 255, 3); cv2.line(m, (x - s // 2, y - s // 3), (x + s // 2, y - s // 3), 255, 3)
        else:
            for k in range(rng.integers(3, 9)):
                cv2.line(m, (x + k * 7, y - 8), (x + k * 7 + rng.integers(-3, 4), y + 8), 255, 2)
        mark = np.maximum(mark, m / 255.0)
    h -= blur(mark.astype(np.float32), 1) * 9
    tag = np.zeros((N, N), int)
    for i in range(46):  # niches : un cierge dans chacune
        x, y, w = rng.random() * N, rng.random() * N, rng.uniform(13, 21)
        dx, dy = (XX - x + N / 2) % N - N / 2, (YY - y + N / 2) % N - N / 2
        inside = (np.abs(dx) < w) & (dy < w * 1.2) & ((dy > -w * 0.5) | (np.hypot(dx, dy + w * 0.5) < w))
        h = np.where(inside, h.min() - 6, h)
        wax = (np.abs(dx) < w * 0.24) & (dy > -w * 0.1) & (dy < w * 1.2)
        h = np.where(wax, h.min() + 18, h); tag = np.where(wax, 2, np.where(inside, 1, tag))
        fl = np.exp(-((dx / (w * 0.17)) ** 2 + ((dy + w * 0.42) / (w * 0.36)) ** 2))
        glow = np.maximum(glow, fl); glow = np.maximum(glow, np.exp(-(np.hypot(dx, dy + w * 0.3) / (w * 1.5)) ** 2) * 0.16 * inside)
        soot = np.maximum(soot, np.exp(-(dx / (w * 0.7)) ** 2) * np.where(dy < -w, np.exp((dy + w) / (w * 2.6)), 0))
    col = ramp(noise(rng, 60) * 0.5 + noise(rng, 180) * 0.5, '3c2d26', '64503f', '8a745a') * tint(rng, ids, 0.2)
    col = mix(rgb('17100d') * np.ones((N, N, 1)), col, body); col = mix(col, rgb('14100e'), soot * 0.75)
    col = np.where((tag == 1)[..., None], rgb('2a1a10'), col); col = np.where((tag == 2)[..., None], rgb('d9c9a0'), col)
    finish('exvoto', h, col, glow, 0.78, 0.85, ('30301f', '54502f'), 0.25, rng)


def albatre(rng):
    big = noise(rng, 300, 1.4)
    h = big * 90 + noise(rng, 90, 1.5) * 14
    v = warp(noise(rng, 340, 1.4), (noise(rng, 160, 1.3) - 0.5) * 120, (noise(rng, 160, 1.3) - 0.5) * 120)
    vein = 1 - step(0, 0.016, np.abs(v - 0.5)); fine = 1 - step(0, 0.008, np.abs(warp(noise(rng, 220, 1.2), (v - 0.5) * 120, 0) - 0.47))
    fold = np.abs(np.sin((XX + (noise(rng, 320, 1.7, (3, 1)) - 0.5) * 200) / N * np.pi * 2)) ** 1.4; h += fold * 46  # drapés, larges et mous
    h -= vein * 7
    col = ramp(big * 0.5 + noise(rng, 200, 1.5) * 0.5, 'a3b0ba', 'c6d0d6', 'eaeff0')
    col = mix(col, rgb('71808c'), fine * 0.35)
    glow = np.clip(vein * 0.9 + fine * 0.35, 0, 1) * step(0.35, 0.6, noise(rng, 200))
    finish('albatre', h, col, glow, 0.35 + 0.2 * noise(rng, 80), 0.8, None, 0, rng)


ALL = {'terre': terre, 'vase': vase, 'epaves': epaves, 'murs': murs, 'os': os_, 'racines': racines, 'gorge': gorge,
       'galets': galets, 'lavoir': lavoir, 'charpente': charpente, 'pont': pont, 'coques': coques, 'exvoto': exvoto, 'albatre': albatre}


def one(name):
    ALL[name](np.random.default_rng(list(ALL).index(name) + 41))


if __name__ == '__main__':
    names = [n for n in sys.argv[1:] if n in ALL] or list(ALL)
    with Pool(4) as pool:
        pool.map(one, names, chunksize=1)
