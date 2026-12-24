"""Mains du pêcheur : vieilles mains noueuses, mitaines de cuir coupées au milieu de la première phalange."""
from atelier import BIND, F, FINGERS, INV, PHALANX, SIDES, Solid, TAU, bell, capsule, chain, ell, mix, noise, np, smax, smin, step, to, v3
from matieres import LEATHER, SKIN, THREAD, fill, leather, leather_h, stitches, tone


def joints(n):
    """Axes des doigts dans le repère du poignet : [(points, rayons)], du plus proche du pouce au plus loin, puis le pouce."""
    M = INV["main_" + n]; out = []
    for k in range(4):
        pts = [to(M @ BIND[f"doigt_{n}_{k}_{j}"], np.zeros((1, 3), F))[0] for j in range(3)]; d = pts[2] - pts[1]; pts.append(pts[2] + d / np.linalg.norm(d) * PHALANX[2] * FINGERS[k]); r = (1.0, 1.05, 1.0, .88)[k]
        out.append((pts, [.0108 * r, .0099 * r, .0090 * r, .0078 * r]))
    a, b = (to(M @ BIND[f"pouce_{n}_{j}"], np.zeros((1, 3), F))[0] for j in (0, 1)); out.append(([a, b, b + (b - a) / np.linalg.norm(b - a) * .029], [.0150, .0122, .0098])); return out


def along(p, pts):
    """Avancée le long d'un doigt (en mètres depuis sa base), et point le plus proche."""
    best = np.full(p.shape[:-1], 9.0, F); s = np.zeros(p.shape[:-1], F); q0 = 0.0
    for i, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
        ab = b - a; l = float(np.linalg.norm(ab)); h = ((p - a) @ ab) / (l * l); h = np.clip(h, -9 if i == 0 else 0, 9 if i == len(pts) - 2 else 1); d = np.linalg.norm(p - a - h[..., None] * ab, axis=-1); near = d < best; s = np.where(near, q0 + h * l, s); best = np.where(near, d, best); q0 += l
    return s, best


