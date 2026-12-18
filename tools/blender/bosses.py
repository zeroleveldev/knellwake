"""The five Wardens and the Unrung King, on the shared skeleton at boss size. blender -b --python tools/blender/bosses.py -- name"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.foe import *
from kw import clips_boss as CB
I3 = np.eye(3)

def hroda():
    S = Shape(Rig(leg=1.16, arm=1.30, spine=(0, -.01, .11), chest=(0, .03, .18), neck=(0, .05, .27), head=(0, .060, .085), clav=(0, .0, .22), hipw=1.0), tw=.94, td=.90, armt=.80, legt=.92, hips=.96, hand=1.28, foot=1.0, neck=.95, shoulder=1.0, jit=.05); S.claws = True; S.fist = .7; S.shoes = False
    def style(r, z):
        if r == "torso": return ("hide", 1.0 if z > 1.2 else .9) if z > 1.02 else ("fur", .8)
        if r == "leg": return ("hide", .9) if z > .50 else ("fur", .8) if z > .20 else ("fur", .55)
        if r == "arm": return ("hide", 1. - .5 * smooth(.25, .52, z))
        return "hide", .42
    F = Foe(S, {"hide": "#a88d70", "fur": "#5f4a38", "bone": "#d9ccab", "horn": "#b49a72", "moss": "#74803f", "leaf": "#a8743a", "hair": "#3a2c26", "cord": "#8f5a42", "dark": "#221a16", "glow": "#ffb545", "metal": "#8a6a3a"}, style=style, seed=11); b, g, T = F.b, F.g, S.w_torso
    h = S.rig.P["Head"]; W = "Head"; Kh = 1.18; hd = lambda x, y, z: h + v(x, y, z) * Kh
    # stag skull worn as a face, muzzle down
    ax = v(0, np.cos(np.radians(38)), -np.sin(np.radians(38))); up = v(0, ax[1] * 0 + np.sin(np.radians(38)), np.cos(np.radians(38))); c0 = v(0, .015, .150); sp = lambda x, t, u: h + (c0 + ax * t + up * u) * Kh + v(x * Kh, 0, 0)
    b.use("bone", 1.); b.loft([superring(sp(0, t, u), v(1,0,0), up, w_ * Kh, hu * Kh, hd_ * Kh, 2.4, seg=10) for t, u, w_, hu, hd_ in ((-.105, -.01, .034, .030, .04), (-.070, .0, .064, .050, .06), (-.01, .0, .078, .062, .07), (.045, .0, .080, .055, .06), (.085, -.002, .060, .045, .052), (.125, -.006, .044, .038, .044), (.19, -.014, .036, .030, .036), (.245, -.022, .031, .022, .028), (.285, -.032, .020, .012, .016))], W, flip=True)
    b.use("bone", .78); b.loft([superring(sp(0, t, u), v(1,0,0), up, w_ * Kh, r * Kh, r * Kh, 2.4, seg=7) for t, u, w_, r in ((.01, -.085, .052, .016), (.10, -.075, .036, .015), (.19, -.062, .026, .011), (.25, -.058, .016, .007))], W, flip=True)
    for k in (-1, 1):
        b.use("dark", .6); b.rock(sp(k * .062, .052, .004), np.stack([v(1,0,0), ax, up], 1) @ rz(-k * 24), np.array((.046, .066, .056)) * Kh, 3, W, seg=8, rings=2, jit=.05); b.rock(sp(k * .012, .262, -.006), np.stack([v(1,0,0), ax, up], 1), np.array((.018, .050, .030)) * Kh, 2, W, seg=6, rings=2, jit=0)
        b.use("glow"); b.rock(sp(k * .078, .056, .006), I3, np.array((.020, .026, .024)) * Kh, 1, W, seg=6, rings=2, jit=0)
        ridge(b, [sp(k * .050, .105, .026), sp(k * .080, .070, .036), sp(k * .086, .020, .030), sp(k * .070, -.03, .020)], .012, W, "bone", .92)
        for i in range(4): b.use("bone", .9); b.tube([sp(k * (.032 - .002 * i), .13 + .022 * i, -.040), sp(k * (.031 - .002 * i), .13 + .022 * i, -.060)], [.007, .004], 3, W)
        # ears of hair, then the antlers: a long beam with brow, bez, trez and crown tines
        leaf(b, sp(k * .070, -.055, .03), (k * 1, -.35, .15), .17, .038, W, "fur", 1.1, up=(0, 0, 1))
        beam = bez(hd(k * .045, -.02, .215), hd(k * .20, -.16, .36), hd(k * .62, -.20, .50), hd(k * .60, .02, .98), n=9); R_ = np.linspace(.034, .015, len(beam)); R_[0] = .044
        b.use("horn", 1.); b.tube(beam, R_, 6, W, tip=False); b.use("horn", .8); b.tube([hd(k * .044, -.016, .200), hd(k * .052, -.024, .226)], [.050, .044], 7, W)
        def tine(i, d, l, r, bend=(0, 0, .25)): d = norm(v(*d) * v(k, 1, 1)); p = beam[i]; b.use("horn", 1.12); b.tube([p - d * .01, p + d * l * .45, p + d * l * .8 + v(*bend) * l * .28, p + d * l + v(*bend) * l * .6], [r, r * .85, r * .5, .002], 5, W, tip=True)
        tine(1, (.15, 1, .10), .30, .022, (0, .1, .6)); tine(2, (.35, .9, .35), .24, .018); tine(4, (.5, .75, .5), .30, .019, (0, .2, .5)); tine(5, (.95, -.1, .45), .26, .017, (-.1, .1, .6)); tine(6, (.2, .75, .7), .28, .017); tine(7, (.75, -.35, .8), .24, .015); tine(8, (-.45, .25, 1), .28, .015); tine(8, (.55, .05, 1), .30, .015); tine(8, (-.05, -.55, 1), .22, .013)
        # moss, cords and charms trail from the beams
        for i, l in ((3, .20), (4, .30), (5, .24), (6, .18)): leaf(b, beam[i] + v(0, 0, -.01), (g.uniform(-.2, .2), -.1, -1), l, .030, W, "moss", g.uniform(.75, 1.15), up=(0, 1, 0))
        for i, l in ((4, .22), (6, .30)): p = beam[i] + v(0, .012, -.01); b.use("cord", 1.); b.tube([p, p + v(0, 0, -l)], [.006, .006], 3, W); b.use("metal", 1.1); b.rock(p + v(0, 0, -l - .02), I3, (.030, .030, .044), i, W, seg=6, rings=2, jit=.05)
    # hair: bound in cords, down the back to the hips; loose strands before the shoulders
    wh = lambda p: (lambda a, c: {"Head": a, "Neck": (1 - a) * (1 - c), "Chest": (1 - a) * c * (1 - d_(p)), "Spine": (1 - a) * c * d_(p)})(smooth(h[2] - .05, h[2] + .12, p[2]), smooth(h[2] + .02, h[2] - .12, p[2])); d_ = lambda p: smooth(1.35, 1.05, p[2])
    for i in range(9):
        a = (i - 4) / 4; r = .034 - .006 * abs(a); pts = [hd(a * .060, -.045 + .03 * abs(a), .205 - .03 * abs(a)), hd(a * .105, -.115 + .05 * abs(a), .10), hd(a * .16, -.165 + .06 * abs(a), -.06), h + v(a * .20, -.25 + .05 * abs(a), -.30 + .03 * g.uniform(-1, 1)), h + v(a * .19, -.24 + .04 * abs(a), -.52 + .05 * abs(a)), h + v(a * .17, -.21, -.74 + .12 * abs(a) + g.uniform(-.10, .10))]
        b.use("hair", g.uniform(.85, 1.25)); b.tube(pts, [r * .7, r * 1.05, r, r * .9, r * .75, .004], 5, wh, tip=True)
        for u_ in ((2.4, 3.7), (3.1,), (2.7, 4.3), (3.4,), (2.2, 3.0, 4.1), (3.6,), (2.5, 4.2), (3.2,), (2.8, 3.9))[i]: j = int(u_) + 1; a_, b_ = np.array(pts[j-1]), np.array(pts[j]); e = norm(b_ - a_); q = lerp(a_, b_, u_ % 1); b.use("cord", 1.); b.tube([q - e * .022, q + e * .022], [r * 1.12, r * 1.10], 6, wh)
    for k in (-1, 1):
        pts = [hd(k * .062, -.01, .18), hd(k * .100, .03, .06), h + v(k * .135, .06, -.10), h + v(k * .125, .10, -.34), h + v(k * .10, .115, -.56)]; b.use("hair", 1.1); b.tube(pts, [.018, .026, .026, .022, .003], 5, wh, tip=True); b.use("cord", 1.); q = np.array(pts[3]); b.tube([q + v(0, 0, .05), q + v(0, 0, -.0)], [.027, .026], 6, wh)
    # ribs show through the hide; the Clapper's splinter glows under them
    for s in (-1, 1):
        for z0, dz in ((1.40, -.03), (1.345, -.022), (1.29, -.012), (1.235, .0)): ridge(b, on_torso(S, [(90 - s * 70, z0 + .02), (90 - s * 42, z0 + .010), (90 - s * 20, z0 + dz * .4), (90 - s * 8, z0 + dz)], .004), .012, T, "hide", 1.15)
        vein(b, on_torso(S, [(90 - s * 6, 1.38), (90 - s * 16, 1.31), (90 - s * 8, 1.25), (90 - s * 20, 1.17), (90 - s * 12, 1.09)], .003), .007, T)
    for i in range(9): z = 1.50 - .055 * i; p = on_torso(S, [(270, z)], .0)[0]; b.use("bone", .8); b.tube([p, p + v(0, -.045, .006)], [(.020, .016), .004], 4, T, tip=True)
    # mantle of leaves and moss over the shoulders, longer behind
    for r_, (z, n, l, wd, mt) in enumerate(((1.475, 15, .23, .058, "moss"), (1.51, 14, .20, .055, "leaf"), (1.535, 12, .17, .050, "moss"))):
        for i in range(n):
            a = 360 * (i + .5 * (r_ % 2)) / n; 
            if 62 < a < 118 and r_ < 2: continue
            rad = v(np.cos(np.radians(a)), np.sin(np.radians(a)), 0); sd = "R" if rad[0] > 0 else "L"; side = smooth(.35, .9, abs(rad[0])); p = on_torso(S, [(a, z)], .025)[0] + v(rad[0] * .07 * side, 0, .03); ll = l * (1.35 if rad[1] < 0 else 1.)
            w = {"Chest": 1 - .6 * side, f"Shoulder.{sd}": .45 * side, f"UpperArm.{sd}": .15 * side}; b.use(mt, g.uniform(.65, 1.1)); d = norm(rad * v(1.0, .8, 0) + v(0, 0, -.75)); side_ = norm(np.cross(d, rad)); b.tube([p - rad * .01, p + d * ll * .5 + v(0, 0, .012), p + d * ll + v(0, 0, -ll * .42)], [(wd * .55, .010), (wd, .012), .003], 4, w, up=np.cross(side_, d), tip=True)
    for a, l in ((232, .26), (256, .34), (284, .32), (308, .24)): twig(b, on_torso(S, [(a, 1.47)], .02)[0], (np.cos(np.radians(a)), -1, 1.1), l, .020, T, g, 1, mat="horn", col=.65)
    # loincloth of long leaves with a cord belt
    torso(b, S, [(1.03, .018, "cord", .8), (1.055, .024, "cord", 1.), (1.08, .018, "cord", .8)], seg=12)
    for r_, (n, z0, l, gr) in enumerate(((11, 1.03, .44, .040), (11, 1.045, .30, .052))):
        for i in range(n):
            a = 360 * (i + .5 * r_) / n; rad = v(np.cos(np.radians(a)), np.sin(np.radians(a)), 0); p = on_torso(S, [(a, 1.03)], .022)[0] + v(0, 0, z0 - 1.03); ll = l * (1.25 if abs(rad[0]) < .5 else .9) * g.uniform(.9, 1.1); b.use("moss" if (i + r_) % 3 else "leaf", g.uniform(.6, 1.)); tw_ = v(-rad[1], rad[0], 0)
            b.tube([p, p + rad * gr + v(0, 0, -ll * .5), p + rad * gr * 1.3 + v(0, 0, -ll)], [(.046, .010), (.062, .010), .003], 4, S.w_skirt(), up=rad, tip=True)
    for sd in "LR":
        k = 1 if sd == "R" else -1; w, wl = S.w_arm(sd), S.w_leg(sd)
        for d in (.30, .345, .39): sleeve(b, S, sd, [(d, .010, "cord", .85), (d + .022, .010, "cord", .85)], 8)
        for i in range(5): a = 200 + 30 * i; p = on_arm(S, sd, [(a, .14 + .035 * i)], .0)[0]; leaf(b, p, (k * .5, -.8, -.6), .13, .020, w, "fur", g.uniform(.8, 1.1))
        # shaggy shanks and cloven hooves
        for z, n, l in ((.46, 8, .17), (.35, 8, .17), (.24, 7, .15)):
            for i in range(n): a = 360 * i / n + z * 400; p = S.leg_ring(sd, z, .004, angles=[a])[0]; c = S.leg_ring(sd, z, .0, angles=[0, 90, 180, 270]).mean(0); o = norm((p - c) * v(1, 1, 0)); b.use("fur", g.uniform(.7, 1.15)); b.tube([p - o * .01 + v(0, 0, .02), p + o * .022 + v(0, 0, -l * .5), p + o * .020 + v(0, 0, -l)], [(.020, .008), (.028, .010), .002], 3, wl, up=o, tip=True)
        q = S.rig.P[f"Foot.{sd}"] * v(1, 1, 0); fz = S.rig.P[f"Foot.{sd}"][2]; wf = f"Foot.{sd}"
        b.use("fur", .6); b.tube([q + v(0, -.005, fz + .05), q + v(0, .025, fz - .01), q + v(0, .055, .062)], [.052, .050, .058], 8, {wf: .8, f"LowerLeg.{sd}": .2})
        for s in (-1, 1): b.use("dark", 1.6); b.loft([superring(q + v(s * x, y, z), v(1,0,0), v(0,1,0), rx_, rf, rb, 2.6, seg=8) for x, y, z, rx_, rf, rb in ((.033, .075, .0, .034, .095, .060), (.031, .070, .040, .031, .070, .052), (.028, .060, .075, .027, .045, .040))], wf)
        b.use("dark", 1.3); b.rock(q + v(0, -.012, .062), I3, (.07, .06, .05), 1, wf, seg=6, rings=2)
    F.finish("bosses", "hroda", 12000, sharp=32., edge=.7, noise=.07, scale=1.56, clips=CB.hroda)

def blade(b, secs, ridge=.45, edgecol=1.3):
    """secs: (z, half width, half thickness, y offset[, back scale]); blade +Z, cutting edge +Y"""
    R = b.loft([np.array([(0, y + w, z), (-t, y + w * ridge, z), (-t, y - w * bk * ridge, z), (0, y - w * bk, z), (t, y - w * bk * ridge, z), (t, y + w * ridge, z)]) for z, w, t, y, bk in ((*q, 1.)[:5] for q in secs)])
    for r in R: b.S[r[0]] = b.S[r[0]] * edgecol; b.S[r[3]] = b.S[r[3]] * edgecol
Z2Y = np.array([[1., 0, 0], [0, 0, 1], [0, -1, 0]])
def cape_w(z0=1.34, z1=.88, leg=.25):
    def f(p): t = smooth(z0, z1, p[2]); s = smooth(-.12, .12, p[0]); return {"Chest": 1 - t, "Hips": t * (1 - leg), "UpperLeg.R": t * leg * s, "UpperLeg.L": t * leg * (1 - s)}
    return f
def wield(F, sd, fn, upright=False):
    """fn(b) models a weapon in the weapon bone's frame: +Y along the blade, edge -Z (upright: built blade +Z, edge +Y)"""
    b = F.b; v0 = len(b.V); b.w = f"Weapon.{sd}"; fn(b)
    if upright: b.xform(v0, Z2Y)
    b.xform(v0, F.S.rig.R[f"Weapon.{sd}"], F.S.rig.P[f"Weapon.{sd}"])
