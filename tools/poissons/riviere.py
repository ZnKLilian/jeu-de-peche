"""Poissons connus de la Rivière."""
import numpy as np

from especes import (_barbes_silure, _crocs, ana, cau, corps, dor, espece, marbre, moss, moustache, nageoire, paires, peau_nue, robe, scar, taches, tete)
from sculpture import F, along, bell, hexa, mix, noise, plain, polyline, ramp, smax, smooth_path, step

LARGE = [(.1, .30), (.25, .56), (.45, .92), (.62, 1), (.78, .97), (.90, .80), (.97, .58), (1, .44)]


def nag(base, ray, web, edge=None, blood=.35, spots=None):
    return lambda f, c: nageoire(f, c, base, ray, web, edge, blood, spots)


# --- Petits poissons blancs ------------------------------------------------------------------------------------------

def _spirlin(fish, c):
    robe(fish, c, "26302A", "A4A894", "E8E2D0", rows=14, seed=61, sheen=.62, line=.56, dark=.4, cheek=("36403A", "AAAE9E", "CCC8B6", "E8E2D0"))
    at = fish.top(np.minimum(c.t, .999)) * .44 + fish.bot(np.minimum(c.t, .999)) * .56 + .016 * step(.35, .75, c.t); d = c.y - at; f = (c.t * 34) % 1 - .5; on = step(.03, .06, c.t) * (1 - c.head)     # la « couture » du spirlin est ici une vraie couture
    seam = bell(d, .0028) * on; thread = np.maximum(bell(f - d * 9, .085) * step(.0145, .0115, np.abs(d)), bell(np.hypot((np.abs(d) - .0135) * 34, f - d * 9), .16)) * on
    c.col = mix(c.col, hexa("4A2422"), np.maximum(seam * .9, .35 * bell(d, .012) * on)); c.col = mix(c.col, hexa("17120F"), thread * .95); c.h = c.h - .0014 * seam + .0016 * thread; c.sheen = c.sheen * (1 - np.maximum(seam, thread))


espece("spirlin", seed=61, fine=.85, **corps(.285, .12, [(0, .160), (.08, .155), (.24, .290), (.45, .440), (.60, .490), (.74, .440), (.86, .310), (.95, .180), (1, .09)], [(0, -.160), (.08, -.155), (.22, -.270), (.42, -.450), (.58, -.510), (.72, -.490), (.84, -.390), (.94, -.230), (1, -.10)], LARGE),
       **tete(.768, .072, -.105, (.892, .018, .0300), (.952, -.018, .004), .012, iris=("20221A", "98A08C", "E2E2CC"), veil=.3), fins=[dor(.530, .405, .130, rays=10, wear=.6), ana(.395, .165, .100, [(0, .75), (.1, 1), (.4, .60), (1, .32)], 17, wear=.6), cau(.250, .5, .044, wear=.7)] + paires(size=.130, pelv=.51, ptall=.100, py=-.140), paint=_spirlin, paint_fin=nag("4E2E1A", "8E5C36", "B4845A", "CCAC88", .4))


def _vandoise(fish, c):
    robe(fish, c, "223038", "9CACB0", "E6E2D6", rows=13, seed=63, sheen=.80, line=.54, dark=.35, cheek=("324048", "A4B0B0", "C8C8C0", "E6E0D4"), bare=((.52, .030, .022), (.47, .045, .013))); scar(c, (.24, .030), (.33, -.020), .0065); c.col = mix(c.col, hexa("6E2420"), .5 * bell(c.t - .775, .012) * step(.35, .6, c.s))


