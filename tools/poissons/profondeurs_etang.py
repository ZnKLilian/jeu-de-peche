"""Poissons nés des profondeurs de l'Étang (zones 8 à 14). Règle : une silhouette de vrai poisson, dont le lieu est un organe."""
import numpy as np

from especes import P3, _crocs, ana, cau, corps, dor, espece, lips, moss, moustache, nageoire, paires, peau_nue, robe, scar, tete
from sculpture import F, along, bell, cellules, chance, eye, flesh, hexa, mix, noise, plain, polyline, ramp, scales, smax, smin, smooth_path, step

# --- La Nacre ------------------------------------------------------------------------------------------------------

def nacre(c, seed=3, cols=("322C3C", "7A6A7C", "BCA6AC", "DCCCC6")):
    """Nacre : couches de croissance qui ondulent, où passent le rose, le vert d'eau et l'or."""
    n = noise(c.P, (4, 6, 5), seed, 4); q = noise(c.P + .05 * n[..., None], (3, 4, 3), seed + 1, 3); bands = np.sin((q * 5 + c.s * 3 + n) * 9); fine = noise(c.P, 60, seed + 2, 3)
    col = ramp(np.clip(.46 + .30 * n + .07 * bands + .22 * step(.15, .8, c.s) - .30 * step(.22, 0, c.s), 0, 1), *cols); hue = noise(c.P, (7, 9, 7), seed + 3, 3) + .35 * bands
    col = mix(col, col * F([1.16, .84, 1.00]), .7 * step(.10, .7, hue)); col = mix(col, col * F([.76, 1.08, 1.04]), .8 * step(-.10, -.7, hue)); col = mix(col, col * F([1.14, 1.04, .74]), .6 * step(.3, .8, -n + .3 * bands))
    return col * (1 + .05 * fine)[..., None], bands, fine, n


COQUE = dict(x=.835, y=.085, r=.255, a0=np.radians(172), a1=np.radians(292), ribs=9)


def _coque(t, y):
    """Coquille Saint-Jacques qui sert d'ouïe : (avancée du crochet au bord, côte, dedans)."""
    q = COQUE; dx, dy = t - q["x"], y - q["y"]; rho = np.hypot(dx, dy); a = np.arctan2(dy, dx) % (2 * np.pi); f = (a - q["a0"]) / (q["a1"] - q["a0"]); rib = np.abs(np.sin(np.pi * f * q["ribs"]))
    edge = q["r"] * (.72 + .28 * np.sin(np.pi * np.clip(f, 0, 1))) * (1 + .035 * rib); inside = step(-.03, .01, f) * step(1.03, .99, f)
    return rho / edge, rib, inside


def _sculpt_perliere(fish, t, y, z, d):
    k, rib, inside = _coque(t, y); flank = step(.10, .45, z / np.maximum(fish.wid(t), .004)); h = (.004 + .026 * k**1.5 + .0050 * rib * step(.05, .5, k)) * step(1.004, .985, k) * inside
    d = d - h * flank + .006 * bell(k - 1.03, .025) * inside * flank
    for x, yy, r in PERLES:                                                           # alvéoles où dorment les perles
        rho = np.hypot(t - x, y - yy); d = d - r * .55 * bell(rho - r * 1.15, r * .38) * flank + r * .5 * bell(rho, r * .8) * flank
    return d


PERLES = [(.545, .020, .0165), (.475, .028, .0150), (.408, .030, .0135), (.345, .028, .0118), (.288, .025, .0100), (.236, .021, .0084), (.190, .017, .0070), (.148, .014, .0056)]


def _perliere(fish, c):
    col, bands, fine, n = nacre(c, 3); k, rib, inside = _coque(c.t, c.y); sh = inside * step(1.01, .99, k); h, rad, tone, free = scales(c, 11, 4, .8); keep = (1 - sh) * step(.85, .78, c.t) * step(.03, .08, c.t)
    col = col * (1 - .30 * (1 - step(0, .4, h)) * keep)[..., None] * (1 + .24 * (tone - .5) * keep)[..., None]; grow = np.sin(k * 58 + 2 * n)
    shell = ramp(np.clip(.30 + .42 * k + .16 * rib + .06 * grow, 0, 1), "281A26", "664656", "AE8A8A", "DCC6B8"); shell = mix(shell, hexa("6E3E50"), .38 * step(.4, .8, np.sin(k * 15 + .6)) * (1 - rib * .4)); col = mix(col, shell, sh)
    col = col * (1 - .75 * bell(k - 1.03, .028) * inside)[..., None]; mask = step(.80, .87, c.t); col = mix(col, ramp(np.clip(.4 + .3 * n + .1 * fine, 0, 1), "2C2430", "6A5A68", "B8A4A8"), mask * .72 * (1 - sh)); col = col * (1 - .75 * np.clip(bell(c.eye - 1.05, .22) + .5 * bell(c.eye - 1.25, .6), 0, 1))[..., None]
    for x, y, r in PERLES:
        q = np.hypot(c.t - x, c.y - y) / r; col = mix(col, hexa("3A2A34"), .8 * step(1.25, .9, q)); c.glow = np.maximum(c.glow, .22 * bell(np.maximum(q - .6, 0), 1.1))
    c.h = .0014 * h * keep + .0003 * fine + sh * (.0009 * grow * step(.1, .4, k)) + .0002 * bands; c.sheen = np.clip(.42 + .25 * tone * keep + .15 * n + .20 * sh - .3 * mask, 0, .9); c.rough = np.clip(.24 + .10 * fine + .12 * (1 - np.clip(h, 0, 1)) * keep, .1, 1); c.col = np.clip(col, 0, 1.1); c.fine = fine; lips(fish, c, "9A6670", .8)


def _nag_perliere(fish, c):
    """Nageoires en éventail de coquillage : côtes pleines, bandes de croissance."""
    grow = np.sin(c.v * 46 + c.web * 1.5); col = ramp(np.clip(.22 + .62 * c.v + .13 * c.ray + .05 * grow, 0, 1), "281A26", "6A4A5C", "A88690", "D2BCB4"); col = mix(col, hexa("522C42"), .55 * step(.45, .85, np.sin(c.v * 13 + .8)) * (1 - .5 * c.ray)); col = mix(col, col * F([.78, 1.06, 1.05]), .6 * step(.1, .6, c.web))
    c.col = col; c.h = c.h * 1.5 + .0004 * grow; c.sheen = .5 + .2 * c.ray; c.rough = np.full_like(c.v, .26); c.glow = .05 * c.v


def _bijoux(f):
    for x, y, r in PERLES:
        f.lump((x, y, float(f.side(np.array(x), np.array(y))) + r * .05), r, "perle", True, rows=9, cols=13)
    f.lump((1.000, -.030, 0), .0150, "perle", False, rows=9, cols=13)                 # la perle qu'elle garde entre les lèvres
    for t0, n in ((.60, 5), (.44, 4)):                                                # filaments de perles qui traînent sous le ventre
        z = .018; y0 = float(f.bot(np.array(t0))); path = smooth_path([(t0, y0 + .004, z), (t0 - .03, y0 - .05, z * 1.3), (t0 - .10, y0 - .09, z * 1.5), (t0 - .19, y0 - .10, z)], 8); f.tube(path, .0011, "fil", 4, True)
        for k in range(1, n + 1):
            f.lump(path[int(k * (len(path) - 1) / n)], .0085 - .0009 * k, "perle", True, rows=6, cols=9)


espece("perliere", length=.80, seed=11, top=[(-.06, .058), (0, .044), (.07, .050), (.18, .105), (.32, .185), (.48, .238), (.62, .242), (.75, .200), (.86, .125), (.94, .060), (1, .010)],
       bot=[(-.06, -.058), (0, -.044), (.07, -.050), (.18, -.105), (.32, -.182), (.48, -.226), (.64, -.226), (.76, -.190), (.86, -.135), (.94, -.085), (1, -.050)],
       wid=[(-.06, .0022), (-.02, .006), (0, .010), (.1, .018), (.3, .042), (.5, .060), (.65, .068), (.78, .066), (.88, .054), (.95, .038), (1, .024)], room=.05,
       eye=(.900, .018, .0360), eye_in=.40, orbit=.26, iris=("0E0A14", "2C2338", "6E6484"), pupil=(.55, .60), ring=.4, veil=.35, veil_col=hexa("DCD0E0"), eye_glow=.5, nostrils=[(.950, .012, .0035)],
       mouth=dict(corner=(.962, -.040), tip=(.996, -.014), low=(.990, -.050), lip=.0080, round=6.0, throat=(.04, .012, .5)), sculpt=_sculpt_perliere,
       fins=[dict(kind="dorsal", **{"from": .690, "to": .300}, size=.235, len=[(0, .62), (.22, 1), (.5, .92), (.8, .68), (1, .44)], angle=(-8, 54), rays=15, bend=10, ruffle=.016, waves=1.2, wear=.25, scallop=.10, ray=.21),
             dict(kind="anal", **{"from": .500, "to": .180}, size=.195, len=[(0, .66), (.25, 1), (.6, .82), (1, .46)], angle=(0, 56), rays=13, bend=10, ruffle=.012, waves=1.2, wear=.25, scallop=.10, ray=.21),
             dict(kind="tail", size=.240, base=.043, len=[(0, .70), (.2, .92), (.5, 1), (.8, .92), (1, .70)], angle=(62, -62), rays=15, bend=0, ruffle=.014, wear=.25, scallop=.10, ray=.21, close=.05),
             dict(kind="pect", at=(.560, -.120), size=.170, rays=11, len=[(0, .80), (.3, 1), (.7, .92), (1, .66)], angle=(14, -58), base=.026, base_tilt=66, out=42, cup=.25, bend=-6, ruffle=.006, wear=.2, scallop=.10, ray=.21, off=.012)],
       matters={"perle": plain("8E7E8C", "C8B8BE", "F2E8EA", .10, .5, .12, 3)}, paint=_perliere, paint_fin=_nag_perliere, extras=_bijoux)


ROND = [(.1, .32), (.25, .60), (.45, .95), (.62, 1), (.78, .96), (.90, .78), (.97, .58), (1, .46)]


def squelette(x, y, a, b, haut, cotes=15, crane=.16):
    """Arête de poisson dessinée entre a (tête) et b (queue), dans le plan (t, y) : masque de 0 à 1."""
    a, b = np.array(a, float), np.array(b, float); l = np.linalg.norm(b - a); u = (b - a) / l; s = ((x - a[0]) * u[0] + (y - a[1]) * u[1]) / l; d = -(x - a[0]) * u[1] + (y - a[1]) * u[0]; high = haut * np.sin(np.pi * np.clip((s - crane * .6) / (1 - crane * .6), 0, 1)) ** .7; on = step(crane, crane + .02, s) * step(.93, .91, s)
    spine = bell(d, l * .010) * step(crane * .8, crane, s) * step(.97, .95, s); q = (s + np.abs(d) / l * .55) * cotes; rib = bell((q % 1) - .5, .13) * step(1.0, .92, np.abs(d) / np.maximum(high, 1e-4)) * on
    e = np.hypot((s - crane * .5) / (crane * .52), d / (l * crane * .42)); skull = step(1.0, .85, e) * (1 - step(.34, .24, np.hypot((s - crane * .40) / crane, d / (l * crane) - .02))) * (1 - step(.10, .05, np.abs(d / (l * crane) + .16)) * step(.28, .20, s / crane)); fork = bell(np.abs(d) - (s - .93) * l * .9, l * .010) * step(.93, .94, s) * step(1.06, 1.04, s)
    return np.clip(spine + rib + skull + fork, 0, 1)


