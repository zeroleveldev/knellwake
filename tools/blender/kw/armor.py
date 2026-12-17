"""Three armour sets generated over any Shape, so every race gets fitted plates rather than scaled human ones."""
from .body import *

def wrap(b, rows, ring, w, lip=.010, closed=True):
    """rows: (param, grow, material, colour) outer shell with turned-in lips at both ends; material/colour apply to the band below the row"""
    P = [ring(r[0], r[1] - lip) for r in rows[:1]] + [ring(r[0], r[1]) for r in rows] + [ring(r[0], r[1] - lip) for r in rows[-1:]]
    R = [b.ring(p, w, .7 if i in (0, len(P) - 1) else 1.) for i, p in enumerate(P)]; return R
def bands(b, R, rows, flip=False):
    f0 = len(b.F); C = np.array([np.mean([b.V[i] for i in q], 0) for q in R])
    for i in range(len(R) - 1):
        r = rows[min(max(i - 1, 0), len(rows) - 2)]; b.use(r[2], r[3]); b.bridge(R[i], R[i+1], flip=flip)
    b.orient(f0, lambda m: C[np.argmin(np.linalg.norm(C - m, axis=1))])
def torso(b, S, rows, seg=16, shape=None):
    f = lambda z, g: (S.torso_ring(z, g, seg=seg) if shape is None else shape(S.torso_ring(z, g, seg=seg), z)); R = wrap(b, rows, f, S.w_torso); bands(b, R, rows); return R
def sleeve(b, S, sd, rows, seg=10, cap_=None, flare=0.):
    k = sd == "L"; A = [90 + 360 / seg * (i - 3) for i in range(seg)]
    R = wrap(b, rows, lambda d, g: S.arm_ring(sd, d, *S.arm_r(d), grow=g * S.rig.arm, angles=A), S.w_arm(sd)); bands(b, R, rows, flip=k)
def legging(b, S, sd, rows, seg=10):
    A = np.arange(seg) * 360. / seg; R = wrap(b, rows, lambda z, g: S.leg_ring(sd, z, g * S.rig.leg, angles=A), S.w_leg(sd)); bands(b, R, rows, flip=sd == "R")
def skirt(b, S, z0, z1, a0, a1, grow0, grow1, nu=5, nv=4, w=None, hem=0., mat="cloth", col=1., rimcol=None, point=0., th=.007, notch=None):
    """hanging panel between ring angles a0..a1 (90 front, 270 back); splays from grow0 to grow1"""
    b.use(mat, col); zb = z0
    def fn(u, t):
        a = lerp(a0, a1, u); z = lerp(z0, z1, t) - point * t * (1 - abs(u * 2 - 1)); zc = max(z, .93); p = S.torso_ring(zc, lerp(grow0, grow1, t), angles=[a, a + 2])
        c, _ = S.at(zc); q = p[0] - v(0, 0, (zc - z) * S.rig.leg) + v(0, 0, hem * np.sin(u * 9) * t); n = np.cross(p[1] - p[0], v(0, 0, 1)); return q, n
    return b.sheet(fn, nu, nv, th, w or S.w_skirt(), rim=rimcol)
def pauldron(b, S, sd, d0, d1, g0, g1, span=105, nu=6, nv=3, mat="metal", col=1., rim=None, lift=.0, mixw=.5, flare=.012, th=.010, tilt=0.):
    D, F, U, k = S.arm_axes(sd); A = S.rig.arm; b.use(mat, col); c0 = S.sh(sd)
    def fn(u, t):
        a = np.radians(lerp(-span, span, u if k > 0 else 1 - u)) ; d = lerp(d0, d1, t); rf, ru = S.arm_r(max(d, .03)); dome = np.sin(np.pi * min(.5, .12 + t * .55)); g = lerp(g0, g1, t) * A; e = flare * t ** 3 * A
        r1, r2 = (rf * S.armt * A + g) * dome + e, (ru * S.armt * A + g) * dome + e + lift * A * (1 - t) * np.cos(a)
        o = F * np.sin(a) * r1 + U * np.cos(a) * r2; return c0 + D * d * A + o, o / np.linalg.norm(o) + D * (.5 * t - .2)
    return b.sheet(fn, nu, nv, th * A, {f"Shoulder.{sd}": 1 - mixw, f"UpperArm.{sd}": mixw}, rim=rim)