def w_gown(S, zt=.98, pull=.75):
    """skirts to the floor: hips above, shared between both shins below so a stride pushes the cloth instead of cutting it"""
    L = S.rig.leg
    def f(p):
        z = p[2] / L; a = smooth(zt, .45, z) * pull; s = smooth(-.16, .16, p[0]); q = smooth(.55, .30, z); r = smooth(.62, .02, z) * .55; a *= 1 - r; d = {"Root": r, "Hips": 1 - a - r}   # Root pins the hem to the ground when the hips tip or drop
        for sd, k in (("R", s), ("L", 1 - s)): d[f"UpperLeg.{sd}"] = a * k * (1 - q); d[f"LowerLeg.{sd}"] = a * k * q
        return d
    return f
def gown(b, S, rows, n, w, colour, flute=.0, jag=.0, seed=1, closed=True, inner=.5):
    """rows: (z in leg units, rx, ry, y offset). colour(i, j) -> (slot, shade) paints each panel."""
    g = np.random.default_rng(seed); L = S.rig.leg; R = []; m = len(rows); f0 = len(b.F); a = np.arange(n) * 2 * np.pi / n
    for j, (z, rx_, ry_, y) in enumerate(rows):
        t = j / (m - 1); fl = 1 + flute * t * np.cos(a * n / 2); P = np.stack([np.cos(a) * rx_ * fl, np.sin(a) * ry_ * fl + y, np.full(n, z * L) + (g.uniform(0, jag, n) if j == m - 1 else 0)], 1); R.append(b.ring(P, w))
    for j in range(m - 1):
        for i in range(n): mt, c = colour(i, j); b.use(mt, c); k = (i + 1) % n; b.face((R[j][i], R[j+1][i], R[j+1][k], R[j][k]))
    b.orient(f0, lambda q: v(0, rows[0][3], q[2])); f0 = len(b.F); I = [b.ring([(b.V[i] - v(0, rows[-1][3], 0)) * v(.95, .95, 1) + v(0, rows[-1][3], 0) for i in R[-1]], w, .4), b.ring([b.V[i] * v(.85, .85, 1) for i in R[-2]], w, .3)]; b.use(colour(0, m - 2)[0], inner); b.bridge(R[-1], I[0]); b.bridge(I[0], I[1]); b.cap(I[1]); return R
def no_legs(b, z0=.20):
    """drop the legs that a full gown hides, so knees can never come through it"""
    def leg(i): w = b.W[i]; return sum(x for k, x in w.items() if k.startswith(("UpperLeg", "LowerLeg"))) > .5 and b.V[i][2] > z0
    keep = [i for i, f in enumerate(b.F) if not all(leg(j) for j in f)]; b.F, b.M, b.C = [b.F[i] for i in keep], [b.M[i] for i in keep], [b.C[i] for i in keep]
def lantern(b, p, r, w, mat="metal", hang=.12, plumb=38):
    """hung from p; built leaning back by `plumb` so it hangs straight once the wearer stoops"""
    v0 = len(b.V); top = p; p = p - v(0, 0, hang)
    b.use(mat, .8); b.tube([p + v(0, 0, hang), p], [.006, .006], 3, w); b.rock(p + v(0, 0, -.01), I3, (r * 1.7, r * 1.7, r * .9), 1, w, seg=6, rings=2, jit=0); b.rock(p + v(0, 0, -r * 3.0), I3, (r * 1.8, r * 1.8, r * .5), 1, w, seg=6, rings=2, jit=0)
    for i in range(6): a = i * np.pi / 3; e = v(np.cos(a), np.sin(a), 0) * r * .86; b.tube([p + e + v(0, 0, -r * .2), p + e * 1.12 + v(0, 0, -r * 1.5), p + e + v(0, 0, -r * 2.9)], [r * .10] * 3, 3, w)
    b.use("glow"); b.rock(p + v(0, 0, -r * 1.5), I3, (r * 1.45, r * 1.45, r * 2.3), 2, w, seg=8, rings=3, jit=0)
    for i in range(v0, len(b.V)): b.V[i] = top + rx(plumb) @ (b.V[i] - top)

