"""Fiches des poissons : formes (parts de la longueur du corps), robes et marques du folklore. Voir sculpture.py."""
import numpy as np

from sculpture import F, along, bell, chance, eye, hexa, mix, noise, plain, polyline, ramp, scales, smax, smooth_path, step, wound

ESPECES = {}


def espece(id, **s):
    ESPECES[id] = {"id": id, **s}


def P3(a, b, z=0):
    return np.stack([a, b, a * 0 + z], -1)


# --- Robes -------------------------------------------------------------------------------------------------------

def robe(fish, c, back, side, belly, rows=13, seed=1, scale=.0016, sheen=.55, line=.47, low=.60, high=.16, cheek=None, dark=.5, gold=None, bare=()):
    """Robe d'un poisson à écailles : dos sombre, flanc brillant, ventre clair, joue lisse et osseuse, ligne latérale."""
    n = noise(c.P, (5, 7, 7), seed, 4); fine = noise(c.P, 46, seed + 1, 3); s = np.clip(c.s + n * .07, 0, 1)
    base = ramp(step(high * .35, high + .24, s) * .5 + step(low, .97, s) * .5, back, side, belly); base = base * (1 + .10 * n + .07 * fine)[..., None]
    h, rad, tone, free = scales(c, rows, seed); body = 1 - c.head; gone = np.zeros_like(c.t)
    for x, y, r in bare:                                                              # plaques d'écailles perdues
        gone = np.maximum(gone, step(1.12, .80, np.hypot((c.t - x) * .75, c.y - y) / r + .45 * noise(c.P, .9 / r, seed + 3, 3)) * body)
    keep = body * (1 - gone) * step(.0, .035, c.t); under = (1 - step(.0, .35, h)); lit = np.clip(h - .35, 0, 1)
    col = base * (1 - (dark * .52 * under + .20 * free * step(.75, .1, s)) * keep)[..., None]; col = col * (1 + ((tone - .5) * .30 + lit * .26) * keep)[..., None]
    if gold is not None:
        col = mix(col, col * hexa(gold) * 1.35, .55 * step(.12, .30, s) * step(.92, .55, s) * body * (.55 + .45 * tone))
    col = mix(col, ramp(np.clip(.5 + fine * .5, 0, 1), "5E2A26", "9A5048", "C48E7E"), gone * .85); edge = gone * (1 - gone) * 4; col = col * (1 - .35 * edge)[..., None]
    # Tête : peau tendue sur l'os, veinée, plus lisse.
    ck = base * .96 if cheek is None else ramp(np.clip(s * 1.1 + n * .1, 0, 1), *cheek); bone = noise(c.P, (26, 26, 26), seed + 5, 3); hinge = (fish.gill["at"] + .035, fish.gill["high"] - .012) if fish.gill else (0.7, .05)
    fan = np.arctan2(c.y - hinge[1], c.t - hinge[0]); stria = np.sin(fan * 34 + bone * 1.5) * step(.012, .05, np.hypot(c.t - hinge[0], c.y - hinge[1])) * step(.10, .02, c.gill)
    pores = step(.62, .95, noise(c.P, 380, seed + 6)); mott = noise(c.P, 15, seed + 7, 4); hd = c.head[..., None]; col = col * (1 - hd) + ck * (1 + .10 * bone + .12 * mott + .06 * stria - .16 * pores)[..., None] * hd
    col = col * (1 - .60 * bell(c.gill + .006, .0065) - .16 * bell(c.cheek - .012, .010) * c.head)[..., None]
    at = fish.top(np.minimum(c.t, .999)) * (1 - line) + fish.bot(np.minimum(c.t, .999)) * line + .016 * step(.35, .75, c.t); beads = .5 + .5 * np.cos(np.pi * 2 * c.t * 58); q = bell(c.y - at, .0034 * c.k) * keep * step(.02, .06, c.t)
    col = col * (1 - .42 * q * (.35 + .65 * beads))[..., None]
    scale = scale * c.k; c.h = scale * h * keep * (1 - .35 * step(.8, 1, s)) - .0008 * q * beads + c.head * (.00055 * bone + .0004 * stria) + .00025 * fine + gone * .0006 * fine - .0009 * edge
    near = bell(c.eye - 1.05, .20) + .55 * bell(c.eye - 1.2, .55); col = col * (1 - np.clip(.62 * near, 0, .8) * c.head)[..., None]
    col = mix(col, hexa("5A1E1A"), .55 * bell(c.gill + .012, .006) * step(.25, .5, c.s))
    silver = step(.10, .34, s) * step(1.02, .72, s); c.sheen = np.clip(sheen * silver * (keep * (.55 + .45 * tone) * (.4 + .6 * np.clip(h, 0, 1)) + .75 * c.head * (.8 + .2 * bone)), 0, 1)
    c.rough = np.clip(.40 - .12 * silver + .12 * (1 - np.clip(h, 0, 1)) * keep + .05 * fine + gone * .12, .12, 1); c.col = np.clip(col, 0, 1.2); c.scale, c.tone, c.n, c.fine, c.keep, c.gone, c.silver = h, tone, n, fine, keep, gone, silver
    lips(fish, c)
    return c


def lips(fish, c, col="B08A78", k=.55):
    c.col = mix(c.col, hexa(col) * (1 + .2 * c.fine)[..., None], c.lips * k * step(.6, .1, c.hole)); c.col = mix(c.col, hexa("120607"), step(.25, .75, c.hole)); c.rough = c.rough * (1 - .35 * c.lips); c.sheen = c.sheen * (1 - c.lips)
    c.h = c.h + c.lips * .0005 * np.sin(c.t * 1500 + c.fine * 4)


def scar(c, a, b, wide=.010, stitches=0):
    cut, rim, at = wound(c, a, b, wide); c.col = mix(c.col, hexa("5A2422"), cut * .85); c.col = mix(c.col, hexa("C9AFA2"), rim * .70); c.h = c.h - .0022 * cut + .0014 * rim; c.sheen = c.sheen * (1 - np.maximum(cut, rim)); c.rough = c.rough + .1 * rim
    if stitches:                                                                      # recousu de gros fil
        k = np.abs(at * stitches % 1 - .5); d = polyline(c.t, c.y, smooth_path([a, ((a[0] + b[0]) / 2 + .012, (a[1] + b[1]) / 2 + .010), b], 8))[0]; q = bell(k, .07) * step(wide * 1.7, wide * 1.3, d) * step(.04, .1, at) * step(.96, .9, at)
        c.col = mix(c.col, hexa("1A1512"), q); c.h = c.h + .0016 * q


