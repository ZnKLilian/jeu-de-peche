"""Matières du sol, au bord de l'eau : assets/textures/sol/<nom>_c.png (couleur, hauteur en alpha) et _n.png (relief, rugosité).

  python tools/sol/sol.py [pre|terre|rive|roche …]      (toutes par défaut ; numpy et opencv)

Mêmes pinceaux que les matières de la descente (tools/descente). Le shader du sol (shaders/ground.gdshader) ne garde que
leurs écarts à leur teinte moyenne et les pose sur les couleurs de la palette.
"""
import os
import sys
from multiprocessing import Pool

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "descente"))
import numpy as np

import matieres
from matieres import write
from pinceaux import N, XX, YY, blur, cells, cord, mix, noise, ramp, rgb, stamp, step

matieres.OUT = "assets/textures/sol/"


def near(x, y, r):
    """Fenêtre de rayon r autour d'un point, à travers les bords de la tuile : (indices, écarts en x et en y)."""
    k = int(r) + 2; xs, ys = np.arange(int(x) - k, int(x) + k + 1), np.arange(int(y) - k, int(y) + k + 1)
    return np.ix_(ys % N, xs % N), (xs - x)[None, :].astype(np.float32), (ys - y)[:, None].astype(np.float32)


def stick(h, col, rng, x, y, a, L, w, lift, tones, bend=.004):
    """Brindille ou brin couché."""
    q, dx, dy = near(x, y, L + 6); u = dx * np.cos(a) + dy * np.sin(a); t = -dx * np.sin(a) + dy * np.cos(a) + bend * u * u; m = step(1.0, .7, (u / L) ** 2 + (t / w) ** 2); h[q] += m * lift; col[q] = mix(col[q], np.broadcast_to(rgb(rng.choice(tones)), m.shape + (3,)) * (1 + .12 * np.sin(t * 2.4))[..., None], m * .95)


def leaf(h, col, rng, x, y, size, tones, wide=.42):
    """Feuille morte couchée : limbe, nervure, bord relevé."""
    a = rng.random() * 6.28; q, dx, dy = near(x, y, size * 1.25)
    u = (dx * np.cos(a) + dy * np.sin(a)) / size; v = (-dx * np.sin(a) + dy * np.cos(a)) / size + .10 * u * u; w = wide * np.sqrt(np.clip(1 - u * u, 0, 1)) * (1 - .35 * u); m = step(1.05, .88, np.abs(v) / np.maximum(w, 1e-3)) * (np.abs(u) < 1)
    vein = np.exp(-(v / .035) ** 2) + .6 * np.exp(-((((u * 5 + np.abs(v) * 4) % 1) - .5) / .10) ** 2); c = rgb(rng.choice(tones)); h[q] += m * (5 + 5 * np.abs(v) / wide - 1.5 * vein); col[q] = mix(col[q], c * (1 - .28 * np.clip(vein, 0, 1))[..., None] * (1 + .25 * u)[..., None], m * .95)


