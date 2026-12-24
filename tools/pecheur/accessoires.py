"""Ce que le pêcheur porte sur lui : écharpe, col, boutons, brandebourgs, ceinture, couteau, bourse, lanterne, talisman, montre, sangles."""
from atelier import BIND, F, INV, SIDES, Sheet, Solid, TAU, at, bell, box2, capsule, chain, ell, knit, mix, noise, np, rot, smax, smin, smooth_path, step, to, unit, v3
from corps import BB, BF, BX, HALF, SX, TORSO, oilcloth, vest_sdf
from matieres import BONE, BRASS, COAT, LEATHER, ROPE, SCARF, THREAD, brass, fill, fuzz, leather, leather_h, mud, sew, stitches, tone, wool_col
from tete import tube

BELT = BIND["buste"]
RINGS = lambda n: np.linspace(0, 1, n)


def on_vest(x, y, out=0.0):
    """Point du gilet vu de face, et sa normale (repère du buste droit)."""
    z = np.linspace(-.26, 0, 900).astype(F); p = np.stack([np.full(900, x, F), np.full(900, y, F), z], -1); i = int(np.argmax(vest_sdf(p) < .0005)); q = p[i]; e = .004; g = np.array([float(vest_sdf((q + d)[None])[0] - vest_sdf((q - d)[None])[0]) for d in np.eye(3, dtype=F) * e]); n = unit(g).astype(F); return q + n * out, n


def turned(at_, n, up=(0, 1, 0)):
    """Repère posé sur une surface : +Y sort de l'étoffe."""
    n = unit(np.asarray(n, float)); x = unit(np.cross(np.asarray(up, float), n)); m = np.eye(4); m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, n, np.cross(x, n), at_; return m


def lathe(profile, squash=1.0):
    q = np.asarray(profile, F); s = np.linspace(0, 1, len(q))
    return lambda u, v: np.stack([np.cos(u * TAU) * np.interp(v, s, q[:, 0]), np.interp(v, s, q[:, 1]), np.sin(u * TAU) * np.interp(v, s, q[:, 0]) * squash], -1)


def turn(name, frame, profile, paint, bone, nu=14, density=1.0, squash=1.0, group="corps", core=None):
    q = np.asarray(profile, float); return Sheet(name, group, bone, paint, frame=frame, f=lathe(profile, squash), us=RINGS(nu + 1), vs=RINGS(len(q)), core=(0, float(q[:, 1].mean()), 0) if core is None else core, density=density)


def button(name, frame, r, bone, col=None):
    def paint(c):
        rho = np.hypot(c.P[:, 0], c.P[:, 2]); brass(c, col, .1 * step(.8, 1, rho / r)); hole = step(r * .16, r * .10, np.minimum(np.hypot(np.abs(c.P[:, 0]) - r * .28, c.P[:, 2]), 9)) * (c.P[:, 1] > 0); c.col = c.col * (1 - .8 * hole)[:, None]
    return turn(name, frame, [(r * .7, -.002), (r, 0), (r * 1.02, r * .22), (r * .88, r * .38), (r * .72, r * .28), (r * .001, r * .34)], paint, bone, 14, 1.6)


# --- Écharpe -----------------------------------------------------------------------------------------------------

def loop(k):
    """Tour d'écharpe : il s'affaisse devant, plisse dans sa longueur."""
    r, y, a, b, ph = ((.110, .588, .0185, .0300, .3), (.099, .618, .0165, .0260, 2.1))[k]

    def f(u, v):
        t = v * TAU + ph; s = u * TAU; front = .5 + .5 * np.cos(t); R = r + .006 * np.sin(2 * t + ph) + .004 * front; crease = .0042 * np.maximum(np.sin(s * 3 + t * 2.0 + 1.3 * np.sin(t * 2 + ph)), 0) ** 1.5 + .0022 * np.sin(s * 5 - t * 3) + .0030 * np.sin(t * 9 + s) * .5
        x, h = np.cos(s) * (a + crease * .8), np.sin(s) * (b + crease); lean = .35 + .15 * np.sin(t + 1); x, h = x * np.cos(lean) - h * np.sin(lean) * .6, h * np.cos(lean) + x * np.sin(lean) * .6; rr = R + x
        return np.stack([np.sin(t) * rr * 1.04, y + h - .026 * front**2 + .008 * np.sin(t + ph) + .010 * (1 - front) * (k == 0), -np.cos(t) * rr * (.98 + .10 * front) + .010], -1)
    return f


