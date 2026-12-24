"""Les quatorze choses arrachées à l'Étang, une par zone, de la nasse des Roseaux à l'œil du fond."""
from assemblage import (F, TAU, Objet, Part, algue, at, bell, blob, bois, box, bronze, cellules, chain, chair, coquille, corde, cristal, cuir, cyl, ecorce, ell, fer, lathe, line, lueur, nacre, noise, np, oeil, os_, pierre, plank, ring, rot, smax, smin, step, terre, toile, unit, v3, weeds)

R = lambda seed: np.random.default_rng(seed)
P3 = lambda r, a, y: (r * np.cos(a), y, r * np.sin(a))


def nasse():
    """Une nasse d'osier oubliée, éventrée, avec ce qu'elle a pris."""
    prof = [(.10, .52), (.17, .40), (.30, .22), (.36, .0), (.34, -.22), (.26, -.42)]; ps = []
    for i in range(22):
        a = TAU * i / 22
        if i in (3, 4, 5):
            ps.append(line([P3(r * 1.02, a + .10 * j * (i - 4), y) for j, (r, y) in enumerate(prof[:3])], [.010, .009, .005], bois, i, col=(.40, .30, .17))); continue
        ps.append(line([P3(r, a, y) for r, y in prof], .0105, bois, i, col=(.40, .30, .17)))
    for j, y in enumerate(np.linspace(-.40, .46, 17)):
        r = float(np.interp(-y, [-q[1] for q in prof], [q[0] for q in prof])); wave = lambda p, r=r, j=j: np.hypot(np.hypot(p[..., 0], p[..., 2]) - r - .010 * np.sin(11 * np.arctan2(p[..., 2], p[..., 0]) + np.pi * j), p[..., 1]) - .0085
        cut = (lambda p, f=wave: np.where(np.abs(np.arctan2(p[..., 2], p[..., 0]) - TAU * 4 / 22) < .45, .05, f(p))) if 5 < j < 13 else wave
        ps.append(blob(cut, bois, (-r - .03, -.03, -r - .03), (r + .03, .03, r + .03), at(0, y, 0), 60 + j, col=(.36, .26, .14)))
    ps += [blob(lambda p: ring(p, .27, .022, 1), corde, (-.31, -.03, -.31), (.31, .03, .31), at(0, -.43, 0), 90, path=np.array([P3(.27, a, 0) for a in np.linspace(0, TAU, 60)])), line([(.10, .52, 0), (.03, .66, .0), (-.02, .74, 0)], .016, corde, 91), line([(-.10, .52, 0), (-.05, .66, 0), (-.02, .74, 0)], .016, corde, 92)]
    ps += [blob(lambda p: smin(ell(p, (0, 0, 0), (.13, .055, .045)), ell(p, (.17, .0, 0), (.05, .07, .012)), .02) - .004 * np.sin(p[..., 0] * 90), os_, (-.15, -.09, -.06), (.24, .09, .06), at(.02, -.24, -.05) @ rot("z", .5), 93), blob(lambda p: smax(ell(p, (0, 0, 0), (.075, .085, .09)), -np.minimum(ell(np.abs(p) * v3(1, 0, 0) + p * v3(0, 1, 1), (.030, .005, -.075), (.021, .024, .04)), ell(p, (0, -.035, -.08), (.010, .016, .03))), .008), os_, (-.09, -.1, -.11), (.09, .1, .1), at(-.09, -.30, -.06) @ rot("z", -.3), 94)]
    return Objet("nasse", ps, (-.02, .74, 0), .40, 8000, .0068, weeds([P3(.33, a, -.1) for a in (.3, 1.7, 2.6, 4.2, 5.5)], 1, .45))


def charrette():
    """Une roue de charrette et son moyeu, tirés de la vase."""
    ps = [blob(lambda p: np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1]) - .56) - .055, np.abs(p[..., 2]) - .045) + .004 * bell((np.arctan2(p[..., 1], p[..., 0]) * 7 / TAU * 1.0) % 1 - .5, .03), bois, (-.65, -.65, -.06), (.65, .65, .06), None, 1), blob(lambda p: np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1]) - .625) - .012, np.abs(p[..., 2]) - .050), fer, (-.66, -.66, -.07), (.66, .66, .07), None, 2)]
    ps += [blob(lambda p: lathe(np.stack([p[..., 0], p[..., 2], p[..., 1]], -1), [(.02, -.17), (.09, -.16), (.10, -.10), (.135, -.06), (.135, .06), (.10, .10), (.085, .16), (.02, .17)]), bois, (-.16, -.16, -.19), (.16, .16, .19), None, 3)] + [blob(lambda p: np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1]) - .112) - .012, np.abs(np.abs(p[..., 2]) - .10) - .016), fer, (-.14, -.14, -.14), (.14, .14, .14), None, 4)]
    for i in range(12):
        a = TAU * i / 12; m = rot("z", a) @ at(.31, 0, 0)
        if i in (4, 7):
            ps.append(blob(lambda p: smax(box(p, (.10, .026, .020), .012), p[..., 0] - .05 - .03 * noise(p * v3(1, 60, 60), 1, 3), .004), bois, (-.12, -.04, -.04), (.12, .04, .04), rot("z", a) @ at(.20, 0, 0), 20 + i)); continue
        ps.append(blob(lambda p: box(p, (.20, .026, .020), .014), bois, (-.22, -.04, -.04), (.22, .04, .04), m, 20 + i))
    ps += [line([(0, .56, 0), (.02, .70, -.05), (0, .80, 0)], .022, corde, 40), line([(-.05, .60, .05), (0, .50, .07), (.05, .60, .03), (0, .70, -.05)], .018, corde, 41), blob(lambda p: ell(p, (0, 0, 0), (.30, .13, .11)) + .02 * noise(p, 9, 4, 3), terre, (-.33, -.17, -.14), (.33, .17, .14), at(.10, -.52, 0), 42)]
    return Objet("charrette", ps, (0, .80, 0), .55, 7000, .0075, weeds([(-.5, -.2, 0), (-.25, -.5, .04), (.4, -.45, .03), (.55, .1, .02), (0, -.12, -.12)], 3, .42))


