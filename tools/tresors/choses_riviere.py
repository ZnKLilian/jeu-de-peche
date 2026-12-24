"""Les quatorze choses arrachées à la Rivière, une par zone, du tronc du Courant au cœur de la Source."""
from assemblage import (F, TAU, Objet, Part, algue, at, bell, blob, bois, box, bronze, cellules, chain, chair, chance, corde, cristal, cuir, cyl, ecorce, ell, fer, lathe, line, lueur, noise, np, os_, papier, pierre, plank, ring, rot, smax, smin, step, terre, toile, tone, unit, v3, verre, weeds)
from choses_etang import P3, R, boat, feuille


def tronc():
    """Un tronc flotté, sa branche morte et la lanterne qu'on y avait pendue."""
    g = R(2); path = [(-.10, .60, .02), (.0, .25, 0), (.03, -.15, .02), (-.04, -.62, 0)]; ps = [line(path, [.125, .145, .15, .19], ecorce, 1, bump=.006), blob(lambda p: cyl(p, .118, .012, .004), bois, (-.14, -.03, -.14), (.14, .03, .14), at(-.10, .605, .02) @ rot("z", .15), 2, col=(.46, .34, .20))]
    for i, (y, a, l, r) in enumerate(((.38, .3, .52, .052), (.10, 2.6, .44, .045), (-.18, 4.4, .38, .042), (.46, 3.9, .26, .035))):
        c = np.array((np.interp(-y, [-.60, -.25, .15, .62], [-.10, 0, .03, -.04]), y, 0)); d = np.array((np.cos(a), .35, np.sin(a))); e = c + d * l; ps.append(line([c, c + d * l * .55 + (0, -.03, 0), e], [r, r * .7, r * .30], ecorce, 5 + i, bump=.008))
        for j in range(3):
            b = a + g.uniform(-.9, .9); q = c + d * l * (.5 + .2 * j); ps.append(line([q, q + (np.cos(b) * .10, .08, np.sin(b) * .10), q + (np.cos(b) * .17, .20, np.sin(b) * .17)], [r * .4, r * .25, .005], ecorce, 20 + i * 3 + j))
    for i in range(9):
        a = TAU * i / 9; ps.append(line([P3(.13, a, -.55), P3(.24, a, -.68), P3(.36 + .08 * g.random(), a + .2, -.74 + .1 * g.random())], [.05, .030, .007], ecorce, 40 + i))
    lamp = np.array((.42, .28, .15)); ps += [line([lamp + (0, .23, 0), lamp + (0, .12, 0)], .010, corde, 60), blob(lambda p: lathe(p, [(.0, -.12), (.055, -.12), (.058, -.10), (.03, -.095)]), fer, (-.07, -.14, -.07), (.07, -.08, .07), at(*lamp), 61), blob(lambda p: lathe(p, [(.058, .055), (.062, .065), (.03, .10), (.0, .11)]), fer, (-.08, .03, -.08), (.08, .13, .08), at(*lamp), 62), blob(lambda p: ell(p, (0, -.02, 0), (.042, .078, .042)), lueur, (-.06, -.11, -.06), (.06, .07, .06), at(*lamp), 63, glow=1.0)] + [line([lamp + P3(.048, a, -.10), lamp + P3(.054, a, -.02), lamp + P3(.048, a, .06)], .007, fer, 64 + i) for i, a in enumerate((.4, 1.97, 3.54, 5.1))]
    ps += [line([(-.10, .52, -.13), (.05, .50, -.10), (.04, .50, .12), (-.22, .54, .10), (-.24, .56, -.06), (-.10, .52, -.13)], .020, corde, 70), line([(-.05, .53, -.10), (-.08, .72, 0), (0, .84, 0)], .021, corde, 71)]
    return Objet("tronc", ps, (0, .84, 0), .65, 8500, .0078, weeds([(-.05, .1, -.15), (.4, .42, .1), (-.35, .2, .2), (.05, -.3, -.17), (-.1, -.3, .2)], 21, .42))


def lessive():
    """Le baquet des lavandières et le linge qui n'a jamais séché."""
    ps = [blob(lambda p: np.where(p[..., 1] > -.10, np.maximum(np.abs(np.hypot(p[..., 0], p[..., 2]) - (.34 + .10 * p[..., 1])) - .022 - .004 * np.sin(np.arctan2(p[..., 2], p[..., 0]) * 22), p[..., 1] - .17), np.maximum(np.hypot(p[..., 0], p[..., 2]) - .335, -.145 - p[..., 1])), bois, (-.42, -.18, -.42), (.42, .21, .42), at(0, .16, 0) @ rot("x", -.35), 1)]
    ps += [blob(lambda p, r=r: np.maximum(np.abs(np.hypot(p[..., 0], p[..., 2]) - r) - .010, np.abs(p[..., 1]) - .020), fer, (-r - .02, -.03, -r - .02), (r + .02, .03, r + .02), at(0, .16, 0) @ rot("x", -.35) @ at(0, y, 0), 2 + i) for i, (r, y) in enumerate(((.385, .10), (.362, -.07)))]
    def sheet(cx, cz, w, y0, y1, ph, th=.012):
        def f(p):
            y = p[..., 1]; t = np.clip((y0 - y) / (y0 - y1), 0, 1); W = w * (.55 + .75 * t); u = p[..., 0] - cx - .05 * np.sin(t * 5 + ph); z = cz + (.045 + .05 * t) * np.sin(u * 26 / (.8 + .6 * t) + ph) + .05 * np.sin(t * 4 + ph); d = np.abs(p[..., 2] - z) * .55 - th; hem = y1 + .05 * np.sin(u * 17 + ph) + .10 * noise(np.stack([u * 0 + 1, u, u * 0], -1), 9, 3, 2); return np.maximum(np.maximum(d, np.abs(u) - W), np.maximum(hem - y, y - y0))
        return Part(f, toile, (cx - w * 1.4 - .08, y1 - .14, cz - .22), (cx + w * 1.4 + .08, y0 + .02, cz + .22), None, int(ph * 10))
    ps += [sheet(-.10, -.34, .20, .26, -.62, .4), sheet(.24, -.24, .15, .24, -.42, 1.9), sheet(-.05, .30, .22, .20, -.70, 3.1), sheet(-.33, .02, .10, .20, -.36, 5.0)]
    ps += [blob(lambda p: ell(p, (0, 0, 0), (.30, .13, .28)) - .05 * noise(p, 7, 3, 3) - .02 * np.abs(noise(p, 14, 4, 2)), toile, (-.38, -.24, -.36), (.38, .24, .36), at(0, .28, 0) @ rot("x", -.35), 20), plank((.20, .012, .065), at(.24, .44, -.05) @ rot("z", .9), bois, 21), blob(lambda p: cyl(p, .020, .12), bois, (-.03, -.14, -.03), (.03, .14, .03), at(.08, .27, -.08) @ rot("z", .9 - np.pi / 2), 22)]
    ps += [line([P3(.38, a, .22), P3(.22, a, .52), (0, .82, 0)], .017, corde, 30 + i) for i, a in enumerate((.5, 2.6, 4.7))]
    return Objet("lessive", ps, (0, .82, 0), .25, 9500, .0080, weeds([(.3, .0, .3), (-.36, .02, -.2), (.38, .05, -.1)], 23, .45))