def pre(rng):
    """Pré ras : touffes d'herbe couchées, trèfle, mousse et feuilles mortes ; un peu de terre au creux."""
    d1, gap, ids = cells(rng, 9, 9, 1.0); puff = np.sqrt(np.clip(1 - (d1 / 96) ** 2, 0, 1)); h = blur(puff.astype(np.float32), 6) * 26 + noise(rng, 260, 1.5) * 44; tag = np.zeros((N, N), int); g = blur(h, 6); hue = rng.random(8192); flow = noise(rng, 420, 1.7) * 7
    for i in range(3600):                                                             # brins couchés dans le sens du vent
        x, y = rng.random(2) * N; cord(h, tag, i + 1, rng, x, y, flow[int(y), int(x)] + rng.normal(0, .7), rng.uniform(24, 62), 2.6, .8, g[int(y), int(x)] + rng.uniform(0, 7), .10, None, .8)
    earth = step(.30, .16, puff * .55 + noise(rng, 200, 1.4) * .5); t = np.clip(noise(rng, 240, 1.5) * .50 + hue[tag % 8192] * .42 + puff * .15 - .05, 0, 1); col = ramp(t, "3a4a2c", "566a3c", "748650", "98a066", "b4b078"); col = mix(col, ramp(noise(rng, 60), "3c3426", "5c4e38"), earth * (tag == 0) * .85)
    for i in range(150):                                                              # trèfles
        x, y = rng.random(2) * N; r = rng.uniform(9, 16); b = rng.random() * 6.28; z = g[int(y), int(x)] + 9
        for k in range(3):
            a = b + k * 2.094; cx, cy = x + np.cos(a) * r * .72, y + np.sin(a) * r * .72; q, dx, dy = near(cx, cy, r); d = np.hypot(dx, dy) / (r * .62); m = step(1.05, .85, d); pale = np.exp(-((np.hypot(dx + cx - x, dy + cy - y) / r - .75) / .13) ** 2); h[q] = np.where(m > .4, np.maximum(h[q], z + 5 * np.sqrt(np.clip(1 - d * d, 0, 1))), h[q]); col[q] = mix(col[q], rgb("55784a") * (1 + .30 * pale - .15 * d)[..., None], m * .92)
    for i in range(26):
        leaf(h, col, rng, *(rng.random(2) * N), rng.uniform(18, 38), ["7a5a34", "8c6e42", "5e4630", "94804e"])
    write("pre", h, col, .90 - .10 * noise(rng, 90), .62, 3)


def terre(rng):
    """Sentier de terre battue : plaques craquelées, gravillons, brindilles, empreintes à demi effacées."""
    d1, gap, ids = cells(rng, 8, 8, .95); soft = noise(rng, 280, 1.7); h = soft * 60 + noise(rng, 40, 1.2) * 9 + noise(rng, 12, .7) * 3; crack = step(9, 1.5, gap + (noise(rng, 60, 1.2) - .5) * 14) * step(.42, .62, noise(rng, 260, 1.5)); h -= crack * 8; tag = np.zeros((N, N), int); g = blur(h, 6); hue = rng.random(4096)
    for i in range(760):
        x, y = rng.random(2) * N; stamp(h, tag, i + 1, x, y, rng.uniform(2.5, 7) if rng.random() < .9 else rng.uniform(9, 19), g[int(y), int(x)] + .5, .55)
    for i in range(6):                                                                # empreintes de bottes
        x, y = rng.random(2) * N; a = rng.normal(1.57, .5); q, dx, dy = near(x, y, 96); u = (dx * np.cos(a) + dy * np.sin(a)) / 62; v = (-dx * np.sin(a) + dy * np.cos(a)) / (24 * (1 + .22 * np.sin(u * 2.2))); m = step(1.1, .75, np.hypot(u, v)); h[q] += -m * 9 + 5 * np.exp(-((np.hypot(u, v) - 1.12) / .14) ** 2) + m * 2.2 * np.sin(u * 22)
    col = ramp(soft * .55 + noise(rng, 80, 1.4) * .45, "4a3c2c", "6a563c", "86704e", "a08a64"); col = mix(col, rgb("2e2418"), crack * .7); col = np.where((tag > 0)[..., None], ramp(hue, "5a564c", "8c8472", "a89a7e", "6e5e4a")[tag % 4096], col)
    for i in range(34):
        stick(h, col, rng, *(rng.random(2) * N), rng.random() * 3.14, rng.uniform(16, 52), 2.4, 6, ["3e2e1e", "5e4830", "7a6444"])
    for i in range(9):
        leaf(h, col, rng, *(rng.random(2) * N), rng.uniform(18, 32), ["6a4e2e", "7e6238", "4e3a26"])
    write("terre", h, col, .92 - .18 * soft, .8, 3)


