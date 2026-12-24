"""Tête du pêcheur : crâne, visage ridé, yeux, paupières, volumes de la barbe et des cheveux, chapeau de feutre et ses mouches."""
from atelier import (BIND, BROW, EYE, F, HAT, INV, MOUTH, STACHE, Sheet, Solid, TAU, at, bell, box2, capsule, chain, curve, ell, mix, noise, np, polyline, rot, smax, smin, smooth_path, step, sym, to, unit, v3)
from matieres import BONE, BRASS, COAT, FELT, HAIR, LEATHER, ROPE, SCARF, SKIN, THREAD, brass, fill, leather, leather_h, sew, stitches, tone

HEAD = BIND["tete"]
RED = SKIN * F([1.04, .64, .54])
SHADE = SKIN * F([.58, .44, .42])


def skull(p):
    """Crâne et visage, sans les yeux. Menton vers y = 0,04, sommet vers 0,31."""
    q = sym(p); x, y, z = q[..., 0], p[..., 1], p[..., 2]
    d = ell(p, (0, .205, .016), (.0985, .105, .114)); d = smin(d, ell(p, (0, .148, -.036), (.0790, .085, .0675)), .035)
    d = smin(d, chain(q, [(.080, .118, .004), (.070, .078, -.030), (.028, .048, -.078), (0, .044, -.086)], [.016, .017, .018, .020]), .030)
    d = smin(d, capsule(p, (0, .10, .030), (0, -.075, .036), .062, .060), .030)                                         # cou
    d = smin(d, ell(q, (.060, .143, -.066), (.021, .014, .021)), .018)                                                    # pommettes
    d = smax(d, -ell(q, (.082, .106, -.068), (.020, .026, .026)), .024)                                                   # joues creuses
    d = smax(d, -ell(q, (.108, .196, -.052), (.020, .030, .034)), .024)                                                   # tempes
    d = smin(d, chain(q, [(.010, .194, -.0975), (.036, .1985, -.0960), (.064, .188, -.0740)], [.0105, .0112, .0100]), .012)   # arcades
    d = smax(d, -ell(q, (.0345, .1735, -.1060), (.0215, .0150, .0200)), .010)                                             # orbites
    # Nez : arête busquée, un peu de travers, bout charnu, ailes, narines.
    n = p - v3(.0030, 0, 0) * (step(.185, .150, y) - .5 * step(.145, .120, y))[..., None]; m = sym(n)
    d = smin(d, chain(n, [(0, .192, -.0950), (0, .164, -.1030), (0, .136, -.1100)], [.0125, .0165, .0215]), .012); d = smin(d, chain(n, [(0, .190, -.1010), (0, .166, -.1160), (0, .147, -.1280)], [.0080, .0096, .0108]), .008)
    d = smin(d, ell(n, (0, .1305, -.1370), (.0155, .0135, .0150)), .008); d = smin(d, ell(m, (.0142, .1255, -.1215), (.0092, .0088, .0125)), .0055)
    d = smax(d, -ell(m, (.0072, .1165, -.1290), (.0042, .0052, .0078)), .0025); d = d + .0010 * bell(np.linalg.norm((m - v3(.0205, .130, -.118)) * v3(1, .7, .6), axis=-1) - .0045, .0018)
    # Lèvres et bouche entrouverte derrière la moustache.
    d = smin(d, ell(p, (0, .101, -.0920), (.030, .019, .0205)), .016); d = smin(d, chain(q, [(0, .0950, -.1135), (.012, .0948, -.1110), (.022, .0915, -.1020)], [.0052, .0046, .0025]), .005); d = smin(d, chain(q, [(0, .0815, -.1075), (.011, .0825, -.1055), (.021, .0890, -.0990)], [.0050, .0045, .0025]), .005)
    d = smax(d, -ell(p, (0, .0885, -.112), (.0200, .0013, .012)), .0018)
    # Globe et paupière du bas, poches.
    e = q - EYE; r = np.linalg.norm(e, axis=-1); phi = np.arctan2(e[..., 1], -e[..., 2]); lid = np.maximum(r - .0174, phi + .36 + 5.5 * (e[..., 0] / .0174 * .33) ** 2 * .5 - .10); lid = np.maximum(lid, -(phi + 1.7)); d = smin(d, lid * .8, .0035)
    d = smin(d, ell(q, (.0375, .1500, -.0935), (.0165, .0055, .0072)), .006); d = smax(d, -(r - .0156), .0010)
    # Grandes rides sculptées : du nez à la barbe, sous l'œil, front, entre les sourcils.
    f = step(-.035, -.07, z); a, _ = polyline(x, y, [(.0205, .1290), (.0320, .1140), (.0410, .0950)]); d = d + f * (.0021 * bell(a, .0036) - .0014 * bell(a - .0075, .0055))
    a, _ = polyline(x, y, smooth_path([(.0205, .1545), (.0290, .1460), (.0400, .1425), (.0560, .1490)], 6)); d = d + f * .0011 * bell(a, .0026); a, _ = polyline(x, y, [(.066, .150), (.0610, .128), (.0550, .108)]); d = d + f * .0014 * bell(a, .0028)
    a = np.abs(x - .0065 - .20 * (y - .196)); d = d + f * .0019 * bell(a, .0016) * step(.020, .008, np.abs(y - .200))
    for h in (.2160, .2270, .2385):
        d = d + f * .0013 * bell(y - h - .0022 * np.cos(x * 60 + h * 900), .0018) * step(.075, .045, x)
    # Oreille : ourlet, conque, lobe.
    c = v3(.1015, .150, .020); g = to(np.linalg.inv(at(*c) @ rot("y", .45) @ rot("x", -.12)), q); gx, gy, gz = g[..., 0], g[..., 1], g[..., 2]; body = ell(g, (.0035, .002, 0), (.0085, .0315, .0185))
    rim = np.hypot(np.hypot(gy / 1.62 - .002, gz) - .0165, gx - .0085) - .0032 - .02 * np.maximum(gz - .4, 0); rim = np.where((gz < -.006) & (gy < .012), np.maximum(rim, .004), rim); body = smin(body, rim, .004); body = smin(body, ell(g, (.004, -.0285, -.004), (.0055, .0105, .0085)), .005); body = smax(body, -ell(g, (.0135, -.001, -.004), (.0085, .0165, .0095)), .004); body = smin(body, ell(g, (.0070, -.004, -.0135), (.0042, .0065, .0035)), .003)
    return smin(d, body, .006)


