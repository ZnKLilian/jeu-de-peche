"""Matières des lieux sculptés de la descente : assets/textures/descente/<nom>_c.png et _n.png.

  python tools/descente/matieres.py [nom …]      (toutes par défaut ; numpy et opencv)

Elles habillent les sols, les racines et les pierres sculptés par tools/descente/<lieu>.py. Peintes comme à la gouache :
le relief est d'abord posé, la couleur suit le relief, puis de larges touches lissent le grain sans perdre les bords.
"""
import sys
from multiprocessing import Pool
import cv2
import numpy as np
from pinceaux import N, OUT, XX, YY, blur, cells, cord, mix, noise, ramp, rgb, stamp, step, tint, warp


def gouache(img, r):
    """Filtre de Kuwahara : chaque point prend la moyenne du quart de voisinage le plus calme (touches de pinceau)."""
    k = r * 2 + 2
    p = np.pad(img, ((k, k), (k, k), (0, 0)), mode='wrap').astype(np.float32)
    lum = p @ np.array([0.3, 0.55, 0.15], np.float32)
    size = (r + 1, r + 1)
    best = np.full(lum.shape, 1e9, np.float32); out = p.copy()
    for ax in (0, r):
        for ay in (0, r):
            m = cv2.blur(lum, size, anchor=(ax, ay)); v = cv2.blur(lum * lum, size, anchor=(ax, ay)) - m * m
            c = cv2.blur(p, size, anchor=(ax, ay))
            pick = v < best
            best = np.where(pick, v, best); out = np.where(pick[..., None], c, out)
    return out[k:-k, k:-k]


def write(name, h, col, rough, power=1.0, brush=4):
    """Ombres douces du relief, arêtes éclaircies, touches, puis écriture."""
    cav = np.clip((h - blur(h, 5)) / 8, -1, 1) * 0.45 + np.clip((h - blur(h, 26)) / 26, -1, 1) * 0.55
    shade = step(-0.8, 0.45, cav)
    cold = np.array([0.72, 0.86, 1.0], np.float32)          # les creux tirent vers le bleu, les arêtes vers le chaud
    col = col * (0.42 + 0.58 * shade)[..., None] * mix(np.ones(3, np.float32)[None, None] * cold, np.ones((1, 1, 3), np.float32), shade)
    col = col + (np.clip(cav, 0, 1) ** 1.5 * 0.16)[..., None] * np.array([1.0, 0.94, 0.78], np.float32)
    col = gouache(np.clip(col, 0, 1), brush)
    hs = blur(h, 1.2)
    gy = (np.roll(hs, -1, 0) - np.roll(hs, 1, 0)) * 0.5; gx = (np.roll(hs, -1, 1) - np.roll(hs, 1, 1)) * 0.5
    nz = 1.0 / np.sqrt(1 + (gx * power) ** 2 + (gy * power) ** 2)
    nrm = np.dstack([-gx * power * nz * 0.5 + 0.5, gy * power * nz * 0.5 + 0.5, np.broadcast_to(np.clip(rough, 0, 1), (N, N))])
    b = blur(h, 1); lo, hi = np.percentile(b, (3, 97)); high = np.clip((b - lo) / max(hi - lo, 1e-6), 0, 1)
    rgba = np.dstack([np.clip(col, 0, 1), high])    # alpha : hauteur, pour marier deux matières
    cv2.imwrite(OUT + name + '_c.png', cv2.cvtColor((rgba * 255 + 0.5).astype(np.uint8), cv2.COLOR_RGBA2BGRA))
    cv2.imwrite(OUT + name + '_n.png', cv2.cvtColor((nrm * 255 + 0.5).astype(np.uint8), cv2.COLOR_RGB2BGR))
    print(name)