def hull(p, L, W, H):
    """Coque de barque : X la longueur, y=0 le plat-bord."""
    t = np.clip(np.abs(p[..., 0]) / L, 0, 1); w = W * np.maximum(1 - t**2.4, .0) ** .75 + .004; y0 = .16 * t**2.2; h = H * (1 - .35 * t**3); v = np.clip((y0 - p[..., 1]) / h, 0, 1); hw = w * np.maximum(1 - v**3.0, 0) ** .55; return np.abs(p[..., 2]) - hw, p[..., 1] - y0, y0 - h - p[..., 1], np.abs(p[..., 0]) - L


def boat(L=.78, W=.24, H=.27, thick=.022, hole=None, seed=0):
    def f(p):
        a, top, bot, end = hull(p, L, W, H); lap = .006 * np.abs(((p[..., 1]) / .048) % 1 - .5); out = np.maximum(np.maximum(a * .85, bot), end); d = np.maximum(np.maximum(out - lap, -(out + thick)), top)
        if hole is not None:
            d = smax(d, -(np.linalg.norm((p - np.asarray(hole[0], F)) * v3(1, 1.3, 1), axis=-1) - hole[1] - .03 * noise(p * v3(.4, 5, 1), 9, 3, 2)), .004)
        return d
    return f


def barque():
    """Une barque noyée, crevée, qui remonte par la proue."""
    M = rot("y", -1.15) @ rot("z", 1.05); ps = [blob(boat(hole=((-.18, -.12, -.22), .15)), bois, (-.82, -.32, -.27), (.82, .20, .27), M, 1, col=(.30, .20, .13))]
    for i, x in enumerate(np.linspace(-.56, .56, 8)):
        t = abs(x) / .78; w = .24 * (1 - t**2.4) ** .75 - .03; y0 = .16 * t**2.2; h = .27 * (1 - .35 * t**3); ps.append(Part(lambda p, x=x, w=w, y0=y0, h=h: np.maximum(np.abs(np.hypot(p[..., 2] / max(w, .02), np.minimum(p[..., 1] - y0, 0) / (h - .02)) - 1) * min(w, h) - .013, np.maximum(np.abs(p[..., 0] - x) - .014, p[..., 1] - y0 - .01)), bois, (x - .03, y0 - h - .03, -w - .04), (x + .03, y0 + .03, w + .04), M, 10 + i))
    ps += [plank((.055, .010, .19), M @ at(-.05, -.05, 0), bois, 30), plank((.05, .010, .16), M @ at(.36, -.02, 0), bois, 31), plank((.05, .010, .15), M @ at(-.42, -.03, .0) @ rot("x", .25), bois, 32)]
    ps += [Part(lambda p, s=s: chain(p, np.array([(x, .16 * (abs(x) / .78) ** 2.2 + .006, s * (.24 * max(1 - (abs(x) / .78) ** 2.4, 0) ** .75 + .003)) for x in np.linspace(-.78, .78, 20)], F), np.full(20, .017, F)), bois, (-.82, -.05, -.28), (.82, .22, .28), M, 40 + s, col=(.42, .13, .10)) for s in (-1, 1)]
    top = (M @ np.array([.76, .16, 0, 1]))[:3]; ps += [line([top, top + (.03, .08, .02), top + (.0, .17, 0)], .020, corde, 50), line([(M @ np.array([.40, -.0, .12, 1]))[:3], (M @ np.array([-.1, .05, .30, 1]))[:3], (M @ np.array([-.75, .02, .25, 1]))[:3]], .016, bois, 51), Part(lambda p: box(p, (.13, .008, .045), .006), bois, (-.15, -.02, -.06), (.15, .02, .06), M @ at(-.82, .02, .25) @ rot("x", .5), 52)]
    w = [(M @ np.array([x, .05, z, 1]))[:3] for x, z in ((-.6, .15), (-.3, -.22), (.1, .23), (.3, -.18), (-.7, -.06))]; return Objet("barque", ps, top + np.array((0, .17, 0)), .45, 9000, .0075, weeds(w, 5, .40))