def moss(c, amount=.5, seed=40, above=.45, cols=("14190E", "2C361A", "525C30")):
    """Mousse et vase sur le dos d'un vieux poisson."""
    m = step(.06, .42, noise(c.P, (9, 14, 14), seed, 4) + amount - 1.15 * np.clip(c.s / above, 0, 2) * .55) * step(.6, .3, c.lips); f = noise(c.P, 85, seed + 1, 3); c.col = mix(c.col, ramp(np.clip(.45 + f * .6, 0, 1), *cols), m * .88)
    c.h = c.h * (1 - .7 * m) + m * (.0012 + .0011 * f); c.sheen = c.sheen * (1 - m); c.rough = c.rough + (.9 - c.rough) * m
    return m


def nageoire(fish, c, base, ray, web, edge=None, blood=.35, spots=None, sale=.34):
    """Nageoire : os des rayons, membrane plus claire, base sanguine, bord décoloré."""
    f = c.fin; col = mix(ramp(np.clip(.5 + c.web * .45, 0, 1), np.asarray(hexa(web)) * .8, web), ramp(np.clip(c.v + c.web * .1, 0, 1), base, ray), .25 + .75 * c.ray); col = mix(col, hexa(base), .8 * step(.30, 0, c.v))
    if edge:
        col = mix(col, hexa(edge), .75 * (1 - c.edge) * step(.35, .7, c.v))
    grime = step(.05, .6, noise(np.stack([c.s * 5, c.v * 3, c.s * 0 + 9], -1), 1, fish.seed + 4, 4)); col = col * (1 - sale * grime * (1 - .5 * c.ray) - .20 * step(.45, 0, c.v))[..., None]
    veins = step(.30, .02, np.abs(noise(np.stack([c.x * .55, c.v * 3.5, c.x * 0], -1), 1, fish.seed + 8, 3))) * step(.75, .1, c.v); c.col = mix(col, hexa("7A1F1C"), blood * veins * .65)
    if spots:
        q = step(.12, .30, noise(np.stack([c.x * .75, c.v * 4.2, c.x * 0 + 5], -1), 1, fish.seed + 9, 1) - spots.get("less", .12)); c.col = mix(c.col, hexa(spots["col"]), q * spots.get("k", .8))


def paires(at=(.735, -.075), size=.150, pelv=.50, ptall=.125, **k):
    """Pectorales et ventrales."""
    y = k.pop("py", -.142); knob = dict(knob=k.pop("knob")) if "knob" in k else {}
    return [dict(kind="pect", at=at, size=size, rays=13, len=[(0, .92), (.18, 1), (.6, .80), (1, .42)], angle=(-4, -58), base=.030, base_tilt=66, out=38, cup=.22, bend=-10, ruffle=.006, **knob, **k),
            dict(kind="pelv", at=(pelv, y), size=ptall, rays=9, len=[(0, .95), (.2, 1), (.6, .84), (1, .46)], angle=(-34, -84), base=.022, knob=(.018, .008, .007), base_tilt=8, out=24, cup=.12, bend=-14, ruffle=.004, **k)]


# --- Étang ---------------------------------------------------------------------------------------------------------

def _gardon(fish, c):
    robe(fish, c, "27393C", "AEBBBD", "EDE6D6", rows=15, seed=2, sheen=.75, line=.52, cheek=("3A4B4C", "B9C2BF", "D9D2C2", "EDE6D8"), bare=((.36, .035, .030), (.31, .012, .016)))
    c.col = mix(c.col, c.col * F([.80, 1.0, 1.10]), .8 * step(.05, .2, c.s) * step(.5, .25, c.s)); c.col = mix(c.col, hexa("B4584A"), .16 * step(.45, .8, noise(c.P, 12, 21, 3)) * c.head); scar(c, (.52, .070), (.60, .005), .0075)


def _rouge(fish, c):
    nageoire(fish, c, "5E1E18", "A03A26", "B65A42", "C99A80", .6)


espece("gardon", length=.45, seed=2, top=[(-.06, .066), (0, .050), (.07, .051), (.2, .078), (.35, .120), (.52, .156), (.64, .152), (.75, .126), (.85, .090), (.93, .056), (1, .026)],
       bot=[(-.06, -.066), (0, -.050), (.07, -.051), (.2, -.080), (.35, -.124), (.5, -.153), (.65, -.155), (.77, -.134), (.87, -.100), (.94, -.068), (1, -.036)],
       wid=[(-.06, .0022), (-.02, .0060), (0, .010), (.1, .018), (.3, .042), (.5, .061), (.65, .067), (.78, .064), (.88, .053), (.95, .038), (1, .025)],
       gill=dict(at=.762, high=.082, low=-.128, cheek=[(.862, .055), (.838, .015), (.832, -.035), (.862, -.075), (.905, -.082)]), eye=(.893, .024, .0290), iris=("3A1008", "A8341A", "D0703A"), veil=.95, nostrils=[(.940, .032, .0042)],
       mouth=dict(corner=(.951, -.024), tip=(.990, .000), low=(.982, -.016), lip=.0055, round=7.0, throat=(.035, .008, .4)),
       fins=[dict(kind="dorsal", **{"from": .575, "to": .425}, size=.165, len=[(0, .92), (.10, 1), (.5, .66), (1, .40)], angle=(18, 46), rays=12, bend=24, ruffle=.010),
             dict(kind="anal", **{"from": .315, "to": .165}, size=.120, len=[(0, .92), (.12, 1), (.5, .62), (1, .38)], angle=(22, 52), rays=12, bend=22, ruffle=.007),
             dict(kind="tail", size=.275, base=.050, len=[(0, .95), (.06, 1), (.30, .66), (.5, .50), (.70, .66), (.94, 1), (1, .95)], angle=(36, -36), rays=19, bend=0, ruffle=.012, wear=.8, tears=6)] + paires(size=.145, pelv=.505, py=-.140),
       paint=_gardon, paint_fin=_rouge, extras=lambda f: f.hook((.958, -.026, .020), .050, .13))


def _perche(fish, c):
    robe(fish, c, "262C1A", "7E7C46", "DAD0B0", rows=24, seed=5, scale=.0013, sheen=.42, line=.33, low=.62, cheek=("2E3620", "6F7340", "9C9468", "D6CCAA"), dark=.5, gold="C8B070")
    w = .012 * noise(c.P, (10, 6, 6), 31, 3); bars = np.zeros_like(c.t)
    for x, wd, lo in ((.70, .020, .72), (.605, .026, .80), (.505, .017, .60), (.415, .024, .82), (.31, .018, .66), (.215, .019, .74), (.115, .015, .62)):
        bars = np.maximum(bars, step(1.25, .70, np.abs(c.t + w - x + .05 * (c.s - .3) ** 2) / (wd * (1.15 - .75 * c.s / lo))) * step(lo + .06, lo - .14, c.s))
    c.col = mix(c.col, c.col * hexa("2A3324") * 1.5, bars * .90 * (1 - c.head * .4)); c.sheen = c.sheen * (1 - .6 * bars); scar(c, (.47, .055), (.40, -.055), .0085, 7); moss(c, .30, 43, .30)