def loop_core(k):
    f = loop(k); v = np.linspace(0, 1, 200).astype(F); path = np.mean([f(np.full(200, u, F), v) for u in np.linspace(0, 1, 12, endpoint=False)], axis=0); return lambda m: path[np.argmin(((m[:, None] - path[None]) ** 2).sum(-1), axis=1)]


ENDS = [([(-.040, .572, -.128), (-.046, .530, -.158), (-.052, .470, -.172), (-.054, .400, -.178), (-.050, .325, -.182), (-.053, .268, -.181)], 0.0), ([(-.018, .570, -.136), (-.014, .525, -.164), (-.008, .465, -.176), (-.010, .400, -.180), (-.006, .352, -.182)], 1.7)]


def end(k):
    """Pan qui pend devant : large, mince, plié dans sa longueur."""
    path = smooth_path(ENDS[k][0], 12); ph = ENDS[k][1]; L = np.linspace(0, 1, len(path)); tilt = (.10, -.16)[k]

    def f(u, v):
        s = u * TAU; c = np.stack([np.interp(v, L, path[:, i]) for i in range(3)], -1); w = np.interp(v, [0, .18, .5, 1], [.018, .026, .031, .0325]); th = np.interp(v, [0, .2, 1], [.012, .0065, .0050]); X = np.sign(np.cos(s)) * np.abs(np.cos(s)) ** .75; q = X * w
        z = np.sin(s) * th * (1 - .25 * X**8) - .0052 * np.cos(q * 150 + ph + 1.2 * np.sin(v * 5)) * np.interp(v, [0, .2, 1], [.3, 1, .75]) - .004 * np.sin(v * 9 + ph + q * 25); return np.stack([c[..., 0] + q + .004 * np.sin(v * 7 + ph), c[..., 1] + tilt * q, c[..., 2] + z], -1)
    f.core = lambda m: path[np.argmin(np.abs(m[:, 1:2] - path[None, :, 1]), axis=1)] * v3(0, 1, 1) + m * v3(1, 0, 0); return f


def hang(P):
    """Les pans se balancent sous le nœud, plus fort vers le bout."""
    y = to(np.linalg.inv(TORSO), P)[:, 1]; a, b = step(.575, .500, y), step(.450, .330, y); return {"buste": 1 - a, "echarpe_1": a * (1 - b), "echarpe_2": a * b}


def fringe(rng):
    """Franges nouées au bout des pans : (points, normales, largeur) dans le repère du pêcheur, pour poils.py."""
    out = []
    for k in (0, 1):
        f = end(k)
        for i in range(11):
            x = (i / 10 - .5) * 1.86; u = np.array([np.arccos(np.clip(np.sign(x) * abs(x) ** (1 / .75), -1, 1)) / TAU], F); p = (f(u, np.array([.992], F))[0] + f(1 - u, np.array([.992], F))[0]) / 2; s = np.linspace(0, 1, 5)[:, None]; long = rng.uniform(.030, .042); q = p + v3(rng.uniform(-.004, .004) + x * .002, -long, rng.uniform(-.003, .001)) * s + v3(rng.uniform(-.003, .003), 0, 0) * np.sin(s * 3)
            out.append((to(TORSO, q.astype(F)), np.tile(to(TORSO, v3(0, 0, -1)[None])[0] - TORSO[:3, 3].astype(F), (5, 1)), .0082))
    return out


def scarf_paint(cols, rows, bands):
    def col(c):
        a, b = c.u * cols, c.v * rows; h, who = knit(a, b, 6); stripe = np.sin(c.v * bands * TAU); base = np.where(stripe[:, None] > .30, SCARF * F([.52, .50, .56]), SCARF * F([1.08, .92, .92])); c.col = wool_col(F([1, 1, 1]), c.P, who, h, 9) * base; c.rough[:] = .95; c.cloth[:] = 1
        c.bump(lambda P, u, v: .0014 * knit(u * cols, v * rows, 6)[0] + .0002 * fuzz(P))
    return col


