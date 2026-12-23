"""Poissons et boss, lisses et texturés, dans le style du pêcheur : un modèle Blockbench et une texture par espèce.

  python tools/blockbench/poissons.py [espèce ...] [--jeu] [--brouillon]   (sans nom : toutes ; --jeu : écrit aussi la
  texture du jeu ; --brouillon : texture deux fois plus petite, pour les essais)

Formes et couleurs partent des mêmes fiches que le jeu (resources/fish/) : longueur, hauteur, largeur, teintes, barbillons.
Repère du jeu : tête vers +X, dos vers +Y ; le corps va de -L/2 (attache de la queue) à +L/2 (museau).
Écrit art/poissons/<espèce>.bbmodel.
"""
import glob
import math
import os
import re
import sys
import zlib
from multiprocessing import Pool

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bbkit import TAU, Model, tube, v3

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PALETTE = os.path.join(ROOT, "resources", "palette.tres")


# --- Outils ------------------------------------------------------------------------------------------------------

PERM = np.random.default_rng(20).permutation(256).astype(np.uint8)
VALUES = np.random.default_rng(21).random(256).astype(np.float32)


def _hash(ix, iy, iz, seed):
    """Nombre au hasard (0 à 1) par case, lu dans une table : bien plus rapide que des multiplications sur 64 bits."""
    a = PERM[(ix + seed * 37) & 255]
    a = PERM[(a + iy) & 255]
    return VALUES[PERM[(a + iz + seed) & 255]]


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(p, freq=1.0, seed=0):
    """Bruit de valeur 3D, de -1 à 1."""
    q = np.asarray(p, np.float32) * np.float32(1) * np.asarray(freq, np.float32)
    i = np.floor(q)
    f = q - i
    f = f * f * (3 - 2 * f)
    i = i.astype(np.int32)
    x, y, z = f[..., 0], f[..., 1], f[..., 2]
    ix, iy, iz = i[..., 0], i[..., 1], i[..., 2]
    out = np.float32(0)
    for dz in (0, 1):
        row = []
        for dy in (0, 1):
            a, b = _hash(ix, iy + dy, iz + dz, seed), _hash(ix + 1, iy + dy, iz + dz, seed)
            row.append(a + (b - a) * x)
        plane = row[0] + (row[1] - row[0]) * y
        out = out + plane * (z if dz else 1 - z)
    return out * 2 - 1


def fbm(p, freq=1.0, octaves=4, seed=0):
    out, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        out = out + amp * noise(p, freq * 2**o, seed + o * 17)
        tot += amp
        amp *= 0.5
    return out / tot

def curve(points, x):
    """Courbe lisse sans dépassement (cubique monotone) par des points (x, y) croissants en x."""
    p = np.asarray(points, float)
    X, Y = p[:, 0], p[:, 1]
    h, d = np.diff(X), np.diff(Y) / np.diff(X)
    m = np.zeros(len(X))
    m[0], m[-1] = d[0], d[-1]
    same = d[:-1] * d[1:] > 0
    w1, w2 = 2 * h[1:] + h[:-1], h[1:] + 2 * h[:-1]
    m[1:-1] = np.where(same, (w1 + w2) / np.where(same, w1 / np.where(same, d[:-1], 1) + w2 / np.where(same, d[1:], 1), 1), 0)
    x = np.clip(np.asarray(x, float), X[0], X[-1])
    i = np.clip(np.searchsorted(X, x, side="right") - 1, 0, len(h) - 1)
    f = (x - X[i]) / h[i]
    return (2 * f**3 - 3 * f**2 + 1) * Y[i] + (f**3 - 2 * f**2 + f) * h[i] * m[i] + (3 * f**2 - 2 * f**3) * Y[i + 1] + (f**3 - f**2) * h[i] * m[i + 1]


def lerp(a, b, t):
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def mix(a, b, t):
    t = np.clip(np.asarray(t, float), 0, 1)[..., None]
    return a * (1 - t) + np.asarray(b) * t


def full(c, like):
    return np.broadcast_to(np.asarray(c, float), like.shape + (3,)).copy()


def lay(*a):
    return np.stack(np.broadcast_arrays(*a), -1)


def scales(t, s, nt, ns, seed=0, size=0.74):
    """Écailles en quinconce, bord libre vers la queue. Renvoie (rayon dans l'écaille, teinte au hasard)."""
    x, y = t * nt, s * ns
    ix, iy = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
    best, rad, tone = np.full(x.shape, -1e9), np.ones(x.shape), np.zeros(x.shape)
    zero = np.zeros_like(ix)
    for dj in (-1, 0, 1):
        j = iy + dj
        for di in (-1, 0, 1, 2):
            i = ix + di
            cx, cy = i + 0.5 * (j % 2), j + 0.5
            r = np.hypot((x - cx) * 0.94, y - cy) / size
            hit = (r < 1) & (cx > best)
            best, rad = np.where(hit, cx, best), np.where(hit, r, rad)
            tone = np.where(hit, _hash(i, j, zero, seed), tone)
    return rad, tone


def window(s, t, s0, s1, t0, t1):
    """Lignes et colonnes du dessin où t et s tombent dans l'intervalle."""
    a, b = np.nonzero((t[:, 0] >= t0) & (t[:, 0] <= t1))[0], np.nonzero((s[0] >= s0) & (s[0] <= s1))[0]
    return None if len(a) == 0 or len(b) == 0 else np.s_[a[0]:a[-1] + 1, b[0]:b[-1] + 1]


def tres(path):
    """Fiche d'une espèce (.tres) : nombres, couleurs et texte."""
    out = {}
    for k, val in re.findall(r"^(\w+) = (.+)$", open(path, encoding="utf-8").read(), re.M):
        if val.startswith("Color("):
            out[k] = np.array([float(x) for x in val[6:-1].split(",")])
        elif re.fullmatch(r"-?[\d.]+", val):
            out[k] = float(val)
        else:
            out[k] = val.strip('&"')
    return out


class Atlas(Model):
    """Texture d'un poisson : le flanc occupe la colonne de gauche, le reste se range à côté."""
    def _pack(self, size):
        rects, slot, seen = [], [], {}
        for p in self.patches:
            if p["share"] not in seen:
                seen[p["share"]] = len(rects)
                rects.append(tuple(max(8, round(q * size / 1024)) for q in p["px"]))
            slot.append(seen[p["share"]])
        w0, h0 = rects[0]
        out = [(2, 2, w0, h0)] + [None] * (len(rects) - 1)
        x, y, row, left = w0 + 8, 2, 0, w0 + 8
        for i in sorted(range(1, len(rects)), key=lambda i: -rects[i][1]):
            w, h = rects[i]
            if x + w + 4 > size:
                x, y, row = left, y + row + 5, 0
            if y + h + 2 > size:
                raise SystemExit(f"{self.name} : texture trop petite ({rects[i]} ne tient plus)")
            out[i] = (x, y, w, h)
            x += w + 5
            row = max(row, h)
        self.scale = 0
        return [out[i] for i in slot]


# --- Le poisson --------------------------------------------------------------------------------------------------

# Profils : (t, hauteur) avec t de 0 (queue) à 1 (museau), hauteurs en parts de la hauteur du corps.
CYPRIN = dict(
    top=[(0, .150), (.08, .142), (.22, .250), (.40, .420), (.56, .500), (.68, .470), (.79, .385), (.89, .270), (.96, .165), (1, .10)],
    bot=[(0, -.150), (.08, -.140), (.22, -.235), (.40, -.420), (.55, -.500), (.70, -.480), (.80, -.415), (.90, -.300), (.96, -.215), (1, -.14)],
    wid=[(0, .20), (.08, .24), (.25, .56), (.45, .92), (.62, 1.0), (.78, .97), (.90, .78), (.97, .58), (1, .50)],
    cap=.085, power=2.15, gill=.775, eye=(.885, .085, .036), mouth=(.945, -.055, -.020, .0055), scales=(42, 11), line=.50,
    dorsal=[dict(a=.60, b=.42, h=[(0, .55), (.12, 1), (.45, .72), (1, .38)], size=.36, sweep=.55, rays=11)],
    anal=dict(a=.33, b=.18, h=[(0, .5), (.14, 1), (.5, .66), (1, .40)], size=.25, sweep=.65, rays=11),
    pect=dict(t=.735, y=-.27, len=.155, spread=.85, down=.55, out=.42), pelv=dict(t=.53, len=.135, spread=.8), tail=dict(len=.25, exp=1.35))

FAMILLES = {
    "cyprin": CYPRIN,
    "carpe": {**CYPRIN, "scales": (31, 8), "gill": .755, "eye": (.880, .075, .033), "mouth": (.940, -.120, -.075, .007), "cap": .10,
              "top": [(0, .165), (.08, .160), (.22, .290), (.40, .455), (.58, .500), (.70, .455), (.80, .360), (.90, .230), (.96, .125), (1, .04)],
              "dorsal": [dict(a=.665, b=.255, h=[(0, .45), (.07, 1), (.22, .74), (.6, .58), (1, .48)], size=.30, sweep=.55, rays=19)]},
    "perche": {**CYPRIN, "scales": (60, 17), "gill": .735, "eye": (.880, .105, .040), "mouth": (.885, -.075, -.115, .0065), "cap": .07, "line": .36, "spine": True,
               "bot": [(0, -.140), (.08, -.130), (.22, -.250), (.38, -.420), (.55, -.480), (.72, -.460), (.83, -.390), (.92, -.270), (1, -.13)],
               "dorsal": [dict(a=.685, b=.435, h=[(0, .55), (.16, .95), (.35, 1), (.7, .68), (1, .12)], size=.36, sweep=.32, rays=13, spiny=True, spot=True),
                          dict(a=.415, b=.215, h=[(0, .75), (.15, 1), (.6, .74), (1, .40)], size=.27, sweep=.45, rays=13)],
               "anal": dict(a=.33, b=.20, h=[(0, .6), (.18, 1), (.6, .70), (1, .40)], size=.24, sweep=.55, rays=9),
               "pelv": dict(t=.665, len=.150, spread=.75)},
    "brochet": {**CYPRIN, "scales": (92, 20), "gill": .690, "eye": (.835, .250, .027), "mouth": (.870, -.100, -.020, .0065), "cap": .045, "power": 2.5, "line": .45, "teeth": 7,
                "top": [(0, .190), (.10, .185), (.22, .380), (.40, .480), (.60, .500), (.72, .455), (.82, .370), (.90, .195), (.96, .120), (1, .085)],
                "bot": [(0, -.190), (.10, -.185), (.22, -.330), (.40, -.460), (.58, -.500), (.72, -.470), (.82, -.395), (.91, -.275), (.97, -.200), (1, -.15)],
                "wid": [(0, .26), (.10, .30), (.25, .75), (.45, 1.0), (.65, 1.0), (.78, .92), (.87, .72), (.94, .70), (1, .62)],
                "dorsal": [dict(a=.325, b=.165, h=[(0, .45), (.30, .92), (.60, 1), (1, .62)], size=.52, sweep=.50, rays=15)],
                "anal": dict(a=.295, b=.155, h=[(0, .45), (.30, .92), (.60, 1), (1, .60)], size=.46, sweep=.55, rays=14),
                "pect": dict(t=.665, y=-.36, len=.105, spread=.9, down=.6, out=.35), "pelv": dict(t=.475, len=.100, spread=.85), "tail": dict(len=.215, exp=1.3, wide=.115)},
    "salmo": {**CYPRIN, "scales": (110, 26), "gill": .765, "eye": (.895, .085, .029), "mouth": (.878, -.035, -.120, .0062), "cap": .085, "line": .48, "adipose": .235,
              "top": [(0, .190), (.08, .180), (.22, .290), (.40, .430), (.57, .500), (.70, .475), (.80, .405), (.90, .285), (.96, .170), (1, .08)],
              "bot": [(0, -.190), (.08, -.180), (.22, -.290), (.40, -.440), (.57, -.500), (.70, -.475), (.80, -.415), (.90, -.310), (.96, -.215), (1, -.13)],
              "dorsal": [dict(a=.585, b=.430, h=[(0, .6), (.15, 1), (.55, .76), (1, .42)], size=.40, sweep=.45, rays=12)],
              "anal": dict(a=.265, b=.165, h=[(0, .6), (.15, 1), (.55, .70), (1, .36)], size=.34, sweep=.55, rays=9),
              "pect": dict(t=.735, y=-.33, len=.135, spread=.8, down=.6, out=.38), "pelv": dict(t=.455, len=.105, spread=.75), "tail": dict(len=.200, exp=1.6, wide=.120)},
    "silure": {**CYPRIN, "scales": None, "gill": .765, "eye": (.905, .200, .012), "mouth": (.905, .010, -.060, .0085), "cap": .10, "power": 2.45, "line": .44,
               "top": [(0, .200), (.10, .240), (.30, .360), (.55, .470), (.70, .500), (.80, .455), (.90, .330), (.96, .230), (1, .15)],
               "bot": [(0, -.200), (.10, -.250), (.30, -.390), (.52, -.490), (.68, -.520), (.80, -.470), (.90, -.360), (.96, -.270), (1, -.17)],
               "wid": [(0, .12), (.10, .16), (.30, .42), (.52, .76), (.68, .98), (.80, 1.10), (.90, 1.10), (.97, .95), (1, .85)],
               "dorsal": [dict(a=.665, b=.625, h=[(0, .7), (.3, 1), (1, .55)], size=.42, sweep=.55, rays=5)],
               "anal": dict(a=.505, b=.030, h=[(0, .4), (.08, .85), (.4, 1), (.8, .86), (1, .55)], size=.36, sweep=.50, rays=46),
               "pect": dict(t=.735, y=-.24, len=.125, spread=1.0, down=.30, out=.62), "pelv": dict(t=.520, len=.070, spread=.9), "tail": dict(len=.125, exp=2, wide=.075)},
    "anguille": {**CYPRIN, "scales": None, "gill": .865, "eye": (.965, .190, .0095), "mouth": (.958, -.030, -.060, .0040), "cap": .030, "line": .46,
                 "top": [(0, .10), (.10, .260), (.30, .400), (.60, .490), (.80, .500), (.90, .440), (.96, .300), (1, .16)],
                 "bot": [(0, -.10), (.10, -.260), (.30, -.400), (.60, -.490), (.80, -.500), (.90, -.450), (.96, -.330), (1, -.20)],
                 "wid": [(0, .10), (.10, .35), (.30, .72), (.60, .96), (.82, 1.0), (.92, .86), (1, .62)],
                 "dorsal": [dict(a=.715, b=-.004, h=[(0, .15), (.12, .7), (.5, 1), (.80, .95), (1, .30)], size=.44, sweep=.55, rays=70)],
                 "anal": dict(a=.560, b=-.004, h=[(0, .15), (.12, .7), (.5, 1), (.80, .95), (1, .30)], size=.42, sweep=.55, rays=56),
                 "pect": dict(t=.850, y=-.06, len=.045, spread=1.1, down=.35, out=.55), "pelv": None, "tail": dict(len=.075, exp=2, wide=.024)},
}