def _nag_perche(fish, c):
    if c.fin["kind"] == "dorsal":
        nageoire(fish, c, "3A4426", "7A7646", "85845A" if c.fin.get("spiny") else "8E8450", "B0A884", .2)
        if c.fin.get("spiny"):
            c.col = mix(c.col, hexa("14160F"), .92 * step(1.15, .6, np.hypot((c.s - .86) / .11, (c.v - .45) / .34)))
    else:
        nageoire(fish, c, "54200F", "9E4018", "B4662E", "D0A070", .45)


espece("perche", length=.55, seed=5, top=[(-.06, .062), (0, .046), (.08, .049), (.2, .080), (.35, .126), (.52, .165), (.66, .172), (.76, .144), (.85, .100), (.93, .062), (1, .030)],
       bot=[(-.06, -.062), (0, -.046), (.08, -.049), (.2, -.080), (.35, -.118), (.5, -.142), (.66, -.146), (.78, -.132), (.88, -.108), (.95, -.082), (1, -.050)],
       wid=[(-.06, .0022), (-.02, .006), (0, .011), (.1, .019), (.3, .046), (.5, .068), (.65, .076), (.78, .074), (.88, .060), (.95, .043), (1, .028)],
       gill=dict(at=.735, high=.080, low=-.128, lift=.0085, lean=.060, bulge=.042, cheek=[(.852, .070), (.822, .025), (.815, -.040), (.842, -.088), (.900, -.100)]), eye=(.882, .040, .0310), brow=.35, iris=("4A2408", "C07A1E", "F0C050"), veil=.25, nostrils=[(.934, .040, .0036)],
       mouth=dict(corner=(.896, -.050), tip=(.994, -.004), low=(.996, -.030), lip=.0060, round=5.0, sag=.004, jaw=[(.985, .000), (.940, -.018), (.900, -.050), (.888, -.066)], jaw_w=.0085, throat=(.05, .014, .5)),
       fins=[dict(kind="dorsal", **{"from": .690, "to": .405}, size=.165, len=[(0, .55), (.14, .92), (.32, 1), (.65, .74), (1, .22)], angle=(6, 46), rays=14, bend=10, spiny=1.1, scallop=.24, ray=.10, ruffle=.012, waves=2.2, wear=.7),
             dict(kind="dorsal", **{"from": .385, "to": .195}, size=.120, len=[(0, .85), (.15, 1), (.6, .74), (1, .46)], angle=(16, 48), rays=14, bend=18, ruffle=.008),
             dict(kind="anal", **{"from": .315, "to": .185}, size=.120, len=[(0, .80), (.2, 1), (.6, .74), (1, .44)], angle=(18, 48), rays=10, bend=18, ruffle=.006),
             dict(kind="tail", size=.235, base=.046, len=[(0, .94), (.06, 1), (.30, .80), (.5, .70), (.70, .80), (.94, 1), (1, .94)], angle=(34, -34), rays=17, bend=0, ruffle=.012, wear=.7)] + paires(at=(.712, -.062), size=.140, pelv=.640, ptall=.140, py=-.136),
       paint=_perche, paint_fin=_nag_perche, extras=lambda f: f.hook((.955, -.052, .036), .046, .12))


def _brochet(fish, c):
    robe(fish, c, "1A2216", "4C5630", "D6CFB2", rows=30, seed=9, scale=.0010, sheen=.28, line=.42, low=.66, cheek=("1E2618", "48522E", "7C7C50", "CFC7A6"), dark=.4, gold="B0A868")
    w = P3(c.t * 26 + (np.floor(c.s * 9) % 2) * .5, c.s * 9); i = np.floor(w[..., 0]); j = np.floor(w[..., 1]); q = chance(i, j, 3); fx, fy = w[..., 0] - i - .5 + (q - .5) * .3, w[..., 1] - j - .5 + (chance(i, j, 4) - .5) * .35
    spot = step(1.12, .78, np.hypot(fx / (.24 + .20 * q), fy / (.20 + .10 * q)) + .22 * noise(c.P, 34, 33, 2)) * step(.10, .18, c.s) * step(.86, .70, c.s) * (q > .10); spot = spot * (1 - .55 * c.head) * step(.02, .06, c.t)
    c.col = mix(c.col, ramp(np.clip(.4 + c.fine * .5 + c.tone * .3, 0, 1), "9A9850", "C9C67C", "E8E4AC"), spot * .86); c.h = c.h + .0004 * spot
    band = step(.12, .5, noise(c.P, (13, 4, 4), 35, 3)) * step(.65, .3, c.s); c.col = c.col * (1 - .34 * band * (1 - spot))[..., None]; scar(c, (.44, .060), (.53, -.045), .0075, 9); scar(c, (.80, .055), (.875, .015), .0055); moss(c, .42, 47, .30)


def _nag_brochet(fish, c):
    nageoire(fish, c, "33280F", "72501F", "8A6A36", "A88A56", .35, dict(col="1E1C10", k=.80, less=.05))


def _dents_brochet(f):
    m = f.mouth; r = f.rng
    for k, t in enumerate(np.linspace(.885, .990, 13)):
        up, lo = f.gape(np.array(t)); z = float(f.side(np.array(min(t, .985)), np.array(float((up + lo) / 2)))) * .80; big = 1.0 + .9 * (k % 3 == 1)
        f.tooth((t, float(lo) - .003, z), (-.10, 1, .12), .0125 * big * r.uniform(.8, 1.15), .0021 * (1 + .25 * big)); f.tooth((t - .004, float(up) + .003, z * .96), (-.28, -1, .02), .0085 * r.uniform(.8, 1.2), .0018)
    f.hook((.945, -.052, .040), .052, .16); f.weed((.70, -.050, .058), 6, .10)