def sallow():
    S = Shape(Rig(leg=.98, arm=1.28, spine=(0, -.02, .10), chest=(0, .05, .155), neck=(0, .085, .235), head=(0, .075, .035), clav=(0, .015, .205), hipw=1.0), tw=1.22, td=1.20, armt=.92, legt=.95, hips=1.15, belly=.30, hand=1.38, foot=1.05, neck=1.05, shoulder=1.05); S.fist = .8
    H = HeadShape(S, k=1.16, jaw=1.10, wide=1.04, nose=2.1, nosew=1.3, brow=1.1, cheek=-.03, chin=.02, eye=1.1, mouth=1.6)
    def style(r, z):
        if r == "torso": return ("dress", .9)
        if r == "leg": return ("dress", .5)
        if r == "arm": return ("dress", .85) if z < .30 else ("skin", .95 - .3 * smooth(.35, .5, z))
        return "skin", .62
    pal = {"skin": "#9aa58f", "hair": "#c6c8b8", "dress": "#5f7573", "apron": "#b9b396", "p0": "#8d5a52", "p1": "#b08e55", "p2": "#5f7d78", "p3": "#8f9a6e", "p4": "#6d5d7a", "p5": "#9c917c", "cord": "#a08a5c", "wood": "#6d5540", "metal": "#77806f", "dark": "#1b2422", "glow": "#cfe87a", "weed": "#4f6a3c"}
    F = Foe(S, pal, H, style, dict(iris=(1, 1, 1), brows=True, lids=True), seed=21); b, g, T = F.b, F.g, S.w_torso; no_legs(b); h = S.rig.P["Head"]
    for k in (-1, 1): b.use("glow"); b.rock(H.p(k * H.eyex, .0905, .131), I3, (.026, .012, .016), 1, "Head", seg=6, rings=2, jit=0)
    # drowned skirts, then an apron, then the blanket: every stitch a child
    w = w_gown(S); qc = g.integers(0, 6, (40, 12)); sh = g.uniform(.75, 1.1, (40, 12))
    gown(b, S, [(1.06, .20, .17, .0), (.98, .255, .23, -.01), (.80, .33, .31, -.02), (.55, .40, .385, -.03), (.28, .455, .45, -.04), (.03, .50, .50, -.05)], 22, w, lambda i, j: ("apron", .95 - .08 * j + .1 * (i % 2)) if 3 <= i <= 7 and j < 4 else ("dress", 1.05 + .35 * (i % 2) - .08 * j), flute=.05, jag=.03)
    def quilt(i, j): return f"p{qc[i // 1 % 40, j]}", sh[i % 40, j]
    L = S.rig.leg; n = 24; rows = [(1.515, .02, .0), (1.43, .055, .0), (1.30, .085, .06), (1.15, .105, .13), (1.00, .150, .22), (.84, .21, .32)]; f0 = len(b.F); Rr = []; A = np.linspace(118, 422, n)    # open at the front
    for j, (z, gr, dr) in enumerate(rows):
        P = []
        for a in A:
            back_ = max(0., -np.sin(np.radians(a))); c = np.cos(np.radians(a)); zz = z - dr * (.35 + .65 * back_) * .6 + .02 * (j == 5) * np.sin(a * .21); zt = max(zz, .95); q = S.torso_ring(zt, gr + .020 * np.sin(a * .12) * (j > 1), angles=[a])[0]; q[2] -= (zt - zz) * L; sd_ = abs(c) ** 1.4 * (j in (1, 2, 3)) * (.085, .120, .085)[min(max(j - 1, 0), 2)]; q[0] += np.sign(c) * sd_; q[2] += abs(c) * (j in (0, 1)) * .03; P.append(q)
        wt = lambda p, j=j: (lambda s, u: {"Chest": (1 - u) * (1 - .45 * s), ("UpperArm.R" if p[0] > 0 else "UpperArm.L"): .30 * s * (1 - u), ("Shoulder.R" if p[0] > 0 else "Shoulder.L"): .15 * s * (1 - u), "Spine": u * .5, "Hips": u * .5})(smooth(.10, .30, abs(p[0])), smooth(1.30, .98, p[2]))
        Rr.append(b.ring(P, wt))
    for j in range(5):
        for i in range(n - 1): m_, c_ = quilt(i, j); b.use(m_, c_); b.face((Rr[j][i], Rr[j+1][i], Rr[j+1][i+1], Rr[j][i+1]))
    b.orient(f0, lambda q: v(0, 0, q[2])); f0 = len(b.F); In = [b.ring([b.V[i] - norm(b.V[i] * v(1, 1, 0)) * .018 for i in r], wt, .4) for r in Rr[2:]]; b.use("dress", .5); [b.bridge(In[i], In[i+1], closed=False) for i in range(3)]; b.orient(f0, normal=None, centre=lambda q: q + norm(q * v(1, 1, 0))); b.bridge(In[-1], Rr[-1], closed=False)
    for j in (1, 2, 3, 4):       # running stitch along the seams
        for i in range(1, n - 1, 2): p0, p1 = b.V[Rr[j][i]], b.V[Rr[j][i+1]]; o = norm((p0 + p1) * v(1, 1, 0)) * .004; b.use("apron", 1.2); b.tube([lerp(p0, p1, .2) + o, lerp(p0, p1, .8) + o], [.005, .005], 3, wt)
    # bonnet: a deep drowned frill round the face
    n = 13; Ab = np.linspace(-140, 140, n); Wb = "Head"; rows = []
    for y, r, z0, fr_ in ((.175, .150, .115, 1), (.115, .112, .118, 0), (.05, .128, .120, 0), (-.04, .140, .120, 0), (-.115, .112, .115, 0), (-.160, .060, .115, 0)): rows.append([H.p(np.sin(np.radians(a)) * r * (1 + .09 * fr_ * (-1) ** i), y - .05 * (abs(a) / 140) ** 2 * fr_, z0 + np.cos(np.radians(a)) * r * 1.12 * (1 + .09 * fr_ * (-1) ** i)) for i, a in enumerate(Ab)])
    f0 = len(b.F); O = [b.ring(q, Wb) for q in rows]
    for i in range(5): b.use("apron", .72 if i else 1.0); b.bridge(O[i], O[i+1], closed=False)
    b.cap(O[-1], peak=H.p(0, -.185, .11)); b.orient(f0, lambda m: H.p(0, 0, .11)); f0 = len(b.F); inn = [b.ring([H.o + (p - H.o) * .965 + v(0, -.008, 0) for p in q], Wb, .4) for q in rows[:3]]; [b.bridge(inn[i], inn[i+1], closed=False) for i in range(2)]; b.orient(f0, lambda m: m + (m - H.p(0, 0, .11))); b.bridge(inn[0], O[0], closed=False)
    b.use("p0", 1.); b.tube([H.p(-.105, .03, .0), H.p(-.06, .085, -.045), H.p(0, .10, -.06), H.p(.06, .085, -.045), H.p(.105, .03, .0)], [(.016, .006)] * 5, 4, Wb)
    for k in (-1, 1): b.tube([H.p(0, .10, -.06), H.p(k * .055, .115, -.035), H.p(k * .060, .110, -.085), H.p(0, .10, -.06)], [.010, .016, .016, .008], 4, Wb); b.tube([H.p(0, .10, -.06), H.p(k * .03, .12, -.16), H.p(k * .045, .12, -.22)], [.010, .014, .004], 4, {"Head": .6, "Chest": .4}, tip=True)
    for i in range(7): s = (i - 3) / 3; b.use("hair", g.uniform(.75, 1.05)); b.tube([H.p(s * .095, .085 - .05 * s * s, .19 - .07 * s * s), H.p(s * .115, .088 - .05 * s * s, .08 - .06 * abs(s)), H.p(s * .112, .07 - .03 * abs(s), -.06 - .05 * abs(s))], [.011, .012, .002], 4, Wb, tip=True) if abs(s) > .5 else None
    # crooked pole tied to her back, a lantern hung where a child could see it
    pole = bez(on_torso(S, [(262, 1.02)], .10)[0], on_torso(S, [(258, 1.45)], .16)[0], h + v(-.12, -.34, .62), h + v(-.16, .34, .74), n=9); b.use("wood", .9); b.tube(pole, np.linspace(.026, .012, len(pole)), 6, "Chest"); twig(b, pole[5], (-.5, -.4, .8), .22, .012, "Chest", g, 1, mat="wood", col=.8)
    lantern(b, pole[-1] + v(0, -.01, 0), .066, "Chest", hang=.16); lantern(b, pole[-4], .040, "Chest", hang=.11)
    # shoes she has kept, strung at the waist
    b.use("cord", .9); ws = S.w_skirt(); P = [on_torso(S, [(a, 1.035)], .085)[0] for a in np.linspace(20, 160, 12)]; b.tube(P, [.010] * 12, 4, S.w_torso)
    for i, a in enumerate((32, 50, 130, 148, 66, 114)):
        p = on_torso(S, [(a, 1.03)], .105)[0]; l = .10 + .03 * (i % 3); b.use("cord", .8); b.tube([p, p + v(0, .01, -l)], [.004, .004], 3, ws); q = p + v(0, .012, -l - .03); b.use(f"p{i}", .85); b.block(q, rz(g.uniform(-60, 60)) @ rx(-50), (.034, .075, .030), .35, ws, taper=(.9, .7), lite=True)
    for a, l in ((200, .5), (235, .62), (275, .55), (318, .6), (350, .45)): p = on_torso(S, [(a, 1.2)], .115)[0]; leaf(b, p, (np.cos(np.radians(a)) * .25, np.sin(np.radians(a)) * .25, -1), l, .035, {"Spine": .5, "Hips": .5}, "weed", g.uniform(.7, 1.1), up=(np.sin(np.radians(a)), -np.cos(np.radians(a)), 0))
    for sd in "LR": sleeve(b, S, sd, [(.06, .040, "dress", .85), (.20, .042, "dress", .95), (.30, .062, "dress", .9), (.335, .030, "dress", .5)], 10)
    def ladle(b):
        b.use("wood", 1.); b.tube([v(0, -.42, .0), v(.004, 0, .004), v(0, .5, -.004), v(0, .95, .0), v(0, 1.16, .03)], [.022, .019, .018, .020, .026], 7); b.use("cord", .9); [b.tube([v(0, y, 0), v(0, y + .03, 0)], [.026, .026], 7) for y in (-.16, -.11, .12, .80)]
        c = v(0, 1.30, -.02); b.use("metal", .95); R_ = [superring(c + v(0, 0, z), v(1,0,0), v(0,1,0), r, r, None, 2., seg=12) for z, r in ((-.135, .055), (-.11, .105), (-.05, .150), (.02, .165), (.035, .178), (.035, .150), (-.02, .138))]; b.loft(R_[:], flip=False, cap1=False, peak0=c + v(0, 0, -.145)); b.use("glow"); r_ = b.ring(superring(c + v(0, 0, .005), v(1,0,0), v(0,1,0), .150, .150, None, 2., seg=12)); f1 = len(b.F); b.cap(r_); b.orient(f1, normal=v(0, 0, 1))
        for i in range(3): a = -1.2 + 1.1 * i; leaf(b, c + v(np.cos(a) * .165, np.sin(a) * .165, .03), (np.cos(a) * .3, np.sin(a) * .3, -1), .16 + .05 * i, .022, "Weapon.R", "weed", .9, up=(np.sin(a), -np.cos(a), 0))
    wield(F, "R", ladle)
    F.finish("bosses", "sallow", 12000, sharp=34., edge=.6, noise=.06, scale=1.58, sat=.58, clips=CB.sallow)

