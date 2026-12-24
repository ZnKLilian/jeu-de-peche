"""Poissons nés des profondeurs de la Rivière (zones 8 à 14). Règle : une silhouette de vrai poisson, dont le lieu est un organe."""
import numpy as np

from boss import obole
from especes import P3, _crocs, ana, cau, corps, dor, espece, lips, moss, moustache, nageoire, paires, peau_nue, robe, scar, tete
from profondeurs_etang import ROND, branche, ecorce, fleur, unit
from sculpture import F, along, bell, cellules, chance, eye, flesh, hexa, mix, noise, plain, polyline, ramp, scales, smax, smin, smooth_path, step


# --- Les Cloches ---------------------------------------------------------------------------------------------------

BRONZE = [(.645, .0050), (.660, .0030), (.745, .0026), (.862, .0028), (.876, .0046), (.958, .0036)]


def _bord_cloche(t, y, z):
    """La chair a poussé sur le haut du bronze : avancée (0 : métal nu, 1 : peau)."""
    a = np.arctan2(np.abs(z), y); return step(.012, -.006, t - .612 - .022 * np.sin(a * 5 + .6) - .012 * np.sin(a * 11))


def _sculpt_bourdon(fish, t, y, z, d):
    skin = _bord_cloche(t, y, z); metal = 1 - skin
    for x, h in BRONZE:                                                               # filets et moulures de la cloche
        d = d - h * bell(t - x, .0060) * metal
    d = d - .0085 * skin * step(.50, .60, t)                                            # bourrelet de chair autour du métal
    for k, x in enumerate((.572, .548, .524)):                                          # trois ouïes derrière la cloche
        q = np.abs(y + .012) / (.085 - .012 * k); d = d + (.0075 * bell(t - x + .06 * q**2 * .5, .0045) - .0045 * bell(t - x - .010 + .03 * q**2, .006)) * step(1.05, .75, q) * step(.03, .07, z)
    return smax(d, t - 1.0, .010)


def _creux(fish, t, y, z):
    """Intérieur de la cloche."""
    r = np.hypot(y, z); inner = np.interp(t, [.63, .67, .74, .84, .92, .97, 1.02], [.0, .070, .108, .126, .142, .168, .198]).astype(F)
    return np.maximum(r - inner, .645 - t) * .8


def _bourdon(fish, c):
    n = noise(c.P, (6, 6, 6), 4, 4); fine = noise(c.P, 55, 5, 3); metal = step(.62, .40, _bord_cloche(c.t, c.y, c.z)); drip = noise(P3(c.t * 26, c.y * 3.2, c.z * 0 + 2), 1, 6, 4); worn = np.zeros_like(c.t)
    for x, h in BRONZE:
        worn = np.maximum(worn, bell(c.t - x, .005))
    worn = np.maximum(worn, step(.975, .992, c.t)); green = np.clip(step(-.05, .50, n + .55 * drip + .25 * (c.s - .35)) - .55 * worn, 0, 1)
    bronze = ramp(np.clip(.40 + .34 * n + .12 * fine + .42 * worn, 0, 1), "1A1009", "402A15", "7A5828", "C49A52"); patina = ramp(np.clip(.46 + .45 * fine + .28 * drip, 0, 1), "1A403A", "3F7868", "82B09C", "BCD2C0"); col = mix(bronze, patina, green * .90)
    # Frise de lettres que personne ne sait lire, entre deux filets.
    row = (c.t - .766) / .080; u = c.v * 13; i = np.floor(u); f = u - i; g = np.zeros_like(c.t); w = .075
    for k, seg in enumerate((((.28, .08), (.28, .92)), ((.72, .08), (.72, .92)), ((.28, .92), (.72, .5)), ((.28, .08), (.72, .5)), ((.28, .5), (.72, .5)), ((.28, .08), (.72, .08)))):
        g = np.maximum(g, step(w * 1.35, w * .75, polyline(f, row, seg)[0]) * (chance(i, i * 0 + k, 7) > .45))
    g = g * step(-.02, .04, row) * step(1.02, .96, row) * metal; col = mix(col, ramp(np.clip(.6 + fine * .4, 0, 1), "6A4A20", "C89A4C"), g * .75); col = col * (1 - .45 * metal * bell(np.minimum(np.abs(row), np.abs(row - 1)), .05))[..., None]
    path = smooth_path([(1.0, -.050), (.965, -.036), (.935, -.044), (.900, -.020), (.870, -.026), (.838, -.004)], 5); q, at = polyline(c.t + .003 * noise(c.P, 60, 8), c.y, path); open_ = bell(q, .0036 * (1.1 - .85 * at)) * metal    # fêlure qui laisse passer une lueur
    col = mix(col, hexa("7FE0C8"), open_ * .9); c.glow = .95 * open_ + .14 * bell(q, .014) * metal * (1 - at)
    # Corps : large, sombre, aux grosses écailles gagnées par le vert-de-gris.
    h, rad, tone, free = scales(c, 13, 9, .9); keep = (1 - metal) * step(.55, .46, c.t); s = np.clip(c.s + .1 * n, 0, 1); skin = ramp(s, "0E1816", "22382F", "44614F", "8E9C80") * (1 + (.40 * (tone - .5) - .42 * (1 - step(0, .35, h))) * keep)[..., None]
    copper = keep * (tone > .72) * step(.80, .60, c.s); skin = mix(skin, ramp(np.clip(.4 + .4 * h + .2 * fine, 0, 1), "3A2412", "8A6430", "C8A05A"), copper * .75); skin = mix(skin, patina, .50 * step(.28, .75, n + .3 * drip) * (1 - .5 * free)); rim = bell(_bord_cloche(c.t, c.y, c.z) - .5, .30); skin = mix(skin, hexa("4A2A26"), .5 * rim)
    for k, x in enumerate((.572, .548, .524)):
        q = np.abs(c.y + .012) / (.085 - .012 * k); skin = mix(skin, hexa("2A0C0C"), .85 * bell(c.t - x + .03 * q**2, .0050) * step(1.0, .7, q) * step(.03, .07, np.abs(c.z)))
    c.col = np.clip(mix(skin, col, metal) * (1 - .7 * np.clip(bell(c.eye - 1.1, .28), 0, 1))[..., None], 0, 1.1); c.h = keep * .0018 * h * step(.03, .06, c.t) + metal * (.0020 * g + .0007 * fine * (1 + green) + .0010 * green * drip - .0040 * open_) + .0004 * fine
    c.sheen = np.clip(metal * (.85 - .85 * green + .25 * worn) + keep * (.22 * tone + .6 * copper), 0, 1); c.rough = np.clip(metal * (.36 + .42 * green + .10 * fine - .10 * worn) + (1 - metal) * .42, .1, 1)


def _nag_bourdon(fish, c):
    nageoire(fish, c, "0E1816", "2A463C", "46685A", "86A090", 0); c.glow = .08 * (1 - c.edge) * step(.4, .8, c.v)


def _battant(f):
    f.tube(smooth_path([(.67, .010, 0), (.80, -.008, 0), (.90, -.040, 0), (.945, -.056, 0)], 6), np.array([.012, .011, .012, .016]), "bronze", 9); f.lump((.968, -.066, 0), .036, "bronze", False, (1.1, 1, 1), 10, 15, .05)
    f.tube(smooth_path([(.99, -.090, 0), (1.01, -.130, .010), (.985, -.190, .020), (.93, -.225, .012), (.86, -.245, -.010), (.80, -.285, -.004)], 7), np.array([.0060, .0056, .0052, .0050, .0054, .0075]), "corde", 7)
    for k in range(8):                                                                 # bout de corde effiloché
        a = k * .8; f.tube([(.80 - .045 * q, -.285 - .040 * q + .012 * np.sin(a) * q, -.004 + .014 * np.cos(a) * q) for q in np.linspace(0, 1, 4)], .0010, "corde", 4)
    for a in np.linspace(.12, np.pi - .12, 12):                                        # dents tout autour du bord
        r = .172; f.tooth((.984, r * np.cos(a), r * np.sin(a)), (.10, -np.cos(a), -np.sin(a)), .040 * f.rng.uniform(.75, 1.15), .0055, True, "dent", -.35)
    y = float(f.top(np.array(.640))) - .012; f.tube(smooth_path([(.634, y, .036), (.622, y + .046, .032), (.616, y + .062, 0), (.622, y + .046, -.032), (.634, y, -.036)], 5), .0090, "bronze", 8)      # anse
    for k in range(7):
        f.scute(.12 + .058 * k, 0, .020 + .003 * k, .012 + .002 * k, .010 + .002 * k, "bronze")


espece("bourdon", length=1.25, seed=17, cap=.93, top=[(-.06, .062), (0, .050), (.08, .053), (.18, .084), (.30, .126), (.42, .158), (.53, .172), (.60, .170), (.66, .160), (.76, .156), (.85, .164), (.92, .178), (.97, .200), (1, .216)],
       bot=[(-.06, -.062), (0, -.050), (.08, -.053), (.18, -.082), (.30, -.124), (.42, -.158), (.53, -.172), (.60, -.168), (.66, -.158), (.76, -.156), (.85, -.164), (.92, -.178), (.97, -.200), (1, -.216)],
       wid=[(-.06, .0025), (-.02, .008), (0, .014), (.08, .024), (.18, .046), (.30, .080), (.42, .116), (.53, .146), (.60, .156), (.66, .156), (.76, .156), (.85, .164), (.92, .178), (.97, .200), (1, .216)], pow=[(-.1, 2.1), (.4, 2.1), (.6, 2), (1, 2)],
       room=.05, cell=.0060, hollow=_creux, lip_in=.012, cavity_from=.63, cavity_wide=.36, sculpt=_sculpt_bourdon, eye=(.706, .040, .0270), eye_in=.32, eye_aim=16, orbit=.35, iris=("0A2A24", "2F8C76", "B8F4DC"), pupil=(.16, .62), veil=.15, eye_glow=1.1,
       fins=[dict(kind="dorsal", **{"from": .520, "to": .140}, size=.150, len=[(0, .50), (.15, .88), (.40, 1), (.75, .82), (1, .55)], angle=(8, 54), rays=20, bend=14, ruffle=.014, waves=2.0, wear=.9, tears=7, scallop=.12, spiny=.45),
             dict(kind="anal", **{"from": .330, "to": .130}, size=.130, len=[(0, .55), (.25, 1), (.6, .90), (1, .55)], angle=(20, 56), rays=13, bend=14, ruffle=.012, wear=.9, tears=5, scallop=.10),
             dict(kind="tail", size=.270, base=.052, len=[(0, .94), (.06, 1), (.30, .78), (.5, .68), (.70, .78), (.94, .97), (1, .90)], angle=(42, -42), rays=19, bend=0, ruffle=.020, wear=.9, tears=7),
             dict(kind="pect", at=(.500, -.080), size=.230, rays=13, len=[(0, .92), (.18, 1), (.6, .82), (1, .50)], angle=(-6, -60), base=.045, base_tilt=66, out=40, cup=.22, bend=-10, ruffle=.012, wear=.8, tears=5, knob=(.030, .022, .018)),
             dict(kind="pelv", at=(.400, -.140), size=.130, rays=9, len=[(0, .95), (.2, 1), (.6, .84), (1, .46)], angle=(-34, -84), base=.028, knob=(.022, .012, .010), base_tilt=8, out=24, cup=.12, bend=-14, ruffle=.006, wear=.8, tears=3)],
       matters={"bronze": plain("1A1009", "5E4220", "B88C48", .36, .8), "corde": plain("3A2E1C", "6E5A38", "A08A5C", .85, 0, 0, 12)}, paint=_bourdon, paint_fin=_nag_bourdon, extras=_battant)