espece("brochet", length=1.0, seed=9, top=[(-.06, .044), (0, .035), (.08, .036), (.18, .058), (.30, .081), (.50, .094), (.66, .092), (.76, .078), (.84, .062), (.90, .036), (.95, .020), (1, .012)],
       bot=[(-.06, -.044), (0, -.035), (.08, -.036), (.18, -.056), (.32, -.078), (.52, -.094), (.68, -.094), (.78, -.088), (.86, -.080), (.93, -.072), (.97, -.066), (1, -.056)],
       wid=[(-.06, .0018), (-.02, .005), (0, .010), (.1, .017), (.25, .040), (.45, .057), (.65, .060), (.76, .056), (.85, .044), (.91, .036), (.96, .036), (1, .028)], pow=[(-.1, 2.1), (.4, 2.5), (.75, 2.4), (.9, 2.6), (1, 2.6)],
       cap=.955, gill=dict(at=.690, high=.048, low=-.082, lift=.0055, lean=.070, bulge=.030, cheek=[(.812, .040), (.788, .005), (.782, -.035), (.806, -.066), (.860, -.074)]), eye=(.846, .037, .0165), brow=.55, eye_in=.42, eye_aim=16, iris=("3A2808", "B8902A", "F4DC78"), pupil=(.42, .36), veil=.30, nostrils=[(.900, .026, .0032)],
       mouth=dict(corner=(.868, -.040), tip=(.992, -.006), low=(1.004, -.038), lip=.0045, round=9.0, blunt=.012, sag=.004, arch=.004, jaw=[(.970, .004), (.915, -.010), (.872, -.036), (.862, -.050)], jaw_w=.0055, throat=(.07, .014, .6)),
       fins=[dict(kind="dorsal", **{"from": .268, "to": .118}, size=.112, len=[(0, .52), (.25, .90), (.55, 1), (1, .62)], angle=(14, 52), rays=17, bend=16, ruffle=.008, wear=.7),
             dict(kind="anal", **{"from": .245, "to": .110}, size=.105, len=[(0, .52), (.25, .90), (.55, 1), (1, .60)], angle=(18, 54), rays=15, bend=16, ruffle=.007, wear=.7),
             dict(kind="tail", size=.180, base=.034, len=[(0, .95), (.07, 1), (.30, .72), (.5, .58), (.70, .72), (.93, 1), (1, .95)], angle=(38, -38), rays=19, bend=0, ruffle=.009, wear=.9, tears=6)] + paires(at=(.668, -.062), size=.100, pelv=.440, ptall=.088, py=-.084),
       paint=_brochet, paint_fin=_nag_brochet, extras=_dents_brochet)


# --- Raccourcis pour les poissons d'eau douce ----------------------------------------------------------------------

def corps(H, W, top, bot, wid):
    """Profils donnés en parts de la hauteur et de la largeur, étirés à la taille voulue."""
    a = lambda p, k: [(-.06, p[0][1] * k * 1.18)] + [(t, y * k) for t, y in p]
    return dict(top=a(top, H), bot=a(bot, H), wid=[(-.06, .0022 * W / .13), (-.02, .006 * W / .13), (0, .010 * W / .13)] + [(t, max(y, .16) * W / 2) for t, y in wid if t > .05])


def tete(gill, high, low, oeil, bouche, /, gap=.014, lift=.0075, **k):
    """Joue, œil et gueule. `bouche` : (t du coin, y du coin, y du bout) ; `gap` : ouverture."""
    ex, ey, r = oeil; x = gill + (ex - gill) * .62; c, yc, yt = bouche; m = dict(corner=(c, yc), tip=(k.pop("tip", .991), yt + gap * .42), low=(k.pop("low", .984), yt - gap * .58), lip=k.pop("lip", .0055), round=k.pop("round", 6.5))
    m.update(k.pop("m", {}))
    return dict(gill=dict(at=gill, high=high, low=low, lift=lift, lean=k.pop("lean", .055), bulge=k.pop("bulge", .035), cheek=[(x + .022, ey + r * 1.1), (x, ey - r * .3), (x - .004, (ey + low) * .5), (x + .024, low * .62), (x + .075, low * .66)]), eye=oeil, mouth=m, nostrils=[(ex + (1 - ex) * .45, ey + r * .15, .0036)], **k)


def dor(a, b, size, len=((0, .60), (.12, 1), (.45, .72), (1, .38)), rays=12, angle=(14, 46), bend=20, **k):
    return dict(kind="dorsal", size=size, len=list(len), rays=rays, angle=angle, bend=bend, **{"from": a, "to": b}, **k)


def ana(a, b, size, len=((0, .60), (.14, 1), (.5, .66), (1, .40)), rays=11, angle=(20, 50), bend=20, **k):
    return dict(kind="anal", size=size, len=list(len), rays=rays, angle=angle, bend=bend, **{"from": a, "to": b}, ruffle=k.pop("ruffle", .007), **k)


def cau(size, fork=.5, base=.048, open=36, rays=19, **k):
    """Queue : `fork` = longueur des rayons du milieu (1 : arrondie)."""
    return dict(kind="tail", size=size, base=base, len=[(0, .95), (.06, 1), (.30, .5 + fork * .5 - (1 - fork) * .16), (.5, fork), (.70, .5 + fork * .5 - (1 - fork) * .16), (.94, 1), (1, .95)] if fork < .95 else [(0, .74), (.2, .93), (.5, 1), (.8, .93), (1, .74)], angle=(open, -open), rays=rays, bend=0, ruffle=k.pop("ruffle", .012), **k)


def taches(c, n, r, seed, area, ring=None):
    """Taches rondes semées sur le corps : (cœur, halo). `area(s, t)` : où elles ont le droit d'être."""
    k = np.maximum(c.half, .05) * 0 + 1; x, y = c.t * n, c.arc * n * 1.0; i, j = np.floor(x), np.floor(y); core, halo = np.zeros_like(c.t), np.zeros_like(c.t)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            a, b = i + di, j + dj; cx, cy = a + .5 + (chance(a, b, seed) - .5) * .8, b + .5 + (chance(a, b, seed + 1) - .5) * .8; q = r * (.65 + .7 * chance(a, b, seed + 2)); d = np.hypot(x - cx, y - cy) / q + .10 * noise(c.P, 40, seed, 2); on = chance(a, b, seed + 3) < area(c.s + (cy - y) / (n * np.maximum(c.half, .02)), c.t)
            core = np.maximum(core, step(1.05, .80, d) * on); halo = np.maximum(halo, step(1.9, 1.35, d) * on)
    return core, halo * (1 - core)


def marbre(c, freq, seed, width=.18):
    """Veines sinueuses, comme sur une truite marbrée."""
    q = c.P + .035 * np.stack([noise(c.P, freq * .7, seed + 1, 2), noise(c.P, freq * .7, seed + 2, 2), c.t * 0], -1); return step(width, width * .35, np.abs(noise(q, (freq, freq * 1.3, freq), seed, 2)))


def moustache(f, t, y, z, long, r=.0022, down=.9, out=.5, name="barbe", n=9, wave=.10):
    """Barbillon de chaque côté de la gueule."""
    p = [(t - long * q * (.75 - .2 * down) + long * .10 * np.sin(q * 3), y - long * down * q ** 1.15 + long * wave * np.sin(q * 5), z + long * out * q * (1 - .35 * q)) for q in np.linspace(0, 1, n)]; f.tube(p, np.array([1.25, 1, .8, .5, .22]) * r, name, 6, True)