def azhkarat():
    S = Shape(Rig(leg=1.12, arm=1.22, spine=(0, 0, .105), chest=(0, .0, .18), neck=(0, .0, .28), head=(0, .015, .08), clav=(0, -.005, .23), hipw=1.25), tw=1.48, td=1.28, armt=1.28, legt=1.16, hips=1.08, hand=1.28, foot=1.2, neck=1.25, shoulder=1.42, jit=.02); S.shoes = False
    def style(r, z):     # linen in bands, darker at the ends
        if r == "torso": return "linen", (.82 if z < 1.05 else .95)
        return "linen", {"leg": .9 if z > .4 else .75, "arm": .95 if z < .3 else .75, "hand": .55, "foot": .6}[r]
    F = Foe(S, {"linen": "#a8946f", "metal": "#b08d52", "lapis": "#3a5f80", "salt": "#c9c0b2", "dark": "#1c130c", "cloth": "#74402f", "glow": "#ff8a1e"}, style=style, seed=31); b, g, T = F.b, F.g, S.w_torso; h = S.rig.P["Head"]; W = "Head"
    for sd in "LR":      # wrappings
        wa, wl = S.w_arm(sd), S.w_leg(sd)
        for i in range(6): z = .07 + .078 * i; b.use("linen", (1.12, .78)[i % 2]); b.tube([S.arm_ring(sd, z + .022 * np.sin(a) , *S.arm_r(z), grow=.004, angles=[np.degrees(a)])[0] for a in np.linspace(0, 2 * np.pi, 9)], [(.010, .020)] * 9, 4, wa)
        for i in range(7): z = .84 - .095 * i; b.use("linen", (1.1, .75)[i % 2]); b.tube([S.leg_ring(sd, z + .02 * np.sin(a + i), .004, angles=[np.degrees(a)])[0] for a in np.linspace(0, 2 * np.pi, 9)], [(.010, .024)] * 9, 4, wl)
    # the sun buried in his chest, behind a broken door of ribs and gold
    c = S.torso_ring(1.30, -.03, angles=[90])[0]; b.use("glow"); b.rock(c, I3, (.23, .12, .25), 1, T, seg=10, rings=4, jit=.04)
    for i in range(12):
        a = i * np.pi / 6; e = v(np.cos(a), 0, np.sin(a)); p = [c + e * r * v(1, 1, 1.06) + v(0, y - .10 * abs(e[0]) ** 2 * r / .2, 0) for r, y in ((.085, .075), (.135, .070), (.185, .030))]; b.use("metal" if i % 3 else "dark", 1.); b.tube(p, [(.010, .010), (.026, .012), (.034, .012)], 4, T, up=(0, 1, 0))
    b.use("metal", 1.1); b.tube([c + v(np.cos(a) * .175, .032 - .085 * np.cos(a) ** 2, np.sin(a) * .186) for a in np.linspace(0, 2 * np.pi, 17)], [.018] * 17, 5, T)
    for pts in ([(62, 1.18), (54, 1.10), (64, 1.04)], [(122, 1.18), (130, 1.09), (118, 1.02)], [(48, 1.38), (30, 1.42), (14, 1.40)], [(132, 1.38), (150, 1.42), (166, 1.38)]): vein(b, on_torso(S, pts, .003), .009, T)
    # collar, girdle, kilt
    for i, (z0, z1, g0, g1, m_) in enumerate(((1.545, 1.505, .030, .052, "metal"), (1.505, 1.465, .052, .070, "lapis"), (1.465, 1.43, .070, .080, "metal"))): torso(b, S, [(z1, g1, m_, 1.), (z0, g0, m_, 1.)], seg=18)
    torso(b, S, [(1.00, .034, "metal", .9), (1.05, .040, "lapis", 1.), (1.10, .030, "metal", 1.)], seg=14); b.use("glow"); q = S.torso_ring(1.05, .050, angles=[90])[0]; b.rock(q, I3, (.10, .03, .07), 1, "Hips", seg=8, rings=2, jit=0)
    for r_, (z1, gr, m_, wd) in enumerate(((.50, .085, "linen", 15), (.66, .070, "metal", 12))):
        for a in range(0, 360, 30):
            if 70 < a < 110: continue
            skirt(b, S, 1.01, z1 + .05 * (r_ == 0) * (g.uniform() > .6), a - wd, a + wd, .030 + .012 * r_, gr, 1, 3, mat=m_, col=g.uniform(.8, 1.05), th=.014, point=.05, rimcol=None)
    skirt(b, S, 1.02, .30, 74, 106, .052, .095, 2, 5, mat="cloth", col=1., th=.012, rimcol=(1.5, 1.2, .7), point=.06); skirt(b, S, 1.02, .22, 246, 294, .052, .15, 3, 5, mat="cloth", col=.9, th=.012, rimcol=(1.5, 1.2, .7), hem=.03)
    # serene gold mask with a royal beard, linen headcloth falling on the chest
    hd = lambda x, y, z: h + v(x, y, z) * 1.22
    rows = [(-.045, .030, .060, .035), (-.015, .052, .075, .030), (.03, .072, .085, .022), (.08, .080, .092, .015), (.13, .082, .090, .010), (.18, .078, .086, .004), (.225, .062, .070, -.004), (.255, .030, .036, -.010)]
    b.use("metal", 1.08); b.loft([superring(hd(0, y, z), v(1,0,0), v(0,1,0), rx_ * 1.22, ry_ * 1.22, ry_ * 1.22, 2.5, seg=12) for z, rx_, ry_, y in rows], W)
    b.use("metal", 1.2); b.tube([hd(0, .098, .155), hd(0, .122, .085), hd(0, .100, .070)], [(.010, .010), (.018, .016), .004], 5, W, up=(0, 1, 0), tip=True); b.use("dark", .9); b.tube([hd(-.026, .100, .040), hd(0, .108, .036), hd(.026, .100, .040)], [(.005, .007)] * 3, 4, W)
    for k in (-1, 1):
        b.use("glow"); b.tube([hd(k * .014, .104, .122), hd(k * .034, .100, .124), hd(k * .058, .084, .118)], [(.004, .004), (.008, .006), (.003, .004)], 4, W); b.use("lapis", 1.); b.tube([hd(k * .010, .102, .152), hd(k * .036, .100, .160), hd(k * .068, .076, .146)], [(.007, .007)] * 3, 4, W); b.tube([hd(k * .056, .086, .116), hd(k * .076, .058, .100)], [(.006, .006), (.004, .004)], 4, W)
        for j in range(6): b.use("metal" if j % 2 == 0 else "lapis", .95); z = .20 - .062 * j; b.block(hd(k * (.084 + .010 * j), -.005 - .004 * j, z), ry(-k * 9), (.060, .150, .080), .2, {"Head": 1 - .13 * j, "Chest": .13 * j}, lite=True)
    for j in range(4): b.use("metal" if j % 2 == 0 else "lapis", .95); b.block(hd(0, -.090, .17 - .07 * j), I3, (.20, .08, .088), .2, {"Head": 1 - .2 * j, "Neck": .2 * j}, lite=True)
    b.use("metal", 1.); b.block(hd(0, -.008, .222), I3, (.205, .19, .040), .3, W, lite=True); b.use("lapis", 1.); b.tube([hd(0, .080, -.045), hd(0, .092, -.10), hd(0, .098, -.17)], [(.022, .018), (.019, .016), (.026, .020)], 6, {"Head": .9, "Neck": .1})
    # broken sun disc behind the head: three segments are gone, and the light still knows where they were
    sc = h + v(0, -.16, .20); n = 18; tl = rx(8); Wd = "Chest"
    for i in range(n):
        a = np.radians(90 + 360 / n * (i + .5)); e = v(np.cos(a), 0, np.sin(a)); gone = i in (3, 4, 12)
        if not gone:
            Rb = np.stack([np.cross(e, v(0, 1, 0)) * -1, v(0, 1, 0), e], 1) if np.linalg.det(np.stack([np.cross(e, v(0, 1, 0)) * -1, v(0, 1, 0), e], 1)) > 0 else np.stack([np.cross(e, v(0, 1, 0)), v(0, 1, 0), e], 1)
            b.use("metal", g.uniform(.85, 1.1)); b.block(sc + tl @ (e * .41), tl @ Rb, (.145, .045, .11), .18, Wd, lite=True, taper=(1.2, 1)); b.use("lapis" if i % 2 else "metal", 1.); b.block(sc + tl @ (e * .335), tl @ Rb, (.11, .032, .040), .15, Wd, lite=True)
            l = (.30 if i % 2 == 0 else .17) * (1 if i != 9 else .5); b.use("metal", 1.1); b.tube([sc + tl @ (e * .45), sc + tl @ (e * (.47 + l * .4)), sc + tl @ (e * (.47 + l))], [(.040, .014), (.032, .012), .002], 4, Wd, up=tl @ v(0, 1, 0), tip=True)
        else: b.use("glow"); b.crystal(sc + tl @ (e * .38), tl @ (e + v(g.uniform(-.2, .2), 0, 0)), .12, .016, 4, Wd, seed=i)
    b.use("glow"); b.tube([sc + tl @ (v(np.cos(a), 0, np.sin(a)) * .295) for a in np.linspace(0, 2 * np.pi, 25)], [.010] * 25, 4, Wd)
    b.use("metal", .8); [b.tube([on_torso(S, [(a, 1.42)], .03)[0], sc + tl @ v(x, 0, -.36)], [.024, .018], 5, Wd) for a, x in ((255, -.10), (285, .10))]
    # salt has grown over the left shoulder and up the right shin
    ws = {"Shoulder.L": .6, "UpperArm.L": .4}; p = S.sh("L")
    for i in range(11): e = v(-g.uniform(.1, 1.), g.uniform(-.8, .7), g.uniform(.2, 1.)); b.use("salt", g.uniform(.8, 1.05)); b.block(p + norm(e) * v(.12, .12, .10) + v(.0, 0, .02), eul(g.uniform(0, 90), g.uniform(-30, 30), g.uniform(-30, 30)), np.ones(3) * g.uniform(.06, .13), .10, ws, lite=True)
    for i in range(5): q = on_leg(S, "R", [(g.uniform(20, 160), g.uniform(.12, .42))], .01)[0]; b.use("salt", g.uniform(.8, 1.)); b.block(q, eul(g.uniform(0, 90), 20, 20), np.ones(3) * g.uniform(.05, .085), .1, "LowerLeg.R", lite=True)
    for i in range(6): q = on_torso(S, [(g.uniform(200, 300), g.uniform(1.12, 1.35))], .01)[0]; b.use("salt", g.uniform(.75, 1.)); b.block(q, eul(g.uniform(0, 90), 20, 20), np.ones(3) * g.uniform(.06, .11), .1, T, lite=True)
    ws = {"Shoulder.R": .6, "UpperArm.R": .4}; p = S.sh("R"); b.use("metal", 1.); pauldron(b, S, "R", -.07, .15, .050, .062, 115, 7, 4, "metal", 1., rim=(.5, .8, 1.3), lift=.03, mixw=.4, flare=.03, th=.016); pauldron(b, S, "R", .10, .20, .036, .042, 100, 6, 1, "lapis", 1., mixw=.8)
    for sd in "LR":
        sleeve(b, S, sd, [(.36, .022, "metal", 1.), (.40, .026, "lapis", 1.), (.46, .022, "metal", 1.), (.50, .030, "metal", 1.)], 10); knee(b, S, sd, .078, "metal", 1.); legging(b, S, sd, [(.20, .026, "metal", .95), (.15, .030, "lapis", 1.), (.10, .028, "metal", .95)], 10)
        q = S.rig.P[f"Foot.{sd}"] * v(1, 1, 0); b.use("linen", .7); b.block(q + v(0, .045, .050), I3, (.13, .30, .095), .24, f"Foot.{sd}", taper=(.72, .8), lite=True); b.use("metal", .9); b.block(q + v(0, .17, .030), I3, (.125, .07, .055), .25, f"Foot.{sd}", lite=True)
    def scour(b):     # crescent glaive
        b.use("dark", 2.4); b.tube([(0, 0, z) for z in (-.82, -.3, .0, .4, .90)], [.020, .023, .022, .023, .026], 7, up=(0, 1, 0)); b.use("metal", 1.); [b.tube([(0, 0, z), (0, 0, z + d)], [r, r * .9], 8, up=(0, 1, 0)) for z, d, r in ((-.60, .05, .030), (-.20, .03, .029), (.24, .03, .029), (.60, .06, .034), (.84, .14, .044))]; b.tube([(0, 0, -.80), (0, 0, -.88), (0, 0, -1.0)], [.032, .030, .002], 6, up=(0, 1, 0), tip=True)
        blade(b, [(.90, .050, .020, .00), (1.00, .085, .022, .05), (1.14, .125, .022, .11), (1.30, .135, .020, .135), (1.46, .115, .017, .115), (1.60, .078, .013, .055), (1.70, .040, .008, -.02), (1.76, .006, .003, -.09)]); b.use("glow"); b.rock((0, .0, 1.0), I3, (.066, .075, .085), 2, seg=7, rings=2, jit=0); b.use("metal", .9); b.tube([(0, -.03, .92), (0, -.14, 1.0), (0, -.20, 1.14)], [(.016, .026), (.012, .022), .002], 4, up=(1, 0, 0), tip=True)
    wield(F, "R", scour, True)
    F.finish("bosses", "azhkarat", 12000, sharp=28., edge=.8, noise=.06, mrough=.34, metal=.6, glow=1., scale=1.62, clips=CB.azhkarat)