def roue():
    """La roue du moulin, encore moussue, qui voudrait tourner."""
    sw = lambda p: np.stack([p[..., 0], p[..., 2], p[..., 1]], -1); ps = []
    for i, z in enumerate((-.17, .17)):
        ps.append(blob(lambda p: np.maximum(np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1]) - .56) - .055, np.abs(p[..., 2]) - .022), .004 - np.abs(((np.arctan2(p[..., 1], p[..., 0]) / TAU * 8) % 1 - .5)) * .4), bois, (-.64, -.64, -.04), (.64, .64, .04), at(0, 0, z), 1 + i))
        for j in range(8):
            if (i, j) != (0, 5):
                ps.append(plank((.24, .024, .018), at(0, 0, z) @ rot("z", TAU * j / 8 + .39) @ at(.30, 0, 0), bois, 10 + i * 8 + j))
    for j in range(16):
        if j in (4, 11):
            continue
        ps.append(plank((.085, .012, .185 if j != 7 else .10), rot("z", TAU * j / 16) @ at(.585, 0, 0 if j != 7 else .08), bois, 30 + j)); ps.append(plank((.018, .10, .175), rot("z", TAU * (j + .5) / 16) @ at(.505, 0, 0), bois, 50 + j))
    ps += [blob(lambda p: cyl(sw(p), .085, .40, .012), bois, (-.11, -.11, -.43), (.11, .11, .43), None, 70)] + [blob(lambda p: np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1]) - .09) - .012, np.abs(p[..., 2]) - .018), fer, (-.12, -.12, -.03), (.12, .12, .03), at(0, 0, z), 71 + i) for i, z in enumerate((-.36, -.20, .20, .36))]
    ps += [line([(0, .56, -.22), (.03, .72, -.05), (0, .84, 0)], .021, corde, 80), line([(0, .56, .22), (-.03, .72, .05), (0, .84, 0)], .021, corde, 81), line([(-.05, .62, -.24), (0, .50, -.22), (0, .50, .22), (.05, .62, .24), (0, .64, 0), (-.05, .62, -.24)], .018, corde, 82)]
    return Objet("roue", ps, (0, .84, 0), .60, 9500, .0080, weeds([(-.5, -.3, -.15), (-.2, -.58, .1), (.2, -.58, -.12), (.5, -.3, .1), (0, -.08, -.3), (.58, .0, 0)], 25, .38))


def arche():
    """Un morceau du pont rompu, avec son parapet et sa croix."""
    def blocks(p):
        r = np.hypot(p[..., 0], p[..., 1] + .55); a = np.arctan2(p[..., 0], p[..., 1] + .55); d = np.maximum(np.maximum(np.abs(r - .70) - .10, np.abs(p[..., 2]) - .24), np.abs(a + .08) - .80 - .06 * noise(p * v3(.2, 1, 1), 7, 3, 2)); joint = np.minimum((.5 - np.abs(((a / .185) % 1) - .5)) * .13, (.5 - np.abs(((p[..., 2] / .16 + .5 * (np.floor(a / .185) % 2)) % 1) - .5)) * .16); return d + .014 * step(.016, .004, joint) - .008 * noise(p, 13, 4, 3)
    ps = [blob(blocks, pierre, (-.66, -.35, -.30), (.62, .30, .30), None, 1), blob(lambda p: smax(box(p, (.52, .10, .24), .02), np.abs(p[..., 0] + .05) - .46 - .05 * noise(p * v3(.1, 1, 1), 8, 5, 2), .01) + .012 * step(.012, .003, (.5 - np.abs(((p[..., 0] / .19) % 1) - .5)) * .19) - .008 * noise(p, 12, 4, 3), pierre, (-.6, -.14, -.28), (.6, .14, .28), at(0, .30, 0), 2, col=(.36, .37, .34))]
    for i, z in enumerate((-.20, .20)):
        ps.append(blob(lambda p, s=i: smax(box(p, (.44, .085, .045), .015), p[..., 0] - .22 * (1 - s) - .16 - .05 * noise(p * v3(.1, 1, 1), 11, 5, 2), .01) + .010 * step(.012, .003, (.5 - np.abs(((p[..., 0] / .22 + .3) % 1) - .5)) * .22) - .006 * noise(p, 14, 4, 3), pierre, (-.48, -.12, -.08), (.48, .12, .08), at(-.04, .48, z), 3 + i))
    ps += [blob(lambda p: np.minimum(box(p, (.028, .17, .026), .008), box(p - v3(0, .05, 0), (.095, .027, .026), .008)) - .004 * noise(p, 20, 4, 2), pierre, (-.12, -.2, -.05), (.12, .2, .05), at(-.30, .72, -.20) @ rot("z", .10), 8, col=(.50, .49, .44)), blob(lambda p: ell(p, (0, 0, 0), (.15, .10, .13)) - .03 * noise(p, 8, 5, 3), terre, (-.2, -.14, -.18), (.2, .14, .18), at(.42, -.12, .0), 9)]
    ps += [line([(x, .20, z), (x * 1.02, .50, z * 1.3), (x * .5, .68, z * .7), (0, .88, 0)], .020, corde, 20 + i) for i, (x, z) in enumerate(((.18, -.27), (.20, .27), (-.22, .27), (-.10, -.27)))]
    return Objet("arche", ps, (0, .88, 0), .70, 8500, .0080, weeds([(-.5, -.18, -.2), (-.3, .0, .0), (0, .06, -.2), (.3, .0, .1), (.5, -.2, -.1), (.1, .06, .2)], 27, .45))


