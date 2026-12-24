"""Corps habillé du pêcheur : pantalon, bottes, pull, gilet ciré et ses poches."""
from atelier import (ARM_OUT, BIND, F, INV, SIDES, Sheet, Solid, TAU, at, bell, box2, capsule, chain, curve, ell, eventail, froisse, knit, mix, noise, np, oval, pli, rot, smax, smin, step, to, unit, v3)
from matieres import (BOOTS, BRASS, COAT, LEATHER, MUD, PANTS, ROPE, THREAD, WOOL, brass, fill, fuzz, leather, leather_h, mud, noise as _n, oilcloth, rubber, sew, stitches, tone, twill, wool_col)  # noqa: F401

TILT = .12                                       # le buste est voûté vers l'avant (FisherBody.TORSO_TILT)
TORSO = BIND["buste"] @ rot("x", -TILT)          # repère droit du buste : y de 0 (ceinture) à 0,6 (cou)
UNTILT = rot("x", TILT)


def blend(t, a, b, w=None):
    k = step(0, 1, t); return {a: 1 - k, b: k}


# --- Pantalon ----------------------------------------------------------------------------------------------------
# Profils d'une jambe : distance depuis la hanche -> demi-largeur, avant, arrière.
LX = curve([(-.10, .100), (0, .098), (.12, .092), (.25, .081), (.38, .071), (.44, .072), (.485, .079), (.518, .063), (.585, .058), (.70, .058)])
LF = curve([(-.10, .098), (0, .098), (.12, .098), (.25, .088), (.38, .077), (.44, .079), (.485, .080), (.518, .062), (.585, .058), (.70, .058)])
LB = curve([(-.10, .110), (0, .110), (.12, .098), (.25, .084), (.38, .070), (.44, .069), (.485, .083), (.518, .067), (.585, .062), (.70, .062)])


def leg_surface(s, th, sx):
    """Plis du pantalon : creux du genou, étoffe qui casse sur la botte, fronces de l'aine."""
    d = eventail(s, th, .435, np.pi, .0085, 3.2, .034, 1.25) + pli(s, th, .488, .012, .0080, .009, .4 * sx, 0, 1.6) + pli(s, th, .462, .012, .0070, -.009, 1.3, np.pi * .8, .8)
    d = d + pli(s, th, .355, .018, .0055, .020, -1.0 * sx, -.4 * sx, .75) + pli(s, th, .055, .020, .0075, .045 * sx, .2, -.5 * sx, .55) + pli(s, th, .105, .022, .0060, .055 * sx, .1, -.3 * sx, .50) + pli(s, th, .17, .024, .0040, .05 * sx, -.4, 0, .6)
    return d + pli(s, th, .06, .020, .0070, .012, 0, np.pi, .6) + pli(s, th, .11, .022, .0045, -.012, 0, np.pi, .6)


def knee_patch(s, th, r):
    return box2(th * r, s - .418, .043, .050, .014)


def pocket_leg(s, th, r):
    a = np.arctan2(np.sin(th - 1.45), np.cos(th - 1.45)) * r
    return box2(a, s - .235, .047, .056, .010), box2(a, s - .196, .050, .021, .008), a


def pants_parts(p):
    out = []
    for n, sx in SIDES:
        q = to(INV["cuisse_" + n], p); s = -q[..., 1]; d, th, r = oval(q, LX(s), LF(s), LB(s), 2.15); out.append((n, sx, q, s, d, th, r))
    return out


def pants_sdf(p):
    y, best = p[..., 1], None; hip = p - v3(0, 0, .02)
    for n, sx, q, s, d, th, r in pants_parts(p):
        on = step(-.02, .05, s); d = d - (leg_surface(s, th, sx) + .0035 * froisse(p * F([1, 1.5, 1]), 11, 3 + sx)) * on
        d = d - .0030 * step(.0015, -.0015, knee_patch(s, th, r))
        if sx > 0:
            a, f, _ = pocket_leg(s, th, r); d = d - .015 * step(.004, -.004, a) * (.75 + .25 * step(.17, .28, s)) - .006 * step(.002, -.002, f)
        d = smax(d, s - .60, .006); best = d if best is None else smin(best, d, .014)
    w = np.interp(y, [.84, .90, .95, 1.0], [.10, .172, .170, .160]).astype(F); fr = np.interp(y, [.84, .90, .95, 1.0], [.075, .116, .122, .128]).astype(F); bk = np.interp(y, [.84, .90, .95, 1.0], [.09, .132, .134, .124]).astype(F)
    d, th, r = oval(hip, w, fr, bk, 2.3); d = smax(d, .845 - y, .05); d = smin(d, ell(np.stack([np.abs(p[..., 0]), y, p[..., 2]], -1), (.072, .905, .092), (.078, .080, .066)), .035)
    d = d - .004 * froisse(p * F([1, 2.2, 1]), 9, 12) - .0035 * bell(np.abs(p[..., 0]) - .012 - .0, .004) * (p[..., 2] < 0) * step(.88, .91, y)
    return smax(smin(best, d, .045), y - 1.005, .006)