def scarf():
    out = []
    for k in (0, 1):
        out.append(Sheet(f"echarpe_{k}", "corps", lambda P: (lambda t: {"tete": .35 * t, "buste": 1 - .35 * t})(step(1.555, 1.62, P[:, 1])), scarf_paint(20, 118, 17), frame=TORSO, f=loop(k), us=RINGS(17), vs=RINGS(49), core=loop_core(k), density=1.05))
        f = end(k); out.append(Sheet(f"pan_echarpe_{k}", "corps", hang, scarf_paint(24, 52 - 10 * k, 7 - k), frame=TORSO, f=f, us=RINGS(17), vs=RINGS(23), core=f.core, density=1.05))
    knot = lambda p: smin(ell(p, (-.034, .583, -.130), (.030, .025, .021)), ell(p, (-.020, .570, -.137), (.021, .021, .016)), .010) - .0022 * np.sin(p[..., 0] * 240 + p[..., 1] * 130 + 2 * np.sin(p[..., 1] * 90))

    def paint(c):
        a, b = (c.P[:, 0] + c.P[:, 1] * .4) / .0068, (c.P[:, 1] - c.P[:, 0] * .4) / .0056; h, who = knit(a, b, 6); c.col = wool_col(SCARF * F([1.30, 1.0, .98]), c.P, who, h, 9); c.rough[:] = .95; c.cloth[:] = 1; c.bump(lambda P, u, v: .0012 * knit((P[..., 0] + P[..., 1] * .4) / .0068, (P[..., 1] - P[..., 0] * .4) / .0056, 6)[0])
    out.append(Solid("noeud", "corps", "buste", paint, frame=TORSO, sdf=knot, lo=(-.075, .535, -.165), hi=(.010, .620, -.095), cell=.0028, tris=420, density=1.05)); return out


def collar():
    """Capuche de toile cirée, roulée sur les épaules."""
    prof = np.array([(-.012, -.014), (-.014, .004), (-.008, .020), (.004, .027), (.018, .022), (.029, .006), (.036, -.014), (.038, -.026), (.034, -.029), (.028, -.020), (.016, -.004), (.004, .000), (-.004, -.010)], F); s = np.linspace(0, 1, 13)

    def f(u, v):
        t = (u - .5) * 4.75; side = np.abs(t) / 2.375; k = np.interp(v, np.concatenate([s * .96, [1]]), np.concatenate([prof[:, 0], prof[:1, 0]])), np.interp(v, np.concatenate([s * .96, [1]]), np.concatenate([prof[:, 1], prof[:1, 1]])); size = np.interp(side, [0, .5, .85, 1], [1.30, 1.1, .85, .45]); fold = .0045 * np.sin(t * 7 + v * 5) + .003 * np.sin(t * 13 + 1.5)
        r = np.interp(side, [0, .5, 1], [.098, .103, .106]) + k[0] * size + fold * np.maximum(k[0], 0) * 30; y = np.interp(side, [0, .45, .75, 1], [.572, .574, .553, .478]) + k[1] * size + fold; return np.stack([np.sin(t) * r, y, np.cos(t) * r * .95 + .004 - .034 * step(.62, 1, side)], -1)

    def paint(c):
        w = np.sin(c.u * 40 + c.v * 5) * .05; oilcloth(c, w, COAT * .98, 5); edge = np.abs(c.v - .52); c.col = c.col * (1 - .4 * bell(edge - .035, .012))[:, None]; sew(c, c.u * .5, (edge - .055) * .12); c.bump(lambda P, u, v: .0010 * noise(P, 34, 63, 3))
    v = np.concatenate([s * .96, [1]]); return Sheet("capuche", "corps", "buste", paint, frame=TORSO, f=f, us=RINGS(41), vs=v, core=lambda m: (lambda t: np.stack([np.sin(t) * .112, m[:, 1] * 0 + .568 - .07 * step(1.6, 2.3, np.abs(t)), np.cos(t) * .108 - .034 * step(1.5, 2.375, np.abs(t))], -1))(np.arctan2(m[:, 0], m[:, 2])), density=.95)


# --- Ceinture et ce qui y pend -----------------------------------------------------------------------------------

