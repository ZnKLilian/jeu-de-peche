"""Modèles répétés des lieux sculptés : plantes, coquilles, champignons, os, cierges, blocs de pierre… Voir atelier.py.
Couleur peinte sur les sommets ; l'alpha dit la souplesse (plantes) ou ce qui luit (champignons, cierges, bulbes)."""
import numpy as np
from atelier import F, Shape, icosphere, lattice, noise, normals, ramp, rgb, ribbon, smin, spline, step, tube, unit  # noqa: F401


def leaf_colors(m, low, mid, high, flex=1.0, power=1.4):
    u = np.linspace(0, 1, m)
    return np.concatenate([ramp(u, low, mid, high), (u ** power * flex)[:, None]], 1)


def typha(seed):
    """Touffe de massettes, 6 m : longues feuilles vrillées, gaines brunes, quelques feuilles mortes cassées."""
    s = Shape(); r = np.random.default_rng(seed)
    for k in range(21):
        a = r.random() * 6.28; d = 0.05 + 0.26 * r.random() ** 0.7; base = np.array([np.cos(a) * d, -0.15, np.sin(a) * d])
        H = r.uniform(3.6, 6.4); out = np.array([np.cos(a), 0, np.sin(a)]); bow = r.uniform(0.10, 0.55) * H / 6
        dead = r.random() < 0.18
        pts = [base, base + out * bow * 0.15 + [0, H * 0.35, 0], base + out * bow * 0.55 + [0, H * 0.7, 0], base + out * bow * 1.6 + [0, H, 0]]
        if dead:
            H *= 0.6; pts = [base, base + [0, H * 0.4, 0] + out * 0.1, base + [0, H * 0.62, 0] + out * 0.35, base + [0, H * 0.42, 0] + out * 1.1]
        m = 11; path = spline(pts, m); u = np.linspace(0, 1, m)
        w = r.uniform(0.030, 0.050) * np.minimum(1, 0.75 + u * 1.2) * np.clip((1 - u) * 5, 0.04, 1)
        tone = r.random()
        col = leaf_colors(m, '6b5a38', ['34502f', '46602f', '555f33'][int(tone * 3)], ['6b8040', '5f7a3e', '8a8f4a'][int(tone * 3)]) if not dead \
            else leaf_colors(m, '5d4a30', '8a7446', 'a08a58')
        th = a + r.normal() * 0.8 + u * r.uniform(-1.6, 1.6)
        ribbon(s, path, w, col, np.stack([np.cos(th), 0 * th, np.sin(th)], -1), 0.35)
    for k in range(4):   # tiges
        a = r.random() * 6.28; base = np.array([np.cos(a) * 0.09, -0.1, np.sin(a) * 0.09]); tip = base + [r.normal() * 0.25, 6.3, r.normal() * 0.25]
        tube(s, spline([base, (base + tip) / 2 + r.normal(size=3) * 0.05, tip], 7), 0.026, 6, leaf_colors(7, '6b5a38', '5a7440', '7c9150'))
    return s


def ribbons(seed, count, height, width, cols, curl=0.5):
    """Herbe longue : rubans souples qui montent en ondulant."""
    s = Shape(); r = np.random.default_rng(seed)
    for k in range(count):
        a = r.random() * 6.28; d = 0.16 * r.random() ** 0.5; H = height * r.uniform(0.55, 1.0); base = np.array([np.cos(a) * d, -0.05, np.sin(a) * d]); out = np.array([np.cos(a), 0, np.sin(a)])
        side = np.cross(out, [0, 1, 0]); b = r.uniform(0.2, 1.0) * curl * H * 0.4; w1 = r.normal() * 0.10 * H
        path = spline([base, base + [0, H * 0.33, 0] + out * b * 0.25 + side * w1, base + [0, H * 0.68, 0] + out * b * 0.6 - side * w1, base + [0, H * 0.94, 0] + out * b * 1.3], 8)
        u = np.linspace(0, 1, 8); th = a + u * r.uniform(-2, 2)
        ribbon(s, path, r.uniform(0.7, 1.2) * width * np.clip((1 - u) * 4, 0.10, 1), leaf_colors(8, *cols[k % len(cols)], 1.0, 1.1), np.stack([np.cos(th), 0 * th, np.sin(th)], -1), 0.15)
    return s