espece("vandoise", seed=63, fine=.85, **corps(.235, .12, [(0, .175), (.08, .170), (.24, .310), (.44, .450), (.60, .495), (.74, .450), (.86, .340), (.94, .215), (1, .09)], [(0, -.175), (.08, -.170), (.24, -.310), (.44, -.460), (.62, -.500), (.76, -.465), (.87, -.370), (.95, -.260), (1, -.13)], LARGE),
       **tete(.770, .062, -.088, (.894, .016, .0255), (.956, -.030, -.016), .010, iris=("262418", "A09868", "E8E0B4"), veil=.8), fins=[dor(.555, .430, .130, rays=10, wear=.8), ana(.310, .190, .095, wear=.7), cau(.245, .48, .040, 35, wear=1, tears=6)] + paires(size=.130, pelv=.51, ptall=.100, py=-.115), paint=_vandoise, paint_fin=nag("3E3A2E", "726C58", "9C947C", "BEB8A4", .3))


def _hotu(fish, c):
    robe(fish, c, "242A28", "8C908A", "DCD8CC", rows=17, seed=65, scale=.0012, sheen=.60, line=.50, dark=.42, cheek=("323834", "8C8E86", "B0AEA2", "D8D2C6")); nose = step(.945, .975, c.t) * step(-.045, -.020, c.y); c.col = mix(c.col, hexa("6A5650"), nose * .7); c.h = c.h + nose * .0006 * c.fine
    for k in range(4):                                                                # griffures parallèles
        scar(c, (.40 + .026 * k, .060 - .004 * k), (.46 + .026 * k, -.020 - .004 * k), .0048)


espece("hotu", seed=65, fine=.85, **corps(.245, .15, [(0, .180), (.08, .175), (.24, .305), (.44, .455), (.60, .500), (.74, .460), (.86, .355), (.94, .240), (1, .12)], [(0, -.180), (.08, -.170), (.24, -.305), (.44, -.455), (.62, -.500), (.76, -.470), (.87, -.400), (.94, -.310), (1, -.16)], LARGE),
       **tete(.762, .064, -.094, (.888, .018, .0235), (.940, -.072, -.064), .012, iris=("2A2414", "9A8850", "E4D8A0"), veil=.35, tip=.970, low=.958, m=dict(arch=.003, front=.12), round=3.2), sculpt=lambda f, t, y, z, d: d - .006 * bell(np.hypot(t - .985, (y + .012) * 1.2), .022), fins=[dor(.575, .455, .135, rays=11, wear=.6), ana(.310, .190, .100, wear=.6), cau(.245, .46, .044, 35, wear=.8)] + paires(size=.135, pelv=.51, ptall=.105, py=-.118),
       paint=_hotu, paint_fin=nag("4A1E18", "84402E", "A8644A", "C49A80", .5))


def _chevesne(fish, c):
    robe(fish, c, "1E241E", "86866E", "DCD4BC", rows=10, seed=67, scale=.0020, sheen=.45, line=.50, dark=.85, cheek=("2A302A", "80806A", "A6A08A", "D6CCB4"), bare=((.58, .050, .026),)); moss(c, .26, 69, .26); scar(c, (.36, .060), (.45, -.020), .009, 8)


espece("chevesne", seed=67, fine=.9, **corps(.265, .16, [(0, .195), (.08, .190), (.24, .325), (.44, .465), (.60, .500), (.74, .475), (.85, .410), (.93, .310), (1, .16)], [(0, -.195), (.08, -.190), (.24, -.315), (.44, -.460), (.62, -.500), (.76, -.475), (.87, -.400), (.94, -.320), (1, -.20)], LARGE),
       **tete(.750, .076, -.102, (.888, .026, .0225), (.914, -.030, -.006), .030, iris=("2E2410", "A48840", "ECD890"), veil=.25, lip=.0085, low=.994, tip=.990, m=dict(throat=(.05, .014, .6))), fins=[dor(.560, .430, .130, rays=10, wear=.7), ana(.310, .195, .110, [(0, .7), (.3, 1), (.7, .85), (1, .6)], wear=.6), cau(.225, .62, .050, 33, wear=.8)] + paires(size=.135, pelv=.50, ptall=.110, py=-.128),
       paint=_chevesne, paint_fin=nag("3E1A12", "7A3420", "A05436", "BC8A6A", .5), extras=lambda f: f.hook((.935, -.044, .044), .055, .16))