def knee(b, S, sd, size=.07, mat="metal", col=1., fan=False):
    L = S.rig.leg; p = S.rig.P[f"LowerLeg.{sd}"]; k = 1 if sd == "R" else -1; r = .070 * S.legt * L ** .5; b.use(mat, col); w = {f"UpperLeg.{sd}": .5, f"LowerLeg.{sd}": .5}; c = p + v(0, r * .80 + .004, .012 * L); s = size * L ** .5 * S.legt
    f0 = len(b.F); P = [(0, 1.15), (.8, .6), (.95, -.1), (.5, -.95), (-.5, -.95), (-.95, -.1), (-.8, .6)]
    o = b.ring([c + v(x * s, -.028 - abs(x) * .018, z * s) for x, z in P], w, .8); m = b.ring([c + v(x * s * .72, .006, z * s * .72) for x, z in P], w); pk = c + v(0, .030 * S.legt, .004); b.bridge(o, m, flip=False); b.cap(m, peak=pk, w=w); b.orient(f0, normal=v(0, 1, 0))
    if fan: b.sheet(lambda u, t: (c + v(k * (s * .6 + t * .045), -.03 - .03 * t + .01 * np.sin(u * 3), lerp(-.045, .050, u) * (1 + t * .5)), v(.2 * k, 1, 0)), 3, 1, .007, w) if k > 0 else b.sheet(lambda u, t: (c + v(k * (s * .6 + t * .045), -.03 - .03 * t + .01 * np.sin((1-u) * 3), lerp(.050, -.045, u) * (1 + t * .5)), v(.2 * k, 1, 0)), 3, 1, .007, w)
def belt(b, S, z=1.035, h=.045, g=.026, mat="cloth", col=(.60, .44, .32), buckle=True, pouch=True):
    rows = [(z - h / 2, g, mat, col), (z + h / 2, g, mat, col)]; torso(b, S, rows)
    c = S.torso_ring(z, g, angles=[90, 0, 180, 40, 215]); w = S.w_torso
    if buckle: b.use("metal", 1.1); b.block(c[0] + v(0, .006, 0), np.eye(3)[:, [0, 2, 1]] * [1, 1, 1], (.060, .052, .016), .25, w)
    if pouch:
        b.use("cloth", .62)
        for q, s in ((1, (.055, .075, .07)), (4, (.07, .05, .085))): b.block(c[q] + v(0, 0, -.045), np.eye(3), s, .25, w)
def strap(b, S, a0, z0, a1, z1, g=.022, wd=.030, n=8, mat="accent", col=.7):
    b.use(mat, col); P = [];
    for i in range(n + 1): t = i / n; P.append(S.torso_ring(lerp(z0, z1, t), g, angles=[lerp(a0, a1, t)])[0])
    b.tube(P, [(wd / 2, .005)] * (n + 1), 4, S.w_torso, off=45, up=(0, 1, 0) if abs(P[0][1]) > .05 else (1, 0, 0), n=6)
def boots(b, S, top, grow, mat, col, cuff=None, toe=0., sole="cloth", plates=None):
    for sd in "LR":
        rows = [(.06, grow, mat, col), (.12, grow * .9, mat, col), (.20, grow, mat, col), (top, grow * 1.15, mat, col)]
        if cuff: rows = rows[:-1] + [(top - .055, grow * 1.1, *cuff), (top - .05, grow * 1.1 + .010, *cuff), (top, grow * 1.1 + .016, *cuff)]
        legging(b, S, sd, rows); b.use(mat, np.asarray(col) * .92); shoe(b, S, sd, grow=.008, toe=toe)
        if plates: b.use(*plates); c = S.rig.P[f"Foot.{sd}"] * v(1, 1, 0); L = S.rig.leg * S.foot; [b.block(c + v(0, y * L, z * L), rx(-a), (wd * S.legt * L, .062 * L, .014), .3, f"Foot.{sd}") for y, z, a, wd in ((.055, .098, 26, .082), (.105, .071, 24, .090), (.150, .049, 22, .076))]
def collar(b, S, z0, z1, g0, g1, mat, col, seg=16): torso(b, S, [(z0, g0, mat, col), (lerp(z0, z1, .5), (g0 + g1) / 2 - .004, mat, col), (z1, g1, mat, col)], seg)