def potamot(seed):
    """Potamot : une tige souple, des feuilles ovales ondulées, cuivrées en haut."""
    s = Shape(); r = np.random.default_rng(seed)
    for k in range(3):
        H = r.uniform(1.7, 3.0); a = r.random() * 6.28; o = np.array([np.cos(a), 0, np.sin(a)]) * r.uniform(0.15, 0.5)
        path = spline([[0, -0.05, 0], o * 0.4 + [0, H * 0.4, 0], o * 1.1 + [0, H * 0.75, 0], o * 1.3 + [0, H, 0]], 14)
        tube(s, path, np.linspace(0.016, 0.007, 14), 5, leaf_colors(14, '5b4a2c', '6e7a3c', '8d8a44', 1.0, 1.2))
        m = int(H * 8)
        for i in range(2, m):
            u = i / m; q = np.array([np.interp(u, np.linspace(0, 1, 14), path[:, j]) for j in range(3)]); th = i * 2.4 + k; out = np.array([np.cos(th), 0.35 + 0.5 * u, np.sin(th)])
            L = 0.30 * (1 - 0.45 * abs(u - 0.45)) * r.uniform(0.8, 1.2)
            leaf = spline([q, q + out * L * 0.5 + [0, 0.02, 0], q + out * L + [0, -0.10 * L, 0]], 6); v = np.linspace(0, 1, 6)
            c = np.concatenate([ramp(np.clip(0.15 + 0.75 * u + r.normal() * 0.1, 0, 1) + v * 0.1, '3e5a2c', '64803a', '9a8f42', 'a8713c'), np.full((6, 1), u ** 1.2)], 1)
            ribbon(s, leaf, 0.062 * np.sin(np.pi * np.clip(v * 0.94 + 0.06, 0, 1)) ** 0.7 + 0.002, c, [0, 1, 0], 0.18, 0.16, i)
    return s


def lettuce(seed):
    """Feuilles noyées du nénuphar : larges, minces, froissées comme une étoffe."""
    s = Shape(); r = np.random.default_rng(seed)
    for k in range(8):
        a = k * 0.785 + r.normal() * 0.25; L = r.uniform(0.55, 1.05); lift = r.uniform(0.35, 1.0); o = np.array([np.cos(a), 0, np.sin(a)]); side = np.array([-o[2], 0, o[0]])
        stem = spline([[0, -0.05, 0], o * L * 0.25 + [0, lift * 0.45, 0], o * L * 0.55 + [0, lift * 0.75, 0]], 5)
        tube(s, stem, 0.014, 4, leaf_colors(5, '6a5a34', '6c7a3e', '7c9048', 0.4))
        m, w = 8, 9; u = np.linspace(0, 1, m)[:, None]; v = np.linspace(-1, 1, w)[None]
        half = 0.36 * L * np.sin(np.pi * np.clip(u * 0.92 + 0.10, 0, 1)) ** 0.65; wave = 0.055 * L * np.sin(v * 9 + u * 11 + k) * np.abs(v) ** 1.5
        q = stem[-1] + o * (u * L * 0.95)[..., None] + side * (v * half)[..., None] + np.array([0, 1, 0]) * (0.16 * L * np.sin(u * 2.2) - 0.30 * L * u ** 2 + 0.10 * np.abs(v) * half + wave)[..., None]
        t = 0.25 + 0.5 * u + 0.25 * np.abs(v) + 0.15 * (np.abs(v) < 0.05)
        c = np.concatenate([ramp(np.broadcast_to(t, (m, w)), '3b5429', '5c7836', '8f9c4c'), np.broadcast_to(0.35 + 0.5 * u, (m, w))[..., None]], -1)
        s.add(q.reshape(-1, 3), lattice(m, w), c.reshape(-1, 4))
    return s


def curtain(seed):
    """Algues en filasse, accrochées en haut, qui pendent et ondulent."""
    s = Shape(); r = np.random.default_rng(seed)
    for k in range(26):
        x, z = r.uniform(-0.34, 0.34), r.normal() * 0.07; L = r.uniform(0.35, 1.15) * (1 - 0.8 * abs(x)); m = 6
        path = spline([[x, 0.06, z], [x + r.normal() * 0.04, -L * 0.5, z + 0.05], [x + r.normal() * 0.10, -L, z + r.normal() * 0.05]], m); u = np.linspace(0, 1, m)
        ribbon(s, path, 0.017 * np.clip((1 - u) * 3, 0.15, 1), leaf_colors(m, '3b4f28', '5f7a35', '93a04e', 0.8), [r.normal() * 0.6, 0, 1], 0.1)
    return s


def mussel():
    """Moule d'étang : deux valves entrouvertes, plantée dans la vase."""
    s = Shape()
    for side in (-1, 1):
        m, w = 7, 11; u = np.linspace(0, 1, m)[:, None]; t = np.linspace(0, 2 * np.pi, w)[None]
        x = np.cos(t) * u; y = np.sin(t) * u; dome = np.sqrt(np.clip(1 - u ** 2, 0, 1))
        q = np.stack([x * 0.115 * (1 + 0.15 * x), 0.03 + y * 0.062, side * (0.012 + dome * 0.034) + side * 0.02 * np.clip(y, -1, 1)], -1)
        c = np.concatenate([ramp(0.5 + 0.5 * np.sin(u * 15) * 0.5 + 0.2 * y, '2f3024', '55553a', '8a8458'), np.zeros((m, w, 1))], -1)
        s.add(q.reshape(-1, 3), lattice(m, w, side > 0), c.reshape(-1, 4))
    return s


def snail():
    """Limnée : une spire pointue."""
    s = Shape(); m = 34; u = np.linspace(0, 1, m); a = u * 2 * np.pi * 4.2; r = 0.050 * (1 - u) ** 1.25 + 0.002
    path = np.stack([np.cos(a) * r * 0.75, 0.035 + 0.13 * u ** 0.85, np.sin(a) * r * 0.75], 1)
    return tube(s, path, 0.046 * (1 - u) ** 1.1 + 0.003, 7, np.concatenate([ramp(0.5 + 0.4 * np.sin(u * 40), '6b5434', 'a58a58', 'd2bd8a'), np.zeros((m, 1))], 1))