def branche(f, at, aim, long, r, name, deep=2, side=False, wild=.35, fans=3):
    """Branche qui se divise ; renvoie les bouts."""
    aim = unit(np.asarray(aim, float)); at = np.asarray(at, float); w = f.rng.uniform(-1, 1, 3) * wild * .5; path = [at + aim * long * q + w * long * q * q * .6 for q in np.linspace(0, 1, 5)]; f.tube(path, np.array([1, .84, .70, .58, .42 if deep else .12]) * r, name, 6 if r > .003 else 4, side); ends = [path[-1]]
    if deep:
        for k in range(fans):
            q = .35 + .6 * (k + f.rng.uniform(.2, .8)) / fans; o = at + aim * long * q + w * long * q * q * .6; ends += branche(f, o, aim + f.rng.uniform(-1, 1, 3) * (.75 + wild), long * f.rng.uniform(.38, .62), r * .52, name, deep - 1, side, wild, 2)
    return ends


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# --- Le Gésier : le Glouton, le Ravaleur --------------------------------------------------------------------------------

def _glouton(fish, c):
    peau_nue(fish, c, "1E0C0A", "5A2A20", "8A5038", 301, "2A0E0C", .30, .7, (8, 10, 10)); v = step(.09, .02, np.abs(noise(c.P, (12, 16, 16), 303, 3))) * (1 - c.head * .5); c.col = mix(c.col, hexa("2C0608"), v * .55); q = np.hypot((c.t - .515) / .215, (c.y + .110) / .135) + .06 * c.n; sac = step(1.04, .90, q); deep = np.clip(1 - q, 0, 1) ** .5
    n = noise(c.P, 9, 305, 4); jus = ramp(np.clip(.25 + .55 * deep + .20 * n, 0, 1), "1C1A06", "4A440E", "7E7422", "B4A450"); os_ = np.zeros_like(c.t)     # ventre transparent : on voit ce qu'il a mangé
    for a, b, h in (((.640, -.105), (.400, -.075), .036), ((.430, -.175), (.600, -.185), .024), ((.585, -.045), (.480, -.030), .018)):
        os_ = np.maximum(os_, squelette(c.t, c.y, a, b, h, 13))
    jus = mix(jus, ramp(np.clip(.7 + .3 * n, 0, 1), "A09468", "FFF8D8"), os_ * .97); jus = mix(jus, hexa("5A1E14"), .7 * step(.07, .015, np.abs(noise(c.P, 15, 307, 2))) * (1 - os_)); bulles = step(.62, .74, noise(c.P, 42, 308)); jus = mix(jus, hexa("D8D080"), bulles * .4); c.col = mix(c.col, jus, sac * .97); c.col = mix(c.col, hexa("2A0C0A"), .65 * bell(q - 1.02, .05))
    c.glow = sac * (.16 + .26 * deep + .25 * os_); c.rough = c.rough * (1 - sac) + .10 * sac; c.sheen = c.sheen * (1 - sac); c.h = c.h * (1 - sac) + .0008 * sac * v


espece("glouton", seed=301, **corps(.40, .27, [(0, .120), (.08, .120), (.22, .190), (.40, .300), (.56, .370), (.70, .385), (.80, .345), (.90, .240), (.96, .140), (1, .05)], [(0, -.120), (.08, -.130), (.20, -.290), (.34, -.520), (.50, -.640), (.64, -.600), (.76, -.440), (.86, -.320), (.94, -.245), (1, -.17)], [(.1, .30), (.22, .60), (.38, .96), (.54, 1.06), (.68, 1.0), (.80, .92), (.90, .76), (.97, .56), (1, .44)]),
       **tete(.730, .098, -.110, (.862, .068, .0180), (.862, -.030, .004), .056, iris=("3A3408", "B0A020", "F0E468"), veil=.2, eye_glow=.5, lip=.0085, low=1.004, tip=.988, brow=.5, m=dict(sag=.010, throat=(.07, .022, .65))),
       fins=[dor(.560, .330, .125, [(0, .5), (.3, 1), (.7, .85), (1, .5)], 13, (12, 48), wear=1, tears=5), ana(.245, .130, .100, wear=.9), cau(.205, .80, .050, 34, 17, wear=1, tears=6)] + paires(at=(.690, -.020), size=.165, pelv=.665, ptall=.09, py=-.215)[:1], paint=_glouton, paint_fin=lambda f, c: nageoire(f, c, "240C0A", "5A2A1E", "8A4A34", "B08060", .8), extras=lambda f: _crocs(10, .880, .0200, 3, True, .0034)(f))


def _ravaleur(fish, c):
    peau_nue(fish, c, "07070A", "15141A", "2A2226", 311, "050507", .16, .5); q = np.hypot((c.t - .490) / .235, (c.y + .105) / .150) + .05 * c.n; sac = step(1.05, .88, q); n = noise(c.P, 8, 313, 4); peau = ramp(np.clip(.30 + .5 * (1 - q) + .25 * n, 0, 1), "2A0A0C", "6A2220", "A84C38", "D08A60"); w = (c.t - .49) * 2.2
    u = np.clip((c.t - .485) / .185, -1, 1); gros = .064 * np.sqrt(np.clip(1 - u * u, 0, 1)) * (1 + .25 * u) + .004; proie = step(1.06, .92, np.abs(c.y + .112 - .012 * np.sin(u * 2)) / gros) * step(1.0, .97, np.abs(u)); proie = np.maximum(proie, step(.12, .06, np.abs(np.abs(c.y + .115) - (.30 - c.t) * .9 - .008)) * step(.262, .275, c.t) * step(.31, .30, c.t)); peau = mix(peau, hexa("2A0C0C"), proie * .72)         # le poisson avalé, plus gros que lui
    ec = np.sin(c.t * 230) * np.sin(c.y * 260); peau = mix(peau, hexa("8A4A34"), proie * .28 * step(.2, .7, ec)); r = np.hypot(c.t - .635, c.y + .100); peau = mix(peau, hexa("E8D8A8"), .85 * step(.021, .017, r)); peau = mix(peau, hexa("0A0404"), step(.011, .008, r)); v = step(.08, .015, np.abs(noise(c.P + .02 * n[..., None], (10, 13, 13), 315, 3))); peau = mix(peau, hexa("3E0A0C"), v * .7)
    c.col = mix(c.col, peau, sac * .96); c.glow = .16 * sac * (1 - .6 * proie) + .7 * sac * step(.021, .017, r) * step(.008, .011, r) * .6; c.rough = c.rough * (1 - sac) + .12 * sac; c.sheen = np.maximum(c.sheen, .35 * (1 - sac) * step(.2, .5, noise(c.P, 24, 317, 2))); c.h = c.h + sac * .0010 * v
    for k in range(9):                                                                # points de lumière le long du flanc
        r = np.hypot(c.t - .10 - .068 * k, c.y - .030 - .010 * np.sin(k)); c.col = mix(c.col, hexa("E89A70"), step(.0050, .0034, r)); c.glow = np.maximum(c.glow, .8 * step(.0050, .0034, r) + .10 * bell(r, .011))


espece("ravaleur", seed=311, fine=.85, **corps(.36, .18, [(0, .085), (.10, .110), (.30, .175), (.52, .220), (.70, .225), (.80, .205), (.90, .150), (.96, .095), (1, .04)], [(0, -.085), (.10, -.120), (.20, -.280), (.32, -.560), (.48, -.680), (.62, -.600), (.72, -.360), (.80, -.230), (.90, -.190), (.96, -.160), (1, -.13)], [(.1, .24), (.22, .60), (.36, .98), (.50, 1.05), (.63, .96), (.74, .70), (.84, .62), (.92, .54), (1, .40)]),
       **tete(.745, .052, -.062, (.905, .034, .0150), (.822, -.036, .008), .050, iris=("1A2A30", "5E8A94", "C8ECF0"), veil=.3, eye_glow=.8, lip=.0050, low=1.012, tip=.996, m=dict(sag=.008, throat=(.08, .018, .7))),
       fins=[dor(.640, .455, .105, rays=12, wear=1, tears=4), dor(.420, .080, .070, [(0, .8), (.2, 1), (.6, .8), (1, .5)], 26, (24, 52), wear=1, tears=8, cols=34), ana(.215, .060, .070, rays=14, wear=1), cau(.195, .42, .028, 40, wear=1, tears=5)] + paires(at=(.715, -.020), size=.175, pelv=.63, ptall=.08, py=-.20)[:1], paint=_ravaleur, paint_fin=lambda f, c: nageoire(f, c, "08080A", "1E1C24", "34303A", "5A5460", .4), extras=lambda f: _crocs(15, .835, .0190, 3, True, .0024)(f))


# --- La Nacre : la Mère-Perle ----------------------------------------------------------------------------------------------

MERE = dict(x=.700, y=.225, r=.400, a0=np.radians(183), a1=np.radians(300), ribs=13)


def _manteau(t, y):
    q = MERE; dx, dy = t - q["x"], y - q["y"]; rho = np.hypot(dx, dy * 1.05); a = np.arctan2(dy, dx) % (2 * np.pi); f = (a - q["a0"]) / (q["a1"] - q["a0"]); rib = np.abs(np.sin(np.pi * f * q["ribs"])); edge = q["r"] * (.62 + .38 * np.sin(np.pi * np.clip(f, 0, 1)) ** .8) * (1 + .03 * rib); return rho / edge, rib, step(-.02, .01, f) * step(1.02, .99, f), f


def _sculpt_mere(fish, t, y, z, d):
    k, rib, inside, f = _manteau(t, y); flank = step(.02, .25, z / np.maximum(fish.wid(t), .004)); return d - ((.004 + .030 * k**1.6 + .0060 * rib * step(.05, .4, k)) * step(1.004, .985, k) * inside - .008 * bell(k - 1.03, .025) * inside) * flank