def _barbeau(fish, c):
    robe(fish, c, "2E2818", "86724C", "DCCFAE", rows=20, seed=71, scale=.0010, sheen=.30, line=.46, dark=.38, gold="B8945A", cheek=("362E1E", "846E48", "A48C64", "D2C09C")); a, _ = taches(c, 52, .26, 72, lambda s, t: .50 * (s < .50)); c.col = mix(c.col, hexa("1E170E"), a * .72 * (1 - .4 * c.head)); scar(c, (.52, .045), (.60, -.035), .0065); c.h = c.h + .0003 * a


def _moustaches_barbeau(f):
    moustache(f, .962, -.058, .022, .075, .0028, .95, .35); moustache(f, .928, -.074, .036, .095, .0030, .95, .4); f.weed((.735, -.058, .056), 4, .07)


espece("barbeau", seed=71, fine=.85, **corps(.215, .165, [(0, .205), (.08, .200), (.24, .330), (.44, .480), (.60, .500), (.72, .450), (.84, .340), (.93, .180), (.97, .08), (1, -.02)], [(0, -.205), (.08, -.195), (.24, -.330), (.44, -.440), (.64, -.460), (.80, -.450), (.90, -.415), (.96, -.370), (1, -.26)], LARGE),
       **tete(.738, .056, -.086, (.868, .024, .0170), (.930, -.074, -.066), .014, iris=("2A2010", "94783C", "E0C680"), veil=.2, lip=.0080, tip=.968, low=.952, round=3.4, m=dict(front=.12)), fins=[dor(.595, .470, .145, [(0, .7), (.10, 1), (.45, .60), (1, .34)], 11, wear=.7), ana(.290, .205, .115, [(0, .7), (.25, 1), (.7, .8), (1, .5)], 8, wear=.5), cau(.225, .52, .044, 35, wear=.7)] + paires(at=(.712, -.062), size=.140, pelv=.50, ptall=.105, py=-.090),
       matters={"barbe": along("5E3A24", "8A6040", "B08A60", rough=.4)}, paint=_barbeau, paint_fin=nag("3E1C10", "7A4426", "A06C42", "BC9468", .4, dict(col="2A1A0E", k=.6, less=.16)), extras=_moustaches_barbeau)


def _aspe(fish, c):
    robe(fish, c, "1E2A30", "94A2A4", "E2DED2", rows=21, seed=73, scale=.0011, sheen=.78, line=.60, dark=.32, cheek=("2A363C", "96A2A2", "C0C2BA", "E2DCD0")); scar(c, (.34, .055), (.42, -.045), .0075, 9); scar(c, (.83, .030), (.865, -.040), .0045)


espece("aspe", seed=73, fine=.9, **corps(.225, .14, [(0, .185), (.08, .180), (.24, .315), (.44, .455), (.60, .500), (.74, .465), (.85, .375), (.94, .250), (1, .13)], [(0, -.185), (.08, -.180), (.24, -.320), (.44, -.460), (.60, -.500), (.75, -.470), (.86, -.390), (.94, -.290), (1, -.14)], LARGE),
       **tete(.756, .060, -.090, (.900, .024, .0175), (.888, -.036, .018), .026, iris=("262416", "9C9458", "ECE4AC"), veil=.3, low=1.004, tip=.986, m=dict(jaw=[(.975, .016), (.930, .000), (.890, -.034), (.880, -.048)], jaw_w=.0055, throat=(.05, .012, .5))), fins=[dor(.530, .420, .145, [(0, .75), (.12, 1), (.45, .62), (1, .32)], 10, wear=.7), ana(.330, .190, .115, [(0, .75), (.12, 1), (.45, .60), (1, .32)], 14, wear=.7), cau(.260, .42, .042, 37, wear=.9, tears=6)] + paires(size=.135, pelv=.50, ptall=.105, py=-.108),
       paint=_aspe, paint_fin=nag("33241E", "62483E", "8A6C60", "B0988C", .45), extras=lambda f: f.hook((.955, -.012, .026), .050, .17))