def pants_w(p):
    out = {}; tot = 0
    side = step(-.028, .028, p[..., 0]); up = step(.925, .985, p[..., 1] + .45 * np.abs(p[..., 0]) - .03)
    for n, sx in SIDES:
        q = to(INV["cuisse_" + n], p); s = -q[..., 1]; k = side if sx > 0 else 1 - side; k = k * (1 - up)
        low = step(-.015, .115, s); knee = step(.375, .487, s); half = np.clip(1 - np.abs(low - .5) * 2, 0, 1); mid = np.clip(1 - np.abs(knee - .5) * 2, 0, 1)
        out["hanche_mi_" + n] = k * (half + (1 - low) * .35 * (low < .5) * (1 - half)); thigh = np.clip(low - .5, 0, .5) * 2 * (1 - np.minimum(knee * 2, 1)); out["cuisse_" + n] = k * thigh
        out["genou_mi_" + n] = k * mid; out["tibia_" + n] = k * np.clip(knee - .5, 0, .5) * 2
        tot = tot + out["hanche_mi_" + n] + out["cuisse_" + n] + out["genou_mi_" + n] + out["tibia_" + n]
    out["bassin"] = np.clip(1 - tot, 0, 1)
    return out


def pants_paint(c):
    P = c.P; w = c.wear(.006); k = .98 * (1 + .15 * noise(P, 7, 21, 4)); c.col = tone(PANTS * F([1.12, 1.05, .98]), k); c.cloth[:] = .7; c.rough[:] = .92
    c.col = mix(c.col, PANTS * 1.5 + F([.025, .022, .016]), .36 * np.clip(step(.04, .25, w) + .6 * step(.1, .6, noise(P, 10, 22, 4)), 0, 1)); c.col = mix(c.col, PANTS * .40, .55 * step(.04, .22, -w))
    d = [x[4] for x in pants_parts(P)]; H = []
    for i, (n, sx, q, s, dd, th, r) in enumerate(pants_parts(P)):
        m = (d[i] <= d[1 - i]) * (P[..., 1] < .93); a = th * r
        # Couture de côté, surpiquée ; genouillère de drap plus clair ; poche de la cuisse droite.
        e = np.arctan2(np.sin(th - sx * np.pi / 2), np.cos(th - sx * np.pi / 2)) * r; c.col = c.col * (1 - .55 * bell(e, .0016) * m)[..., None]; fill(c, m * np.maximum(stitches(s, e - .006), stitches(s, e + .006)), THREAD * .8, .8)
        k = knee_patch(s, th, r); inside = step(.001, -.001, k) * m; fill(c, inside, tone(PANTS * F([1.45, 1.36, 1.22]), 1 + .22 * noise(P, 18, 31 + i, 4)), .95, .7); fill(c, inside * .55 * step(.04, .2, w), PANTS * 2.6); c.col = c.col * (1 - .55 * bell(k, .0022) * m)[..., None]
        ang = np.arctan2(s - .418, a) * .06; fill(c, m * stitches(ang, k + .0062, .0085, .0016), THREAD * 1.1, .8)
        if sx > 0:
            k, f, aa = pocket_leg(s, th, r); c.col = c.col * (1 - .5 * np.maximum(bell(k, .003) * step(-.0, .004, f), bell(f, .0025)) * m)[..., None]; fill(c, m * np.maximum(stitches(aa + s, k + .005) * (f > .001), stitches(aa + s, f + .005)), THREAD * .8, .8)
            b = np.hypot(aa, s - .205); fill(c, m * step(.0088, .0078, b), tone(BRASS, 1.0 - .5 * step(.006, .008, b)), .4, 0, .8)
    fly = np.abs(P[..., 0] - .016) ; f = (P[..., 2] < -.02) * (P[..., 1] > .89); c.col = c.col * (1 - .5 * bell(fly, .0016) * f)[..., None]
    s = np.minimum(-to(INV["cuisse_d"], P)[..., 1], 9); low = step(.33, .60, s); mud(c, .55 * low ** 2 + .16 * step(.36, .44, s) * step(.0, .5, noise(P, 9, 7, 2)), 3)

    def h(P, u, v):
        q = to(INV["cuisse_d"], P); return .00016 * twill(np.arctan2(q[..., 0], -q[..., 2]) * .08, P[..., 1]) + .0010 * froisse(P * F([1, 1.8, 1]), 30, 40) + .00018 * fuzz(P)
    c.bump(h)