def _mere_perle(fish, c):
    col, bands, fine, n = nacre(c, 23, ("5A4E5E", "A898A4", "E0CECC", "F4E8E0")); k, rib, inside, f = _manteau(c.t, c.y); sh = inside * step(1.01, .99, k); grow = np.sin(k * 74 + 2 * n); shell = ramp(np.clip(.34 + .36 * k + .15 * rib + .06 * grow, 0, 1), "4A3E4C", "9C8894", "DCC8C6", "F8EEE4"); shell = mix(shell, hexa("8E9CB4"), .40 * step(.4, .8, np.sin(k * 17 + .6))); alg = step(.15, .55, noise(c.P, (10, 12, 12), 25, 4) + .5 - k); shell = mix(shell, hexa("6E7A5A"), alg * .5)
    h, rad, tone, free = scales(c, 15, 24, .8); keep = (1 - sh) * step(.80, .72, c.t); col = col * (1 - .24 * (1 - step(0, .4, h)) * keep)[..., None]; col = mix(col, shell, sh); col = mix(col, hexa("2A1E30"), .85 * bell(k - 1.035, .035) * inside); mask = step(.76, .83, c.t) * (1 - sh); col = mix(col, ramp(np.clip(.5 + .3 * n, 0, 1), "3A3040", "8A7A88", "D0BEC0"), mask * .55); col = col * (1 - .7 * np.clip(bell(c.eye - 1.05, .22) + .5 * bell(c.eye - 1.25, .6), 0, 1))[..., None]
    c.h = .0014 * h * keep + .0003 * fine + sh * .0010 * grow; c.sheen = np.clip(.45 + .15 * n + .2 * sh - .25 * mask, 0, .9); c.rough = np.clip(.24 + .10 * fine, .1, 1); c.col = np.clip(col, 0, 1.1); c.fine = fine; c.glow = .05 * sh * k + .10 * bell(k - 1.0, .06) * inside; lips(fish, c, "9A7A88", .8)


def _tresor(f):
    q = MERE
    for k in range(11):                                                               # yeux bleus au bord du manteau, comme une vraie coquille Saint-Jacques
        v = (k + .5) / 11; a = q["a0"] + (q["a1"] - q["a0"]) * v; r = q["r"] * (.62 + .38 * np.sin(np.pi * v) ** .8) * 1.045; t, y = q["x"] + r * np.cos(a), q["y"] + r * np.sin(a) / 1.05; w = float(f.side(np.array(t), np.array(y)))
        if w > .012:
            f.ball_eye((t, y, w + .004), (0, -.15, 1), .0085, "petit", True)
    y = float(f.bot(np.array(.800))); f.lump((.800, y + .004, 0), .046, "perle", False, rows=12, cols=18)          # la grosse perle, bercée sous la gorge
    for a in np.linspace(-.9, .9, 5):
        f.tube([(.800 + .060 * np.sin(a), y + .010, .030), (.800 + .056 * np.sin(a), y + .002, .046 * np.cos(a * .6)), (.800 + .040 * np.sin(a), y - .030, .028), (.800 + .02 * np.sin(a), y - .041, .006)], np.array([.0050, .0042, .0032, .0012]), "chair", 6, True)


def _petit_oeil(fish, x, y):
    r = np.hypot(x * 2 - 1, y * 2 - 1); c = ramp(np.clip(r * 1.1, 0, 1), "06121E", "0E4A7A", "5EB8E8", "C8ECF8", "3A3040"); return c, .06, 0.0, .55 * step(.9, .5, r)


espece("mere_perle", seed=321, **corps(.44, .30, [(0, .100), (.07, .105), (.20, .240), (.36, .420), (.52, .510), (.66, .510), (.77, .420), (.87, .290), (.95, .160), (1, .06)], [(0, -.100), (.07, -.105), (.20, -.225), (.36, -.370), (.52, -.440), (.68, -.440), (.80, -.380), (.90, -.290), (.96, -.225), (1, -.16)], ROND), **tete(.10, .001, -.001, (.900, .040, .0270), (.952, -.044, -.022), .018, iris=("0E1420", "2A3A5C", "7A9CC8"), pupil=(.52, .56), ring=.4, veil=.30, veil_col=hexa("D8E0F0"), eye_glow=.5, lip=.0085, tip=.992, low=.982), room=.06, sculpt=_sculpt_mere,
       fins=[ana(.330, .130, .200, [(0, .7), (.3, 1), (.7, .85), (1, .5)], 13, (10, 54), scallop=.08, wear=.2, ray=.16, ruffle=.018), cau(.330, .80, .048, 44, 21, wear=.25, ruffle=.026, scallop=.08, ray=.14), dict(paires(at=(.735, -.115), size=.225, py=-.19)[0], wear=.2, scallop=.08, ray=.16, off=.010), dor(.250, .110, .150, [(0, .6), (.3, 1), (1, .55)], 10, (18, 54), wear=.2, scallop=.08, ray=.16)],
       matters={"perle": plain("A898A8", "E4D8DC", "FFFAF6", .08, .5, .22, 2.4), "petit": _petit_oeil, "chair": along("8A7484", "B8A0AA", "D8C6C8", rough=.3)}, paint=_mere_perle, paint_fin=_nag_perliere, extras=_tresor)
del __import__("especes").ESPECES["mere_perle"]["gill"]


# --- Les Sels : le Salin, la Géode ------------------------------------------------------------------------------------------

def _salin(fish, c):
    peau_nue(fish, c, "4A3E46", "8E767C", "C8ACA8", 331, "3A2E36", .50, .5); _, gap, who = cellules(c.P + .012 * noise(c.P, 14, 332, 2)[..., None], (17, 22, 22), 333); _, g2, w2 = cellules(c.P, (44, 52, 52), 335); crust = step(-.30, .12, noise(c.P, (6, 8, 8), 337, 4) + .30 - .55 * step(.80, 1.0, c.t) - .5 * step(.75, 1.0, c.s)); plate = crust * step(.035, .085, gap)
    sel = ramp(np.clip(.58 + .30 * (who - .5) + .16 * (w2 - .5) + .10 * c.fine, 0, 1), "7A6E88", "B0A6B4", "D8D0D6"); c.col = mix(c.col, hexa("5A2A34"), crust * step(.085, .02, gap) * .75); c.col = mix(c.col, sel * (1 - .30 * step(.10, .02, g2))[..., None], plate); c.h = c.h + plate * (.0040 + .0014 * who + .0010 * step(.02, .10, g2)); c.sheen = c.sheen * (1 - plate) + .12 * plate; c.rough = c.rough * (1 - plate) + plate * (.32 + .3 * w2); c.glow = .05 * plate


def _cristaux_sel(f):
    r = f.rng.uniform
    for k in range(20):                                                               # cristaux carrés le long du dos
        t = .14 + .60 * (k + r(-.3, .3)) / 20; a = r(0, .75) * (1 if k % 3 else .2); o, n = f.spot(t, a, 1 if k % 2 else -1); f.crystal(o - n * .006, n + r(-.45, .45, 3), r(.018, .044) * (1 - .5 * abs(t - .5)), r(.0055, .0110), "sel", 4, False, .08)
    for k in range(7):
        t = r(.25, .70); o, n = f.spot(t, r(.9, 1.7)); f.crystal(o - n * .004, n + r(-.5, .5, 3), r(.010, .020), r(.0045, .0080), "sel", 4, True, .08)


espece("salin", seed=331, fine=.9, **corps(.26, .18, [(0, .150), (.08, .150), (.22, .280), (.40, .420), (.58, .490), (.72, .480), (.82, .400), (.91, .270), (.97, .160), (1, .08)], [(0, -.150), (.08, -.150), (.22, -.270), (.40, -.400), (.58, -.460), (.72, -.460), (.82, -.420), (.91, -.340), (.97, -.260), (1, -.18)], ROND), **tete(.755, .066, -.090, (.880, .032, .0190), (.900, -.036, -.012), .022, iris=("6A3A40", "B08088", "E8C8C8"), veil=.75, veil_col=hexa("F0ECF2"), eye_glow=.3, lip=.0060, low=.996),
       fins=[dor(.660, .420, .120, [(0, .6), (.2, 1), (.6, .8), (1, .4)], 11, (4, 44), 8, spiny=1.1, scallop=.40, wear=.9), dor(.400, .190, .085, rays=14, wear=1), ana(.320, .180, .095, wear=1), cau(.210, .58, .042, 35, 17, wear=1, tears=7)] + paires(at=(.725, -.060), size=.150, pelv=.55, ptall=.110, py=-.112, wear=1),
       matters={"sel": plain("B8ACC4", "E8E2EC", "FFFFFF", .12, .10, .10, 3)}, paint=_salin, paint_fin=lambda f, c: nageoire(f, c, "5A4850", "A08E98", "C8BAC4", "F4F0F4", .4), extras=_cristaux_sel)


def _fente(t, y):
    u = (t - .485) / .190; v = (y - .004 - .020 * np.sin(u * 2.2)) / (.052 * np.sqrt(np.clip(1 - u * u, 1e-4, 1)) + .012 * np.sin(u * 13) * .35); return np.where(np.abs(u) < 1, np.abs(v), 9.0)


def _creux_geode(fish, t, y, z):
    v = _fente(t, y); return np.where(v < 8, np.maximum((v - 1) * .045, (fish.wid(t) - .052 * np.sqrt(np.clip(1 - np.minimum(v, 1) ** 2, 0, 1)) - .004) - z), .05).astype(F)


def _sculpt_geode(fish, t, y, z, d):
    p = np.stack([t, y, z], -1); return d - .0050 * noise(p, 13, 341, 3) * step(.02, .10, t) - .0060 * bell(np.minimum(_fente(t, y), 3) - 1.18, .16) * step(.2, .5, z / np.maximum(fish.wid(t), .01))


def _geode(fish, c):
    n = noise(c.P, (5, 7, 7), 343, 4); fine = noise(c.P, 60, 344, 3); _, gap, who = cellules(c.P + .015 * n[..., None], (13, 17, 17), 345); crack = step(.07, .015, gap); s = c.s; col = ramp(np.clip(.44 + .26 * n + .22 * (who - .5) + .10 * fine, 0, 1), "1A181C", "4A464A", "7A7470", "A8A298"); col = col * (1 - .62 * crack)[..., None]; rouille = step(.1, .6, noise(c.P, (8, 11, 11), 347, 3)); col = mix(col, hexa("6A4A34"), rouille * .35); moss_ = step(.16, .5, noise(c.P, (9, 12, 12), 349, 4) + .3 - s)
    col = mix(col, ramp(np.clip(.4 + .5 * fine, 0, 1), "2A3224", "6A7454", "9AA07A"), moss_ * .5); v = np.minimum(_fente(c.t, c.y), 9); rim = bell(v - 1.12, .16); band = np.sin((v - 1) * 26); col = mix(col, ramp(np.clip(.5 + .4 * band + .2 * fine, 0, 1), "5A4A6A", "C8BCD0", "F0E8F0"), rim * .85); lueur = bell(np.maximum(v - 1, 0), .5); col = mix(col, col * hexa("B89AF0") * 1.7, lueur * .5)
    c.col = np.clip(col * (1 - .7 * np.clip(bell(c.eye - 1.05, .24), 0, 1))[..., None], 0, 1.1); vein = crack * step(.25, .6, noise(c.P, 6, 351, 2)); c.col = mix(c.col, hexa("9A78E8"), vein * .55); c.glow = .10 * lueur + .45 * vein; c.h = .0010 * fine - .0030 * crack + .0016 * who; c.sheen = .05 + .35 * rim; c.rough = np.clip(.72 - .45 * rim + .1 * fine, .1, 1); c.fine = fine; lips(fish, c, "6A6068", .5)