# --- Salmonidés ---------------------------------------------------------------------------------------------------------

def _corps_truite(H, W, dos=1.0):
    return corps(H, W, [(0, .195), (.08, .185), (.22, .300), (.40, .435), (.57, .500 * dos), (.70, .475 * dos), (.80, .410), (.90, .300), (.96, .195), (1, .11)], [(0, -.195), (.08, -.185), (.22, -.295), (.40, -.440), (.57, -.500), (.70, -.475), (.80, -.420), (.90, -.330), (.96, -.250), (1, -.16)], LARGE)


def _nag_truite(tail=.72, size=.135, **k):
    return [dor(.585, .440, size, [(0, .7), (.15, 1), (.55, .78), (1, .48)], 13, (12, 44), **k), dor(.235, .195, .055, [(0, .7), (.5, 1), (1, .9)], 4, (44, 58), scallop=0, ray=.02, wear=0, waves=.5), ana(.265, .170, .115, [(0, .7), (.18, 1), (.55, .74), (1, .42)], 10, **k), cau(.200, tail, .052, 30, 19, **k)] + paires(at=(.725, -.068), size=.130, pelv=.455, ptall=.100, py=-.112)


def _fario(fish, c):
    robe(fish, c, "2A2614", "96783C", "E0CE9C", rows=36, seed=81, scale=.0006, sheen=.22, line=.48, dark=.22, gold="C89A44", cheek=("343018", "8E7438", "B89C5C", "DCC898")); a, h = taches(c, 30, .30, 82, lambda s, t: np.where(s < .46, .72, 0) * (t > .06)); r, q = taches(c, 27, .27, 86, lambda s, t: np.where((s > .36) & (s < .66) & (t < .76), .42, 0))
    c.col = mix(c.col, hexa("D8C488"), np.maximum(h * .50, q * .70)); c.col = mix(c.col, hexa("14100A"), a * .92); c.col = mix(c.col, hexa("9E1A12"), r * .95); veil = step(.0, .5, noise(c.P, 9, 88, 4)) * step(.72, .9, c.t) * .25; c.col = mix(c.col, hexa("8A9088"), veil); scar(c, (.62, .035), (.70, -.040), .0065, 7)


espece("truite_fario", seed=81, fine=.85, **_corps_truite(.245, .15), **tete(.758, .060, -.088, (.890, .026, .0225), (.872, -.040, -.008), .022, iris=("2E2008", "9C7A34", "E8CC84"), veil=.55, m=dict(jaw=[(.980, .002), (.930, -.012), (.880, -.036), (.858, -.046)], jaw_w=.0058, throat=(.05, .012, .5)), low=.992),
       fins=_nag_truite(.80, wear=.6), paint=_fario, paint_fin=lambda f, c: nageoire(f, c, *(("6A160E", "9E2A18", "B0402A", "C86A50") if c.fin["rays"] == 4 else ("2E2614", "5E4E2A", "8A7444", "AC9664")), .2, None if c.fin["rays"] == 4 else dict(col="1A140A", k=.75, less=.10)), extras=_crocs(9, .885, .0070, 4, True, .0014))


def _ombre(fish, c):
    robe(fish, c, "24262A", "84868A", "D8D2CC", rows=17, seed=83, scale=.0014, sheen=.62, line=.46, dark=.55, cheek=("30323A", "86868C", "A8A4A6", "D4CCC6")); a, _ = taches(c, 44, .20, 84, lambda s, t: np.where((s < .50) & (t > .50), .50, 0)); c.col = mix(c.col, hexa("0E0E12"), a * .92); c.col = mix(c.col, c.col * hexa("B07A92") * 1.5, .45 * step(.2, .7, noise(c.P, 7, 85, 3)) * step(.15, .4, c.s))