# --- Bottes ------------------------------------------------------------------------------------------------------
BX = curve([(.06, .073), (.10, .072), (.20, .068), (.30, .061), (.38, .053), (.43, .050), (.50, .046)])
BF = curve([(.06, .070), (.10, .069), (.20, .064), (.30, .058), (.38, .055), (.43, .058), (.50, .050)])
BB = curve([(.06, .076), (.10, .076), (.20, .078), (.30, .069), (.38, .058), (.43, .060), (.50, .058)])


def sole2(p, sx):
    """Contour de la semelle vu de dessus."""
    q = np.stack([p[..., 0] * sx, p[..., 2]], -1); disc = lambda x, z, r: np.hypot(q[..., 0] - x, q[..., 1] - z) - r
    d = smin(disc(0, .024, .039), disc(.002, -.035, .033), .035); d = smin(d, disc(.006, -.112, .047), .045)
    return smin(d, disc(-.001, -.150, .0425), .040)


def boot_parts(p, sx):
    s = -p[..., 1]; f = p + v3(0, .43, 0); x, y, z = f[..., 0] * sx, f[..., 1], f[..., 2]; d, th, r = oval(p, BX(s), BF(s), BB(s), 2.05)
    d = d - (pli(s, th, .345, .013, .0060, .010, .3, 0, 1.2) + pli(s, th, .388, .012, .0075, -.008, 1.2, 0, 1.0) + pli(s, th, .30, .016, .0035, .014, 2.0, np.pi, 1.0) + pli(s, th, .415, .010, .0050, .004, .3, 0, .8)) * step(.22, .27, s)
    d = smax(d, s - .47, .03); d = smax(d, .098 - s, .003)
    g = np.stack([x, y, z], -1); foot = ell(g, (0, -.042, .024), (.0415, .050, .046)); foot = smin(foot, chain(g, [(0, .0, -.004), (0, -.034, -.070), (.004, -.054, -.118)], [.050, .043, .034]), .028)
    foot = smin(foot, ell(g, (.004, -.058, -.118), (.0475, .034, .055)), .022); foot = smin(foot, ell(g, (-.002, -.056, -.158), (.0425, .033, .037)), .016)
    crease = pli(-z, x * 12, .092, .009, .0040, .003, .5) + pli(-z, x * 12, .070, .010, .0045, -.003, .2); foot = foot - crease * step(-.045, -.01, y)
    foot = foot - .0022 * step(.129, .132, -z - 3.2 * x * x) - .0020 * step(-.058, -.060, y) - .0018 * step(.0, -.004, y - .004 + .35 * z) * step(.030, .036, z)
    foot = smax(foot, -.080 - y, .006); d = smin(d, foot, .030)
    # Revers du haut, retourné.
    cuff = np.abs(oval(p, BX(s) + .0095, BF(s) + .0095, BB(s) + .0095, 2.05)[0] + .0015 * np.sin(th * 3 + 1)) - .0050; cuff = smax(smax(cuff, s - .152 - .004 * np.sin(th * 2 + sx), .004), .088 - s, .004); d = smin(d, cuff, .004)
    d = smax(d, -(oval(p, BX(s) - .0055, BF(s) - .0055, BB(s) - .0055, 2.05)[0] + np.maximum(s - .150, 0) * 2), .002)
    # Semelle à talon et crampons.
    o = sole2(f, sx); so = smax(np.abs(y + .0795) - .0065, o - .0055, .003); lug = .0045 * step(-.2, .2, np.sin(TAU * z / .021)) * step(.012, .010, np.abs(np.abs(x) - .020)); tread = smax(np.abs(y + .088) - .0085 + lug * (y < -.090), o - .0015, .002)
    tread = smax(tread, .004 - np.abs(np.hypot((z + .030) * .9, (y + .104) * 1.0) - .0) + .0155 - .004, .004)
    return d, np.minimum(so, tread), th, s, o