def _amethystes(f):
    r = f.rng.uniform
    for k in range(44):
        u = r(-.93, .93); v = r(-.95, .95); t = .485 + .190 * u; w = .052 * np.sqrt(1 - u * u); y = .004 + .020 * np.sin(u * 2.2) + v * w * .92; z = float(f.wid(np.array(t))) - .046 * np.sqrt(max(1 - v * v, 0)) - .012; f.crystal((t, y, z), (u * .5 + r(-.75, .75), -v * .9 + r(-.6, .6), 1.0), r(.036, .064) * (1 - .35 * abs(u)), r(.0085, .0150), "amethyste", 6, True, .38)
    for k in range(9):
        t = .20 + .062 * k; o, n = f.spot(t, r(0, .5), 1 if k % 2 else -1); f.crystal(o - n * .008, n + np.array([-.6, 0, 0]) + r(-.25, .25, 3), r(.030, .056), r(.0060, .0100), "amethyste", 6, False, .38)


espece("geode", seed=341, **corps(.38, .27, [(0, .165), (.08, .175), (.20, .285), (.36, .420), (.52, .495), (.68, .490), (.80, .410), (.90, .280), (.96, .170), (1, .07)], [(0, -.165), (.08, -.170), (.20, -.270), (.36, -.410), (.52, -.480), (.68, -.480), (.80, -.430), (.90, -.330), (.96, -.250), (1, -.17)], ROND), **tete(.755, .092, -.125, (.878, .042, .0210), (.900, -.050, -.022), .034, iris=("2A1650", "8A5CD8", "E0C8FF"), pupil=(.18, .60), eye_glow=1.0, brow=.6, lip=.0095, low=.998), hollow=_creux_geode, cavity_wide=.40, room=.05, sculpt=_sculpt_geode,
       fins=[dor(.640, .400, .130, [(0, .6), (.25, 1), (.7, .85), (1, .5)], 11, (8, 46), spiny=1.1, scallop=.22, wear=.6, ray=.16), dor(.340, .170, .120, rays=9, wear=.6, ray=.16), ana(.340, .170, .120, rays=9, wear=.6, ray=.16), cau(.220, 1.0, .064, 40, 17, wear=.6, ray=.15)] + paires(at=(.715, -.085), size=.180, pelv=.50, ptall=.140, py=-.178, wear=.6, ray=.15, knob=(.034, .024, .020)),
       matters={"amethyste": along("2A1450", "6A3CC0", "B48CF4", "F0E0FF", rough=.08, sheen=.2, glow=.42)}, paint=_geode, paint_fin=lambda f, c: (nageoire(f, c, "242226", "4E4A50", "6E6672", "A090C0", 0), setattr(c, "glow", .22 * (1 - c.edge) * step(.5, .9, c.v))), paint_mouth=lambda f, x, y: (ramp(np.clip(.25 + .5 * x + .3 * noise(P3(x * 8, y * 8), 1, 353, 3), 0, 1), "120A20", "3A2070", "7A54C8"), .25, .1, .22), extras=_amethystes)


# --- Le Nid : la Couveuse, l'Éclos ---------------------------------------------------------------------------------------------

OEUFS = [(.30 + .042 * i, .12 + .27 * j + .10 * (i % 2)) for i in range(11) for j in range(4) if (i + j) % 7 != 3 and j < 4 - abs(i - 5) * .30]


def _sculpt_couveuse(fish, t, y, z, d):
    q = np.hypot((t - .510) / .275, (y - fish.top(t) + .015) / .125); return d - .0080 * bell(q - 1.0, .11) * step(.02, .06, t) + .0060 * step(1.0, .75, q)      # poche de peau autour des œufs


def _couveuse(fish, c):
    peau_nue(fish, c, "20140C", "5A3C24", "A8845A", 361, "1A100A", .34, .75); q = np.hypot((c.t - .510) / .275, (c.y - fish.top(np.minimum(c.t, .999)) + .015) / .125); poche = step(1.0, .85, q); c.col = mix(c.col, ramp(np.clip(.5 + .4 * c.n, 0, 1), "2A0E08", "6A2A16", "A8542C"), poche * .9); c.col = mix(c.col, hexa("8A5A3C"), .6 * bell(q - 1.02, .08)); v = step(.08, .02, np.abs(noise(c.P, 14, 363, 3))); c.col = mix(c.col, hexa("4A1410"), v * .5 * bell(q - 1.0, .45)); c.glow = .20 * poche + .05 * bell(q - 1.0, .3); scar(c, (.66, -.010), (.73, -.060), .0065)


def _ponte(f):
    for i, (t, a) in enumerate(OEUFS):
        o, n = f.spot(t + f.rng.uniform(-.006, .006), a); r = f.rng.uniform(.0155, .0205); f.lump(o + n * r * .35, r, "oeuf", True, rows=7, cols=11)
    for k in range(6):                                                                # fils de soie tendus sur la ponte
        t = .34 + .07 * k; f.tube([(lambda s: s[0] + s[1] * .021)(f.spot(t + .02 * np.sin(q * 3 + k), abs(q), 1 if q >= 0 else -1)) for q in np.linspace(-1.15, 1.15, 11)], .0011, "soie", 4)
    moustache(f, .945, -.030, .050, .120, .0034, .7, .45); moustache(f, .925, -.075, .040, .075, .0026, .95, .3)


def _oeuf(fish, x, y):
    a, b = np.cos(x * 6.283) * np.sin(y * np.pi), np.cos(y * np.pi); p = np.stack([a, b, np.sin(x * 6.283) * np.sin(y * np.pi)], -1); n = noise(p, 1.6, 41, 3); c = ramp(np.clip(.55 + .4 * n, 0, 1), "A8401A", "E8883A", "FFD08A"); r = np.hypot(np.abs(x - .25) * 5.0 * np.sin(y * np.pi), (y - .5) * 3.0); germe = step(.62, .50, np.abs(r - .45) * 1.6 + step(0, .2, x - .25) * step(.5, .3, y) * .6); c = mix(c, hexa("3A100A"), germe * .85 * step(1, .8, r)); return c, .10, 0.0, .42


espece("couveuse", seed=361, fine=.95, **corps(.32, .25, [(0, .140), (.08, .145), (.22, .270), (.38, .410), (.54, .480), (.70, .460), (.81, .385), (.91, .270), (.97, .165), (1, .08)], [(0, -.140), (.08, -.145), (.22, -.270), (.40, -.400), (.56, -.460), (.70, -.465), (.82, -.420), (.92, -.320), (.97, -.240), (1, -.16)], ROND), **tete(.750, .072, -.110, (.882, .040, .0200), (.910, -.044, -.024), .020, iris=("2A1608", "A0642A", "F0C080"), pupil=(.50, .52), veil=.15, eye_glow=.3, lip=.0100, low=.990), sculpt=_sculpt_couveuse, room=.05,
       fins=[dor(.235, .110, .085, rays=9, wear=.6), ana(.400, .130, .100, [(0, .6), (.2, 1), (.7, .8), (1, .5)], 22, (24, 50), wear=.6), cau(.200, .92, .046, 33, 17, wear=.6)] + paires(at=(.720, -.070), size=.170, pelv=.52, ptall=.110, py=-.140, wear=.5), matters={"oeuf": _oeuf, "soie": plain("8A7A5C", "C8BC98", "F0E8D0", .4), "barbe": along("3A2616", "7A5434", "B08A5C", rough=.4)}, paint=_couveuse, paint_fin=lambda f, c: nageoire(f, c, "1E120A", "4E321E", "7A5434", "A8845C", .4), extras=_ponte)


def _eclos(fish, c):
    n = noise(c.P, (5, 8, 8), 371, 4); fine = noise(c.P, 60, 372, 2); col = ramp(np.clip(.55 + .30 * n - .4 * step(.25, 0, c.s), 0, 1), "5A2A2A", "A86A5E", "CC9C8A", "E4C4B0"); mid = (fish.top(np.minimum(c.t, .999)) * .62 + fish.bot(np.minimum(c.t, .999)) * .38); d = c.y - mid; body = 1 - step(.80, .86, c.t)
    spine = np.maximum(bell(d, .0075) * (.55 + .45 * np.cos(c.t * 520)), .8 * bell((((c.t + np.abs(d) * .7) * 60) % 1) - .5, .15) * step(.052, .02, np.abs(d))) * step(.02, .06, c.t) * body; col = mix(col, hexa("7A2E34"), spine * .60); muscle = np.abs((((c.t - np.abs(d) * .8) * 34) % 1) - .5); col = col * (1 - .16 * step(.12, .03, muscle) * body)[..., None]; v = step(.07, .015, np.abs(noise(c.P + .02 * n[..., None], (9, 14, 14), 373, 3))); col = mix(col, hexa("A02028"), v * .60)
    q = np.hypot((c.t - .640) / .165, (c.y + .115) / .100); sac = step(1.03, .90, q); jaune = ramp(np.clip(.35 + .5 * (1 - q) + .2 * n, 0, 1), "A83A10", "E8802A", "FFC460", "FFE8A8"); jaune = mix(jaune, hexa("B01C14"), v * .8 + .3 * step(.05, .01, np.abs(noise(c.P, 24, 374, 2)))); col = mix(col, jaune, sac); coeur = bell(np.hypot(c.t - .790, c.y + .062), .020); col = mix(col, hexa("E02418"), coeur * .85); crane = step(.02, .5, noise(c.P, 17, 375, 3)) * step(.80, .86, c.t); col = mix(col, hexa("C07870"), crane * .45); col = col * (1 - .5 * np.clip(bell(c.eye - 1.05, .2), 0, 1))[..., None]
    c.col = np.clip(col, 0, 1.1); c.glow = .12 + sac * (.30 + .35 * np.clip(1 - q, 0, 1)) + .8 * coeur; c.h = .0003 * fine + .0010 * v * sac - .0006 * spine; c.rough = np.clip(.14 + .08 * fine, .08, 1); c.sheen = c.t * 0 + .10; c.fine = fine; lips(fish, c, "C87868", .7)


def _membrane(f):
    r = f.rng.uniform                                                                  # lambeaux de l'œuf qu'il traîne encore
    for t, a, l, w in ((.84, .22, .30, .024), (.78, .75, .24, .018), (.70, .12, .28, .020)):
        for side in (1, -1):
            o, n = f.spot(t, a, side); p = r(0, 6); f.leaf([o + n * (.010 + .055 * q - .030 * q * q) + np.array([-l * q, .030 * np.sin(q * 4 + p) - .02 * q, .018 * np.sin(q * 5 + p) * side]) for q in np.linspace(0, 1, 9)], [w * .4, w, w * 1.05, w * .8, w * .45, w * .08], "membrane", n, False, .25, across=5)
    f.tube(smooth_path([(.60, -.200, 0), (.55, -.235, .02), (.47, -.225, .035), (.40, -.255, .01), (.33, -.240, -.02), (.27, -.262, -.01)], 6), np.array([.0070, .0055, .0050, .0045, .0040, .0015]), "cordon", 7)