def beard_volume(p):
    q = sym(p); th = np.arctan2(p[..., 0], -(p[..., 2] + .030)); d = ell(p, (0, .032, -.074), (.079, .058, .058)); d = smin(d, chain(q, [(.0835, .160, -.016), (.0800, .100, -.024), (.056, .050, -.066)], [.0155, .0215, .0270]), .026)
    d = smin(d, ell(p, (0, -.018, -.097), (.055, .052, .036)), .030); d = smin(d, ell(p, (.004, -.050, -.106), (.030, .034, .022)), .022); d = smin(d, ell(p, (0, .056, -.100), (.034, .020, .0165)), .012); d = smax(d, -ell(p, (0, .090, -.128), (.030, .0125, .026)), .010)
    a, _ = polyline(q[..., 0], p[..., 1], [(.030, .106), (.050, .108), (.070, .130), (.082, .176)]); up = np.where(p[..., 1] > np.interp(q[..., 0], [.0, .030, .050, .070, .082, .2], [.104, .104, .107, .130, .176, .176]), a, -a); d = smax(d, up - .002, .012)
    w = p[..., 1] * 30; lock = np.sin(th * 13 + 1.6 * np.sin(w + th * 3) + noise(p, 22, 91) * 2.2); return d - .0030 * lock * step(.12, .06, p[..., 1]) - .0012 * np.sin(th * 31 + 2 * np.sin(w * 1.7))


