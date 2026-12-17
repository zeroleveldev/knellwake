"""Parametric humanoid body: one welded mesh (torso, arms, hands, legs) plus shoes, analytic skin weights, head, hair."""
import numpy as np
from .mx import *
from .rig import *
from .mesh import *

HZ = [.80, .96, 1.06, 1.22, 1.435, 1.505, 1.58]     # human heights of the mapping anchors
TORSO = [  # z, half width, front, back, squareness
    (.875, .176, .092, .118, 2.3), (.935, .181, .103, .131, 2.4), (.99, .170, .104, .122, 2.4), (1.045, .150, .098, .100, 2.3),
    (1.105, .140, .094, .086, 2.2), (1.17, .150, .102, .088, 2.2), (1.245, .170, .118, .104, 2.35), (1.315, .184, .131, .120, 2.6),
    (1.375, .186, .130, .128, 2.7), (1.425, .176, .112, .126, 2.6), (1.472, .126, .078, .106, 2.2), (1.503, .076, .064, .080, 2.0), (1.54, .060, .058, .064, 2.0), (1.585, .054, .050, .058, 2.0)]
HOLE = (7, 8, 9, 10)  # torso rings bounding the arm hole
ARM = [(-.020, .060, .045, -.018), (.020, .069, .058, -.009), (.055, .071, .065, -.003), (.095, .064, .063), (.15, .056, .058), (.21, .049, .050), (.255, .044, .046), (.285, .043, .047),
       (.312, .047, .047), (.355, .052, .049), (.415, .047, .043), (.480, .037, .033), (.522, .033, .027)]
PALM = [(.545, .036, .024), (.580, .046, .023), (.612, .049, .021), (.634, .045, .017)]
LEG = [(.825, .089, .094, .104), (.735, .086, .092, .096), (.63, .075, .082, .080), (.545, .064, .072, .065), (.508, .060, .069, .059), (.480, .059, .070, .056),
       (.445, .057, .060, .060), (.365, .062, .054, .076), (.28, .056, .049, .067), (.19, .045, .043, .051), (.115, .041, .045, .047), (.07, .039, .042, .044)]
LANG = [-112, -84, -56, -28, 0, 28, 56, 84, 112, 146, 180, 214]
AANG = [90 + 36 * (k - 3) for k in range(10)]