espece("eclos", seed=371, fine=.9, **corps(.30, .19, [(0, .090), (.10, .125), (.30, .215), (.50, .300), (.66, .370), (.78, .420), (.87, .400), (.94, .290), (.98, .180), (1, .10)], [(0, -.090), (.10, -.130), (.30, -.235), (.44, -.330), (.54, -.560), (.64, -.690), (.74, -.600), (.82, -.360), (.90, -.250), (.96, -.190), (1, -.12)], [(.1, .26), (.30, .46), (.46, .66), (.62, 1.02), (.74, 1.0), (.84, .92), (.92, .74), (1, .46)]), **tete(.10, .001, -.001, (.890, .028, .0400), (.955, -.030, -.014), .012, iris=("060A12", "141C2C", "3A4860"), pupil=(.70, .72), ring=.2, veil=.12, eye_glow=.35, lip=.0060, tip=.990, low=.980),
       fins=[dor(.640, .010, .085, [(0, .15), (.2, .7), (.6, 1), (.9, .9), (1, .7)], 44, (26, 60), wear=.3, tears=4, cols=44, scallop=.02, ray=.06, waves=3, ruffle=.012), ana(.460, .010, .075, [(0, .2), (.25, .8), (.7, 1), (1, .7)], 32, (28, 60), wear=.3, tears=3, cols=36, scallop=.02, ray=.06, waves=2.5), cau(.140, 1.0, .026, 42, 21, wear=.3, scallop=.02, ray=.06), dict(paires(at=(.775, -.020), size=.110)[0], wear=.2, scallop=.02, ray=.07)],
       matters={"membrane": along("8A5048", "B88474", "D8B4A0", rough=.12, glow=.10), "cordon": along("A02A24", "C85A44", "E89A7C", rough=.2, glow=.15)}, paint=_eclos, paint_fin=lambda f, c: (nageoire(f, c, "7A4640", "A87468", "C89C8C", "E4C8B8", .8), setattr(c, "glow", c.v * 0 + .12)), extras=_membrane)
del __import__("especes").ESPECES["eclos"]["gill"]


# --- Le Grenier du Guetteur : le Ravaudé, le Colporteur ---------------------------------------------------------------------------

PIECES = ("8A744C", "9C8A60", "6E5A3A", "7A3C2C", "4A5A60", "A08A58", "5A5634", "84684A")


def toile(c, x, y, grain=1.0):
    """Trame d'un tissu grossier : (relief, ombre)."""
    a, b = np.sin(x * 760 * grain), np.sin(y * 760 * grain); over = np.where(np.sin(x * 380 * grain) * np.sin(y * 380 * grain) > 0, np.abs(a), np.abs(b)); return over, .78 + .30 * over


def _ravaude(fish, c):
    n = noise(c.P, (6, 8, 8), 401, 4); fine = noise(c.P, 60, 402, 3); a, gap, who = cellules(c.P * F([1, 1, .2]) + .010 * noise(c.P, 9, 403, 2)[..., None], (6.5, 8.5, 1.5), 405); w, sh = toile(c, c.t + who * .3, c.arc + who); pal = np.stack([hexa(x) for x in PIECES]); col = pal[np.clip((who * 8).astype(int), 0, 7)] * (sh * (1 + .22 * n + .10 * fine))[..., None]; col = col * (1.06 - .40 * step(.30, 0, c.s) + .10 * step(.6, 1, c.s))[..., None]
    raye = step(.2, .5, np.sin(c.t * 190 + who * 9)) * (chance((who * 999).astype(int), 0, 7) > .62); col = mix(col, hexa("3A2A20"), raye * .35); seam = step(.055, .015, gap); ang = np.sin((c.t * 1.1 + c.arc * 1.7) * 520); pts = step(.15, .06, gap) * step(.55, .85, ang); col = mix(col, hexa("1E140C"), seam * .85); col = mix(col, hexa("D8C8A0"), pts * .9)
    stain = step(.15, .55, noise(c.P, (7, 9, 9), 407, 4)); col = mix(col, col * hexa("5A4A34") * 1.6, stain * .7); col = col * (1 - .60 * np.clip(bell(c.eye - 1.1, .30), 0, 1))[..., None]; ouie = bell(c.gill + .004, .006); col = mix(col, hexa("1A100A"), ouie * .8); paille = step(.35, .6, noise(P3(c.t * 60, c.y * 14, c.z * 14), 1, 409, 2)) * bell(c.gill + .012, .012); col = mix(col, hexa("C8A450"), paille * .9)
    bouche = bell(polyline(c.t, c.y, smooth_path([(.985, -.020), (.950, -.030), (.915, -.058), (.890, -.052)], 5))[0], .0032); trait = bell(polyline(c.t, c.y, smooth_path([(.985, -.020), (.950, -.030), (.915, -.058), (.890, -.052)], 5))[0], .011) * step(.4, .8, np.sin(c.t * 420)); col = mix(col, hexa("120A06"), np.maximum(bouche, trait) * .92)       # gueule recousue
    c.col = np.clip(col, 0, 1.1); c.h = .0009 * w - .0026 * seam + .0016 * pts + .0010 * n + .0014 * trait - .0016 * bouche + .0003 * fine; c.sheen = c.t * 0; c.rough = np.clip(.86 - .2 * pts + .05 * fine, 0, 1); c.fine = fine


def _nag_toile(fish, c):
    w, sh = toile(c, c.s * .20, c.v * .16); f = c.fin; pal = np.stack([hexa(x) for x in PIECES]); col = pal[(fish.seed + f["_i"] * 3) % 8] * (sh * (1 + .25 * c.web))[..., None]; col = mix(col, hexa("2A1C12"), .55 * c.ray * (1 - c.v * .5)); col = mix(col, hexa("C8B48A"), .55 * (1 - c.edge)); pts = step(.6, .9, np.sin(c.v * 60)) * bell(c.ray - .8, .22); c.col = mix(col, hexa("D8C8A0"), pts * .6)
    frange = np.sin(c.x * 40 + 3 * c.web) * .5 + .5; c.cover = c.cover * np.where(c.v > .84, frange > (c.v - .84) * 5.2, 1); c.h = c.h * .8 + .0006 * w; c.sheen = c.sheen * 0; c.rough = c.rough * 0 + .85


def _paille(f):
    r = f.rng.uniform
    for t, a in ((.30, .35), (.52, .15), (.66, 1.2), (.44, 1.75), (.745, .7), (.19, 1.0), (.60, .8)):              # la paille sort par les coutures
        for side in (1, -1):
            o, n = f.spot(t, a, side)
            for _ in range(6):
                d = unit(n + r(-.7, .7, 3) + np.array([-.6, 0, 0])); l = r(.025, .060); f.tube([o - n * .004 + d * l * q + np.array([0, -.012, 0]) * q * q for q in np.linspace(0, 1, 4)], np.array([1, .9, .7, .3]) * .0014, "paille", 4)
    for t in (.36, .50, .62):
        o, n = f.spot(t, 1.45); f.tube([o + n * .002, o + n * .012 + (.004, -.020, 0), o + n * .010 + (-.004, -.045, 0)], .0013, "corde", 4, True)


def _bouton(fish, x, y):
    X, Y = x * 2 - 1, y * 2 - 1; r = np.hypot(X, Y); n = noise(P3(x * 5, y * 5), 1, 411, 3); c = ramp(np.clip(.45 + .3 * n + .35 * bell(r - .80, .10) - .35 * bell(r - .62, .08), 0, 1), "080708", "2A2426", "6A5E5A"); trous = step(.17, .12, np.hypot(np.abs(X) - .24, np.abs(Y) - .24)); c = mix(c, hexa("000000"), trous); fil = step(.075, .045, np.abs(np.abs(X) - np.abs(Y))) * step(.46, .40, r); return mix(c, hexa("B8302A"), fil * .95), .22 + .4 * fil, 0.0, .10 * fil


espece("ravaude", seed=401, **corps(.36, .19, [(0, .155), (.08, .155), (.22, .275), (.40, .435), (.57, .500), (.70, .465), (.80, .385), (.90, .265), (.96, .170), (1, .09)], [(0, -.155), (.08, -.155), (.22, -.265), (.40, -.425), (.56, -.490), (.70, -.475), (.80, -.415), (.90, -.310), (.96, -.225), (1, -.14)], ROND), gill=dict(at=.745, high=.092, low=-.135, lift=.0050, lean=.05, bulge=.035, ridge=0, cheek=[(.84, .05), (.82, 0), (.84, -.06)]), eye=(.878, .034, .0290), eye_in=.80, orbit=.05, paint_eye=_bouton,
       sculpt=lambda f, t, y, z, d: d - .0040 * noise(np.stack([t, y, z], -1), 11, 413, 2) * step(.02, .08, t), fins=[dor(.665, .330, .155, [(0, .7), (.2, 1), (.6, .8), (1, .55)], 11, (6, 44), wear=1, tears=5, scallop=.02), ana(.310, .190, .125, rays=7, wear=1, tears=3, scallop=.02), cau(.245, .60, .052, 35, 13, wear=1, tears=6, scallop=.02)] + paires(at=(.710, -.080), size=.155, pelv=.52, ptall=.120, py=-.155, wear=1, scallop=.02),
       matters={"paille": along("8A6A24", "C8A44A", "E8D088", rough=.6), "corde": plain("3A2E1C", "7A6644", "B09A6C", .85, 0, 0, 12)}, paint=_ravaude, paint_fin=_nag_toile, extras=_paille)


def _colporteur(fish, c):
    robe(fish, c, "120D0A", "4A3626", "8A6C4C", rows=12, seed=421, scale=.0022, sheen=.12, line=.52, dark=.75, cheek=("1A120D", "46331F", "6E5338", "9A7C5A")); _, gap, who = cellules(c.P, (24, 30, 30), 423); bern = step(.10, .5, noise(c.P, (7, 9, 9), 425, 3)) * step(.55, .75, who); c.col = mix(c.col, ramp(np.clip(.5 + .4 * c.fine, 0, 1), "6A5E4C", "A8987C", "D0C2A4"), bern * step(.05, .20, gap) * .8); c.h = c.h + bern * .0022 * step(.02, .2, gap); moss(c, .36, 427, .55)
    a, b = (c.t * 20 + c.arc * 26) % 1 - .5, (c.t * 20 - c.arc * 26) % 1 - .5; on = step(.16, .20, c.t) * step(.70, .66, c.t) * step(.60, .54, c.s); net = np.maximum(bell(a, .060), bell(b, .060)) * on; net = np.maximum(net, bell(c.s - .57, .012) * step(.15, .17, c.t) * step(.71, .69, c.t)); net = np.maximum(net, (bell(c.t - .175, .0045) + bell(c.t - .690, .0045)) * step(.58, .56, c.s)); rope = .7 + .3 * np.sin((c.t + c.arc) * 900)
    c.col = c.col * (1 - .45 * bell(np.minimum(np.abs(a), np.abs(b)), .13) * on)[..., None]; c.col = mix(c.col, ramp(np.clip(.5 + .3 * c.fine, 0, 1), "5A4626", "9A7E4C", "C8AC74") * rope[..., None], net * .95); c.h = c.h * (1 - net) + .0040 * net * rope; c.sheen = c.sheen * (1 - net); c.rough = np.maximum(c.rough, net * .85); halo = bell(np.hypot(c.t - .520, (c.s) * .4), .15); c.glow = np.maximum(c.glow, .10 * halo * step(.4, .1, c.s))