def hair_volume(p):
    d = ell(p, (0, .200, .024), (.1065, .108, .1165)); d = smin(d, ell(p, (0, .115, .070), (.088, .075, .062)), .045); d = smin(d, ell(sym(p), (.090, .140, .040), (.022, .050, .046)), .025)
    q = sym(p); cut = -p[..., 2] - .012 + .55 * np.maximum(p[..., 1] - .215, 0); ear = np.hypot((p[..., 1] - .148) / .034, (p[..., 2] - .012) / .024) - 1; d = smax(d, cut, .010); d = smax(d, -ear * .02 * (q[..., 0] > .06) - (q[..., 0] <= .06), .006)
    a = np.arctan2(p[..., 0], p[..., 2]); d = d - .0028 * np.sin(a * 15 + 2 * np.sin(p[..., 1] * 34 + a * 2)) * step(.20, .15, p[..., 1]); return smax(d, .050 - p[..., 1], .02)


def strands(P, along_y=True):
    """Fibres : fréquence haute en travers, basse dans le sens du poil."""
    th = np.arctan2(P[..., 0], -(P[..., 2] + .02)); w = th * .085 + .004 * np.sin(P[..., 1] * 42 + th * 4) + .003 * noise(P, 26, 77, 2); return .6 * noise(np.stack([w * 560, P[..., 1] * 26, w * 0], -1), 1, 81, 2) + .4 * noise(np.stack([w * 1300, P[..., 1] * 40, w * 0 + 5], -1), 1, 82)


def hair_paint(dark, dip=.55):
    def paint(c):
        s = strands(c.P); w = c.wear(.003); c.col = tone(HAIR * F([1.02, 1.0, .97]) * dark, .92 + .34 * s); c.col = mix(c.col, HAIR * 1.5, .30 * step(.0, .25, w)); c.col = c.col * (1 - dip * step(.0, .22, -w))[:, None]; c.rough[:] = .62; c.cloth[:] = .35; c.bump(lambda P, u, v: .0010 * strands(P))
    return paint


def face_paint(c):
    P = c.P; x, y, z = P[:, 0], P[:, 1], P[:, 2]; ax = np.abs(x); front = step(-.02, -.06, z); w = c.wear(.0022)
    c.col = tone(SKIN * F([.99, .93, .88]), 1 + .07 * noise(P, 20, 3, 4) + .05 * noise(P, 260, 7, 2)); spot = lambda cx, cy, r, k=1.0: np.exp(-((ax - cx) ** 2 + ((y - cy) * k) ** 2) / r**2) * front
    c.col = mix(c.col, RED, .42 * np.exp(-((x) ** 2 + (y - .131) ** 2 + (z + .140) ** 2) / .020**2) + .28 * spot(.058, .134, .024) + .28 * step(.090, .098, ax) * step(-.01, .0, z)); c.col = mix(c.col, SKIN * F([.80, .66, .56]), .45 * step(.185, .225, y) * step(-.2, .3, noise(P, 12, 5, 2)))
    c.col = mix(c.col, SHADE, .55 * np.exp(-(((ax - .036) / .025) ** 2 + ((y - .166) / .018) ** 2)) * front + .22 * spot(.076, .108, .020)); c.col = mix(c.col, SHADE * .8, .85 * step(.03, .24, -w)); c.col = mix(c.col, SKIN * F([1.12, 1.02, .94]), .25 * step(.05, .3, w))
    fine = step(.66, .82, noise(P * F([1, 1, .6]), 170, 15, 2) * .5 + .5) * (spot(.056, .138, .022) + np.exp(-((x) ** 2 + (y - .131) ** 2 + (z + .138) ** 2) / .016**2)); c.col = mix(c.col, SKIN * F([.86, .36, .32]), .45 * fine)       # couperose
    c.col = mix(c.col, SKIN * F([.62, .46, .36]), .34 * step(.52, .70, noise(P, 95, 77, 2)) * step(.10, .14, y)); crow = 0                                                             # taches de l'âge
    for s in (-.50, -.16, .20, .52):
        crow = np.maximum(crow, bell((y - .172) - s * (ax - .056) - 6 * s * (ax - .058) ** 2, .0010) * step(.056, .062, ax) * step(.086, .070, ax))
    c.col = mix(c.col, SHADE, .62 * crow * front); lips = bell(np.hypot(x / .024, (y - .088) / .0085), .85) * step(-.098, -.104, z); c.col = mix(c.col, SKIN * F([.66, .44, .39]), .60 * lips); hole = step(.0025, -.001, ell(sym(P - v3(.0015, 0, 0)), (.0072, .1165, -.129), (.0042, .0052, .0078))); c.col = mix(c.col, F([.10, .045, .04]), .9 * hole)
    inside = step(.0008, -.0008, ell(P, (0, .0885, -.112), (.0210, .0021, .012))); c.col = mix(c.col, F([.10, .035, .03]), inside); stub = step(.125, .095, y - .35 * np.maximum(ax - .05, 0)) * front; c.col = mix(c.col, HAIR * .85, .42 * stub * step(-.2, .5, noise(P, 420, 4)))
    e = sym(P) - EYE; r = np.linalg.norm(e, axis=-1); wet = step(.0178, .0168, r) * front; c.col = mix(c.col, SKIN * F([.80, .46, .42]), .8 * wet); scar = np.abs((x + .046) + .42 * (y - .190)); c.col = mix(c.col, SKIN * F([1.15, .98, .95]), .7 * bell(scar, .0011) * step(.022, .016, np.abs(y - .192)) * front)
    c.rough = .60 - .13 * np.exp(-((x) ** 2 + (y - .135) ** 2) / .022**2) + .06 * noise(P, 90, 2, 2) - .22 * wet; c.skin[:] = 1.0

    def h(P, u, v):
        ax = np.abs(P[..., 0]); y = P[..., 1]; pores = -.00016 * step(.25, .75, noise(P, 520, 31)) + .00020 * noise(P, 240, 32, 2); q = P + .004 * noise(P, 40, 34)[..., None]; crepe = -.00055 * np.exp(-(noise(q * F([1, 2.6, 1]), 60, 33) / .10) ** 2) * (.35 + .65 * step(.035, .065, ax))
        crow = sum(bell((y - .172) - s * (ax - .056) - 6 * s * (ax - .058) ** 2, .0011) for s in (-.50, -.16, .20, .52)) * step(.056, .062, ax) * step(.090, .072, ax) * (P[..., 2] < -.02); return pores + crepe - .0007 * crow
    c.bump(h, 2.5e-4)