def boot(n, sx):
    def sdf(p):
        d, so, *_ = boot_parts(p, sx); return np.minimum(d, so)

    def weights(P):
        q = to(INV["tibia_" + n], P); k = step(-.375, -.455, q[..., 1]); return {"tibia_" + n: 1 - k, "pied_" + n: k}

    def paint(c):
        P = c.P; d, so, th, s, o = boot_parts(P, sx); w = c.wear(.004); rubber(c, w, 5 * (sx + 2)); foot = P + v3(0, .43, 0)
        cuff = step(.155, .150, s) * (oval(P, BX(s), BF(s), BB(s), 2.05)[0] > .0042); fill(c, cuff, tone(BOOTS * F([1.75, 1.85, 1.65]), 1 + .22 * noise(P, 22, 8, 3)), .72, .35); inner = (s < .16) * (oval(P, BX(s), BF(s), BB(s), 2.05)[0] < -.004); fill(c, inner, tone(ROPE * .72, 1 + .2 * noise(P, 60, 3, 2)), .95, .8)
        c.col = c.col * (1 - .45 * bell(s - .156, .003))[..., None]; sole = so < d; fill(c, sole, tone(BOOTS * .62, 1 + .25 * noise(P, 40, 2, 3)), .85); c.col = c.col * (1 - .5 * bell(d - so, .0022))[..., None]
        low = step(.02, -.075, foot[..., 1]); mud(c, .18 + .70 * low + .25 * step(.18, .40, s) * (1 - low) * step(-.2, .5, noise(P, 8, 9 + sx, 2)), 11 + sx)
        c.bump(lambda P, u, v: .0006 * noise(P, 45, 5, 3) + .00025 * noise(P, 260, 6, 2) + .0008 * step(-.12, .22, noise(P, 24, 82 + sx, 5) + 1.25 * step(.02, -.075, P[..., 1] + .43) - .75))
    return Solid("botte_" + n, "corps", weights, paint, frame="tibia_" + n, sdf=sdf, lo=(-.10, -.54, -.215), hi=(.10, -.07, .11), cell=.0030, tris=2900, density=.85)


# --- Buste : pull ------------------------------------------------------------------------------------------------
_Y = [-.03, 0, .05, .15, .25, .35, .43, .50, .555, .60, .66]
TX = curve(list(zip(_Y, [.156, .158, .160, .165, .171, .178, .176, .148, .096, .070, .064])))
TF = curve(list(zip(_Y, [.126, .130, .137, .147, .146, .138, .126, .108, .084, .068, .062])))
TB = curve(list(zip(_Y, [.122, .124, .123, .127, .139, .149, .146, .122, .090, .070, .064])))


def torso(q, off=0.0):
    y = q[..., 1]; return oval(q - v3(0, 0, .006), TX(y) + off, TF(y) + off, TB(y) + off, 2.35)


def sweater_sdf(q):
    y = q[..., 1]; d, th, r = torso(q, -.004); d = d - pli(y, th, .075, .014, .0050, .010, .4, 0, 1.4) - pli(y, th, .115, .018, .0045, -.012, 1.0, 0, 1.4) - .003 * froisse(q * F([1, 1.7, 1]), 12, 5)
    d = smax(smax(d, -.012 - y, .004), y - .60, .004)
    # Col roulé, épais et avachi.
    a = np.arctan2(q[..., 0], -q[..., 2] + .008); rho = np.hypot(q[..., 0], q[..., 2] - .008); yc = y - .600 - .006 * np.cos(a) * -1
    ring = np.hypot(np.maximum(np.abs(yc) - .017, 0), rho - .079 - .004 * np.sin(a * 2 + 1)) - .0125; ring = ring - .0014 * np.cos(a * 34)
    d = smin(d, ring, .010); return d