def barque_passeur():
    """Une barque du Passeur, noire, sa lanterne au crâne encore allumée."""
    M = rot("y", -1.05) @ rot("z", .80); f = boat(.80, .185, .20, .020); ps = [blob(f, bois, (-.84, -.28, -.22), (.84, .22, .22), M, 1, col=(.10, .085, .08))] + [plank((.045, .009, .13), M @ at(x, -.02, 0), bois, 5 + i, col=(.13, .10, .09)) for i, x in enumerate((-.35, .05, .40))]
    ps += [Part(lambda p, s=s: chain(p, np.array([(x, .16 * (abs(x) / .80) ** 2.2 + .006, s * (.185 * max(1 - (abs(x) / .80) ** 2.4, 0) ** .75 + .003)) for x in np.linspace(-.80, .80, 18)], F), np.full(18, .014, F)), bronze, (-.84, -.04, -.22), (.84, .2, .22), M, 10 + s) for s in (-1, 1)]
    w = lambda *q: (M @ np.array([*q, 1.0]))[:3]; ps += [line([w(.76, .15, 0), w(.86, .32, 0), w(.76, .46, 0), w(.66, .42, 0)], [.022, .018, .015, .012], bois, 20, col=(.10, .085, .08)), line([w(.66, .42, 0), w(.66, .42, 0) - (0, .10, 0)], .008, fer, 21)]
    c = w(.66, .42, 0) - np.array((0, .19, 0)); ps += [blob(lambda p: smax(smax(ell(p, (0, 0, 0), (.080, .092, .098)), -np.minimum(ell(np.abs(p) * v3(1, 0, 0) + p * v3(0, 1, 1), (.032, .005, -.085), (.023, .026, .05)), ell(p, (0, -.038, -.088), (.011, .018, .04))), .008), -ell(p, (0, 0, 0), (.062, .072, .078)), .004), os_, (-.1, -.11, -.12), (.1, .11, .12), at(*c), 22), blob(lambda p: ell(p, (0, 0, 0), (.052, .060, .062)), lueur, (-.07,) * 3, (.07,) * 3, at(*c), 23, col=(.62, .95, .80), glow=1.0)]
    ps += [blob(lambda p: cyl(p, .026, .004, .002), bronze, (-.035, -.01, -.035), (.035, .01, .035), M @ at(-.1 + .06 * (i % 5), -.165 + .012 * (i % 3), -.04 + .04 * (i % 3)) @ rot("x", .4 * i) @ rot("z", .7 * i), 30 + i) for i in range(12)]
    ps += [line([w(.05, -.03, .20), w(-.30, .05, .26), w(-.80, .10, .26)], .014, bois, 50, col=(.13, .10, .09)), Part(lambda p: box(p, (.12, .007, .040), .005), bois, (-.14, -.02, -.06), (.14, .02, .06), M @ at(-.86, .10, .26), 51, col=(.13, .10, .09)), line([w(.5, .08, -.12), w(.5, .08, -.12) * .4 + (0, .52, 0), (0, .88, 0)], .018, corde, 52), line([w(-.4, .06, .15), w(-.4, .06, .15) * .5 + (0, .55, 0), (0, .88, 0)], .018, corde, 53), line([w(.5, .08, .12), w(.5, .08, .12) * .4 + (0, .52, 0), (0, .88, 0)], .018, corde, 54)]
    return Objet("barque_passeur", ps, (0, .88, 0), .25, 9500, .0080, weeds([w(-.5, -.1, .1), w(-.2, -.2, -.05), w(.2, -.2, .05)], 29, .40))


def face(p, s):
    """Visage d'un noyé, sorti de la pierre."""
    q = p / s; m = np.stack([np.abs(q[..., 0]), q[..., 1], q[..., 2]], -1); d = ell(q, (0, 0, 0), (.72, 1.0, .55)); d = smax(d, -ell(m, (.28, .14, -.52), (.20, .13, .20)), .08); d = smin(d, chain(q, [(0, .22, -.50), (0, -.12, -.72)], [.07, .12]), .08); d = smax(d, -ell(q, (0, -.48, -.46), (.17, .22, .24)), .06); d = smin(d, chain(m, [(.08, .30, -.52), (.42, .26, -.38)], [.07, .05]), .08); return d * s