def dead_leaf(seed, long):
    s = Shape(); r = np.random.default_rng(seed); L = 0.19 if long else 0.13; v = np.linspace(0, 1, 6)
    path = np.stack([(v - 0.5) * L * 2, 0.012 + 0.05 * (v - 0.5) ** 2 * r.uniform(0.5, 3), 0.02 * np.sin(v * 4)], 1)
    w = (0.030 if long else 0.062) * np.sin(np.pi * np.clip(v * 0.94 + 0.04, 0, 1)) ** 0.8 + 0.002
    return ribbon(s, path, w, np.concatenate([ramp(v * 0.6 + r.random() * 0.4, '4a3019', '7d5426', 'a87a38'), np.zeros((6, 1))], 1), [0, 1, 0], -0.25, 0.10, seed)


# --- Ce qui luit : l'alpha est un masque de lumière ------------------------------------------------------

def lathe(s, prof, sides, color, squash=1.0, bend=None):
    """Tour : `prof` (rayon, hauteur), `color` (n, 4)."""
    prof = np.asarray(prof, float); m = len(prof); a = np.linspace(0, 2 * np.pi, sides + 1)[None]
    q = np.stack([np.cos(a) * prof[:, :1], np.broadcast_to(prof[:, 1:], (m, sides + 1)), np.sin(a) * prof[:, :1] * squash], -1)
    if bend is not None:
        q = bend(q)
    s.add(q.reshape(-1, 3), lattice(m, sides + 1, True), np.repeat(np.asarray(color, float)[:, None], sides + 1, 1).reshape(-1, 4))
    return s


def mushroom(seed, low='6f6a4a', mid='a9a35a', high='d6d088'):
    """Champignon d'eau, 1 m : pied courbe, chapeau bosselé, lamelles qui luisent par-dessous."""
    s = Shape(); r = np.random.default_rng(seed); lean = np.array([r.normal() * 0.16, 0, r.normal() * 0.10]); top = np.array([0, 0.74, 0]) + lean
    path = spline([[0, -0.12, 0], [lean[0] * 0.1, 0.25, 0], [lean[0] * 0.7, 0.55, lean[2] * 0.6], top], 9); u = np.linspace(0, 1, 9)
    tube(s, path, 0.075 * (1 - 0.35 * u) + 0.05 * np.exp(-u * 9), 9, np.concatenate([ramp(0.3 + u * 0.6, low, mid, high), (0.05 + 0.30 * u ** 3)[:, None]], 1), 0.12, seed)
    R = r.uniform(0.36, 0.50); H = r.uniform(0.20, 0.34)
    prof = [(0.05, 0.02), (R * 0.55, -0.015), (R * 0.93, -0.05), (R, -0.035), (R * 0.97, 0.02), (R * 0.80, H * 0.55), (R * 0.48, H * 0.88), (0.0, H)]
    col = np.concatenate([ramp(np.array([0.9, 1.0, 0.9, 0.6, 0.35, 0.18, 0.25, 0.35]), '34321f', low, mid, high), np.array([[1.0, 1.0, 0.85, 0.5, 0.12, 0.05, 0.08, 0.12]]).T], 1)

    def bend(q):
        w = 1 + 0.10 * noise(q * 3.0 + seed, 1.2, seed % 9)[..., None]
        return q * w * np.array([1, 1, 1]) + top + np.array([0, 1, 0]) * (q[..., 0:1] * lean[0] * -1.2)
    lathe(s, prof, 20, col, 1.0, bend)
    for k in range(9):   # taches claires du chapeau
        a = r.random() * 6.28; d = r.uniform(0.15, 0.78) * R; y = H * (1 - (d / R) ** 2.4) * 0.97; p, t = icosphere(1); z = r.uniform(0.02, 0.045)
        s.add(p * [z, z * 0.5, z] + top + [np.cos(a) * d, y + 0.005 - np.cos(a) * d * lean[0] * 1.2, np.sin(a) * d], t, (*rgb(high), 0.75))
    return s


def candle(seed):
    """Cierge de 0,5 m, coulures de cire, flamme."""
    s = Shape(); r = np.random.default_rng(seed); h = r.uniform(0.32, 0.5); m = 6; u = np.linspace(0, 1, m)
    path = np.stack([0 * u, h * u - 0.02, 0 * u], 1)
    tube(s, path, 0.052 * (1 + 0.5 * np.exp(-u * 8)), 9, np.concatenate([ramp(0.35 + 0.6 * u, '8a7a58', 'c9b88c', 'f0e2b8'), (0.05 + 0.55 * u ** 2.5)[:, None]], 1), 0.22, seed)
    lathe(s, [(0.052, h - 0.02), (0.03, h - 0.03), (0.0, h - 0.035)], 9, np.tile([*rgb('f3e4b4'), 0.8], (3, 1)))
    lathe(s, [(0.0, h - 0.02), (0.017, h + 0.02), (0.021, h + 0.05), (0.012, h + 0.10), (0.0, h + 0.15)], 7, np.array([[*rgb('ff9a3c'), 1], [*rgb('ffb75a'), 1], [*rgb('ffd68a'), 1], [*rgb('ffe9b4'), 1], [*rgb('fff3d6'), 1]]))
    return s


