"""Les deux boss : la Vieille Mère et le Passeur."""
import numpy as np

from especes import SILURE, _barbes_silure, ana, cau, corps, dor, espece, moss, moustache, nageoire, paires, peau_nue, scar, tete
from sculpture import F, along, bell, hexa, mix, noise, plain, ramp, smooth_path, step, unit


# --- La Vieille Mère : silure géant couvert de cierges et d'ex-voto ----------------------------------------------------

CIERGES = [(.200, .10, .062), (.275, -.28, .072), (.365, .24, .054), (.440, -.10, .070), (.515, .34, .062), (.735, -.30, .066), (.800, .20, .058)]
PLAQUES = [(.250, .92), (.360, 1.02), (.470, .86), (.580, 1.00), (.690, .90)]


def _vieille(fish, c):
    peau_nue(fish, c, "141816", "363C36", "8E8C7C", 201, "0B0E0D", .30, .85); moss(c, .62, 203, .50)
    for a, b, w, s in (((.40, .050), (.53, -.045), .0060, 11), ((.62, .045), (.70, -.020), .0050, 0), ((.30, .020), (.38, -.040), .0045, 0), ((.79, .040), (.86, -.010), .0045, 7), ((.55, .010), (.61, -.060), .0040, 0)):
        scar(c, a, b, w, s)
    for t, a, h in CIERGES:                                                           # cire coulée sur le dos
        r = np.hypot(c.t - t, (c.v * np.pi - abs(a)) * .075); run = noise(np.stack([c.t * 70, c.v * 0, c.v * 0], -1), 1, 205, 2); w = step(1.1, .8, r / .017) + step(1.0, .5, np.abs(c.t - t) / .013) * step(.40 + .16 * run, .30 + .16 * run, c.v) * step(0, .02, c.v); w = np.clip(w, 0, 1); c.col = mix(c.col, ramp(np.clip(.6 + .3 * c.fine, 0, 1), "7E6E48", "B8A87C", "D8CCA6"), w * .92); c.h = c.h * (1 - w) + w * .0022; c.rough = c.rough * (1 - w) + .38 * w; c.sheen = c.sheen * (1 - w)


def _ex_voto(f):
    _barbes_silure(f, 1.05); f.wicks = []
    for t, a, h in CIERGES:                                                           # cierges plantés dans la peau, et leur cire
        o, n = f.spot(t, abs(a), 1 if a >= 0 else -1); up = unit(n * .55 + np.array([-.03, 1, 0]) * .45); q = np.linspace(0, 1, 7); f.tube([o - n * .004 + up * h * x for x in q], np.array([.0170, .0125, .0108, .0104, .0100, .0098, .0090]), "cire", 10); top = o - n * .004 + up * h
        f.lump(top, .0092, "cire_chaude", False, (1, .45, 1), 5, 10); f.tube([top, top + up * .0065], .0011, "meche", 5); f.wicks.append((top + up * .0065, up))
        for k in range(4):
            b = f.rng.uniform(0, 6.28); s = np.array([np.cos(b), 0, np.sin(b)]); l = f.rng.uniform(.35, .8); f.tube([top - up * h * l * x + s * (.0092 + .0022 * x) for x in np.linspace(.04, 1, 5)], np.array([.0018, .0022, .0026, .0030, .0022]), "cire", 5)
    for i, (t, a) in enumerate(PLAQUES):                                              # plaques de laiton nouées sur le dos
        for side in (1, -1):
            if (i + (side < 0)) % 2 == 0:
                continue
            o, n = f.spot(t, a, side); x = unit(np.array([1.0, 0, 0]) - n * n[0]); y = np.cross(n, x) * (1 if side < 0 else -1); w = f.rng.uniform(-.2, .2); x, y = x * np.cos(w) + y * np.sin(w), y * np.cos(w) - x * np.sin(w); y = y * np.sign(y[1]); path = [o + n * (.0050 + .0012 * np.sin(q * 5)) + y * (.024 - .058 * q) for q in np.linspace(0, 1, 5)]; f.leaf(path, [.0190] * 5, "plaque", n, False, .06, across=5)
            arc = [f.spot(t + .003 * np.sin(j * 2), a * (1 - j / 5), side) for j in range(6)]; f.tube(smooth_path([p + m * (.0042 if j else .0080) for j, (p, m) in enumerate(arc)], 3), .0020, "ficelle", 5)
    for t, side, s in ((.960, 1, .046), (.942, -1, .040), (.925, 1, .050), (.950, -1, .034)):
        f.hook((t, -.052, .056 * side), s, f.rng.uniform(.10, .22))
    f.weed((.560, -.060, .075), 7, .10); f.weed((.330, -.045, .036), 6, .08)