def jorund():
    S = Shape(Rig(leg=1.10, arm=1.14, spine=(0, 0, .10), chest=(0, 0, .17), clav=(0, -.005, .222), hipw=1.1), tw=1.20, td=1.14, armt=1.14, legt=1.08, hips=1.04, hand=1.10, foot=1.08, neck=1.2, shoulder=1.2); H = HeadShape(S, k=1.06, jaw=1.12, nose=1.2, nosew=1.1, brow=1.5, cheek=-.01)
    st = clad(shirt=(.6, .6, .6), pants=(.5, .5, .5), wraps=(.6, .6, .6), shoes=(.4, .4, .4), sleeve=.5, low=.2)
    F = Foe(S, {"skin": "#b9a79c", "hair": "#c9d2d6", "cloth": "#5b6570", "accent": "#42617f", "metal": "#a9b4bd", "metaldark": "#66727d", "fur": "#8c8a86", "cape": "#37526e", "ice": "#c4e6f2", "dark": "#161b22", "glow": "#8fdcff", "leather": "#4d4038"}, H, st, dict(iris=(.5, .8, 1.), eye_glow=False), seed=41); b, g, T = F.b, F.g, S.w_torso
    b.merge(heavy(S)); b.use("glow"); [b.rock(H.p(k * H.eyex, .0915, .131), I3, (.020, .010, .012), 1, "Head", seg=6, rings=1, jit=0) for k in (-1, 1)]
    beard(b, H, .22, 1.25, 9, True, .95, 3, .026); [b.use("ice", 1.) and b.crystal(H.p(x, .080, -.10 - .03 * (x == 0)), (x, .15, -1), .10, .010, 4, "Head", seed=i) for i, x in enumerate((-.045, -.015, .02, .05))]
    for k in (-1, 1): pts = [(k * .022, .085, -.06), (k * .030, .115, -.18), (k * .026, .110, -.30), (k * .020, .105, -.38)]; braid(b, H, pts, .019, 8, {"Head": .75, "Chest": .25})
    # helm like a piece of curtain wall: merlons round the brow, a nasal, cheek plates, rivets
    f0 = len(b.F); A = np.arange(0, 360, 30); rows = []
    for z, r_ in ((.148, .106), (.175, .110), (.215, .104), (.252, .076), (.272, .036)): rows.append(b.ring([H.p(np.sin(np.radians(a)) * r_ * .90, np.cos(np.radians(a)) * r_ * 1.14 - .012, z - .075 * smooth(95, 150, min(a, 360 - a)) * (z < .16)) for a in A], "Head"))
    b.use("metal", 1.); [b.bridge(rows[i], rows[i+1]) for i in range(4)]; b.cap(rows[-1], peak=H.p(0, -.015, .284)); b.orient(f0, lambda m: H.p(0, 0, .13))
    for i in range(10): a = np.radians(i * 36 + 18); e = v(np.sin(a) * .9, np.cos(a) * 1.14, 0); b.use("metal", g.uniform(.95, 1.15)); b.block(H.p(*(e * .110 + v(0, -.012, .232))), rz(-np.degrees(np.arctan2(e[0], e[1]))), (.052, .026, .080), .16, "Head", lite=True)
    b.use("metaldark", 1.); b.tube([H.p(np.sin(a) * .103, np.cos(a) * .130 - .012, .186) for a in np.linspace(0, 2 * np.pi, 19)], [(.010, .016)] * 19, 4, "Head", up=(0, 0, 1)); b.use("metal", 1.1); b.tube([H.p(0, .118, .195), H.p(0, .124, .150), H.p(0, .118, .098)], [(.013, .009), (.011, .008), (.017, .007)], 4, "Head", up=(0, 1, 0))
    for k in (-1, 1): b.sheet(lambda u, t: (H.p(k * (.092 + .004 * np.sin(u * 3) - .010 * t), lerp(.062, -.030, u if k > 0 else 1 - u) - .01 * t, lerp(.158, .030, t)), v(k, .1, 0)), 2, 2, .009, "Head", col=b.col)
    # fur mantle over the pauldrons, long cape
    for r_, (z, n, l) in enumerate(((1.43, 18, .17), (1.475, 16, .14), (1.515, 13, .11))):
        for i in range(n):
            a = 360 * (i + .5 * (r_ % 2)) / n; rad = v(np.cos(np.radians(a)), np.sin(np.radians(a)), 0); side = smooth(.4, .9, abs(rad[0]))
            if 66 < a < 114 and r_ == 0: continue
            sd = "R" if rad[0] > 0 else "L"; p = on_torso(S, [(a, z)], .038)[0] + v(rad[0] * .085 * side, 0, .035 * side + .005); d = norm(rad + v(0, 0, -.55)); w = {"Chest": 1 - .6 * side, f"Shoulder.{sd}": .6 * side}; b.use("fur", g.uniform(.75, 1.1)); b.tube([p - rad * .03, p + d * l * .5 + v(0, 0, .02), p + d * l + v(0, 0, -l * .3)], [(.045, .026), (.050, .028), .003], 5, w, up=(0, 0, 1), tip=True)
    skirt(b, S, 1.44, .14, 202, 338, .060, .20, 8, 8, mat="cape", col=1., hem=.035, rimcol=(1.5, 1.5, 1.6), th=.012, w=cape_w(leg=.35))
    for i, (d, l) in enumerate((((.5, -.4, 1), .20), ((.9, .2, .7), .16), ((.3, -.8, .7), .17), ((.9, -.5, .4), .13))): b.use("glow" if i == 0 else "ice", 1.); b.crystal(S.sh("R") + v(.08, -.03 * i + .02, .08), d, l, .024, 5, {"Shoulder.R": .6, "UpperArm.R": .4}, seed=i)
    def sword(b):
        b.use("leather", 1.); n = 9; b.tube([(0, 0, -.13 + .21 * i / (n - 1)) for i in range(n)], [(.019 * (1 if i % 2 else .88), .025 * (1 if i % 2 else .9)) for i in range(n)], 6, up=(0, 1, 0)); b.use("metaldark", 1.1); b.rock((0, 0, -.165), I3, (.060, .075, .070), 3, seg=7, rings=2, jit=0); b.block((0, 0, .10), I3, (.050, .30, .046), .25); [b.block((0, y, .105), I3, (.058, .05, .075), .2, lite=True) for y in (-.15, .15)]
        b.use("metal", 1.12); blade(b, [(.115, .068, .017, 0), (.30, .064, .016, 0), (.70, .060, .014, 0), (1.06, .056, .012, 0), (1.18, .034, .008, 0), (1.25, .004, .003, 0)], ridge=.42); b.use("metaldark", .9); [b.block((s * .0135, 0, .48), I3, (.006, .022, .66), .1, lite=True) for s in (-1, 1)]; b.use("ice", 1.); b.crystal((0, -.05, .55), (0, -.5, 1), .11, .010, 4, seed=1); b.crystal((0, -.055, .40), (.2, -.6, 1), .08, .009, 4, seed=2)
    wield(F, "R", sword, True)
    def wall(b):      # tower shield, +Y up, face -X
        hh, hw = .66, .37; cx = lambda z: -.085 + .10 * (z / hw) ** 2; b.use("metal", .92); nrm = lambda z: norm(v(-1, 0, .54 * z / hw))
        b.sheet(lambda u, t: (v(cx(lerp(-hw, hw, u)), lerp(-hh, hh, t) - .10 * (1 - t) ** 4 * (1 - abs(2 * u - 1)), lerp(-hw, hw, u)), nrm(lerp(-hw, hw, u))), 6, 4, .020, rim=(1.1, 1.1, 1.15))
        for i in range(4): z = lerp(-hw * .84, hw * .84, i / 3); b.use("metal", g.uniform(.9, 1.1)); b.block((cx(z) - .010, hh + .055, z), np.stack([v(0, 0, 1), nrm(z) * -1, v(0, 1, 0)], 1) @ rz(0), (.135, .034, .14), .14, lite=True)
        for y in (-.46, .0, .46): b.use("metaldark", 1.); b.tube([v(cx(z) - .030, y, z) for z in np.linspace(-hw * 1.0, hw * 1.0, 7)], [(.016, .040)] * 7, 4, up=(0, 1, 0), off=45); [(b.use("metal", 1.2), b.rock((cx(z) - .045, y, z), I3, (.026, .034, .034), 1, seg=5, rings=1, jit=0)) for z in (-.30, -.10, .10, .30)]
        b.use("accent", 1.1); b.sheet(lambda u, t: (v(cx(lerp(-.13, .13, u)) - .022, lerp(-.40, .40, t), lerp(-.13, .13, u)), v(-1, 0, 0)), 2, 1, .006); b.use("metal", 1.15); b.rock((-.130, 0, 0), I3, (.085, .17, .17), 2, seg=8, rings=2, jit=0); b.use("leather", 1.); b.tube([(-.07, -.10, 0), (.0, -.06, 0), (.0, .06, 0), (-.07, .10, 0)], [.014] * 4, 5, up=(0, 0, 1))
        for i, (y, z, l) in enumerate(((-.62, -.2, .15), (-.66, .05, .20), (-.60, .25, .12), (-.64, -.06, .10))): b.use("ice", 1.); b.crystal((cx(z), y, z), (0, -1, .05), l, .018, 4, seed=i)
    wield(F, "L", wall)
    F.finish("bosses", "jorund", 12000, sharp=32., edge=.85, noise=.05, metal=.66, mrough=.36, sat=.5, scale=1.48, clips=CB.jorund)