def mur():
    """Un pan du Mur des noyés. Les visages n'en sont pas tous de pierre."""
    def slab(p):
        d = box(p, (.52, .56, .13), .02); d = smax(d, np.abs(p[..., 0]) + .30 * np.abs(p[..., 1] - .1) - .56 - .07 * noise(p * v3(1, 1, .1), 5, 3, 3), .01); row = np.floor(p[..., 1] / .15); u = p[..., 0] / .26 + .5 * (row % 2); j = np.minimum((.5 - np.abs(p[..., 1] / .15 - row - .5)) * .15, (.5 - np.abs(u % 1 - .5)) * .26); return d + .018 * step(.016, .004, j) - .010 * noise(p, 12, 4, 3)
    spots = [(-.26, .30, .15), (.10, .36, .13), (.32, .10, .15), (-.10, .02, .17), (-.36, -.12, .12), (.16, -.22, .15), (-.18, -.34, .14), (.38, -.36, .12)]; g = R(6); ps = [blob(slab, pierre, (-.62, -.62, -.18), (.62, .62, .18), None, 1, col=(.33, .35, .34))]
    for i, (x, y, s) in enumerate(spots):
        ps.append(blob(lambda p, s=s: face(p, s), pierre, (-s, -s * 1.1, -s), (s, s * 1.1, s), at(x, y, -.13) @ rot("z", g.uniform(-.35, .35)) @ rot("x", g.uniform(-.2, .1)), 5 + i, col=(.50, .50, .46))); 
        if i in (2, 3, 6):
            ps += [blob(lambda p: np.linalg.norm(p, axis=-1) - .022, lueur, (-.03,) * 3, (.03,) * 3, at(x + sx * .28 * s, y + .14 * s, -.13 - .36 * s), 30 + i * 2 + (sx > 0), col=(.60, .95, .85), glow=1.0) for sx in (-1, 1)]
    for i, (x, y, a) in enumerate(((.02, -.05, .5), (-.42, .16, 2.4), (.44, -.12, -.3), (.0, -.46, -1.2), (-.05, .52, 1.5))):
        d = np.array((np.cos(a) * .10, np.sin(a) * .10, -.16)); c = np.array((x, y, -.10)); e = c + d; ps.append(line([c, c + d * .6 + (0, .02, 0), e], [.040, .032, .030], pierre, 50 + i, col=(.52, .52, .48))); ps += [line([e, e + d * .30 + np.array((np.cos(a + b) * .05, np.sin(a + b) * .05, 0)), e + d * .42 + np.array((np.cos(a + b) * .085, np.sin(a + b) * .085, .02))], [.017, .014, .010], pierre, 60 + i * 5 + j, col=(.52, .52, .48)) for j, b in enumerate((-.8, -.35, .05, .45, 1.1))]
    ps += [line([(s * .30, .52, -.17), (s * .26, .66, 0), (0, .88, 0)], .022, corde, 100 + s) for s in (-1, 1)] + [line([(s * .30, .52, .17), (s * .26, .66, 0)], .022, corde, 104 + s) for s in (-1, 1)]
    return Objet("mur", ps, (0, .88, 0), .55, 10500, .0082, weeds([(-.45, -.35, -.15), (-.1, -.55, -.12), (.2, -.55, -.1), (.46, -.45, -.1), (-.3, .1, -.2)], 31, .36))


def porte():
    """La porte de l'Autre Rive. Elle est entrebâillée, et ce n'est pas la nuit derrière."""
    col = (.19, .13, .10); ps = []
    for s in (-1, 1):
        ps.append(blob(lambda p: box(p, (.075, .56, .10), .015) + .012 * step(.012, .003, (.5 - np.abs((p[..., 1] / .17) % 1 - .5)) * .17) - .007 * noise(p, 13, 4, 3), pierre, (-.1, -.6, -.13), (.1, .6, .13), at(s * .40, -.06, 0), 1 + (s > 0)))
    ps.append(blob(lambda p: np.maximum(np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1]) - .40) - .075, np.abs(p[..., 2]) - .10), -p[..., 1]) + .012 * step(.012, .003, (.5 - np.abs((np.arctan2(p[..., 1], p[..., 0]) / .35) % 1 - .5)) * .14) - .007 * noise(p, 13, 4, 3), pierre, (-.5, -.02, -.13), (.5, .5, .13), at(0, .30, 0), 4)); ps.append(blob(lambda p: box(p, (.50, .05, .15), .015) - .008 * noise(p, 12, 4, 3), pierre, (-.53, -.08, -.18), (.53, .08, .18), at(0, -.62, 0), 5))
    def leaf(p, s):
        d = np.maximum(np.abs(p[..., 2]) - .020, np.maximum(np.abs(p[..., 0] - .165) - .160, np.maximum(-.88 - p[..., 1], p[..., 1] - np.sqrt(np.maximum(.325**2 - (.325 - p[..., 0]) ** 2, 0)))) * .8); return d + .008 * step(.010, .002, (.5 - np.abs((p[..., 0] / .08) % 1 - .5)) * .08)
    for s, a in ((-1, .18), (1, .95)):
        M = at(s * .325, .30, .02) @ rot("y", (np.pi if s > 0 else 0) + s * a); ps.append(blob(lambda p: leaf(p, 1), bois, (-.02, -.92, -.05), (.35, .36, .05), M, 7 + (s > 0), col=col)); ps += [blob(lambda p: box(p, (.13, .018, .030), .005), fer, (-.15, -.03, -.05), (.15, .03, .05), M @ at(.15, y, 0), 10 + i + 5 * (s > 0)) for i, y in enumerate((-.70, -.30, .08))] + [blob(lambda p: ring(p, .036, .009, 2), bronze, (-.05,) * 3, (.05,) * 3, M @ at(.27, -.32, -.03 if s < 0 else .03), 22 + (s > 0))]
    ps += [blob(lambda p: np.maximum(np.abs(p[..., 2]) - .008, np.maximum(np.abs(p[..., 0]) - .315, np.maximum(-.88 - p[..., 1], p[..., 1] - np.sqrt(np.maximum(.315**2 - p[..., 0] ** 2, 0))))), lueur, (-.34, -.9, -.02), (.34, .34, .02), at(0, .30, .075), 30, col=(.72, .93, .98), glow=.85), blob(lambda p: smax(ell(p, (0, 0, 0), (.062, .072, .06)), -np.minimum(ell(np.abs(p) * v3(1, 0, 0) + p * v3(0, 1, 1), (.025, .005, -.05), (.018, .021, .03)), ell(p, (0, -.03, -.055), (.009, .015, .02))), .006), os_, (-.08,) * 3, (.08,) * 3, at(0, .70, -.10), 31)]
    ps += [line([(s * .36, .52, -.12), (s * .20, .80, 0), (0, .96, 0)], .020, corde, 40 + s) for s in (-1, 1)]
    return Objet("porte", ps, (0, .96, 0), .50, 9500, .0082, weeds([(-.4, -.66, -.12), (.4, -.66, -.12), (0, -.66, -.12), (-.42, .2, -.1), (.30, .60, -.1)], 33, .36))