def hand(n, sx):
    J = joints(n); LEN = [np.cumsum([0] + [float(np.linalg.norm(b - a)) for a, b in zip(p[:-1], p[1:])]) for p, _ in J]
    CUT = [LEN[k][1] * .80 for k in range(4)] + [LEN[4][1] * .92]

    def fingers(p):
        out = []
        for k, (pts, r) in enumerate(J):
            q = p; d = chain(q, pts, r, .004); s, _ = along(p, pts); L = LEN[k]
            for j in range(1, len(L) - 1):                    # articulations noueuses, plis en dessous
                back = p[..., 0] * sx - (pts[j][0] * sx); d = d - .0011 * bell(s - L[j], .0050) * step(-.004, .006, back) + .0009 * bell(s - L[j], .0014) * step(.003, -.006, back)
            # Ongle : plaque enfoncée au bout du dos du doigt.
            tip = L[-1]; e = pts[-1]; dirv = (pts[-1] - pts[-2]) / np.linalg.norm(pts[-1] - pts[-2]); up = v3(sx, 0, 0) if k < 4 else np.asarray(v3(sx * .55, 0, -.83)); up = up - dirv * (up @ dirv); up = up / np.linalg.norm(up); rel = p - e; h = rel @ up; a = rel @ dirv; w = np.linalg.norm(rel - h[..., None] * up - a[..., None] * dirv, axis=-1)
            nail = np.maximum(np.maximum(w - r[-1] * .74, np.abs(a - .0005) - .0062), .0035 - h); d = d + .0007 * step(.0008, -.0002, nail) * (1 - 1.6 * step(-.0006, -.0016, nail)); out.append((d, s, nail, h))
        return out

    def palm(p):
        q = p * v3(sx, 1, 1); d = capsule(q, (0, .030, 0), (0, -.010, 0), .0275, .0265) ; e = ell(q, (0, .012, 0), (.0245, .040, .0315)); d = smin(d + .004, e, .010)
        d = smin(d, ell(q, (.0015, -.052, .001), (.0170, .050, .0425)), .014)
        for k in range(4):
            a = J[k][0][0] * v3(sx, 1, 1); d = smin(d, capsule(q, (.004, -.030, a[2] * .62), a + v3(.0012, .002, 0), .0098, .0112), .009)
        d = smin(d, ell(q, (-.0105, -.050, .026), (.0115, .032, .0155)), .011); d = smin(d, capsule(q, (-.004, -.010, -.020), J[4][0][0] * v3(sx, 1, 1) * v3(1, 1, 1) + v3(-.004, -.004, .004), .0180, .0165), .013)     # talon et base du pouce
        return smax(d, -ell(q, (-.0245, -.058, .002), (.0115, .024, .017)), .008)

    def parts(p):
        fs = fingers(p); d = palm(p); best = np.full(p.shape[:-1], 9.0, F); who = np.zeros(p.shape[:-1], int); s = np.zeros(p.shape[:-1], F); nail = best.copy()
        fd = best.copy()
        for k, (f, t, nl, h) in enumerate(fs):
            near = f < fd; fd = np.where(near, f, fd); who = np.where(near, k, who); s = np.where(near, t - CUT[k], s); nail = np.where(near, nl, nail)
        web = min(.0, 0); d0 = d
        for k, (f, t, nl, h) in enumerate(fs):
            d = smin(d, f, .0075 if k == 4 else .0050)
        on = np.where(d0 < fd - .001, -.02, s)                 # < 0 : sous la mitaine
        return d, on, nail, who, web

    def sdf(p):
        d, on, nail, who, _ = parts(p); y = p[..., 1]; g = step(.0008, -.0008, on); fold = .0010 * np.cos((y + .03 * np.abs(p[..., 2])) * 420) * bell(y + .004, .012) + .0008 * noise(p, 60, 31 + sx, 2); d = d - g * (.0021 + fold + .0008 * step(-.0040, -.0030, on))
        cuff = step(.010, .014, y); q = p * v3(1, 0, 1); rho = np.hypot(q[..., 0] / .0335, q[..., 2] / .0355); band = smax(np.abs(rho - 1) * .034 - .0028, np.abs(y - .000) - .0085, .003); d = smin(d, band, .003)
        return smax(d, y - .022, .006)

    def weights(P):
        p = to(INV["main_" + n], P); fs = [along(p, pts) for pts, _ in J]; dist = np.stack([d - .010 for _, d in fs], -1); w = {}; tot = 0
        near = np.exp(-(np.maximum(dist, 0) / .0055) ** 2) + 1e-9; near = near / np.maximum(near.sum(-1, keepdims=True), 1e-6)
        for k in range(5):
            s = fs[k][0]; L = LEN[k]; soft = .0058 if k < 4 else .009; root = step(-soft * 1.3, soft, s) * near[:, k]; cuts = [step(L[j] - soft, L[j] + soft, s) for j in range(1, len(L) - 1)]
            names = [f"doigt_{n}_{k}_{j}" for j in range(3)] if k < 4 else [f"pouce_{n}_{j}" for j in range(2)]; left = root
            for j, b in enumerate(names):
                go = left * cuts[j] if j < len(cuts) else 0; w[b] = left - go; left = go
            tot = tot + root
        w["main_" + n] = np.clip(1 - tot, 0, 1) * step(.050, .010, p[:, 1]); w["coude_" + n] = np.clip(1 - tot, 0, 1) * (1 - step(.050, .010, p[:, 1])); return w

    def paint(c):
        P = c.P; d, on, nail, who, _ = parts(P); w = c.wear(.0025); glove = np.maximum(step(.0006, -.0006, on), step(.006, .009, P[:, 1])); leather(c, LEATHER * F([1.18, 1.12, 1.0]), w * 1.4, 40 + sx); keep = c.col, c.rough
        back = step(-.004, .006, P[:, 0] * sx - .004); col = tone(SKIN * F([.98, .90, .84]), 1 + .10 * noise(P, 60, 3, 3)); red = SKIN * F([1.02, .66, .56]); fs = fingers(P); s = np.choose(who, [f[1] for f in fs]); kn = np.zeros(len(P), F)
        for k in range(5):
            for j in range(1, len(LEN[k]) - 1):
                kn = np.maximum(kn, (who == k) * bell(s - LEN[k][j], .0055))
        tip = np.choose(who, [L[-1] for L in LEN]); col = mix(col, red, .55 * kn * back + .45 * step(-.018, .004, s - tip) + .22 * (1 - back)); fold = (kn > .3) * step(.55, .8, .5 + .5 * np.cos(s * 3600 + noise(P, 300, 2) * 1.5)); col = col * (1 - .20 * fold * back - .45 * step(.05, .3, -w))[:, None]; col = mix(col, SKIN * F([.62, .50, .42]), .35 * step(.35, .6, noise(P, 130, 8)) * back)
        nl = step(.0004, -.0006, nail); col = mix(col, SKIN * F([1.06, .90, .80]) + .03, .85 * nl); col = mix(col, SKIN * F([.42, .33, .28]), .75 * bell(nail, .0008))
        c.col = mix(col, keep[0], glove); c.rough = (.58 - .18 * nl) * (1 - glove) + keep[1] * glove; c.skin = 1 - glove; c.col = c.col * (1 - .5 * bell(on - .0010, .0012) * (P[:, 1] < -.02))[:, None]
        fill(c, stitches(P[:, 2] + P[:, 0], np.where(glove > .5, on + .0050, 9), .0042, .0010) * (P[:, 1] < -.03), THREAD, .8); fill(c, stitches(np.arctan2(P[:, 0], P[:, 2]) * .037, P[:, 1] + .0035, .0058, .0011), THREAD, .8)
        for z in (-.020, 0., .021):                             # surpiqûres du dos du gant
            m = back * step(-.030, -.036, P[:, 1]) * step(-.080, -.072, P[:, 1]) * glove; c.col = c.col * (1 - .6 * m * bell(P[:, 2] - z, .0011))[:, None]

        def h(P, u, v):
            on = parts(P)[1]; g = step(.0006, -.0006, on); q = P * F([1, .5, 1]); return leather_h(P, 3) * g + (1 - g) * (.00022 * noise(q, 420, 5, 2) + .0005 * noise(P, 95, 6, 2))
        c.bump(h)
    return Solid("main_" + n, "corps", weights, paint, frame="main_" + n, sdf=sdf, lo=(-.055, -.185, -.085), hi=(.055, .045, .062), cell=.0016, tris=2800, density=1.7)


def pieces():
    return [hand(n, sx) for n, sx in SIDES]