def sombre_oeil(c, k=.65):
    c.col = c.col * (1 - k * np.clip(bell(c.eye - 1.05, .24) + .4 * bell(c.eye - 1.3, .5), 0, 1))[..., None]


# --- Les Jardins noyés : la Jardinière, le Saule --------------------------------------------------------------------------------

def _jardiniere(fish, c):
    robe(fish, c, "1A2414", "5A6640", "B8B488", rows=12, seed=501, scale=.0020, sheen=.18, line=.52, dark=.6, cheek=("222C1A", "565E3E", "86845C", "B8B08A")); m = step(-.10, .35, noise(c.P, (7, 9, 9), 503, 4) + .55 - 1.6 * c.s) * step(.90, .82, c.t); f = noise(c.P, 75, 504, 3); c.col = mix(c.col, ramp(np.clip(.45 + .5 * f, 0, 1), "18240F", "3C5A24", "7A9A48"), m * .92); c.h = c.h * (1 - m) + m * (.0032 + .0016 * f); c.sheen = c.sheen * (1 - m); c.rough = np.maximum(c.rough, m * .9)
    x, y = c.t * 9, c.arc * 9; tige = bell(noise(P3(c.t * 7, c.arc * 7), 1, 505, 2), .035) * step(.75, .6, c.s) * (1 - c.head) * (1 - m * .5); c.col = mix(c.col, hexa("4A5A28"), tige * .8); c.h = c.h + .0012 * tige; pollen = step(.86, .97, noise(c.P, 150, 507)) * m; c.col = mix(c.col, hexa("F0F4D8"), pollen * .8); c.glow = .35 * pollen


def _parterre(f):
    r = f.rng.uniform
    for k in range(24):
        t = r(.16, .80); a = r(0, .95) * (1 if k % 2 else .55); o, n = f.spot(t, a, 1 if k % 2 else -1); q = r(.012, .023); s = .010 + .012 * r(); f.tube([o - n * .002, o + n * s], .0014, "tige", 4); fleur(f, o + n * s, n + np.array([-.2, .35, 0]), q, "petale", "coeur", 5 + k % 2)
    for k in range(22):
        t = r(.14, .80); a = r(.1, 1.25); s = 1 if k % 2 else -1; o, n = f.spot(t, a, s); d = unit(np.array([-1.0, r(-.2, .5), .25 * s]) + n * .7); l = r(.025, .048); f.leaf([o + d * l * q - np.array([0, .010, 0]) * q * q for q in np.linspace(0, 1, 5)], [l * .05, l * .26, l * .30, l * .20, l * .02], "feuille", n, False, .3)
    for t, l in ((.70, .16), (.55, .20), (.40, .15)):                                                                                   # lianes fleuries qui traînent
        o, n = f.spot(t, 1.25); path = smooth_path([o + n * .002, o + n * .022 + (-.04, -.05, 0), o + n * .018 + (-.10, -.05 - l * .4, 0), o + n * .010 + (-.17, -l * .75, 0)], 5); f.tube(path, np.array([1, .9, .8, .4]) * .0021, "tige", 5, True)
        for j in (6, 9, 12, 15):
            f.leaf([path[j] + np.array([-.6, -.6, .3 * (1 if j % 2 else -1)]) * .026 * q for q in (0, .4, .8, 1)], [.001, .0075, .0060, .0005], "feuille", (0, .3, 1), True, .2)
        fleur(f, path[-1], (-.5, -.8, .4), .014)


espece("jardiniere", seed=501, **corps(.36, .21, [(0, .150), (.08, .150), (.22, .280), (.40, .445), (.57, .505), (.70, .470), (.80, .385), (.90, .260), (.96, .165), (1, .08)], [(0, -.150), (.08, -.150), (.22, -.255), (.40, -.420), (.56, -.480), (.70, -.470), (.80, -.415), (.90, -.310), (.96, -.230), (1, -.14)], ROND), **tete(.750, .092, -.132, (.880, .028, .0225), (.940, -.056, -.034), .018, iris=("14240E", "6A9A3A", "D8F0A0"), veil=.2, eye_glow=.5, lip=.0085, low=.980), room=.05,
       fins=[dor(.420, .200, .130, [(0, .6), (.25, 1), (.7, .85), (1, .55)], 12, (18, 50), wear=.5, scallop=.10), ana(.310, .185, .130, wear=.5, scallop=.10), cau(.250, .80, .050, 38, 17, wear=.5, scallop=.08)] + paires(at=(.710, -.088), size=.185, pelv=.52, ptall=.150, py=-.152, wear=.4, scallop=.08),
       matters={"petale": along("C8D8C8", "F0F6EC", "FFFFFF", rough=.4, glow=.28), "coeur": plain("B08A28", "E8C850", "FFF0A0", .4, 0, .5), "tige": along("2E401C", "4E6A2C", "7A9A4A", rough=.6), "feuille": along("1E3414", "3E6426", "7AA04A", rough=.45), "barbe": along("3A4A24", "6A7A42", "A0A870", rough=.5)}, paint=_jardiniere, paint_fin=lambda f, c: nageoire(f, c, "1C2A12", "3E5A28", "6A8A48", "A8C080", .05), extras=lambda f: (_parterre(f), moustache(f, .945, -.050, .034, .070, .0026, .9, .4)))


def _saule(fish, c):
    robe(fish, c, "4A5E58", "A8BAAE", "E0E4D4", rows=26, seed=511, scale=.0012, sheen=.55, line=.50, dark=.35, cheek=("4E625C", "A4B4A8", "C4CCBC", "E0E4D4")); n = noise(c.P, (3, 8, 8), 513, 3); feuilles = np.sin(c.t * 46 + c.y * 90 + 4 * n) * step(.70, .45, c.s); c.col = mix(c.col, c.col * hexa("9AB88E") * 1.35, .5 * step(.2, .8, feuilles)); c.col = c.col * 1.0; et = step(.88, .98, noise(c.P, 150, 515)) * (1 - c.head); c.glow = .10 * step(.5, .2, np.abs(c.s - .5)) + .6 * et; c.col = mix(c.col, hexa("F4FFF0"), et * .8)


def rameau(f, o, d, l, k=9, name="rameau", feuille="saule", w=.0078, side=False):
    """Rameau pleureur : une tige fine et ses feuilles pendantes."""
    d = unit(np.asarray(d, float)); p = f.rng.uniform(0, 6); path = np.array([o + d * l * q * (1 - .35 * q) + np.array([-.55 * l * q * q, -.42 * l * q * q, .035 * l * np.sin(q * 5 + p)]) for q in np.linspace(0, 1, 9)]); f.tube(path, np.array([1, .8, .6, .3]) * .0017, name, 4, side)
    for j in range(k):
        q = .12 + .86 * j / k; i = q * 8; a = path[int(i)] * (1 - i % 1) + path[min(int(i) + 1, 8)] * (i % 1); s = 1 if j % 2 else -1; e = np.array([-.75, -.45, .55 * s]); ll = .040 * (1.1 - .4 * q); f.leaf([a, a + e * ll * .5, a + e * ll], [w * .3, w, w * .05], feuille, (0, .5, .8), side, .2, across=3)


def _chevelure(f):
    r = f.rng.uniform
    for k in range(20):                                                                                                                 # la crinière de saule, tout le long du dos
        t = .74 - .030 * k; o, n = f.spot(t, r(.0, .28), 1 if k % 2 else -1); rameau(f, o - n * .002, n + np.array([-1.1, .25, .25 * (1 if k % 2 else -1)]), r(.17, .30) * (.70 + .5 * np.sin(np.pi * k / 19)), 11)
    for t, a, l in ((.86, 1.9, .14), (.90, 2.2, .16), (.93, 2.4, .12)):                                                                        # et la barbe
        o, n = f.spot(t, a); rameau(f, o, n + np.array([-.3, -1, 0]), l, 6, side=True)


espece("saule", seed=511, fine=.85, **corps(.235, .15, [(0, .165), (.08, .165), (.24, .300), (.44, .445), (.62, .500), (.76, .455), (.87, .340), (.94, .215), (1, .09)], [(0, -.165), (.08, -.165), (.24, -.300), (.44, -.450), (.62, -.500), (.76, -.465), (.87, -.370), (.94, -.260), (1, -.14)], ROND), **tete(.770, .062, -.090, (.892, .018, .0225), (.950, -.034, -.020), .012, iris=("3A5248", "8AB09A", "E4F8E8"), pupil=(.40, .44), veil=.45, veil_col=hexa("E8F4EC"), eye_glow=.6), room=.05,
       fins=[ana(.320, .180, .150, [(0, .7), (.3, 1), (1, .5)], 12, (16, 50), wear=.4, ruffle=.012), cau(.380, .62, .040, 36, 21, wear=.7, ruffle=.028, tears=7)] + paires(at=(.735, -.050), size=.215, pelv=.50, ptall=.150, py=-.114, wear=.5),
       matters={"rameau": along("5A6E54", "8AA07A", "C8D8B4", rough=.5, glow=.05), "saule": along("6E8E6A", "9CB890", "CCDCB8", rough=.4, glow=.22)}, paint=_saule, paint_fin=lambda f, c: (nageoire(f, c, "6A827A", "9CB4A8", "C0D2C4", "F0F8EC", .1), setattr(c, "glow", .10 * c.v)), extras=_chevelure)