def bulb(seed, cols=('4a1c12', 'a3401c', 'ffb060')):
    """Bulbe de sève suspendu, 1 m : une goutte veinée qui luit du dedans."""
    s = Shape(); u = np.linspace(0, 1, 12); prof = np.stack([0.30 * np.sin(np.pi * u ** 0.62) ** 0.9 + 0.012, -u], 1)
    col = np.concatenate([ramp(u, *cols), (0.10 + 0.90 * u ** 1.6)[:, None]], 1)
    return lathe(s, prof[::-1], 14, col[::-1], 0.92, lambda q: q * (1 + 0.07 * np.sin(np.arctan2(q[..., 2], q[..., 0]) * 6 + seed)[..., None] * [1, 0, 1]))


# --- Os et dents ---------------------------------------------------------------------------------------------

BONE = ('5e5642', '9c9274', 'cfc5a2')


def skull(seed):
    """Crâne, 0,5 m de haut."""
    p, t = icosphere(3); q = p * np.array([0.40, 0.42, 0.50]); x, y, z = p.T
    q[:, 2] -= 0.05 * step(-0.1, -0.7, y); jaw = step(-0.25, -0.7, y); q[:, 0] *= 1 - 0.34 * jaw; q[:, 2] += 0.06 * jaw * step(0.0, 0.6, z)
    dark = np.zeros(len(p))
    for cx, cy, rad, deep in ((-0.36, -0.02, 0.27, 0.20), (0.36, -0.02, 0.27, 0.20), (0.0, -0.36, 0.13, 0.10)):
        w = np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / rad ** 2) ** 1.6) * (z > 0); q[:, 2] -= deep * w; dark = np.maximum(dark, w)
    teeth = (np.abs(y + 0.68) < 0.10) & (z > 0.25); dark = np.maximum(dark, teeth * 0.45 * (np.sin(x * 42) > 0.2))
    c = ramp(0.62 + 0.3 * noise(p, 2.5, seed, 2) - 0.25 * (y < -0.4), *BONE) * (1 - 0.86 * dark)[:, None]
    return Shape().add(q + [0, 0.30, 0], t, np.concatenate([c, (dark * (np.abs(x) > 0.15) * (y > -0.25))[:, None]], 1))


def long_bone(seed):
    """Os long, 1 m, couché le long de x."""
    s = Shape(); u = np.linspace(-0.5, 0.5, 11); r = 0.045 + 0.055 * np.exp(-((np.abs(u) - 0.5) * 9) ** 2)
    c = np.concatenate([ramp(0.55 + 0.35 * np.cos(u * 6), *BONE), np.zeros((11, 1))], 1)
    tube(s, np.stack([u, 0.045 + 0.02 * np.cos(u * 3), 0 * u], 1), r, 8, c, 0.06, seed)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p, t = icosphere(1); s.add(p * 0.075 + [sx * 0.5, 0.05, sz * 0.055], t, (*ramp(0.8, *BONE), 0.0))
    return s


def tooth(seed):
    """Dent, 1 m : racine large, pointe courbée vers le dedans (-z)."""
    s = Shape(); u = np.linspace(0, 1, 12); r = np.random.default_rng(seed); k = r.uniform(0.18, 0.34)
    path = np.stack([0.05 * np.sin(u * 3 + seed), u - 0.12, -k * u ** 2], 1)
    c = np.concatenate([ramp(u, '6b3a2c', 'a68a62', 'd8caa0', 'f0e8cc'), np.zeros((12, 1))], 1)
    return tube(s, path, 0.20 * (1 - u) ** 0.72 + 0.006, 12, c, 0.10, seed, 1.0, 0.72)


# --- Taillé par des mains --------------------------------------------------------------------------------------

def block(seed, m=5):
    """Bloc de pierre aux arêtes usées, demi-tailles 1 : on l'étire à la pose."""
    g = np.linspace(-1, 1, m); P, T, count = [], [], 0; r = np.random.default_rng(seed)
    for ax in range(3):
        for sg in (-1, 1):
            a, b = np.meshgrid(g, g, indexing='ij'); q = np.empty((m, m, 3)); q[..., ax] = sg; q[..., (ax + 1) % 3] = a; q[..., (ax + 2) % 3] = b
            P.append(q.reshape(-1, 3)); T.append(lattice(m, m, sg < 0) + count); count += m * m
    p = np.concatenate(P); t = np.concatenate(T); k = 7.0
    n = unit(np.sign(p) * np.abs(p) ** k); l = (np.abs(p) ** k).sum(1) ** (1 / k)
    q = p / l[:, None] * (1 + 0.035 * noise(p + seed * 3.1, 1.3, seed % 9, 2))[:, None]
    return Shape().add(q, t, (1, 1, 0.5, 0.5), None, n)