def glaise(rng):
    """Berge coupée : grands lits de terre et d'argile, marches usées, cailloux roulés, quelques radicelles."""
    wave = (noise(rng, 420, 1.9) - 0.5) * 130 + (noise(rng, 110, 1.7) - 0.5) * 22
    v = ((YY + wave) / N) % 1.0
    beds = np.sort((np.arange(6) + rng.uniform(-0.22, 0.22, 6)) / 6 % 1.0); idx = np.searchsorted(beds, v) % 6
    below = np.min(np.where(v[..., None] >= beds, v[..., None] - beds, v[..., None] - beds + 1), axis=-1) * N     # px sous le haut du lit
    out = rng.uniform(0, 26, 6)[idx]
    lump = noise(rng, 150, 1.8)
    h = blur(out.astype(np.float32), 4) + step(0, 14, below) * 12 - step(40, 170, below) * 10 + lump * 46 + noise(rng, 34, 1.5) * 9
    tag = np.zeros((N, N), int); g = blur(h, 16)
    for i in range(34):
        k = rng.integers(0, 6); x = rng.random() * N; y = (beds[k] * N - wave[0, int(x)] + rng.uniform(20, 90)) % N; r = rng.uniform(7, 30)
        for o in (-0.35, 0.0, 0.35):
            stamp(h, tag, i + 1, x + o * r * 1.5, y + rng.normal(0, 1), r * (1 - 0.3 * abs(o)), g[int(y), int(x)] + 1, 0.5)
    for i in range(12):
        cord(h, tag, 200 + i, rng, rng.random() * N, rng.random() * N, np.pi / 2 + rng.normal(0, 0.3), rng.uniform(90, 300), rng.uniform(2.0, 4.0), 1.0, g.mean() + 26, 0.10, np.pi / 2)
    tones = np.stack([rgb(c) for c in ('5a4a37', '6f5b42', '4a4238', '7b6a4e', '5f5a48', '534233')])
    col = tones[idx]; col = cv2.GaussianBlur(np.pad(col, ((12, 12), (12, 12), (0, 0)), mode='wrap'), (0, 0), 1.6)[12:-12, 12:-12]
    col = mix(col, ramp(noise(rng, 220, 1.7), '3f362b', '665741', '877556'), np.float32([[0.30]])) * (0.86 + 0.26 * lump)[..., None]
    col = col * (1 + 0.20 * step(16, 2, below) - 0.22 * step(0, 30, below) * step(90, 30, below))[..., None]
    col = np.where(((tag > 0) & (tag < 200))[..., None], ramp(noise(rng, 90, 1.5), '6c6e64', '98968a') * tint(rng, tag, 0.16), col)
    col = np.where((tag >= 200)[..., None], rgb('8d7550') * tint(rng, tag, 0.15), col)
    write('glaise', h, col, 0.80 - 0.16 * noise(rng, 90), 0.75, 5)


def limon(rng):
    """Fond d'étang : vase claire en vaguelettes molles, gravier, débris de feuilles, éclats de coquille."""
    soft = noise(rng, 210, 1.6); rip = np.sin((YY * 0.8 + XX * 0.35 + (noise(rng, 260, 1.5) - 0.5) * 380) / N * np.pi * 2 * 9)
    h = soft * 70 + (rip * 0.5 + 0.5) * 9 * step(0.35, 0.65, noise(rng, 240)) + noise(rng, 26, 0.8) * 7
    tag = np.zeros((N, N), int); g = blur(h, 8); hue = rng.random(4096)
    patch = noise(rng, 170, 1.3); n = 1
    for i in range(900):
        x, y = rng.random(2) * N
        if patch[int(y), int(x)] < 0.52 + rng.normal(0, 0.06):
            continue
        stamp(h, tag, n, x, y, rng.uniform(3, 6) if rng.random() < 0.8 else rng.uniform(7, 15), g[int(y), int(x)] + 1, 0.6); n += 1
    col = ramp(soft * 0.65 + noise(rng, 60) * 0.35, '453f2d', '625a3e', '7d7350', '8b8461')
    col = np.where((tag > 0)[..., None], ramp(hue, '5c594c', '83806c', '9a8a68', '6b5a45', 'a9a48c')[tag % 4096], col)
    for i in range(120):   # débris couchés : feuilles défaites, brins
        x, y = rng.random(2) * N; a = rng.random() * np.pi; L = rng.uniform(9, 30); w = rng.uniform(1.6, 6)
        dx = (XX - x + N / 2) % N - N / 2; dy = (YY - y + N / 2) % N - N / 2
        u = dx * np.cos(a) + dy * np.sin(a); t = -dx * np.sin(a) + dy * np.cos(a) + 0.02 * u * u / max(L, 1) * 8
        m = step(1.0, 0.75, (u / L) ** 2 + (t / w) ** 2)
        h += m * 3.5; col = mix(col, rgb(rng.choice(['4d3520', '6a4a28', '38301f', '7a6236'])), m * 0.9)
    write('limon', h, col, 0.72 - 0.2 * soft, 0.8, 4)


