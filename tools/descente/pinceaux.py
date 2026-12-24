"""Pinceaux des matières de la descente (voir matieres.py) : bruits sans couture, cellules, boules, cordes, dégradés."""
import cv2
import numpy as np

N = 1024
OUT = 'assets/textures/descente/'
YY, XX = np.mgrid[0:N, 0:N].astype(np.float32)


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


def tint(rng, ids, amount, n=4096):
    return (1 + (rng.random(n) - 0.5) * 2 * amount)[ids % n][..., None]