def rive(rng):
    """Rive : sable gris humide, galets roulés, bois flotté, coquilles et débris de roseaux."""
    rip = np.sin((YY + (noise(rng, 360, 1.8) - .5) * 330) / N * np.pi * 2 * 8); h = np.abs(rip * .5 + .5) ** 1.5 * 7 + noise(rng, 280, 1.7) * 50 + noise(rng, 14, .8) * 3; tag = np.zeros((N, N), int); g = blur(h, 6); hue = rng.random(4096); drift = noise(rng, 260, 1.4)
    for i in range(1500):
        x, y = rng.random(2) * N
        if drift[int(y), int(x)] + rng.normal(0, .10) > .50:
            stamp(h, tag, i + 1, x, y, rng.uniform(3, 9) if rng.random() < .86 else rng.uniform(12, 27), g[int(y), int(x)] + .5, .5)
    col = ramp(rip * .10 + .30 + noise(rng, 240, 1.6) * .46, "56503f", "786f59", "978b70", "b2a588"); col = np.where((tag > 0)[..., None], ramp(hue, "4e5450", "7c8078", "a29a86", "6a5e50", "b8b09a")[tag % 4096], col)
    for i in range(60):                                                               # brins de roseau et bois flotté
        w = rng.uniform(2, 5); stick(h, col, rng, *(rng.random(2) * N), rng.normal(0, .5), rng.uniform(20, 90), w, w * 1.6, ["8a7a56", "6a5a40", "a4946a", "4e4432"], .003)
    for i in range(18):                                                               # moules ouvertes
        x, y = rng.random(2) * N; a = rng.random() * 6.28; q, dx, dy = near(x, y, 18); u = (dx * np.cos(a) + dy * np.sin(a)) / 15; v = (-dx * np.sin(a) + dy * np.cos(a)) / 8.5; d = np.hypot(u, v); m = step(1.05, .88, d); h[q] += m * 5 * np.sqrt(np.clip(1 - d * d, 0, 1)); col[q] = mix(col[q], ramp(np.clip(.5 + .5 * np.sin(d * 14), 0, 1), "2e3440", "6e7480", "c8c4bc"), m * .95)
    write("rive", h, col, .86 - .22 * noise(rng, 120), .8, 3)


def roche(rng):
    """Rocher de la vallée : bancs inclinés, cassures, lichens et coulures."""
    lay = (YY + XX * .28 + (noise(rng, 380, 1.8) - .5) * 260) / N * 7; k = np.floor(lay); f = lay - k; bank = rng.random(64)[k.astype(int) % 7]; d1, gap, ids = cells(rng, 6, 9, 1.0); h = bank * 60 + step(0, .16, f) * 26 - step(.80, 1.0, f) * 16 + noise(rng, 200, 1.7) * 46 + noise(rng, 34, 1.1) * 12; crack = step(7, 1, gap + (noise(rng, 50, 1.2) - .5) * 10); h -= crack * 14
    col = ramp(bank * .35 + noise(rng, 240, 1.5) * .45 + step(0, .3, f) * .15, "4a4e4c", "666a66", "84857c", "a09c8c"); col = mix(col, rgb("26282a"), np.maximum(crack, step(.90, 1.0, f) * .8) * .7); lich = step(.60, .66, noise(rng, 90, 1.4)); h += lich * 4; col = mix(col, ramp(noise(rng, 36), "6c7a58", "a0a47c", "c4c0a0"), lich * .7); run = step(.60, .8, noise(rng, 120, 1.4, (5, 1))); col = mix(col, rgb("3e4440"), run * .35)
    write("roche", h, col, .80 + .10 * lich, .85, 4)


ALL = {"pre": pre, "terre": terre, "rive": rive, "roche": roche}


def one(name):
    matieres.OUT = "assets/textures/sol/"; ALL[name](np.random.default_rng(list(ALL).index(name) + 401))


if __name__ == "__main__":
    names = [n for n in sys.argv[1:] if n in ALL] or list(ALL)
    with Pool(3) as pool:
        pool.map(one, names, chunksize=1)