def cloche(name="cloche", s=1.0):
    """La cloche du village noyé, son joug de bois et son battant."""
    prof = [(.0, .40), (.11, .40), (.17, .37), (.205, .28), (.225, .10), (.265, -.10), (.345, -.27), (.40, -.36)]
    def bell_(p):
        r, y = np.hypot(p[..., 0], p[..., 2]), p[..., 1]; Rr = np.interp(-y, [-q[1] for q in prof], [q[0] for q in prof]); d = np.abs(r - Rr) * .85 - .020 - .016 * step(-.24, -.34, y); a = np.arctan2(p[..., 2], p[..., 0]); band = .007 * (bell(y - .22, .010) + bell(y - .17, .007) + bell(y + .20, .010) + bell(y + .25, .007)) + .006 * step(.1, .5, np.sin(a * 14) * np.sin(y * 95)) * step(.06, .03, np.abs(y - .02)); d = np.maximum(np.maximum(d - band, y - .41), -.37 - y); crack = np.abs(a + 1.9 + .10 * np.sin(y * 40)) * .3 - .005; return np.maximum(d, -np.maximum(crack, y + .08))
    ps = [blob(bell_, bronze, (-.44, -.40, -.44), (.44, .44, .44), None, 1), blob(lambda p: cyl(p, .15, .02), bronze, (-.18, -.03, -.18), (.18, .03, .18), at(0, .40, 0), 2)]
    ps += [blob(lambda p: ring(p, .055, .018, a), bronze, (-.09,) * 3, (.09,) * 3, at(x, .47, z), 3 + i) for i, (x, z, a) in enumerate(((.06, 0, 2), (-.06, 0, 2), (0, .06, 0), (0, -.06, 0)))]
    ps += [blob(lambda p: box(p, (.40, .065, .07), .018) - .03 * step(.30, .10, np.abs(p[..., 0])) * step(0, .03, p[..., 1]), bois, (-.43, -.09, -.1), (.43, .13, .1), at(0, .58, 0), 9), blob(lambda p: cyl(np.stack([p[..., 1], p[..., 0], p[..., 2]], -1), .028, .06), fer, (-.09, -.05, -.05), (.09, .05, .05), at(-.45, .58, 0), 10), blob(lambda p: cyl(np.stack([p[..., 1], p[..., 0], p[..., 2]], -1), .028, .06), fer, (-.09, -.05, -.05), (.09, .05, .05), at(.45, .58, 0), 11)]
    ps += [blob(lambda p: box(p, (.022, .16, .012), .004), fer, (-.04, -.18, -.03), (.04, .18, .03), at(x, .54, -.078), 12 + i) for i, x in enumerate((-.12, .12))]
    ps += [line([(0, .34, 0), (.02, .0, .02), (.04, -.30, .02)], [.016, .020, .024], fer, 15), blob(lambda p: ell(p, (0, 0, 0), (.062, .075, .062)), fer, (-.08,) * 3, (.08,) * 3, at(.045, -.40, .02), 16), line([(.0, .66, 0), (.03, .76, 0), (0, .84, 0)], .024, corde, 17), line([(.30, .52, .07), (.38, .2, .22), (.33, -.1, .32), (.44, -.40, .20)], .013, corde, 18)]
    return Objet(name, ps, (0, .84, 0), .45, 8500, .0078, weeds([(-.36, -.34, .05), (-.2, -.36, -.3), (.25, -.36, .28), (-.34, .52, .04), (.2, .52, -.07)], 7, .42))


def cage():
    """La cage thoracique d'une bête sans nom, côtes ouvertes comme des doigts."""
    spine = [(0, .62, .24), (0, .40, .30), (0, .10, .32), (0, -.20, .29), (0, -.48, .20), (.02, -.66, .08)]; ps = []; path = np.array(line(spine, .05, os_).k["path"])
    for i in range(0, len(path) - 1, 2):
        c = path[i]; r = .058 * (1 - .4 * i / len(path)); ps.append(blob(lambda p, r=r: smin(smin(ell(p, (0, 0, 0), (r, .030, r)), chain(p, [(0, 0, 0), (0, .02, r * 2.3)], [.022, .010]), .02), chain(p * v3(1, 1, 1), [(-r * 1.5, .0, r * .5), (r * 1.5, .0, r * .5)], [.014, .014]), .015), os_, (-.13, -.05, -.10), (.13, .06, .19), at(*c), i))
    for i in range(9):
        y = .50 - .125 * i; w = .36 * np.sin(np.pi * (i + 1.6) / 11.5) + .08; z0 = float(np.interp(-y, [-q[1] for q in spine], [q[2] for q in spine])); 
        for s in (-1, 1):
            if (i, s) in ((3, 1), (6, -1)):
                ps.append(line([(0, y, z0), (s * w * .7, y + .02, z0 - .03), (s * w * 1.02, y - .06, z0 - .22)], [.026, .022, .012], os_, 40 + i)); continue
            ps.append(line([(0, y, z0), (s * w * .7, y + .03, z0 - .02), (s * w * 1.05, y - .05, z0 - .24), (s * w * .85, y - .15, z0 - .46), (s * w * .28, y - .20, z0 - .56)], [.027, .026, .024, .019, .008], os_, 40 + i * 2 + s))
    ps += [line([(0, .62, .24), (.02, .74, .15), (0, .84, .05)], .022, corde, 80), line([(.2, .3, -.1), (.0, .05, -.25), (-.25, -.15, -.12), (-.1, -.4, .1)], .018, corde, 81), blob(lambda p: ell(p, (0, 0, 0), (.09, .12, .08)) + .012 * noise(p, 14, 3, 2), lueur, (-.12, -.15, -.11), (.12, .15, .11), at(0, -.02, .02), 82, col=(.95, .38, .16), glow=.8)]
    ps += [line([(0, -.02 + .1 * a, .02), (.16 * np.cos(b), .1 * a, .02 + .1 * np.sin(b)), (.33 * np.cos(b), .22 * a, .10 * np.sin(b))], [.018, .009, .006], chair, 84 + j) for j, (a, b) in enumerate(((1, .4), (1, 2.6), (-1, 3.6), (-1.4, 5.7)))]
    return Objet("cage", ps, (0, .84, .05), .35, 9000, .0078, weeds([(-.3, .1, -.1), (.35, -.1, -.1), (.1, -.45, -.25), (-.15, .35, -.15)], 9, .40))