def sweater_paint(c):
    q = c.P; y = q[..., 1]; th = np.arctan2(q[..., 0], -q[..., 2]); a, b = th * 92 / TAU, y / .0062; hh, who = knit(a, b, 3); col = step(.572, .578, y); rib = .5 + .5 * np.cos(th * 34)
    c.col = wool_col(WOOL * F([1.10, 1.12, 1.16]), q, who, hh * (1 - col) + col * rib, 4); c.cloth[:] = 1.0; c.rough[:] = .95
    c.bump(lambda P, u, v: (.0016 * knit(np.arctan2(P[..., 0], -P[..., 2]) * 92 / TAU, P[..., 1] / .0062, 3)[0]) * (1 - step(.572, .578, P[..., 1])) + .0002 * fuzz(P))


# --- Gilet de toile cirée ----------------------------------------------------------------------------------------
THICK = .0080
HALF = curve([(0, .030), (.05, .031), (.25, .036), (.40, .046), (.48, .064), (.56, .092), (.64, .100)])       # demi-ouverture devant


def arm_axis(sx):
    s = (UNTILT @ np.append(np.array([sx * .214, .5, -.04]), 1))[:3]; d = (UNTILT @ rot("z", sx * ARM_OUT))[:3, :3] @ np.array([0, -1, 0]); return s.astype(F), d.astype(F)


def pockets(q):
    """Quatre poches à soufflet : (distance à la poche, distance au rabat, abscisse et hauteur depuis le centre)."""
    x = np.arctan2(np.abs(q[..., 0]), -q[..., 2] + .02) * .168; y = q[..., 1]; lo = (x - .124, y - .128); hi = (x - .112, y - .335)
    a = box2(lo[0], lo[1], .049, .047, .012), box2(lo[0], lo[1] - .026, .052, .0215, .010 ); b = box2(hi[0], hi[1], .038, .036, .010), box2(hi[0], hi[1] - .019, .041, .0185, .009)
    low = q[..., 1] < .235; pick = lambda m, n: np.where(low, m, n)
    return pick(a[0], b[0]), pick(a[1] + .0028 * 0, b[1]), pick(lo[0], hi[0]), pick(lo[1], hi[1])


def vest_volume(q):
    y = q[..., 1]; p = np.stack([np.abs(q[..., 0]), y, q[..., 2]], -1); d, th, r = torso(q, .013); d = d - .010 * step(.20, .02, y) * (.5 + .5 * np.cos(th * 5 + y * 8 + .6))
    d = smax(d, y - .60, .02); s, ax = arm_axis(1); d = smin(d, chain(p, [(.062, .566, .010), (.120, .517, .013), (.168, .489, .016), (.192, .476, .018)], [.034, .046, .0490, .0420]), .050)
    sg = np.where(q[..., 0] > 0, 1, -1); t = (p - s) @ ax
    # Étoffe : tension sous le bras, taille qui casse, dos qui flotte.
    fr = q[..., 2] < 0; arm = np.exp(-((p[..., 0] - .150) / .045) ** 2 - ((y - .43) / .055) ** 2); d = d - .0042 * arm * np.cos((y * 1.0 + p[..., 0] * .9) * 190 + sg)
    d = d - pli(y, th, .205, .020, .0050, .034, .9, np.pi * .8, .70) - pli(y, th, .150, .019, .0045, -.030, .2, -np.pi * .7, .62) - pli(y, th, .285, .026, .0036, .048, 2.4, np.pi, .60) - .0050 * froisse(q * F([1.0, 1.35, 1.0]), 8.5, 17) * step(.0, .06, y)
    pk, fl, _, py = pockets(q); sewn = 1 - .75 * step(.012, .044, py + .010 * (y > .235)); front = step(-.02, -.05, q[..., 2]) * step(.0, .02, .40 - y); d = d - front * (.0125 * sewn * step(.006, -.006, pk) * (.82 + .18 * bell(pk + .02, .02)) + .0050 * sewn * step(.0028, -.0028, fl))
    x = p[..., 0] - HALF(y); d = d - .0020 * step(.024, .021, x) * fr * step(.52, .46, y)                    # patte de boutonnage
    # Empiècement du dos, et pièce cousue.
    d = d - .0016 * step(.0, .003, y - .43 - .10 * q[..., 0] ** 2) * step(.02, .05, q[..., 2]) - .0022 * step(.0012, -.0012, back_patch(q)) * (q[..., 2] > 0)
    return d, t