# Ce qui distingue chaque espèce. `lift` : bouche relevée ou basse ; `paint` : motif ; `eye_col` : iris.
SILVER, GOLD, RED_EYE = (.80, .80, .72), (.86, .68, .30), (.88, .40, .16)
ESPECES = {
    "ablette": dict(fam="cyprin", mouth=(.945, .055, -.015, .005), scales=(48, 9), eye=(.890, .070, .044), paint="lateral",
                    top=[(0, .160), (.08, .150), (.24, .300), (.45, .430), (.62, .440), (.76, .390), (.88, .290), (.96, .180), (1, .11)],
                    bot=[(0, -.160), (.08, -.150), (.24, -.330), (.45, -.560), (.62, -.560), (.76, -.470), (.88, -.310), (.96, -.180), (1, -.09)],
                    dorsal=[dict(a=.455, b=.350, h=[(0, .6), (.15, 1), (1, .35)], size=.36, sweep=.6, rays=9)],
                    anal=dict(a=.375, b=.155, h=[(0, .5), (.1, 1), (.4, .55), (1, .30)], size=.27, sweep=.6, rays=17), eye_col=SILVER),
    "breme": dict(fam="cyprin", scales=(46, 14), mouth=(.952, -.105, -.075, .0045), eye=(.900, .045, .032), gill=.795, eye_col=SILVER,
                  top=[(0, .115), (.08, .110), (.22, .220), (.42, .410), (.60, .515), (.72, .450), (.80, .330), (.88, .210), (.95, .110), (1, .04)],
                  bot=[(0, -.115), (.08, -.105), (.20, -.215), (.36, -.400), (.54, -.485), (.70, -.460), (.80, -.375), (.90, -.250), (.96, -.180), (1, -.12)],
                  dorsal=[dict(a=.500, b=.375, h=[(0, .6), (.10, 1), (.45, .50), (1, .22)], size=.36, sweep=.55, rays=10)],
                  anal=dict(a=.405, b=.115, h=[(0, .55), (.07, 1), (.28, .52), (1, .22)], size=.26, sweep=.55, rays=25), tail=dict(len=.27, exp=1.25, skew=-.14)),
    "brochet": dict(fam="brochet", paint="brochet", eye_col=GOLD, dots=.55),
    "brochet_roi": dict(fam="brochet", paint="brochet", eye_col=(.96, .74, .22), dots=.6, teeth=9, king=True, tail=dict(len=.245, exp=1.2, wide=.130)),
    "carpe": dict(fam="carpe", eye_col=GOLD),
    "carpe_koi": dict(fam="carpe", paint="koi", eye_col=(.35, .30, .30), scale_k=.45, pect=dict(t=.735, y=-.27, len=.200, spread=1.0, down=.45, out=.55), tail=dict(len=.29, exp=1.3)),
    "carpe_miroir": dict(fam="carpe", paint="miroir", scales=None, eye_col=GOLD),
    "gardon": dict(fam="cyprin", eye_col=RED_EYE, scales=(41, 11)),
    "goujon": dict(fam="cyprin", paint="taches", scales=(40, 9), eye=(.880, .150, .040), mouth=(.935, -.260, -.190, .006), eye_col=SILVER, dots=.6,
                   top=[(0, .200), (.08, .185), (.25, .330), (.45, .470), (.62, .500), (.76, .455), (.87, .340), (.95, .180), (1, .04)],
                   bot=[(0, -.200), (.08, -.185), (.25, -.330), (.45, -.420), (.65, -.440), (.80, -.420), (.90, -.360), (.96, -.300), (1, -.20)]),
    "perche": dict(fam="perche", paint="barres", eye_col=(.90, .62, .22), low_fin=1.0),
    "rotengle": dict(fam="cyprin", mouth=(.945, .045, -.030, .006), eye_col=(.92, .58, .18), scales=(40, 11),
                     dorsal=[dict(a=.505, b=.355, h=[(0, .55), (.12, 1), (.5, .66), (1, .35)], size=.35, sweep=.55, rays=10)]),
    "sandre": dict(fam="perche", paint="selles", eye=(.880, .150, .036), mouth=(.868, -.055, -.130, .0070), eye_col=(.62, .66, .60), teeth=4, dots=.8,
                   top=[(0, .180), (.08, .170), (.22, .310), (.40, .440), (.58, .500), (.70, .470), (.80, .385), (.90, .255), (.96, .155), (1, .09)],
                   bot=[(0, -.180), (.08, -.170), (.22, -.310), (.40, -.450), (.58, -.490), (.72, -.465), (.83, -.395), (.92, -.280), (1, -.15)],
                   dorsal=[dict(a=.690, b=.455, h=[(0, .5), (.18, .95), (.40, 1), (.75, .72), (1, .12)], size=.52, sweep=.30, rays=13, spiny=True),
                           dict(a=.435, b=.195, h=[(0, .75), (.15, 1), (.6, .72), (1, .38)], size=.42, sweep=.45, rays=20)],
                   anal=dict(a=.355, b=.235, h=[(0, .6), (.18, 1), (.6, .68), (1, .36)], size=.36, sweep=.55, rays=11)),
    "silure": dict(fam="silure", paint="marbre", eye_col=(.62, .60, .42)),
    "tanche": dict(fam="cyprin", scales=(86, 24), scale_k=.6, eye=(.885, .085, .024), eye_col=(.92, .38, .14), mouth=(.945, -.040, -.010, .007), round_fins=True, gill=.765,
                   top=[(0, .235), (.08, .230), (.22, .330), (.40, .450), (.57, .500), (.70, .460), (.80, .385), (.90, .265), (.96, .165), (1, .09)],
                   bot=[(0, -.235), (.08, -.230), (.22, -.320), (.40, -.440), (.57, -.500), (.70, -.480), (.80, -.410), (.90, -.300), (.96, -.215), (1, -.13)],
                   dorsal=[dict(a=.560, b=.420, h=[(0, .5), (.25, .92), (.55, 1), (1, .55)], size=.38, sweep=.45, rays=11)],
                   anal=dict(a=.320, b=.215, h=[(0, .5), (.25, .92), (.55, 1), (1, .55)], size=.30, sweep=.55, rays=9), tail=dict(len=.225, exp=2.2)),
    "vandoise": dict(fam="cyprin", paint="lateral", scales=(50, 10), eye_col=(.86, .80, .48), mouth=(.950, -.080, -.055, .005), eye=(.890, .075, .038)),
    "spirlin": dict(fam="cyprin", paint="couture", scales=(47, 11), eye_col=SILVER, eye=(.885, .070, .044),
                    anal=dict(a=.375, b=.165, h=[(0, .5), (.1, 1), (.4, .60), (1, .30)], size=.27, sweep=.6, rays=17)),
    "hotu": dict(fam="cyprin", scales=(56, 12), scale_k=.75, eye_col=(.84, .74, .40), mouth=(.935, -.290, -.215, .0055), eye=(.890, .080, .034), nose=True, line=.48,
                 top=[(0, .175), (.08, .165), (.24, .300), (.44, .455), (.60, .500), (.74, .455), (.86, .345), (.94, .225), (1, .07)],
                 bot=[(0, -.175), (.08, -.165), (.24, -.300), (.44, -.455), (.62, -.500), (.76, -.465), (.87, -.390), (.95, -.300), (1, -.16)]),
    "chevesne": dict(fam="cyprin", scales=(44, 9), scale_k=1.35, eye_col=(.84, .74, .42), mouth=(.918, -.020, -.055, .0072), eye=(.893, .080, .030), cap=.10, gill=.760,
                     top=[(0, .190), (.08, .180), (.24, .320), (.44, .465), (.60, .500), (.74, .470), (.85, .395), (.93, .290), (1, .15)],
                     bot=[(0, -.190), (.08, -.180), (.24, -.310), (.44, -.460), (.62, -.500), (.76, -.475), (.87, -.390), (.94, -.290), (1, -.17)]),
    "barbeau": dict(fam="cyprin", paint="piques", scales=(58, 13), eye_col=(.82, .70, .40), mouth=(.925, -.390, -.300, .008), eye=(.880, .110, .024), nose=True, gill=.745, dots=.4,
                    top=[(0, .200), (.08, .185), (.24, .320), (.44, .480), (.60, .500), (.72, .440), (.84, .320), (.94, .140), (1, -.03)],
                    bot=[(0, -.200), (.08, -.185), (.24, -.330), (.44, -.440), (.64, -.460), (.80, -.450), (.90, -.415), (.96, -.360), (1, -.22)],
                    dorsal=[dict(a=.595, b=.465, h=[(0, .6), (.10, 1), (.45, .60), (1, .32)], size=.42, sweep=.5, rays=10)]),
    "lotte": dict(fam="silure", paint="marbre", eye=(.905, .200, .019), eye_col=(.78, .66, .34), mouth=(.900, -.050, -.110, .0075), chin=True,
                  dorsal=[dict(a=.655, b=.565, h=[(0, .6), (.4, 1), (1, .5)], size=.34, sweep=.5, rays=9),
                          dict(a=.545, b=.025, h=[(0, .5), (.08, .9), (.5, 1), (.92, 1.05), (1, .7)], size=.32, sweep=.5, rays=44)],
                  anal=dict(a=.480, b=.025, h=[(0, .5), (.08, .9), (.5, 1), (.92, 1.05), (1, .7)], size=.30, sweep=.5, rays=40),
                  pelv=dict(t=.755, len=.095, spread=.45), tail=dict(len=.130, exp=2, wide=.062)),
    "truite_fario": dict(fam="salmo", paint="fario", eye_col=(.80, .66, .34), adipose_red=True, dots=.5),
    "ombre": dict(fam="salmo", paint="ombre", scales=(70, 15), eye_col=(.84, .74, .44), mouth=(.930, -.115, -.120, .005), eye=(.900, .060, .031), dots=1.0,
                  top=[(0, .170), (.08, .160), (.24, .310), (.44, .450), (.62, .500), (.74, .445), (.84, .330), (.93, .190), (1, .06)],
                  dorsal=[dict(a=.665, b=.390, h=[(0, .45), (.12, .72), (.45, .82), (.82, 1), (1, .72)], size=.62, sweep=.55, rays=21)], tail=dict(len=.23, exp=1.35, wide=.130)),
    "anguille": dict(fam="anguille", eye_col=(.74, .60, .28)),
    "anguille_bleme": dict(fam="anguille", paint="veines", eye_col=(.90, .92, .88), eye=(.965, .190, .0125)),
    "aspe": dict(fam="cyprin", scales=(66, 14), scale_k=.8, eye_col=(.84, .78, .46), mouth=(.888, .055, -.085, .0072), eye=(.905, .095, .023), gill=.760, cap=.065, tail=dict(len=.265, exp=1.25),
                 top=[(0, .185), (.08, .175), (.24, .310), (.44, .455), (.60, .500), (.74, .460), (.85, .360), (.94, .220), (1, .10)],
                 bot=[(0, -.185), (.08, -.175), (.24, -.320), (.44, -.460), (.60, -.500), (.75, -.470), (.86, -.380), (.94, -.260), (1, -.09)]),
    "saumon": dict(fam="salmo", paint="saumon", eye_col=(.78, .74, .56), mouth=(.872, .000, -.115, .0065), eye=(.900, .090, .023), tail=dict(len=.215, exp=1.5, wide=.135)),
    "lamproie": dict(fam="anguille", paint="marbre", eye_col=(.80, .72, .40), gill=1.2, eye=(.905, .180, .0135), mouth=None, sucker=True, cap=.004, line=9,
                     top=[(0, .10), (.10, .260), (.30, .410), (.60, .490), (.82, .500), (.92, .470), (1, .44)], bot=[(0, -.10), (.10, -.260), (.30, -.410), (.60, -.490), (.82, -.500), (.92, -.490), (1, -.56)],
                     wid=[(0, .10), (.10, .35), (.30, .72), (.60, .96), (.85, 1.0), (.94, .98), (1, 1.05)],
                     dorsal=[dict(a=.560, b=.400, h=[(0, .2), (.45, 1), (1, .2)], size=.42, sweep=.35, rays=26), dict(a=.370, b=-.004, h=[(0, .2), (.30, 1), (.75, .62), (1, .26)], size=.50, sweep=.45, rays=40)],
                     anal=dict(a=.180, b=-.004, h=[(0, .1), (.6, .6), (1, .35)], size=.26, sweep=.5, rays=18), pect=None),
    "truite_marbree": dict(fam="salmo", paint="marbre_truite", eye_col=(.82, .70, .36), dots=.35),
    "vieille_mere": dict(fam="silure", paint="marbre", boss=True, line=9, eye_col=(.82, .84, .80), eye=(.900, .215, .0135)),
    "passeur": dict(fam="silure", paint="cuir", boss=True, eye_col=(.86, .62, .24), gill=.735, eye=(.850, .130, .0115), mouth=(.852, -.500, -.430, .0070), cap=.030, power=2.6, line=9, nose=True,
                    top=[(0, .230), (.08, .220), (.25, .330), (.45, .450), (.62, .500), (.73, .455), (.82, .340), (.90, .170), (.96, .070), (1, .050)],
                    bot=[(0, -.230), (.08, -.220), (.25, -.330), (.45, -.440), (.62, -.490), (.75, -.480), (.84, -.440), (.92, -.270), (.97, -.150), (1, -.07)],
                    wid=[(0, .26), (.08, .30), (.25, .56), (.45, .88), (.62, 1.0), (.75, .98), (.84, .74), (.92, .44), (1, .28)],
                    dorsal=[dict(a=.270, b=.130, h=[(0, .5), (.15, 1), (.5, .62), (1, .34)], size=.62, sweep=.75, rays=22)],
                    anal=dict(a=.205, b=.110, h=[(0, .5), (.2, 1), (.6, .60), (1, .34)], size=.55, sweep=.75, rays=16),
                    pect=dict(t=.705, y=-.34, len=.125, spread=.85, down=.25, out=.70), pelv=dict(t=.330, len=.075, spread=.8), tail=dict(len=.260, exp=1.15, skew=.30, wide=.125)),
}