def _voile_ombre(fish, c):
    if c.fin.get("voile"):                                                             # la grande dorsale : des yeux rouges alignés
        nageoire(fish, c, "1E1420", "4A2C40", "6E4660", "A07488", .2); x, y = c.x * .5, c.v * 5.2; i, j = np.floor(x), np.floor(y); d = np.hypot((x - i - .5) * 1.15, y - j - .5); on = step(.12, .3, c.v) * step(.98, .88, c.v); c.col = mix(c.col, hexa("B8344A"), step(.42, .34, d) * on * .92); c.col = mix(c.col, hexa("12060A"), step(.20, .14, d) * on); c.glow = .16 * step(.42, .30, d) * on * step(.18, .24, d)
    else:
        nageoire(fish, c, "2A1A24", "5A3A4A", "7E5A6A", "A48A94", .3, dict(col="1A1016", k=.6, less=.14))


espece("ombre", seed=83, fine=.85, **corps(.235, .14, [(0, .175), (.08, .170), (.24, .315), (.44, .450), (.62, .500), (.74, .450), (.84, .345), (.93, .215), (1, .09)], [(0, -.175), (.08, -.170), (.24, -.300), (.42, -.430), (.60, -.480), (.74, -.455), (.85, -.380), (.94, -.275), (1, -.15)], LARGE),
       **tete(.770, .058, -.084, (.896, .016, .0235), (.944, -.042, -.034), .012, iris=("201C16", "8A7E54", "DCCF94"), pupil=(.50, .40), veil=.2, low=.978), fins=[dict(dor(.670, .385, .235, [(0, .42), (.12, .66), (.45, .82), (.82, 1), (1, .78)], 22, (2, 46), 12, wear=.5, waves=2.2, ruffle=.016, cols=30), voile=True)] + _nag_truite(.50, wear=.5)[1:], paint=_ombre, paint_fin=_voile_ombre)


def _saumon(fish, c):
    robe(fish, c, "1E2832", "8E969A", "E0DAD0", rows=40, seed=87, scale=.0006, sheen=.68, line=.50, dark=.25, cheek=("28323C", "7E8488", "A8A49E", "DAD2C8")); a, _ = taches(c, 36, .24, 88, lambda s, t: np.where(s < .34, .55, 0)); c.col = mix(c.col, hexa("0E1014"), a * .92)
    frai = step(-.15, .45, noise(c.P, (6, 8, 6), 89, 4)) * step(.16, .34, c.s) * step(.95, .75, c.s); c.col = mix(c.col, c.col * hexa("C8584A") * 1.5, frai * .62); fungus = step(.30, .55, noise(c.P, (11, 13, 11), 90, 4)) * step(.25, .10, np.abs(c.t - .30)); c.col = mix(c.col, hexa("C8CCC0"), fungus * .75); c.h = c.h + fungus * .0012 * (1 + c.fine); c.sheen = c.sheen * (1 - fungus); c.rough = np.maximum(c.rough, fungus * .85); scar(c, (.58, .050), (.68, -.030), .0070)


def _bec(fish, t, y, z, d):
    """Mâchoire en crochet des vieux mâles."""
    return np.minimum(d, 1e3) - .0065 * bell(np.hypot(t - 1.000, (y + .016) * 1.1), .016)


espece("saumon", seed=87, fine=.85, **_corps_truite(.240, .145), **tete(.762, .058, -.086, (.892, .028, .0165), (.866, -.040, .010), .034, iris=("2A2414", "8E8052", "E0D49C"), veil=.65, low=1.012, tip=1.000, m=dict(jaw=[(.985, .012), (.930, -.006), (.876, -.034), (.852, -.046)], jaw_w=.0055, throat=(.06, .014, .5), sag=.010, arch=.006)), reach=1.02, sculpt=_bec,
       fins=_nag_truite(.62, wear=.9, tears=6), paint=_saumon, paint_fin=nag("20242A", "3E444A", "62686C", "8E9290", .3), extras=_crocs(9, .885, .0110, 3, True, .0019))