def fontaine():
    """La vasque des Jardins noyés, ses roses fleurissent sous l'eau."""
    ps = [blob(lambda p: lathe(p, [(.0, -.62), (.24, -.62), (.25, -.55), (.13, -.48), (.085, -.30), (.12, -.16), (.10, -.10), (.0, -.08)]) - .006 * np.sin(np.arctan2(p[..., 2], p[..., 0]) * 10) * (p[..., 1] > -.5) - .005 * noise(p, 14, 3, 3), pierre, (-.29, -.66, -.29), (.29, -.04, .29), None, 1, col=(.52, .52, .47)), blob(lambda p: lathe(p, [(.03, -.12), (.20, -.09), (.38, .02), (.47, .14), (.50, .15)], .030) - .012 * np.abs(np.sin(np.arctan2(p[..., 2], p[..., 0]) * 9)) * step(-.05, .08, p[..., 1]) - .005 * noise(p, 14, 3, 3), pierre, (-.56, -.18, -.56), (.56, .20, .56), None, 2, col=(.52, .52, .47)), blob(lambda p: np.maximum(np.hypot(p[..., 0], p[..., 2]) - .44, np.abs(p[..., 1] - .10 - .012 * noise(p * v3(1, 0, 1), 8, 3, 2)) - .018), lueur, (-.46, .05, -.46), (.46, .15, .46), None, 3, col=(.30, .75, .68), glow=.55), blob(lambda p: smin(lathe(p, [(.0, .05), (.07, .06), (.045, .20), (.06, .34), (.0, .36)]), lathe(p, [(.02, .33), (.10, .37), (.17, .45)], .018), .02), pierre, (-.21, .02, -.21), (.21, .49, .21), None, 4, col=(.52, .52, .47))]
    g = R(9)
    for i in range(11):
        a = TAU * i / 11 + g.uniform(-.2, .2); r0 = .40; e = np.array(P3(g.uniform(.44, .62), a, g.uniform(-.38, .06))); ps.append(line([P3(.10, a, .10), P3(r0, a, .20 + g.uniform(0, .1)), P3(.56, a + .1, .08), e], [.014, .014, .011, .006], ecorce, 10 + i, col=(.16, .20, .10)))
        for j, c in enumerate((e, np.array(P3(r0 + .05, a + .05, .23)))):
            s = g.uniform(.050, .080); ps.append(blob(lambda p, s=s: rose_sdf(p / s) * s, rose, (-s * 1.2,) * 3, (s * 1.2,) * 3, at(*c) @ rot("x", g.uniform(-1.3, -.4)) @ rot("y", g.uniform(0, 6)), 30 + i * 2 + j, s=s))
    ps += [line([P3(.50, a, .14), P3(.30, a, .52), (0, .86, 0)], .016, corde, 70 + i) for i, a in enumerate((.3, 2.4, 4.5))]
    return Objet("fontaine", ps, (0, .86, 0), .30, 10000, .0082, weeds([P3(.5, a, .1) for a in (.9, 3.2, 5.2)], 35, .45))


def rose_sdf(q):
    a = np.arctan2(q[..., 2], q[..., 0]); r = np.hypot(q[..., 0], q[..., 2]); sp = np.abs(((r * 3.2 - a * 5 / TAU * .8 + .15 * np.sin(a * 5)) % 1) - .5) * .30; return np.maximum(np.maximum(ell(q, (0, -.1, 0), (1.0, .75, 1.0)) * .9, .07 - sp - .15 * step(.2, 0, r)), -q[..., 1] - .55)


def rose(q, w, s, k):
    p = q / k["s"]; r = np.hypot(p[:, 0], p[:, 2]); base = np.array([(.72, .10, .14), (.80, .62, .55), (.55, .08, .22)][s % 3], F); c = tone(base, .55 + .55 * np.clip(p[:, 1] + r * .5, 0, 1.2)); return c, .5, 0, .30 * np.clip(1 - r, 0, 1)


rose.h = lambda q, s, k: .001 * noise(q, 60, 3, 2)


def registre():
    """Le Registre, ouvert à une page que personne n'aurait dû lire."""
    M = rot("x", -1.05); ps = [plank((.29, .020, .42), M @ at(s * .30, -.075, 0) @ rot("z", s * .16), cuir, 1 + (s > 0), r=.012, warp=0) for s in (-1, 1)]; ps.append(blob(lambda p: np.maximum(np.hypot(p[..., 0], p[..., 1]) - .055, np.abs(p[..., 2]) - .42), cuir, (-.07, -.07, -.45), (.07, .07, .45), M @ at(0, -.10, 0), 3))
    def pages(p):
        x = np.abs(p[..., 0]); top = .035 + .085 * np.exp(-((x - .13) / .13) ** 2) - .10 * np.maximum(x - .2, 0) - .055 * np.exp(-(x / .03) ** 2); return np.maximum(np.maximum(np.maximum(p[..., 1] - top, -.055 - p[..., 1]), x - .555), np.abs(p[..., 2]) - .385) * .8
    ps.append(blob(pages, papier, (-.6, -.09, -.42), (.6, .16, .42), M, 4, ecrit=True))
    ps += [blob(lambda p: box(p, (.055, .030, .055), .008), bronze, (-.07, -.05, -.07), (.07, .05, .07), M @ at(sx * .55, -.06 + .02, sz * .37) @ rot("z", sx * .16), 8 + i) for i, (sx, sz) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1)))]
    ps += [blob(lambda p: ring(p * v3(1, .62, 1), .040, .011, 2), fer, (-.07, -.10, -.03), (.07, .10, .03), at(-.58 + .02 * np.sin(i), .20 - .13 * i, .10 + .02 * i) @ rot("y", 1.57 * (i % 2)), 20 + i) for i in range(6)]
    ps += [line([(.10, .18, -.33), (.12, .0, -.42), (.10, -.25, -.46), (.13, -.42, -.40)], [.020, .020, .018, .012], toile, 30, col=(.45, .06, .06)), line([(-.52, .34, .20), (-.22, .66, .1), (0, .86, 0)], .019, corde, 31), line([(.52, .34, .20), (.22, .66, .1), (0, .86, 0)], .019, corde, 32), line([(-.58, .10, .0), (-.35, -.12, -.34), (0, -.10, -.36), (.35, -.12, -.34), (.58, .10, .0)], .016, corde, 33), blob(lambda p: cyl(p, .055, .010, .004), bronze, (-.07, -.02, -.07), (.07, .02, .07), at(0, -.10, -.385) @ rot("x", .55), 34)]
    return Objet("registre", ps, (0, .86, 0), .12, 8500, .0078, weeds([(-.5, -.12, .1), (.48, -.1, .1), (.3, -.35, -.2)], 37, .34))