# --- Le Registre : le Feuillet, le Grimoire ------------------------------------------------------------------------------------------

def lignes(x, y, pas, seed, haut=.42):
    """Écriture serrée : masque d'encre, `x` le long de la ligne, `y` en travers."""
    k = y / pas; j = np.floor(k); v = k - j - .5; mots = noise(P3(x / pas * .22, j * 7.3), 1, seed, 1) > -.42; trait = np.sin(x / pas * 5.2 + 3 * noise(P3(x / pas * .9, j * 3.1), 1, seed + 1, 2)) * .24 + noise(P3(x / pas * 1.6, j * 5.7), 1, seed + 2, 2) * .16; return step(.13, .05, np.abs(v - trait * haut * 2)) * mots


def _feuillet(fish, c):
    robe(fish, c, "6A5636", "C4AC7C", "E8DCBA", rows=10, seed=521, scale=.0030, sheen=.05, line=9, dark=.85, cheek=("6E5A3A", "BCA474", "D4C296", "E8DCBC")); w = lignes(c.t + .05 * c.tone, c.arc + c.tone * .02, .0145, 523); encre = w * (1 - c.head) * step(.10, .20, c.scale) * step(.03, .06, c.t); c.col = mix(c.col, hexa("2A1A12"), encre * .80); rouge = lignes(c.t, c.arc, .0145, 523) * (c.tone > .90) * (1 - c.head); c.col = mix(c.col, hexa("8A1E14"), rouge * .8)
    tache = step(.30, .42, noise(c.P, (6, 8, 8), 525, 3)); c.col = mix(c.col, hexa("18100C"), tache * .82); coul = step(.36, .5, noise(P3(c.t * 34, c.y * 4), 1, 527, 2)) * step(.65, .3, c.s) * step(.15, .3, noise(c.P, (6, 8, 8), 525, 3)); c.col = mix(c.col, hexa("1E140E"), coul * .6); brule = step(.55, .9, c.free * c.keep) if hasattr(c, "free") else 0; c.rough = c.rough * 0 + .82; c.col = mix(c.col, hexa("5A3C1E"), .30 * step(.30, .0, c.scale) * c.keep)


def _nag_page(fish, c):
    """Nageoires de parchemin : des plis à la place des rayons, et du texte entre les plis."""
    n = c.web; col = ramp(np.clip(.60 + .30 * n - .25 * step(.25, 0, c.v), 0, 1), "7A6240", "C8B07E", "ECDFBC"); L = c.fin["size"]; w = lignes(c.v * L, c.s * .30, .0145, 531 + c.fin["_i"]) * step(.08, .14, c.v) * step(.94, .86, c.v); col = mix(col, hexa("2A1A12"), w * .78); col = col * (1 - .38 * bell(c.ray - 1, .35))[..., None]; col = mix(col, hexa("4A2E16"), .75 * (1 - c.edge)); c.col = col; c.h = .0024 * c.ray + .0004 * n; c.sheen = c.sheen * 0; c.rough = c.rough * 0 + .85


def _pages(f, n=6, t0=.62, t1=.40, l=.10):
    for k in range(n):                                                                                                                  # feuillets libres sur le dos
        t = t0 + (t1 - t0) * k / (n - 1); o, m = f.spot(t, .02, 1 if k % 2 else -1); a = f.rng.uniform(-.25, .25); w = l * f.rng.uniform(.30, .42); f.leaf([o - m * .004 + np.array([-l * (.35 * q + .55 * q * q), l * (q - .25 * q * q), l * a * q]) for q in np.linspace(0, 1, 6)], [w, w, w, w * .96, w * .92, w * .85], "page", (.4 + a, .2, 1), False, .15, across=5)


espece("feuillet", seed=521, fine=.9, **corps(.27, .135, [(0, .155), (.08, .155), (.24, .295), (.44, .450), (.60, .500), (.74, .450), (.86, .325), (.94, .200), (1, .08)], [(0, -.155), (.08, -.155), (.24, -.295), (.44, -.455), (.60, -.500), (.74, -.465), (.86, -.365), (.94, -.245), (1, -.12)], ROND), **tete(.768, .072, -.102, (.892, .018, .0250), (.950, -.024, -.006), .012, iris=("1A120C", "6A4E28", "E0C890"), pupil=(.50, .52), veil=.0, eye_glow=.35), room=.05,
       fins=[dor(.590, .330, .165, [(0, .85), (.1, 1), (.9, .9), (1, .75)], 6, (2, 46), wear=.8, tears=3, scallop=.02, ray=.10), ana(.370, .190, .125, [(0, .9), (.1, 1), (.9, .9), (1, .75)], 5, (12, 48), wear=.8, tears=2, scallop=.02, ray=.10), cau(.260, .66, .042, 38, 9, wear=.9, tears=4, scallop=.02, ray=.08)] + paires(at=(.735, -.060), size=.170, pelv=.52, ptall=.130, py=-.132, wear=.7, scallop=.02, ray=.09),
       matters={"page": lambda f, x, y: (mix(ramp(np.clip(.62 + .3 * noise(P3(x * 5, y * 5), 1, 541, 3), 0, 1), "8A7048", "CDB684", "F0E4C4"), hexa("2A1A12"), .75 * lignes(y, x, .085, 543) * step(.05, .1, x) * step(.95, .9, x) * step(.08, .14, y) * step(.92, .86, y)), .85, 0.0, .03)}, paint=_feuillet, paint_fin=_nag_page, extras=_pages)


RUNES = [(.590, .010, .052), (.420, .030, .034), (.300, .015, .024)]


def _grimoire(fish, c):
    n = noise(c.P, (6, 8, 8), 551, 4); fine = noise(c.P, 60, 552, 3); a, gap, who = cellules(c.P, (52, 62, 62), 553); cuir = ramp(np.clip(.42 + .30 * n + .18 * (who - .5) + .12 * fine - .3 * step(.30, 0, c.s), 0, 1), "14060A", "4A1A18", "7E3A2C", "A8644A"); cuir = cuir * (1 - .35 * step(.10, .02, gap))[..., None]; use = step(.25, .6, noise(c.P, (8, 11, 11), 555, 3)); cuir = mix(cuir, hexa("8A6248"), use * .4); g = np.zeros_like(c.t)
    for x, y, r in RUNES:                                                                                                               # sceaux gravés à chaud
        X, Y = (c.t - x) / r, (c.y - y) / r; q = np.hypot(X, Y); th = np.arctan2(Y, X); s = np.maximum(step(.07, .03, np.abs(q - 1)), step(.06, .025, np.abs(q - .80))); e = 9.0
        for k in range(5):
            p, o = 2 * np.pi * k * 2 / 5 + 1.571, 2 * np.pi * (k * 2 + 2) / 5 + 1.571; e = np.minimum(e, polyline(X, Y, [(.8 * np.cos(p), .8 * np.sin(p)), (.8 * np.cos(o), .8 * np.sin(o))])[0])
        s = np.maximum(s, step(.055, .02, e)); s = np.maximum(s, step(.12, .08, np.hypot(X * .7, Y * 1.3)) * (q < .3)); s = np.maximum(s, step(.3, .7, np.sin(th * 24)) * step(.045, .02, np.abs(q - .90))); g = np.maximum(g, s)
    filet = np.maximum(bell(c.s - .13, .009), bell(c.s - .80, .009)) * step(.08, .10, c.t) * step(.735, .725, c.t); orn = np.maximum(g, filet); dore = ramp(np.clip(.55 + .4 * fine, 0, 1), "6A4414", "C8923A", "F8D888"); col = mix(cuir, dore, orn * .92)
    dosr = step(.075, .055, c.s) * (1 - c.head); nerv = bell(((c.t * 9) % 1 - .5) / .20, 1) * dosr; col = mix(col, cuir * 1.25, nerv); hd = c.head[..., None]; ck = ramp(np.clip(.45 + .3 * n + .15 * fine, 0, 1), "1C0A0A", "4E201A", "8A4A36", "B88060"); col = col * (1 - hd) + ck * hd; tr = step(-.034, -.028, c.gill) * step(-.002, -.007, c.gill) * step(.20, .28, c.s) * step(.90, .82, c.s)      # la tranche des pages, dans l'ouïe
    pg = ramp(np.clip(.5 + .5 * np.sin(c.t * 2600 + 3 * fine), 0, 1), "8A7048", "E8D8B0"); col = mix(col, pg, tr * .95); col = col * (1 - .7 * bell(c.gill + .003, .004))[..., None]; c.col = np.clip(col, 0, 1.1); c.n, c.fine = n, fine; sombre_oeil(c)
    c.h = .0012 * step(.02, .12, gap) + .0005 * fine - .0016 * g + .0022 * nerv + .0010 * filet; c.glow = .42 * g * step(-.3, .4, n + .3); c.sheen = .65 * orn; c.rough = np.clip(.52 - .22 * orn + .3 * tr + .05 * fine, 0, 1); lips(fish, c, "5A2A20", .7)