# --- Étang, suite ----------------------------------------------------------------------------------------------------

def _ablette(fish, c):
    robe(fish, c, "2C3E44", "B4C0C2", "ECE8DE", rows=12, seed=21, sheen=.85, line=.62, dark=.35, cheek=("3C4E54", "BCC6C6", "D8D6CC", "ECE8DE"), bare=((.60, .000, .024), (.22, .010, .012)))
    c.col = mix(c.col, hexa("4E8A9C"), .45 * bell(c.s - .30, .09) * (1 - c.gone)); c.col = mix(c.col, hexa("9A5A54"), .30 * bell(c.t - .80, .05) * step(.5, .9, c.s))


espece("ablette", seed=21, fine=.8, **corps(.215, .10, [(0, .170), (.08, .165), (.24, .300), (.45, .400), (.62, .410), (.76, .385), (.88, .300), (.96, .200), (1, .11)], [(0, -.170), (.08, -.165), (.24, -.350), (.45, -.560), (.62, -.560), (.76, -.480), (.88, -.330), (.96, -.190), (1, -.09)], [(.1, .30), (.3, .66), (.5, .95), (.65, 1), (.78, .96), (.9, .76), (.96, .56), (1, .40)]),
       **tete(.775, .058, -.085, (.898, .012, .0290), (.958, -.016, .008), .012, iris=("181E20", "5E6C6A", "AEB4A6"), veil=.35, low=.992, tip=.986),
       fins=[dor(.445, .350, .110, rays=9, wear=.6), ana(.400, .150, .085, [(0, .75), (.1, 1), (.4, .55), (1, .30)], 18, wear=.8), cau(.235, .46, .036, 35, wear=1, tears=5)] + paires(at=(.745, -.050), size=.120, pelv=.50, ptall=.085, py=-.108), paint=_ablette, paint_fin=lambda f, c: nageoire(f, c, "46504E", "7E8A86", "A8B2AC", "C8CCC4", .4))


def _rotengle(fish, c):
    robe(fish, c, "2C3420", "A88A44", "EADFC0", rows=14, seed=23, sheen=.55, line=.56, gold="E0B45A", dark=.5, cheek=("3A4026", "A8904E", "C8AE72", "E6D8B4")); c.col = mix(c.col, hexa("8E1F18"), .55 * bell(c.eye - 1.5, .5) * step(.02, -.03, c.y - fish.eye[1]) * c.head)
    x = c.t - fish.eye[0] + .006 * np.sin(c.y * 60 + 1); tear = bell(x, .0045) * step(fish.eye[1] - .02, fish.eye[1] - .035, c.y) * step(-.13, -.06, c.y); c.col = mix(c.col, hexa("5E0F0E"), tear * .85); c.rough = c.rough * (1 - .5 * tear); scar(c, (.33, .050), (.40, -.030), .007)


espece("rotengle", seed=23, **corps(.35, .13, [(0, .150), (.08, .150), (.22, .260), (.40, .430), (.56, .500), (.68, .470), (.79, .385), (.89, .270), (.96, .165), (1, .10)], [(0, -.150), (.08, -.150), (.22, -.245), (.40, -.425), (.55, -.500), (.70, -.480), (.80, -.415), (.90, -.300), (.96, -.205), (1, -.12)], [(.1, .30), (.25, .56), (.45, .92), (.62, 1), (.78, .97), (.90, .78), (.97, .56), (1, .40)]),
       **tete(.765, .090, -.130, (.890, .022, .0285), (.950, -.022, .008), .013, iris=("4A1408", "C85A18", "F0A83C"), veil=.2, low=.992, tip=.985), fins=[dor(.505, .355, .150, wear=.7), ana(.330, .170, .120, wear=.6), cau(.265, .50, .050, wear=.8, tears=6)] + paires(size=.145, pelv=.515, py=-.150), paint=_rotengle, paint_fin=lambda f, c: nageoire(f, c, "3A0C0A", "701812", "8E2A20", "A8604C", .7))


def _goujon(fish, c):
    robe(fish, c, "3A3226", "9C8C6C", "E2D8C0", rows=11, seed=25, sheen=.30, line=.44, dark=.42, cheek=("463C2C", "9A8A6A", "BCAC8C", "DED2B8")); q = bell(((c.t * 11) % 1 - .5) / .26, 1) * bell(c.y - .004, .016) * (1 - c.head * .8); a, _ = taches(c, 46, .34, 5, lambda s, t: .55 * (s < .42)); c.col = mix(c.col, hexa("241C14"), np.maximum(q * .72, a * .62)); moss(c, .30, 27, .35)


espece("goujon", seed=25, fine=.8, **corps(.21, .14, [(0, .210), (.08, .200), (.25, .330), (.45, .470), (.62, .500), (.76, .465), (.87, .360), (.95, .215), (1, .08)], [(0, -.210), (.08, -.200), (.25, -.330), (.45, -.420), (.65, -.440), (.80, -.430), (.90, -.390), (.96, -.330), (1, -.20)], [(.1, .30), (.25, .56), (.45, .92), (.62, 1), (.78, .97), (.90, .80), (.97, .60), (1, .46)]),
       **tete(.760, .062, -.082, (.880, .034, .0235), (.944, -.060, -.052), .010, iris=("1C160C", "5E5030", "A89A6C"), veil=.70, tip=.984, low=.968, round=3.4, m=dict(front=.12)), fins=[dor(.590, .440, .125, rays=9), ana(.300, .205, .090, rays=8), cau(.215, .62, .038, 34, 17)] + paires(at=(.735, -.055), size=.140, pelv=.53, ptall=.105, py=-.088),
       paint=_goujon, paint_fin=lambda f, c: nageoire(f, c, "3E3424", "7A6A4C", "A08E6C", "BCAE8E", .2, dict(col="2A2016", k=.7, less=.02)), extras=lambda f: moustache(f, .950, -.066, .018, .060, .0020, .8, .35))


def _breme(fish, c):
    robe(fish, c, "2E281E", "8A744C", "DCCFAE", rows=17, seed=29, sheen=.50, line=.55, gold="B89458", dark=.55, cheek=("342C20", "8A7450", "AC9468", "D6C8A6"), bare=((.47, .110, .022),)); scar(c, (.36, .120), (.47, .040), .010, 8); scar(c, (.40, .135), (.50, .060), .006)