def light(S):
    b = MB(); C, D_ = (1., .98, .92), (.62, .58, .52)
    torso(b, S, [(.985, .016, "cloth", C), (1.06, .013, "cloth", C), (1.17, .012, "cloth", C), (1.30, .014, "cloth", C), (1.40, .015, "cloth", C), (1.462, .016, "cloth", C)])
    b.use("accent", .62); front = [S.torso_ring(z, .019, angles=[90 - a, 90 + a]) for z, a in ((1.46, 16), (1.38, 13), (1.28, 10), (1.16, 8), (1.06, 7))]; r = [b.ring(p, S.w_torso) for p in front]; [b.bridge(r[i], r[i+1], closed=False, flip=False) for i in range(4)]
    for s in (-1, 1): skirt(b, S, 1.03, .58, *( (8, 82) if s > 0 else (98, 172)), .018, .060, 4, 4, col=C, rimcol=(.62, .40, .34)); 
    skirt(b, S, 1.03, .50, 188, 268, .018, .066, 4, 4, col=C, rimcol=(.62, .40, .34)); skirt(b, S, 1.03, .50, 272, 352, .018, .066, 4, 4, col=C, rimcol=(.62, .40, .34)); belt(b, S); strap(b, S, 40, 1.44, 150, 1.07)
    for sd in "LR":
        sleeve(b, S, sd, [(.05, .014, "cloth", C), (.10, .014, "cloth", C), (.20, .015, "cloth", C), (.255, .022, "cloth", C)]); sleeve(b, S, sd, [(.335, .010, "accent", .55), (.42, .010, "accent", .55), (.50, .014, "accent", .55)], 8)
        knee(b, S, sd, .055, "accent", .55)
    boots(b, S, .37, .010, "cloth", (.42, .34, .28), cuff=("cloth", (.60, .48, .38)))
    # mantle and lowered hood
    M = (.70, .66, .60); b.use("cloth", M); Rr = []
    for z, g, dz, yb in ((1.500, .012, .018, 0), (1.478, .030, .0, .0), (1.440, .042, -.012, 0), (1.375, .052, -.02, 0)):
        p = S.torso_ring(z, g); a = np.arange(16) * 2 * np.pi / 16; side = np.abs(np.cos(a)) ** 1.5; p = p + np.stack([np.cos(a) * side * .085 * S.rig.arm * smooth(1.50, 1.42, z), np.zeros(16), dz + .012 * np.cos(a * 4) * smooth(1.46, 1.37, z) + side * smooth(1.49, 1.42, z) * .035], 1); Rr.append(b.ring(p, S.w_torso))
    f0 = len(b.F); [b.bridge(Rr[i], Rr[i+1], flip=True) for i in range(3)]; b.orient(f0, lambda m: v(0, 0, S.at(1.4)[0][2]))
    c, t = S.at(1.50); hood = [];
    for q, (gr, dz) in enumerate(((.006, .030), (.022, .046), (.040, .030), (.042, .0), (.024, -.018))):
        p = S.torso_ring(1.497, gr); a = np.arange(16) * 2 * np.pi / 16; bk = np.clip(-np.sin(a), 0, 1); p = p + np.stack([0 * a, -bk * .045 * (q > 0) * min(q, 3) / 3, dz * (.6 + .6 * bk) - bk * .03 * max(q - 2, 0)], 1); hood.append(b.ring(p, S.w_torso, (.6, 1.05, 1., .95, .8)[q]))
    f0 = len(b.F); [b.bridge(hood[i], hood[i+1], flip=True) for i in range(4)]; b.orient(f0, lambda m: v(0, m[1] * .6, m[2] - .02))
    return b

def medium(S):
    b = MB(); M, L_ = (.86, .86, .88), (.52, .42, .34); zs = [1.00, 1.085, 1.17, 1.255, 1.345]
    for i, z in enumerate(zs): torso(b, S, [(z - .012, .022 + .006, "accent" if i % 2 else "metal", .62 if i % 2 else M), (z + .080, .017, "metal", M)], seg=14)
    torso(b, S, [(1.39, .022, "cloth", L_), (1.435, .022, "cloth", L_), (1.470, .020, "cloth", L_)]); collar(b, S, 1.462, 1.522, .022, .014, "cloth", L_); belt(b, S, 1.02, .05, .032)
    for i, a in enumerate(np.linspace(0, 360, 12, endpoint=False)): skirt(b, S, 1.00, .80 - .025 * (i % 2), a + 2, a + 28, .026, .046 + .004 * (i % 2), 1, 2, mat="cloth" if i % 2 else "accent", col=L_ if i % 2 else .58, th=.009, rimcol=None)
    strap(b, S, 140, 1.45, 30, 1.06, g=.034, mat="cloth", col=(.40, .32, .26))
    for sd in "LR":
        sleeve(b, S, sd, [(.0, .012, "cloth", (.9, .85, .78)), (.12, .012, "cloth", (.9, .85, .78)), (.235, .014, "cloth", (.9, .85, .78))], 8); sleeve(b, S, sd, [(.325, .011, "metal", M), (.36, .012, "metal", M), (.44, .011, "metal", M), (.505, .016, "accent", .62), (.525, .020, "accent", .62)], 8)
        pauldron(b, S, sd, .055, .150, .016, .024, 95, 5, 2, "cloth", L_, rim=(.75, .62, .5), mixw=.75); pauldron(b, S, sd, -.045, .085, .024, .030, 105, 6, 3, "metal", M, rim=(1.15, 1.15, 1.15), lift=.006, mixw=.45)
        knee(b, S, sd, .062, "metal", M); legging(b, S, sd, [(.41, .021, "metal", M), (.36, .023, "metal", M), (.27, .023, "metal", M), (.16, .019, "metal", M)], 8)
    boots(b, S, .34, .009, "cloth", (.44, .36, .30)); return b