class Shape:
    def __init__(s, rig=HUMAN, tw=1., td=1., armt=1., legt=1., hips=1., belly=0., chest=0., hand=1., foot=1., neck=1., shoulder=1., bulge=None, jit=0.):
        s.jit = jit
        s.rig, s.tw, s.td, s.armt, s.legt, s.hips, s.belly, s.chest, s.hand, s.foot, s.neck, s.shoulder, s.bulge = rig, tw, td, armt, legt, hips, belly, chest, hand, foot, neck, shoulder, bulge
        P = rig.P; sh = P["Chest"] + ((P["UpperArm.L"] + P["UpperArm.R"]) / 2 - P["Chest"]) * [0, .6, 1]
        s.A = np.array([P["Hips"] + v(0, 0, -.16 * rig.leg), P["Hips"], P["Spine"], P["Chest"], sh, P["Neck"], P["Head"]])
    def at(s, z):
        """human torso height -> (centre, tangent) on this race"""
        f = lambda q: np.array([np.interp(q, HZ, s.A[:, k]) if q <= HZ[-1] else s.A[-1, k] + (q - HZ[-1]) * (s.A[-1, k] - s.A[-2, k]) / (HZ[-1] - HZ[-2]) for k in range(3)])
        return (f(z - .02) + f(z) + f(z + .02)) / 3, norm(f(z + .03) - f(z - .03))
    def inv(s, p):
        """approximate human height of a point (for region tests)"""
        return float(np.interp(p[2], s.A[:, 2], HZ)) if p[2] <= s.A[-1, 2] else HZ[-1] + p[2] - s.A[-1, 2]
    def torso_ring(s, z, grow=0., row=None, seg=16, angles=None):
        c, t = s.at(z); z0, hw, f, b, n = row or tuple(np.array([np.interp(z, [r[0] for r in TORSO], [r[k] for r in TORSO]) for k in range(5)]))
        k = float(np.interp(z, [.9, 1.0, 1.1, 1.3, 1.45, 1.5], [s.hips, s.hips, (s.tw + s.hips) / 2, s.tw, s.tw * .6 + s.shoulder * .4, s.neck])); bel = s.belly * np.exp(-((z - 1.08) / .1) ** 2); ch = s.chest * np.exp(-((z - 1.34) / .08) ** 2)
        kd = s.td if z < 1.47 else s.neck; Y = v(0, t[2], -t[1])
        a = np.arange(seg) * 360. / seg if angles is None else np.asarray(angles, float)
        r = superring(c, v(1, 0, 0), Y, hw * k * (1 + bel * .5) + grow, f * kd * (1 + bel) + ch + grow, b * kd + grow, n, a)
        if s.jit and z < 1.45: r = s.rough(r, c, z)
        if s.bulge: r = np.array([s.bulge(p, z, np.radians(x)) for p, x in zip(r, a)])
        return r
    def sh(s, sd): return s.rig.P[f"UpperArm.{sd}"]
    def arm_axes(s, sd):
        k = 1 if sd == "R" else -1; a = np.radians(ARM_DOWN); return v(k*np.cos(a), 0, -np.sin(a)), v(0, 1, 0), v(k*np.sin(a), 0, np.cos(a)), k
    def arm_ring(s, sd, d, rf, ru, grow=0., angles=AANG, shift=0., n=2.2):
        """ring around the arm at chain distance d (human metres); front radius rf, up/back-of-hand radius ru"""
        D, Fw, U, k = s.arm_axes(sd); A = s.rig.arm; q = s.armt if d < .53 else s.hand
        c = s.sh(sd) + D * d * A + U * shift * A
        return s.rough(superring(c, Fw, U, rf * A * q + grow, ru * A * q + grow, None, n, angles), c, d)
    def rough(s, P, c, seed):
        if not s.jit: return P
        g = np.random.default_rng(int(seed * 1000) % 9973); return c + (P - c) * (1 + g.uniform(-s.jit, s.jit * .6, (len(P), 1)))
    def arm_r(s, d): return np.interp(d, [r[0] for r in ARM], [r[1] for r in ARM]), np.interp(d, [r[0] for r in ARM], [r[2] for r in ARM])
    def leg_ring(s, sd, z, grow=0., row=None, angles=LANG, n=2.2):
        k = 1 if sd == "R" else -1; L = s.rig.leg; r = row or (z, *[np.interp(-z, [-q[0] for q in LEG], [q[i] for q in LEG]) for i in (1, 2, 3)])
        c = s.rig.P[f"UpperLeg.{sd}"] * v(1, 1, 0) + v(-k * .004, np.interp(z, [.1, .3, .5, .8], [-.008, -.006, .004, 0]), z * L)
        g = s.legt * L ** .5; return s.rough(superring(c, v(k, 0, 0), v(0, 1, 0), r[1] * g + grow, r[2] * g + grow, r[3] * g + grow, n, angles), c, z)
    # -- weights
    def w_torso(s, p):
        P = s.rig.P; z = p[2]; L = s.rig.leg
        a = smooth(P["Spine"][2] - .07, P["Spine"][2] + .06, z); b = smooth(P["Chest"][2] - .08, P["Chest"][2] + .07, z); c = smooth(P["Neck"][2] - .03, P["Neck"][2] + .03, z); d = smooth(P["Head"][2] - .01, P["Head"][2] + .04, z)
        w = {"Hips": 1 - a, "Spine": a * (1 - b), "Chest": a * b * (1 - c), "Neck": c * (1 - d), "Head": c * d}
        sd = "R" if p[0] > 0 else "L"; S = s.sh(sd); x = abs(p[0]); X = abs(S[0])
        q = smooth(X * .35, X * .95, x) * smooth(S[2] - .20 * s.rig.arm, S[2] - .03, z) * .7
        if q > 0:
            for k in w: w[k] *= 1 - q
            w[f"Shoulder.{sd}"] = q; u = smooth(X * .8, X * 1.15, x) * .35
            w[f"UpperArm.{sd}"] = q * u; w[f"Shoulder.{sd}"] *= 1 - u
        h = P[f"UpperLeg.{sd}"]; q = smooth(h[2] + .07 * L, h[2] - .10 * L, z) * (.25 + .75 * smooth(0, .07 * L, x)) * .85
        if q > 0:
            for k in list(w): w[k] *= 1 - q
            w[f"UpperLeg.{sd}"] = q
        return {k: a for k, a in w.items() if a > .004}
    def w_arm(s, sd):
        D, *_ = s.arm_axes(sd); S = s.sh(sd); A = s.rig.arm
        def f(p):
            d = (p - S) @ D / A; a = smooth(-.05, .10, d); b = smooth(UPPER - .042, UPPER + .042, d); c = smooth(UPPER + FORE - .022, UPPER + FORE + .02, d)
            w = {f"UpperArm.{sd}": a * (1 - b), f"LowerArm.{sd}": a * b * (1 - c), f"Hand.{sd}": c}
            if a < 1: w[f"Shoulder.{sd}"] = (1 - a) * .75; w["Chest"] = (1 - a) * .25
            return {k: x for k, x in w.items() if x > .004}
        return f
    def w_leg(s, sd):
        P = s.rig.P; L = s.rig.leg
        def f(p):
            z = p[2]; h = P[f"UpperLeg.{sd}"][2]; a = smooth(h + .07 * L, h - .10 * L, z); kn = P[f"LowerLeg.{sd}"][2]; b = smooth(kn + .05 * L, kn - .05 * L, z); an = P[f"Foot.{sd}"][2]; c = smooth(an + .035 * L, an - .03 * L, z)
            return {k: x for k, x in {"Hips": 1 - a, f"UpperLeg.{sd}": a * (1 - b), f"LowerLeg.{sd}": b * (1 - c), f"Foot.{sd}": b * c}.items() if x > .004}
        return f
    def w_skirt(s, drop=.45):
        """hanging cloth: hips at the belt, following the thighs (blended across the middle) and a little shin lower down"""
        P = s.rig.P; L = s.rig.leg
        def f(p):
            h = P["UpperLeg.R"]; a = smooth(h[2] + .10 * L, h[2] - .16 * L, p[2]) * .96; m = smooth(-.10 * L, .10 * L, p[0]); kn = P["LowerLeg.R"][2]; b = smooth(kn + .06, kn - .2 * L, p[2]) * drop
            return {k: x for k, x in {"Hips": 1 - a, "UpperLeg.R": a * m * (1 - b), "UpperLeg.L": a * (1 - m) * (1 - b), "LowerLeg.R": a * m * b, "LowerLeg.L": a * (1 - m) * b}.items() if x > .004}
        return f