def _ferrures(f):
    for t, a in ((.10, .35), (.10, 2.6), (.66, .28), (.66, 2.75)):                                                                               # coins et fermoirs de laiton
        o, n = f.spot(t, a); f.disc(o + n * .003, n, .026, .0045, "laiton", 8, True); f.lump(o + n * .008, .0095, "laiton", True, rows=6, cols=9)
    for a in (1.05, 1.85):
        p = [f.spot(t, a) for t in np.linspace(.64, .80, 7)]; f.leaf([o + n * (.011 + .004 * np.sin(np.pi * i / 6)) for i, (o, n) in enumerate(p)], [.0085] * 7, "laiton", p[3][1], True, .05); o, n = p[-1]; f.lump(o + n * .012, .013, "laiton", True, (1.1, 1, .7), 7, 10)
    o, n = f.spot(.12, .05); f.leaf(smooth_path([o, o + (-.05, .025, .01), o + (-.13, .005, -.015), o + (-.22, -.035, .012), o + (-.30, -.03, -.01), o + (-.37, -.07, .01)], 4), [.0100, .0110, .0110, .0105, .0120, .0125], "signet", (0, .5, 1), False, .1)      # le signet
    for k in range(5):
        o, n = f.spot(.16 + .115 * k, 0); f.scute(.16 + .115 * k, 0, .016, .020, .008, "laiton")


espece("grimoire", seed=551, **corps(.37, .25, [(0, .155), (.08, .160), (.20, .290), (.36, .430), (.52, .490), (.68, .480), (.80, .405), (.90, .285), (.96, .185), (1, .09)], [(0, -.155), (.08, -.160), (.20, -.285), (.36, -.425), (.52, -.480), (.68, -.480), (.80, -.430), (.90, -.340), (.96, -.260), (1, -.17)], ROND), **tete(.735, .092, -.130, (.870, .044, .0220), (.892, -.048, -.016), .036, iris=("4A1408", "D8661C", "FFD070"), pupil=(.16, .60), eye_glow=1.0, brow=.75, lip=.0095, lift=.0130, low=1.002), room=.05,
       fins=[dor(.590, .200, .140, [(0, .75), (.15, 1), (.5, .92), (1, .6)], 14, (4, 52), wear=.6, tears=4, scallop=.10, spiny=.6, ray=.12), ana(.340, .170, .125, rays=8, wear=.6, scallop=.08, ray=.12), cau(.230, .86, .058, 38, 15, wear=.6, tears=4, scallop=.08, ray=.11)] + paires(at=(.695, -.085), size=.190, pelv=.50, ptall=.145, py=-.176, wear=.5, scallop=.08, ray=.12, knob=(.032, .022, .018)),
       matters={"laiton": plain("4A3010", "A87C30", "E8C468", .28, .75), "signet": along("5A0E10", "9A1E1C", "D84A34", rough=.45)}, paint=_grimoire, paint_fin=lambda f, c: (nageoire(f, c, "14070A", "4A1C18", "743428", "B88050", .2), setattr(c, "glow", .16 * step(.65, .98, c.v))),
       paint_mouth=lambda f, x, y: (ramp(np.clip(.5 + .5 * np.sin(y * 150 + 2 * noise(P3(x * 5, y * 5), 1, 561, 2)), 0, 1), "6A5230", "E4D4AC") * (.30 + .75 * x)[..., None], .85, 0.0, .05), extras=lambda f: (_ferrures(f), _crocs(9, .905, .0130, 3, True, .0026)(f)))


# --- Le Péage : l'Obole, la Balance ---------------------------------------------------------------------------------------------------------

def pieces(c, rows, seed):
    """Écailles en pièces de monnaie : pose couleur, relief et éclat sur le corps."""
    h, rad, tone, free = scales(c, rows, seed, 1.0, .04); n = noise(c.P, (6, 8, 8), seed + 1, 4); fine = noise(c.P, 60, seed + 2, 3); val = np.clip(.42 + .55 * (tone - .5) + .16 * n + .12 * fine, 0, 1); or_ = ramp(val, "2E1E08", "765820", "B0903E", "E4CC84"); cu = ramp(val, "20120A", "583420", "8E6244", "C09A78"); ar = ramp(val, "24262A", "6E7274", "A8ACA8", "E4E6DC"); col = np.where((tone > .60)[..., None], or_, np.where((tone > .18)[..., None], cu, ar))
    ring = step(.05, .02, np.abs(rad - .74)); face = np.maximum(step(.05, .02, np.abs(rad - .40)) * (tone > .35), step(.20, .15, rad)); col = mix(col, col * .35, np.maximum(ring, face * .8) * .8); vert = step(.18, .5, n + .4 * fine) * (tone < .75); col = mix(col, hexa("3E7866"), vert * .7); col = col * (1 - .60 * step(.30, .0, h))[..., None]; return col, h + .30 * ring + .22 * face, tone, vert, n, fine


def _obole(fish, c):
    col, h, tone, vert, n, fine = pieces(c, 11, 571); hd = c.head[..., None]; ck = ramp(np.clip(.44 + .3 * n + .14 * fine - .2 * step(.3, 0, c.s), 0, 1), "1E1008", "5A3418", "9A6A34", "CCA060"); mart = noise(c.P, 34, 575, 2); ck = ck * (1 + .14 * mart)[..., None]; col = col * (1 - hd) + ck * hd; keep = (1 - c.head) * step(0, .04, c.t); fente = step(.0050, .0030, np.abs(c.y - .098)) * step(.030, .026, np.abs(c.t - .690)) * 0
    c.col = np.clip(col * (1 - .30 * step(.22, .0, c.s))[..., None], 0, 1.1); c.fine = fine; sombre_oeil(c); c.h = .0030 * h * keep + c.head * .0010 * mart + .0003 * fine; c.sheen = np.clip(.75 * keep * (1 - vert) + .40 * c.head, 0, 1); c.rough = np.clip(.30 + .35 * vert + .08 * fine + .08 * c.head, .1, 1); c.col = c.col * (1 - .60 * bell(c.gill + .005, .007))[..., None]; lips(fish, c, "8A5A30", .8); c.glow = .03 * keep


def _tresor_obole(f):
    r = f.rng.uniform
    for k in range(9):                                                                                                                     # pièces qui se détachent du ventre
        t = .30 + .05 * k; o, n = f.spot(t, 2.5 + r(-.3, .3), 1 if k % 2 else -1); f.disc(o + n * .003, unit(n + r(-.5, .5, 3)), r(.015, .021), .0024, "obole", 14, False, r(0, 6))
    f.disc((1.002, -.026, 0), (.25, .2, 1), .0210, .0030, "obole", 16)                                                                                        # l'obole entre les lèvres
    for t, l in ((.63, .13), (.50, .16)):
        o, n = f.spot(t, 2.9); path = smooth_path([o, o + (-.02, -.05, .006), o + (-.06, -l * .8, -.004), o + (-.11, -l, .006)], 6)
        for q in range(0, len(path) - 1, 1):
            d = path[q + 1] - path[q]; m = (path[q] + path[q + 1]) / 2; f.tube([m + unit(d) * .0058 * np.cos(a) + (np.array([0, 0, 1]) if q % 2 else unit(np.cross(d, (0, 0, 1)))) * .0034 * np.sin(a) for a in np.linspace(0, 6.283, 8)], .0012, "laiton", 4)
        f.disc(path[-1] + (0, -.016, 0), (.3, 0, 1), .0165, .0024, "obole", 14)


espece("obole", seed=571, **corps(.42, .145, [(0, .115), (.07, .120), (.20, .265), (.36, .430), (.52, .500), (.66, .480), (.78, .385), (.88, .255), (.95, .140), (1, .05)], [(0, -.115), (.07, -.120), (.20, -.260), (.36, -.420), (.52, -.490), (.68, -.475), (.80, -.390), (.90, -.270), (.96, -.190), (1, -.12)], ROND), **tete(.765, .108, -.150, (.888, .026, .0270), (.952, -.040, -.018), .016, iris=("2A1804", "C08A28", "FFE48A"), pupil=(.30, .50), eye_glow=.6, lip=.0085, lift=.0085), room=.05,
       fins=[dor(.660, .300, .140, [(0, .5), (.2, 1), (.6, .8), (1, .5)], 13, (0, 48), wear=.4, scallop=.12, ray=.13), ana(.420, .180, .130, wear=.4, scallop=.12, ray=.13), cau(.230, .58, .048, 38, 17, wear=.5, scallop=.10, ray=.12)] + paires(at=(.735, -.090), size=.170, pelv=.58, ptall=.130, py=-.200, wear=.3, scallop=.10, ray=.13),
       matters={"obole": obole, "laiton": plain("4A3010", "A87C30", "E8C468", .28, .75)}, paint=_obole, paint_fin=lambda f, c: (nageoire(f, c, "241408", "6A4420", "9A6C34", "D8AC64", .05), setattr(c, "sheen", .45 + .2 * c.ray)), extras=_tresor_obole)


def _balance(fish, c):
    peau_nue(fish, c, "160D06", "4A3018", "8A6838", 581, "1A0E06", .44, .8, (6, 7, 7)); verr = step(.30, .62, noise(c.P, 24, 583, 2)); c.col = mix(c.col, c.col * 1.5 + .03, verr * .5); c.h = c.h + .0034 * verr; q = np.hypot((c.t - .480) / .240, (c.y + .115) / .120) + .05 * c.n; ventre = step(1.02, .88, q); col, h, tone, vert, n, fine = pieces(c, 9, 585); c.col = mix(c.col, col * 1.05, ventre * .95); c.h = c.h * (1 - ventre) + ventre * .0036 * h; c.sheen = np.maximum(c.sheen * (1 - ventre), ventre * .75 * (1 - vert)); c.rough = c.rough * (1 - ventre) + ventre * (.28 + .3 * vert); c.glow = .16 * ventre * (tone > .6); c.col = mix(c.col, hexa("2A1408"), .7 * bell(q - 1.03, .05))      # le ventre plein d'or se voit à travers la peau