def heavy(S):
    b = MB(); M, T = (.96, .97, 1.), "accent"
    def ridge(p, z):   # breastplate keel and flared waist
        q = p.copy(); k = np.exp(-((z - 1.33) / .10) ** 2); q[4, 1] += .020 * k; q[3, 1] += .010 * k; q[5, 1] += .010 * k; return q
    torso(b, S, [(1.04, .034, "metal", M), (1.10, .020, "metal", M), (1.20, .022, "metal", M), (1.30, .027, "metal", M), (1.375, .030, "metal", M), (1.425, .024, "accent", .9), (1.458, .016, "accent", .9)], shape=ridge)
    collar(b, S, 1.455, 1.545, .034, .020, "metal", (.85, .86, .9)); belt(b, S, 1.03, .05, .038, pouch=False)
    for i, (z0, z1, g0, g1) in enumerate(((1.02, .955, .030, .044), (.965, .895, .036, .054))): torso(b, S, [(z1, g1, "metal", M), (z0, g0, "metal", M)], seg=14)
    for s in (-1, 1):
        a0, a1 = (18, 74) if s > 0 else (106, 162); skirt(b, S, .915, .70, a0, a1, .046, .062, 3, 2, mat="metal", col=M, th=.012, rimcol=(1.15, 1.15, 1.2), point=.03, w={"Hips": .25, f"UpperLeg.{'R' if s > 0 else 'L'}": .75}); skirt(b, S, .915, .74, *((-40, 14) if s > 0 else (166, 220)), .046, .058, 3, 2, mat="metal", col=M, th=.012, rimcol=(1.15, 1.15, 1.2), w={"Hips": .3, f"UpperLeg.{'R' if s > 0 else 'L'}": .7})
    skirt(b, S, 1.01, .50, 78, 102, .046, .060, 2, 5, mat="accent", col=1.1, rimcol=(1.5, 1.3, .9), point=.05); skirt(b, S, 1.01, .46, 252, 288, .046, .070, 3, 5, mat="accent", col=1.1, rimcol=(1.5, 1.3, .9), point=.05)
    for sd in "LR":
        sleeve(b, S, sd, [(.06, .013, "metal", (.62, .63, .66)), (.235, .013, "metal", (.62, .63, .66))], 8)
        pauldron(b, S, sd, .085, .185, .020, .026, 100, 5, 1, "metal", M, rim=(1.1, 1.1, 1.15), mixw=.85); pauldron(b, S, sd, .03, .135, .030, .036, 105, 6, 2, "metal", M, rim=(1.1, 1.1, 1.15), mixw=.65); pauldron(b, S, sd, -.075, .085, .044, .050, 118, 8, 4, "metal", M, rim=(1.45, 1.2, .75), lift=.026, mixw=.35, flare=.022, th=.013)
        sleeve(b, S, sd, [(.262, .022, "metal", M), (.285, .030, "metal", M), (.312, .020, "metal", M)], 8); sleeve(b, S, sd, [(.335, .016, "metal", M), (.37, .020, "metal", M), (.45, .015, "metal", M), (.50, .022, "metal", M), (.535, .034, "accent", .9)], 8)
        R, P0 = S.rig.R[f"Hand.{sd}"], S.rig.P[f"Hand.{sd}"]; k = 1 if sd == "R" else -1; b.use("metal", M); b.block(P0 + R @ v(k * .024, .048, 0) * S.rig.arm, R, v(.020, .085, .098) * S.rig.arm * S.hand, .3, f"Hand.{sd}"); b.block(P0 + R @ v(k * .010, .104, 0) * S.rig.arm, R @ rz(k * 25), v(.018, .040, .092) * S.rig.arm * S.hand, .3, f"Hand.{sd}")
        legging(b, S, sd, [(.76, .013, "metal", (.80, .81, .85)), (.65, .016, "metal", (.80, .81, .85)), (.55, .014, "metal", (.80, .81, .85))], 8); knee(b, S, sd, .078, "metal", M, fan=False); legging(b, S, sd, [(.425, .016, "metal", M), (.36, .020, "metal", M), (.26, .019, "metal", M), (.13, .014, "metal", M), (.09, .022, "metal", M)], 8)
        b.use("metal", (.7, .71, .75)); shoe(b, S, sd, grow=.010, toe=.012); c = S.rig.P[f"Foot.{sd}"] * v(1, 1, 0); L = S.rig.leg * S.foot; b.use("metal", M); [b.block(c + v(0, y * L, z * L), rx(-a), (wd * S.legt * L, .062 * L, .014), .3, f"Foot.{sd}") for y, z, a, wd in ((.055, .104, 26, .086), (.105, .077, 24, .094), (.150, .055, 22, .080))]
    return b
SETS = {"light": light, "medium": medium, "heavy": heavy}