def eyes():
    out = []
    for n, sx in (("d", 1), ("g", -1)):
        e = EYE * v3(sx, 1, 1); look = unit(v3(-sx * .02, -.02, -1.0))

        def paint(c, look=look, sx=sx):
            d = unit(c.P); r = np.arccos(np.clip(d @ look, -1, 1)); a = np.arctan2(d[:, 1], d[:, 0]); vein = np.exp(-(noise(np.stack([a * 5, r * 3, r * 0 + sx], -1), 1, 5, 2) / .06) ** 2) * step(.62, 1.1, r); c.col = tone(F([.80, .75, .68]), 1 - .22 * step(.55, 1.2, r)); c.col = mix(c.col, F([.72, .34, .28]), .45 * vein)
            fib = noise(np.stack([np.cos(a) * 9, np.sin(a) * 9, r * 5], -1), 1, 6, 3); iris = mix(tone(F([.36, .47, .53]), .72 + .75 * step(.20, .44, r) + .5 * fib), F([.62, .54, .38]), .6 * bell(r - .22, .06)); c.col = mix(c.col, iris, step(.50, .47, r)); c.col = mix(c.col, F([.10, .13, .15]), .85 * bell(r - .485, .035)); c.col = mix(c.col, F([.012, .012, .015]), step(.205, .185, r)); c.rough[:] = .06; c.skin[:] = 0
        out.append(Solid("oeil_" + n, "tete", "oeil_" + n, paint, frame=HEAD @ at(*e), sdf=lambda p, look=look: smin(np.linalg.norm(p, axis=-1) - .0152, np.linalg.norm(p - look * .0058, axis=-1) - .0103, .002), lo=(-.018,) * 3, hi=(.018,) * 3, cell=.0011, tris=360, density=3.2))

        def lid(p, sx=sx):
            r = np.linalg.norm(p, axis=-1); phi = np.arctan2(p[..., 1], -p[..., 2]); x = p[..., 0] * sx / .0170; edge = .30 - .34 * x * x - .10 * x; d = np.abs(r - .0171 - .0006 * bell(phi - edge - .30, .10)) - .0010; return smax(smax(d, (edge - phi) * .016, .0008), (phi - 2.2) * .016, .001)

        def lid_paint(c, sx=sx):
            p = c.P; phi = np.arctan2(p[:, 1], -p[:, 2]); x = p[:, 0] * sx / .0170; edge = phi - (.30 - .34 * x * x - .10 * x); c.col = tone(SKIN * F([.88, .72, .64]), 1 + .10 * noise(p, 120, 3, 2)); c.col = mix(c.col, SKIN * F([.60, .34, .30]), .6 * step(.10, .02, edge)); c.col = mix(c.col, F([.12, .08, .07]), .75 * step(.05, .0, edge)); c.col = c.col * (1 - .45 * bell(edge - .42, .05))[:, None]; c.rough[:] = .5; c.skin[:] = 1
            c.bump(lambda P, u, v: .0003 * noise(P * F([.4, 1.6, 1]), 300, 8, 2), 2e-4)
        out.append(Solid("paupiere_" + n, "tete", "paupiere_" + n, lid_paint, frame="paupiere_" + n, sdf=lid, lo=(-.0195,) * 3, hi=(.0195,) * 3, cell=.0010, tris=420, density=2.6))
    return out