def _plateaux(f):
    o, n = f.spot(.800, .0); mat = smooth_path([o - n * .008, o + (.010, .080, 0), o + (.050, .145, 0), o + (.110, .165, 0)], 6); f.tube(mat, np.array([.0110, .0075, .0060, .0052]), "peau", 8); tete_ = mat[-1]; f.lump(tete_, .0125, "laiton", False, rows=8, cols=11)
    for s, dy in ((1, -.016), (-1, .012)):                                                                                                    # le fléau penche du côté des morts
        bout = tete_ + np.array([.006, dy, .105 * s]); f.tube([tete_, (tete_ + bout) / 2 + (0, .008, 0), bout], np.array([.0050, .0040, .0034]), "laiton", 7); plat = bout + np.array([0, -.105, 0])
        for a in (0, 2.09, 4.19):
            f.tube([bout, plat + np.array([np.cos(a), 0, np.sin(a)]) * .034], .0011, "laiton", 4)
        r = np.linspace(0, 1, 5); ang = np.linspace(0, 2 * np.pi, 15); from sculpture import lattice
        for face in (1, -1):
            q = np.array([plat + np.array([np.cos(a) * .036 * x, -.012 * (1 - x * x) + .0012 * face, np.sin(a) * .036 * x]) for x in r for a in ang]); f.add(q, np.tile([0, face, 0], (len(q), 1)), f.swatch("laiton", r.repeat(15), np.tile(ang / 6.3, 5)), lattice(5, 15))
        if s > 0:
            f.lump(plat + (0, .006, 0), .0190, "ame", False, (1, 1.05, 1), 9, 13)
        else:
            for k in range(5):
                f.disc(plat + (f.rng.uniform(-.014, .014), -.004 + .0052 * k, f.rng.uniform(-.014, .014)), unit(np.array([f.rng.uniform(-.3, .3), 1, f.rng.uniform(-.3, .3)])), .0145, .0022, "obole", 12, False, k)


espece("balance", seed=581, **corps(.42, .33, [(0, .110), (.08, .115), (.20, .225), (.36, .380), (.52, .470), (.68, .490), (.80, .440), (.90, .330), (.96, .230), (1, .12)], [(0, -.110), (.08, -.120), (.20, -.290), (.36, -.470), (.52, -.540), (.68, -.520), (.80, -.450), (.90, -.370), (.96, -.300), (1, -.22)], ROND), **tete(.720, .098, -.120, (.850, .078, .0180), (.842, -.040, .012), .070, iris=("2A1A04", "D89A24", "FFE488"), pupil=(.36, .42), veil=.2, eye_glow=.9, brow=.6, lip=.0095, lift=.0040, low=1.008, m=dict(sag=.012, throat=(.08, .030, .7))), room=.05,
       fins=[dor(.420, .200, .130, rays=9, wear=.9, tears=3), ana(.260, .140, .110, rays=7, wear=.9), cau(.220, .92, .046, 40, 13, wear=.9, tears=4)] + paires(at=(.640, -.060), size=.180, pelv=.64, ptall=.09, py=-.21, wear=.8, knob=(.034, .024, .020))[:1],
       matters={"laiton": plain("4A3010", "A87C30", "E8C468", .28, .75), "obole": obole, "ame": plain("8AC8D8", "D0F4F4", "FFFFFF", .2, 0, 1.0, 2.5), "peau": along("1E1208", "4A3018", "8A6838", rough=.45)}, paint=_balance, paint_fin=lambda f, c: nageoire(f, c, "150C06", "3E2814", "644624", "9A7844", .3), extras=lambda f: (_plateaux(f), _crocs(12, .862, .0240, 3, True, .0034)(f)))


# --- Les Cloches : le Grelot -----------------------------------------------------------------------------------------------------------------

def _grelot(fish, c):
    n = noise(c.P, (6, 8, 8), 601, 4); fine = noise(c.P, 60, 602, 3); h, rad, tone, free = scales(c, 9, 603, 1.0, .06); keep = (1 - c.head) * step(0, .05, c.t); green = np.clip(step(-.05, .5, n + .35 * (c.s - .4) + .5 * (tone - .5)), 0, 1); br = ramp(np.clip(.44 + .34 * n + .30 * (tone - .5) + .20 * h + .10 * fine, 0, 1), "1C1209", "523616", "9A7030", "DCB25C"); pa = ramp(np.clip(.5 + .5 * fine + .2 * (tone - .5), 0, 1), "1A403A", "42806E", "8EBCA6"); col = mix(br, pa, green * .85); col = col * (1 - .60 * step(.32, 0, h) * keep)[..., None]
    mid = bell(rad - .30, .06) * keep; col = mix(col, col * .4, mid * .7); q, at = polyline(c.t, c.y, smooth_path([(.700, .080), (.688, .02), (.690, -.05), (.712, -.115)], 6)); fente = step(.0065, .0045, q); trous = np.maximum(step(1.0, .8, np.hypot(c.t - .700, c.y - .086) / .0125), step(1.0, .8, np.hypot(c.t - .712, c.y + .122) / .0125)); noir = np.maximum(fente, trous); col = mix(col, hexa("060A08"), noir * .96); rebord = bell(q - .0105, .0032); col = mix(col, hexa("E0B860"), rebord * .5)      # la fente du grelot lui sert d'ouïe
    c.col = np.clip(col, 0, 1.1); c.fine = fine; sombre_oeil(c); c.h = .0034 * h * keep + .0004 * fine - .0050 * noir + .0020 * rebord - .0010 * mid; c.glow = .55 * noir * step(.0035, .001, q) + .06 * bell(q, .02); c.sheen = np.clip(.80 * (1 - green) * (1 - noir), 0, 1); c.rough = np.clip(.32 + .40 * green + .06 * fine, .1, 1); lips(fish, c, "6A5030", .7)


def grelot(f, at, r, both=False):
    """Petit grelot de bronze, avec son anneau et sa fente."""
    at = np.asarray(at, float); f.lump(at, r, "bronze", both, (1, .96, 1), 9, 13); f.tube([at + np.array([np.cos(a), np.sin(a) + 1.25, 0]) * r * .34 + (0, r * .55, 0) for a in np.linspace(0, 2 * np.pi, 9)], r * .10, "bronze", 5, both); f.tube([at + np.array([np.sin(a) * .2, -np.cos(a), np.sin(a)]) * r * 1.012 for a in np.linspace(-1.1, 1.1, 9)], r * .10, "noir", 4, both); f.tube([at + np.array([np.cos(a), 0, np.sin(a)]) * r * 1.02 for a in np.linspace(0, 2 * np.pi, 15)], r * .075, "bronze", 4, both)


def _clochettes(f):
    r = f.rng.uniform
    for k, (t, a, l) in enumerate(((.62, 2.75, .070), (.52, 2.80, .095), (.42, 2.75, .080), (.33, 2.70, .060), (.935, 2.3, .060), (.905, 2.5, .085))):       # grelots pendus au ventre et au menton
        o, n = f.spot(t, a); e = o + np.array([-.012, -l, .010]); f.tube([o, (o + e) / 2 + (.004, 0, .004), e], np.array([.0016, .0013, .0011]), "corde", 4, True); grelot(f, e + (0, -.012, 0), .0135 * r(.85, 1.15), True)
    o, n = f.spot(.80, 0); p = smooth_path([o - n * .004, o + (.012, .055, 0), o + (.050, .090, 0), o + (.085, .072, 0)], 5); f.tube(p, np.array([.0050, .0036, .0030, .0024]), "bronze", 6); grelot(f, p[-1] + (.004, -.024, 0), .0200)


espece("grelot", seed=601, **corps(.44, .33, [(0, .100), (.08, .105), (.18, .220), (.32, .385), (.48, .480), (.64, .495), (.78, .430), (.88, .320), (.95, .205), (1, .10)], [(0, -.100), (.08, -.105), (.18, -.215), (.32, -.375), (.48, -.475), (.64, -.500), (.78, -.450), (.88, -.350), (.95, -.250), (1, -.15)], ROND), eye=(.868, .040, .0300), eye_in=.50, iris=("0A2A24", "2F8C76", "B8F4DC"), pupil=(.18, .60), eye_glow=.9, orbit=.28, nostrils=[(.930, .034, .0045)], mouth=dict(corner=(.945, -.062), tip=(.990, -.034), low=(.984, -.056), lip=.0090, round=5.0, throat=(.04, .012, .5)), gill=dict(at=.700, high=.10, low=-.13, lift=.0040, lean=.03, bulge=.02, ridge=0, cheek=[(.84, .05), (.82, 0), (.84, -.06)]), room=.05,
       fins=[dor(.560, .280, .130, [(0, .6), (.25, 1), (.7, .8), (1, .5)], 11, (8, 48), wear=.7, tears=3, scallop=.10), ana(.340, .180, .115, wear=.7, scallop=.10), cau(.230, .72, .042, 40, 17, wear=.7, tears=4, scallop=.08)] + paires(at=(.640, -.070), size=.170, pelv=.55, ptall=.09, py=-.2, wear=.6)[:1],
       matters={"bronze": plain("24170A", "7A5828", "D0A858", .32, .8), "corde": plain("3A2E1C", "6E5A38", "A08A5C", .85, 0, 0, 12), "noir": plain("040605", "0A0E0C", "121816", .6)}, paint=_grelot, paint_fin=lambda f, c: (nageoire(f, c, "12201C", "2E4E44", "527A6C", "90B4A2", 0), setattr(c, "glow", .08 * c.v)), extras=_clochettes)


# --- Le Miroir : le Reflet, le Sans-Tain ------------------------------------------------------------------------------------------------------

def _capuche(x, y):
    """Silhouette encapuchonnée, dans un repère d'environ 1."""
    return np.maximum(step(1.05, .92, np.hypot(x / .30, (y - .52) / .40)), step(1.03, .96, np.abs(x) / (.26 + .34 * np.clip(.55 - y, 0, 1.6))) * (y < .5) * step(-1.05, -1.0, y))


def ciel(c, seed):
    """Ce que voit une peau de miroir : un ciel d'eau pâle, une rive sombre, des lueurs."""
    n = noise(c.P, (4, 7, 5), seed, 4); k = c.s + .10 * n + .03 * np.sin(c.t * 22 + 3 * n); return ramp(k, "3A444E", "8A98A6", "E4ECF2", "F8FCFF", "8E9CA8", "2A323A", "4A5660", "A8B6C2", "DCE6EE"), n