espece("breme", seed=29, **corps(.46, .105, [(0, .115), (.08, .115), (.22, .225), (.42, .410), (.60, .505), (.72, .440), (.80, .335), (.88, .225), (.95, .125), (1, .05)], [(0, -.115), (.08, -.110), (.20, -.215), (.36, -.400), (.54, -.485), (.70, -.460), (.80, -.375), (.90, -.250), (.96, -.180), (1, -.11)], [(.1, .30), (.25, .56), (.45, .92), (.62, 1), (.78, .97), (.90, .80), (.97, .60), (1, .46)]),
       **tete(.785, .098, -.150, (.900, .014, .0270), (.955, -.054, -.036), .012, iris=("16140E", "5A553E", "A8A284"), veil=.6, tip=.990, low=.978), room_y=.0, fins=[dor(.500, .375, .200, [(0, .70), (.10, 1), (.45, .50), (1, .22)], 10, (4, 40), wear=1, tears=5), ana(.410, .120, .150, [(0, .70), (.07, 1), (.28, .52), (1, .22)], 25, (14, 44), wear=.9, tears=7), cau(.270, .42, .052, 38, wear=.9, tears=6)] + paires(at=(.745, -.110), size=.155, pelv=.54, ptall=.120, py=-.205),
       paint=_breme, paint_fin=lambda f, c: nageoire(f, c, "1E1A16", "423A32", "665A4C", "8E8270", .3))


def _tanche(fish, c):
    robe(fish, c, "161E10", "4C5626", "A8964E", rows=34, seed=31, scale=.0007, sheen=.22, line=.48, dark=.30, gold="A89A3E", cheek=("1C2412", "505A2A", "7C7436", "A8965A")); c.rough = c.rough * .62; moss(c, .34, 33, .40); scar(c, (.55, .020), (.63, -.050), .0075)


espece("tanche", seed=31, **corps(.32, .17, [(0, .240), (.08, .240), (.22, .335), (.40, .450), (.57, .500), (.70, .465), (.80, .390), (.90, .275), (.96, .180), (1, .10)], [(0, -.240), (.08, -.240), (.22, -.325), (.40, -.440), (.57, -.500), (.70, -.480), (.80, -.410), (.90, -.300), (.96, -.215), (1, -.13)], [(.1, .30), (.25, .56), (.45, .92), (.62, 1), (.78, .97), (.90, .80), (.97, .62), (1, .48)]),
       **tete(.755, .080, -.120, (.885, .030, .0195), (.946, -.030, -.004), .015, iris=("3A0A06", "B02A12", "F06A2A"), veil=.0, lip=.0080), fins=[dor(.565, .420, .160, [(0, .60), (.25, .92), (.55, 1), (1, .62)], 11, scallop=.10, wear=.4), ana(.320, .210, .130, [(0, .60), (.25, .92), (.55, 1), (1, .62)], 9, scallop=.10, wear=.4), cau(.215, 1.0, .080, 26, 17, wear=.5)] + paires(at=(.715, -.080), size=.155, pelv=.50, ptall=.140, py=-.148),
       paint=_tanche, paint_fin=lambda f, c: nageoire(f, c, "12180C", "2C361A", "46522A", "5C6838", .1), extras=lambda f: moustache(f, .950, -.036, .030, .035, .0024, .8, .3))


CARPE = dict(**corps(.33, .17, [(0, .165), (.08, .165), (.22, .290), (.40, .450), (.58, .500), (.70, .460), (.80, .370), (.90, .245), (.96, .150), (1, .07)], [(0, -.165), (.08, -.160), (.22, -.250), (.40, -.420), (.55, -.480), (.70, -.470), (.80, -.415), (.90, -.310), (.96, -.235), (1, -.15)], [(.1, .30), (.25, .56), (.45, .92), (.62, 1), (.78, .97), (.90, .80), (.97, .62), (1, .50)]))


def _tete_carpe(**k):
    return tete(.748, .085, -.130, (.878, .022, .0235), (.940, -.056, -.030), .020, lip=.0085, tip=.990, low=.978, **k)


def _nag_carpe(size=.125, tail=.250, **k):
    return [dor(.670, .265, size, [(0, .55), (.07, 1), (.22, .74), (.6, .60), (1, .50)], 21, (6, 48), **k), ana(.300, .200, .125, rays=8, **k), cau(tail, .52, .050, 36, **k)] + paires(at=(.710, -.090), size=.150, pelv=.52, ptall=.125, py=-.148)


def _moustaches_carpe(f):
    moustache(f, .940, -.052, .030, .058, .0026, .9, .4); moustache(f, .958, -.036, .026, .030, .0020, .7, .35)


def _carpe(fish, c):
    robe(fish, c, "2A2212", "8C6A30", "D8C088", rows=11, seed=35, scale=.0022, sheen=.45, line=.50, gold="D09A44", dark=.70, cheek=("30281A", "866A38", "B0905A", "D4BC88"), bare=((.30, .040, .030),)); scar(c, (.50, .110), (.60, .030), .009, 9); moss(c, .30, 37, .28)


def _vieux_fils(f):
    _moustaches_carpe(f); f.hook((.962, -.052, .030), .050, .22); f.hook((.948, -.060, -.034), .042, .15)


espece("carpe", seed=35, **CARPE, **_tete_carpe(iris=("2E1C08", "A07228", "E8BE64"), veil=.25), fins=_nag_carpe(wear=.7), paint=_carpe, paint_fin=lambda f, c: nageoire(f, c, "2A2012", "5E4624", "866A3C", "A88C5C", .3), extras=_vieux_fils)


def _miroir(fish, c):
    robe(fish, c, "2A2416", "7C6638", "CDB886", rows=12, seed=39, scale=.0002, sheen=.12, line=.50, dark=.05, cheek=("30281A", "7E683C", "A88C5A", "CDB886")); cuir = noise(c.P, 70, 40, 3); c.h = c.h + .0005 * cuir
    for k, (t, y, r) in enumerate([(.09 + .055 * i, .010 + .006 * np.sin(i * 2.1), .017 + .013 * np.sin(np.pi * (i + 1) / 13)) for i in range(12)] + [(.24 + .062 * i, 0, .020 + .004 * (i % 2)) for i in range(8)] + [(.60, -.075, .021), (.50, -.085, .017), (.66, .062, .018), (.40, .068, .015), (.32, -.045, .013)]):
        if k >= 12 and k < 20:
            y = float(fish.top(np.array(t))) - .024
        q = np.hypot((c.t - t) / 1.05, c.y - y) / r; m = step(1.02, .94, q) * (1 - c.head); ring = np.sin(q * 26) * m; glass = ramp(np.clip(.55 + .5 * (y - c.y) / r * -.6 + .25 * noise(c.P, 24, 41 + k % 5, 2), 0, 1), "3C3A34", "A8A290", "F4F0DC"); c.col = mix(c.col, glass, m * .94); c.col = c.col * (1 - .65 * bell(q - 1.03, .07) * (1 - c.head))[..., None]
        c.h = c.h + m * (.0022 * np.sqrt(np.clip(1 - q * q, 0, 1)) + .0010 + .0002 * ring); c.sheen = np.maximum(c.sheen * (1 - m), m * .95); c.rough = c.rough * (1 - m) + m * .10
    scar(c, (.46, -.030), (.55, -.100), .008)