def hand(b, S, sd, w=None, fist=1., claws=None, web=False):
    """Fingers curled around the grip axis, in hand space."""
    R, P = S.rig.R[f"Hand.{sd}"], S.rig.P[f"Hand.{sd}"]; A = S.rig.arm; k = 1 if sd == "R" else -1; H = S.hand; w = w or f"Hand.{sd}"
    q = lambda x, y, z: P + R @ (v(k * x * H, y * (H * .5 + .5), z * H) * A)
    for i, (z, l) in enumerate(((.031, .95), (.0105, 1.03), (-.010, 1.), (-.029, .88))):
        pth = [q(.001, .080, z), q(-.002, .080 + .036 * l, z), q(-.030 * fist, .087 + .044 * l, z * .98), q(-.053 * fist, .090 + .020 * l, z * .95), q(-.053 * fist, .078, z * .93)]
        b.tube(pth, [.0115 * A * H, .0115 * A * H, .0105 * A * H, .0095 * A * H, .007 * A * H], 4, w, up=R[:, 2], off=45, n=2.6)
        if claws: b.tube([pth[3], pth[4], q(-.030, .058, z)], [.007*A*H, .006*A*H, .001], 4, w, tip=True)
    b.tube([q(-.004, .012, .030), q(-.018, .040, .047), q(-.038, .070, .047), q(-.056, .088, .034), q(-.058, .100, .018)], [.013*A*H, .0145*A*H, .012*A*H, .010*A*H, .007*A*H], 5, w, up=R[:, 2], n=2.4)