def cloth(seed, w=1.3, h=1.7):
    """Drap pendu par le haut (y = 0), en plis, l'ourlet qui traîne dans l'eau."""
    s = Shape(); m, c = 13, 17; v = np.linspace(0, 1, m)[:, None]; u = np.linspace(-0.5, 0.5, c)[None]; r = np.random.default_rng(seed); f = r.uniform(4, 6)
    z = (0.05 + 0.10 * v) * np.sin(u * f * 6.28 / 2 + v * 1.4 + seed) + 0.05 * np.sin(u * 17 + v * 5) * v
    q = np.stack([np.broadcast_to(u * w * (1 - 0.10 * v ** 2), (m, c)), np.broadcast_to(-v * h - 0.06 * np.cos(u * 6.28) * (1 - v), (m, c)), z], -1)
    t = 0.72 + 0.28 * np.sin(u * f * 3.14 + v * 1.4 + seed); stain = np.clip(noise(q * 1.6 + seed, 1.0, seed % 7, 2) * 1.4 - 0.45, 0, 1) * v
    col = ramp(np.broadcast_to(t, (m, c)), '8c948f', 'c3c9bf', 'eef0e4') * (1 - 0.35 * stain[..., None])
    s.add(q.reshape(-1, 3), lattice(m, c), np.concatenate([col, np.broadcast_to(v ** 1.1, (m, c))[..., None]], -1).reshape(-1, 4))
    return s


def chain(s, path, size=0.07, color='4a4238'):
    """Chaîne le long d'une courbe."""
    path = np.asarray(path, float); L = np.linalg.norm(np.diff(path, axis=0), axis=1).sum(); m = max(int(L / (size * 1.5)), 2); q = spline(path, m); c = (*rgb(color), 0.0)
    for i in range(m - 1):
        t = unit(q[i + 1] - q[i]); a = unit(np.cross(t, [0.3, 0.2, 1.0])); b = np.cross(t, a)
        if i % 2:
            a = b
        w = np.linspace(0, 2 * np.pi, 9); mid = (q[i] + q[i + 1]) / 2
        tube(s, mid + t * (np.cos(w) * size)[:, None] + a * (np.sin(w) * size * 0.55)[:, None], size * 0.20, 5, c)
    return s


def weeping(seed, height=4.0, cols=('8c979c', 'c3cdd0', 'f2f5f2')):
    """Rameau pleureur : longues lianes à petites feuilles, qui pendent."""
    s = Shape(); r = np.random.default_rng(seed)
    for k in range(9):
        a = r.random() * 6.28; o = np.array([np.cos(a), 0, np.sin(a)]) * r.uniform(0.1, 0.55); H = height * r.uniform(0.5, 1.0); m = 12
        path = spline([[0, 0, 0], o * 0.6 + [0, -H * 0.2, 0], o + [0, -H * 0.6, 0], o * 1.1 + [0, -H, 0]], m); u = np.linspace(0, 1, m)
        tube(s, path, 0.010, 4, leaf_colors(m, cols[0], cols[0], cols[1]))
        for i in range(int(H * 6)):
            v = (i + 1) / (H * 6 + 1); q = np.array([np.interp(v, u, path[:, j]) for j in range(3)]); th = i * 2.4; d = np.array([np.cos(th) * 0.7, -0.75, np.sin(th) * 0.7])
            lf = np.stack([q, q + d * 0.08, q + d * 0.17]); c = np.concatenate([ramp(np.array([0.3, 0.7, 1.0]), *cols), np.full((3, 1), v)], 1)
            ribbon(s, lf, np.array([0.006, 0.020, 0.002]), c, [np.cos(th), 0.4, np.sin(th)], 0.1)
    return s


def window(seed):
    """Fenêtre à petits carreaux, éclairée du dedans : 0,8 m de large, 1 m de haut, posée contre un mur (vers +z)."""
    s = Shape(); r = np.random.default_rng(seed)
    q = np.array([[-0.36, -0.46, 0.02], [0.36, -0.46, 0.02], [-0.36, 0.46, 0.02], [0.36, 0.46, 0.02], [0, -0.05, 0.03]]); hot = ramp(np.array([0.45, 0.5, 0.35, 0.3, 1.0]), 'c8742a', 'f0a848', 'ffe0a0')
    s.add(q, [[0, 1, 4], [1, 3, 4], [3, 2, 4], [2, 0, 4]], np.concatenate([hot, np.ones((5, 1))], 1))
    b = block(1); p, n, uv, c, t = b.arrays()
    for x, y, w, h in ((-0.40, 0, 0.05, 0.52), (0.40, 0, 0.05, 0.52), (0, 0.50, 0.46, 0.05), (0, -0.52, 0.50, 0.06), (0, 0, 0.022, 0.46), (0, 0.10, 0.36, 0.022), (0, -0.20, 0.36, 0.018)):
        s.add(p * [w, h, 0.05] + [x, y, 0.04], t, (*ramp(0.4 + 0.3 * r.random(), '2e241a', '5a4630'), 0.0), None, n)
    return s


# --- Les profondeurs ------------------------------------------------------------------------------------------