def balance():
    """La balance du Péage. Un plateau d'oboles, un plateau de cœur."""
    beam = [(-.52, .30, 0), (-.28, .40, 0), (0, .36, 0), (.28, .50, 0), (.52, .46, 0)]; ps = [line(beam, [.020, .030, .042, .030, .020], bronze, 1), blob(lambda p: lathe(p, [(.0, -.30), (.030, -.28), (.022, -.10), (.045, .0), (.028, .10), (.060, .22), (.0, .30)]), bronze, (-.09, -.33, -.09), (.09, .33, .09), at(0, .34, 0), 2), blob(lambda p: smin(ring(p, .080, .016, 2), box(np.abs(p) - v3(.0, .14, 0), (.008, .05, .008), .002), .01), bronze, (-.12, -.22, -.03), (.12, .22, .03), at(0, .56, 0), 3), blob(lambda p: np.linalg.norm(p, axis=-1) - .030, lueur, (-.04,) * 3, (.04,) * 3, at(0, .56, 0), 4, col=(.95, .75, .35), glow=1.0)]
    for i, (x, y, l) in enumerate(((-.52, .30, .62), (.52, .46, .48))):
        c = np.array((x, y - l, 0)); ps.append(blob(lambda p: lathe(p, [(.0, -.075), (.12, -.055), (.20, .0), (.215, .012)], .012), bronze, (-.24, -.1, -.24), (.24, .04, .24), at(*c), 6 + i)); ps += [line([(x, y, 0), c + P3(.205, a, .01)], .0085, fer, 10 + i * 3 + j, knots=2) for j, a in enumerate((.5, 2.6, 4.7))]
        if i == 0:
            g = R(3); ps += [blob(lambda p: cyl(p, .042, .0065, .003), bronze, (-.05, -.015, -.05), (.05, .015, .05), at(*(c + (g.uniform(-.11, .11), -.03 + .013 * (j % 6), g.uniform(-.11, .11)))) @ rot("x", g.uniform(-.5, .5)) @ rot("z", g.uniform(-.5, .5)), 20 + j) for j in range(18)]
        else:
            ps += [blob(lambda p: smin(smin(ell(p, (-.035, .03, 0), (.075, .085, .065)), ell(p, (.045, .035, 0), (.068, .078, .06)), .03), ell(p, (.005, -.05, 0), (.060, .085, .055)), .03) - .006 * noise(p, 18, 3, 2), chair, (-.14, -.16, -.10), (.14, .15, .10), at(*(c + (0, .05, 0))) @ rot("z", -.3), 50, col=(.55, .10, .10), glow=.45), line([c + (-.03, .12, 0), c + (-.05, .20, .02), c + (.03, .22, .04)], [.026, .022, .020], chair, 51, col=(.50, .16, .16)), line([c + (.05, .12, 0), c + (.08, .19, -.03)], [.024, .018], chair, 52, col=(.30, .10, .20))]
    ps += [line([(0, .34, 0), (.0, .0, .0), (0, -.32, 0)], [.03, .022, .016], bronze, 60), blob(lambda p: smax(ell(p, (0, 0, 0), (.070, .08, .085)), -np.minimum(ell(np.abs(p) * v3(1, 0, 0) + p * v3(0, 1, 1), (.028, .005, -.07), (.020, .023, .04)), ell(p, (0, -.034, -.075), (.010, .016, .03))), .008), os_, (-.09, -.1, -.11), (.09, .1, .1), at(0, -.38, 0), 61), line([(0, .70, 0), (.02, .80, 0), (0, .90, 0)], .022, corde, 62)]
    return Objet("balance", ps, (0, .90, 0), .28, 9500, .0078, weeds([(-.6, -.36, .1), (-.4, -.36, -.1), (.55, -.05, .12), (0, -.44, 0)], 39, .30))


def small_bell(p, s):
    q = p / s; prof = [(.40, -.36), (.345, -.27), (.265, -.10), (.225, .10), (.205, .28), (.17, .37), (.0, .40)]; r, y = np.hypot(q[..., 0], q[..., 2]), q[..., 1]; Rr = np.interp(y, [a[1] for a in prof], [a[0] for a in prof]); return np.maximum(np.maximum(np.abs(r - Rr) * .85 - .028 - .02 * step(-.24, -.34, y) - .010 * (bell(y - .20, .02) + bell(y + .22, .02)), y - .42), -.37 - y) * s


def carillon():
    """Un carillon entier, ses cloches et leurs charpentes. Il sonne encore."""
    ps = [plank((.60, .045, .05), at(0, .46, 0), bois, 1, r=.012), plank((.50, .035, .04), at(0, -.02, .0), bois, 2, r=.010)] + [plank((.36, .035, .04), at(s * .50, .20, 0) @ rot("z", np.pi / 2 + s * .10), bois, 3 + (s > 0), r=.010) for s in (-1, 1)] + [plank((.17, .028, .03), at(s * .38, .34, 0) @ rot("z", s * -.8), bois, 5 + (s > 0), r=.008) for s in (-1, 1)]
    for i, (x, y, s) in enumerate(((-.27, .20, .44), (.10, .16, .58), (.38, .24, .30), (-.33, -.26, .46), (.02, -.34, .66), (.36, -.24, .40))):
        ps += [blob(lambda p, s=s: small_bell(p, s), bronze, (-.46 * s, -.40 * s, -.46 * s), (.46 * s, .45 * s, .46 * s), at(x, y, 0), 10 + i, col=((.52, .37, .18), (.44, .33, .20))[i % 2]), line([(x, (.42 if y > 0 else -.05), 0), (x, y + .38 * s, 0)], .020, fer, 20 + i, knots=2), line([(x, y + .2 * s, 0), (x + .02, y - .42 * s, .02)], [.010, .016], fer, 30 + i, knots=2), blob(lambda p, s=s: np.linalg.norm(p, axis=-1) - .075 * s, fer, (-.09 * s,) * 3, (.09 * s,) * 3, at(x + .02, y - .44 * s, .02), 40 + i)]
    ps += [line([(s * .45, .50, 0), (s * .24, .70, 0), (0, .88, 0)], .021, corde, 50 + s) for s in (-1, 1)] + [line([(x, y, .05), (x + .02, y - .25, .09), (x - .03, y - .5, .06)], .011, corde, 55 + i) for i, (x, y) in enumerate(((-.2, -.05), (.22, -.05), (.5, .1)))]
    return Objet("carillon", ps, (0, .88, 0), .38, 10500, .0080, weeds([(-.52, .1, 0), (-.45, -.03, 0), (.48, -.03, 0), (-.40, .42, .03)], 41, .34))