# --- Chapeau -----------------------------------------------------------------------------------------------------
# Profil : (part de la base, écart en mètres, hauteur). La base est l'ovale du tour de tête.
RX, RZ = .1130, .1345
PROFILE = [(1, -.0050, .040), (1, -.0045, .012), (1, -.0030, -.002), (1, .012, -.0075), (1, .045, -.013), (1, .085, -.0195), (1, .112, -.0255), (1, .1185, -.0262), (1, .1212, -.0238), (1, .1190, -.0212), (1, .112, -.0195), (1, .085, -.0130), (1, .045, -.0062), (1, .015, .0005),
           (1, .0055, .0065), (1, .0040, .018), (1, .0030, .045), (1, -.0005, .080), (1, -.0070, .108), (.86, -.002, .1255), (.66, 0, .1335), (.40, 0, .1345), (.18, 0, .1335), (.004, 0, .1330)]
_PR = np.array(PROFILE); _D = np.concatenate([[0], np.cumsum(np.hypot(np.diff(_PR[:, 0]) * .12 + np.diff(_PR[:, 1]), np.diff(_PR[:, 2])))]); _D /= _D[-1]
_K, _O, _H = (curve(list(zip(_D, _PR[:, i]))) for i in range(3))
TIP = rot("z", -.045) @ rot("x", .055)


def felt(k, off, y, u):
    a = u * TAU; c, s = np.cos(a), np.sin(a); brim = step(.02, .115, off); crown = step(.03, .115, y) * (off < .01)
    edge = noise(np.stack([c * 7, s * 7, c * 0], -1), 1, 5, 3); off = off - brim**4 * (.0035 * edge + .0085 * bell(np.arctan2(np.sin(a - 5.55), np.cos(a - 5.55)), .045) + .0060 * bell(np.arctan2(np.sin(a - 2.35), np.cos(a - 2.35)), .035)) + .010 * brim * np.sin(a * 2 + .5)
    y = y + brim * (.016 * np.cos(2 * a) - .004 * step(.2, 1, -s) + .006 * np.sin(3 * a + 1.0) + .0040 * np.sin(5 * a + 2.0) + .0020 * edge)
    x, z = c * (RX * k + off * (k > .9) + np.where(k < .9, off, 0)), s * (RZ * k + off)
    y = y - crown * (.034 * np.exp(-(x / .026) ** 2) * step(.115, .03, np.abs(z)) - .006 * np.exp(-((np.abs(x) - .055) / .026) ** 2)); pinch = step(.045, .115, y + .02) * np.exp(-((z + .078) / .036) ** 2); x = x * (1 - .20 * pinch)
    slump = crown * .5; x = x + slump * .010; z = z + slump * .012; P = np.stack([x, y, z], -1); up = step(-.005, .02, y) * (off < .02); P = P + (.0026 * noise(P, 17, 8, 2))[..., None] * v3(1, .8, 1); x2 = -.0030 * up * np.maximum(np.sin(y * 210 + a * 3 + 2 * np.sin(a * 2)), 0) ** 3 * step(.03, .06, y)
    P = P + x2[..., None] * np.stack([c, c * 0, s], -1); return to(TIP, P.astype(F))