def mousse(rng):
    """Mousse d'eau et algues courtes : des touffes en brins, du vert sombre au vert tendre."""
    d1, gap, ids = cells(rng, 15, 15, 1.0)
    puff = np.sqrt(np.clip(1 - (d1 / 62) ** 2, 0, 1))
    h = blur(puff.astype(np.float32), 3) * 46 + noise(rng, 180, 1.4) * 40
    tag = np.zeros((N, N), int); g = blur(h, 4)
    hue = rng.random(8192)
    for i in range(2600):
        x, y = rng.random(2) * N
        lean = np.arctan2(g[int(y + 6) % N, int(x)] - g[int(y - 6) % N, int(x)], g[int(y), int(x + 6) % N] - g[int(y), int(x - 6) % N]) + np.pi
        cord(h, tag, i + 1, rng, x, y, lean + rng.normal(0, 0.5), rng.uniform(16, 40), 3.0, 0.9, g[int(y), int(x)] + rng.uniform(0, 5), 0.10, None, 0.8)
    t = np.clip(puff * 0.35 + noise(rng, 220, 1.4) * 0.45 + hue[tag % 8192] * 0.30 - 0.05, 0, 1)
    col = ramp(t, '1f2f1d', '34502a', '557238', '86944a', 'b0a95c')
    write('mousse', h, col, 0.86, 0.8, 3)


def ecorce(rng):
    """Écorce de racine noyée (V le long de la racine) : longues côtes tordues, gerces, nœuds, reste de peau claire."""
    twist = (noise(rng, 420, 1.7, (3.2, 1)) - 0.5) * 230
    u = (XX + twist) / N * np.pi * 2
    rib = np.abs(np.sin(u * 5 + (noise(rng, 200, 1.4, (3, 1)) - 0.5) * 3)) ** 0.7
    fine = np.abs(np.sin(u * 17 + (noise(rng, 120, 1.2, (4, 1)) - 0.5) * 12))
    h = rib * 30 + fine * 9 + noise(rng, 60, 1.0, (3, 1)) * 16
    crack = step(0.70, 0.80, noise(rng, 90, 1.0, (5, 0.7)))
    h -= crack * 10
    for i in range(7):
        x, y, r = rng.random() * N, rng.random() * N, rng.uniform(26, 54)
        d = np.hypot((XX - x + N / 2) % N - N / 2, ((YY - y + N / 2) % N - N / 2) * 0.72)
        h += np.exp(-(d / r) ** 2) * 34 + np.sin(d / r * 9) * np.exp(-(d / r) ** 2 * 0.8) * 8 - np.exp(-(d / (r * 0.3)) ** 2) * 34
    col = ramp(rib * 0.55 + noise(rng, 150, 1.2, (2.5, 1)) * 0.45, '3d3024', '574430', '735b3f', '8a7150')
    skin = step(0.60, 0.70, noise(rng, 130, 1.2, (3, 1)))
    col = mix(col, ramp(fine, '7d7254', 'aa9d78'), skin * 0.55)
    col = mix(col, rgb('221a15'), crack * 0.6)
    write('ecorce', h, col, 0.78 - 0.2 * skin, 0.85, 4)