def _butin(f):
    """Ce que le Guetteur a volé, et que ce poisson porte : pris dans le filet, sur le dos."""
    r = f.rng.uniform; O = lambda t, a, s=1: f.spot(t, a, s)
    o, n = O(.520, .10); f.lump(o + n * .030, .026, "verre", False, (1, 1.15, 1), 8, 12)                         # la lanterne
    for a in np.linspace(0, 2 * np.pi, 7)[:-1]:
        s = np.array([np.cos(a), 0, np.sin(a)]) * .029; f.tube([o + n * -.004 + s, o + n * .066 + s], .0024, "fer", 5)
    f.disc(o + n * -.002, n, .035, .005, "fer", 14); f.disc(o + n * .066, n, .033, .004, "fer", 14); f.lump(o + n * .072, .022, "fer", False, (1, .6, 1), 6, 12); f.tube([o + n * .080 + np.array([.020 * np.cos(a), .020 * np.sin(a), 0]) for a in np.linspace(0, 2 * np.pi, 13)], .0022, "fer", 5)
    o, n = O(.640, .30, 1); f.lump(o + n * .020, .032, "os", False, (1.15, .95, .85), 9, 13); f.lump(o + n * .012 + (.030, -.012, 0), .018, "os", False, (1, .7, .9), 7, 10)                                                 # un crâne
    for z in (.010, -.012):
        f.lump(o + n * .024 + (.024, .002, z), .0085, "noir", False, rows=6, cols=9)
    o, n = O(.400, .28, -1); d = unit(np.array([.75, .55, -.25])); f.tube([o - d * .02 + d * .105 * q for q in np.linspace(0, 1, 8)], np.array([.020, .021, .021, .020, .012, .0075, .0070, .0085]), "bouteille", 10)            # une bouteille
    o, n = O(.300, .15, 1); f.lump(o + n * .024, .034, "terre", False, (1, .95, 1), 9, 14, .04); f.tube([o + n * .048, o + n * .066], np.array([.018, .023]), "terre", 12)                                                          # un pot
    o, n = O(.450, .62, 1); u = unit(np.array([.9, -.25, 0])); f.tube([o + n * .008 - u * .045, o + n * .008 + u * .045], .0042, "laiton", 7); f.tube([o + n * .008 + u * .045 + np.array([np.cos(a), np.sin(a), 0]) * .014 + u * .014 for a in np.linspace(0, 2 * np.pi, 13)], .0036, "laiton", 6)      # une grosse clé
    for q in (.030, .042):
        f.tube([o + n * .008 - u * q, o + n * .008 - u * q + (-.004, -.018, 0)], .0036, "laiton", 5)
    o, n = O(.575, .60, -1); f.disc(o + n * .008, n, .032, .006, "horloge", 18)                                      # une horloge
    o, n = O(.345, .62, -1); f.crystal(o - n * .01, n + (.2, .5, 0), .062, .020, "livre", 4, False, .02)
    for t, a, h in ((.590, .05, .040), (.460, -.10, .048), (.240, .0, .036)):                                                                                                                          # trois bouts de cierge
        o, n = O(t, abs(a), 1 if a >= 0 else -1); f.tube([o - n * .004, o + n * h * .5, o + n * h], np.array([.0110, .0085, .0080]), "cire", 9); f.lump(o + n * h, .0080, "flamme", False, (1, .5, 1), 5, 8); f.lump(o + n * (h + .010), .0055, "flamme", False, (.8, 1.9, .8), 6, 8)
    for k in range(5):
        t = .22 + .10 * k; o, n = O(t, 1.55); f.tube([o + n * .003, o + n * .012 + (-.012, -.03, 0), o + n * .012 + (-.03, -.07 - .02 * (k % 2), 0)], .0018, "corde", 4, True)


def _horloge(fish, x, y):
    X, Y = x * 2 - 1, 1 - y * 2; r = np.hypot(X, Y); a = np.arctan2(X, Y); c = ramp(np.clip(.6 + .4 * noise(P3(x * 5, y * 5), 1, 431, 3), 0, 1), "8A7A58", "C8B88C", "E8DCB4"); k = np.abs(((a / (2 * np.pi) * 12) % 1 + .5) % 1 - .5); ink = step(.09, .05, k) * step(.62, .64, r) * step(.84, .82, r); ink = np.maximum(ink, step(.05, .02, np.abs(X + .02)) * (Y > 0) * (Y < .5)); ink = np.maximum(ink, step(.06, .03, np.abs(Y - X * .5)) * (X < 0) * (X > -.4)); c = mix(c, hexa("1A120A"), ink * .9); return mix(c, hexa("6A4A1C"), step(.86, .90, r)), .4, .4 * step(.86, .9, r), 0.0


espece("colporteur", seed=421, **corps(.38, .25, [(0, .150), (.08, .155), (.20, .290), (.36, .430), (.52, .495), (.67, .485), (.79, .410), (.90, .285), (.96, .180), (1, .08)], [(0, -.150), (.08, -.150), (.20, -.260), (.36, -.400), (.52, -.475), (.67, -.485), (.80, -.440), (.90, -.360), (.96, -.290), (1, -.20)], ROND), **tete(.752, .090, -.130, (.872, .048, .0185), (.898, -.058, -.030), .034, iris=("3A2408", "B07A24", "F4CC74"), pupil=(.40, .44), veil=.35, eye_glow=.5, brow=.7, lip=.0105, low=1.006), room=.05,
       fins=[ana(.330, .160, .130, wear=1, tears=4), cau(.230, .92, .058, 36, 17, wear=1, tears=7), dor(.205, .115, .085, rays=8, wear=1)] + paires(at=(.715, -.095), size=.195, pelv=.50, ptall=.140, py=-.178, wear=1, knob=(.032, .022, .018)),
       matters={"verre": plain("E88A28", "FFC060", "FFE8A8", .06, 0, .95, 2), "fer": plain("16120E", "332A22", "5E5040", .55, .35), "os": plain("7A6A4C", "BCAA82", "E0D4B0", .5), "noir": plain("050403", "0A0807", "14100C", .6), "bouteille": along("0E2A1E", "1E5238", "4A8A64", rough=.08, sheen=.1, glow=.06), "terre": plain("4A2414", "84452A", "B4704A", .75), "laiton": plain("4A3410", "9A742C", "D8B45C", .30, .75), "horloge": _horloge, "livre": plain("2A0E0C", "5A2018", "8A4030", .6), "cire": plain("7A6A44", "B4A478", "D6CAA4", .35), "flamme": plain("FF9A30", "FFC868", "FFF0C0", .3, 0, 1.0), "corde": plain("3A2E1C", "7A6644", "B09A6C", .85, 0, 0, 12)},
       paint=_colporteur, paint_fin=lambda f, c: nageoire(f, c, "120D09", "34261A", "54402C", "7E6648", .2), extras=_butin)


# --- La Forêt renversée : la Ramure, la Souche ----------------------------------------------------------------------------------------

def ecorce(c, seed, cols, fente=1.0):
    """Écorce fendue dans le sens du corps, avec lichens : pose couleur et relief."""
    n = noise(c.P, (4, 8, 8), seed, 4); fine = noise(c.P, 60, seed + 1, 3); _, gap, who = cellules(np.stack([c.t * .32 + .05 * n, c.arc, c.t * 0], -1), (26, 26, 1), seed + 2); crack = step(.16, .03, gap); plate = step(.05, .30, gap); fil = noise(P3(c.t * 9, c.arc * 90), 1, seed + 3, 3); col = ramp(np.clip(.46 + .24 * n + .22 * (who - .5) + .16 * fil, 0, 1), *cols); col = col * (1 - .72 * crack * fente)[..., None]
    lich = step(.22, .5, noise(c.P, (10, 13, 13), seed + 4, 4)); col = mix(col, ramp(np.clip(.5 + .5 * fine, 0, 1), "5E6A5A", "98A690", "C8D2BC"), lich * .55); c.col = np.clip(col * (1 - .45 * step(.7, 1, c.s) - .1)[..., None], 0, 1.1); c.h = fente * (.0030 * plate + .0008 * fil) + .0004 * fine; c.sheen = c.t * 0; c.rough = np.clip(.82 + .08 * fine, 0, 1); c.fine, c.n, c.crack = fine, n, crack


def _ramure(fish, c):
    ecorce(c, 441, ("16160F", "3A382A", "6A6450", "948E74")); etoiles = step(.84, .95, noise(c.P, 130, 445)) * step(.7, .4, c.s); c.col = mix(c.col, hexa("CFE0FF"), etoiles * .9); c.glow = .75 * etoiles; c.col = c.col * (1 - .6 * bell(c.gill + .005, .008))[..., None]; c.col = c.col * (1 - .65 * np.clip(bell(c.eye - 1.05, .25), 0, 1))[..., None]; moss(c, .28, 447, .5); lips(fish, c, "5A5240", .6)


def _nag_rameau(fish, c):
    """Nageoires en rameaux : la membrane a presque disparu entre les branches."""
    nageoire(fish, c, "1A180F", "4A4634", "6A6650", "8E8A70", 0); trou = noise(np.stack([c.s * 7, c.v * 4, c.s * 0 + 3], -1), 1, 449 + c.fin["_i"], 3); keep = np.maximum(c.ray > .34, (c.v < .30 + .16 * trou) | (trou > .42 + .55 * c.v)); c.cover = c.cover * keep; c.h = c.h * 2.0; c.sheen = c.sheen * 0; c.rough = c.rough * 0 + .8


def fleur(f, at, n, r, name="petale", coeur="coeur", petals=6):
    """Petite fleur à pétales creusés."""
    at, n = np.asarray(at, float), unit(np.asarray(n, float)); u = unit(np.cross(n, (0, 0, 1) if abs(n[2]) < .9 else (0, 1, 0))); v = np.cross(n, u); b = f.rng.uniform(0, 6)
    for k in range(petals):
        a = b + 2 * np.pi * k / petals; d = np.cos(a) * u + np.sin(a) * v; f.leaf([at + d * r * q + n * r * (.55 * q - .35 * q * q) for q in (0, .35, .72, 1)], [r * .10, r * .36, r * .34, r * .06], name, n, False, .35)
    f.lump(at + n * r * .14, r * .20, coeur, False, rows=5, cols=7)