def shell(seed, cols=('8c7f86', 'd9c9cc', 'fbeff0')):
    """Coquille géante, 1 m, ouverte vers +z : deux valves côtelées, une nacre au creux."""
    s = Shape(); r = np.random.default_rng(seed); m, w = 12, 29; u = np.linspace(0, 1, m)[:, None]; t = np.linspace(-1.35, 1.35, w)[None]
    for up in (0, 1):
        rib = 1 + 0.055 * np.cos(t * 15) * u; R = u * rib; x = np.sin(t) * R; fan = np.cos(t) * R; lift = 0.34 * np.sin(np.clip(u, 0, 1) * np.pi * 0.62) - 0.05 * np.cos(t * 15) * u
        a = -0.95 if up else 0.12; q = np.stack([x, -0.02 + fan * np.sin(-a) + (lift if up else -lift) * np.cos(a) + (0.03 if up else 0), fan * np.cos(a) - 0.45 + (lift * np.sin(-a) * -1 if up else 0)], -1)
        c = ramp(np.broadcast_to(0.35 + 0.5 * u + 0.15 * np.cos(t * 15), (m, w)), *cols); g = np.broadcast_to(0.05 + 0.25 * (1 - u) ** 2, (m, w))
        s.add(q.reshape(-1, 3), lattice(m, w, bool(up)), np.concatenate([c, g[..., None]], -1).reshape(-1, 4))
    return s


def ball(level=3, cols=('b9a9b4', 'f3e6ea', 'ffffff'), glow=0.6):
    """Perle, 1 m de rayon : un orient qui tourne, une lueur au cœur."""
    p, t = icosphere(level); k = 0.5 + 0.5 * np.sin(p[:, 1] * 3 + p[:, 0] * 2 + noise(p, 1.4, 3, 2) * 1.5)
    return Shape().add(p, t, np.concatenate([ramp(0.3 + 0.6 * k, *cols), np.full((len(p), 1), glow)], 1))


def crystal(seed, cols=('3b2f5e', '8a74c8', 'e6dcff')):
    """Gerbe de cristaux, 1 m : prismes à six pans, pointes claires."""
    s = Shape(); r = np.random.default_rng(seed)
    for k in range(8):
        a = r.random() * 6.28; tilt = r.uniform(0.05, 0.85) * (k > 0); d = unit(np.array([np.cos(a) * tilt, 1, np.sin(a) * tilt])); L = (1.0 if k == 0 else r.uniform(0.3, 0.75)); w = L * r.uniform(0.09, 0.14)
        x = unit(np.cross(d, [0.3, 0.1, 1])); z = np.cross(d, x); ring = [np.stack([np.cos(b) * x + np.sin(b) * z for b in np.arange(6) * np.pi / 3 + 0.2])]
        for i in range(6):   # faces nettes : chaque pan a ses points
            e0, e1 = ring[0][i], ring[0][(i + 1) % 6]; p = np.array([e0 * w * 0.8 - d * 0.08, e1 * w * 0.8 - d * 0.08, e0 * w + d * L * 0.74, e1 * w + d * L * 0.74, d * L + (e0 + e1) * w * 0.12])
            shade = 0.12 * np.sin(i * 2.1 + k); c = np.concatenate([ramp(np.clip(np.array([0.05, 0.05, 0.55, 0.55, 1.0]) + shade, 0, 1), *cols), np.array([[0.15, 0.15, 0.45, 0.45, 1.0]]).T], 1)
            s.add(p, [[0, 1, 2], [1, 3, 2], [2, 3, 4]], c)
    return s


def egg(seed, cols=('6a3a20', 'd08a4a', 'ffe2a8')):
    """Œuf translucide, 1 m : une peau veinée, quelque chose de sombre dedans, un œil qui la regarde."""
    p, t = icosphere(3); q = p * [0.36, 0.5, 0.36]; q[:, 0] *= 1 - 0.18 * p[:, 1]; q[:, 2] *= 1 - 0.18 * p[:, 1]; r = np.random.default_rng(seed)
    d = np.hypot(p[:, 0] - 0.12 * np.sin(seed), (p[:, 1] + 0.12) * 0.8); body = step(0.62, 0.35, d) * (p[:, 2] > 0); eye = step(0.20, 0.14, np.hypot(p[:, 0] - 0.10, p[:, 1] - 0.02)) * (p[:, 2] > 0); pupil = step(0.055, 0.035, np.abs(p[:, 0] - 0.10)) * eye
    vein = np.clip(1 - np.abs(noise(p, 2.6, seed % 9, 3)) * 7, 0, 1); k = np.clip(0.55 + 0.35 * p[:, 1] - 0.55 * body - 0.25 * vein, 0, 1); c = ramp(k, *cols); c = c * (1 - 0.6 * body[:, None]) + eye[:, None] * (rgb('ff5a28') - c * 0.4) * (1 - pupil[:, None])
    return Shape().add(q + [0, 0.42, 0], t, np.concatenate([c, np.clip(0.30 + 0.5 * k - 0.25 * body + 0.6 * eye * (1 - pupil), 0, 1)[:, None]], 1))