def caillou(rng):
    """Pierre roulée : grands plans doux, veines, taches de lichen d'eau."""
    d1, gap, ids = cells(rng, 5, 5, 1.0)
    plane = (rng.random(64) * 1.0)[ids]
    h = noise(rng, 200, 1.7) * 60 + noise(rng, 40, 1.1) * 12 + step(0, 26, gap) * 5
    vein = 1 - step(0, 0.018, np.abs(warp(noise(rng, 300, 1.5), (noise(rng, 120) - 0.5) * 80, 0) - 0.5))
    h += vein * 4
    col = ramp(noise(rng, 230, 1.5) * 0.6 + blur(plane.astype(np.float32), 9) * 0.4, '4e554f', '6d726a', '88897c', '7a7466')
    col = mix(col, rgb('b3ad97'), vein * 0.55)
    spot = step(0.64, 0.68, noise(rng, 60, 1.4)); h += spot * 3
    col = mix(col, ramp(noise(rng, 40), '5e6a4a', '8f955f'), spot * 0.55)
    write('caillou', h, col, 0.62 + 0.2 * noise(rng, 80), 0.75, 5)


def boue(rng):
    """Vase épaisse : nappes molles qui ont coulé, luisantes, avec des bulles crevées."""
    flow = warp(noise(rng, 300, 1.8, (2.2, 1)), (noise(rng, 220, 1.6) - 0.5) * 160, 0)
    lap = np.abs(np.sin(flow * np.pi * 6)) ** 0.6
    h = flow * 70 + lap * 16 + noise(rng, 40, 1.4) * 8
    tag = np.zeros((N, N), int); g = blur(h, 10)
    for i in range(60):
        x, y = rng.random(2) * N; r = rng.uniform(5, 20)
        d = np.hypot((XX - x + N / 2) % N - N / 2, (YY - y + N / 2) % N - N / 2) / r
        h += np.where(d < 1.5, np.exp(-((d - 1) * 4) ** 2) * r * 0.35 - np.exp(-(d * 1.5) ** 2) * r * 0.4, 0)
    col = ramp(flow * 0.55 + lap * 0.25 + noise(rng, 120, 1.5) * 0.25, '26261a', '3f3d28', '58543a', '6e6846')
    col = mix(col, rgb('4a5a30'), step(0.6, 0.75, noise(rng, 170, 1.5)) * 0.4)
    write('boue', h, col, 0.42 + 0.25 * noise(rng, 90), 0.8, 5)


def sable(rng):
    """Fond de sable gris roulé en rides, gravier fin, coquilles."""
    rip = np.sin((YY + (noise(rng, 330, 1.8) - 0.5) * 260) / N * np.pi * 2 * 13)
    h = np.abs(rip * 0.5 + 0.5) ** 1.4 * 6 + noise(rng, 260, 1.7) * 46 + noise(rng, 14, 0.8) * 3
    tag = np.zeros((N, N), int); g = blur(h, 6); hue = rng.random(4096)
    for i in range(420):
        x, y = rng.random(2) * N; stamp(h, tag, i + 1, x, y, rng.uniform(2.5, 9) , g[int(y), int(x)] + 1, 0.5)
    col = ramp(rip * 0.09 + 0.32 + noise(rng, 240, 1.6) * 0.45, '4f4b3f', '6f6a57', '8d8670', 'a89f85')
    col = np.where((tag > 0)[..., None], ramp(hue, '5a5b52', '8b897a', 'b3aa94', '6f6250')[tag % 4096], col)
    write('sable', h, col, 0.8, 0.8, 4)


def gravier(rng):
    """Lit de rivière : galets serrés de toutes tailles."""
    h = np.full((N, N), -20.0, np.float32); tag = np.zeros((N, N), int); n = 1
    for r0, count, z in ((10, 1500, -10), (20, 520, -4), (36, 170, 0), (58, 34, 4)):
        for i in range(count):
            x, y = rng.random(2) * N; r = r0 * rng.uniform(0.7, 1.3); a = rng.random() * 3.14
            for k in (-1, 0, 1):
                stamp(h, tag, n, x + np.cos(a) * r * 0.36 * k, y + np.sin(a) * r * 0.36 * k, r, z + rng.uniform(-1, 1), 0.5)
            n += 1
    hue = rng.random(8192); col = ramp(hue, '4c5752', '737b71', '908a76', '5e574b', '3f4a4c', '848f86')[tag % 8192] * (0.82 + 0.36 * noise(rng, 50, 1.4))[..., None]
    col = np.where((tag == 0)[..., None], rgb('2a2c26'), col)
    write('gravier', h, col, 0.5 + 0.25 * noise(rng, 80), 0.8, 4)