def shoe(b, S, sd, grow=0., w=None, toe=0., sole=True):
    k = 1 if sd == "R" else -1; L = S.rig.leg * S.foot; c = S.rig.P[f"Foot.{sd}"] * v(1, 1, 0); rs = []
    for y, hw, h in ((-.072, .022, .055), (-.058, .034, .088), (-.010, .040, .118), (.045, .043, .096), (.095, .049, .066), (.14, .047, .050), (.172, .030, .036)):
        hw, h, yy = hw * S.legt * L + grow, h * L + grow * .8, y * L + (grow if y > 0 else -grow) + (toe if y > .16 else 0); up = toe * .5 if y > .16 else 0
        rs.append(np.array([(hw * a + k * .006 * L * (y > .05), yy, z * h + up) for a, z in ((.80, .0), (1., .22), (.92, .62), (.45, 1.), (-.45, 1.), (-.90, .62), (-.98, .22), (-.80, .0))]) + c)
    an = S.rig.P[f"Foot.{sd}"][2]
    b.loft(rs, w or (lambda p: {f"Foot.{sd}": 1 - .5 * smooth(an, an + .04, p[2]), f"LowerLeg.{sd}": .5 * smooth(an, an + .04, p[2])}), flip=True)

def body(S, style):
    """style(region, zh) -> (material, colour) for regions torso, arm, hand, leg, foot"""
    b = MB(); rows = [r for r in TORSO]; N = 16; R = []
    for i, r in enumerate(rows):
        p = S.torso_ring(r[0], row=r)
        if i == 0: p[:, 2] += np.abs(np.cos(np.arange(N) * 2 * np.pi / N)) * .028 * S.rig.leg - .012
        R.append(b.ring(p, S.w_torso))
    for i in range(len(R) - 1):
        b.use(*style("torso", (rows[i][0] + rows[i+1][0]) / 2))
        for j in range(N):
            if HOLE[0] <= i < HOLE[-1] and j in (15, 0, 7, 8): continue
            k = (j + 1) % N; b.face((R[i][j], R[i][k], R[i+1][k], R[i+1][j]))
    b.cap(R[-1]); r0, r1, r2, r3 = HOLE; L = S.rig.leg
    cz = min(b.V[i][2] for i in R[0]) - .012 * L; cy = [b.V[R[0][4]][1], b.V[R[0][12]][1]]
    C = [b.vert(v(0, lerp(cy[0], cy[1], t), cz - dz), {"Hips": .5, "UpperLeg.L": .25, "UpperLeg.R": .25}, .8) for t, dz in ((.25, 0), (.5, .012), (.75, .004))]
    for sd, k, m in (("R", 1, lambda j: j % 16), ("L", -1, lambda j: (8 - j) % 16)):
        fl = k < 0
        hole = [R[r1][m(1)], R[r2][m(1)], R[r3][m(1)], R[r3][m(0)], R[r3][m(-1)], R[r2][m(-1)], R[r1][m(-1)], R[r0][m(-1)], R[r0][m(0)], R[r0][m(1)]]; prev = hole; wa = S.w_arm(sd); pd = 0
        for d, rf, ru, *sh in ARM + PALM:
            b.use(*style("arm" if d < .55 else "hand", (pd + d) / 2)); pd = d
            q = b.ring(S.arm_ring(sd, d, rf, ru, n=2.1 if d < .5 else 2.8, shift=sh[0] if sh else 0.), wa); b.bridge(prev, q, flip=fl); prev = q
        b.cap(prev, flip=fl); b.use(*style("hand", .6)); hand(b, S, sd, fist=getattr(S, 'fist', 1.), claws=getattr(S, 'claws', None))
        prev = [R[0][m(j)] for j in (12, 13, 14, 15, 0, 1, 2, 3, 4)] + C; wl = S.w_leg(sd); pz = .86
        for row in LEG:
            b.use(*style("leg", (pz + row[0]) / 2)); pz = row[0]; q = b.ring(S.leg_ring(sd, row[0], row=row), wl); b.bridge(prev, q, flip=not fl); prev = q
        b.cap(prev, flip=not fl); b.use(*style("foot", 0))
        if getattr(S, "shoes", True): shoe(b, S, sd)
    return b