def _plaque(fish, x, y):
    """Ex-voto de laiton : un œil gravé et trois lignes de prière."""
    X, Y = y * 2 - 1, 1 - x * 2; n = noise(np.stack([x * 6, y * 6, x * 0], -1), 1, 31, 4); c = ramp(np.clip(.5 + .4 * n, 0, 1), "4A3412", "8E6A28", "C8A04E"); edge = np.maximum(np.abs(X), np.abs(Y)); g = step(.06, .02, np.abs(edge - .84)); oeil = np.abs(np.hypot(X * .9, (Y - .30) * 1.9 + .0) - .52); g = np.maximum(g, step(.06, .02, oeil) * (np.abs(Y - .3) < .32)); g = np.maximum(g, step(.17, .13, np.hypot(X, Y - .30)))
    for k in range(3):
        g = np.maximum(g, step(.045, .02, np.abs(Y + .28 + .17 * k)) * (np.abs(X) < .58 - .1 * k) * (np.sin(X * 34 + k * 2) > -.75))
    c = mix(c, hexa("1E1408"), g * .85); return mix(c, hexa("4E7A66"), .75 * step(.15, .55, n)), .40 + .25 * step(.15, .55, n), .6 * (1 - step(.15, .55, n)), 0.0


espece("vieille_mere", seed=201, fine=.75, cell=.0044, **SILURE, **tete(.755, .050, -.078, (.892, .034, .0120), (.898, -.024, -.004), .034, iris=("8E9690", "C2C8C0", "ECEEE6"), pupil=(.20, .20), veil=.95, veil_col=hexa("DDE4DE"), eye_glow=.55, lip=.0075, tip=.990, low=1.000, m=dict(throat=(.07, .016, .7))),
       fins=[dor(.655, .600, .085, [(0, .8), (.3, 1), (1, .6)], 6, wear=1), ana(.500, .035, .080, [(0, .45), (.08, .85), (.4, 1), (.8, .86), (1, .6)], 46, (30, 50), wear=1, tears=14, cols=46), cau(.130, 1.0, .036, 32, 17, wear=1, tears=6)] + paires(at=(.720, -.050), size=.135, pelv=.515, ptall=.085, py=-.068, wear=1),
       matters={"barbe": along("1A1C1A", "343A34", "5E6256", rough=.35), "cire": plain("7A6A44", "B4A478", "D6CAA4", .35), "cire_chaude": plain("D8A850", "F0D088", "FFF0C0", .25, 0, .35), "meche": plain("0C0A08", "181410", "2A221A", .9), "plaque": _plaque, "ficelle": plain("3E2E1A", "7A6038", "A88A58", .85, 0, 0, 14)}, paint=_vieille, paint_fin=lambda f, c: nageoire(f, c, "0D100F", "242A26", "3C423A", "5E6456", .15), extras=_ex_voto)


# --- Le Passeur : esturgeon cuirassé, pavé d'oboles, une lanterne au museau -------------------------------------------------

def _passeur(fish, c):
    peau_nue(fish, c, "181A16", "403E32", "A09880", 211, "0E100C", .40, .55, (8, 11, 11)); g = np.sin(c.t * 420) * np.sin(c.arc * 520 + np.floor(c.t * 66) * 1.6); c.h = c.h + .0005 * np.maximum(g, 0) * step(.95, .75, c.s); c.col = c.col * (1 + .16 * g * step(.95, .75, c.s))[..., None]; moss(c, .34, 213, .35)
    for a, b, w, s in (((.80, .030), (.87, -.010), .0050, 0), ((.52, .030), (.62, -.035), .0050, 9), ((.30, .030), (.36, -.030), .0045, 0)):
        scar(c, a, b, w, s)
    crane = noise(c.P, (30, 34, 34), 214, 2); plate = step(.07, .02, np.abs(crane)) * step(.74, .78, c.t) * step(.55, .42, c.s); c.col = c.col * (1 - .45 * plate)[..., None]; c.h = c.h - .0011 * plate