def miroir():
    """Le Miroir. Ce n'est pas toi, dedans."""
    ov = lambda p: np.hypot(p[..., 0] / .72, p[..., 1])
    def frame(p):
        r = ov(p); a = np.arctan2(p[..., 1], p[..., 0] / .72); rope = .014 * np.sin(a * 40 + p[..., 2] * 60); leafy = .035 * np.abs(np.sin(a * 6)) ** 2 + .05 * np.exp(-((a - np.pi / 2) / .22) ** 2) + .04 * np.exp(-((a + np.pi / 2) / .25) ** 2); return np.minimum(np.hypot(r - .565, p[..., 2]) - .040 - rope * .5, np.maximum(np.abs(r - .60 - leafy * .5) - .035 - leafy * .5, np.abs(p[..., 2] - .01) - .028)) * .85
    ps = [blob(frame, bronze, (-.60, -.78, -.07), (.60, .80, .07), None, 1, col=(.55, .43, .22)), blob(lambda p: np.maximum(ov(p) - .56, np.abs(p[..., 2]) - .012), verre, (-.45, -.6, -.03), (.45, .6, .03), None, 2), blob(lambda p: np.maximum(ov(p) - .60, np.abs(p[..., 2] - .035) - .012), bois, (-.46, -.64, .01), (.46, .64, .06), None, 3)]
    ps += [blob(lambda p: smax(face(p, .24), p[..., 2] + .02, .02), noye, (-.2, -.27, -.2), (.2, .27, .0), at(.0, .04, .015), 4)] + [blob(lambda p: np.linalg.norm(p, axis=-1) - .024, lueur, (-.03,) * 3, (.03,) * 3, at(sx * .068, .075, -.075), 5 + (sx > 0), col=(.80, .95, 1.0), glow=1.0) for sx in (-1, 1)]
    for i, (x, y, a) in enumerate(((-.22, -.26, .3), (.24, -.22, -.4))):
        c = np.array((x, y, -.01)); ps += [blob(lambda p: ell(p, (0, 0, 0), (.060, .068, .022)), noye, (-.08, -.09, -.04), (.08, .09, .04), at(*c) @ rot("z", a), 10 + i)] + [line([c + (np.sin(a * -1 + b) * .05, np.cos(b) * .05, -.01), c + (np.sin(a * -1 + b) * .10, np.cos(b) * .10, -.022), c + (np.sin(a * -1 + b) * .14, np.cos(b) * .14, -.012)], [.016, .015, .010], noye, 20 + i * 5 + j) for j, b in enumerate((-1.1, -.45, -.1, .25, .6))]
    ps += [line([(-.18, .66, .02), (-.08, .80, 0), (0, .92, 0)], .020, corde, 40), line([(.18, .66, .02), (.08, .80, 0), (0, .92, 0)], .020, corde, 41)]
    return Objet("miroir", ps, (0, .92, 0), .18, 9000, .0076, weeds([(-.40, -.30, -.04), (.1, -.66, 0), (-.12, -.64, 0), (.42, -.2, -.03)], 43, .32))


def noye(q, w, s, k):
    c = tone(np.array([.46, .56, .56], F), 1 + .2 * noise(q, 12, 3, 3)); c = c * (1 - .55 * step(.02, .2, -w))[:, None]; return c, .22, 0, .20


noye.h = lambda q, s, k: .0015 * noise(q, 40, 3, 2)