# ---- head --------------------------------------------------------------------------------------------------------
HANG = [0, 9, 21, 36, 54, 78, 105, 130, 155, 180]
HEADR = [  # z above chin, half width, front, back, squareness
    (.010, .036, .060, -.030, 2.0), (-.002, .036, .086, -.040, 2.2), (.018, .051, .094, -.062, 2.3), (.036, .058, .0955, -.072, 2.3), (.050, .062, .095, -.080, 2.3), (.066, .065, .096, -.086, 2.3),
    (.084, .068, .095, -.091, 2.3), (.104, .0725, .092, -.096, 2.3), (.124, .074, .087, -.100, 2.3), (.140, .0745, .087, -.102, 2.3), (.156, .076, .097, -.103, 2.4), (.182, .0755, .093, -.101, 2.3), (.208, .065, .075, -.087, 2.1), (.227, .040, .044, -.054, 2.)]
class HeadShape:
    def __init__(s, S, k=1., jaw=1., wide=1., tall=1., nose=1., nosew=1., brow=1., cheek=0., chin=0., snout=0., back=1., crown=0., eye=1., eyex=.031, browdrop=0., mouth=1., off=(0, 0, 0)):
        s.S = S; s.__dict__.update(k=k, jaw=jaw, wide=wide, tall=tall, nose=nose, nosew=nosew, brow=brow, cheek=cheek, chin=chin, snout=snout, back=back, crown=crown, eye=eye, eyex=eyex, browdrop=browdrop, mouth=mouth)
        s.o = S.rig.P["Head"] + v(0, .012, .005) + np.asarray(off)      # chin height on the neck axis
    def p(s, x, y, z): return s.o + v(x, y, z * s.tall) * s.k
    def ring(s, i, grow=0., bumps=True, angles=None):
        z, hw, f, bk, n = HEADR[i]; jw = lerp(s.jaw, 1, smooth(.03, .10, z)) * s.wide; f = f + s.chin * np.exp(-((z - .0) / .02) ** 2)
        out = []
        A = ([a for a in HANG] + [-a for a in HANG[-2:0:-1]]) if angles is None else angles
        cy = (f + bk * s.back) / 2 * .25; crown = s.crown * smooth(.17, .23, z)
        for a in A:
            t = np.radians(a); sx, cx = np.sin(t), np.cos(t); e = 2 / n; x = np.sign(sx) * abs(sx) ** e * hw * jw
            y = cy + (np.sign(cx) * abs(cx) ** e * ((f - cy) if cx > 0 else (cy - bk * s.back)))
            if bumps:
                fr = max(0, cx); sn = s.snout * np.exp(-((z - .055) / .045) ** 2) * fr ** 3; y += sn
                aa = abs(a)
                if aa < 1: y += {5: .010, 6: .028 * s.nose, 7: .023 * s.nose, 8: .014 * s.nose, 9: .007 * s.nose, 10: .002}.get(i, 0)
                elif aa < 10:
                    y += {5: .003, 6: .010 * s.nose, 7: .008 * s.nose, 8: .003, 9: .002}.get(i, 0)
                    if i in (6, 7): x *= 1.05 * s.nosew
                elif aa < 37: y += {8: -.009, 9: -.011, 10: .004 * s.brow, 7: -.001}.get(i, 0) * (1 if aa < 22 else .75)
                elif aa < 60: x *= 1 + {7: .03 + s.cheek, 8: .01 + s.cheek * .5, 10: .02 * s.brow}.get(i, 0)
                if i in (3,) and aa < 25: y -= .004 * s.mouth
                if i in (2, 4) and aa < 25: y += .002 * s.mouth
            out.append(s.p(x * (1 + grow / .075), y + grow * np.cos(t), z + crown + grow * smooth(.15, .23, z) * .8))
        return np.array(out)