def back_patch(q):
    x = np.arctan2(q[..., 0], q[..., 2]) * .165 - .062; y = q[..., 1] - .285; return box2(x * .995 + y * .10, y - x * .10, .037, .042, .008)


def front_patch(q):
    return box2(np.arctan2(q[..., 0], -q[..., 2] + .02) * .168 - .062, q[..., 1] - .225, .020, .017, .005)


def vest_sdf(q):
    y = q[..., 1]; v, t = vest_volume(q); d = smax(v, -(v + THICK), .0016); hem = .0022 * step(.018, .015, y - .050) * (v > -THICK * .5); d = d - hem
    x = np.abs(q[..., 0]); wave = .004 * np.sin(np.arctan2(q[..., 0], q[..., 2]) * 3 + .5); d = smax(d, .048 + wave - y, .003)
    corner = .030 - np.minimum(y - .048, .030); d = smax(d, np.where(q[..., 2] < .01, HALF(y) + corner * corner / .060 * (y < .078) - x, -1), .003)
    rho = np.hypot(q[..., 0], q[..., 2] - .010); return smax(d, np.where(y > .53, .084 - rho, -1), .003)


def vest_w(P):
    q = to(np.linalg.inv(TORSO), P); a = np.abs(np.arctan2(q[..., 0], -q[..., 2])); w = {}; tot = 0
    for n, sx in SIDES:
        side = q[..., 0] * sx > 0; k = side * .45 * step(.150, .235, q[..., 0] * sx) * step(.40, .50, q[..., 1]); w["epaulette_" + n] = k
        pan = side * step(1.35, .70, a) * step(.57, .40, q[..., 1]) * (q[..., 2] < .02) * (1 - k); w["pan_" + n] = pan; tot = tot + k + pan
    w["buste"] = np.clip(1 - tot, 0, 1); return w


def vest_paint(c):
    q = c.P; y = q[..., 1]; w = c.wear(.0045); v, t = vest_volume(q); lining = v < -THICK * .55; oilcloth(c, w); front = (q[..., 2] < -.02) & (y < .40)
    pk, fl, px, py = pockets(q); on = front * 1.0; c.col = c.col * (1 - .55 * on * np.maximum(bell(pk, .0032) * (fl > 0), bell(fl, .0028)))[..., None]
    sew(c, px + py, np.where(front & (fl > .001), pk + .0060, 9)); sew(c, px + py, np.where(front, fl + .0055, 9))
    x = np.abs(q[..., 0]) - HALF(y); edge = (q[..., 2] < 0) & (y < .50); sew(c, y, np.where(edge & (pk > .004), x - .0225, 9)); sew(c, y, np.where(edge, x - .005, 9)); th = np.arctan2(q[..., 0], q[..., 2]); sew(c, th * .17, np.where(x > .028, y - .066 - .004 * np.sin(th * 3 + .5), 9))
    yoke = y - .43 - .10 * q[..., 0] ** 2; back = q[..., 2] > .03
    c.col = c.col * (1 - .5 * back * bell(yoke, .0025))[..., None]; sew(c, q[..., 0], np.where(back & (np.abs(q[..., 0]) < .185), yoke - .0055, 9)); side = np.abs(np.abs(th) - 1.75) * .17; c.col = c.col * (1 - .5 * bell(side, .0020) * (y < .42))[..., None]; sew(c, y, np.where(y < .42, side - .0055, 9))
    for k, where, tint in ((back_patch(q), back, COAT * F([1.62, 1.55, 1.30]) + .03), (front_patch(q), (q[..., 2] < 0) & (q[..., 0] > 0), COAT * F([1.5, 1.45, 1.25]) + .03)):
        fill(c, where * step(.0008, -.0008, k), tone(tint, 1 + .20 * noise(q, 26, 55, 4)), .9, .5); c.col = c.col * (1 - .5 * where * bell(k, .0024))[..., None]; fill(c, where * stitches(np.arctan2(q[..., 1] - q[..., 1].mean(), q[..., 0]) * 0 + q[..., 0] + q[..., 1] * 1.02, k + .0055, .0085, .0015), THREAD, .8)
    fill(c, lining, tone(COAT * F([.72, .68, .62]), 1 + .15 * noise(q, 30, 3, 3)), .95, .5); mud(c, .42 * step(.16, .05, y) + .08, 19)
    c.bump(lambda P, u, v: .0011 * froisse(P * F([1, 1.3, 1]), 26, 60, 2) + .00012 * noise(P, 500, 61) - .0005 * np.clip(1 - np.abs(noise(P + .01 * noise(P, 20, 8)[..., None], 26, 33, 3)) * 9, 0, 1))