def pantin():
    """Le grand pantin des Fils. Ses ficelles montent plus haut que la tienne."""
    col = (.52, .37, .24); head = lambda p: smin(smax(smin(ell(p, (0, 0, 0), (.150, .185, .150)), ell(p, (0, -.09, -.03), (.11, .11, .11)), .05), -ell(np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1), (.060, .02, -.150), (.036, .040, .035)), .01), chain(p, [(0, .02, -.14), (0, -.03, -.24)], [.020, .026]), .012) + .007 * step(.012, .004, np.abs(np.abs(p[..., 0]) - .055)) * step(-.08, -.10, p[..., 1]) * (p[..., 2] < -.05)
    ps = [blob(head, bois, (-.19, -.24, -.28), (.19, .22, .19), at(0, .44, 0) @ rot("z", .22), 1, col=col)] + [blob(lambda p: np.linalg.norm(p, axis=-1) - .024, lueur, (-.03,) * 3, (.03,) * 3, at(0, .44, 0) @ rot("z", .22) @ at(sx * .060, .02, -.125), 2 + (sx > 0), col=(1.0, .35, .15), glow=1.0) for sx in (-1, 1)]
    ps += [blob(lambda p: smin(ell(p, (0, .08, 0), (.17, .15, .11)), ell(p, (0, -.12, 0), (.13, .13, .10)), .06) + .006 * step(.012, .003, np.abs(p[..., 1] + .03)), bois, (-.21, -.29, -.14), (.21, .27, .14), at(0, .02, 0) @ rot("z", -.10), 5, col=col), blob(lambda p: cyl(p, .035, .05), bois, (-.05, -.07, -.05), (.05, .07, .05), at(.0, .24, 0), 6, col=col)]
    J = {"g": [(-.19, .12, 0), (-.40, .22, -.05), (-.46, .50, -.14)], "d": [(.19, .10, 0), (.36, -.06, -.06), (.52, .10, -.20)], "jg": [(-.08, -.24, 0), (-.16, -.48, -.10), (-.14, -.76, .04)], "jd": [(.08, -.24, 0), (.13, -.50, .0), (.24, -.70, -.10)]}
    for i, (n, q) in enumerate(J.items()):
        for j in (0, 1):
            a, b = np.array(q[j]), np.array(q[j + 1]); u = (b - a) / np.linalg.norm(b - a); ps.append(line([a + u * .035, (a + b) / 2, b - u * .035], [.026, .042 if j == 0 else .034, .024], bois, 10 + i * 4 + j, col=col)); ps.append(blob(lambda p: np.linalg.norm(p, axis=-1) - .034, fer, (-.045,) * 3, (.045,) * 3, at(*a), 12 + i * 4 + j))
        e = np.array(q[2]); foot = n[0] == "j"; ps.append(blob(lambda p, foot=foot: ell(p, (0, 0, -.03 if foot else 0), (.045, .035 if foot else .055, .085 if foot else .032)), bois, (-.07, -.07, -.13), (.07, .07, .07), at(*e), 40 + i, col=col))
        if not foot:
            ps += [line([e, e + (np.sin(b) * .06, np.cos(b) * .07, -.02), e + (np.sin(b) * .085, np.cos(b) * .10, -.05)], [.014, .012, .008], bois, 50 + i * 5 + j, col=col) for j, b in enumerate((-.9, -.35, .1, .5))]
        k = np.array(q[1]); ps.append(line([k, k * (.5, 1, .5) + (0, .3, 0), (0.02 * i - .03, .92, 0)], .0085, corde, 70 + i)); ps.append(line([e, e * (.6, 1, .6) + (0, .25, 0), (.03 * i - .045, .92, 0)], .0085, corde, 75 + i))
    ps += [line([(-.03, .66, 0), (0, .92, 0)], .010, corde, 80), plank((.20, .018, .024), at(0, .92, 0), bois, 81), plank((.13, .018, .024), at(0, .93, 0) @ rot("y", 1.57), bois, 82), blob(lambda p: np.maximum(np.abs(np.hypot(p[..., 0] * (1 - .5 * p[..., 1]), p[..., 2]) - .15 - .02 * np.sin(np.arctan2(p[..., 2], p[..., 0]) * 9)) - .010, np.abs(p[..., 1]) - .07), toile, (-.24, -.09, -.22), (.24, .09, .22), at(.0, .235, 0), 83, col=(.50, .12, .11))]
    ps += [line([c, c + (.02, -.05, -.03), c + (.055, -.075, -.03), c + (.08, -.04, -.02)], [.008, .008, .007, .002], fer, 90 + i) for i, c in enumerate(np.array([(.10, .10, -.10), (-.08, -.08, -.11), (-.30, .16, -.05)]))]
    return Objet("pantin", ps, (0, .94, 0), .15, 10000, .0076, weeds([(-.14, -.78, .04), (.24, -.72, -.1), (.1, -.24, 0)], 45, .22))


def coeur():
    """Le cœur de la Source : une eau qui éclaire, tenue par deux mains de pierre."""
    ps = [blob(lambda p: np.linalg.norm(p, axis=-1) - .245 - .012 * noise(p, 6, 3, 3), eau, (-.29,) * 3, (.29,) * 3, at(0, .10, 0), 1)]
    for s in (-1, 1):
        palm = np.array((s * .26, -.14, .06)); ps.append(blob(lambda p, s=s: smax(ell(p, (0, 0, 0), (.09, .20, .19)), -(np.linalg.norm(p - v3(-s * .26, .24, -.06), axis=-1) - .262), .02) - .006 * noise(p, 13, 4, 3), pierre, (-.13, -.24, -.24), (.13, .24, .24), at(*palm), 3 + (s > 0), col=(.60, .59, .54)))
        for j in range(4):
            z = -.13 + .085 * j; ps.append(line([(s * .26, .0, z * 1.1 + .02), (s * .31, .17, z * 1.05), (s * .245, .32, z * .9), (s * .13, .385 + .01 * j, z * .6)], [.052, .046, .040, .024], pierre, 10 + (s > 0) * 5 + j, col=(.60, .59, .54), bump=.004))
        ps.append(line([(s * .17, -.12, -.13), (s * .13, -.02, -.25), (s * .06, .08, -.27)], [.056, .046, .026], pierre, 14 + (s > 0) * 5, col=(.60, .59, .54), bump=.004)); ps.append(line([(s * .24, -.24, .07), (s * .20, -.46, .06), (s * .16, -.70, .02)], [.095, .080, .090], pierre, 24 + (s > 0), col=(.56, .55, .50), bump=.008))
    ps += [blob(lambda p: lathe(p, [(.0, -.10), (.27, -.10), (.30, .0), (.25, .07), (.0, .09)]) - .02 * noise(p, 7, 3, 3), pierre, (-.34, -.14, -.34), (.34, .14, .34), at(0, -.72, .04), 30, col=(.42, .43, .40))]
    ps += [line([(x, -.14, z), (x * 1.1, -.30, z * 1.1), (x * 1.05, -.52, z * 1.1), (x * 1.3, -.78, z * 1.3)], [.020, .012, .014, .004], eau, 40 + i) for i, (x, z) in enumerate(((.05, -.18), (-.08, -.16), (.02, .20), (-.02, -.22), (.12, .12)))]
    ps += [line([(s * .15, .40, .04), (s * .12, .62, .02), (0, .88, 0)], .018, corde, 60 + s) for s in (-1, 1)] + [line([(s * .32, .12, -.12), (s * .36, .12, .05), (s * .30, .13, .22)], .016, corde, 64 + s) for s in (-1, 1)]
    return Objet("coeur", ps, (0, .88, 0), .20, 9000, .0080, weeds([(-.2, -.6, 0), (.22, -.55, .05), (.1, -.82, -.2)], 47, .28))


def eau(q, w, s, k):
    n = noise(q + .1 * noise(q, 5, 4, 2)[..., None], 9, 3, 3); c = np.array([.45, .86, .95], F) * (.62 + .30 * n)[:, None] + np.array([.35, .30, .18], F) * step(.35, .8, n)[:, None]; return c, .05, 0, np.clip(.75 + .4 * n, 0, 1)


eau.h = lambda q, s, k: .006 * noise(q, 9, 3, 3)
OBJETS = {o.name: o for o in (f() for f in (tronc, lessive, roue, arche, barque_passeur, mur, porte, fontaine, registre, balance, carillon, miroir, pantin, coeur))}