def vharn():
    S = Shape(Rig(leg=1.0, arm=1.16, spine=(0, .0, .115), chest=(0, .0, .19), neck=(0, .0, .27), head=(0, .025, .06), clav=(0, -.005, .225), hipw=1.25), tw=1.50, td=1.46, armt=1.30, legt=1.2, hips=1.3, belly=.62, hand=1.32, foot=1.2, neck=1.5, shoulder=1.35); H = HeadShape(S, k=1.14, jaw=1.22, wide=1.12, nose=1.0, nosew=1.3, brow=.9, cheek=.06, chin=-.01, mouth=1.2)
    def style(r, z):
        if r == "torso": return ("iron", .9) if z < 1.42 else ("skin", .75)
        if r == "arm": return ("robe", .9) if z < .34 else ("char", 1.)
        return ("robe", .6) if r in ("leg", "foot") else ("char", .8)
    F = Foe(S, {"skin": "#a07a68", "hair": "#8d8780", "robe": "#a3967f", "trim": "#6e3128", "iron": "#4a4443", "metal": "#8f7448", "metaldark": "#4b4542", "char": "#3a2c28", "coal": "#241a18", "dark": "#15100e", "glow": "#ff6a1c"}, H, style, dict(iris=(1, 1, 1), brows=True, lids=True), seed=51); b, g, T = F.b, F.g, S.w_torso; no_legs(b); h = S.rig.P["Head"]; L = S.rig.leg
    for k in (-1, 1): b.use("glow"); b.rock(H.p(k * H.eyex, .0915, .130), I3, (.022, .010, .011), 1, "Head", seg=6, rings=1, jit=0); vein(b, [H.p(k * .040, .096, .118), H.p(k * .046, .094, .085), H.p(k * .040, .095, .055), H.p(k * .048, .084, .020)], .0045, "Head")
    # furnace belly: a mouth of fire behind a split, barred door
    cz = 1.20; f = S.torso_ring(cz, .0, angles=[90])[0]; c = f + v(0, -.045, 0); W_ = {"Spine": .55, "Hips": .2, "Chest": .25}
    b.use("glow"); b.rock(c, I3, (.37, .20, .37), 1, W_, seg=12, rings=3, jit=.03); b.use("coal", 1.); [b.rock(c + v(x_, .070, -.125 + .02 * (i % 2)), I3, np.ones(3) * g.uniform(.05, .07), i, W_, seg=6, rings=2) for i, x_ in enumerate((-.09, -.045, .0, .05, .095))]
    RR = lambda r, y, n=20: [c + v(np.cos(a) * r, y - .30 * (np.cos(a) * r) ** 2 - .10 * abs(np.sin(a) * r) ** 2, np.sin(a) * r) for a in np.linspace(0, 2 * np.pi, n + 1)]
    b.use("metal", 1.); b.tube(RR(.185, .062), [(.026, .030)] * 21, 5, W_); b.use("metaldark", 1.1); b.tube(RR(.215, .035), [(.020, .016)] * 21, 4, W_)
    for x in np.linspace(-.13, .13, 6): zz = np.sqrt(max(.175 ** 2 - x ** 2, 0)); b.use("metaldark", 1.); b.tube([c + v(x, .075 - .3 * x * x, -zz), c + v(x * 1.04, .098 - .3 * x * x, 0), c + v(x, .075 - .3 * x * x, zz)], [.011] * 3, 4, W_)
    b.use("metaldark", 1.); [b.tube([c + v(x, .096 - .3 * x * x, z) for x in np.linspace(-.165, .165, 5)], [.010] * 5, 4, W_) for z in (-.055, .055)]
    for k in (-1, 1):
        for z in (-.09, .09): b.use("metal", .9); b.block(c + v(k * .215, .030, z), rz(-k * 26), (.075, .032, .050), .25, W_, lite=True)
        b.use("metal", 1.1); b.tube([c + v(k * .030, .105, -.028), c + v(k * .030, .135, 0), c + v(k * .030, .105, .028)], [.009] * 3, 4, W_)
    for z in (1.04, 1.37): torso(b, S, [(z - .018, .012, "metal", .9), (z + .018, .012, "metal", .95)], seg=18); [(b.use("metal", 1.15), b.rock(on_torso(S, [(a, z)], .024)[0], I3, (.024, .024, .024), 1, T, seg=5, rings=1, jit=0)) for a in range(0, 360, 30)]
    for pts in ([(52, 1.30), (40, 1.36), (46, 1.41)], [(128, 1.30), (142, 1.35), (134, 1.41)], [(40, 1.16), (28, 1.10), (36, 1.05)], [(140, 1.16), (152, 1.10), (146, 1.05)]): vein(b, on_torso(S, pts, .004), .008, T)
    # vestments: open at the front so that all are welcome at the fire
    w = w_gown(S); gown(b, S, [(1.04, .315, .285, .03), (.92, .345, .325, .02), (.72, .385, .375, .01), (.45, .425, .425, .0), (.20, .455, .46, -.01), (.03, .48, .49, -.02)], 24, w, lambda i, j: ("trim", 1.1 - .1 * j) if j == 4 else ("robe", .80 + .22 * (i % 2) - .05 * j), flute=.05, jag=.02)
    n = 22; A = np.linspace(126, 414, n); rows = [(1.535, .02), (1.47, .055), (1.36, .075), (1.20, .085), (1.04, .115), (.80, .17), (.50, .235)]; Rr = []; f0 = len(b.F)
    for j, (z, gr) in enumerate(rows):
        P = []
        for a in A: ca = np.cos(np.radians(a)); zt = max(z, .95); q = S.torso_ring(zt, gr + .014 * np.sin(a * .16) * (j > 2), angles=[a])[0]; q[2] -= (zt - z) * L; s_ = abs(ca) ** 1.4; q[0] += np.sign(ca) * s_ * (0, .09, .13, .09, .04, 0, 0)[j]; q[2] += s_ * (.03, .045, 0, 0, 0, 0, 0)[j]; P.append(q)
        def wm(p): s = smooth(.14, .36, abs(p[0])); u = smooth(1.32, 1.0, p[2]); sd = "R" if p[0] > 0 else "L"; r = smooth(.8, .3, p[2] / L) * .35; return {"Chest": (1 - u) * (1 - .5 * s), f"UpperArm.{sd}": (1 - u) * .32 * s, f"Shoulder.{sd}": (1 - u) * .18 * s, "Spine": u * .4 * (1 - r), "Hips": u * .6 * (1 - r), "Root": u * r}
        Rr.append(b.ring(P, wm))
    for j in range(6):
        for i in range(n - 1): edge = i in (0, n - 2) or j == 5; b.use("trim" if edge else "robe", (1.1 if edge else 1.0) + .10 * (i % 2)); b.face((Rr[j][i], Rr[j+1][i], Rr[j+1][i+1], Rr[j][i+1]))
    b.orient(f0, lambda q: v(0, 0, q[2])); f0 = len(b.F); In = [b.ring([b.V[i] - norm(b.V[i] * v(1, 1, 0)) * .020 for i in r], wm, .4) for r in Rr[3:]]; b.use("trim", .6); [b.bridge(In[i], In[i+1], closed=False) for i in range(3)]; b.orient(f0, lambda q: q + norm(q * v(1, 1, 0))); b.bridge(In[-1], Rr[-1], closed=False)
    for k in (-1, 1):      # stole with flame tabs
        a0 = 90 - k * 34; pts = [on_torso(S, [(90 - k * 44, 1.49)], .06)[0], on_torso(S, [(a0, 1.38)], .05)[0], on_torso(S, [(a0 - k * 6, 1.20)], .055)[0], on_torso(S, [(a0 - k * 2, 1.04)], .075)[0], on_torso(S, [(a0, .97)], .10)[0] + v(0, .03, -.16), on_torso(S, [(a0, .97)], .10)[0] + v(0, .05, -.42)]
        b.use("trim", 1.25); b.tube(pts, [(.044, .009)] * 6, 4, lambda p: w(p) if p[2] < .97 * L else T(p), up=(0, 1, 0), off=45, n=5); b.use("metal", 1.); b.block(pts[-1] + v(0, .004, -.02), I3, (.10, .022, .05), .2, w, lite=True)
    # bald saint under a chimney of a mitre
    b.use("metaldark", 1.15); m0 = [superring(H.p(0, -.012 - .10 * (z - .18), z), v(1,0,0), v(0,1,0), r * 1.0, r * 1.18, None, 2.3, seg=12) for z, r in ((.172, .104), (.215, .112), (.33, .098), (.46, .108), (.50, .128), (.535, .130), (.535, .098), (.46, .080))]; f0 = len(b.F); b.loft(m0, "Head", cap0=False)
    b.use("glow"); rg = b.ring(superring(H.p(0, -.045, .475), v(1,0,0), v(0,1,0), .085, .098, None, 2.3, seg=12), "Head"); f1 = len(b.F); b.cap(rg); b.orient(f1, normal=v(0, 0, 1))
    for i in range(12): a = np.radians(30 * i + 15); e = v(np.cos(a) * .108, np.sin(a) * .126, 0); b.use("glow" if i % 2 == 0 else "metal", 1.); b.tube([H.p(*(e + v(0, -.022, .24))), H.p(*(e * .97 + v(0, -.028, .32))), H.p(*(e * .98 + v(0, -.036, .40)))], [(.005, .005), (.012, .008), (.003, .003)] if i % 2 == 0 else [.007] * 3, 4, "Head", up=e)
    b.use("metal", 1.1); [b.tube([H.p(np.cos(a) * r, np.sin(a) * r * 1.18 - .012 - .1 * (z - .18), z) for a in np.linspace(0, 2 * np.pi, 17)], [(.014, .014)] * 17, 4, "Head") for z, r in ((.190, .110), (.435, .108))]
    for i in range(5): s = (i - 2) / 2; b.use("hair", .9 - .1 * abs(s)); b.tube([H.p(s * .045, .086 - .02 * abs(s), .022), H.p(s * .055, .108 - .02 * abs(s), -.05), H.p(s * .035, .100, -.14 + .04 * abs(s))], [.018, .022, .003], 5, {"Head": .9, "Neck": .1}, tip=True)
    # flues through the back
    for k in (-1, 1):
        p = on_torso(S, [(270 + k * 26, 1.40)], .04)[0]; P = [p + v(0, .05, -.10), p + v(k * .03, -.08, .02), p + v(k * .06, -.12, .22), p + v(k * .05, -.10, .44 + .10 * (k > 0)), p + v(k * .05, -.10, .60 + .10 * (k > 0))]; b.use("metaldark", 1.1); b.tube(P, [.062, .060, .055, .052, .052], 8, "Chest"); b.use("metal", .9); [b.tube([P[j] - v(0, 0, .016), P[j] + v(0, 0, .016)], [.064, .064], 8, "Chest") for j in (2, 3)]
        t = P[-1]; b.use("metaldark", 1.); b.tube([t - v(0, 0, .02), t + v(0, 0, .03)], [.070, .072], 8, "Chest"); b.use("glow"); b.rock(t + v(0, 0, .028), I3, (.10, .10, .025), 1, "Chest", seg=8, rings=1, jit=0)
    for sd in "LR":
        sleeve(b, S, sd, [(.04, .045, "robe", .95), (.20, .055, "robe", 1.), (.34, .105, "robe", 1.), (.40, .135, "trim", 1.1), (.405, .115, "trim", .5), (.36, .050, "trim", .4)], 12)
        for a0 in (40, 160, 260): vein(b, on_arm(S, sd, [(a0, .38), (a0 + 22, .43), (a0 - 6, .47), (a0 + 14, .52)], .003), .005, S.w_arm(sd))
        q = S.rig.R[f"Hand.{sd}"], S.rig.P[f"Hand.{sd}"]; k = 1 if sd == "R" else -1; vein(b, [q[1] + q[0] @ v(k * .030, y, z) for y, z in ((.0, .0), (.05, .015), (.09, -.01))], .006, f"Hand.{sd}")
    def censer(b):     # +Y runs down the chain
        b.use("metal", 1.); b.tube([v(0, -.07, 0), v(0, .09, 0)], [.018, .018], 6); b.tube([v(0, .09, 0), v(0, .11, 0)], [.028, .028], 6)
        for i in range(9): y = .145 + .058 * i; b.use("metal", (1.1, .8)[i % 2]); d = v(1, 0, 0) if i % 2 else v(0, 0, 1); b.tube([v(0, y - .030, 0) + d * .006, v(0, y - .012, 0) + d * .017, v(0, y + .012, 0) + d * .017, v(0, y + .030, 0) + d * .006], [.0085] * 4, 3); b.tube([v(0, y - .030, 0) - d * .006, v(0, y - .012, 0) - d * .017, v(0, y + .012, 0) - d * .017, v(0, y + .030, 0) - d * .006], [.0085] * 4, 3)
        c = .82; b.use("metaldark", 1.2); R_ = lambda y, r: superring(v(0, c + y, 0), v(1,0,0), v(0,0,1), r, r, None, 2., seg=10); b.loft([R_(-.165, .020), R_(-.14, .050), R_(-.085, .115), R_(-.055, .135), R_(-.045, .110)], None); b.loft([R_(.045, .110), R_(.055, .140), R_(.10, .130), R_(.17, .075), R_(.195, .030)], None, peak1=v(0, c + .26, 0)); b.use("glow"); b.loft([R_(-.06, .105), R_(.0, .118), R_(.06, .105)], None)
        for i in range(10): a = i * np.pi / 5; e = v(np.cos(a), 0, np.sin(a)); b.use("metal", 1.); b.tube([v(0, c - .055, 0) + e * .124, v(0, c, 0) + e * .134, v(0, c + .055, 0) + e * .126], [.011] * 3, 4)
        for i in range(5): a = i * np.pi * .4; e = v(np.cos(a), 0, np.sin(a)); b.use("metal", 1.1); b.tube([v(0, c + .06, 0) + e * .13, v(0, c + .04, 0) + e * .20], [.020, .002], 4, tip=True)
    wield(F, "R", censer)
    F.finish("bosses", "vharn", 12000, sharp=34., edge=.7, noise=.06, metal=.5, mrough=.5, sat=.72, glow=1.1, scale=1.62, clips=CB.vharn)