def _reflet(fish, c):
    col, n = ciel(c, 611); fine = noise(c.P, 60, 612, 2); h, rad, tone, free = scales(c, 30, 613, 1.0, .03); keep = (1 - c.head) * step(0, .04, c.t); col = col * (1 + (.10 * (tone - .5) - .12 * step(.3, 0, h)) * keep)[..., None]
    for x, y, r, k in ((.560, .000, .070, .85), (.420, -.006, .048, .6), (.300, -.004, .034, .45), (.665, -.004, .040, .5)):                                           # des gens s'y reflètent, qui ne sont pas là
        X, Y = (c.t - x + .0022 * np.sin(c.y * 150)) / r, (c.y - y) / r; m = _capuche(X, Y); col = mix(col, hexa("0C0E12"), m * k); f = step(1.0, .75, np.hypot(X / .15, (Y - .50) / .21)); col = mix(col, hexa("E8E4DA"), f * k * .9); col = mix(col, hexa("0A0A0C"), f * k * np.maximum(step(1, .6, np.hypot((np.abs(X) - .065) / .035, (Y - .54) / .045)), step(1, .6, np.hypot(X / .05, (Y - .40) / .035))))
    c.col = np.clip(col, 0, 1.1); c.col = c.col * (1 - .55 * bell(c.gill + .004, .005) - .12 * bell(c.cheek - .012, .010) * c.head)[..., None]; c.fine = fine; sombre_oeil(c, .7); c.h = .0004 * h * keep + .0001 * fine; c.sheen = c.t * 0 + .95; c.rough = np.clip(.07 + .04 * fine, .04, 1); c.glow = .05 + c.t * 0; lips(fish, c, "6A7480", .7)


def _nag_verre(fish, c):
    nageoire(fish, c, "3A4652", "768492", "A6B4C2", "E8F4FC", 0, None, .05); c.sheen = .4 + .3 * c.ray; c.rough = c.rough * 0 + .10; c.glow = .08 + .16 * (1 - c.edge)


espece("reflet", seed=611, fine=.85, **corps(.27, .135, [(0, .130), (.08, .130), (.24, .290), (.44, .455), (.60, .500), (.74, .445), (.86, .315), (.94, .190), (1, .07)], [(0, -.130), (.08, -.130), (.24, -.290), (.44, -.455), (.60, -.500), (.74, -.455), (.86, -.345), (.94, -.230), (1, -.11)], ROND), **tete(.775, .072, -.100, (.896, .014, .0260), (.956, -.024, -.006), .011, iris=("0A0C10", "3A444E", "E8F2FA"), pupil=(.62, .64), ring=1.4, veil=.0, eye_glow=.4, lift=.0040),
       fins=[dor(.610, .470, .170, [(0, .8), (.12, 1), (.45, .55), (1, .25)], 11, (6, 40), wear=.1, tears=1), dor(.440, .120, .060, [(0, .6), (.2, 1), (1, .5)], 22, (30, 56), wear=.1, cols=26), ana(.440, .120, .070, [(0, 1), (.15, .8), (1, .4)], 22, (26, 54), wear=.1, cols=26), cau(.270, .34, .030, 42, 19, wear=.15)] + paires(at=(.740, -.045), size=.190, pelv=.56, ptall=.100, py=-.130, wear=.1),
       paint=_reflet, paint_fin=_nag_verre)


def _eclats(c):
    return cellules(np.stack([c[0] * 1.0, c[1], c[2] * .35], -1), (9.5, 11.5, 6), 621)


def _sculpt_sans_tain(fish, t, y, z, d):
    a, gap, who = _eclats((t, y, z)); on = step(.03, .10, t) * step(.80, .74, t); return d - (.0060 * (who - .35) * step(.03, .10, gap) - .0075 * step(.075, .02, gap)) * on * step(.05, .3, z / np.maximum(fish.wid(t), .01))


def _sans_tain(fish, c):
    a, gap, who = _eclats((c.t, c.y, np.abs(c.z))); on = step(.03, .10, c.t) * step(.80, .74, c.t); k = (who * 997).astype(int); dec = Skin2(c, (chance(k, 0, 1) - .5) * .5); col, n = ciel(dec, 623); fine = noise(c.P, 60, 624, 2); col = col * (.55 + .75 * chance(k, 0, 3))[..., None]; joint = step(.085, .03, gap) * on; tain = (chance(k, 0, 5) > .70) * on * step(.05, .12, gap)       # ici le tain est parti : derrière, il y a quelqu'un
    X, Y = (c.t - .555) / .105, (c.y + .004) / .105; ombre = _capuche(X, Y); nuit = ramp(np.clip(.4 + .3 * n + .3 * noise(c.P, 20, 626, 3), 0, 1), "05070A", "141A22", "2A3440"); f = step(1.0, .75, np.hypot(X / .16, (Y - .50) / .22)); yeux = step(1, .6, np.hypot((np.abs(X) - .070) / .040, (Y - .54) / .050)); fond = mix(nuit, hexa("020304"), ombre * .8); fond = mix(fond, hexa("D8D4CC"), f * .9); fond = mix(fond, hexa("000000"), f * yeux); col = mix(col, fond, tain); col = mix(col, fond * .8, step(.62, .75, who) * ombre * on * .6)
    col = mix(col, hexa("020304"), joint * .95); tr = bell(gap - .105, .022) * on; col = mix(col, hexa("DDF0FF"), tr * .75); hd = 1 - on; ck = ramp(np.clip(.5 + .35 * n + .1 * fine, 0, 1), "0C1016", "2E3844", "6E7C8A", "B4C2CE"); col = col * (1 - hd[..., None]) + ck * hd[..., None]; c.col = np.clip(col, 0, 1.1); c.fine = fine; c.col = c.col * (1 - .55 * bell(c.gill + .004, .006))[..., None]; sombre_oeil(c, .7); c.glow = .30 * joint * step(.35, .7, noise(c.P, 7, 628, 2) + .5) + .14 * tr + .20 * tain * f * (1 - yeux); c.h = .0001 * fine; c.sheen = np.clip(.95 * on * (1 - joint) * (1 - tain) + .55 * hd, 0, 1); c.rough = np.clip(.06 + .5 * joint + .22 * hd, .04, 1); lips(fish, c, "4A5662", .7)


class Skin2:
    """Même peau, lue d'un peu plus loin (chaque éclat reflète autre chose)."""

    def __init__(self, c, dx):
        self.P, self.t, self.s = c.P + np.stack([dx, dx * .4, dx * .3], -1).astype(F), c.t + dx, np.clip(c.s + dx * .55, 0, 1)


def _tessons(f):
    r = f.rng.uniform
    for k in range(17):                                                                                                                          # éclats plantés dans le dos
        t = .16 + .034 * k; o, n = f.spot(t, r(0, .22), 1 if k % 2 else -1); f.crystal(o - n * .008, n + np.array([-.7, .1, 0]) + r(-.18, .18, 3), r(.035, .070) * (.7 + .5 * np.sin(np.pi * k / 16)), r(.0060, .0100), "verre", 3, False, .55)
    for k in range(8):                                                                                                                          # et d'autres qui le suivent
        t = r(.02, .60); o, n = f.spot(max(t, .05), r(.4, 2.6), 1 if k % 2 else -1); f.crystal(o + n * r(.030, .075) + (-.06, 0, 0), r(-1, 1, 3), r(.014, .030), r(.0050, .0085), "verre", 3, False, .5)


espece("sans_tain", seed=621, **corps(.34, .18, [(0, .130), (.08, .135), (.22, .290), (.40, .445), (.56, .500), (.70, .465), (.81, .375), (.90, .260), (.96, .165), (1, .08)], [(0, -.130), (.08, -.135), (.22, -.290), (.40, -.440), (.56, -.490), (.70, -.470), (.81, -.405), (.90, -.310), (.96, -.230), (1, -.15)], ROND), **tete(.760, .086, -.118, (.878, .032, .0220), (.888, -.040, -.008), .032, iris=("0A0E14", "8AA0B4", "F4FAFF"), pupil=(.16, .60), eye_glow=1.0, brow=.6, low=1.002), room=.07, adapt=.5, cell=.0062, sculpt=_sculpt_sans_tain,
       fins=[dor(.300, .130, .105, rays=8, wear=.2, scallop=.45, spiny=1.1), ana(.340, .160, .150, [(0, .8), (.2, 1), (.6, .65), (1, .4)], 9, (8, 46), wear=.2, scallop=.42, spiny=1.1), cau(.290, .40, .042, 42, 15, wear=.3, scallop=.35, spiny=1.1)] + paires(at=(.730, -.064), size=.205, pelv=.55, ptall=.140, py=-.162, wear=.2, scallop=.40, spiny=1.1),
       matters={"verre": plain("5A6C7C", "B4C8D8", "F8FEFF", .05, .7, .12, 3)}, paint=_sans_tain, paint_fin=_nag_verre, extras=lambda f: (_tessons(f), _crocs(11, .902, .0135, 3, True, .0024)(f)))


# --- Les Fils : l'Hameçonné, la Marionnette -----------------------------------------------------------------------------------------------------

def _hameconne(fish, c):
    robe(fish, c, "2A3034", "868A86", "C8C4B8", rows=26, seed=631, scale=.0011, sheen=.42, line=.48, dark=.4, cheek=("30363A", "7E827E", "A4A298", "C6C2B4"), bare=((.60, .020, .020), (.30, .012, .016), (.44, -.030, .013))); cotes = np.sin((c.t + .25 * np.abs(c.y)) * 190) * step(.20, .30, c.t) * step(.72, .66, c.t) * step(.35, .5, c.s) * step(.92, .8, c.s); c.col = c.col * (1 - .20 * step(.2, .8, cotes))[..., None]; c.h = c.h + .0018 * cotes      # si maigre qu'on compte ses côtes
    for t, a, s, _ in PIQUES:
        o, n = fish.spot(t, a); r = np.hypot(c.t - o[0], c.y - o[1]); c.col = mix(c.col, hexa("5E1410"), .85 * bell(r, .0075)); c.col = mix(c.col, hexa("8A3A24"), .5 * step(.0035, .001, np.abs(c.t - o[0])) * step(0, .004, o[1] - c.y) * step(.035, .01, o[1] - c.y)); c.h = c.h - .0020 * bell(r, .004)
    scar(c, (.52, .040), (.60, -.030), .0060, 9); scar(c, (.18, .025), (.24, -.020), .0050)