def head(H, skin=1., eye_glow=False, iris=(.30, .42, .50), brows=True, lids=True, facets=None):
    """skin slot head with painted lips and sockets, glow-slot irises, hair-slot eyebrows"""
    b = MB(); b.use("skin", 1., "Head"); w = lambda p: {"Head": .55, "Neck": .45} if p[2] < H.o[2] + .004 and p[1] < H.o[1] + .03 else {"Head": 1.}
    R = [b.ring(H.ring(i) if facets is None else facets(H.ring(i), i), w) for i in range(len(HEADR))]; n = len(R[0])
    for i in range(len(R) - 1): b.bridge(R[i], R[i+1], flip=True)
    b.cap(R[0], peak=H.p(0, .01, .03)); b.cap(R[-1], flip=True, peak=H.p(0, -.006, .236 + H.crown))
    fr = [0, 1, n-1]; fr2 = [0, 1, 2, n-1, n-2]
    for i in fr2: b.S[R[3][i]] = b.S[R[3][i]] * ([.62, .46, .44] if i in fr else [.88, .78, .76])
    for i in fr: b.S[R[4][i]] = b.S[R[4][i]] * [1., .94, .92]; b.S[R[2][i]] = b.S[R[2][i]] * [1., .95, .93]
    for i in (2, 3, n-2, n-3): b.S[R[8][i]] = b.S[R[8][i]] * [.90, .84, .84]; b.S[R[9][i]] = b.S[R[9][i]] * [.80, .73, .74]
    for i in (3, 4, n-3, n-4): b.S[R[6][i]] = b.S[R[6][i]] * [1.02, .95, .93]
    for i in (0,): b.S[R[6][i]] = b.S[R[6][i]] * [1.02, .92, .90]
    for k in (-1, 1):
        ex = H.eyex * H.wide; ey = .0865 + H.snout * .12; ez = .131; E = H.eye
        def q(x, z, d=0.): return H.p(k * (ex + x * E), ey + d - abs(x * E) ** 1.5 * .9 - (x > 0) * x * .25, ez + z * E)
        pts = [q(-.0135, -.001), q(-.005, .0062), q(.006, .0070), q(.0145, .002), q(.007, -.0055), q(-.005, -.0060)]
        b.use("skin", (1., 1., 1.)); ids = [b.vert(p, "Head", 1.35) for p in pts]; b.face(ids if k > 0 else ids[::-1])
        b.use("glow", iris); r = .0056; ir = [b.vert(q(.0005 + r * np.cos(a), .0004 + r * np.sin(a) * 1.1, .0022), "Head") for a in ang(6, 0)]; b.face(ir if k < 0 else ir[::-1])
        if lids:
            b.use("skin", .42); u = [b.vert(q(x, z, .0035), "Head") for x, z in ((-.015, .000), (-.005, .0078), (.006, .0088), (.017, .003))]; l = [b.vert(q(x, z, .0045), "Head") for x, z in ((-.016, .004), (-.005, .0115), (.007, .0125), (.019, .0055))]
            b.bridge(u, l, closed=False, flip=k < 0)
        if brows:
            b.use("hair", .8); d = H.browdrop; pth = [H.p(k * x, y + H.brow * .002 + H.snout * .1, z - d) for x, y, z in ((.012, .0985, .149), (.028, .0965, .1555), (.044, .084, .1555), (.054, .070, .149))]
            b.tube(pth, [(.004, .0035), (.005, .004), (.0045, .0035), (.002, .0015)], 4, "Head", up=(0, 0, 1))
    return b, R

def ear(b, H, sd, length=.035, up=.4, back=.6, w=1., droop=0.):
    """ear blade: base at the side of the head, pointing out/back/up"""
    k = 1 if sd == "R" else -1; B = H.p(k * .072 * H.wide, -.012, .112); d = norm(v(k * .75, -back, up)); n = norm(v(k * .6, .9, 0)); s_ = norm(np.cross(n, d)); s_ = s_ * np.sign(s_[2] + 1e-6)
    b.use("skin", 1.); rs = []; m = 5
    for i in range(m):
        t = i / (m - 1); c = B + d * length * t * H.k + v(0, 0, -droop * t * t); hh = (.026 * (1 - t) ** .75 * (1 + .55 * np.sin(np.pi * min(t * 1.6, 1))) + .0015) * w * H.k; th = .008 * (1 - t * .75) * H.k
        rs.append(np.array([c + s_ * hh, c + n * th * .2 + s_ * hh * .35, c - n * th * .7, c + n * th * .2 - s_ * hh * .5, c - s_ * hh, c - n * th * 1.8]))
    ids = b.loft(rs, "Head", flip=(k > 0))
    for r in ids[:-1]:
        b.S[r[2]] = b.S[r[2]] * [.75, .55, .52]