def osmerath():
    S = Shape(Rig(leg=1.18, arm=1.20, spine=(0, 0, .11), chest=(0, 0, .185), neck=(0, -.01, .30), head=(0, .015, .10), clav=(0, -.005, .235), hipw=1.0), tw=1.04, td=.98, armt=.92, legt=.96, hips=.94, hand=1.14, foot=1.08, neck=.9, shoulder=1.1); S.claws = True; S.fist = .85; H = HeadShape(S, k=1.06, jaw=.94, wide=.96, nose=1.1, cheek=-.04, chin=.01)
    def style(r, z):
        if r == "torso": return ("coat", .9) if z < 1.46 else ("skin", .8)
        if r == "leg": return "coat", .55
        if r == "arm": return ("coat", .85) if z < .42 else ("skin", .7)
        return ("skin", .75) if r == "hand" else ("coat", .4)
    F = Foe(S, {"skin": "#b9aebb", "hair": "#d8d4da", "coat": "#4b4360", "robe": "#3a3350", "lining": "#7d5a8c", "metal": "#6f8f84", "metalgold": "#9c885e", "metalblade": "#a9b8bd", "dark": "#14101c", "rope": "#9a8a6a", "cry": "#8d7ab0", "glow": "#a779ff"}, H, style, dict(iris=(1, 1, 1), brows=False, lids=False), seed=61); b, g, T = F.b, F.g, S.w_torso; h = S.rig.P["Head"]
    # the crown is a bell with nothing in it, pulled down over his eyes; its crack is where the light gets out
    Bc = v(0, -.004, 0); n = 16; prof = [(.345, .045), (.335, .074), (.300, .096), (.24, .108), (.17, .120), (.115, .142), (.085, .168), (.068, .172), (.066, .150), (.115, .122), (.17, .104)]
    R_ = [superring(H.p(0, -.004 + .02 * (z - .07), z - .018), v(1,0,0), v(0,1,0), r * H.k * 1.05, r * 1.13 * H.k, None, 2., seg=n) for z, r in prof]
    for j in (4, 5, 6, 7, 8, 9): R_[j][3] += v(0, 0, (.0, .02, .05, .055, .05, .02)[j - 4])      # a chip out of the lip
    b.use("metal", 1.); f0 = len(b.F); IR = [b.ring(r, "Head", 1. if j < 8 else .35) for j, r in enumerate(R_)]; [b.bridge(IR[j], IR[j+1]) for j in range(10)]; b.cap(IR[0], peak=H.p(0, -.004, .340)); cen = lambda m: H.p(0, 0, .16); b.orient(f0, cen)
    for z, r in ((.292, .100), (.262, .107), (.122, .141)): b.use("metalgold", 1.); b.tube([H.p(np.cos(a) * r, np.sin(a) * r * 1.08 - .004, z - .018) for a in np.linspace(0, 2 * np.pi, 21)], [.0075] * 21, 4, "Head")
    cr = lambda a, z, r: H.p(np.cos(np.radians(a)) * r, np.sin(np.radians(a)) * r * 1.08, z - .018); P = [cr(68, .085, .176), cr(60, .13, .140), cr(72, .17, .123), cr(62, .215, .115), cr(74, .255, .110), cr(66, .30, .098)]; b.use("dark", .5); b.tube(P, [.016, .013, .012, .010, .009, .003], 4, "Head"); b.use("glow"); b.tube([p + norm(p - H.p(0, 0, p[2] - 0)) * 0 + v(.002, .007, 0) for p in P], [.010, .008, .007, .006, .005, .002], 4, "Head"); vein(b, [P[2] + v(0, .004, 0), cr(84, .19, .120), cr(92, .18, .122), cr(100, .205, .118)], .005, "Head")
    for i in range(9):      # points of the crown, some snapped
        a = i * 40 + 10; e = v(np.cos(np.radians(a)), np.sin(np.radians(a)) * 1.08, 0); l = (.20 if i % 2 == 0 else .13) * (.35 if i in (3, 8) else 1.); p = H.p(*(e * .098 + v(0, 0, .275))); d = norm(e * .30 + v(0, 0, 1)); b.use("metalgold", 1.05); b.tube([p - d * .02, p + d * l * .5, p + d * l], [(.020, .010), (.016, .008), .002], 4, "Head", up=e, tip=True)
    b.use("metal", .9); b.tube([H.p(-.028, 0, .318), H.p(-.030, 0, .365), H.p(0, 0, .385), H.p(.030, 0, .365), H.p(.028, 0, .318)], [.011] * 5, 5, "Head", up=(0, 1, 0)); b.use("rope", 1.); b.tube([H.p(0, 0, .385), H.p(.02, -.05, .40), H.p(.03, -.13, .30), h + v(.05, -.22, .06), h + v(.05, -.25, -.28), h + v(.07, -.24, -.62)], [.012, .012, .012, .012, .012, .016], 5, lambda p: (lambda u: {"Head": 1 - u, "Chest": u})(smooth(h[2] + .2, h[2] - .15, p[2])))
    b.use("dark", .8); b.tube([H.p(-.020, .093, .046), H.p(0, .100, .045), H.p(.020, .093, .046)], [(.004, .005)] * 3, 4, "Head")
    wh = lambda p: (lambda u: {"Head": 1 - u, "Chest": u})(smooth(h[2] + .05, h[2] - .22, p[2]))
    for i in range(10): a = np.radians((150, 163, 176, 189, 202, -22, -9, 4, 17, 30)[i]); x, y = np.cos(a), np.sin(a); l = .50 + .10 * np.sin(i * 2.4); b.use("hair", g.uniform(.75, 1.05)); b.tube([H.p(x * .098, y * .10, .085), H.p(x * .112, y * .112 - .005, .0), h + v(x * .150, y * .13 - .03, -.16), h + v(x * .165, y * .14 - .05, -.16 - l * .5), h + v(x * .150, y * .13 - .06, -.16 - l)], [.016, .022, .022, .018, .002], 4, wh, tip=True)
    # coat of state, plate gone green, high broken collar
    torso(b, S, [(1.03, .026, "robe", .9), (1.12, .018, "robe", 1.), (1.24, .022, "coat", 1.1), (1.38, .028, "coat", 1.2), (1.46, .022, "coat", 1.1)], seg=16)
    torso(b, S, [(1.01, .036, "metalgold", .9), (1.035, .042, "metal", 1.), (1.06, .036, "metalgold", .9)], seg=16); b.use("glow"); b.rock(S.torso_ring(1.035, .050, angles=[90])[0], I3, (.060, .024, .075), 1, "Hips", seg=6, rings=2, jit=0)
    for s in (-1, 1):
        b.use("metalgold", 1.); b.tube(on_torso(S, [(90 - s * 6, 1.04), (90 - s * 9, 1.18), (90 - s * 16, 1.32), (90 - s * 36, 1.45)], .026), [(.010, .007)] * 4, 4, T, up=(0, 1, 0)); [(b.use("metalgold", 1.1), b.rock(on_torso(S, [(90 - s * 13, z)], .030)[0], I3, (.018, .016, .018), 1, T, seg=5, rings=1, jit=0)) for z in (1.12, 1.18, 1.24, 1.30)]
    for i in range(8): a = np.linspace(168, 372, 8)[i]; e = v(np.cos(np.radians(a)), np.sin(np.radians(a)), 0); p = on_torso(S, [(a, 1.47)], .035)[0] + v(0, 0, .02); l = (.17, .24, .28, .22, .30, .13, .25, .18)[i]; b.use("robe", 1.1 + .2 * (i % 2)); d = norm(e * .45 + v(0, 0, 1)); b.tube([p - d * .05, p + d * l * .55, p + d * l], [(.060, .012), (.052, .009), (.012, .004)], 4, T, up=e)
    for k, sd in ((1, "R"), (-1, "L")): pauldron(b, S, sd, -.065, .12, .030, .040, 112, 7, 3, "metal", 1., rim=(1.5, 1.2, .7), lift=.03, mixw=.4, flare=.03); pauldron(b, S, sd, .08, .18, .022, .030, 100, 6, 1, "metal", .9, rim=(1.5, 1.2, .7), mixw=.75)
    p = S.sh("L"); [(b.use("glow" if i == 0 else "cry", 1.), b.crystal(p + v(-.06, -.04 * i + .03, .07), d, l, .030, 5, {"Shoulder.L": .6, "UpperArm.L": .4}, seed=i)) for i, (d, l) in enumerate((((-.4, -.3, 1), .30), ((-.9, .1, .8), .22), ((-.2, -.8, .9), .26), ((-.9, -.6, .4), .16), ((.1, .2, 1), .17)))]
    for sd in "LR":
        sleeve(b, S, sd, [(.30, .012, "coat", 1.), (.37, .030, "coat", 1.1), (.43, .052, "metalgold", .9), (.435, .038, "lining", .6), (.38, .014, "lining", .4)], 12); knee(b, S, sd, .066, "metal", 1.); legging(b, S, sd, [(.42, .012, "metal", .95), (.34, .016, "metal", 1.), (.20, .012, "metal", 1.), (.10, .020, "metal", .9)], 8); b.use("metal", .85); shoe(b, S, sd, grow=.008, toe=.03)
    # split robe skirts, and a train torn into tongues that end in crystal
    for a0, a1, z1 in ((14, 48, .30), (50, 80, .24), (100, 130, .22), (132, 166, .32)): skirt(b, S, 1.02, z1, a0, a1, .034, .115, 2, 6, mat="robe", col=1.15, th=.010, rimcol=(1.9, 1.6, 1.5), point=.06)
    for r_, (a0, a1, z0, z1, gr, m_) in enumerate(((176, 364, 1.0, .18, .13, "robe"),)): skirt(b, S, z0, z1, a0, a1, .036, gr, 10, 6, mat=m_, col=.9, th=.010, hem=.03)
    for i in range(7):
        a = lerp(205, 335, i / 6); aw = 11; z1 = (.16, .07, .03, .03, .04, .08, .18)[i]; O, I_ = skirt(b, S, 1.45, z1, a - aw, a + aw, .050, .27 + .03 * np.sin(i * 2.), 2, 9, mat="coat", col=1.0 + .2 * (i % 2), th=.010, rimcol=(1.5, 1.1, 1.8), point=.05, w=cape_w(1.34, .9, .30)); q = (b.V[O[-1][1]]); wq = b.W[O[-1][1]]; b.use("glow" if i % 3 == 1 else "cry", 1.); b.crystal(q + v(0, 0, .05), (np.cos(np.radians(a)) * .3, np.sin(np.radians(a)) * .5, .25), .14 + .05 * g.uniform(), .022, 4, dict(wq), seed=i)
    def sword(b):     # a bell's clapper, drawn out into a blade
        b.use("rope", .9); n = 11; b.tube([(0, 0, -.16 + .25 * i / (n - 1)) for i in range(n)], [(.016 * (1 if i % 2 else .88), .022 * (1 if i % 2 else .9)) for i in range(n)], 6, up=(0, 1, 0)); b.use("metal", 1.); b.rock((0, 0, -.225), I3, (.092, .092, .110), 3, seg=9, rings=3, jit=0); b.use("metalgold", 1.); b.tube([(0, 0, -.185), (0, 0, -.160)], [.028, .026], 7, up=(0, 1, 0))
        b.use("metal", 1.05); b.tube([(0, -.19, .155), (0, -.13, .105), (0, 0, .095), (0, .13, .105), (0, .19, .155)], [(.012, .010), (.017, .015), (.024, .022), (.017, .015), (.012, .010)], 6, up=(1, 0, 0)); b.use("metalblade", 1.15); blade(b, [(.11, .040, .014, 0), (.20, .034, .014, 0), (.60, .031, .012, 0), (1.00, .033, .011, 0), (1.22, .042, .010, 0), (1.32, .030, .007, 0), (1.42, .003, .002, 0)], ridge=.40); b.use("glow"); [b.block((s * .0125, 0, .66), I3, (.004, .010, .86), .1, lite=True) for s in (-1, 1)]
    wield(F, "R", sword, True)
    F.finish("bosses", "osmerath", 12000, sharp=32., edge=.8, noise=.05, metal=.62, mrough=.38, sat=.6, glow=.9, scale=1.60, clips=CB.osmerath)

if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["hroda", "sallow", "azhkarat", "jorund", "vharn", "osmerath"]
    for n in a: bl.reset(); globals()[n]()