def _marbree(fish, c):
    robe(fish, c, "262A1C", "8A8260", "DCD0AC", rows=38, seed=91, scale=.0006, sheen=.26, line=.48, dark=.22, cheek=("2E3222", "847C5A", "A89C74", "D6C8A4")); v = marbre(c, 13, 92, .30) * step(.80, .60, c.s); v = np.maximum(v, step(.18, .04, c.s) * .7); c.col = mix(c.col, ramp(np.clip(.4 + c.fine * .4, 0, 1), "12180E", "1E2616", "2E3822"), v * .93); c.sheen = c.sheen * (1 - .6 * v); scar(c, (.50, .045), (.58, -.045), .0065, 8)


espece("truite_marbree", seed=91, fine=.85, **_corps_truite(.240, .155), **tete(.748, .060, -.088, (.884, .030, .0180), (.862, -.042, -.004), .034, iris=("2C240C", "9A8438", "ECD88C"), veil=.35, low=.998, brow=.4, m=dict(jaw=[(.982, .004), (.925, -.010), (.870, -.038), (.846, -.050)], jaw_w=.0062, throat=(.06, .014, .55))),
       fins=_nag_truite(.85, wear=.7), paint=_marbree, paint_fin=nag("20200E", "4A4628", "706A42", "94906A", .25, dict(col="14180C", k=.8, less=.06)), extras=_crocs(11, .880, .0095, 3, True, .0017))


# --- Longs corps nus ------------------------------------------------------------------------------------------------------

def _lotte(fish, c):
    peau_nue(fish, c, "1E1A10", "5E5030", "C4B48C", 95, "141008", .30, .9, (8, 11, 11)); v = marbre(c, 15, 96, .26) * step(.85, .6, c.s); c.col = mix(c.col, hexa("100D07"), v * .7); scar(c, (.62, .030), (.69, -.030), .0060)


espece("lotte", seed=95, fine=.75, **corps(.170, .155, [(0, .120), (.10, .220), (.30, .350), (.55, .455), (.70, .500), (.80, .475), (.90, .370), (.96, .260), (1, .14)], [(0, -.120), (.10, -.230), (.30, -.380), (.52, -.480), (.68, -.520), (.80, -.480), (.90, -.390), (.96, -.300), (1, -.18)], [(.10, .18), (.30, .42), (.52, .76), (.68, .98), (.80, 1.06), (.90, 1.02), (.96, .86), (1, .66)]), pow=[(-.1, 2.1), (.5, 2.2), (.8, 2.4), (1, 2.6)],
       **tete(.762, .048, -.070, (.902, .030, .0130), (.900, -.026, -.010), .022, iris=("2A2008", "94762C", "E4C878"), veil=.5, lip=.0065, low=.982, tip=.990, m=dict(throat=(.05, .012, .6))), fins=[dor(.650, .565, .062, [(0, .7), (.4, 1), (1, .7)], 9, wear=.5), dor(.545, .035, .058, [(0, .6), (.08, .9), (.5, 1), (.92, 1.05), (1, .8)], 46, (26, 52), wear=.9, tears=8, cols=40), ana(.480, .035, .052, [(0, .6), (.08, .9), (.5, 1), (.92, 1.05), (1, .8)], 42, (28, 52), wear=.8, tears=7, cols=38), cau(.120, 1.0, .018, 34, 17, wear=.6)] + paires(at=(.735, -.030), size=.105, pelv=.770, ptall=.100, py=-.076),
       matters={"barbe": along("2A2212", "5A4A2A", "8A7850", rough=.35)}, paint=_lotte, paint_fin=nag("16120A", "3A301A", "5E5030", "82724C", .15, dict(col="0E0B06", k=.7, less=.08)), extras=lambda f: f.tube([(.955 - .012 * q - .03 * q * q, -.066 - .085 * q, .006 * np.sin(q * 5)) for q in np.linspace(0, 1, 9)], np.array([1.3, 1, .8, .5, .2]) * .0030, "barbe", 7))