# --- Manches courtes du gilet : posées par-dessus, elles glissent sur l'épaule sans jamais ouvrir l'aisselle ----------
CX = curve([(-.06, .003), (-.034, .005), (-.026, .020), (-.012, .034), (.004, .0435), (.035, .0550), (.065, .0605), (.10, .0640), (.16, .0670)])
CZ = curve([(-.06, .003), (-.034, .006), (-.026, .024), (-.012, .041), (.004, .0520), (.035, .0615), (.065, .0655), (.10, .0680), (.16, .0705)])


def short_sleeve(n, sx):
    def volume(p):
        s = -p[..., 1] - .008; q = p + np.stack([sx * .009 * step(.07, -.02, s), s * 0, s * 0], -1); d, th, r = oval(q, CX(s), CZ(s), CZ(s), 2.1)
        d = d - pli(s, th, .052, .014, .0042, .012, sx * .7, -sx * 1.6, .8) - pli(s, th, .088, .013, .0038, -.011, sx * 1.7, .4, .9) - .0032 * froisse(p * F([1, 1.5, 1]), 12, 50 + sx) - .0030 * np.sin(th * 3 + 1) * step(.05, .12, s); return d, th, s

    def sdf(p):
        v, th, s = volume(p); d = smax(v, -(v + .0066), .0015) - .0018 * step(.106, .109, s); return smax(smax(d, s - .126 - .003 * np.sin(th * 2 + sx), .003), -.029 - s, .003)

    def weights(P):
        s = -to(INV["epaule_" + n], P)[..., 1]; k = step(-.035, .025, s); arm = k * .75 * step(.0, .10, s); return {"epaulette_" + n: 1 - arm, "epaule_" + n: arm}

    def paint(c):
        P = c.P; v, th, s = volume(P); oilcloth(c, c.wear(.0045), None, 7 + sx); sew(c, th * .066, s - .108); sew(c, th * .066, s - .1135); c.col = c.col * (1 - .5 * bell(s - .121, .003))[:, None]
        inner = np.abs(np.arctan2(np.sin(th - sx * -np.pi / 2), np.cos(th - sx * -np.pi / 2))) * .066; c.col = c.col * (1 - .5 * bell(inner, .002))[:, None]
        fill(c, v < -.0040, tone(COAT * F([.72, .68, .62]), 1 + .15 * noise(P, 30, 3, 3)), .95, .5); c.bump(lambda P, u, v: .0011 * froisse(P * F([1, 1.3, 1]), 26, 60, 2) + .00012 * noise(P, 500, 61))
    return Solid("manche_courte_" + n, "corps", weights, paint, frame="epaule_" + n, sdf=sdf, lo=(-.092, -.140, -.092), hi=(.092, .040, .092), cell=.0028, tris=1500, density=1.0)


# --- Manches du pull ---------------------------------------------------------------------------------------------
# La manche naît sous la manche courte : rien ne dépasse à l'épaule.
SX = curve([(-.06, .003), (.034, .004), (.040, .022), (.056, .040), (.085, .0485), (.115, .0530), (.16, .0540), (.24, .0510), (.30, .0520), (.38, .0510), (.46, .0450), (.50, .0405), (.55, .0385)])
SZ = curve([(-.06, .003), (.034, .004), (.040, .024), (.056, .044), (.085, .0525), (.115, .0565), (.16, .0560), (.24, .0530), (.30, .0555), (.38, .0530), (.46, .0450), (.50, .0395), (.55, .0360)])