class Poisson:
    def __init__(self, id, data):
        self.id, self.d = id, data
        spec = ESPECES[id]
        self.p = {**FAMILLES[spec["fam"]], **spec}
        self.L = data["length"]
        self.H, self.W = self.L * data["height_ratio"], self.L * data["width_ratio"]
        self.c = {k: data["color_" + k][:3] for k in ("back", "side", "belly", "fin", "pattern")}
        self.boss = bool(self.p.get("boss"))
        self.size = 2048 if self.boss else 1024
        self.M = Atlas(id, PALETTE)
        self.M.bone("corps", None, (0, 0, 0))
        self.rng = np.random.default_rng(zlib.crc32(id.encode()))
        self.seed = zlib.crc32(id.encode()) % 997
        self.roots = []                      # pieds des nageoires : la peau y est plus sombre
        self.mline = self._mouth_line()
        ringp = self.base(np.linspace(0, .5, 60), np.full(60, .6))
        self.rows = round((self.p["scales"] or (60,))[0] * np.linalg.norm(np.diff(ringp, axis=0), axis=1).sum() / self.L * .92)

    # --- Forme ---

    def base(self, u, t):
        """Peau sans relief. u : tour du corps (0 = dos, 0,5 = ventre)."""
        p, H, W = self.p, self.H, self.W
        top, bot = curve(p["top"], t) * H, curve(p["bot"], t) * H
        q, z = np.clip((1 - t) / p["cap"], 0, 1), np.clip((t + 0.012) / 0.02, 0, 1)
        k = np.sqrt(np.clip(1 - (1 - q) ** 2, 0, 1)) * np.sqrt(np.clip(1 - (1 - z) ** 2, 0, 1))
        w = curve(p["wid"], t) * W / 2 * k
        a = np.asarray(u) * TAU
        ca, sa = np.cos(a), np.sin(a)
        n = (np.abs(ca) ** p["power"] + np.abs(sa) ** p["power"]) ** (-1 / p["power"])
        c, h = (top + bot) / 2, (top - bot) / 2 * k
        # Le museau se referme un peu au-dessus de la bouche quand le nez avance (barbeau, hotu, esturgeon).
        return lay((t - 0.5) * self.L, c + h * ca * n, w * sa * n)

    def at(self, t, y, side=1):
        """Point de la peau à la hauteur y (en parts de H) sur un flanc, et sa normale."""
        u = np.linspace(0.02, 0.48, 200)
        P = self.base(u, np.full(200, t))
        i = int(np.argmin(np.abs(P[:, 1] - y * self.H)))
        e = 1e-3
        a, b = self.base(np.array([u[i] - e, u[i] + e]), np.array([t, t])), self.base(np.array([u[i], u[i]]), np.array([t - e, t + e]))
        n = np.cross(a[1] - a[0], b[1] - b[0])
        n /= np.linalg.norm(n)
        if n[2] < 0:
            n = -n
        return P[i] * [1, 1, side], n * [1, 1, side]

    def _mouth_line(self):
        m = self.p["mouth"]
        if m is None:
            return None
        k = np.linspace(0, 1, 60)
        if self.p.get("nose"):                                     # bouche basse : un croissant sous le museau
            t0 = m[0]
            front = t0 + (1 - t0) * 0.42
            u = 0.5 - 0.115 * (1 - k) ** 1.0
            return self.base(u, t0 + (front - t0) * np.sin(k * math.pi / 2))
        t = m[0] + (0.999 - m[0]) * k
        y = (m[2] + (m[1] - m[2]) * k ** 0.8) * self.H
        out = []
        for tt, yy in zip(t, y):
            u = np.linspace(0.01, 0.49, 120)
            P = self.base(u, np.full(120, tt))
            out.append(P[np.argmin(np.abs(P[:, 1] - yy))])
        return np.array(out)

    def mouth(self, P):
        """Distance à la fente de la bouche, et si l'on est au-dessus."""
        Q = P * [1, 1, 1]
        Q[..., 2] = np.abs(Q[..., 2])
        best, over = np.full(P.shape[:-1], 1e9), np.zeros(P.shape[:-1])
        near = Q[..., 0] > self.mline[:, 0].min() - 0.05 * self.L
        q = Q[near]
        b, o = best[near], over[near]
        line = self.mline[::4] if len(self.mline) > 20 else self.mline
        line = np.vstack([line, self.mline[-1:]])
        for m, m2 in zip(line[:-1], line[1:]):
            ab = m2 - m
            k = np.clip(((q - m) @ ab) / max(ab @ ab, 1e-12), 0, 1)
            r = np.linalg.norm(q - m - k[:, None] * ab, axis=-1)
            hit = r < b
            b, o = np.where(hit, r, b), np.where(hit, q[:, 1] - m[1] - k * ab[1], o)
        best[near], over[near] = b, o
        return best, over

    def gill(self, s, t):
        """Écart (en parts de L) au bord de l'opercule : positif côté tête."""
        g = self.p["gill"]
        return t - (g + 0.075 * np.abs((s - 0.55) / 0.45) ** 2.4)

    def skin(self, u, t):
        P = self.base(u, t)
        s = 1 - np.abs(1 - 2 * np.asarray(u))
        L = self.L
        d = np.zeros(P.shape[:-1])
        if self.mline is not None:
            w = self.p["mouth"][3] * L
            r, over = self.mouth(P)
            d += w * (0.85 * np.exp(-((r - 1.9 * w) / (0.95 * w)) ** 2) - 1.5 * np.exp(-(r / (0.8 * w)) ** 2))
        g = self.gill(s, t)
        big = smooth(0.18, 0.34, s)
        lift = 0.0052 * L * min(1.0, self.W / (0.13 * L))
        d += big * lift * smooth(-0.003, 0.006, g) * smooth(0.13, 0.03, g)
        d -= big * lift * 0.7 * np.exp(-((g + 0.008) / 0.008) ** 2)
        if "eye" in self.p:
            te, ye, re = self.p["eye"]
            c, _ = self.at(te, ye)
            r = np.linalg.norm(P * [1, 1, 1] - c * [1, 1, 1], axis=-1)
            r = np.minimum(r, np.linalg.norm(P - c * [1, 1, -1], axis=-1))
            re *= L
            d += re * (0.16 * np.exp(-((r - 1.28 * re) / (0.30 * re)) ** 2) - 0.30 * np.exp(-(r / (0.8 * re)) ** 2))
        if self.p.get("sucker"):
            for k in range(7):
                c, _ = self.at(0.868 - 0.021 * k, 0.05)
                r = np.minimum(np.linalg.norm(P - c, axis=-1), np.linalg.norm(P - c * [1, 1, -1], axis=-1))
                d -= 0.0055 * L * np.exp(-(r / (0.0065 * L)) ** 2)
        c = (curve(self.p["top"], t) + curve(self.p["bot"], t)) / 2 * self.H
        rad = np.stack([P[..., 0] * 0, P[..., 1] - c, P[..., 2]], -1)
        n = np.linalg.norm(rad, axis=-1)
        k = np.where(n > 1e-6, np.maximum(d / np.maximum(n, 0.004 * L), -0.6), 0)
        return P + rad * k[..., None]

    def body(self):
        cap = self.p["cap"]
        end = 1 - cap * (1 - np.sin(np.linspace(0, math.pi / 2, 9)))
        t = np.concatenate([[-0.012, -0.009, -0.004, 0.004], np.linspace(0.02, self.p["gill"] - 0.03 if self.p["gill"] < 1 else .70, 30), np.linspace(self.p["gill"] - 0.02 if self.p["gill"] < 1 else .72, 1 - cap, 24)[:-1], end])
        t = np.unique(np.round(t, 6))
        nu = 52 if self.boss else 44
        gu = np.linspace(0, 1, nu + 1)
        K = self.TEX
        self.M.add("corps", "corps", self.skin, nu, len(t) - 1, lambda s, v, P: self.paint(s, np.interp(v, K[0], K[1])), us=gu, vs=t, share="corps", px=(360, 1010), flat=True,
                   place=(1 - np.abs(1 - 2 * gu), np.interp(t, K[1], K[0])))

    # La tête prend 40 % de la hauteur du dessin.
    TEX = (np.array([0, .60, 1.0]), np.array([-.012, .72, 1.0]))

    # --- Peinture du corps ---

    def paint(self, s, t):
        p, c, L, seed = self.p, self.c, self.L, self.seed
        P = self.base(s / 2, t)
        q = lay(t * 14, s * 5, 0 * s + seed)
        n1, n2 = fbm(q, 1.0, 4, seed), fbm(q, 4.5, 3, seed + 5)
        g = self.gill(s, t)
        head = smooth(-0.004, 0.004, g) * smooth(0.10, 0.26, s) + smooth(0.02, 0.07, t - p["gill"] - 0.05) * smooth(0.30, 0.10, s)
        head = np.clip(head, 0, 1)
        side, back, belly = c["side"], c["back"], c["belly"]
        out = full(side, s)
        out = mix(out, lerp(side, back, 0.5), smooth(0.46, 0.26, s + 0.03 * n1))
        out = mix(out, back, smooth(0.31, 0.17, s + 0.035 * n1))
        out = mix(out, back * 0.62, 0.80 * smooth(0.16, 0.0, s))
        out = mix(out, belly, smooth(0.62, 0.82, s + 0.03 * n1))
        # Reflets : le flanc passe du froid au chaud.
        hue = np.sin(t * 19 + s * 7 + 2.2 * n1)
        sheen = smooth(0.18, 0.40, s) * smooth(0.86, 0.62, s)
        out = out * (1 + (sheen * hue)[..., None] * v3(0.045, 0.0, -0.05)) + (sheen * 0.09 * smooth(0.2, 0.9, np.sin(s * 9.5 - 1.2)))[..., None]
        out = out * (0.96 + 0.10 * n1 + 0.05 * n2)[..., None]
        if p["scales"]:
            nt, ns = p["scales"][0], self.rows
            r, tone = scales(t * 1.0 + 0.0, s, nt, ns, seed)
            k = p.get("scale_k", 1.0) * (1 - head) * smooth(-0.01, 0.03, t)
            out = out * (1 + k * (0.13 * (tone - 0.5) + 0.16 * smooth(0.95, 0.50, r) - 0.07))[..., None]
            out = mix(out, out * 0.55, k * 0.80 * smooth(0.80, 0.97, r))
            out = mix(out, np.clip(out * 1.22 + 0.05, 0, 1), k * 0.65 * np.exp(-((r - 0.70) / 0.09) ** 2) * sheen)
        else:                                                               # peau nue : grain et mucus
            q2 = lay(t * 60, s * 22, s * 0 + seed)
            out = out * (1 + 0.10 * fbm(q2, 1.0, 4, seed + 1) + 0.10 * smooth(0.35, 0.6, noise(q2 * [0.5, 0.35, 1], 1.0, seed + 2)))[..., None]
        out = self.pattern(out, s, t, P, head, n1)
        # Ligne latérale.
        if p["line"] < 1:
            sl = p["line"] + 0.06 * np.sin(np.clip(t, 0, 1) * math.pi) - 0.02
            dash = smooth(0.25, 0.75, np.abs(np.sin(t * math.pi * (p["scales"][0] if p["scales"] else 60))))
            out = mix(out, lerp(back, [0, 0, 0], 0.35), (0.55 if p["scales"] else 0.22) * (1 - head) * dash * np.exp(-((s - sl) / 0.012) ** 2))
        # Tête : plaques lisses, joue nacrée, crâne plus sombre.
        if p["gill"] < 1:
            hd = mix(full(lerp(side, belly, 0.15), s), lerp(back, side, 0.18), smooth(0.44, 0.22, s + 0.04 * n1))
            hd = mix(hd, belly, smooth(0.70, 0.86, s + 0.03 * n1))
            hd = hd * (0.97 + 0.10 * n1 + 0.06 * fbm(lay(t * 70, s * 16, s * 0), 1.0, 3, seed + 3))[..., None]
            shine = np.exp(-((g - 0.045) / 0.035) ** 2) * np.exp(-((s - 0.50) / 0.14) ** 2)
            hd = mix(hd, np.clip(hd * 1.18 + 0.07, 0, 1), 0.8 * shine)
            keep = p.get("head_mark", 0.35 if p.get("paint") in ("marbre", "fario", "saumon", "ombre", "marbre_truite", "brochet", "koi", "taches", "piques", "cuir") else 0.0)
            if p.get("paint") in ("marbre", "cuir", "marbre_truite", "koi"):
                keep = 0.85
            out = mix(out, hd * (1 - keep) + self.pattern(hd, s, t, P, head * 0, n1) * keep, head)
            big = smooth(0.18, 0.32, s)
            out = mix(out, out * 0.42, 0.9 * big * np.exp(-((g + 0.006) / 0.0055) ** 2))
            out = mix(out, np.clip(out * 1.25 + 0.06, 0, 1), 0.7 * big * np.exp(-((g - 0.007) / 0.004) ** 2))
            pre = g - 0.052 - 0.02 * np.cos((s - 0.55) * 6)
            out = mix(out, out * 0.62, 0.75 * smooth(0.34, 0.44, s) * smooth(0.95, 0.85, s) * np.exp(-(pre / 0.0035) ** 2))
            for k in range(4):                                              # stries de l'opercule
                out = mix(out, out * 0.80, 0.5 * head * smooth(0.004, 0.014, g) * smooth(0.05, 0.03, g) * np.exp(-((s - 0.40 - 0.09 * k - g * 1.4) / 0.008) ** 2))
        # Yeux et narines.
        te, ye, re = p["eye"]
        e, _ = self.at(te, ye)
        re *= L
        r = np.linalg.norm(P - e, axis=-1)
        out = mix(out, out * 0.45, 0.70 * smooth(1.26 * re, 1.02 * re, r))
        out = mix(out, np.clip(out * 1.2 + 0.05, 0, 1), 0.45 * np.exp(-((r - 1.55 * re) / (0.20 * re)) ** 2))
        if p["gill"] < 1:
            for k in (0, 1):
                nz, _ = self.at(min(te + (1 - te) * (0.50 + 0.17 * k), 0.985), ye + 0.030 - 0.012 * k)
                r = np.linalg.norm((P - nz) * [1, 1.4, 1], axis=-1)
                out = mix(out, out * 0.25, 0.9 * smooth(0.0062 * L * (0.9 - 0.2 * k), 0.0036 * L * (0.9 - 0.2 * k), r))
        if p.get("sucker"):
            for k in range(7):
                o, _ = self.at(0.868 - 0.021 * k, 0.05)
                r = np.linalg.norm((P - o) * [1.4, 0.8, 1], axis=-1)
                out = mix(out, out * 0.16, smooth(0.0085 * L, 0.0050 * L, r))
        if self.mline is not None:
            w = p["mouth"][3] * L
            r, over = self.mouth(P)
            lip = lerp(lerp(side, belly, 0.5), [0.80, 0.52, 0.46], 0.30)
            out = mix(out, lip * 0.95, 0.65 * smooth(3.3 * w, 2.2 * w, r))
            out = mix(out, out * 0.62, 0.5 * np.exp(-((r - 3.4 * w) / (0.5 * w)) ** 2))
            out = mix(out, v3(0.13, 0.07, 0.07), smooth(0.95 * w, 0.45 * w, r))
        for f in self.roots:                                                # ombre au pied des nageoires
            box = window(s, t, 0, 1, f[:, 0].min() / L + 0.475, f[:, 0].max() / L + 0.525)
            r = np.full(s[box].shape, 9.0)
            for q0 in f:
                r = np.minimum(r, np.linalg.norm(P[box] - q0, axis=-1))
            out[box] = mix(out[box], out[box] * 0.55, 0.65 * smooth(0.020 * L, 0.003 * L, r))
        if self.boss:
            out = self.wear(out, s, t, P, head)
        return out

    def pattern(self, out, s, t, P, head, n1):
        """Motif de l'espèce."""
        kind, col, seed = self.p.get("paint"), self.c["pattern"], self.seed
        L, body, out = self.L, 1 - head, out.copy()
        rng, taken = np.random.default_rng(seed), []

        def spots(n, t0, t1, s0, s1, r0, r1, color, k=0.9, halo=None, soft=0.25, flat=1.0):
            nonlocal out
            for i in range(n):
                for _ in range(24):
                    tc, sc, rr = rng.uniform(t0, t1), rng.uniform(s0, s1), rng.uniform(r0, r1) * L
                    ring = self.base(np.linspace(0, 0.5, 16), np.full(16, tc))
                    half = np.linalg.norm(np.diff(ring, axis=0), axis=1).sum() / 2
                    if all(math.hypot((tc - a) * L, (sc - b) * half * 2) > (rr + c) * (1.9 if halo is not None else 1.35) for a, b, c in taken):
                        break
                else:
                    continue
                taken.append((tc, sc, rr))
                box = window(s, t, sc - rr * 1.2 / half, sc + rr * 1.2 / half, tc - rr * 2.4 / L, tc + rr * 2.4 / L)
                if box is None:
                    continue
                x, y = (t[box] - tc) * L, (s[box] - sc) * half * 2 * flat
                r = np.hypot(x, y) / rr * (1 + 0.22 * noise(lay(x / rr, y / rr, 0 * x + i), 1.1, seed))
                if halo is not None:
                    out[box] = mix(out[box], halo, 0.75 * smooth(1.75, 1.25, r))
                out[box] = mix(out[box], color, k * smooth(1 + soft, 1 - soft, r))
        if kind == "barres":
            for i in range(7):
                tc = 0.115 + 0.092 * i + rng.uniform(-0.006, 0.006)
                down = 0.74 if i % 2 == 0 else 0.60
                w = (0.024 if i % 2 == 0 else 0.017) * (1 - 0.55 * smooth(0.10, down, s)) * (1 + 0.35 * noise(lay(s * 8, 0 * s + i, 0 * s), 1.0, seed))
                fork = 0.012 * np.sin(s * 9 + i)
                out = mix(out, col, 0.92 * body * smooth(down, down - 0.14, s) * smooth(1.25, 0.75, np.abs(t - tc + fork) / w))
        elif kind == "selles":
            for i in range(9):
                tc = 0.07 + 0.078 * i
                w = 0.021 * (1 - 0.45 * smooth(0.15, 0.55, s)) * (1 + 0.6 * noise(lay(s * 9, 0 * s + i * 3, 0 * s), 1.0, seed))
                fade = smooth(0.62, 0.30, s + 0.16 * noise(lay(t * 60, s * 14, 0 * s), 1.0, seed + 1))
                out = mix(out, col, 0.80 * body * fade * smooth(1.3, 0.6, np.abs(t - tc + 0.010 * np.sin(s * 8 + i)) / w))
        elif kind == "brochet":
            for row in range(6):
                x = t * 21 + 0.5 * (row % 2) + 0.38 * noise(lay(t * 9, 0 * s + row * 5, 0 * s), 1.0, seed) + 0.23 * row
                i = np.floor(x)
                h = _hash(i.astype(np.int32), np.full(s.shape, row, np.int32), np.zeros(s.shape, np.int32), seed)
                sc = 0.235 + 0.092 * row + 0.062 * (h - 0.5)
                f = (x - i - 0.5) * (1.25 - 0.35 * h)
                r = np.hypot(f / 0.40, (s - sc + 0.055 * f) / (0.014 + 0.018 * h)) + 9 * (h > 0.93)
                out = mix(out, col, (0.88 - 0.05 * row) * body * smooth(1.15, 0.80, r) * smooth(0.0, 0.05, t))
        elif kind == "koi":
            q = lay(P[..., 0] / L * 3.4, s * 1.5, 0 * s + 3.3)
            blob = np.full(s.shape, -1.0)
            for tc, sc, r in ((.17, .16, .085), (.415, .24, .135), (.655, .10, .085), (.915, .06, .060)):
                blob = np.maximum(blob, 1 - np.hypot((t - tc) / r, (s - sc) / (r * 3.0)) + 0.32 * fbm(q, 2.2, 3, 9))
            edge = smooth(0.0, 0.10, blob)
            deep = mix(full(col, s), col * [0.92, 0.62, 0.5], smooth(0.1, 0.7, blob))
            r, tone = scales(t, s, self.p["scales"][0], self.rows, seed)
            deep = mix(deep, deep * 0.70, body * 0.7 * smooth(0.82, 0.97, r))
            out = mix(out, deep, 0.96 * edge)
            spots(6, .10, .72, .10, .50, .012, .024, v3(0.11, 0.11, 0.14), 0.92, soft=0.12)
        elif kind == "miroir":
            col = lerp(col, self.c["side"], 0.42)
            rim = lerp(self.c["back"], self.c["side"], 0.25) * 0.72
            plates = [(.035 + .062 * i, .47 + .02 * math.sin(i * 2), .037) for i in range(12)] + [(.08 + .066 * i, .085, .034) for i in range(10)] + \
                     [(.055, .27, .026), (.12, .66, .028), (.62, .30, .030), (.70, .66, .030), (.46, .70, .026), (.30, .28, .022)]
            half = self.H * 1.05
            for i, (tc, sc, r) in enumerate(plates):
                x, y = (t - tc) / r, (s - sc) * half / (r * L)
                q = np.hypot(np.where(x < 0, x * 0.92, x * 1.15), y * 0.86) * (1 + 0.06 * np.sin(np.arctan2(y, x) * 3 + i))
                m = body * smooth(1.04, 0.96, q)
                plate = mix(full(col, s), np.clip(col * 1.10 + 0.05, 0, 1), 0.8 * np.exp(-((q - 0.62) / 0.22) ** 2) * (x < 0.4))
                plate = plate * (0.96 + 0.035 * np.sin(q * 34) + 0.10 * n1)[..., None]
                out = mix(out, rim * 0.8, body * 0.75 * smooth(1.22, 1.00, q))
                out = mix(out, mix(plate, rim, smooth(0.80, 0.98, q)), m)
        elif kind == "lateral":
            out = mix(out, np.clip(col * 1.06, 0, 1), 0.60 * body * np.exp(-((s - 0.40) / 0.050) ** 2))
            out = mix(out, np.clip(out * 1.10 + 0.05, 0, 1), 0.7 * body * np.exp(-((s - 0.55) / 0.07) ** 2))
        elif kind == "couture":                                              # spirlin : double pointillé de part et d'autre de la ligne
            sl = self.p["line"] + 0.06 * np.sin(np.clip(t, 0, 1) * math.pi) - 0.02
            dot = smooth(0.35, 0.65, np.sin(t * TAU * 47) * 0.5 + 0.5)
            for k in (-1, 1):
                out = mix(out, col, 0.90 * body * dot * np.exp(-((s - sl - 0.024 * k) / 0.012) ** 2))
            out = mix(out, lerp(col, self.c["back"], 0.5), 0.45 * body * np.exp(-((s - 0.38) / 0.035) ** 2))
        elif kind == "taches":
            for i in range(9):
                r = np.hypot((t - 0.055 - 0.083 * i) / 0.026, (s - 0.44) / 0.060) * (1 + 0.3 * noise(lay(t * 60, s * 14, 0 * s), 1.0, seed))
                out = mix(out, col, 0.72 * body * smooth(1.2, 0.6, r))
            spots(46, .02, .97, .02, .34, .005, .011, col, 0.75)
        elif kind == "piques":
            spots(150, .0, .98, .02, .56, .0035, .0085, col, 0.65)
        elif kind == "fario":
            pale = np.clip(lerp(self.c["side"], self.c["belly"], 0.6) * 1.08, 0, 1)
            spots(62, .03, .97, .03, .42, .0085, .0145, v3(0.16, 0.12, 0.09), 0.92, halo=pale)
            spots(26, .05, .74, .36, .64, .0085, .0130, col * 1.12, 0.96, halo=pale)
        elif kind == "saumon":
            spots(64, .20, .97, .04, .40, .0045, .0095, col, 0.88)
        elif kind == "ombre":
            spots(34, .42, .74, .10, .52, .0040, .0070, col, 0.90)
            out = mix(out, lerp(self.c["fin"], self.c["side"], 0.4), 0.35 * body * np.exp(-((s - 0.62) / 0.07) ** 2))
            for k in range(8):
                out = mix(out, out * 0.86, 0.6 * body * np.exp(-((s - 0.16 - 0.065 * k) / 0.007) ** 2))
        elif kind in ("marbre", "marbre_truite"):
            q = lay(t * (15 if kind == "marbre" else 17), s * 4.2, 0 * s + seed)
            w = q + 0.9 * np.stack([noise(q, 1.0, 1), noise(q, 1.0, 2), 0 * s], -1)
            a, b = np.abs(noise(w, 1.15, seed)), fbm(w, 1.0, 4, seed + 4)
            if kind == "marbre":
                m = smooth(0.02, 0.30, b) * smooth(0.92, 0.62, s)
                out = mix(out, col, 0.62 * m)
                out = mix(out, lerp(self.c["back"], [0, 0, 0], 0.2), (0.12 if self.boss else 0.40) * smooth(0.10, 0.02, a) * smooth(0.85, 0.55, s))
            else:                                                             # vermicelles olive sur fond clair
                line = smooth(0.17, 0.09, a)
                out = mix(out, col, 0.88 * line * smooth(0.80, 0.60, s))
                out = mix(out, np.clip(out * 1.12 + 0.03, 0, 1), 0.5 * smooth(0.30, 0.50, a) * smooth(0.80, 0.60, s))
        elif kind == "veines":                                                # anguille blême : peau translucide, veines bleutées
            q = lay(t * 26, s * 5, 0 * s + seed)
            w = q + 0.7 * np.stack([noise(q, 1.0, 1), noise(q, 1.0, 2), 0 * s], -1)
            out = mix(out, v3(0.42, 0.48, 0.60), 0.55 * smooth(0.075, 0.02, np.abs(noise(w, 0.9, seed))) * smooth(0.95, 0.7, s))
            out = mix(out, v3(0.86, 0.66, 0.68), 0.35 * np.exp(-((s - 0.72) / 0.10) ** 2) * smooth(-0.2, 0.4, n1))
        elif kind == "cuir":                                                  # esturgeon : cuir gris, petites étoiles osseuses
            r, tone = scales(t, s, 120, 30, seed, 0.6)
            out = mix(out, np.clip(out * 1.28 + 0.03, 0, 1), 0.55 * (tone > 0.62) * smooth(0.55, 0.15, r))
            out = mix(out, out * 0.70, 0.5 * smooth(0.0, 0.4, fbm(lay(t * 18, s * 5, 0 * s), 1.0, 4, seed + 2)))
        return out

    def wear(self, out, s, t, P, head):
        """Âge des boss : algues sur le dos, cicatrices pâles, vieilles entailles."""
        moss = lerp(self.M.pal["grass"], [0.10, 0.14, 0.08], 0.45)
        q = lay(t * 11, s * 4, 0 * s + 7)
        k = smooth(0.0, 0.35, fbm(q, 1.4, 5, 3) + 0.55 * smooth(0.36, 0.0, s) - 0.28 + 0.30 * fbm(lay(t * 75, s * 24, 0 * s), 1.0, 4, 13))
        out = mix(out, moss * 1.0, 0.72 * k * smooth(1.0, 0.86, t))
        out = mix(out, moss * 1.55, 0.5 * k * smooth(0.25, 0.6, fbm(lay(t * 90, s * 26, 0 * s), 1.0, 3, 5)))
        rng = np.random.default_rng(5)
        for i in range(15):
            tc, sc, a, l = rng.uniform(.10, .93), rng.uniform(.18, .62), rng.uniform(-.7, .7), rng.uniform(.020, .055)
            x, y = (t - tc), (s - sc) * 0.24
            al, ac = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a) + 0.004 * np.sin(x * 90)
            m = smooth(1.0, 0.7, np.abs(al) / l)
            out = mix(out, out * 0.5, 0.6 * m * np.exp(-((ac - 0.0016) / 0.0016) ** 2))
            out = mix(out, v3(0.80, 0.74, 0.70), 0.75 * m * np.exp(-(ac / 0.0011) ** 2))
        return out

    # --- Nageoires ---

    def fin(self, name, f, normal, rays, nu, nv, px, col=None, share=None, thick=0.010, dots=0.0, spot=False, spiny=False, wave=0.0, root=None, back=None):
        """Voile à deux faces : f(q, w) avec q d'avant en arrière et w du pied (0) au bord libre (1)."""
        L = self.L
        col = self.c["fin"] if col is None else col
        n = np.asarray(normal, float)

        def sheet(sign):
            def g(q, w):
                P = f(q, w)
                nn = normal(q, w) if callable(normal) else n
                rib = 0.0016 * L * np.abs(np.cos(math.pi * rays * q)) * smooth(0, .15, w)
                th = sign * (thick * L * (1 - w) ** 0.8 * np.sqrt(np.clip(4 * q * (1 - q), 0, 1)) + rib * (w < 0.999)) + wave * L * np.sin(q * 8.5 + 0.6) * w ** 1.6
                return P + nn * th[..., None]
            return g
        ws = np.linspace(0, 1, nv + 1) ** 0.9
        inside = None
        for sign in (1, -1):
            U, V = np.meshgrid(np.linspace(0, 1, nu + 1), ws)
            Q = f(U, V)
            nn = normal(U, V) if callable(normal) else n
            inside = (Q - np.asarray(nn) * sign * 0.5 * L).reshape(-1, 3).mean(0)
            self.M.add("corps", f"{name}_{'d' if sign > 0 else 'g'}", sheet(sign), nu, nv, self.web(col, rays, dots, spot, spiny, back), closed=False, inside=inside, us=np.linspace(0, 1, nu + 1), vs=ws,
                       share=share or name, px=px, flat=True, mesh="nageoires")
        if root is not None:
            self.roots.append(f(np.linspace(0, 1, 14), np.zeros(14)))

    def web(self, col, rays, dots, spot, spiny, back):
        body, seed = lerp(self.c["side"], self.c["back"], 0.45) if back is None else back, self.seed

        def paint(q, w, P):
            x = q * rays
            fan = np.abs(np.cos(math.pi * x))
            split = np.abs(np.cos(math.pi * x * 2 + 0.25 * np.sin(w * 7)))
            ray = np.maximum(smooth(0.80, 0.985, fan), 0.75 * smooth(0.86, 0.99, split) * smooth(0.40, 0.65, w) * (0 if spiny else 1))
            n = fbm(lay(q * rays * 0.6, w * 5, 0 * q + seed), 1.0, 4, seed)
            web = full(col * 0.80, q) * (0.96 + 0.22 * n)[..., None]
            out = mix(web, np.clip(np.asarray(col) * 1.22 + 0.05, 0, 1), 0.85 * ray)
            out = out * (1 - 0.09 * ray * smooth(0.3, 0.7, np.sin(w * 95)) * smooth(0.25, 0.5, w))[..., None]
            out = mix(out, body * 0.80, 0.80 * smooth(0.30, 0.0, w + 0.05 * n))
            out = mix(out, np.asarray(col) * 0.62, 0.45 * smooth(0.82, 1.0, w))
            out = mix(out, np.clip(np.asarray(col) * 1.35 + 0.08, 0, 1), 0.6 * smooth(0.965, 0.995, w))
            if dots:
                r = np.hypot((x - np.floor(x) - 0.5) / 0.36, ((w * 5.2 + 0.5 * (np.floor(x) % 2)) % 1 - 0.5) / 0.30) * (1 + 0.25 * n)
                out = mix(out, lerp(self.c["pattern"], self.c["back"], 0.3) * 0.75, dots * smooth(1.1, 0.7, r) * smooth(0.08, 0.2, w) * smooth(1.0, 0.9, w))
            if spot:
                out = mix(out, v3(0.10, 0.10, 0.11), 0.92 * smooth(1.15, 0.85, np.hypot((q - 0.80) / 0.12, (w - 0.48) / 0.40)))
            return out
        return paint

    def median(self, name, spec, up, scale=1.0):
        """Nageoire du dos (up = 1) ou du ventre (up = -1), entre a (avant) et b (arrière)."""
        H, L = self.H, self.L
        rnd = self.p.get("round_fins")
        prof = spec["h"]

        def f(q, w):
            t = spec["a"] + (spec["b"] - spec["a"]) * q
            foot = self.base(np.where(up > 0, 0.0, 0.5) + 0 * q, np.clip(t, -0.004, 1))
            foot[..., 1] -= up * 0.030 * H
            foot[..., 0] = (t - 0.5) * L
            k = np.abs(np.sin(math.pi * spec["rays"] * q))
            cut = (0.26 if spec.get("spiny") else 0.045 if not rnd else 0.015) * k ** (0.7 if spec.get("spiny") else 1)
            h = curve(prof, q) * spec["size"] * H * scale * (1 - cut * w) + 0.030 * H
            sw = spec["sweep"] * (0.75 + 0.5 * q)
            return foot + lay(-h * w ** 1.15 * sw, up * h * w, 0 * w)
        long = abs(spec["a"] - spec["b"]) > 0.3
        nu = min(spec["rays"] * 2, 64)
        self.fin(name, f, (0, 0, 1), spec["rays"], nu, 5, (300 if long else 230, 110 if long else 150), dots=self.p.get("dots", 0) if up > 0 else 0, spot=spec.get("spot", False), spiny=spec.get("spiny", False),
                 wave=0.004, thick=0.0075, root=True, col=self.fin_col(name))

    def fin_col(self, name):
        c = self.c["fin"]
        if self.p.get("low_fin") and name.startswith("dorsale"):              # perche : dos terne, dessous orange
            return lerp(self.c["back"], self.c["side"], 0.45)
        return c

    def tail(self):
        L, H, p = self.L, self.H, self.p["tail"]
        fork = self.d["tail_fork"]
        lt = p["len"] * L
        P0 = self.base(np.array([0.0, 0.5]), np.array([0.012, 0.012]))
        mid, half = P0[:, 1].mean(), abs(P0[0, 1] - P0[1, 1]) / 2 * 0.96
        wide = max(p.get("wide", 0.115) * L, 0.40 * H if "wide" not in p else 0)
        A = math.asin(min(max((wide - half) / lt, 0.05), 0.95))
        skew = p.get("skew", 0.0)
        rays = 20

        def f(q, w):
            m = 1 - 2 * q
            am = np.abs(m)
            edge = 1 - 0.30 * smooth(0.90, 1.0, am) if fork > 0.12 else np.cos(am * 0.75) ** 0.5
            l = lt * ((1 - 0.60 * fork) + 0.60 * fork * am ** p["exp"]) * edge * (1 + skew * m)
            l = l * (1 - 0.035 * np.abs(np.sin(math.pi * rays * q)) * w)
            a = A * m * (0.75 + 0.25 * w)
            return lay(-0.488 * L - l * w * np.cos(a), mid + half * m + l * w * np.sin(a), 0 * w)
        self.fin("caudale", f, (0, 0, 1), rays, 40, 7, (230, 230), dots=self.p.get("dots", 0) * 0.8, wave=0.005, thick=0.0085, root=True, col=self.fin_col("caudale"))

    def pair(self, name, spec, low):
        """Paire de nageoires (pectorales, pelviennes) : éventail attaché au flanc."""
        L = self.L
        for side in (1, -1):
            if low:
                O, n = self.at(spec["t"], -0.47 if self.H > 0.14 * L else -0.40, side)
                O = self.base(np.array([0.5 - side * 0.055]), np.array([spec["t"]]))[0]
                d, e = v3(-0.80, -0.55, 0.28 * side), v3(0.55, -0.80, 0.10 * side)
            else:
                O, n = self.at(spec["t"], spec["y"], side)
                d, e = v3(-0.86, -spec["down"] * 0.55, spec["out"] * side), v3(-0.10, -0.95, -0.25 * side)
            d /= np.linalg.norm(d)
            e -= d * (e @ d)
            e /= np.linalg.norm(e)
            nn = np.cross(d, e)
            nn /= np.linalg.norm(nn)
            if nn[2] * side < 0:
                nn = -nn
            O = O - n * 0.006 * L if not low else O + v3(0, 0.004 * L, 0)
            rnd = 0.55 if self.p.get("round_fins") else 1.0

            def f(q, w, O=O, d=d, e=e, nn=nn):
                m = q - 0.5
                l = spec["len"] * L * (1 - 0.50 * rnd * q ** 1.4) * (0.72 + 0.28 * smooth(0, 0.16, q)) * (1 - 0.05 * np.abs(np.sin(math.pi * 10 * q)) * w)
                a = m * spec["spread"]
                D = d * np.cos(a)[..., None] + e * np.sin(a)[..., None]
                return O + e * (m * 0.032 * L)[..., None] + D * (l * w)[..., None] + nn * (0.10 * l * w ** 2)[..., None]
            self.fin(f"{name}{'' if side > 0 else '_g'}", f, nn, 10, 20, 5, (120, 150), share=name, thick=0.0060, root=True, dots=0)

    def adipose(self, t):
        L, H = self.L, self.H
        red = v3(0.74, 0.28, 0.20) if self.p.get("adipose_red") else lerp(self.c["fin"], self.c["back"], 0.4)

        def f(q, w):
            foot = self.base(0 * q, t + 0.018 - 0.040 * q)
            foot[..., 1] -= 0.02 * H
            h = (0.052 * L) * np.sin(np.clip(q * 0.9 + 0.12, 0, 1) * math.pi) ** 0.7
            return foot + lay(-h * w * 0.95, h * w * 0.62, 0 * w)
        self.fin("adipeuse", f, (0, 0, 1), 1, 8, 4, (48, 48), thick=0.006, col=red)

    # --- Yeux, barbillons, dents ---

    def eyes(self):
        te, ye, re = self.p["eye"]
        re *= self.L
        iris = v3(*self.p["eye_col"])
        milk = self.id in ("vieille_mere", "anguille_bleme")
        glass = self.id == "sandre"

        def paint(u, v, P):
            r = 1 - v
            a = u * TAU
            out = full(iris, u) * (0.80 + 0.30 * np.abs(noise(lay(np.cos(a) * 7, np.sin(a) * 7, r * 2), 1.0, 4)) + 0.14 * np.sin(a))[..., None]
            out = mix(out, iris * 0.42, smooth(0.66, 0.84, r))
            out = mix(out, np.clip(iris * 1.4 + 0.12, 0, 1), 0.8 * np.exp(-((r - 0.47) / 0.035) ** 2))
            pupil = lerp(iris, [1, 1, 1], 0.35) * 0.90 if milk else v3(0.36, 0.42, 0.42) if glass else v3(0.03, 0.03, 0.04)
            out = mix(out, pupil, smooth(0.46, 0.41, r))
            if milk or glass:
                out = mix(out, v3(0.10, 0.11, 0.12), 0.75 * np.exp(-((r - 0.45) / 0.04) ** 2))
            x, y = r * np.cos(a), r * np.sin(a)
            out = mix(out, v3(1, 1, 1), 0.95 * smooth(0.155, 0.115, np.hypot(x - 0.20, y - 0.26)))
            out = mix(out, v3(1, 1, 1), 0.45 * smooth(0.09, 0.05, np.hypot(x + 0.22, y + 0.24)))
            return out
        for side in (1, -1):
            c, n = self.at(te, ye, side)
            n = n * [1, 0.75, 1] + v3(0.10, 0, 0)
            n /= np.linalg.norm(n)
            up = v3(0, 1, 0) - n * n[1]
            up /= np.linalg.norm(up)
            x = np.cross(up, n) * side
            o = c - n * 0.42 * re

            def f(u, v, o=o, n=n, up=up, x=x):
                b, a = (1 - v) * 1.72, u * TAU
                return o + re * ((np.sin(b) * np.cos(a))[..., None] * x + (np.sin(b) * np.sin(a))[..., None] * up + (np.cos(b) * 0.92)[..., None] * n)
            self.M.add("corps", f"oeil_{'d' if side > 0 else 'g'}", f, 20, 8, paint, share="oeil", px=(120, 60), flat=True, mesh="yeux", inside=o, us=np.linspace(0, 1, 21), vs=np.linspace(0, 1, 9) ** 0.85)

    def whisker(self, name, pts, r0, r1, seg=9):
        col = lerp(self.c["back"], self.c["side"], 0.45)
        self.M.add("corps", name, tube(pts, [r0, (r0 + r1) * 0.55, r1], caps=(0, 0.03)), 8, seg * 2, lambda u, v, P: full(col, u) * (0.80 + 0.35 * v + 0.10 * np.sin(v * 70))[..., None], share="barbillon", px=(20, 90), flat=True, mesh="barbillons")

    def barbels(self):
        b = self.d.get("barbels", 0) * self.L
        if b <= 0 or self.id == "passeur":
            return
        L, H, W = self.L, self.H, self.W
        fam = self.p["fam"]
        for side in (1, -1):
            c = self.mline[0] * [1, 1, side]
            if fam == "silure" and not self.p.get("chin"):
                o, _ = self.at(0.955, 0.06, side)
                self.whisker(f"barbillon_{side}", [o - v3(.01 * L, 0, 0), o + v3(.03, .05, .13 * side) * b, o + v3(-.14, .05, .32 * side) * b, o + v3(-.50, -.10, .44 * side) * b, o + v3(-.92, -.34, .40 * side) * b], .0105 * L, .0022 * L, 18)
                for k in (0, 1):
                    o = self.base(np.array([0.5 - side * (0.05 + 0.07 * k)]), np.array([0.930 - 0.022 * k]))[0]
                    self.whisker(f"menton_{side}_{k}", [o + v3(0, .004 * L, 0), o + v3(.02, -.14, .05 * side) * b, o + v3(-.10, -.26, .10 * side) * b, o + v3(-.26, -.30, .13 * side) * b], .0052 * L, .0016 * L, 10)
            elif self.p.get("nose"):                                              # barbeau : deux au bout du museau, deux au coin
                for k, (t, u, l) in enumerate(((.972, .105, .75), (.930, .130, 1.0))):
                    o = self.base(np.array([0.5 - side * u]), np.array([t]))[0]
                    self.whisker(f"barbillon_{side}_{k}", [o + v3(0, .004 * L, 0), o + v3(.04, -.20, .16 * side) * b * l, o + v3(-.16, -.42, .24 * side) * b * l, o + v3(-.42, -.50, .26 * side) * b * l], .0055 * L, .0018 * L)
            elif not self.p.get("chin"):
                for k, l in enumerate((1.0, .5) if fam == "carpe" else (1.0,)):
                    o = c + v3(.012 * L * k, .012 * L * k, 0)
                    self.whisker(f"barbillon_{side}_{k}", [o - v3(0, 0, .004 * L * side), o + v3(-.02, -.30, .28 * side) * b * l, o + v3(-.22, -.62, .40 * side) * b * l, o + v3(-.42, -.80, .42 * side) * b * l], .0062 * L * (.7 + .3 * l), .0022 * L, 7)
        if self.p.get("chin"):                                                    # lotte : un seul barbillon au menton
            o = self.base(np.array([0.5]), np.array([0.945]))[0]
            self.whisker("barbillon", [o + v3(0, .004 * L, 0), o + v3(.04, -.30, .02) * b, o + v3(-.04, -.62, .05) * b, o + v3(-.24, -.88, .06) * b], .0070 * L, .0020 * L)

    def cone(self, name, o, d, l, r, col, share, mesh, nu=6):
        o, d = np.asarray(o, float), np.asarray(d, float) / np.linalg.norm(d)
        self.M.add("corps", name, tube([o - d * l * .15, o + d * l * .5, o + d * l], [r, r * .72, r * .06]), nu, 2, lambda u, v, P: full(col, u) * (0.72 + 0.34 * v)[..., None], share=share, px=(16, 24), flat=True, mesh=mesh)

    def teeth(self, n):
        w = self.p["mouth"][3] * self.L
        for side in (1, -1):
            for k in range(n):
                m = self.mline[int(6 + 46 * k / max(n - 1, 1))]
                big = 1.6 if (k in (n - 2, n // 3)) else 1.0
                up = -1 if k % 2 else 1
                o = m * [1, 1, side] + v3(0, -up * w * .25, w * .25 * side)
                self.cone(f"dent_{side}_{k}", o, (0, up, .28 * side), w * 1.25 * big, w * .27 * big, v3(.93, .90, .80), "dent", "dents")

    def sucker(self):
        """Lamproie : ventouse ronde, garnie de dents cornées en cercles."""
        L = self.L
        c = v3(.5 * L, (self.p["top"][-1][1] + self.p["bot"][-1][1]) / 2 * self.H, 0)
        R = .53 * self.H
        B = np.array([[.42, .908, 0], [-.908, .42, 0], [0, 0, 1]]).T                   # pavillon tourné vers le bas et l'avant

        prof = np.array([(-.75, .90), (-.30, 1.04), (.10, 1.24), (.24, 1.20), (.20, 1.05), (-.02, .80), (-.22, .45), (-.42, .22), (-.95, .12), (-1.0, 0)])

        def f(u, v):
            k = v * (len(prof) - 1)
            i = np.minimum(k.astype(int), len(prof) - 2)
            g = (k - i)[..., None]
            q = prof[i] * (1 - g) + prof[i + 1] * g
            a = u * TAU
            r = q[..., 1] * (1 + .05 * np.sin(a * 16) * np.exp(-((v - .3) / .1) ** 2))
            X = q[..., 0] * R + .10 * L * 0
            turn = smooth(0, .25, v)[..., None]
            flat = lay(X, r * R * np.cos(a), r * R * np.sin(a))
            return c + flat * (1 - turn) + (flat @ (np.array([[.94, .34, 0], [-.34, .94, 0], [0, 0, 1]]))) * turn

        def paint(u, v, P):
            out = full(lerp(self.c["side"], self.c["back"], .3), u)
            out = mix(out, v3(.72, .48, .42), smooth(.30, .42, v))
            out = mix(out, v3(.30, .12, .12), smooth(.62, .86, v))
            out = out * (.90 + .16 * np.sin(u * TAU * 16) * np.exp(-((v - .3) / .12) ** 2))[..., None]
            for k, (vv, n) in enumerate(((.47, 22), (.55, 18), (.63, 14))):
                r = np.hypot(((u * n + .5 * (k % 2)) % 1 - .5) / .30, (v - vv) / .024)
                out = mix(out, v3(.90, .72, .34), smooth(1.1, .8, r))
            return out
        self.M.add("corps", "ventouse", f, 36, 0, paint, us=np.linspace(0, 1, 37), vs=np.linspace(0, 1, 28), share="ventouse", px=(280, 150), flat=True, mesh="ventouse", inside=c - v3(.05 * L, 0, 0))
        for k, (vv, n) in enumerate(((.47, 22), (.55, 18), (.63, 14))):
            for i in range(n):
                u = np.array([(i + .5 - .5 * (k % 2)) / n])
                o, q = f(u, np.array([vv]))[0], f(u, np.array([.80]))[0]
                self.cone(f"dent_{k}_{i}", o, (q - o) * [.3, .3, .3] + v3(.8, -.25, 0) * R, .13 * R, .035 * R, v3(.93, .76, .38), "dent", "dents", 5)

    # --- Boss ---

    def on_skin(self, t, around):
        """Point et normale de la peau, `around` : angle depuis le dos (radians, positif vers +Z)."""
        u, e = around / TAU % 1.0, 1e-3
        P = self.skin(np.array([u, u + e, u]), np.array([t, t, t + e]))
        n = np.cross(P[1] - P[0], P[2] - P[0])
        n /= np.linalg.norm(n)
        c = self.base(np.array([0.0, 0.5]), np.array([t, t])).mean(0)
        return P[0], n if n @ (P[0] - c) > 0 else -n

    def old_mother(self):
        """Vieille Mère : bougies fondues, ex-voto de laiton ficelés, hameçons et vieux fils restés dans la gueule."""
        import json
        L, pal = self.L, self.M.pal
        U = self.L / 3.6                                                       # 1 m réel dans le repère du modèle (3,6 m en moyenne)
        rng = np.random.default_rng(4407)
        spots, anchors = [(.24, .1), (.31, -.25), (.39, .2), (.46, -.1), (.53, .28), (.74, -.2), (.80, .15)], []
        wax = pal["folk_wax"]

        def melt(u, v, P):
            drip = np.abs(np.sin(u * TAU * 2.5 + 2 * np.sin(v * 5)))
            out = full(wax * .94, u) * (.72 + .32 * v + .12 * drip)[..., None]
            out = mix(out, wax * .55, .6 * smooth(.25, 0, v))
            return mix(out, v3(.98, .82, .48), .7 * smooth(.86, .98, v))
        for i, (t, side) in enumerate(spots):
            o, n = self.on_skin(t, math.asin(side) * 1.1)
            up = v3(rng.uniform(-.12, .12), 1, side * .7)
            up /= np.linalg.norm(up)
            h, r = rng.uniform(.12, .20) * U, .030 * U
            top = o + up * h
            f = tube([o - up * .03 * U, o + up * .015 * U, o + up * .045 * U, o + up * h * .75, top], [r * 2.1, r * 1.65, r * 1.05, r * .92, r * .95], disp=lambda u, v, k=i: .0045 * U * np.sin(u * TAU * 3 + k + v * 4) * (1 - v), caps=(0, .05))
            self.M.add("corps", f"bougie_{i}", f, 12, 10, melt, share="bougie", px=(110, 110), flat=True, mesh="bougies")
            for j in range(3):                                                  # coulures
                a = rng.uniform(0, TAU)
                x = np.cross(up, v3(1, 0, 0))
                dirn = v3(1, 0, 0) * math.cos(a) + x * math.sin(a)
                self.M.add("corps", f"coulure_{i}_{j}", tube([top - up * .004 * U + dirn * r * .85, o + up * h * rng.uniform(.45, .7) + dirn * r * 1.05, o + up * h * rng.uniform(.15, .4) + dirn * r * 1.15], [.007 * U, .008 * U, .011 * U], caps=(.1, .15)), 6, 5, melt, share="bougie", px=(110, 110), flat=True, mesh="bougies")
            self.cone(f"meche_{i}", top, up, .024 * U, .0035 * U, v3(.10, .08, .07), "meche", "bougies", 5)
            anchors.append([round(float(x), 4) for x in (*(top + up * .012 * U), *up)])
        self.anchors = {"flammes": anchors}
        brass, rope = pal["fisher_brass"], pal["folk_rope"]

        def plate(u, v, P):
            x, y = u - .5, v - .5
            edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))
            out = full(brass * 1.15, u) * (.86 + .22 * fbm(lay(u * 6, v * 8, 0 * u), 1, 4, 2) - .35 * smooth(.09, .06, edge) + .35 * smooth(.055, .02, edge))[..., None]
            out = mix(out, v3(.28, .42, .34), .45 * smooth(.2, .6, fbm(lay(u * 5, v * 6, 0 * u), 1, 4, 8)))
            eye = np.maximum(smooth(.035, .015, np.abs(np.hypot(x * 1.6, y * 3.2) - .42)), smooth(.13, .10, np.hypot(x * 1.6, y * 1.6)))
            for k in range(3):
                eye = np.maximum(eye, .8 * smooth(.014, .006, np.abs(y + .28 + .06 * k)) * (np.abs(x) < .26 - .04 * k))
            return mix(out, brass * .30, .85 * np.clip(eye, 0, 1))
        for k in range(6):
            t, a = .27 + .105 * k, (-.62 if k % 2 == 0 else .62) * (1.35 if k in (1, 4) else 1)
            o, n = self.on_skin(t, a)
            x = v3(1, 0, 0) - n * n[0]
            x /= np.linalg.norm(x)
            y = np.cross(n, x) * (1 if a < 0 else -1)
            w = rng.uniform(-.25, .25)
            x, y = x * math.cos(w) + y * math.sin(w), y * math.cos(w) - x * math.sin(w)
            sx, sy = .080 * U, .100 * U
            f = lambda u, v, o=o, n=n, x=x, y=y: o + n * (.010 * U + .004 * U * np.sin(u * 5))[..., None] + x * ((u - .5) * 2 * sx)[..., None] + y * ((v - .5) * 2 * sy)[..., None]
            self.M.add("corps", f"plaque_{k}", f, 4, 4, plate, closed=False, share="plaque", px=(150, 180), flat=True, mesh="ex_voto", inside=o - n * U)
            # Ficelle qui passe dans la plaque et fait le tour du dos.
            arc = np.array([self.on_skin(t + .004 * math.sin(j), a * (1 - j / 5) + (-a) * j / 5)[0] + self.on_skin(t, a * (1 - j / 5) + (-a) * j / 5)[1] * (.026 if j in (0, 1) else .012) * U for j in range(6)])
            self.M.add("corps", f"ficelle_{k}", tube(arc, [.0085 * U] * 2), 6, 16, lambda u, v, P: full(rope * 1.35, u) * (.70 + .45 * np.abs(np.sin((u + v * 34) * TAU)))[..., None], share="ficelle", px=(30, 200), flat=True, mesh="ex_voto")
        iron = v3(.22, .20, .20)
        for k, (m, side) in enumerate(((8, 1), (22, -1), (40, 1), (30, 1), (14, -1))):    # hameçons
            o = self.mline[m] * [1, 1, side] + v3(0, -.004 * L, .003 * L * side)
            s = rng.uniform(.75, 1.25) * .055 * U
            j = np.linspace(0, 1, 12)
            hook = np.stack([.25 * np.sin(j * 4.4) * (j > -1), -.9 + 1.1 * (1 - j) + .35 * np.cos(j * 4.4), .30 + .15 * j], -1) * [1, 1, side] * s + o
            self.M.add("corps", f"hamecon_{k}", tube(hook, [.0055 * U, .0055 * U, .002 * U]), 6, 14, lambda u, v, P: full(iron, u) * (.8 + .5 * np.abs(np.sin(u * TAU)))[..., None] + (.18 * smooth(.2, .5, noise(lay(u * 3, v * 14, 0 * u), 1, 2)))[..., None] * v3(.9, .35, .1), share="fer", px=(24, 90), flat=True, mesh="hamecons")
            a = hook[0]
            l = rng.uniform(.25, .60) * U
            self.M.add("corps", f"fil_{k}", tube([a, a + v3(-.25, -.10, .12 * side) * l, a + v3(-.62, -.42, .16 * side) * l, a + v3(-1.0, -.55, .10 * side) * l], [.0022 * U] * 2), 4, 14, lambda u, v, P: full(v3(.66, .68, .62), u), share="fil", px=(8, 16), flat=True, mesh="hamecons")

    def ferryman(self):
        """Le Passeur : cuirasse de plaques osseuses, oboles de cuivre incrustées, tige de fer au museau (la lanterne reste à part)."""
        L, pal = self.L, self.M.pal
        U = L / 4.1
        rng = np.random.default_rng(5113)
        bone = pal["folk_bone"] * .66

        def scute(u, v, P):
            """v : 0 au bord, 1 au sommet."""
            a = u * TAU
            q = lay(np.cos(a) * 3, np.sin(a) * 3, v * 3)
            out = full(bone, u) * (.70 + .42 * v + .22 * fbm(q, 1.4, 4, 3))[..., None]
            out = out * (1 - .26 * smooth(.55, .95, np.abs(np.sin(a * 7))) * smooth(.95, .35, v))[..., None]
            out = mix(out, bone * .38, .75 * smooth(.16, .0, v))
            out = mix(out, np.clip(bone * 1.5, 0, 1), .75 * smooth(.80, 1.0, v))
            return mix(out, v3(.22, .28, .17), .55 * smooth(.10, .45, fbm(q, 1.0, 4, 9)) * smooth(.8, .3, v))

        def shield(name, t, around, a, b, h, tilt=.35):
            o, n = self.on_skin(t, around)
            x = v3(1, 0, 0) - n * n[0]
            x /= np.linalg.norm(x)
            y = np.cross(n, x)

            def f(u, v):
                g = u * TAU
                k = (np.abs(np.cos(g)) ** 1.35 + np.abs(np.sin(g)) ** 1.35) ** (-1 / 1.35)
                r = (1 - v) * k
                z = h * (v ** 1.5) - .004 * L * (1 - v) ** 2
                return o + x * (r * np.cos(g) * a - tilt * h * v * 1.6)[..., None] + y * (r * np.sin(g) * b)[..., None] + n * z[..., None]
            self.M.add("corps", name, f, 14, 6, scute, share="plaque_os", px=(240, 150), flat=True, mesh="cuirasse", us=np.linspace(0, 1, 15), vs=np.linspace(0, 1, 7), inside=o - n * L)
        for i in range(13):
            t = .175 + (.735 - .175) * i / 12
            k = .72 + .55 * math.sin(math.pi * (t - .02))
            shield(f"dos_{i}", t, 0.0, .0265 * L * k, .0185 * L * k, .0215 * L * k)
        for s in (1, -1):
            for i in range(22):
                t = .035 + (.725 - .035) * i / 21
                k = .60 + .62 * math.sin(math.pi * (t + .06))
                shield(f"flanc_{s}_{i}", t, s * 1.36, .0150 * L * k, .0155 * L * k, .0080 * L * k)
            for i in range(9):
                t = .36 + (.70 - .36) * i / 8
                shield(f"ventre_{s}_{i}", t, s * 2.34, .0185 * L, .0115 * L, .0080 * L)
            for i, (t, a, r) in enumerate(((.775, .55, 1.25), (.815, .30, 1.0), (.790, 1.15, 1.05), (.865, .35, .75), (.755, .95, .85))):
                shield(f"crane_{s}_{i}", t, s * a, .0210 * L * r, .0125 * L * r, .0030 * L, 0)
        copper = lerp(pal["fisher_brass"], pal["folk_paint"], .35)

        def coin(u, v, P):
            r, a = 1 - np.clip((v - .3) / .7, 0, 1), u * TAU
            x, y = r * np.cos(a), r * np.sin(a)
            out = full(copper, u) * (.85 + .25 * fbm(lay(x * 3, y * 3, 0 * u), 1, 4, 2))[..., None]
            rel = np.maximum(smooth(.06, .02, np.abs(r - .82)), smooth(.05, .02, np.abs(np.hypot((x + .05) * 1.1, y - .08) - .36)))
            rel = np.maximum(rel, smooth(.045, .02, np.abs(y + .50)) * (np.abs(x) < .42))
            out = mix(out, copper * .42, .75 * rel)
            out = mix(out, np.clip(copper * 1.4 + .05, 0, 1), .5 * smooth(.05, .01, np.abs(r - .90)))
            return mix(out, v3(.32, .56, .48), .75 * smooth(.05, .42, fbm(lay(x * 2 + 4, y * 2, 0 * u), 1.2, 4, 7)))
        for k in range(16):
            t = .15 + .58 * k / 15 + rng.uniform(-.012, .012)
            a = (.92 if k % 2 == 0 else -.92) + rng.uniform(-.10, .10)
            o, n = self.on_skin(t, a)
            n = n + rng.uniform(-.18, .18, 3)
            n /= np.linalg.norm(n)
            x = np.cross(n, v3(0, 0, 1))
            x /= np.linalg.norm(x)
            y, r = np.cross(n, x), rng.uniform(.056, .074) * U
            prof = np.array([(1.0, -.25), (1.03, .16), (.95, .24), (0, .20)])

            def f(u, v, o=o, n=n, x=x, y=y, r=r):
                j = v * 3
                i = np.minimum(j.astype(int), 2)
                g = (j - i)[..., None]
                q = prof[i] * (1 - g) + prof[i + 1] * g
                return o + x * (q[..., 0] * r * np.cos(u * TAU))[..., None] + y * (q[..., 0] * r * np.sin(u * TAU))[..., None] + n * (q[..., 1] * r)[..., None]
            self.M.add("corps", f"obole_{k}", f, 16, 3, coin, share="obole", px=(200, 110), flat=True, mesh="oboles", us=np.linspace(0, 1, 17), vs=np.array([0, 1 / 3, 2 / 3, 1]), inside=o - n * L)
        # Tige plantée dans le museau, recourbée : la lanterne pend à son bout.
        o, n = self.on_skin(.945, 0)
        bend = o + v3(.10, .40, 0) * U
        hook = o + v3(.34, .47, 0) * U
        rust = lambda u, v, P: mix(full(v3(.17, .16, .16), u) * (.8 + .4 * np.abs(np.sin(u * TAU)))[..., None], v3(.44, .24, .13), .8 * smooth(.0, .4, fbm(lay(np.cos(u * TAU), np.sin(u * TAU), v * 12), 1.3, 4, 3)))
        self.M.add("corps", "tige", tube([o - v3(.02, .06, 0) * U, o + v3(.01, .14, 0) * U, bend, o + v3(.22, .54, 0) * U, hook, hook + v3(.03, -.03, 0) * U, hook + v3(.0, -.055, 0) * U], [.019 * U, .016 * U, .014 * U, .012 * U, .011 * U, .009 * U], caps=(0, .02)), 8, 30, rust, share="rouille", px=(40, 240), flat=True, mesh="tige")
        for k in range(3):                                                       # collier de fer et clous autour du museau
            c = self.base(np.array([0., .5]), np.array([.93 + .012 * k] * 2)).mean(0)
            ang = np.linspace(0, 1, 25)
            ringp = np.array([self.on_skin(.93 + .012 * k, a * TAU)[0] + self.on_skin(.93 + .012 * k, a * TAU)[1] * .004 * U for a in ang])
            ringp[-1] = ringp[0]
            self.M.add("corps", f"collier_{k}", tube(ringp, [.0085 * U] * 2), 6, 24, rust, share="rouille", px=(40, 240), flat=True, mesh="tige")
        self.anchors = {"crochet": [round(float(x), 4) for x in hook + v3(.0, -.012, 0) * U]}
        for side in (1, -1):                                                      # quatre barbillons devant la bouche
            for k in (0, 1):
                b = o = self.base(np.array([.5 - side * (.035 + .075 * k)]), np.array([.905]))[0]
                self.whisker(f"barbillon_{side}_{k}", [b + v3(0, .004 * L, 0), b + v3(.010 - .012 * k, -.020, (.004 + .010 * k) * side) * L, b + v3(.004 - .016 * k, -.042, (.008 + .018 * k) * side) * L, b + v3(-.012 - .018 * k, -.060, (.010 + .022 * k) * side) * L], .0042 * L, .0014 * L)

    # --- Assemblage ---

    def build(self):
        p = self.p
        self.anchors = {}
        self.body_first = True
        # Le corps est peint en dernier dans le temps (il lui faut les pieds des nageoires) mais rangé en premier.
        self.body()
        for i, spec in enumerate(p["dorsal"]):
            self.median(f"dorsale_{i}", spec, 1, min(1.25, 0.70 + 0.5 * self.d["dorsal_size"]) if p["fam"] in ("cyprin", "carpe") else 1.0)
        self.median("anale", p["anal"], -1)
        self.tail()
        if p["pect"]:
            self.pair("pectorale", p["pect"], False)
        if p["pelv"]:
            self.pair("pelvienne", p["pelv"], True)
        if p.get("adipose"):
            self.adipose(p["adipose"])
        self.eyes()
        if self.mline is not None:
            self.barbels()
        if p.get("teeth"):
            self.teeth(p["teeth"])
        if p.get("sucker"):
            self.sucker()
        if self.id == "vieille_mere":
            self.old_mother()
        if self.id == "passeur":
            self.ferryman()
        self.M.paint(self.size // 2 if "--brouillon" in sys.argv else self.size)
        out = os.path.join(ROOT, "art", "poissons")
        os.makedirs(out, exist_ok=True)
        self.M.save(os.path.join(out, self.id + ".bbmodel"))
        if "--jeu" in sys.argv:
            tex = os.path.join(ROOT, "assets", "models", "poissons")
            os.makedirs(tex, exist_ok=True)
            open(os.path.join(tex, self.id + ".png"), "wb").write(self.M.png)
        return f"{self.id} {self.M.triangles}" + (f" {self.anchors}" if self.anchors else "")


def fiches():
    out = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "resources", "fish", "*", "*.tres"))):
        d = tres(path)
        out[d["id"]] = d
    return out


def make(id):
    return Poisson(id, fiches()[id]).build()


if __name__ == "__main__":
    ids = [a for a in sys.argv[1:] if not a.startswith("--")] or [i for i in fiches() if i in ESPECES]
    with Pool(min(6, len(ids))) as pool:
        for line in pool.imap(make, ids):
            print(line, flush=True)