def _cuirasse(f):
    for i in range(13):
        k = .72 + .55 * np.sin(np.pi * (.155 + .0465 * i)); f.scute(.175 + .0465 * i, 0, .0250 * k, .0175 * k, .0210 * k)
    for i in range(20):
        k = .60 + .62 * np.sin(np.pi * (.10 + .036 * i)); f.scute(.040 + .0360 * i, 1.36, .0155 * k, .0150 * k, .0085 * k)
    for i in range(8):
        f.scute(.37 + .042 * i, 2.34, .0170, .0110, .0080)
    for k in range(16):                                                               # oboles des morts, prises dans la peau
        t = .16 + .57 * k / 15 + f.rng.uniform(-.01, .01); a = .90 + f.rng.uniform(-.10, .10); side = 1 if k % 2 == 0 else -1; o, n = f.spot(t, a, side); f.disc(o + n * .0012, unit(n + f.rng.uniform(-.16, .16, 3)), f.rng.uniform(.0140, .0180), .0026, "obole", 16, False, f.rng.uniform(0, 6))
    o, n = f.spot(.940, 0); o = o - n * .004; up = np.array([0, 1.0, 0]); path = smooth_path([o, o + (.002, .036, 0), o + (.024, .100, 0), o + (.056, .132, 0), o + (.084, .118, 0), o + (.090, .098, 0)], 5); f.tube(path, np.array([.0050, .0042, .0038, .0034, .0030, .0024]), "rouille", 8); f.wicks = [(path[-1] - up * .002, up)]
    for k in range(3):                                                                # collier de fer autour du museau
        f.tube([(lambda s: s[0] + s[1] * .0010)(f.spot(.928 + .010 * k, abs(a), 1 if a >= 0 else -1)) for a in np.linspace(-np.pi, np.pi, 21)], .0024, "rouille", 6)
    for k, (dx, l) in enumerate(((0, .070), (.018, .058))):
        moustache(f, .902 + dx, -.046 + .006 * k, .008 + .006 * k, l, .0026, 1.1, .20)
    f.weed((.60, -.030, .062), 6, .08)


def obole(fish, x, y):
    """Pièce de cuivre : un profil d'encapuchonné, une rame, du vert-de-gris."""
    X, Y = x * 2 - 1, 1 - y * 2; r = np.hypot(X, Y); n = noise(np.stack([x * 5, y * 5, x * 0 + 2], -1), 1, 33, 4); c = ramp(np.clip(.52 + .38 * n, 0, 1), "3E1E0E", "8A4E22", "C88648"); g = np.maximum(step(.06, .02, np.abs(r - .80)), step(.05, .02, np.abs(np.hypot(X * 1.25, (Y - .12) * .95) - .42)) * (Y > -.32)); g = np.maximum(g, step(.17, .12, np.hypot(X * 1.2, Y - .14))); g = np.maximum(g, step(.05, .02, np.abs(X * .5 + Y + .02)) * (np.abs(X) > .40) * (r < .72)); g = np.maximum(g, step(.05, .02, np.abs(Y + .46)) * (np.abs(X) < .42))
    c = mix(c, hexa("1C0D06"), g * .8); v = step(.10, .5, n); return mix(c, hexa("4C8874"), v * .8), .34 + .35 * v, .75 * (1 - v), 0.0


espece("passeur", seed=211, fine=.62, cap=.955, cell=.0040, **corps(.130, .135, [(0, .230), (.08, .225), (.25, .340), (.45, .455), (.62, .500), (.73, .460), (.82, .350), (.90, .190), (.96, .085), (1, .050)], [(0, -.230), (.08, -.225), (.25, -.330), (.45, -.440), (.62, -.490), (.75, -.485), (.84, -.450), (.92, -.290), (.97, -.160), (1, -.08)], [(.08, .30), (.25, .56), (.45, .88), (.62, 1.0), (.75, .98), (.84, .76), (.92, .46), (1, .24)]),
       gill=dict(at=.735, high=.040, low=-.056, lift=.0055, lean=.040, bulge=.026, cheek=[(.835, .026), (.815, .006), (.812, -.016), (.832, -.036), (.868, -.040)]), eye=(.850, .017, .0085), iris=("4A2A08", "D08A24", "FFD878"), veil=.0, eye_glow=.9, nostrils=[(.882, .012, .0034)], sculpt=lambda f, t, y, z, d: d + .0060 * bell(np.hypot((t - .868) * .9, y + .058), .0105) - .0030 * bell(np.hypot((t - .868) * .75, y + .055) - .0155, .0045),
       fins=[dor(.270, .130, .100, [(0, .6), (.15, 1), (.5, .64), (1, .38)], 20, (14, 46), wear=1, tears=5), ana(.200, .110, .085, [(0, .6), (.2, 1), (.6, .64), (1, .40)], 15, (20, 50), wear=1, tears=4), dict(kind="tail", size=.260, base=.030, len=[(0, 1), (.10, .97), (.32, .62), (.55, .50), (.80, .60), (1, .55)], angle=(30, -52), rays=24, bend=0, ruffle=.010, wear=1, tears=8)] + paires(at=(.705, -.042), size=.140, pelv=.340, ptall=.085, py=-.052, wear=.9),
       matters={"barbe": along("2A2A22", "545244", "8A8672", rough=.4), "ecusson": along("16160F", "35342A", "5E5A48", "8E866A", rough=.55), "obole": obole}, paint=_passeur, paint_fin=lambda f, c: nageoire(f, c, "0E100E", "262822", "403F34", "625E4E", .15), extras=_cuirasse)