def pave(rng):
    """Pavés usés, joints de vase."""
    row = (YY / N * 9).astype(int); cx = (XX / N * 7 + (row % 2) * 0.5 + 0.12 * np.sin(row * 2.1)) % 7; ci = cx.astype(int)
    wob = (noise(rng, 90, 1.5) - 0.5) * 0.16
    dx = np.minimum(cx - ci, 1 - (cx - ci)) + wob; fy = YY / N * 9 - row; dy = np.minimum(fy, 1 - fy) + wob
    body = step(0.035, 0.17, np.minimum(dx * 1.25, dy)); ids = row * 7 + ci
    h = body * 34 + (rng.random(64) * 12)[ids % 64] * body + noise(rng, 60, 1.4) * 10
    col = ramp(rng.random(64)[ids % 64] * 0.6 + noise(rng, 90, 1.5) * 0.4, '4d4f4a', '6a6a60', '86816f', '706452')
    col = mix(ramp(noise(rng, 40), '2f2e22', '47452f'), col, body)
    write('pave', h, col, 0.62, 0.9, 5)


def moellon(rng):
    """Pierre taillée, grain large, éclats et coulures."""
    h = noise(rng, 260, 1.8) * 46 + noise(rng, 50, 1.3) * 12
    chip = step(0.66, 0.72, noise(rng, 80, 1.3)); h -= chip * 9
    col = ramp(noise(rng, 280, 1.6) * 0.6 + noise(rng, 60, 1.3) * 0.4, '5b594f', '7b766a', '948d7c', 'a79d88')
    col = mix(col, rgb('57544a'), chip * 0.5)
    run = step(0.60, 0.78, noise(rng, 120, 1.4, (6, 1))); col = mix(col, rgb('4b4f3f'), run * 0.40)
    write('moellon', h, col, 0.74, 0.8, 5)


def ossements(rng):
    """Os entassés dans la terre noire : longs os, têtes d'os, quelques crânes à demi pris."""
    h = np.full((N, N), -26.0, np.float32) + noise(rng, 120, 1.3) * 16; tag = np.zeros((N, N), int); n = 1
    for layer in range(3):
        for i in range(95):
            x, y = rng.random(2) * N; a = rng.normal(0, 0.45) + (np.pi if rng.random() < 0.5 else 0) + (np.pi / 2 if rng.random() < 0.18 else 0)
            L = rng.uniform(90, 210); r = rng.uniform(8, 14); z = -14 + layer * 9 + rng.uniform(-3, 3)
            ex, ey, _ = cord(h, tag, n, rng, x, y, a, L, r, r * 0.95, z, 0.006, None, 0.75)
            for px, py in ((x, y), (ex, ey)):
                for s in (-1, 1):
                    stamp(h, tag, n, px - np.sin(a) * r * 0.75 * s, py + np.cos(a) * r * 0.75 * s, r * 1.05, z + 2, 0.8)
            n += 1
    for i in range(12):
        x, y = rng.random(2) * N; r = rng.uniform(38, 54); stamp(h, tag, n, x, y, r, 6, 0.75)
        for sx in (-0.36, 0.36):
            d = np.hypot((XX - x - sx * r + N / 2) % N - N / 2, ((YY - y - 0.12 * r + N / 2) % N - N / 2) * 0.9) / (r * 0.27); h -= np.exp(-d ** 4) * r * 0.8
        d = np.hypot(((XX - x + N / 2) % N - N / 2) * 1.7, (YY - y - 0.52 * r + N / 2) % N - N / 2) / (r * 0.18); h -= np.exp(-d ** 2) * r * 0.45
        n += 1
    hue = rng.random(4096); col = ramp(hue[tag % 4096] * 0.7 + noise(rng, 70, 1.4) * 0.3, '7d745a', 'a1967a', 'bdb396', '8f8a6c')
    col = np.where((tag == 0)[..., None], ramp(noise(rng, 50), '1f1d18', '34302a'), col)
    write('ossements', h, col, 0.7, 0.85, 3)