def strap(rx, front, back, y, high, thick, zc=0.0, n=2.3):
    """Courroie qui fait le tour d'un membre."""
    q = np.array([(-.002, 0), (thick, 0), (thick * 1.25, high * .06), (thick * 1.1, high * .5), (thick * 1.25, high * .94), (thick, high), (-.002, high)]); s = np.linspace(0, 1, 7)

    def f(u, v):
        a = u * TAU; c, k = np.sin(a), -np.cos(a); rz = np.where(k < 0, front, back); r = ((np.abs(c) / rx) ** n + (np.abs(k) / rz) ** n) ** (-1 / n) + np.interp(v, s, q[:, 0]); return np.stack([c * r, y + np.interp(v, s, q[:, 1]) + .0015 * np.sin(a * 3), k * r + zc], -1)
    return f


def strap_paint(high, col=LEATHER, seed=0, holes=None, perim=1.0):
    def paint(c):
        h = np.interp(c.v, np.linspace(0, 1, 7), np.array([0, 0, .06, .5, .94, 1, 1])) * high; leather(c, np.asarray(col) * 1.12, None, seed); c.col = c.col * (1 - .55 * np.maximum(bell(h, .0022), bell(h - high, .0022)))[:, None]; e = np.minimum(h, high - h); sew(c, c.u * perim, e - min(.0048, high * .2), ROPE * 1.2, .0062, .3)
        if holes is not None:
            for x in holes:
                rho = np.hypot(c.P[:, 0] - x, h - high / 2); c.col = c.col * (1 - .85 * step(.0030, .0020, rho) * (c.P[:, 2] < 0))[:, None]
        c.bump(lambda P, u, v: leather_h(P, seed) * 1.3)
    return paint


def buckle(name, frame, w, h, r, bone, group="corps"):
    """Boucle de laiton dans le plan XZ du repère, ardillon compris."""
    sdf = lambda p: np.minimum(np.hypot(box2(p[..., 0], p[..., 2], w, h, r * 1.8), p[..., 1] - r * .5) - r, chain(p, [(-w, r * .4, 0), (0, r * 1.7, 0), (w + r * .4, r * 1.2, 0)], [r * .55, r * .6, r * .5]))
    return Solid(name, group, bone, lambda c: brass(c, BRASS * 1.08, c.wear(.0015)), frame=frame, sdf=sdf, lo=(-w - .01, -.008, -h - .01), hi=(w + .01, .012, h + .01), cell=.0013, tris=340, density=1.2)