def souche():
    """Un saule arraché d'un bloc, racines, terre et pierres comprises."""
    g = R(5); ps = [blob(lambda p: smin(ell(p, (0, .02, 0), (.40, .24, .36)), ell(p, (.05, -.14, 0), (.27, .22, .26)), .1) - .05 * noise(p, 4, 3, 3) - .02 * noise(p, 13, 4, 2), terre, (-.5, -.45, -.46), (.5, .36, .46), None, 1)]
    ps += [blob(lambda p: smax(np.hypot(p[..., 0] + .05 * np.sin(p[..., 1] * 5), p[..., 2]) - (.145 + .14 * step(.28, .0, p[..., 1])) - .026 * np.sin(np.arctan2(p[..., 2], p[..., 0]) * 7 + p[..., 1] * 5), p[..., 1] - .52 - .10 * noise(p * v3(1, 0, 1), 16, 5, 2), .01), ecorce, (-.36, -.02, -.36), (.36, .68, .36), at(0, .10, 0), 2)]
    for i in range(20):
        a = TAU * i / 20 + g.uniform(-.1, .1); l = g.uniform(.45, .85); dy = g.uniform(-.55, -.1); w = g.uniform(-.25, .25); r = g.uniform(.022, .045); ps.append(line([P3(.16, a, .10), P3(.34, a + w * .3, .06), P3(.34 + l * .28, a + w * .7, dy * .4), P3(.30 + l * .50, a + w, dy)], [r, r * .8, r * .5, r * .15], ecorce, 10 + i, bump=.006))
    for i in range(9):
        a = g.uniform(0, TAU); y = g.uniform(-.30, .05); s = g.uniform(.05, .10); ps.append(blob(lambda p, s=s: ell(p, (0, 0, 0), (s, s * .75, s * .9)) + .01 * noise(p, 12, 3, 2), pierre, (-s - .02,) * 3, (s + .02,) * 3, at(*P3(.36, a, y)), 50 + i))
    ps += [blob(lambda p: smax(ell(p, (0, 0, 0), (.070, .08, .085)), -np.minimum(ell(np.abs(p) * v3(1, 0, 0) + p * v3(0, 1, 1), (.028, .005, -.07), (.020, .023, .04)), ell(p, (0, -.034, -.075), (.010, .016, .03))), .008), os_, (-.09, -.1, -.11), (.09, .1, .1), at(.10, -.10, -.38) @ rot("z", .4), 70), line([(.10, .60, 0), (-.05, .72, .06), (0, .84, 0)], .024, corde, 71), line([(.17, .48, 0), (0, .50, -.18), (-.17, .47, 0), (0, .52, .18), (.10, .62, 0)], .020, corde, 72)]
    return Objet("souche", ps, (0, .84, 0), .35, 9500, .0082, weeds([P3(.4, a, .0) for a in (.5, 2.2, 3.9)], 11, .35))


def machoire():
    """Une mâchoire de la Gueule, dents et vieux hameçons plantés."""
    path = [(-.46, .34, .34), (-.50, .06, .24), (-.44, -.20, .02), (-.27, -.36, -.24), (0, -.42, -.36), (.27, -.36, -.24), (.44, -.20, .02), (.50, .06, .24), (.46, .34, .34)]; pp = np.array(line(path, .05, os_).k["path"]); n = len(pp); rr = np.interp(np.linspace(0, 1, n), [0, .1, .3, .5, .7, .9, 1], [.05, .085, .085, .075, .085, .085, .05]).astype(F)
    ps = [blob(lambda p: chain(p, pp.astype(F), rr, 0) - .014 * noise(p, 10, 3, 3), os_, (-.62, -.55, -.48), (.62, .45, .46), None, 1), blob(lambda p: chain(p, (pp + (0, .045, 0)).astype(F)[14:-14], np.full(n - 28, .055, F), 0) - .012 * noise(p, 16, 4, 2), chair, (-.6, -.5, -.48), (.6, .3, .4), None, 2, col=(.42, .15, .14))]
    g = R(8)
    for i in range(12, n - 12, 3):
        c = pp[i]; f = abs(i / (n - 1) - .5) * 2; big = (.20 + .16 * (i % 2)) * (1 - .45 * f) * g.uniform(.85, 1.15); lean = np.array((-c[0] * .22, 0, -c[2] * .12)); ps.append(line([c + (0, .05, 0), c + (0, .05 + big * .55, 0) + lean * .4, c + (0, .05 + big, 0) + lean], [.036, .026, .004], os_, 20 + i, col=(.86, .80, .62)))
    for i, k in enumerate((18, 40, 66)):
        k = min(k, n - 5); c = pp[k] * 1.12; ps.append(line([c + (0, .02, 0), c + (.02, -.08, -.03), c + (.06, -.13, -.02), c + (.10, -.09, 0), c + (.09, -.03, .01)], [.009, .010, .010, .008, .002], fer, 60 + i)); ps.append(line([c + (0, .02, 0), c + (.05, .12, -.04), c + (.0, .22, -.02)], .006, corde, 65 + i))
    ps += [line([(-.46, .34, .34), (-.22, .62, .16), (0, .80, 0)], .022, corde, 70), line([(.46, .34, .34), (.22, .62, .16), (0, .80, 0)], .022, corde, 71)]
    return Objet("machoire", ps, (0, .80, 0), .28, 9000, .0082, weeds([(-.3, -.42, -.2), (.1, -.48, -.35), (.42, -.28, .05)], 13, .40))