def coin(seed):
    """Pièce de cuivre percée, 1 m de diamètre : posée à plat."""
    s = Shape(); m = 20; a = np.linspace(0, 2 * np.pi, m + 1); rings = [(0.16, 0.05), (0.18, 0.075), (0.42, 0.06), (0.46, 0.085), (0.5, 0.07), (0.5, 0.0)]
    q = np.stack([np.stack([np.cos(a) * r, np.full(m + 1, y), np.sin(a) * r], 1) for r, y in rings]); c = ramp(np.array([0.2, 0.9, 0.45, 1.0, 0.7, 0.2]), '4a2c16', 'a8652e', 'f0b868')
    return s.add(q.reshape(-1, 3), lattice(len(rings), m + 1, True), np.concatenate([np.repeat(c[:, None], m + 1, 1), np.repeat(np.array([0.0, 0.10, 0.03, 0.12, 0.05, 0.0])[:, None, None], m + 1, 1)], -1).reshape(-1, 4))


def book(seed, cover):
    """Registre, debout, 1 m de haut, le dos vers +z."""
    s = Shape(); r = np.random.default_rng(seed); p, n, uv, c, t = block(2, 3).arrays(); w = r.uniform(0.09, 0.17); k = ramp(np.array([0.5]), *cover)[0]
    s.add(p * [w, 0.5, 0.34] + [0, 0.5, 0], t, (*k, 0.0), None, n); s.add(p * [w * 0.80, 0.475, 0.335] + [0, 0.5, -0.03], t, (*rgb('c9b78c'), 0.0), None, n)
    for y in (0.22, 0.80):
        s.add(p * [w * 1.05, 0.014, 0.05] + [0, y, 0.31], t, (*rgb('c79a48'), 0.10), None, n)
    return s


def flower(seed, cols=('4d6a58', '9fc4b4', 'f4fbff')):
    """Asphodèle, 1 m : une hampe, une grappe d'étoiles blanches qui luisent. L'alpha est la lueur."""
    s = Shape(); r = np.random.default_rng(seed); path = spline([[0, -0.05, 0], [0.03, 0.4, 0.01], [r.normal() * 0.08, 1.0, 0.03]], 10); u = np.linspace(0, 1, 10)
    tube(s, path, np.linspace(0.013, 0.006, 10), 5, np.concatenate([ramp(u * 0.5, *cols), 0.03 + 0 * u[:, None]], 1))
    for k in range(6):   # feuilles du pied
        a = k * 1.05; o = np.array([np.cos(a), 0, np.sin(a)]); lf = spline([[0, 0, 0], o * 0.10 + [0, 0.22, 0], o * 0.30 + [0, 0.30, 0]], 6)
        ribbon(s, lf, 0.016 * np.array([1, 1, 0.9, 0.7, 0.4, 0.05]), np.concatenate([ramp(np.linspace(0, 0.4, 6), *cols), np.full((6, 1), 0.02)], 1), None, 0.3)
    for k in range(13):
        v = 0.45 + 0.55 * k / 12; q = np.array([np.interp(v, u, path[:, j]) for j in range(3)]); a = k * 2.4; o = np.array([np.cos(a), 0.35, np.sin(a)]); c0 = q + o * 0.055 * (1.3 - v * 0.6); z = 0.062 * (1.45 - v)
        f = unit(o); x = unit(np.cross(f, [0, 1, 0.01])); y = np.cross(x, f)
        for j in range(6):
            b = j * np.pi / 3; d = np.cos(b) * x + np.sin(b) * y; e = np.cos(b + 0.45) * x + np.sin(b + 0.45) * y; g = np.cos(b - 0.45) * x + np.sin(b - 0.45) * y
            s.add([c0, c0 + e * z * 0.5 + f * z * 0.2, c0 + d * z + f * z * 0.1, c0 + g * z * 0.5 + f * z * 0.2], [[0, 1, 2], [0, 2, 3]], np.concatenate([ramp(np.array([0.7, 0.9, 1.0, 0.9]), *cols), np.array([[1.0, 0.7, 0.55, 0.7]]).T], 1))
    return s


def thread(seed, height=6.0):
    """Fil tendu, une petite boucle ou un hameçon au bout. Pend de y = 0."""
    s = Shape(); m = 8; u = np.linspace(0, 1, m); c = np.concatenate([ramp(0.4 + 0.6 * u, '8f9aa0', 'dfe8ea', 'ffffff'), (0.25 + 0.75 * u ** 3)[:, None]], 1)
    tube(s, np.stack([0 * u, -u * height, 0 * u], 1), 0.007, 4, c); a = np.linspace(0, 4.4, 12)
    return tube(s, np.stack([0.055 * np.sin(a), -height - 0.05 - 0.055 * (1 - np.cos(a)) , 0 * a], 1), np.linspace(0.010, 0.004, 12), 5, (*rgb('e8e2cc'), 0.6))