def belt():
    out = [Sheet("ceinture", "corps", "buste", strap_paint(.044, LEATHER, 21, (.052, .070, .088), 1.0), frame=TORSO, f=strap(.1745, .1425, .1420, -.006, .044, .0042, .004), us=RINGS(57), vs=RINGS(7), core=(0, .016, 0), density=.95)]
    q = TORSO @ at(0, .016, -.1468); out.append(buckle("boucle", q @ rot("x", -np.pi / 2), .029, .0255, .0036, "buste"))
    # Couteau : étui de cuir cousu, manche d'os.
    K = BELT @ at(.194, -.040, .045) @ rot("z", .15) @ rot("x", .06); sheath = lambda p: smax(chain(p * v3(1, 1, .46), [(0, .078, 0), (0, 0, 0), (.003, -.080, .003), (.004, -.108, .004)], [.0125, .0122, .0095, .0045]) - .0012 * step(.052, .056, p[..., 1]), p[..., 1] - .082, .003)

    def sheath_paint(c):
        leather(c, LEATHER * .92, c.wear(.002), 23); sew(c, c.P[:, 1], np.where(c.P[:, 0] > 0, c.P[:, 2] - .016, 9), ROPE * 1.2); c.col = c.col * (1 - .5 * bell(c.P[:, 1] - .053, .002))[:, None]; c.bump(lambda P, u, v: leather_h(P, 23) * 1.4 + .0010 * step(.055, .052, P[..., 1]))
    out.append(Solid("etui", "corps", "buste", sheath_paint, frame=K, sdf=sheath, lo=(-.03, -.13, -.045), hi=(.03, .09, .045), cell=.0026, tris=420, density=1.0))
    grip = lambda p: chain(p * v3(1, 1, .82), [(0, .090, 0), (.001, .120, -.001), (0, .150, -.001), (-.002, .180, .002)], [.0098, .0112, .0100, .0130], .006) - .0004 * np.sin(p[..., 1] * 700) * step(.155, .150, p[..., 1])

    def grip_paint(c):
        P = c.P; c.col = tone(BONE * F([.92, .84, .68]), 1 + .22 * noise(P * F([1, .16, 1]), 230, 3, 3)); c.col = mix(c.col, F([.20, .13, .08]), .7 * step(.35, .6, noise(P * F([1, .2, 1]), 120, 9, 3))); c.rough[:] = .42; r = np.hypot(P[:, 1] - .118, P[:, 2]) * (np.abs(P[:, 0]) > .006); r2 = np.hypot(P[:, 1] - .150, P[:, 2]); fill(c, step(.0034, .0028, np.minimum(np.where(r > 0, r, 9), r2)), BRASS, .35, 0, .85)
    out.append(Solid("manche_couteau", "corps", "buste", grip_paint, frame=K, sdf=grip, lo=(-.02, .078, -.022), hi=(.02, .200, .022), cell=.0020, tris=300, density=1.2)); out.append(turn("garde", K, [(.001, .083), (.0150, .083), (.0168, .086), (.0150, .0895), (.001, .0895)], lambda c: brass(c), "buste", 14, 1.2, 1.15))
    # Bourse à rabat.
    B = TORSO @ at(.088, .000, .152) @ rot("y", -.56 + np.pi)

    def pouch(p):
        d = box2(p[..., 0], p[..., 1] + .010, .047 - .006 * step(-.02, .03, p[..., 1]), .043, .018); d = smax(d, np.abs(p[..., 2]) - .021 - .004 * step(.02, -.03, p[..., 1]), .012); f = smax(box2(p[..., 0], p[..., 1] - .012, .049, .025, .016), np.abs(p[..., 2] + .003) - .0245, .012); return np.minimum(d, f) - .0008 * np.sin(p[..., 0] * 160 + p[..., 1] * 90)

    def pouch_paint(c):
        P = c.P; leather(c, LEATHER * 1.16, c.wear(.003), 27); f = box2(P[:, 0], P[:, 1] - .012, .049, .025, .016); face = P[:, 2] < -.012; c.col = c.col * (1 - .6 * face * bell(f, .0025))[:, None]; sew(c, P[:, 0] + P[:, 1], np.where(face, f + .0052, 9), ROPE * 1.2); c.bump(lambda P, u, v: leather_h(P, 27) * 1.4)
    out.append(Solid("bourse", "corps", "buste", pouch_paint, frame=B, sdf=pouch, lo=(-.058, -.064, -.034), hi=(.058, .046, .034), cell=.0028, tris=700, density=1.0)); out.append(button("bouton_bourse", B @ at(0, -.002, -.0275) @ rot("x", -np.pi / 2), .0080, "buste")); return out


def lantern():
    """Lanterne de laiton noirci, pendue dans le dos. Le verre est une pièce à part : le jeu l'allume."""
    L = BELT @ at(-.085, -.135, .205); old = BRASS * F([.60, .56, .52]); dull = lambda c: brass(c, old, 0.0)
    out = [turn("lanterne_base", L, [(.001, -.008), (.034, -.008), (.040, -.006), (.043, -.001), (.042, .005), (.036, .008), (.0375, .014), (.031, .019), (.001, .019)], dull, "lanterne", 20), turn("lanterne_toit", L, [(.001, .094), (.036, .093), (.044, .094), (.0465, .097), (.041, .103), (.030, .110), (.022, .114), (.019, .120), (.021, .1235), (.017, .127), (.0165, .134), (.010, .139), (.001, .140)], dull, "lanterne", 20)]
    out.append(turn("lanterne_verre", L, [(.001, .018), (.027, .019), (.0325, .030), (.0350, .050), (.0335, .070), (.028, .086), (.026, .094), (.001, .095)], lambda c: fill(c, 1, F([1, .8, .4]), .1), "lanterne", 18, .5, 1.0, "verre"))
    for k in range(4):
        a = TAU * k / 4 + .78; c, s = np.cos(a), np.sin(a); f = tube([(c * .0385, .006, s * .0385), (c * .0415, .050, s * .0415), (c * .0385, .098, s * .0385)], [.0021, .0021]); out.append(Sheet(f"lanterne_barre_{k}", "corps", "lanterne", dull, frame=L, f=f, us=RINGS(6), vs=RINGS(6), core=f.core, density=.8))
    for k, y in enumerate((.036, .068)):
        f = tube([(np.cos(a) * .0415, y, np.sin(a) * .0415) for a in np.linspace(0, TAU, 13)], [.0014, .0014], .02); out.append(Sheet(f"lanterne_cercle_{k}", "corps", "lanterne", dull, frame=L, f=f, us=RINGS(5), vs=RINGS(25), core=f.core, density=.8))
    t = np.linspace(.12, np.pi - .12, 9); f = tube(np.stack([.0400 * np.cos(t), .104 + .046 * np.sin(t), t * 0], -1), [.0019, .0019]); out.append(Sheet("lanterne_anse", "corps", "lanterne", dull, frame=L, f=f, us=RINGS(6), vs=RINGS(15), core=f.core, density=.8))
    h = to(np.linalg.inv(L), to(TORSO, v3(-.080, .030, .134)[None]))[0]; f = tube([h, h + v3(0, .012, .030), (0, .170, -.002), (.0, .149, .003), (0, .146, -.006)], [.0030, .0030, .0028, .0024, .0012]); out.append(Sheet("lanterne_crochet", "corps", "buste", dull, frame=L, f=f, us=RINGS(7), vs=RINGS(17), core=f.core, density=.8)); return out