def gesier():
    """Un estomac cousu et recousu : quelque chose y brûle encore."""
    def sac(p):
        d = ell(p, (0, -.06, 0), (.42, .46, .36)); d = smin(d, chain(p, [(0, .34, 0), (.05, .52, .02), (.0, .68, 0)], [.14, .085, .07]), .10); d = smin(d, chain(p, [(-.28, -.34, 0), (-.46, -.44, .02), (-.52, -.60, .05)], [.12, .08, .05]), .08)
        for c, r in (((.24, .10, -.26), .13), ((-.22, -.12, -.27), .15), ((.12, -.32, -.24), .12), ((.33, -.18, .05), .13)):
            d = smin(d, np.linalg.norm(p - np.asarray(c, F), axis=-1) - r, .09)
        return d - .022 * noise(p, 6, 3, 3) - .010 * np.sin(p[..., 1] * 34 + 5 * noise(p, 4, 5, 2))
    seam = np.array([(.02 + .05 * np.sin(t * 9), .30 - .74 * t, -1) for t in np.linspace(0, 1, 26)]); 
    for i in range(26):
        z = np.linspace(-.6, 0, 400); d = sac(np.stack([np.full(400, seam[i, 0]), np.full(400, seam[i, 1]), z], -1).astype(F)); seam[i, 2] = z[int(np.argmax(d < 0))]
    ps = [blob(sac, chair, (-.66, -.72, -.52), (.56, .74, .48), None, 1, glow=.42), blob(lambda p: chain(p, seam.astype(F), np.full(26, .014, F)), lueur, (-.12, -.5, -.6), (.14, .36, 0), None, 2, col=(1.0, .45, .15), glow=1.0)]
    for i in range(1, 26, 2):
        c = seam[i]; ps.append(line([c + (-.055, .02, .015), c + (-.02, .0, -.020), c + (.02, .0, -.020), c + (.055, -.02, .015)], .009, corde, 10 + i))
    ps += [line([(0, .60, -.09), (.10, .62, 0), (0, .60, .09), (-.10, .62, 0), (0, .60, -.09)], .022, corde, 50), line([(0, .66, 0), (.02, .78, 0), (0, .88, 0)], .024, corde, 51), blob(lambda p: ring(p, .10, .012, 2), fer, (-.13,) * 3, (.13,) * 3, at(.36, .16, -.20) @ rot("y", -.7), 52), line([(-.16, .02, -.36), (-.20, .20, -.42), (-.12, .30, -.38)], [.012, .012, .002], fer, 53)]
    return Objet("gesier", ps, (0, .88, 0), .10, 9000, .0082, weeds([(-.52, -.58, .05), (.2, -.48, -.1), (.35, -.28, .1)], 15, .28))


def grande_moule():
    """Une moule géante, entrouverte sur sa perle."""
    OUVERT = rot("y", 1.25)
    def valve(p, s):
        q = p * v3(1, 1, s); d = ell(q, (0, 0, 0), (.40, .62, .17)); d = smax(d, -q[..., 2] - .0, .01); d = np.maximum(d, -(d + .034)); g = np.linalg.norm(p * v3(1, 1.2, 1) - v3(0, .70, 0), axis=-1); return d - .010 * np.abs(np.sin(g * 34)) ** 3 * (q[..., 2] > .05)
    ps = []
    for s, a in ((1, .44), (-1, -.44)):
        M = OUVERT @ at(0, .56, 0) @ rot("x", a) @ at(0, -.56, 0); ps.append(blob(lambda p, s=s: valve(p, s), coquille, (-.44, -.66, -.2), (.44, .66, .2), M, 1 + (s > 0), eye=(0, .62, 0))); ps.append(blob(lambda p, s=s: np.maximum(np.abs(ell(p * v3(1, 1, s), (0, 0, 0), (.355, .57, .125))) - .008, -p[..., 2] * s), nacre, (-.38, -.6, -.15), (.38, .6, .15), M, 3 + (s > 0), glow=.30))
    ps += [blob(lambda p: np.linalg.norm(p, axis=-1) - .135, nacre, (-.15,) * 3, (.15,) * 3, OUVERT @ at(-.10, -.26, 0), 6, glow=1.0), blob(lambda p: ell(p, (0, 0, 0), (.25, .34, .07)) - .03 * noise(p, 9, 3, 3) - .012 * np.sin(p[..., 0] * 50), chair, (-.32, -.42, -.13), (.32, .42, .13), OUVERT @ at(0, -.02, .0), 7, col=(.58, .34, .33))]
    g = R(3); ps += [blob(lambda p, s=s: np.linalg.norm(p, axis=-1) - s, nacre, (-s - .01,) * 3, (s + .01,) * 3, OUVERT @ at(g.uniform(-.3, .1), g.uniform(-.45, .05), g.uniform(-.09, .09)), 20 + i, glow=.8) for i, s in enumerate((.04, .032, .05, .028, .036))]
    ps += [line([(0, .58, 0), (.03, .70, 0), (0, .82, 0)], .022, corde, 40), line([(-.12, .46, -.10), (.0, .40, -.16), (.12, .46, -.10)], .016, corde, 41)]
    return Objet("grande_moule", ps, (0, .82, 0), .35, 8500, .0080, weeds([(-.3, -.3, -.2), (.25, -.42, -.22), (.0, -.5, .28), (.36, .0, .15)], 17, .38))