ANGUILLE = dict(top=[(-.03, .006), (0, .0085), (.10, .0200), (.30, .0330), (.60, .0410), (.80, .0420), (.90, .0370), (.955, .0270), (1, .0130)], bot=[(-.03, -.006), (0, -.0085), (.10, -.0210), (.30, -.0340), (.60, -.0420), (.80, -.0425), (.90, -.0385), (.955, -.0300), (1, -.0170)], wid=[(-.03, .0010), (0, .0030), (.10, .0130), (.30, .0270), (.60, .0360), (.82, .0375), (.92, .0320), (.97, .0230), (1, .0150)], tail_end=-.020, cap=.965)


def _nag_anguille(r=52):
    long = [(0, .20), (.12, .72), (.5, 1), (.85, .90), (1, .55)]
    return [dor(.700, .010, .046, long, r, (34, 58), wear=.8, tears=9, cols=44, ruffle=.006, waves=5), ana(.560, .010, .040, long, r - 10, (36, 58), wear=.8, tears=7, cols=38, ruffle=.006, waves=4), cau(.055, 1.0, .010, 38, 13, wear=.5, inset=.010),
            dict(kind="pect", at=(.852, -.006), size=.050, rays=10, len=[(0, .92), (.18, 1), (.6, .84), (1, .5)], angle=(0, -56), base=.012, base_tilt=70, out=34, cup=.2, bend=-10, ruffle=.003, knob=(.008, .006, .005), off=.002)]


def _tete_anguille(**k):
    return tete(.868, .014, -.024, (.962, .0125, .0072), (.955, -.0085, -.0020), .0085, lift=.0018, lip=.0024, round=12, tip=.996, low=.998, lean=.018, bulge=.010, m=dict(throat=(.022, .005, .5)), **k)


def _anguille(fish, c):
    peau_nue(fish, c, "12140A", "3A3A20", "B4A878", 97, "0C0E08", .20, .5, (10, 26, 26)); scar(c, (.55, .016), (.60, -.016), .0040); scar(c, (.36, .012), (.40, -.014), .0034, 6); q = bell(c.y + .002 - .002 * np.sin(c.t * 30), .0014); c.col = c.col * (1 - .4 * q * (1 - c.head))[..., None]


espece("anguille", seed=97, fine=.36, **ANGUILLE, **_tete_anguille(iris=("2A2208", "8C7424", "DCC464"), veil=.2), fins=_nag_anguille(), paint=_anguille, paint_fin=nag("0E1008", "242614", "3E3E24", "5C5A3A", .1))


def _bleme(fish, c):
    peau_nue(fish, c, "6A767C", "8E9898", "B8BAB2", 101, "667278", .16, .35, (9, 24, 24)); n = noise(c.P, (30, 60, 60), 102, 4); v = step(.085, .02, np.abs(noise(c.P + .010 * n[..., None], (17, 40, 40), 103, 3))); c.col = mix(c.col, hexa("4E5E78"), v * .55); a = step(.05, .012, np.abs(noise(c.P + .008 * n[..., None], (11, 30, 30), 104, 2))); c.col = mix(c.col, hexa("7E2A34"), a * .60)
    bone = bell(((c.t * 62) % 1 - .5) / .22 + (c.y * 26), 1) * bell(c.y + .002, .013) * step(.03, .1, c.t) * (1 - c.head); c.col = mix(c.col, hexa("5A6A74"), bone * .50); c.glow = .10 + .10 * (1 - v) * step(.5, .2, np.abs(c.s - .5)); skull = step(.0, .4, noise(c.P, (30, 40, 40), 105, 2)) * c.head; c.col = mix(c.col, hexa("5E6872"), skull * .45); scar(c, (.62, .018), (.67, -.014), .0040, 6)


espece("anguille_bleme", seed=101, fine=.36, **ANGUILLE, **_tete_anguille(iris=("C8CECC", "E0E4E0", "F4F6F2"), pupil=(.14, .14), veil=.95, veil_col=hexa("E4ECEC"), eye_glow=.5), fins=_nag_anguille(56), paint=_bleme, paint_fin=nag("6A767C", "8E989A", "AEB6B4", "D0D4D0", .7))