def hat(u, v):
    return felt(_K(v), _O(v), _H(v), u)


def crown_at(u, y, out=0.0):
    """Point du bas de la calotte, à la hauteur y."""
    i = (_D > .53) & (_D < .80); vv = np.interp(y, _PR[i, 2], _D[i]); return felt(_K(vv), _O(vv) + out, _H(vv), u)


def hat_paint(c):
    u, v, P = c.u, c.v, c.P; Q = to(np.linalg.inv(TIP), P); off, y = _O(v), _H(v); under = v < _D[7]; inner = v < _D[2] + .005; brim = off > .012
    n = noise(P, 9, 3, 4); c.col = tone(FELT * F([1.06, 1.0, .94]), 1.08 + .20 * n + .10 * noise(P, 130, 5, 3)); c.col = mix(c.col, FELT * 1.62 + F([.04, .034, .024]), .55 * step(.02, .5, noise(P, 13, 44, 4)) * ~under); c.col = mix(c.col, FELT * F([.46, .42, .40]), .72 * bell(y - .006, .016) * ~brim * ~under + .45 * step(.05, .45, noise(P, 8, 47, 3)))
    c.col = mix(c.col, FELT * 1.95 + .04, .55 * bell(off - .1205, .0035)); c.col = mix(c.col, FELT * .62, .55 * under); c.col = mix(c.col, FELT * 1.5 + .03, .5 * step(.06, .13, y) * step(-.1, .5, noise(P, 26, 48, 3))); salt = bell(off - .034 - .006 * noise(P, 20, 9, 2), .0035) * (v > _D[9]); c.col = mix(c.col, FELT * 1.9 + .06, .28 * salt)
    c.rough[:] = .95; c.cloth[:] = .8; a = u * TAU
    if inner.any():
        k = c.col.copy(); leather(c, LEATHER * .7, None, 3); c.col = np.where(inner[:, None], c.col, k); c.rough = np.where(inner, .6, .95)
    sew(c, a * .24, np.where(brim & ~under, off - .1125, 9), FELT * 1.7 + .04, .0062, .25)
    k = box2((u - .66) * TAU * .115 + .25 * (y - .088), y - .088 - .2 * (u - .66), .024, .021, .005); on = (~brim) & (v > _D[14]); fill(c, on * step(.0008, -.0008, k), tone(FELT * F([1.5, 1.42, 1.26]), 1 + .2 * noise(P, 40, 6, 3)), .95, .7); c.col = c.col * (1 - .5 * on * bell(k, .0022))[:, None]; fill(c, on * stitches((u - .66) * .72 + y, k + .0045, .0075, .0014), THREAD, .8)

    def h(P, u, v):
        return .00030 * noise(P, 420, 11, 2) + .0008 * noise(P, 70, 12, 3) + .0016 * step(.0010, -.0010, box2((u - .66) * TAU * .115 + .25 * (_H(v) - .088), _H(v) - .088 - .2 * (u - .66), .024, .021, .005)) * (v > _D[14])
    c.bump(h)


def band(u, v):
    q = np.array([(0, 0), (.0034, .0006), (.0042, .003), (.0036, .015), (.0040, .027), (.0032, .0294), (0, .030)]); s = np.linspace(0, 1, 7); return crown_at(u, .0065 + np.interp(v, s, q[:, 1]) + .0012 * np.sin(u * TAU * 3), np.interp(v, s, q[:, 0]) + .0004)