def bell(seed):
    """Cloche de bronze verdi, 1 m de haut, anse en haut (y = 0), battant dedans : pend vers le bas."""
    s = Shape(); prof = np.array([(0.0, -0.06), (0.16, -0.06), (0.25, -0.10), (0.29, -0.20), (0.31, -0.40), (0.35, -0.60), (0.42, -0.78), (0.50, -0.90), (0.54, -0.97), (0.53, -1.0), (0.47, -0.97), (0.40, -0.82), (0.30, -0.5), (0.24, -0.2), (0.0, -0.14)])
    fine = np.stack([np.interp(np.linspace(0, 14, 57), np.arange(15), prof[:, j]) for j in (0, 1)], 1); y = fine[:, 1]; out = np.arange(57) < 37
    for c in (-0.17, -0.24, -0.66, -0.71, -0.88):   # cordons
        fine[:, 0] += out * 0.012 * np.exp(-((y - c) / 0.010) ** 2)
    k = np.clip(0.42 + 0.30 * noise(np.stack([fine[:, 0] * 3 + seed, y * 4, 0 * y], 1), 1.0, seed % 9, 3) + 0.25 * (out & (np.abs(y + 0.94) < 0.05)), 0, 1)
    lathe(s, fine, 34, np.concatenate([ramp(k, '1d3a34', '3f7f70', 'b98a4a') * np.where(out, 1.0, 0.45)[:, None], np.where(out, 0.02, 0.10)[:, None]], 1))
    a = np.linspace(0, np.pi, 9); tube(s, np.stack([np.cos(a) * 0.10, -0.08 + np.sin(a) * 0.13, 0 * a], 1), 0.030, 8, (*rgb('4d5c48'), 0.0))
    tube(s, [[0, -0.2, 0], [0.02, -0.6, 0.0], [0.05, -0.98, 0.02]], 0.020, 6, (*rgb('3a2f22'), 0.0)); p, t = icosphere(2)
    return s.add(p * 0.075 + [0.05, -1.0, 0.02], t, (*rgb('6a5030'), 0.05))


def mirror(seed, who=True):
    """Miroir ovale sur pied, 1 m de haut, face vers +z. Dans la glace : la même pièce, et quelqu'un. L'alpha est la lueur."""
    s = Shape(); rows, cols = 60, 45; v = np.linspace(-1, 1, rows)[:, None]; u = np.linspace(-1, 1, cols)[None]; W, H, Y = 0.30, 0.43, 0.54
    x = np.broadcast_to(u * np.sqrt(np.clip(1 - v ** 2, 0, 1)), (rows, cols)); y = np.broadcast_to(v, (rows, cols)); sheen = 0.5 + 0.5 * np.sin((x * 1.4 + y) * 2.6 + seed); k = np.clip(0.42 + 0.30 * sheen + 0.18 * y, 0, 1)
    c = ramp(k, '2a3448', '8fa4c2', 'f2f7ff'); g = 0.30 + 0.55 * k
    if who:   # une silhouette encapuchonnée, qui ne regarde pas comme il faudrait
        dx = x - 0.12 * np.sin(seed * 1.7); head = step(1.10, 0.92, np.hypot(dx / 0.24, (y - 0.36) / 0.28)); body = step(0.36, 0.26, y) * step(0.03, -0.03, np.abs(dx) - 0.22 - 0.26 * np.clip((0.34 - y) / 0.9, 0, 1) ** 0.7); dark = np.maximum(head, body)
        face = step(1.15, 0.85, np.hypot(dx / 0.115, (y - 0.34) / 0.165)); eye = np.maximum(step(1.3, 0.7, np.hypot((dx - 0.045) / 0.028, (y - 0.36) / 0.030)), step(1.3, 0.7, np.hypot((dx + 0.045) / 0.028, (y - 0.36) / 0.030)))
        for m, t, l in ((dark, '05070c', 0.0), (face, 'b4bec8', 0.22), (eye, '05070c', 0.0)):
            c = c * (1 - m[..., None]) + rgb(t) * m[..., None]; g = g * (1 - m) + l * m
    s.add(np.stack([x * W, Y + y * H, np.full((rows, cols), 0.012)], -1).reshape(-1, 3), lattice(rows, cols, True), np.concatenate([c, g[..., None]], -1).reshape(-1, 4))
    a = np.linspace(0, 2 * np.pi, 61); wave = 1 + 0.018 * np.cos(a * 16); frame = np.stack([np.cos(a) * (W + 0.018) * wave, Y + np.sin(a) * (H + 0.018) * wave, 0 * a], 1); col = np.concatenate([ramp(0.55 + 0.4 * np.cos(a * 16), '5b5f6c', 'a9b0bf', 'eef2f8'), np.full((61, 1), 0.06)], 1)
    tube(s, frame, 0.026, 8, col)
    for sx in (-1, 1):   # montants et pieds
        tube(s, [[sx * 0.33, 0.86, -0.02], [sx * 0.355, 0.5, -0.02], [sx * 0.34, 0.04, -0.02]], 0.017, 7, (*rgb('8d94a3'), 0.03)); tube(s, [[sx * 0.34, 0.05, 0.0], [sx * 0.35, 0.03, 0.12], [sx * 0.36, 0.0, 0.19]], 0.017, 7, (*rgb('8d94a3'), 0.03)); tube(s, [[sx * 0.34, 0.05, 0.0], [sx * 0.35, 0.03, -0.12], [sx * 0.36, 0.0, -0.19]], 0.017, 7, (*rgb('8d94a3'), 0.03))
    tube(s, [[-0.34, 0.09, -0.02], [0, 0.075, -0.02], [0.34, 0.09, -0.02]], 0.014, 6, (*rgb('8d94a3'), 0.03)); top = np.linspace(0, 2 * np.pi, 13)
    return tube(s, np.stack([np.cos(top) * 0.035, 1.03 + np.sin(top) * 0.035, 0 * top], 1), 0.013, 6, (*rgb('d8deea'), 0.08))