# --- Lamproie --------------------------------------------------------------------------------------------------------------

def _sculpt_lamproie(fish, t, y, z, d):
    for k in range(7):                                                                # sept trous d'ouïe
        r = np.hypot(t - .800 - .0165 * k, (y - .004) * .8); d = d + .0042 * bell(r, .0042) * step(.006, .014, z) - .0014 * bell(r - .0062, .0026) * step(.006, .014, z)
    a = np.arctan2(y + .004, z); return smax(d - .0016 * bell(t - .985, .008) * (1 + .5 * np.sin(a * 22)), t - .5 * .0 - 1.0 + (y + .004) * .35, .004)


def _ventouse(fish, t, y, z):
    r = np.hypot((y + .006) / 1.08, z); return np.maximum(r - np.interp(t, [.925, .95, .985, 1.01], [.002, .012, .036, .043]).astype(F), .935 - t) * .7


def _lamproie(fish, c):
    peau_nue(fish, c, "1C1A10", "544A2E", "B0A07A", 107, "100E08", .20, .9, (12, 26, 26)); c.col = mix(c.col, hexa("0E0B07"), marbre(c, 21, 108, .20) * step(.8, .5, c.s) * .6)
    for k in range(7):
        r = np.hypot(c.t - .800 - .0165 * k, (c.y - .004) * .8); c.col = mix(c.col, hexa("2A0A0A"), bell(r, .0048) * .95)
    rim = step(.970, .990, c.t); c.col = mix(c.col, ramp(np.clip(.5 + .4 * c.fine, 0, 1), "4A2A20", "7E4E3C", "A8785E"), rim * .85)


def _dents_ventouse(f):
    for k, (n, r, x) in enumerate(((22, .0345, .984), (18, .0265, .972), (13, .0180, .960), (8, .0100, .948))):          # anneaux de dents cornées
        for i in range(n):
            a = 2 * np.pi * (i + .5 * (k % 2)) / n; y, z = np.cos(a), np.sin(a); f.tooth((x, -.006 + r * 1.08 * y, r * z), (.62, -y * .7, -z * .7), .0085 * (1 + .25 * (k == 3)), .0021, False, "corne", 0)


espece("lamproie", seed=107, fine=.36, cap=.955, tail_end=-.020, top=[(-.03, .006), (0, .0085), (.10, .0200), (.30, .0330), (.60, .0400), (.82, .0400), (.92, .0390), (.97, .0410), (1, .0430)], bot=[(-.03, -.006), (0, -.0085), (.10, -.0210), (.30, -.0340), (.60, -.0410), (.82, -.0410), (.92, -.0430), (.97, -.0500), (1, -.0550)], wid=[(-.03, .0010), (0, .0030), (.10, .0130), (.30, .0270), (.60, .0370), (.82, .0385), (.92, .0390), (.97, .0440), (1, .0470)],
       hollow=_ventouse, cavity_from=.925, cavity_wide=.10, sculpt=_sculpt_lamproie, eye=(.922, .014, .0085), iris=("2A2410", "8E7C38", "E4D088"), veil=.7, room=.02,
       fins=[dor(.560, .400, .040, [(0, .3), (.45, 1), (1, .3)], 26, (30, 50), wear=.7, cols=30), dor(.370, .008, .050, [(0, .3), (.30, 1), (.75, .66), (1, .4)], 40, (32, 56), wear=.8, tears=6, cols=36), ana(.180, .008, .026, [(0, .3), (.6, .7), (1, .5)], 16, (34, 56), wear=.5), cau(.050, 1.0, .010, 36, 13, wear=.5, inset=.010)],
       matters={"corne": along("5E3A14", "B07A30", "E8C47A", rough=.25)}, paint=_lamproie, paint_fin=nag("14120A", "322C1A", "50462C", "706444", .1), extras=_dents_ventouse)