# --- Sur le gilet et les bras ------------------------------------------------------------------------------------

def on_coat():
    out = []; rope = lambda c: (setattr(c, "col", tone(ROPE * 1.45, .72 + .42 * (.5 + .5 * np.sin(c.v * 90 + c.u * TAU)) + .10 * noise(c.P, 300, 2))), c.bump(lambda P, u, v: .0005 * np.sin(v * 90 + u * TAU)))
    for n, sx in SIDES:
        for k, (x, y) in enumerate(((.116, .131), (.106, .338))):
            p, m = on_vest(sx * x, y, .0002); out.append(button(f"bouton_{k}_{n}", TORSO @ turned(p, m), .0078, "pan_" + n))
        # Brandebourgs : olives de bois à gauche, ganses de corde à droite.
        for k, y in enumerate((.095, .205, .300)):
            x0 = float(HALF(np.array([y]))[0]); a, m = on_vest(sx * (x0 + .036), y, .0026); b, m2 = on_vest(sx * (x0 + .006), y, .0040); e = b + v3(-sx * .016, 0, -.003)
            for j, dy in enumerate((-.0055, .0055)):
                f = tube([a + v3(0, dy * .3, 0), (a + b) / 2 + v3(0, dy, -.002), b + v3(0, dy, -.001), e + v3(0, dy * (.9 if sx > 0 else .2), 0)], [.0022, .0022]); out.append(Sheet(f"ganse_{n}_{k}_{j}", "corps", "pan_" + n, rope, frame=TORSO, f=f, us=RINGS(6), vs=RINGS(9), core=f.core, density=.9))
            if sx < 0:
                f = tube([e + v3(-.012, .003, -.002), e + v3(.004, .001, -.004), e + v3(.022, -.002, -.003)], [.0040, .0068, .0042], .10)

                def wood(c):
                    c.col = tone(LEATHER * F([1.75, 1.65, 1.5]), 1 + .30 * noise(c.P * F([.2, 1, 1]), 330, 5, 3)); c.rough[:] = .48; c.col = c.col * (1 - .5 * bell(c.v - .5, .05))[:, None]
                out.append(Sheet(f"olive_{k}", "corps", "pan_g", wood, frame=TORSO, f=f, us=RINGS(9), vs=RINGS(10), core=f.core, density=1.2))
    # Mouche piquée sur la poche de poitrine.
    p, m = on_vest(-.112, .352, .003); f = tube([p + v3(0, -.012, 0), p + v3(0, 0, -.002), p + v3(0, .013, 0)], [.0026, .0058, .0034], .12)

    def fly(c):
        w = .5 + .5 * np.sin(c.v * 50); c.col = tone(SCARF * 1.2, .55 + .55 * w); c.cloth[:] = .5; fill(c, bell((c.v * 6) % 1 - .5, .10), BRASS * 1.3, .35, 0, .8)
    out.append(Sheet("mouche_poche", "corps", "pan_g", fly, frame=TORSO, f=f, us=RINGS(9), vs=RINGS(9), core=f.core, density=1.3))
    # Talisman : poisson d'os au bout d'une cordelette, au creux du pull.
    f = tube([(.054, .560, -.112), (.046, .500, -.140), (.036, .430, -.152), (.030, .385, -.155)], [.0014, .0014], .03); out.append(Sheet("cordelette", "corps", "buste", rope, frame=TORSO, f=f, us=RINGS(6), vs=RINGS(15), core=f.core, density=.8)); T = TORSO @ at(.030, .352, -.158) @ rot("x", -.06)
    fish = lambda p: smin(smax(ell(p, (0, .004, 0), (.0105, .0270, .0056)), .0024 - np.hypot(p[..., 0], p[..., 1] - .024), .0008), smax(ell(p, (0, -.030, 0), (.0135, .0115, .0034)), .0065 - np.hypot(p[..., 0], p[..., 1] + .0425), .001), .005)

    def fish_paint(c):
        P = c.P; c.col = tone(BONE * F([1.05, .98, .84]), 1 + .14 * noise(P, 240, 3, 3)); c.rough[:] = .4; ribs = bell(((P[:, 1] + np.abs(P[:, 0]) * .55) / .0056) % 1 - .5, .14) * step(-.018, -.014, P[:, 1]) * step(.012, .009, P[:, 1]); eye_ = step(.0024, .0018, np.hypot(np.abs(P[:, 0]) * 0 + P[:, 0] - .0025, P[:, 1] - .0165)); gill = bell(np.hypot(P[:, 0] * .8, P[:, 1] - .018) - .0068, .0008) * (P[:, 1] < .016); c.col = mix(c.col, F([.28, .18, .11]), .8 * np.maximum(np.maximum(ribs, eye_), gill))
    out.append(Solid("talisman", "corps", "buste", fish_paint, frame=T, sdf=fish, lo=(-.018, -.046, -.010), hi=(.018, .036, .010), cell=.0015, tris=420, density=2.2))
    # Montre au poignet gauche, par-dessus la manche.
    A = BIND["epaule_g"]; r = float(SX(np.array([.442]))[0]) + .0055; out.append(Sheet("bracelet", "corps", "coude_g", strap_paint(.021, LEATHER * .9, 33, None, .32), frame=A, f=strap(r, r, r, -.453, .021, .0030, 0, 2.0), us=RINGS(25), vs=RINGS(7), core=(0, -.4425, 0), density=1.0)); W = A @ at(-(r + .0022), -.4425, 0) @ rot("z", np.pi / 2)

    def dial(c):
        P = c.P; rho, a = np.hypot(P[:, 0], P[:, 2]), np.arctan2(P[:, 2], P[:, 0]); brass(c, BRASS * 1.12, .2); face = step(.0166, .0160, rho) * (P[:, 1] > .006); tick = step(.11, .06, np.abs((a / TAU * 12 + .5) % 1 - .5)) * step(.0112, .0118, rho) * step(.0150, .0144, rho); hand = np.maximum(step(.0010, .0006, np.abs(np.sin(a - .6)) * rho) * (np.cos(a - .6) > 0) * (rho < .0120), step(.0013, .0008, np.abs(np.sin(a - 2.6)) * rho) * (np.cos(a - 2.6) > 0) * (rho < .0080)); fill(c, face, tone(BONE * F([1.12, 1.04, .88]), 1 + .1 * noise(P, 180, 4, 3)), .18, 0, 0); fill(c, face * np.maximum(np.maximum(tick, hand), step(.0016, .0012, rho)), F([.07, .055, .05]))
    out.append(turn("montre", W, [(.012, -.002), (.0200, -.001), (.0212, .003), (.0205, .008), (.0182, .0100), (.0168, .0088), (.0100, .0092), (.0002, .0093)], dial, "coude_g", 24, 2.2))
    # Sangles des bottes.
    for n, sx in SIDES:
        s = np.array([.188]); out.append(Sheet("sangle_" + n, "corps", "tibia_" + n, strap_paint(.018, LEATHER, 35 + sx, None, .46), frame="tibia_" + n, f=strap(float(BX(s)[0]), float(BF(s)[0]), float(BB(s)[0]), -.197, .018, .0034, 0, 2.05), us=RINGS(25), vs=RINGS(7), core=(0, -.188, 0), density=.9)); out.append(buckle("boucle_botte_" + n, BIND["tibia_" + n] @ at(sx * (float(BX(s)[0]) + .0042), -.188, -.004) @ rot("z", -sx * np.pi / 2) @ rot("y", np.pi / 2), .0125, .0125, .0021, "tibia_" + n))
    return out


def pieces():
    return scarf() + [collar()] + belt() + lantern() + on_coat()