def _bois(f):
    r = f.rng.uniform; bouts = []
    for t, a, l, k in ((.862, .42, .150, .0072), (.815, .34, .115, .0058)):                                             # bois de cerf, couchés vers l'arrière
        for side in (1, -1):
            o, n = f.spot(t, a, side); bouts += branche(f, o - n * .006, n * .75 + np.array([-1.0, .55, 0]), l, k, "branche", 2, False, .22, 3)
    for t, a in ((.60, .10), (.48, .0), (.36, .12), (.70, .16)):
        o, n = f.spot(t, a, 1 if t > .5 else -1); bouts += branche(f, o - n * .004, n + np.array([-.9, .1, 0]), .062, .0036, "branche", 1, False, .4, 3)
    for k, b in enumerate(bouts):
        if k % 3 == 0:
            fleur(f, b, r(-1, 1, 3) + np.array([0, .8, 0]), .0135)
        elif k % 3 == 1:
            f.lump(b, .0042, "bourgeon", False, (1, 1.4, 1), 5, 7)
    for t in (.80, .72, .55, .44):                                                                                           # lichens qui pendent sous le ventre
        o, n = f.spot(t, 2.7)
        for j in range(4):
            l = r(.05, .11); f.tube([o + (r(-.012, .012), 0, r(-.01, .01)) + np.array([-l * .35 * q, -l * q, .008 * np.sin(q * 5 + j)]) for q in np.linspace(0, 1, 6)], np.array([1, 1.1, .9, .7, .3]) * .0016, "lichen", 4)


espece("ramure", seed=441, fine=.9, **corps(.27, .165, [(0, .170), (.08, .170), (.22, .290), (.40, .430), (.57, .500), (.70, .480), (.80, .410), (.90, .300), (.96, .200), (1, .11)], [(0, -.170), (.08, -.170), (.22, -.285), (.40, -.435), (.57, -.490), (.70, -.470), (.80, -.420), (.90, -.330), (.96, -.250), (1, -.16)], ROND), **tete(.755, .066, -.096, (.884, .030, .0210), (.900, -.040, -.018), .020, iris=("141E30", "5A7AA8", "D8E8FF"), veil=.35, eye_glow=.8, lip=.0060), room=.05, sculpt=lambda f, t, y, z, d: d - .0032 * noise(np.stack([t * .35, y, z], -1), 26, 443, 2) * step(.02, .08, t),
       fins=[dor(.590, .420, .150, rays=8, wear=.8, scallop=.30, ray=.15, spiny=1.1), ana(.300, .185, .125, rays=6, wear=.8, scallop=.30, ray=.15), cau(.260, .62, .046, 36, 11, wear=.8, scallop=.25, ray=.15)] + paires(at=(.725, -.066), size=.165, pelv=.50, ptall=.120, py=-.120, wear=.7, ray=.15, scallop=.3),
       matters={"branche": along("3A3424", "5E563E", "8A8064", "B0A88C", rough=.8), "petale": along("B8C8E0", "E8F0FC", "FFFFFF", rough=.4, glow=.40), "coeur": plain("C8A040", "F0D070", "FFF0B0", .4, 0, .6), "bourgeon": plain("6A7A9A", "B8CCF0", "F0F8FF", .3, 0, .8), "lichen": along("6A7462", "98A48E", "C4CEB8", rough=.9)}, paint=_ramure, paint_fin=_nag_rameau, extras=_bois)


def _sculpt_souche(fish, t, y, z, d):
    a = np.arctan2(z, y); p = np.stack([t * .9, np.cos(a) * .5, np.sin(a) * .5], -1); d = d - (.0100 * np.sin(a * 11 + 2.5 * noise(p, 3, 451, 2)) * .5 + .0075 * noise(np.stack([t * .5, y, z], -1), 15, 453, 3)) * step(.04, .16, t) * step(.99, .93, t)
    for x, b, r in ((.58, 1.05, .032), (.33, 1.35, .022), (.45, .55, .018)):                                                       # nœuds du bois
        q = np.hypot(t - x, (a - b) * np.hypot(y, z)); d = d - .0060 * bell(q - r, r * .28) + .0060 * bell(q, r * .6)
    return d


def _souche(fish, c):
    ecorce(c, 455, ("120C08", "38291C", "654C34", "927656"), 1.4); a = np.arctan2(np.abs(c.z), c.y); rr = np.hypot(c.y, c.z)
    for x, b, r in ((.58, 1.05, .032), (.33, 1.35, .022), (.45, .55, .018)):
        q = np.hypot(c.t - x, (a - b) * rr) / r; m = step(1.15, .9, q); anneaux = .5 + .5 * np.sin(q * 20 + c.fine); c.col = mix(c.col, ramp(np.clip(.3 + .4 * q + .2 * anneaux, 0, 1), "0A0604", "4A3420", "9A7A54"), m * .9); c.h = c.h * (1 - m) + .0006 * anneaux * m
    coeur = bell(np.maximum(np.maximum(c.y - fish.gape(c.t)[0], fish.gape(c.t)[1] - c.y), fish.mouth["corner"][0] - c.t), .020); c.col = mix(c.col, ramp(np.clip(.5 + .5 * np.sin(c.t * 900), 0, 1), "8A6A44", "C8A878"), coeur * .8); lueur = step(.55, .75, noise(c.P, 34, 457, 2)) * c.crack; c.glow = .5 * lueur; c.col = mix(c.col, hexa("A8E8C8"), lueur * .7); c.col = c.col * (1 - .65 * np.clip(bell(c.eye - 1.05, .30), 0, 1))[..., None]; moss(c, .55, 459, .55)


def champignon(f, o, n, r, h):
    """Champignon lumineux : un pied, un chapeau."""
    f.tube([o - n * .004, o + n * h * .6 + (.002, 0, 0), o + n * h], np.array([1, .8, .7]) * r * .22, "pied", 6); s = np.linspace(0, 1, 6); a = np.linspace(0, 2 * np.pi, 13); u = unit(np.cross(n, (0, 0, 1) if abs(n[2]) < .9 else (0, 1, 0))); v = np.cross(n, u); ring = np.cos(a)[:, None] * u + np.sin(a)[:, None] * v
    prof = [(0, .42), (.45, .36), (.80, .18), (1.0, -.06), (.70, -.02), (.10, .06)]; q = np.array([o + n * h + ring * r * x + n * r * y for x, y in prof]).reshape(-1, 3); from sculpture import facing, lattice; tri = lattice(6, 13); nn = facing(q.astype(F), tri); out = np.array([n * (1 if k < 3 else -1 if k > 3 else .2) for k in range(6)]).repeat(13, 0) + ring[None].repeat(6, 0).reshape(-1, 3) * .4; nn = nn * np.sign((nn * out).sum(1, keepdims=True) + 1e-6); f.add(q, nn, f.swatch("chapeau", s.repeat(13), np.tile(a / 6.3, 6)), tri)


def _souche_garnie(f):
    r = f.rng.uniform
    for t, a, s in ((.62, .35, 1), (.60, .62, 1), (.655, .20, -1), (.42, .28, -1), (.40, .60, -1), (.445, .10, 1), (.30, .40, 1), (.52, .85, 1), (.27, .15, -1), (.50, .80, -1), (.70, .55, -1)):
        o, n = f.spot(t, a, s); champignon(f, o, unit(n + np.array([-.1, .5, 0])), r(.014, .028), r(.018, .036))
    for k in range(7):                                                                                                          # racines au menton
        for side in (1, -1):
            t = .955 - .022 * k; o, n = f.spot(t, 2.45 + .08 * (k % 3), side); branche(f, o - n * .004, (r(-.7, -.1), -1.0, .35 * side), r(.050, .105), .0042 * (1 - .06 * k), "racine", 1, False, .4, 2)
    for t, a in ((.735, .30), (.20, .0)):
        o, n = f.spot(t, a); branche(f, o - n * .006, n + np.array([-.6, .6, .1]), .085, .0062, "racine", 1, False, .3, 3)


espece("souche", seed=451, **corps(.36, .31, [(0, .200), (.07, .220), (.18, .320), (.34, .430), (.52, .480), (.70, .480), (.83, .440), (.92, .370), (.97, .310), (1, .25)], [(0, -.200), (.07, -.215), (.18, -.310), (.34, -.420), (.52, -.470), (.70, -.475), (.83, -.450), (.92, -.400), (.97, -.350), (1, -.29)], [(.07, .34), (.18, .58), (.34, .84), (.52, .98), (.70, 1), (.83, .94), (.92, .82), (.97, .72), (1, .62)]), **tete(.10, .001, -.001, (.858, .062, .0190), (.872, -.046, -.004), .058, iris=("2A1A06", "C8801C", "FFD870"), pupil=(.34, .40), eye_glow=1.0, brow=.8, lip=.0110, low=1.000, tip=.990), room=.06, sculpt=_sculpt_souche,
       fins=[dor(.520, .300, .130, rays=7, wear=.8, scallop=.30, ray=.17, spiny=1.1), dor(.250, .120, .115, rays=6, wear=.8, scallop=.30, ray=.17), ana(.280, .130, .120, rays=6, wear=.8, scallop=.30, ray=.17), cau(.230, .95, .072, 44, 11, wear=.8, scallop=.28, ray=.16)] + paires(at=(.700, -.090), size=.190, pelv=.48, ptall=.150, py=-.165, wear=.7, ray=.16, scallop=.3, knob=(.040, .028, .026)),
       matters={"racine": along("2E2014", "54402A", "80664A", rough=.85), "pied": along("8AA898", "C8E0D0", "E8F8EC", rough=.5, glow=.25), "chapeau": along("D8FFE8", "8AE0BC", "3E9A7C", "BCF4D8", rough=.35, glow=.62)}, paint=_souche, paint_fin=_nag_rameau, paint_mouth=lambda f, x, y: (ramp(np.clip(x * 1.1 + .2 * noise(P3(x * 6, y * 6), 1, 461, 3), 0, 1), "9AE8C4", "1E3A2C", "1A120C", "6A4C30"), .7, 0.0, .55 * step(.45, .05, x)), extras=_souche_garnie)
del __import__("especes").ESPECES["souche"]["gill"]


# --- L'Œil : la Paupière, le Regard ------------------------------------------------------------------------------------------------------

PAUPIERES = [(.620, .062, .046, .1), (.500, .100, .038, -.2), (.455, -.010, .048, .05), (.600, -.075, .040, -.1), (.335, .055, .034, .1), (.310, -.050, .032, .0), (.215, .008, .027, .1), (.690, -.010, .028, .0), (.480, -.130, .030, .2)]


def _amande(t, y, e):
    x0, y0, r, a = e; dx, dy = t - x0, y - y0; u = (dx * np.cos(a) + dy * np.sin(a)) / r; v = (-dx * np.sin(a) + dy * np.cos(a)) / r; return u, v, np.sqrt(np.clip(1 - u * u, 0, 1))