espece("carpe_miroir", seed=39, **CARPE, **_tete_carpe(iris=("2A2412", "8E8250", "E0D49C"), veil=.45), fins=_nag_carpe(wear=.6), paint=_miroir, paint_fin=lambda f, c: nageoire(f, c, "2A2214", "5C4A2A", "86704A", "AC9468", .25), extras=_moustaches_carpe)


def _koi(fish, c):
    robe(fish, c, "B8B2A4", "CCC6BA", "D8D4CA", rows=11, seed=43, scale=.0018, sheen=.45, line=.50, dark=.30, cheek=("BCB6AA", "CAC2B6", "D0C8BC", "D8D4CA")); n = noise(c.P, (5, 6, 5), 44, 3); red = np.zeros_like(c.t)
    for t, s, a, b in ((.60, .12, .095, .42), (.385, .18, .080, .50), (.90, .05, .055, .26), (.17, .15, .050, .36)):
        red = np.maximum(red, step(1.10, .88, np.hypot((c.t - t) / a, (c.s - s) / b) + .30 * n))
    x, y = (c.t - .605) / .052, (c.y - .030) / .030; amande = step(1.05, .92, np.abs(y) + x * x); red = red * (1 - amande * step(.80, .70, np.abs(y) + x * x)); c.col = mix(c.col, c.col * hexa("B42414") * 1.05, red * .96)      # la tache rouge dessine un œil
    c.col = mix(c.col, hexa("0E0C0C"), step(1.05, .85, np.hypot(x / .30, y / .72)) * .96)
    for t, yy, r in ((.47, -.030, .020), (.30, .030, .016), (.70, -.060, .015), (.44, .080, .014), (.22, -.010, .012)):
        c.col = mix(c.col, hexa("141010"), step(1.1, .85, np.hypot(c.t - t, (c.y - yy) * 1.2) / r + .35 * noise(c.P, 26, 46, 2)) * .92)
    veins = step(.10, .03, np.abs(noise(c.P, 16, 48, 3))) * c.head; c.col = mix(c.col, hexa("8E3A34"), veins * .35)


espece("carpe_koi", seed=43, **{**CARPE, **corps(.30, .16, [(t, y / .33) for t, y in CARPE["top"][1:]], [(t, y / .33) for t, y in CARPE["bot"][1:]], [(.1, .30), (.25, .56), (.45, .92), (.62, 1), (.78, .97), (.90, .80), (.97, .62), (1, .50)])},
       **tete(.748, .078, -.118, (.878, .020, .0225), (.940, -.050, -.027), .020, lip=.0085, tip=.990, low=.978, iris=("B8B0AC", "D8D2CC", "F4F0EA"), pupil=(.20, .22), veil=.85, veil_col=hexa("E8E4E0"), eye_glow=.4), fins=_nag_carpe(.150, .330, wear=.35)[:3] + paires(at=(.710, -.080), size=.215, pelv=.52, ptall=.165, py=-.134), paint=_koi, paint_fin=lambda f, c: nageoire(f, c, "A88C82", "BCB2A8", "D0CAC2", "E8E4DC", .55, None, .12), extras=_moustaches_carpe)


def _sandre(fish, c):
    robe(fish, c, "20261E", "78806E", "D4D2C2", rows=28, seed=47, scale=.0010, sheen=.38, line=.38, dark=.42, cheek=("262C22", "727A66", "9A9C88", "CECCBA")); w = .010 * noise(c.P, (10, 6, 6), 48, 3)
    for k in range(9):
        x = .10 + .078 * k; c.col = mix(c.col, c.col * hexa("1E241C") * 1.7, .85 * step(1.2, .6, np.abs(c.t + w - x) / (.020 * (1.3 - .9 * c.s))) * step(.62, .30, c.s) * (1 - .6 * c.head))
    scar(c, (.60, .050), (.68, -.035), .0070, 8); scar(c, (.62, .058), (.70, -.020), .0045)


def _crocs(n, t0, long, big=3, up=True, w=.0020):
    def make(f):
        for k, t in enumerate(np.linspace(t0, .985, n)):
            a, b = f.gape(np.array(t)); z = float(f.side(np.array(min(t, .985)), np.array(float((a + b) / 2)))) * .80; g = 1.8 if k % big == big - 1 or k == n - 1 else 1; f.tooth((t, float(b) - .002, z), (-.10, 1, .10), long * g * f.rng.uniform(.8, 1.15), w * (1 + .2 * g))
            if up:
                f.tooth((t - .004, float(a) + .002, z * .96), (-.25, -1, .02), long * .8 * (1.6 if k % big == 0 else 1) * f.rng.uniform(.8, 1.2), w)
    return make


espece("sandre", seed=47, fine=.85, **corps(.215, .12, [(0, .185), (.08, .180), (.22, .310), (.40, .440), (.58, .500), (.70, .475), (.80, .395), (.90, .270), (.96, .170), (1, .10)], [(0, -.185), (.08, -.180), (.22, -.310), (.40, -.450), (.58, -.490), (.72, -.465), (.83, -.410), (.92, -.320), (1, -.20)], [(.1, .30), (.25, .56), (.45, .92), (.62, 1), (.78, .97), (.90, .76), (.97, .56), (1, .44)]),
       **tete(.735, .058, -.086, (.874, .030, .0215), (.888, -.030, -.012), .026, iris=("2A3430", "6E8278", "B8CCBC"), pupil=(.50, .54), veil=.75, veil_col=hexa("C8DCD0"), eye_glow=.9, brow=.4, m=dict(jaw=[(.980, .002), (.930, -.010), (.892, -.030), (.880, -.044)], jaw_w=.006, throat=(.05, .012, .5)), low=.992), pow=[(-.1, 2.1), (.5, 2.2), (1, 2.4)],
       fins=[dor(.690, .455, .115, [(0, .5), (.18, .95), (.40, 1), (.75, .72), (1, .2)], 14, (6, 42), 8, spiny=1.1, scallop=.26, wear=.8, waves=2), dor(.430, .195, .092, [(0, .85), (.15, 1), (.6, .72), (1, .42)], 20, wear=.6), ana(.345, .235, .085, rays=11, wear=.5), cau(.215, .60, .038, 34, wear=.8)] + paires(at=(.710, -.045), size=.115, pelv=.655, ptall=.105, py=-.092),
       paint=_sandre, paint_fin=lambda f, c: nageoire(f, c, "20241E", "4A5046", "707664", "949A86", .15, dict(col="14180F", k=.8, less=.10)), extras=_crocs(11, .900, .0120))