PIQUES = [(.70, .30, 1, .050), (.64, .75, -1, .040), (.57, .22, 1, .054), (.52, 1.10, 1, .038), (.46, .40, -1, .046), (.40, .85, 1, .040), (.34, .25, 1, .050), (.29, .95, -1, .036), (.23, .35, -1, .042), (.16, .60, 1, .034), (.80, .35, -1, .040), (.74, 1.30, 1, .034), (.61, 1.60, 1, .036), (.38, 1.45, -1, .034), (.86, .20, 1, .036)]


def _lignes(f):
    r = f.rng.uniform
    for t, a, side, s in PIQUES:                                                                                                                  # hameçons plantés partout, et leurs fils tendus vers le haut
        o, n = f.spot(t, a, side); u = unit(n + np.array([-.25, .35, 0])); w = unit(np.cross(u, (0, 0, 1) if abs(u[2]) < .8 else (1, 0, 0))); q = np.linspace(-.35, np.pi * .95, 11); courbe = [o + u * (s * .28 * np.sin(x)) + w * (s * .30 * (1 - np.cos(x))) - w * s * .02 for x in q]; tige = [courbe[-1] + u * s * k for k in (.25, .55, .85)]; f.tube(courbe + tige, np.array([.35, .9, 1, 1, 1, 1]) * s * .050, "rouille" if r() < .6 else "acier", 6); e = tige[-1]; l = r(.16, .34); f.tube([e + np.array([-.55 * l * k * k, l * (k - .25 * k * k), .10 * l * k * side]) + np.array([0, 0, .006 * np.sin(k * 8)]) for k in np.linspace(0, 1, 9)], .0008, "fil", 3)
    f.hook((.955, -.022, .028), .055, .20); f.hook((.930, -.040, -.030), .046, .16); f.hook((.975, -.012, -.018), .040, .18)


espece("hameconne", seed=631, fine=.85, **corps(.215, .125, [(0, .175), (.08, .170), (.24, .310), (.44, .440), (.60, .490), (.74, .465), (.85, .380), (.93, .260), (1, .11)], [(0, -.175), (.08, -.165), (.24, -.270), (.44, -.370), (.60, -.420), (.74, -.440), (.85, -.400), (.93, -.310), (1, -.17)], ROND), **tete(.745, .056, -.078, (.884, .024, .0200), (.886, -.030, .000), .028, iris=("3A3A38", "9A9A90", "E8E8DC"), pupil=(.30, .32), veil=.90, veil_col=hexa("D8DCD4"), eye_glow=.5, brow=.35, low=1.004, lip=.0055), room=.05,
       fins=[dor(.600, .420, .125, wear=1, tears=5), dor(.260, .150, .085, rays=9, wear=1, tears=3), ana(.290, .160, .095, wear=1, tears=4), cau(.230, .46, .038, 37, wear=1, tears=9)] + paires(at=(.715, -.042), size=.140, pelv=.50, ptall=.100, py=-.090, wear=1, tears=4),
       matters={"acier": plain("2A2E32", "6A7278", "C0C8CC", .28, .8)}, paint=_hameconne, paint_fin=lambda f, c: nageoire(f, c, "2E2E2C", "5A5852", "86827A", "B4B0A4", .6), extras=lambda f: (_lignes(f), _crocs(9, .900, .0100, 3, True, .0018)(f)))


JOINTS = (.165, .300, .440, .590)


def _sculpt_pantin(fish, t, y, z, d):
    for x in JOINTS:                                                                                                                            # corps en rondins articulés
        j = x + .10 * (y / .16) ** 2 * .16; d = d + .0170 * bell(t - j, .0060) - .0035 * bell(np.abs(t - j) - .013, .006)
    q, at = polyline(t, y, [(.905, -.030), (.880, -.058), (.872, -.105)]); return d + .0065 * bell(q, .0030) * step(.05, .3, z / np.maximum(fish.wid(t), .01))      # charnière de la mâchoire


def _marionnette(fish, c):
    j = c.t - .016 * (c.y / .16) ** 2; seg = sum((j > x).astype(F) for x in JOINTS); n = noise(c.P + seg[..., None] * 3.1, (3, 8, 8), 641, 3); fine = noise(c.P, 60, 642, 3); veine = np.sin((c.y * 60 + 2.2 * noise(P3(c.t * 3 + seg * 5, c.y * 9), 1, 643, 3)) * 5.0); fil = noise(P3(c.t * 12, c.arc * 120 + seg * 9), 1, 645, 2); bois = ramp(np.clip(.50 + .20 * n + .12 * veine + .12 * fil + .10 * (chance(seg, 0, 9) - .5), 0, 1), "2A180A", "6A4422", "A67A48", "D8B27C"); ecaille = np.abs(((c.arc * 26 + .5 * (np.floor(c.t * 22) % 2)) % 1) - .5); arc_ = bell((c.t * 22 % 1) - .15 - 1.6 * ecaille**2, .055) * (1 - c.head) * step(.08, .10, c.t) * step(.95, .8, c.s) * step(.08, .14, c.s)
    col = mix(bois, hexa("2E1A0C"), arc_ * .75); rouge = step(.215, .19, c.s) * step(-.25, .05, noise(c.P, 16, 647, 3) + .35); col = mix(col, ramp(np.clip(.5 + .3 * fil, 0, 1), "4A0E0A", "9A2418", "C84A30"), rouge * .85); blanc = c.head * step(-.35, 0, noise(c.P, 15, 649, 3) + .30); col = mix(col, ramp(np.clip(.6 + .2 * fil + .2 * n, 0, 1), "A89878", "DCD0B0", "F4ECD4"), blanc * .85); joue = bell(np.hypot(c.t - .815, c.y + .030), .030); col = mix(col, hexa("B8322A"), joue * c.head * .75)       # joue peinte, comme sur un pantin
    ex, ey, r = fish.eye; q = np.hypot(c.t - ex, c.y - ey) / r; a = np.arctan2(c.y - ey, c.t - ex); cils = step(.10, .05, np.abs(((a / (2 * np.pi) * 9) % 1) - .5)) * step(1.75, 1.6, q) * step(1.15, 1.25, q); col = mix(col, hexa("120A08"), np.maximum(cils, step(1.22, 1.12, q)) * c.head * .95); creux = sum(bell(c.t - x - .016 * (c.y / .16) ** 2, .0065) for x in JOINTS); col = col * (1 - .85 * np.clip(creux, 0, 1))[..., None]; craq = step(.045, .012, np.abs(noise(P3(c.t * 4, c.arc * 34), 1, 651, 2))) * step(.1, .5, noise(c.P, 7, 653, 2)); col = mix(col, hexa("1A0E06"), craq * .7)
    ch = bell(polyline(c.t, c.y, [(.905, -.030), (.880, -.058), (.872, -.105)])[0], .0035); col = mix(col, hexa("0E0806"), ch * .9); c.col = np.clip(col, 0, 1.1); c.fine = fine; c.h = .0008 * veine * (1 - blanc) + .0006 * fil - .0014 * arc_ - .0018 * craq + .0002 * fine; c.sheen = c.t * 0; c.rough = np.clip(.52 + .10 * fil - .14 * (rouge + blanc), .2, 1); lips(fish, c, "7A1A14", .9)


def _nag_planche(fish, c):
    """Lattes de bois découpées, reliées par un fil."""
    k = np.abs((c.x % 1) - .5); fente = step(.44, .48, k) * step(.10, .2, c.v); n = noise(np.stack([np.floor(c.x) * 3.7, c.v * 3, c.x * 5], -1), 1, 655, 3); v = np.sin(c.x * 14 + 3 * n); col = ramp(np.clip(.48 + .25 * n + .10 * v + .15 * (chance(np.floor(c.x), 0, 3) - .5), 0, 1), "2A180A", "6A4422", "A67A48", "D8B27C"); col = mix(col, hexa("9A2418"), .8 * step(.80, .84, c.v)); lien = bell(c.v - .58, .018); col = mix(col, hexa("D8D0BC"), lien); c.col = col * (1 - .5 * step(.38, .47, k))[..., None]; c.cover = c.cover * (1 - fente * step(.030, .045, np.abs(c.v - .58))); c.h = .0012 * step(.48, .36, k) + .0004 * v + .0010 * lien; c.sheen = c.sheen * 0; c.rough = c.rough * 0 + .55


def _ficelles(f):
    croix = np.array([.46, .47, 0.0]); f.tube([croix + (-.150, 0, 0), croix + (.170, 0, 0)], .0095, "bois", 6); f.tube([croix + (.070, .012, -.105), croix + (.070, .012, .105)], .0085, "bois", 6); f.tube([croix + (-.085, .012, -.075), croix + (-.085, .012, .075)], .0078, "bois", 6)       # la croix du marionnettiste flotte au-dessus de lui
    for t, a, s, e in ((.86, .10, 1, (.165, 0, 0)), (.71, .55, 1, (.070, .012, .100)), (.71, .55, -1, (.070, .012, -.100)), (.52, .0, 1, (.0, 0, 0)), (.37, .55, 1, (-.085, .012, .070)), (.37, .55, -1, (-.085, .012, -.070)), (.10, .0, 1, (-.145, 0, 0))):
        o, n = f.spot(t, a, s); f.lump(o + n * .003, .0070, "laiton", False, rows=6, cols=9); b = croix + np.array(e); f.tube([o + n * .006, (o + b) / 2 + (0, -.008, .004 * s), b], .0010, "ficelle", 4)
    for x in JOINTS:
        o, n = f.spot(x, 1.45); f.lump(o + n * .000, .0105, "laiton", True, (1, 1, .6), 6, 10)
    o, n = f.spot(.892, 1.75); f.lump(o, .0085, "laiton", True, (1, 1, .6), 6, 10)