def cristaux():
    """Un bouquet de sel, dur et froid, encore pris dans sa roche."""
    g = R(12); ps = [blob(lambda p: ell(p, (0, 0, 0), (.42, .19, .36)) - .05 * noise(p, 5, 3, 3) - .02 * np.abs(noise(p, 13, 4, 2)), pierre, (-.52, -.30, -.46), (.52, .30, .46), at(0, -.34, 0), 1, col=(.20, .22, .26))]
    spots = [((0, .5, 0), .125, 1.0)] + [((np.cos(a) * t, 1, np.sin(a) * t), r, l) for a, t, r, l in [(TAU * i / 11 + g.uniform(-.2, .2), g.uniform(.30, 1.1), g.uniform(.045, .092), g.uniform(.38, .80)) for i in range(11)]] + [((np.cos(a) * 1.7, .45, np.sin(a) * 1.7), g.uniform(.03, .05), g.uniform(.2, .36)) for a in np.linspace(0, TAU, 9)]
    for i, (d, r, l) in enumerate(spots):
        y = unit(np.array(d, float)); x = unit(np.cross(y, (.3, .1, .9))); M = np.eye(4); M[:3, 0], M[:3, 1], M[:3, 2] = x, y, np.cross(x, y); M[:3, 3] = y * np.array((.22, .0, .20)) + (0, -.34, 0)
        def gem(p, r=r, l=l):
            a = np.arctan2(p[..., 2], p[..., 0]); rho = np.hypot(p[..., 0], p[..., 2]); s = TAU / 6; e = rho * np.cos((a + s / 2) % s - s / 2); return np.maximum(np.maximum(e - r, -p[..., 1] - .06), (p[..., 1] - l) * .55 + e * .8) * .95
        ps.append(blob(gem, cristal, (-r * 1.25, -.08, -r * 1.25), (r * 1.25, l + .02, r * 1.25), M, 5 + i, col=((.55, .84, .92), (.80, .92, .95), (.45, .70, .95))[i % 3], glow=.45 + .25 * (i % 3 == 0)))
    ps += [line([(-.34, -.30, -.25), (-.2, .2, -.22), (0, .55, 0), (0, .84, 0)], .018, corde, 60), line([(.36, -.28, .2), (.2, .25, .2), (.02, .56, .02), (0, .84, 0)], .018, corde, 61)]
    return Objet("cristaux", ps, (0, .84, 0), .10, 8500, .0082)


def couvee():
    """Une grappe d'œufs arrachée au Nid. Ça bouge dedans."""
    g = R(21); pts = []; ps = []
    for i in range(500):
        c = g.uniform((-.40, -.60, -.38), (.40, .42, .38)); w = .40 * np.sin(np.pi * np.clip((c[1] + .72) / 1.28, 0, 1)) ** .8; r = g.uniform(.085, .15)
        if np.hypot(c[0], c[2]) < w and np.hypot(c[0], c[2]) > w - .22 and all(np.linalg.norm(c - q) > (r + s) * .80 for q, s in pts):
            pts.append((c, r))
    for i, (c, r) in enumerate(pts):
        ps.append(blob(lambda p, r=r: ell(p, (0, 0, 0), (r, r * 1.15, r)), egg, (-r - .02, -r * 1.2 - .02, -r - .02), (r + .02, r * 1.2 + .02, r + .02), at(*c) @ rot("y", np.arctan2(-c[0], -c[2])), i, r=r))
    web = lambda p: ell(p, (0, -.06, 0), (.30, .46, .28)) - .05 * noise(p, 6, 3, 3); ps.append(blob(web, chair, (-.38, -.58, -.36), (.38, .48, .36), None, 90, col=(.34, .22, .20)))
    ps += [line([(np.cos(a) * .15, .30, np.sin(a) * .15), (np.cos(a) * .10, .50, np.sin(a) * .1), (0, .66, 0)], [.05, .035, .04], chair, 91 + i, col=(.40, .26, .22)) for i, a in enumerate(np.linspace(0, TAU, 6)[:-1])]
    ps += [line([(x, y, z), (x * 1.15, y - .16, z), (x * 1.05, y - .34, z)], [.022, .009, .014], chair, 100 + i, col=(.55, .42, .30)) for i, (x, y, z) in enumerate(((.2, -.45, -.1), (-.24, -.40, -.12), (.0, -.55, .1), (.34, -.2, .05)))]; ps += [line([(0, .62, 0), (.02, .76, 0), (0, .86, 0)], .024, corde, 110)]
    return Objet("couvee", ps, (0, .86, 0), .04, 9500, .0082)


def egg(q, w, s, k):
    r = np.linalg.norm(q / k["r"], axis=-1); u = -unit(q)[:, 2]; n = noise(q, 12, s % 40, 3); d = unit(q); curl = np.hypot(d[:, 0] * 1.1 - .14 * np.sin(d[:, 1] * 6), d[:, 1]); emb = step(.62, .40, curl) * (u > 0); eye_ = step(.13, .09, np.hypot(d[:, 0] - .16, d[:, 1] - .20)) * (u > 0); vein = np.exp(-(noise(q + .02 * noise(q, 9, 2)[..., None], 16, 4, 2) / .06) ** 2); from_ = np.array([.95, .55, .18], F); c = from_ * (.75 + .3 * n + .3 * np.clip(u, 0, 1))[:, None]; c = c * (1 - .55 * vein * (1 - emb))[:, None]; c = c * (1 - .80 * emb)[:, None] + np.array([.10, .02, .02], F) * emb[:, None]; c = c * (1 - eye_)[:, None] + np.array([1.0, .85, .4], F) * eye_[:, None]
    return c, .12, 0, np.clip(.55 * (1 - emb) * (1 - .6 * vein) + eye_, 0, 1)