def sleeve(n, sx):
    patch = lambda p: box2(np.arctan2(p[..., 0], p[..., 2]) * .054, -p[..., 1] - .300, .034, .046, .030)

    def sdf(p):
        s = -p[..., 1]; d, th, r = oval(p, SX(s), SZ(s), SZ(s), 2.05); cuff = step(.482, .490, s)
        f = eventail(s, th, .287, 0, .0078, 3.0, .030, 1.2) + pli(s, th, .150, .017, .0055, .016, .4 * sx, -.6, 1.2) + pli(s, th, .195, .016, .0050, -.016, 1.5, .5, 1.1) + pli(s, th, .395, .015, .0055, .013, .8 * sx, 1.0, 1.3) + pli(s, th, .432, .014, .0065, -.012, 2.1, 2.5, 1.3) + pli(s, th, .468, .012, .0060, .006, .2, 0, 1.6)
        d = d - (f + .0030 * froisse(p * F([1, 1.7, 1]), 13, 70 + sx)) * (1 - cuff) - .0022 * step(.0012, -.0012, patch(p)) * (p[..., 2] > 0) - cuff * (.0028 + .0014 * np.cos(th * 22))
        return smax(smax(d, s - .536, .005), .040 - s, .004)

    def weights(P):
        s = -to(INV["epaule_" + n], P)[..., 1]; cap = 1.0; full = .75 * step(.0, .10, s - .008) + .25 * step(.10, .16, s); elbow = step(.235, .345, s); w = {"buste": 1 - cap, "epaulette_" + n: cap * (1 - full)}
        k = cap * full; mid = np.clip(1 - np.abs(elbow - .5) * 2, 0, 1); w["epaule_" + n] = k * np.clip(1 - 2 * elbow, 0, 1); w["coude_mi_" + n] = k * mid; w["coude_" + n] = k * np.clip(2 * elbow - 1, 0, 1); return w

    def h(P, u, v):
        th = np.arctan2(P[..., 0], -P[..., 2]); return .0015 * knit(th * 46 / TAU, P[..., 1] / .0060, 3)[0] * step(.490, .482, -P[..., 1]) * step(-.0005, .0012, np.where(P[..., 2] > 0, patch(P), 1)) + .0002 * fuzz(P)

    def paint(c):
        P = c.P; s = -P[..., 1]; th = np.arctan2(P[..., 0], -P[..., 2]); cuff = step(.482, .490, s); hh, who = knit(th * 46 / TAU, P[..., 1] / .0060, 3); w = c.wear(.004)
        c.col = wool_col(WOOL * F([1.10, 1.12, 1.16]), P, who, hh * (1 - cuff) + cuff * (.5 + .5 * np.cos(th * 22)), 14 + sx); c.col = c.col * (1 - .35 * step(.05, .25, -w))[..., None]; c.cloth[:] = 1.0; c.rough[:] = .95
        k = np.where(P[..., 2] > 0, patch(P), 1); m = step(.0008, -.0008, k); keep = c.col, c.rough; leather(c, LEATHER * 1.25, w, 4 + sx); c.col = mix(keep[0], c.col, m); c.rough = keep[1] * (1 - m) + c.rough * m; c.cloth *= 1 - m; c.col = c.col * (1 - .5 * bell(k, .0024))[..., None]
        fill(c, stitches(np.arctan2(s - .30, P[..., 0]) * .042, k + .0058, .0082, .0015), THREAD, .8); c.bump(h)
    return Solid("manche_" + n, "corps", weights, paint, frame="epaule_" + n, sdf=sdf, lo=(-.085, -.55, -.085), hi=(.085, .065, .085), cell=.0030, tris=2500, density=1.1)


def pieces():
    out = [Solid("pantalon", "corps", pants_w, pants_paint, sdf=pants_sdf, lo=(-.27, .33, -.17), hi=(.27, 1.02, .20), cell=.0045, tris=5600, density=.80),
           Solid("pull", "corps", lambda P: {"buste": 1.0}, sweater_paint, frame=TORSO, sdf=sweater_sdf, lo=(-.19, -.03, -.16), hi=(.19, .64, .17), cell=.0045, tris=1700, density=.80),
           Solid("gilet", "corps", vest_w, vest_paint, frame=TORSO, sdf=vest_sdf, lo=(-.30, .03, -.20), hi=(.30, .61, .20), cell=.0031, tris=8800, density=1.0)]
    for n, sx in SIDES:
        out += [boot(n, sx), sleeve(n, sx), short_sleeve(n, sx)]
    return out