def band_paint(c):
    leather(c, LEATHER * F([1.02, .95, .88]), None, 8); y = np.interp(c.v, np.linspace(0, 1, 7), [0, .0006, .003, .015, .027, .0294, .030]); c.col = mix(c.col, LEATHER * .42, .6 * np.maximum(bell(y - .001, .002), bell(y - .029, .002)) + .35 * step(.1, .5, noise(c.P, 22, 4, 3))); sew(c, c.u * TAU * .124, y - .0055, ROPE * 1.35, .0068, .35); sew(c, c.u * TAU * .124, y - .0245, ROPE * 1.35, .0068, .35); c.bump(lambda P, u, v: leather_h(P, 8) * 1.4)


def tube(pts, r, caps=.08):
    """Tube souple le long de points ; `r` : rayons le long."""
    path = smooth_path(pts, 10); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); L /= L[-1]; r = np.atleast_1d(np.asarray(r, F)); T = np.gradient(path, axis=0); T = unit(T); up = np.array([.31, .2, .93]); B = [unit(np.cross(T[0], up))]
    for t in T[1:]:
        b = B[-1] - t * (B[-1] @ t); B.append(b / np.linalg.norm(b))
    B = np.array(B); N = np.cross(T, B)

    def f(u, v):
        s = np.clip((v - caps) / (1 - 2 * caps), 0, 1); q = lambda A: np.stack([np.interp(s, L, A[:, i]) for i in range(3)], -1); rr = np.interp(s, np.linspace(0, 1, len(r)), r); e = np.where(v < caps, v / caps, np.where(v > 1 - caps, (1 - v) / caps, 1)); bulge = np.sqrt(np.clip(1 - (1 - e) ** 2, 0, 1)); push = np.where(v < caps, -1, np.where(v > 1 - caps, 1, 0)) * (1 - np.cos(np.clip(1 - e, 0, 1) * 0)) ; a = u * TAU
        return q(path) + (np.cos(a)[..., None] * q(B) + np.sin(a)[..., None] * q(N)) * (rr * bulge)[..., None] + q(T) * (np.where(v < caps, -(e * 0 + 1 - e), np.where(v > 1 - caps, 1 - e, 0)) * rr * .9)[..., None] + push[..., None] * 0
    f.core = lambda m: path[np.argmin(((m[:, None] - path[None]) ** 2).sum(-1), axis=1)]
    return f


FLIES = [(.655, SCARF * F([1.35, .95, .95]), 0), (.735, np.array([.60, .52, .38], F), 1), (.155, SCARF * F([1.3, .9, .9]), 2)]


def ornaments():
    """Hameçon d'os, corps des mouches (leurs plumes sont dans poils.py)."""
    out = []
    for i, (u, col, k) in enumerate(FLIES):
        P0 = crown_at(np.array([u], F), np.array([.033], F), .0065)[0]; n = unit(P0 * v3(1, 0, 1)); s = v3(-n[2], 0, n[0])
        f = tube([P0 + n * .002 + v3(0, -.013, 0), P0 + n * .004, P0 + n * .003 + v3(0, .014, 0)], [.0028, .0060, .0036], .12)

        def paint(c, col=col):
            w = .5 + .5 * np.sin(c.v * 58 + c.u * TAU); c.col = tone(col * .85, .6 + .5 * w); fill(c, bell((c.v * 7) % 1 - .5, .10), BRASS * 1.3, .35, 0, .8); c.rough[:] = .7; c.cloth[:] = .5; c.bump(lambda P, u, v: .0005 * (.5 + .5 * np.sin(v * 58 + u * TAU)))
        out.append(Sheet(f"mouche_{i}", "tete", "chapeau", paint, frame="chapeau", f=f, us=np.linspace(0, 1, 9), vs=np.linspace(0, 1, 9), core=f.core, density=1.6))
        g = tube([P0 + n * .003 + v3(0, -.010, 0), P0 + n * .005 + v3(0, -.020, 0), P0 + n * .006 + s * .005 + v3(0, -.026, 0), P0 + n * .006 + s * .011 + v3(0, -.021, 0), P0 + n * .006 + s * .012 + v3(0, -.014, 0)], [.0010, .0010, .0010, .0009, .0003]); out.append(Sheet(f"ardillon_{i}", "tete", "chapeau", lambda c: brass(c, F([.34, .33, .31])), frame="chapeau", f=g, us=np.linspace(0, 1, 6), vs=np.linspace(0, 1, 13), core=g.core, density=1.0))
    P0 = crown_at(np.array([.700], F), np.array([.036], F), .0070)[0]; n = unit(P0 * v3(1, 0, 1)); s = v3(-n[2], 0, n[0]); q = P0 + n * .003
    g = tube([q + v3(0, .026, 0), q + v3(0, .004, 0), q + v3(0, -.014, 0), q + s * .006 + v3(0, -.024, 0), q + s * .0145 + v3(0, -.020, 0), q + s * .0165 + v3(0, -.007, 0)], [.0030, .0028, .0028, .0027, .0022, .0004])

    def bone(c):
        c.col = tone(BONE * F([1.02, .96, .84]), 1 + .16 * noise(c.P * F([1, .2, 1]), 260, 3, 3)); c.rough[:] = .45; c.skin[:] = .15
    out.append(Sheet("hamecon", "tete", "chapeau", bone, frame="chapeau", f=g, us=np.linspace(0, 1, 9), vs=np.linspace(0, 1, 22), core=g.core, density=1.4)); return out