egg.h = lambda q, s, k: .0018 * noise(q, 34, s % 40, 2)


def armoire():
    """Une armoire du Grenier. La porte bâille, des yeux de poupées regardent."""
    col = (.30, .16, .09); ps = [plank((.018, .56, .24), at(s * .36, 0, 0), bois, 1 + (s > 0), col=col) for s in (-1, 1)]
    ps += [plank((.38, .020, .26), at(0, y, 0), bois, 4 + i, col=col) for i, y in enumerate((-.55, -.10, .55))] + [plank((.36, .56, .014), at(0, 0, .23), bois, 8, col=(.16, .09, .05))]
    ps += [blob(lambda p: smax(box(p, (.42, .07, .29), .02) - .012 * np.sin(p[..., 1] * 90) * (p[..., 2] < 0), p[..., 1] - .055 - .07 * np.exp(-(p[..., 0] / .16) ** 2), .01), bois, (-.45, -.1, -.33), (.45, .16, .33), at(0, .62, 0), 9, col=col), blob(lambda p: box(p, (.41, .055, .28), .02), bois, (-.44, -.08, -.31), (.44, .08, .31), at(0, -.62, 0), 10, col=col)]
    def door(p):
        d = box(p, (.175, .53, .016), .006); pan = np.minimum(box(p - v3(0, .26, -.016), (.12, .19, .010), .004), box(p - v3(0, -.22, -.016), (.12, .23, .010), .004)); return smax(d, -pan, .006)
    ps += [blob(door, bois, (-.2, -.56, -.04), (.2, .56, .04), at(-.18, 0, -.25), 11, col=(.36, .19, .10)), blob(door, bois, (-.2, -.56, -.04), (.2, .56, .04), at(.36, 0, -.24) @ rot("y", 1.05) @ at(-.18, 0, 0), 12, col=(.36, .19, .10)), blob(lambda p: np.linalg.norm(p, axis=-1) - .024, bronze, (-.04,) * 3, (.04,) * 3, at(-.03, .02, -.29), 13)]
    for i, (x, y, z, s) in enumerate(((.10, -.42, -.02, 1.0), (.24, -.40, .06, .85), (-.03, -.44, .10, .9), (.13, .04, .02, .95), (.27, .06, .08, .8), (.02, .03, .10, .85))):
        M = at(x, y, z) @ rot("y", .1 * (i - 2)) @ rot("z", .18 * (-1) ** i); ps.append(blob(lambda p, s=s: smin(ell(p, (0, .15 * s, 0), (.062 * s, .070 * s, .058 * s)), chain(p, [(0, .08 * s, 0), (0, -.06 * s, 0)], [.030 * s, .075 * s]), .012), doll, (-.10, -.16, -.10), (.10, .26, .10), M, 20 + i, s=s))
    ps += [line([(-.40, .30, -.28), (0, .22, -.32), (.30, .34, -.30), (.41, .30, .0), (.38, .30, .27), (0, .26, .28), (-.40, .3, .27), (-.41, .30, 0), (-.40, .30, -.28)], .018, corde, 40), line([(-.40, .3, 0), (-.2, .74, 0), (0, .90, 0)], .020, corde, 41), line([(.41, .3, 0), (.2, .74, 0), (0, .90, 0)], .020, corde, 42)]
    return Objet("armoire", ps, (0, .90, 0), .30, 9500, .0080, weeds([(-.3, -.66, -.2), (.2, -.66, -.25), (.38, .55, -.2)], 19, .30))


def doll(q, w, s, k):
    z = k["s"]; p = q / z; c = np.tile(np.array([.78, .66, .52], F), (len(q), 1)) * (.9 + .2 * noise(q, 30, 3, 3))[:, None]; body = p[:, 1] < .085; dress = np.array([(.42, .10, .09), (.20, .26, .34), (.35, .30, .14)][s % 3], F); c = np.where(body[:, None], dress * (.8 + .4 * noise(q, 40, 5, 2))[:, None], c); face = (p[:, 2] < -.02) & ~body; e = step(.0165, .0125, np.hypot(np.abs(p[:, 0]) - .024, p[:, 1] - .155)) * face; hair = (p[:, 1] > .185) | ((p[:, 2] > .012) & ~body); c = np.where(hair[:, None], np.array([.16, .09, .05], F), c); mouth = step(.004, .002, np.abs(p[:, 1] - .122)) * step(.022, .018, np.abs(p[:, 0])) * face; c = c * (1 - mouth)[:, None] + np.array([.2, .02, .02], F) * mouth[:, None]; c = c * (1 - e)[:, None] + np.array([1, .22, .10], F) * e[:, None]; return c, .8, 0, e


doll.h = lambda q, s, k: .0012 * noise(q, 80, s % 40, 2)