def peau_nue(fish, c, back, side, belly, seed, vein="1A1C1A", wet=.30, mottle=.6, freq=(6, 9, 9), cheek=1.0):
    """Peau sans écailles, luisante de mucus : marbrures, plis, pores."""
    n = noise(c.P, freq, seed, 4); m = noise(c.P + .04 * n[..., None], tuple(1.7 * q for q in freq), seed + 1, 4); fine = noise(c.P, 60, seed + 2, 3); s = np.clip(c.s + .10 * n, 0, 1); col = ramp(step(.10, .38, s) * .5 + step(.58, .95, s) * .5, back, side, belly); col = mix(col, hexa(vein), mottle * step(-.05, .35, m) * step(.95, .55, s)); col = col * (1 + .12 * fine + .10 * n)[..., None]
    wrinkle = noise(c.P, (70, 18, 18), seed + 3, 2); col = col * (1 - .10 * step(.2, .6, wrinkle))[..., None]; col = col * (1 - .60 * bell(c.gill + .006, .0065) - .16 * bell(c.cheek - .012, .010) * c.head)[..., None]; near = bell(c.eye - 1.05, .25) + .5 * bell(c.eye - 1.3, .6); col = col * (1 - np.clip(.6 * near, 0, .8) * step(.6, .7, c.t))[..., None]
    c.h = c.k * (.0006 * fine + .0008 * wrinkle + .0005 * n); c.sheen = np.full_like(c.t, .10); c.rough = np.clip(wet + .10 * fine + .08 * m, .1, 1); c.col = np.clip(col, 0, 1.1); c.n, c.m, c.fine = n, m, fine; c.gone = c.tone = c.t * 0; c.keep = 1 - c.head; lips(fish, c)


SILURE = dict(**corps(.165, .175, [(0, .200), (.10, .250), (.30, .370), (.55, .470), (.70, .500), (.80, .470), (.90, .360), (.96, .250), (1, .13)], [(0, -.200), (.10, -.260), (.30, -.400), (.52, -.500), (.68, -.540), (.80, -.500), (.90, -.400), (.96, -.300), (1, -.18)], [(.10, .16), (.30, .42), (.52, .76), (.68, .98), (.80, 1.10), (.90, 1.12), (.96, 1.0), (1, .80)]), pow=[(-.1, 2.1), (.5, 2.2), (.8, 2.5), (1, 2.7)])


def _silure(fish, c):
    peau_nue(fish, c, "14181A", "3C4240", "A8A698", 51, "0C0F10", .26, .75); scar(c, (.40, .040), (.52, -.040), .0070, 10); scar(c, (.70, .040), (.76, -.010), .0050); scar(c, (.30, .010), (.36, -.040), .0045)


def _barbes_silure(f, k=1.0):
    moustache(f, .925, .006, .062, .30 * k, .0050 * k, .35, .55, "barbe", 14, .12); moustache(f, .930, -.066, .040, .110 * k, .0028 * k, .95, .25, "barbe", 9); moustache(f, .900, -.072, .056, .095 * k, .0026 * k, .95, .3, "barbe", 9)


espece("silure", seed=51, fine=.75, **SILURE, **tete(.760, .048, -.074, (.900, .032, .0105), (.905, -.022, -.004), .030, iris=("2A2818", "7A7448", "C8BE84"), veil=.4, lip=.0065, tip=.990, low=1.000, m=dict(throat=(.06, .014, .7))),
       fins=[dor(.660, .615, .070, [(0, .8), (.3, 1), (1, .6)], 5), ana(.500, .035, .070, [(0, .45), (.08, .85), (.4, 1), (.8, .86), (1, .6)], 44, (30, 50), wear=.9, tears=9, cols=40), cau(.115, 1.0, .036, 30, 15, wear=.8)] + paires(at=(.725, -.048), size=.115, pelv=.515, ptall=.070, py=-.066), matters={"barbe": along("1A1C1A", "3A3E3A", "6A6C62", rough=.35)}, paint=_silure, paint_fin=lambda f, c: nageoire(f, c, "0E1112", "262A2A", "40443F", "5C6058", .15), extras=_barbes_silure)


def _brochet_roi(fish, c):
    _brochet(fish, c); c.col = mix(c.col, c.col * F([.55, .92, 1.05]), .75 * step(.75, .45, c.s)); wax = step(.10, .5, noise(P3(c.t * 34, c.y * 5, 1), 1, 55, 3) + .9 - c.s * 5.2) * step(.62, .70, c.t) * step(.93, .88, c.t); c.col = mix(c.col, ramp(np.clip(.6 + .3 * c.fine, 0, 1), "A08A5C", "D8C898", "F0E6C4"), wax * .92); c.h = c.h * (1 - wax) + wax * .0026; c.sheen = c.sheen * (1 - wax)


def _couronne(f):
    _dents_brochet(f)
    for k, (t, a) in enumerate(((.700, .0), (.715, .55), (.735, .95), (.752, .30), (.772, .0), (.690, .85))):      # couronne d'hameçons pris dans la cire
        for side in ((1,) if a == 0 else (1, -1)):
            o, n = f.spot(t, a, side); s = .040 * (1 - .10 * k % 3); q = np.linspace(0, 1, 12); f.tube([o - n * .004 + n * s * (1.1 * x if x < .5 else .55 + .38 * np.sin((x - .5) * 6.3)) + np.array([-1, 0, 0]) * s * (0 if x < .5 else .42 * (1 - np.cos((x - .5) * 6.3))) for x in q], np.array([1.2, 1, 1, .9, .7, .1]) * .0019, "rouille", 6)


ESPECES["brochet_roi"] = {**ESPECES["brochet"], "id": "brochet_roi", "seed": 53, "fins": [dict(f) for f in ESPECES["brochet"]["fins"]], "paint": _brochet_roi, "extras": _couronne, "iris": ("4A3004", "D89A1C", "FFE888"), "eye_glow": .35, "paint_fin": lambda f, c: nageoire(f, c, "2E2008", "8A5A14", "B8862E", "D8AE5A", .35, dict(col="14200F", k=.75, less=.05))}
del ESPECES["brochet_roi"]["length"], ESPECES["brochet"]["length"], ESPECES["gardon"]["length"], ESPECES["perche"]["length"]