def beard_weights(P):
    y = P[:, 1] - HEAD[1, 3]; k = step(.135, .070, y); low = .8 * step(.030, -.060, y); return {"tete": 1 - k, "machoire": k - low, "barbe": low}


def pieces():
    nape = lambda P: (lambda k: {"tete": k, "buste": 1 - k})(step(-.055, .015, P[:, 1] - HEAD[1, 3])); jaw = lambda P: (lambda y, z: (lambda k: {"machoire": k, "tete": 1 - k})(step(.0905, .0855, y) * step(.02, -.03, z) * step(-.02, .01, y)))(P[:, 1] - HEAD[1, 3], P[:, 2] - HEAD[2, 3])
    face_w = lambda P: (lambda a, b: {"tete": np.clip(a["tete"] - b["machoire"], 0, 1), "machoire": b["machoire"], "buste": a["buste"]})(nape(P), jaw(P)); beard_w = beard_weights
    us = np.linspace(0, 1, 57); vs = np.unique(np.concatenate([_D, (_D[3:6] + _D[4:7]) / 2, (_D[9:13] + _D[10:14]) / 2, (_D[15:22] + _D[16:23]) / 2]))
    return [Solid("visage", "tete", face_w, face_paint, frame=HEAD, sdf=skull, lo=(-.128, -.085, -.160), hi=(.128, .320, .140), cell=.0021, tris=6600, keep=lambda p: np.maximum(np.exp(-(np.linalg.norm(sym(p) - EYE, axis=-1) / .026) ** 2), .7 * np.exp(-(np.linalg.norm(p - v3(0, .115, -.125), axis=-1) / .034) ** 2)), density=2.3),
            Solid("barbe", "tete", beard_w, hair_paint(.92), frame=HEAD, sdf=beard_volume, lo=(-.112, -.095, -.145), hi=(.112, .185, .035), cell=.0030, tris=1700, density=.95),
            Solid("cheveux", "tete", "tete", hair_paint(1.0, .25), frame=HEAD, sdf=hair_volume, lo=(-.122, .035, -.10), hi=(.122, .315, .150), cell=.0034, tris=900, density=.7),
            Sheet("chapeau", "tete", "chapeau", hat_paint, frame="chapeau", f=hat, us=us, vs=vs, core=lambda m: np.stack([m[:, 0] * .55, m[:, 1] * 0 + np.where(np.hypot(m[:, 0], m[:, 2]) > .135, m[:, 1], .05), m[:, 2] * .55], -1), density=.95),
            Sheet("ruban", "tete", "chapeau", band_paint, frame="chapeau", f=band, us=np.linspace(0, 1, 61), vs=np.linspace(0, 1, 7), core=v3(0, .02, 0), density=1.1)] + eyes() + ornaments()