def _sculpt_paupiere(fish, t, y, z, d):
    flank = step(.10, .4, z / np.maximum(fish.wid(t), .004))
    for i, e in enumerate(PAUPIERES):
        u, v, k = _amande(t, y, e); m = np.abs(v) / np.maximum(.62 * k, 1e-3); on = (np.abs(u) < 1)
        if i == 2:
            d = d - .0060 * bell(np.maximum(m - 1, 0), .35) * step(1.02, .9, np.abs(u)) * flank + .0140 * step(1.0, .75, m) * on * flank          # celle-ci s'est ouverte
        else:
            d = d - .0125 * np.sqrt(np.clip(1 - np.minimum(m, 1) ** 2, 0, 1)) * on * flank + .0050 * bell(v + .24 * k, .055) * step(.98, .85, np.abs(u)) * flank
    return d


def _paupiere(fish, c):
    peau_nue(fish, c, "0C0406", "3A1216", "6A2C28", 471, "14060A", .46, .7, (6, 8, 8)); velours = noise(c.P, 100, 473, 2); c.col = c.col * (1 + .16 * velours)[..., None]; v = step(.06, .012, np.abs(noise(c.P + .02 * c.n[..., None], (9, 11, 11), 475, 3))); c.col = mix(c.col, hexa("8A1A14"), v * .45)
    for i, e in enumerate(PAUPIERES):
        u, w, k = _amande(c.t, c.y, e); on = np.abs(u) < 1; m = np.abs(w) / np.maximum(.62 * k, 1e-3); lid = step(1.08, .9, m) * on; c.col = mix(c.col, ramp(np.clip(.5 + .35 * w + .2 * c.fine, 0, 1), "2E0C10", "6A2A26", "A85A46"), lid * .75); c.col = mix(c.col, hexa("160406"), .7 * bell(m - 1.05, .12) * on)
        if i != 2:
            slit = bell(w + .24 * k, .040) * step(.98, .85, np.abs(u)); c.col = mix(c.col, hexa("0A0203"), slit * .95); larme = bell(u - .35, .06) * step(-.24, -.4, w) * step(-2.0, -1.2, w) * (i % 3 == 0); c.col = mix(c.col, hexa("B02018"), larme * .8); c.glow = np.maximum(c.glow, .55 * bell(w + .24 * k, .016) * step(.7, .3, np.abs(u))); c.h = c.h + .0006 * lid * np.sin(w * 26)
        else:
            c.col = mix(c.col, hexa("0A0303"), step(1.0, .8, m) * on)


def _cils(f):
    for i, e in enumerate(PAUPIERES):
        x0, y0, r, a = e
        for j in np.linspace(-.82, .82, 9):
            k = np.sqrt(1 - j * j); v = (.60 * k if i == 2 else -.26 * k); t, y = x0 + r * (j * np.cos(a) - v * np.sin(a)), y0 + r * (j * np.sin(a) + v * np.cos(a)); z = float(f.side(np.array(t), np.array(y))) + .010; s = 1 if i == 2 else -1; l = r * .55 * (1 - .3 * abs(j)); f.tube([(t + j * l * .5 * q, y + s * l * (.75 * q + (.1 if s < 0 else -.1) * q * q), z + l * (.55 * q - .45 * q * q)) for q in np.linspace(0, 1, 5)], np.array([1, .9, .7, .45, .1]) * .0017, "cil", 4, True)
    x0, y0, r, a = PAUPIERES[2]; f.ball_eye((x0, y0, float(f.side(np.array(x0), np.array(y0))) - r * .30), (.10, 0, 1), r * .62, "iris", True)


def _iris(fish, x, y):
    s = dict(fish.s, iris=("4A0804", "D8381A", "FFB04A"), pupil=(.13, .62), veil=0, eye_glow=1.4); o = fish.s; fish.s = s; r = eye(fish, x, y); fish.s = o; return r


espece("paupiere", seed=471, **corps(.44, .15, [(0, .110), (.07, .115), (.20, .270), (.36, .430), (.52, .500), (.66, .480), (.78, .390), (.88, .260), (.95, .140), (1, .05)], [(0, -.110), (.07, -.115), (.20, -.265), (.36, -.420), (.52, -.490), (.68, -.475), (.80, -.390), (.90, -.270), (.96, -.190), (1, -.11)], ROND), **tete(.775, .100, -.150, (.892, .024, .0270), (.945, -.052, -.034), .014, iris=("4A0804", "C83018", "FFA040"), pupil=(.14, .60), veil=.0, eye_glow=1.1, brow=.9, lip=.0075, tip=.990, low=.978), room=.05, sculpt=_sculpt_paupiere,
       fins=[dor(.660, .130, .115, [(0, .45), (.2, .85), (.55, 1), (.85, .85), (1, .6)], 34, (0, 58), wear=.6, tears=5, cols=36, scallop=.22, spiny=1.1, ray=.08), ana(.540, .130, .105, [(0, .45), (.25, .9), (.6, 1), (1, .6)], 26, (6, 58), wear=.6, tears=4, cols=30, scallop=.22, spiny=1.1, ray=.08), cau(.215, .90, .044, 42, 21, wear=.7, scallop=.18)] + paires(at=(.750, -.080), size=.150, pelv=.62, ptall=.130, py=-.205, wear=.5),
       matters={"cil": along("0A0405", "1A0A0C", "3A1A1A", rough=.4), "iris": _iris}, paint=_paupiere, paint_fin=lambda f, c: (nageoire(f, c, "0A0405", "2A0C10", "4A1618", "7A2A22", .8), setattr(c, "glow", .10 * step(.6, .95, c.v))), extras=_cils)


GRAND = (.690, .020, .118)


def _regard(fish, c):
    peau_nue(fish, c, "080305", "2A0A0E", "5A1E1C", 481, "0A0305", .28, .7, (6, 8, 8)); ex, ey, r = GRAND; q = np.hypot(c.t - ex, c.y - ey) / r; a = np.arctan2(c.y - ey, c.t - ex); rayons = noise(np.stack([np.cos(a) * 7, np.sin(a) * 7, q * .8], -1), 1, 483, 3); vein = step(.10, .02, np.abs(rayons)) * step(1.0, 1.15, q) * np.exp(-np.maximum(q - 1.1, 0) / 1.3); c.col = mix(c.col, hexa("C02A1A"), vein * .75); c.glow = .30 * vein
    lid = bell(q - 1.14, .13); c.col = mix(c.col, ramp(np.clip(.5 + .35 * np.sin(a * 24 + 3 * rayons) + .2 * c.fine, 0, 1), "3A0E10", "8A3428", "C86A4C"), lid * .85); c.h = c.h + .0014 * lid * np.sin(a * 24 + 3 * rayons); nerf = bell(c.y - (.012 + .010 * np.sin(c.t * 16)), .010 + .02 * c.t) * step(.52, .40, c.t); c.col = mix(c.col, hexa("8A1C16"), nerf * .8); c.h = c.h + .0020 * nerf; c.glow = c.glow + .14 * nerf; c.glow = c.glow + .06 * bell(q - 1.1, .4)


def _sculpt_regard(fish, t, y, z, d):
    ex, ey, r = GRAND; q = np.hypot(t - ex, y - ey) / r; flank = step(.05, .3, z / np.maximum(fish.wid(t), .01)); return d - (.0190 * bell(q - 1.13, .13) + .0060 * bell(q - 1.42, .10)) * flank


def _cils_regard(f):
    ex, ey, r = GRAND; z0 = f.eye_z()
    for k in range(26):
        a = 2 * np.pi * (k + .5) / 26; up = np.sin(a); l = .062 * (1 + .5 * abs(up)) * f.rng.uniform(.85, 1.15); o = np.array([ex + r * 1.20 * np.cos(a), ey + r * 1.20 * np.sin(a), 0]); o[2] = float(f.side(np.array(o[0]), np.array(o[1]))) + .012; d = np.array([np.cos(a), np.sin(a), 0]); f.tube([o + d * l * q + np.array([-.35 * l * q * q, 0, l * (.55 * q - .5 * q * q)]) for q in np.linspace(0, 1, 6)], np.array([1, .92, .78, .55, .1]) * .0032, "cil", 5, True)
    for k in range(5):                                                                                                                 # nerfs qui traînent derrière la queue
        a = (k - 2) * .4; f.tube([(-.03 - .30 * q, .02 * a + .07 * a * q + .012 * np.sin(q * 7 + k), .014 * np.sin(q * 6 + k * 2)) for q in np.linspace(0, 1, 10)], np.array([1.4, 1.2, 1, .8, .5, .15]) * .0026, "nerf", 5)
    for j in np.linspace(-.7, .7, 9):
        up, lo = f.gape(np.array(.975 - .030 * abs(j))); f.tooth((.975 - .030 * abs(j), float(lo) - .002, .030 * j), (.1, 1, 0), .007, .0016, False)


espece("regard", seed=481, **corps(.56, .27, [(0, .060), (.08, .066), (.20, .130), (.34, .250), (.48, .390), (.60, .480), (.70, .505), (.80, .450), (.89, .320), (.95, .190), (1, .07)], [(0, -.060), (.08, -.066), (.20, -.130), (.34, -.250), (.48, -.390), (.60, -.470), (.70, -.490), (.80, -.450), (.89, -.340), (.95, -.240), (1, -.13)], [(.08, .22), (.20, .38), (.34, .62), (.48, .86), (.60, .98), (.70, 1), (.80, .92), (.89, .72), (.95, .54), (1, .40)]), eye=GRAND, eye_px=400, eye_in=.52, eye_aim=6, orbit=.02, iris=("5A0A04", "E0401A", "FFC050"), pupil=(.15, .66), ring=1.2, veil=.0, eye_glow=1.3, room=.08, sculpt=_sculpt_regard,
       mouth=dict(corner=(.925, -.128), tip=(.985, -.088), low=(.992, -.120), lip=.0085, round=4.0, throat=(.05, .016, .6)), nostrils=[(.905, .070, .0050)],
       fins=[dor(.560, .150, .185, [(0, .55), (.15, 1), (.45, .80), (.8, .60), (1, .40)], 20, (6, 58), wear=.8, tears=6, scallop=.30, spiny=1.1, ray=.09, cols=30), ana(.520, .150, .165, [(0, .55), (.2, 1), (.5, .78), (1, .40)], 16, (10, 58), wear=.8, tears=5, scallop=.30, spiny=1.1, ray=.09), cau(.290, .38, .034, 44, 19, wear=.9, tears=6)] + paires(at=(.545, -.105), size=.185, pelv=.60, ptall=.0, py=-.24, wear=.6)[:1],
       matters={"cil": along("0A0304", "1E080A", "4A1414", rough=.35), "nerf": along("8A1C16", "C83A24", "F07A48", rough=.25, glow=.30)}, paint=_regard, paint_fin=lambda f, c: (nageoire(f, c, "080304", "240A0E", "461216", "8A2A1E", .9), setattr(c, "glow", .14 * step(.55, .95, c.v))), extras=_cils_regard)