def foret():
    """Un morceau de la Forêt renversée : le sol en haut, les arbres pendus dessous."""
    g = R(33); ps = [blob(lambda p: smax(ell(p, (0, 0, 0), (.62, .17, .46)), p[..., 1] - .10 - .02 * noise(p * v3(1, 0, 1), 9, 3, 2), .03) - .035 * noise(p, 6, 3, 3), terre, (-.72, -.26, -.56), (.72, .20, .56), at(0, .42, 0), 1)]
    for i, (x, z, l, r) in enumerate(((0, 0, .98, .052), (-.34, -.10, .74, .040), (.33, .08, .80, .043), (-.12, .26, .62, .034), (.16, -.25, .68, .036), (.48, -.12, .5, .028), (-.50, .12, .5, .028))):
        top = np.array((x, .36, z)); lean = g.uniform(-.06, .06, 2); tip = top + (lean[0], -l, lean[1]); ps.append(line([top + (0, .06, 0), top * .6 + tip * .4 + (.015, 0, .01), tip], [r, r * .7, r * .15], ecorce, 5 + i, bump=.005))
        for j in range(9):
            f = .30 + .66 * j / 9; c = top * (1 - f) + tip * f; a = j * 2.4 + i; b = (1 - f) * .34 * l + .07; ps.append(line([c, c + (np.cos(a) * b * .6, -.03, np.sin(a) * b * .6), c + (np.cos(a) * b, .05, np.sin(a) * b)], [r * .42 * (1 - f * .6), r * .22, .004], ecorce, 20 + i * 9 + j)); ps.append(blob(lambda p, b=b: ell(p, (0, 0, 0), (b * .58, .050, b * .58)) + .030 * noise(p, 17, 5, 3), feuille, (-b * .7 - .02, -.09, -b * .7 - .02), (b * .7 + .02, .09, b * .7 + .02), at(*(c + np.array((np.cos(a) * b * .8, .03, np.sin(a) * b * .8)))), 100 + i * 9 + j))
    for i in range(14):
        a = TAU * i / 14 + g.uniform(-.2, .2); ps.append(line([P3(.40, a, .46), P3(.52, a, .56), P3(.56 + .1 * g.random(), a + .2, .66 + .1 * g.random())], [.022, .013, .004], ecorce, 180 + i))
    ps += [line([P3(.45, a, .48), P3(.22, a, .74), (0, .92, 0)], .017, corde, 200 + i) for i, a in enumerate((.6, 2.7, 4.8))]
    return Objet("foret", ps, (0, .92, 0), .12, 10500, .0084)


def feuille(q, w, s, k):
    n = noise(q, 30, s % 40, 3); return np.array([.13, .23, .19], F) * (1 + .5 * n)[:, None] + np.array([.10, .16, .12], F) * step(.05, .25, w)[:, None], .8, 0, .16 * np.clip(n, 0, 1)


feuille.h = lambda q, s, k: .010 * noise(q, 60, s % 40, 2)


def oeil_noye():
    """L'Œil du fond, arraché avec ses paupières et ses nerfs. Il te suit."""
    def lid(p):
        r = np.linalg.norm(p, axis=-1); almond = np.where(p[..., 2] < 0, .30 * (1 - np.hypot(p[..., 0] / .43, (p[..., 1] - .02) / .25)), -.1)
        return smax(np.maximum(np.abs(r - .475) - .050, .435 - r), almond, .03) - .014 * noise(p, 7, 3, 3) - .008 * np.sin(np.hypot(p[..., 0], p[..., 1] * 1.7) * 70) * (p[..., 2] < 0)
    ps = [blob(lambda p: np.linalg.norm(p, axis=-1) - .43 - .02 * np.exp(-((np.hypot(p[..., 0], p[..., 1]) / .2) ** 2)) * (p[..., 2] < 0), oeil, (-.47, -.47, -.47), (.47, .47, .47), None, 1, r=.56), blob(lid, chair, (-.56,) * 3, (.56,) * 3, None, 2, col=(.30, .13, .13))]
    g = R(4)
    for i in range(16):
        a = TAU * i / 16 + g.uniform(-.1, .1); l = g.uniform(.35, .75); d = np.array((np.cos(a) * .7, np.sin(a) * .55, .5)); ps.append(line([d * .5 + (0, 0, .15), d * (.6 + l * .3) + (0, -.05, .20), d * (.65 + l * .5) + (g.uniform(-.1, .1), -.22 * l, .22), d * (.6 + l * .6) + (g.uniform(-.1, .1), -.60 * l, .18)], [.050, .030, .018, .005], chair, 10 + i, col=(.42, .12, .12), glow=.12))
    for i in range(15):
        a = np.pi * (i + .5) / 15; x, y = .43 * np.cos(a), .02 + .25 * np.sin(a); z = -np.sqrt(max(.50**2 - x * x - y * y, 0)); c = np.array((x, y, z)); ps.append(line([c, c + (x * .10, .07, -.05), c + (x * .22, .15, -.05)], [.013, .009, .002], fer, 40 + i))
    ps += [line([(0, .40, .20), (.04, .64, .10), (0, .84, 0)], [.06, .035, .03], chair, 60, col=(.42, .12, .12)), line([(-.05, .60, .1), (.06, .64, .02), (.05, .58, .18), (-.05, .62, .12), (0, .84, 0)], .018, corde, 61)]
    return Objet("oeil_noye", ps, (0, .84, 0), .06, 10000, .0084)


OBJETS = {o.name: o for o in (f() for f in (nasse, charrette, barque, cloche, cage, souche, machoire, gesier, grande_moule, cristaux, couvee, armoire, foret, oeil_noye))}