espece("marionnette", seed=641, **corps(.32, .21, [(0, .170), (.08, .175), (.22, .300), (.40, .440), (.57, .500), (.70, .480), (.80, .415), (.90, .300), (.96, .200), (1, .10)], [(0, -.170), (.08, -.170), (.22, -.290), (.40, -.425), (.57, -.485), (.70, -.475), (.80, -.430), (.90, -.350), (.96, -.280), (1, -.20)], ROND), gill=dict(at=.735, high=.090, low=-.125, lift=.0070, lean=.045, bulge=.032, ridge=0, cheek=[(.84, .05), (.82, 0), (.84, -.06)]), eye=(.862, .036, .0240), eye_in=.55, orbit=.10, iris=("0C0A0A", "E8E4D8", "F8F6EC"), pupil=(.46, .46), ring=0, eye_glow=.30, mouth=dict(corner=(.900, -.036), tip=(.990, -.012), low=(.985, -.046), lip=.0070, round=6.0, throat=(.05, .016, .6)), room=.05, room_y=0, sculpt=_sculpt_pantin,
       fins=[dor(.560, .330, .125, [(0, .7), (.25, 1), (.7, .9), (1, .6)], 7, (6, 46), wear=.3, tears=0, scallop=.12), ana(.290, .180, .115, rays=5, wear=.3, tears=0, scallop=.12), cau(.240, .72, .056, 34, 9, wear=.3, tears=0, scallop=.10)] + paires(at=(.690, -.072), size=.165, pelv=.50, ptall=.115, py=-.140, wear=.2, tears=0, scallop=.12),
       matters={"bois": plain("2A180A", "6A4422", "B88A54", .6), "ficelle": plain("8A8470", "C8C2AC", "F0ECDC", .5), "laiton": plain("4A3010", "A87C30", "E8C468", .28, .75)}, paint=_marionnette, paint_fin=_nag_planche, extras=_ficelles)


# --- La Source : la Larme, l'Aube ------------------------------------------------------------------------------------------------------------------

def _larme(fish, c):
    n = noise(c.P, (4, 6, 6), 661, 4); fine = noise(c.P, 60, 662, 2); fond = ramp(np.clip(c.s * .85 + .16 * n, 0, 1), "36606F", "6C9CAE", "A6CAD2", "D8ECEC"); mid = fish.top(np.minimum(c.t, .999)) * .55 + fish.bot(np.minimum(c.t, .999)) * .45; d = c.y - mid; os_ = np.maximum(bell(d, .0050) * (.6 + .4 * np.cos(c.t * 420)), .75 * bell((((c.t + np.abs(d) * .55) * 46) % 1) - .5, .13) * step(.055, .02, np.abs(d))) * step(.03, .08, c.t) * step(.78, .74, c.t); col = mix(fond, hexa("F6FFFF"), os_ * .55)
    for x, y, r in ((.52, -.055, .020), (.60, .040, .013), (.45, .045, .010), (.36, -.030, .012), (.66, -.050, .011), (.28, .020, .008), (.55, .005, .007), (.41, -.065, .008)):                                      # bulles prises dans le corps
        q = np.hypot(c.t - x, c.y - y) / r; col = mix(col, hexa("FFFFFF"), .8 * bell(q - .9, .12) + .7 * step(.28, .15, np.hypot(c.t - x - r * .35, c.y - y - r * .4) / r)); col = col * (1 - .12 * step(1, .7, q))[..., None]
    onde = .5 + .5 * np.sin(c.t * 60 + 8 * n + c.y * 40); caust = step(.75, .98, onde) * step(.7, .2, c.s); col = mix(col, hexa("FFFFFF"), caust * .35); c.col = np.clip(col, 0, 1.1); c.fine = fine; c.col = c.col * (1 - .28 * bell(c.gill + .004, .006))[..., None]; sombre_oeil(c, .4); c.glow = .16 + .30 * os_ + .14 * caust; c.h = .0006 * n + .0001 * fine; c.sheen = c.t * 0 + .18; c.rough = np.clip(.05 + .03 * fine, .04, 1); lips(fish, c, "9AC0C8", .6)


def _gouttes(f):
    r = f.rng.uniform; ex, ey, er = f.eye; z = f.eye_z()
    for k in range(3):                                                                                                                                # elle pleure, mais sans tristesse
        q = np.array([ex - .010 - .050 * k, ey - er * 1.3 - .030 * k, 0]); q[2] = float(f.side(np.array(q[0]), np.array(q[1]))) + .004; f.lump(q, .0090 - .0014 * k, "goutte", True, (.9, 1.35, .9), 8, 11)
    for k in range(16):
        t = -.10 - .024 * k; f.lump((t + .04, .018 * np.sin(k * 1.7) - .004 * k * .5, .020 * np.sin(k * 2.3)), .0085 * (1 - .045 * k) * r(.7, 1.2), "goutte", False, (1.2, 1, 1), 6, 9)


espece("larme", seed=661, **corps(.32, .22, [(0, .060), (.10, .095), (.26, .190), (.42, .320), (.58, .440), (.70, .495), (.81, .470), (.90, .360), (.96, .235), (1, .10)], [(0, -.060), (.10, -.095), (.26, -.190), (.42, -.320), (.58, -.440), (.70, -.495), (.81, -.480), (.90, -.390), (.96, -.280), (1, -.15)], [(.10, .20), (.26, .42), (.42, .68), (.58, .90), (.70, 1), (.81, .97), (.90, .80), (.96, .58), (1, .40)]), **tete(.755, .090, -.110, (.882, .024, .0300), (.955, -.036, -.022), .010, iris=("0E2434", "3A7A98", "C8F0FC"), pupil=(.58, .60), ring=.6, veil=.0, eye_glow=.5, lift=.0030, lip=.0060, tip=.990, low=.980), room=.05,
       fins=[dor(.600, .380, .140, [(0, .7), (.2, 1), (.6, .85), (1, .6)], 13, (18, 56), wear=.1, tears=1, scallop=.03, ruffle=.016), ana(.420, .240, .120, [(0, .7), (.2, 1), (1, .6)], 11, (22, 56), wear=.1, tears=0, scallop=.03, ruffle=.014), cau(.330, .60, .022, 40, 21, wear=.15, tears=1, scallop=.03, ruffle=.026)] + paires(at=(.715, -.060), size=.190, pelv=.56, ptall=.130, py=-.135, wear=.1, tears=0, scallop=.03),
       matters={"goutte": plain("A8D8E8", "E0F8FC", "FFFFFF", .04, .15, .45, 2.5)}, paint=_larme, paint_fin=lambda f, c: (nageoire(f, c, "5A8EA2", "86B4C4", "AED2DA", "E8F8FA", 0, None, .05), setattr(c, "glow", .16 + .14 * c.v), setattr(c, "rough", c.rough * 0 + .08)), extras=_gouttes)


def _aube(fish, c):
    robe(fish, c, "94602A", "D2AE6A", "F0DCB4", rows=17, seed=671, scale=.0018, sheen=.60, line=.50, dark=.32, cheek=("9A6A32", "CCA868", "DCC090", "F0DCB4")); n = noise(c.P, (5, 7, 7), 673, 3); aurore = step(.15, .4, c.s) * step(.75, .5, c.s); c.col = mix(c.col, c.col * F([1.05, .80, .72]), .5 * aurore * step(-.2, .5, n)); X, Y = c.t - .640, c.y - .010; q = np.hypot(X, Y); a = np.arctan2(Y, X); soleil = step(.034, .030, q); ray = step(.25, .6, np.sin(a * 16)) * step(.040, .044, q) * step(.094 + .020 * np.sin(a * 8), .080 + .020 * np.sin(a * 8), q); c.col = mix(c.col, ramp(np.clip(1 - q / .034, 0, 1), "F0A040", "FFE8A0", "FFFFF0"), soleil * .95); c.col = mix(c.col, hexa("FFDC8A"), ray * (1 - c.head) * .85); c.glow = .10 + .75 * soleil + .38 * ray + .20 * bell(q, .10) + .10 * c.tone * c.keep; c.h = c.h + .0008 * soleil


def _rayons(f):
    r = f.rng.uniform
    for k in range(7):                                                                                                                                # longs filaments de lumière
        for side in (1, -1):
            t = .70 - .07 * k; o, n = f.spot(t, .35 + .10 * (k % 3), side); l = r(.18, .30); p = r(0, 6); f.tube([o + np.array([-l * q, l * (.36 * q - .20 * q * q), side * l * .22 * q]) + np.array([0, .010 * np.sin(q * 6 + p), .010 * np.cos(q * 5 + p)]) for q in np.linspace(0, 1, 9)], np.array([1, .9, .7, .4, .1]) * .0017, "lumiere", 4); f.lump(o + np.array([-l, l * .16, side * l * .22]) + np.array([0, .010 * np.sin(6 + p), .010 * np.cos(5 + p)]), .0050, "graine", False, rows=6, cols=8)
    moustache(f, .950, -.030, .022, .13, .0020, .5, .5, "lumiere", 11, .14)


espece("aube", seed=671, fine=.9, **corps(.30, .17, [(0, .155), (.08, .155), (.24, .300), (.44, .450), (.60, .500), (.74, .450), (.86, .330), (.94, .210), (1, .09)], [(0, -.155), (.08, -.155), (.24, -.300), (.44, -.450), (.60, -.500), (.74, -.460), (.86, -.360), (.94, -.250), (1, -.13)], ROND), **tete(.768, .078, -.112, (.892, .020, .0245), (.950, -.030, -.014), .012, iris=("8A5A14", "F0C050", "FFF4C0"), pupil=(.44, .48), veil=.0, eye_glow=.7), room=.05,
       fins=[dor(.660, .260, .250, [(0, .55), (.15, .90), (.40, 1), (.8, .85), (1, .6)], 20, (4, 58), wear=.1, tears=1, scallop=.03, ruffle=.022, cols=30), ana(.400, .160, .200, [(0, .6), (.25, 1), (.7, .9), (1, .6)], 14, (14, 58), wear=.1, tears=1, scallop=.03, ruffle=.020), cau(.440, .55, .046, 44, 25, wear=.15, tears=2, scallop=.03, ruffle=.034, cols=30)] + paires(at=(.735, -.066), size=.240, pelv=.52, ptall=.200, py=-.144, wear=.1, tears=0, scallop=.03),
       matters={"lumiere": along("F0C878", "FFE8B4", "FFFFF0", rough=.3, glow=.65), "graine": plain("FFE090", "FFF4C8", "FFFFFF", .2, 0, 1.0)}, paint=_aube, paint_fin=lambda f, c: (nageoire(f, c, "B8863E", "D8B878", "E8D4A8", "FFF8DC", 0, None, .05), setattr(c, "glow", .14 + .20 * c.v + .10 * c.ray)), extras=_rayons)