def chair(rng):
    """Muqueuse : grands plis mouillés, veines, papilles."""
    fold = warp(noise(rng, 420, 1.9, (1, 1.8)), (noise(rng, 300, 1.7) - 0.5) * 200, (noise(rng, 300, 1.7) - 0.5) * 120)
    ridge = blur((1 - np.abs(np.sin(fold * np.pi * 3.2))).astype(np.float32), 5)
    h = (1 - ridge) * 66 + noise(rng, 90, 1.6) * 14; tag = np.zeros((N, N), int); g = blur(h, 9)
    for i in range(260):
        x, y = rng.random(2) * N
        if g[int(y), int(x)] > g.mean():
            stamp(h, tag, 1, x, y, rng.uniform(4, 11), g[int(y), int(x)] + 1, 0.6)
    vein = np.full((N, N), -40, np.float32); vt = np.zeros((N, N), int)
    for i in range(16):
        cord(vein, vt, 1, rng, rng.random() * N, rng.random() * N, rng.random() * 6.28, rng.uniform(300, 700), rng.uniform(4, 8), 2, 0, 0.09)
    v = blur(step(-2, 4, vein).astype(np.float32), 2); h += v * 5
    col = ramp((1 - ridge) * 0.65 + noise(rng, 120, 1.5) * 0.35, '3a0f14', '6a2222', '96403a', 'b8685a')
    col = np.where((tag > 0)[..., None], rgb('b4695e') * 0.95, col); col = mix(col, rgb('5c1a30'), v * 0.55)
    write('chair', h, col, 0.26 + 0.2 * noise(rng, 80), 0.8, 5)


def marbre(rng):
    """Marbre pâle, veines grises, poli par l'eau."""
    v = warp(noise(rng, 420, 1.8), (noise(rng, 220, 1.5) - 0.5) * 180, (noise(rng, 220, 1.5) - 0.5) * 180)
    vein = 1 - step(0, 0.016, np.abs(v - 0.5)); fine = 1 - step(0, 0.007, np.abs(warp(noise(rng, 260, 1.5), (v - 0.5) * 200, 0) - 0.46))
    h = noise(rng, 340, 1.9) * 40 - vein * 3
    col = ramp(noise(rng, 300, 1.7) * 0.7 + blur(v.astype(np.float32), 12) * 0.3, 'a8b2b8', 'c8d0d2', 'e2e6e3')
    col = mix(col, rgb('7f8c96'), vein * 0.55); col = mix(col, rgb('98a4ab'), fine * 0.35)
    write('marbre', h, col, 0.30 + 0.2 * noise(rng, 120), 0.6, 5)


def ivoire(rng):
    """Vieil os poli (V le long de l'os) : stries, gerçures, taches brunes."""
    grain = noise(rng, 160, 1.4, (7, 1)); h = grain * 16 + noise(rng, 260, 1.7) * 26
    crack = 1 - step(0, 0.010, np.abs(warp(noise(rng, 300, 1.4, (6, 1)), (noise(rng, 90, 1.3) - 0.5) * 40, 0) - 0.5)); h -= crack * 12
    col = ramp(noise(rng, 260, 1.6) * 0.6 + grain * 0.4, '8a7d5c', 'b5a884', 'd6ccaa', 'e6dec2')
    col = mix(col, rgb('6e5c3c'), step(0.62, 0.80, noise(rng, 130, 1.5)) * 0.45); col = mix(col, rgb('4a3d2a'), crack * 0.7)
    write('ivoire', h, col, 0.55, 0.8, 5)


ALL = {'ivoire': ivoire, 'glaise': glaise, 'limon': limon, 'mousse': mousse, 'ecorce': ecorce, 'caillou': caillou, 'boue': boue, 'sable': sable, 'gravier': gravier,
       'pave': pave, 'moellon': moellon, 'ossements': ossements, 'chair': chair, 'marbre': marbre}


def one(name):
    ALL[name](np.random.default_rng(list(ALL).index(name) + 101))


if __name__ == '__main__':
    names = [n for n in sys.argv[1:] if n in ALL] or list(ALL)
    with Pool(4) as pool:
        pool.map(one, names, chunksize=1)
