"""Race definitions. blender --background --python tools/blender/races.py -- [race ...]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.body import *
from kw import bl, armor
from kw.hair import *

SLOTS = {"skin": dict(color="#d9a380", rough=.75), "hair": dict(color="#5a4030", rough=.8), "cloth": dict(color="#8d8271", rough=.95),
         "metal": dict(color="#8f969e", rough=.42, metal=.55), "accent": dict(color="#8a3b32", rough=.85), "glow": dict(color="#6f97a8", rough=.4, emit="#6f97a8", strength=.15)}

def human():
    S = Shape()
    def style(r, z):
        if r == "torso": return ("cloth", (.50, .46, .42)) if z < 1.0 else ("accent", .55) if z < 1.06 else ("cloth", (1.12, 1.08, 1.0)) if z < 1.43 else ("skin", 1.)
        if r == "leg": return ("cloth", (.50, .46, .42)) if z > .34 else ("cloth", (.82, .76, .66))
        if r == "foot": return "cloth", (.34, .28, .23)
        if r == "arm": return ("cloth", (1.12, 1.08, 1.0)) if z < .12 else ("skin", 1.) if z < .40 else ("cloth", (.82, .76, .66))
        return "skin", 1.
    return S, HeadShape(S), style, {}, {}

def clad(shirt=(1.12, 1.08, 1.0), pants=(.50, .46, .42), wraps=(.82, .76, .66), shoes=(.34, .28, .23), sleeve=.12, low=.34, band=("accent", .55), vest=None):
    def style(r, z):
        if r == "torso": return ("cloth", pants) if z < 1.0 else band if z < 1.06 else ("cloth", shirt) if z < (vest or 1.43) else ("skin", 1.)
        if r == "leg": return ("cloth", pants) if z > low else ("cloth", wraps) if wraps else ("skin", 1.)
        if r == "foot": return ("cloth", shoes) if shoes else ("skin", .9)
        if r == "arm": return ("cloth", shirt) if z < sleeve else ("skin", 1.) if z < .40 or not wraps else ("cloth", wraps)
        return "skin", 1.
    return style
def on_torso(S, pts, g=.002): return [S.torso_ring(z, g, angles=[a])[0] for a, z in pts]
def on_arm(S, sd, pts, g=.002): return [S.arm_ring(sd, d, *S.arm_r(d), grow=g, angles=[a if sd == "R" else 180 - a])[0] for a, d in pts]
def on_leg(S, sd, pts, g=.002): return [S.leg_ring(sd, z, g, angles=[a])[0] for a, z in pts]
VSEG = 4
def vein(b, P, r=.0045, w=None, mat="glow", col=1.): b.use(mat, col); b.tube(P, [r * .6] + [r] * (len(P) - 2) + [r * .4], VSEG, w, off=45)
def fin(b, root, tips, w, mat="accent", c0=1., th=.004, sag=.25):
    """membrane between a root polyline and ray tips, with raised rays"""
    root, tips = np.asarray(root, float), np.asarray(tips, float); n = len(root); b.use(mat, c0); N = np.cross(root[-1] - root[0], tips.mean(0) - root.mean(0)); N = norm(N)
    def fn(u, t):
        x = u * (n - 1); i = min(int(x), n - 2); f = x - i; a = lerp(root[i], root[i+1], f); e = lerp(tips[i], tips[i+1], f); k = 1 - sag * np.sin(np.pi * f); return lerp(a, e, t * k), N
    v0 = len(b.V); O, _ = b.sheet(fn, (n - 1) * 2, 2, th, w)
    for j, row in enumerate(O):
        for i in row: b.S[i] = b.S[i] * (.75, 1.0, 1.3)[j]
    for a, e in zip(root, tips): b.tube([a, lerp(a, e, .6), e], [.007, .005, .001], 4, w, tip=True)

# ---- elf: long, narrow, upright; long swept ears ---------------------------------------------------------------------
def elf():
    S = Shape(Rig(leg=1.09, arm=1.04, spine=(0, 0, .105), chest=(0, 0, .17), neck=(0, -.012, .292), head=(0, .014, .078), clav=(0, -.005, .228)), tw=.93, td=.90, armt=.80, legt=.86, hips=.88, neck=.84, shoulder=.98, hand=.93, foot=.95)
    H = HeadShape(S, k=.97, jaw=.84, wide=.95, tall=1.05, nose=.95, nosew=.8, brow=.6, cheek=.05, chin=.004, eye=1.18, browdrop=-.003, mouth=.9)
    def hair(H):
        out = []
        b = MB(); cap(b, H, FULL, .012, seed=1, top=.3)
        for k in (-1, 1): lock(b, H, [(k * .01, .07, .236), (k * .062, .105, .220), (k * .082, .080, .12), (k * .074, .075, -.06)], .018, .5, col=1.1, up=(k, .3, 0), n=7); lock(b, H, [(k * .04, .0, .235), (k * .088, .02, .16), (k * .088, -.02, .04), (k * .080, -.01, -.16)], .026, .5, col=.95, up=(k, 0, 0), n=7)
        nape(b, H, .40, 7, .031, sides=False, back=.006); b.use("metal", 1.2); b.tube([H.ring(10, .016, False, [a])[0] + v(0, 0, .012) for a in range(-105, 106, 15)], [.0035] * 15, 4, "Head"); b.use("glow", 1.); b.rock(H.p(0, .112, .172), np.eye(3), (.012, .008, .022), 1, "Head", seg=5, rings=2, jit=0); out.append(b)
        b = MB(); cap(b, H, HIGH | {8: 92, 7: 104}, .011, seed=2); b.use("accent"); b.tube([H.p(0, -.072, .215), H.p(0, -.105, .240)], [.020, .017], 6, "Head")
        for a in (-1, -.35, .35, 1): lock(b, H, [(a * .01, -.10, .238), (a * .05, -.19, .28), (a * .07, -.19, .05), (a * .05, -.16, -.16)], .024, .6, col=1. + a * .1, up=(0, 1, 0), n=7)
        out.append(b); b = MB(); cap(b, H, CROP, .012, tuft=.002, seed=3); fringe(b, H, 6, .019, .030, .03, seed=2); nape(b, H, .09, 7, .020, seed=5); out.append(b)
        b = MB(); cap(b, H, FULL, .013, seed=4, top=.4); braid(b, H, [(.0, -.10, .18), (0, -.17, .10), (0, -.12, -.16), (0, -.13, -.32)], .024, 11)
        for k in (-1, 1): braid(b, H, [(k * .02, .07, .232), (k * .080, .085, .20), (k * .088, .05, .09), (k * .080, .06, -.06)], .010, 6, seg=4)
        out.append(b); return out
    return S, H, clad(shirt=(.95, 1.05, 1.0), pants=(.42, .46, .44), wraps=(.66, .70, .62)), {"skin": dict(color="#e3bd9d"), "hair": dict(color="#c9b489"), "cloth": dict(color="#75806f"), "accent": dict(color="#3f6b5c"), "glow": dict(color="#7fc79a", emit="#4fa87c", strength=.35)}, {"ear": dict(length=.125, up=.42, back=1.05, w=.92), "hair": hair}

# ---- dwarf: a barrel on short legs, great nose and beard ---------------------------------------------------------------
def dwarf():
    S = Shape(Rig(leg=.67, arm=1.08, spine=(0, 0, .085), chest=(0, 0, .14), neck=(0, -.01, .225), head=(0, .022, .042), clav=(0, -.005, .170), hipw=1.45), tw=1.32, td=1.40, armt=1.36, legt=1.36, hips=1.24, belly=.20, hand=1.22, foot=1.22, neck=1.40, shoulder=1.22)
    H = HeadShape(S, k=1.16, jaw=1.14, wide=1.08, tall=.94, nose=1.65, nosew=1.7, brow=2.2, cheek=.05, eye=.95, browdrop=.004)
    def hair(H):
        out = []
        b = MB(); cap(b, H, FULL, .015, tuft=.003, seed=1); nape(b, H, .12, 7, .026); beard(b, H, .22, 1.15, 7, seed=2, r=.034)
        for k in (-1, 1): braid(b, H, [(k * .045, .085, .0), (k * .052, .115, -.08), (k * .045, .10, -.20)], .017, 6, w=lambda p: {"Head": 1.})
        out.append(b)
        b = MB(); b.use("hair", .9); beard(b, H, .24, 1.0, 5, seed=4, r=.034); nape(b, H, .05, 6, .022)
        lo = [b.ring(H.ring(i, .004, False, list(np.linspace(95, 265, 9))), "Head") for i in (5, 6, 7, 8)]; f0 = len(b.F); [b.bridge(lo[i], lo[i+1], closed=False) for i in range(3)]; b.orient(f0, lambda m: H.p(0, -.01, .1))
        b.use("accent"); b.tube([H.p(0, .10, -.12), H.p(0, .095, -.16)], [.030, .026], 7, "Head"); out.append(b)
        b = MB(); beard(b, H, .13, 1.1, 7, seed=6, r=.026)
        for i in range(6): t = i / 5; a = lerp(-.2, 2.3, t); c = H.p(0, .085 * np.cos(a) - .01, .13 + .11 * np.sin(a)); d = v(0, np.cos(a), np.sin(a)); b.use("hair", 1.05); b.tube([c - d * .02, c + d * .05 * H.k - v(0, .015, 0), c + d * .085 * H.k - v(0, .05, 0)], [.028, .024, .004], 5, "Head", flat=.6, up=(1, 0, 0), tip=True)
        out.append(b)
        b = MB(); cap(b, H, FULL, .015, seed=8, top=.5)
        for k in (-1, 1): braid(b, H, [(k * .05, .0, .20), (k * .105, .03, .12), (k * .095, .06, .0), (k * .085, .10, -.16)], .024, 8)
        braid(b, H, [(0, -.10, .16), (0, -.14, .05), (0, -.13, -.12)], .028, 7); out.append(b); return out
    return S, H, clad(shirt=(1.0, .92, .80), pants=(.48, .42, .38), wraps=(.55, .48, .42), low=.30), {"skin": dict(color="#d69a78"), "hair": dict(color="#a4552b"), "cloth": dict(color="#8a7157"), "accent": dict(color="#b5843c"), "glow": dict(color="#6d8fa3", emit="#6d8fa3", strength=.1)}, {"ear": dict(length=.042, up=.15, back=.5, w=1.25), "hair": hair}

# ---- stoneborn: boulder mass, huge fists, no neck, crystal seams ---------------------------------------------------------
def stoneborn():
    S = Shape(Rig(leg=.98, arm=1.22, spine=(0, 0, .10), chest=(0, .01, .16), neck=(0, .035, .235), head=(0, .035, .035), clav=(0, -.01, .205), hipw=1.35), tw=1.36, td=1.38, armt=1.50, legt=1.42, hips=1.15, hand=1.42, foot=1.32, neck=1.75, shoulder=1.45, jit=.085)
    H = HeadShape(S, k=1.06, jaw=1.22, wide=1.10, tall=.88, nose=.55, nosew=2.2, brow=3.0, cheek=.06, chin=.012, eye=.92, eyex=.034, browdrop=.0, crown=-.004)
    def facets(P, i): g = np.random.default_rng(i + 40); c = P.mean(0); return c + (P - c) * (1 + g.uniform(-.055, .05, (len(P), 1)))
    def style(r, z):
        if r == "torso": return ("cloth", (.60, .52, .44)) if z < 1.03 else ("accent", .7) if z < 1.08 else ("skin", 1.)
        if r == "leg": return ("cloth", (.60, .52, .44)) if z > .66 else ("skin", .92)
        return "skin", .95 if r == "foot" else 1.
    def extra(b, S):
        T = S.w_torso
        for a, z, d, l, rr in ((255, 1.40, (-.25, -.8, .9), .13, .030), (285, 1.42, (.3, -.8, 1.), .17, .036), (270, 1.33, (0, -1, .45), .12, .032), (232, 1.34, (-.6, -.8, .5), .09, .024), (308, 1.35, (.6, -.8, .5), .10, .024)): b.use("glow"); b.crystal(S.torso_ring(z, -.02, angles=[a])[0], d, l, rr, 5, T, seed=int(a), root=.4)
        for pts in ([(62, 1.40), (75, 1.33), (66, 1.26), (82, 1.19), (74, 1.12)], [(66, 1.26), (46, 1.23), (34, 1.17)], [(118, 1.41), (110, 1.35), (124, 1.29), (112, 1.22)], [(124, 1.29), (146, 1.27), (158, 1.21)]): vein(b, on_torso(S, pts, .003), .0075, T)
        for sd in "LR":
            vein(b, on_arm(S, sd, [(60, .10), (42, .15), (64, .20), (50, .25)], .003), .0065, S.w_arm(sd)); vein(b, on_arm(S, sd, [(80, .33), (58, .38), (82, .43), (66, .49)], .003), .0070, S.w_arm(sd))
            for d, a, sz in ((.36, 95, .10), (.44, 70, .085), (.43, 120, .08)): b.use("skin", .88); c = on_arm(S, sd, [(a, d)], .0)[0]; b.rock(c, S.rig.R[f"LowerArm.{sd}"], (sz, sz * 1.35, sz), int(d * 100) + a, S.w_arm(sd), seg=6, rings=3)
            for z, a, sz in ((.50, 80, .12), (.34, 60, .10), (.24, 110, .09)): b.use("skin", .9); b.rock(on_leg(S, sd, [(a, z)], -.01)[0], np.eye(3), (sz, sz * .8, sz * 1.25), int(z * 100), S.w_leg(sd), seg=6, rings=3)
    def hx(h, H, R):
        h.use("glow"); vein(h, [H.p(.02, .094, .20), H.p(.035, .098, .178), H.p(.056, .082, .165), H.p(.070, .052, .168)], .005, "Head"); vein(h, [H.p(-.045, .086, .075), H.p(-.060, .070, .06), H.p(-.058, .060, .04)], .0045, "Head")
        for k in (-1, 1): h.use("skin", .86); h.rock(H.p(k * .030, .094, .160), ry(k * 10), (.062, .040, .030), 3 + k, "Head", seg=6, rings=3); h.rock(H.p(k * .080, -.01, .11), np.eye(3), (.035, .06, .07), 9 + k, "Head", seg=6, rings=3)
    def hair(H):
        out = []
        b = MB(); b.use("glow"); [b.crystal(H.p(x, y, .20), (x * 6, y * 5 - .1, 1), l, r_, 5, "Head", seed=i, root=.4) for i, (x, y, l, r_) in enumerate(((0, .02, .12, .022), (.035, .0, .09, .018), (-.035, .0, .10, .018), (0, -.04, .10, .021), (.03, -.055, .07, .016), (-.03, -.055, .075, .016), (.055, -.03, .055, .013), (-.055, -.03, .05, .013)))]; out.append(b)
        b = MB(); cap(b, H, FULL, .014, tuft=.005, seed=3, col=.85); nape(b, H, .09, 8, .026, seed=2); beard(b, H, .06, 1., 6, seed=3, must=False); out.append(b)
        b = MB(); b.use("skin", .84); [b.rock(H.p(0, y, z), rx(a), (.050, .085, .045), i, "Head", seg=6, rings=3) for i, (y, z, a) in enumerate(((.055, .215, -30), (.0, .240, 0), (-.055, .225, 30), (-.095, .175, 60)))]; out.append(b)
        return out
    return S, H, style, {"skin": dict(color="#7d8285", rough=.95), "hair": dict(color="#5f7446"), "cloth": dict(color="#7a6a55"), "accent": dict(color="#8c6a3e"), "glow": dict(color="#4fd6b0", emit="#2fb892", strength=1.0)}, {"ear": None, "hair": hair, "body": extra, "head": hx, "head_kw": dict(iris=(.8, 1., .95), brows=False, lids=False, facets=facets), "sharp": {"body": 14., "head": 14., "hair": 20.}}

# ---- fenn: hunched marsh-folk, forward head, webbed hands, fins ------------------------------------------------------------
def fenn():
    S = Shape(Rig(leg=.90, arm=1.08, spine=(0, -.015, .09), chest=(0, .045, .145), neck=(0, .085, .225), head=(0, .070, .030), clav=(0, .020, .190), hipw=1.1), tw=.98, td=1.02, armt=.90, legt=.90, hips=.95, belly=.10, hand=1.30, foot=1.30, neck=1.15, shoulder=.95)
    H = HeadShape(S, k=1.04, jaw=1.10, wide=1.12, tall=.86, nose=.18, nosew=1.5, brow=.4, snout=.032, cheek=.05, eye=1.65, eyex=.047, mouth=1.6, crown=-.006)
    M = ("accent", 1.)
    def extra(b, S):
        for sd in "LR":
            k = 1 if sd == "R" else -1; w = S.w_arm(sd); ro = on_arm(S, sd, [(180, .30), (180, .36), (180, .42), (180, .48)], -.004); fin(b, ro, [p + v(k * .010, -l, .035) for p, l in zip(ro, (.03, .075, .065, .02))], w)
            wl = S.w_leg(sd); ro = on_leg(S, sd, [(-90, .42), (-90, .34), (-90, .26), (-90, .18)], -.004); fin(b, ro, [p + v(0, -l, -.02) for p, l in zip(ro, (.02, .06, .055, .02))], wl)
            R, P0 = S.rig.R[f"Hand.{sd}"], S.rig.P[f"Hand.{sd}"]; c = S.rig.P[f"Foot.{sd}"] * v(1, 1, 0); L = S.rig.leg * S.foot
            b.use("skin", .85); [b.tube([c + v(x * .6, .11 * L, .030), c + v(x * 1.3, .19 * L, .022), c + v(x * 1.7, .25 * L, .008)], [.019, .015, .004], 5, f"Foot.{sd}", tip=True) for x in (-.035, 0, .035)]
        ro = on_torso(S, [(270, 1.10), (270, 1.18), (270, 1.26), (270, 1.34), (270, 1.42)], -.004); fin(b, ro, [p + v(0, -l, .03) for p, l in zip(ro, (.02, .06, .08, .07, .03))], S.w_torso)
        for i in range(10): g = np.random.default_rng(i); b.use("accent", .9); q = on_torso(S, [(g.uniform(195, 345), g.uniform(1.12, 1.42))], -.004)[0]; b.rock(q, np.eye(3), (.028, .02, .024), i, S.w_torso, seg=5, rings=2, jit=0)
    def hx(h, H, R):
        n = len(R[0])
        for i in (2, 3, 4, 5):
            for j in (0, 1, 2, 3, n-1, n-2, n-3): h.S[R[i][j]] = h.S[R[i][j]] * [1.12, 1.10, .95]
        for k in (-1, 1): h.use("skin", .30); h.rock(H.p(k * .010, .126, .080), np.eye(3), (.006, .006, .006), 1, "Head", seg=4, rings=1, jit=0); h.use("skin", .92); h.tube([H.p(k * .030, .100, .150), H.p(k * .052, .094, .158), H.p(k * .074, .066, .146)], [.008, .013, .006], 5, "Head")
    side = lambda b, H, s=1., mat="hair": [fin(b, [H.p(k * .080, .0, .14), H.p(k * .084, -.015, .11), H.p(k * .082, -.02, .08), H.p(k * .075, -.015, .05)], [H.p(k * (.08 + .075 * s), -.06 * s, .22), H.p(k * (.08 + .100 * s), -.085 * s, .13), H.p(k * (.08 + .080 * s), -.085 * s, .055), H.p(k * (.08 + .035 * s), -.055 * s, .0)], "Head", mat) for k in (-1, 1)]
    def crest(b, H, hts, w=None, mat="hair"): a = np.linspace(.75, 3.0, len(hts)); ro = [H.p(0, .088 * np.cos(x) - .006, .13 + .095 * np.sin(x)) for x in a]; fin(b, ro, [H.p(0, .088 * np.cos(x) - .006 + l * np.cos(x + .45), .13 + .095 * np.sin(x) + l * np.sin(x + .45)) for x, l in zip(a, hts)], "Head", mat)
    def hair(H):
        out = []
        b = MB(); side(b, H); crest(b, H, (.03, .08, .12, .13, .11, .07, .03)); out.append(b)
        b = MB(); side(b, H, 1.35); crest(b, H, (.015, .03, .035, .03, .02)); out.append(b)
        b = MB(); side(b, H, .7)
        for k in (-1, 1):
            for x, y, z, l, r_ in ((.02, -.06, .20, .24, .020), (.05, -.06, .17, .22, .018), (.070, -.04, .13, .20, .017)): b.use("hair", 1.); p = bez(H.p(k * x, y, z), H.p(k * x * 1.6, y - .08, z + .02), H.p(k * x * 1.5, y - .09, z - l * .6), H.p(k * x * 1.3, y - .06, z - l), n=6); b.tube(p, [r_, r_, r_ * .85, r_ * .7, r_ * .5, .002], 5, w_hair(H), tip=True)
            b.use("hair", .9); b.tube(bez(H.p(k * .045, .118, .052), H.p(k * .08, .14, .03), H.p(k * .075, .12, -.05), n=5), [.006, .005, .004, .003, .001], 4, "Head", tip=True)
        out.append(b); return out
    def style(r, z):
        if r == "torso": return ("cloth", (.62, .58, .48)) if z < 1.02 else ("accent", .5) if z < 1.06 else ("skin", (1.05, 1.06, .96))
        if r == "leg": return ("cloth", (.62, .58, .48)) if z > .50 else ("skin", .95)
        if r == "foot": return "skin", .85
        return "skin", .95
    return S, H, style, {"skin": dict(color="#6f9a86", rough=.55), "hair": dict(color="#c9803f", rough=.6), "cloth": dict(color="#80785c"), "accent": dict(color="#c9803f", rough=.6), "glow": dict(color="#e8c65a", emit="#d9a836", strength=.5)}, {"ear": None, "hair": hair, "body": extra, "head": hx, "head_kw": dict(iris=(1., .9, .6), brows=False)}

# ---- ashkin: horned, lean, ember veins ---------------------------------------------------------------------------------
def ashkin():
    S = Shape(Rig(leg=1.04, arm=1.05, chest=(0, 0, .165), neck=(0, -.005, .29), head=(0, .020, .075)), tw=1.04, td=1.0, armt=1.0, legt=.98, hips=.93, hand=1.08, foot=1.0, neck=1.05, shoulder=1.05)
    H = HeadShape(S, k=1.0, jaw=.98, wide=.98, tall=1.05, nose=1.05, nosew=1.1, brow=1.9, cheek=.06, chin=.014, eye=1.05, browdrop=.005)
    def extra(b, S):
        T = S.w_torso
        for pts in ([(58, 1.42), (64, 1.36), (54, 1.31), (70, 1.25)], [(122, 1.42), (116, 1.36), (126, 1.31), (110, 1.25)], [(54, 1.31), (36, 1.28)], [(126, 1.31), (144, 1.28)]): vein(b, on_torso(S, pts), .0045, T)
        for sd in "LR":
            vein(b, on_arm(S, sd, [(70, .13), (50, .18), (66, .24), (54, .30), (70, .36), (52, .42), (64, .49)]), .0042, S.w_arm(sd)); vein(b, on_arm(S, sd, [(66, .24), (95, .28), (84, .34)]), .0036, S.w_arm(sd))
            R, P0 = S.rig.R[f"Hand.{sd}"], S.rig.P[f"Hand.{sd}"]; k = 1 if sd == "R" else -1; b.use("hair", .5); [b.tube([P0 + R @ v(-k * .050, .100, z), P0 + R @ v(-k * .045, .078, z)], [.008, .002], 4, f"Hand.{sd}", tip=True) for z in (.03, .01, -.01, -.029)]
    def horn(h, H, pts, r):
        for k in (-1, 1):
            p = bez(*[H.p(k * x, y, z) for x, y, z in pts], n=9); h.use("hair", .42); v0 = len(h.V); h.tube(p, [r * (1 - i / 8) ** .8 * (1.08 if i % 2 else .95) + .0015 for i in range(9)], 6, "Head", tip=True)
            for i in range(v0, len(h.V)): h.S[i] = h.S[i] * lerp(.8, 1.9, (i - v0) / (len(h.V) - v0))
            h.use("glow"); h.tube([p[0] + (p[1] - p[0]) * .30, p[0] + (p[1] - p[0]) * .52], [r * 1.10, r * 1.07], 6, "Head")
    def hx(h, H, R):
        horn(h, H, [(.045, .050, .200), (.105, .060, .255), (.130, -.06, .270), (.095, -.150, .235), (.105, -.185, .310)], .021)
        for k in (-1, 1): vein(h, [H.p(k * .052, .078, .112), H.p(k * .060, .064, .085), H.p(k * .050, .074, .060)], .003, "Head"); h.use("hair", .42); h.tube([H.p(k * .012, .098, .004), H.p(k * .016, .118, -.014)], [.007, .001], 4, "Head", tip=True)
    def hair(H):
        out = []; g = np.random.default_rng(4)
        b = MB(); cap(b, H, CROP, .010, tuft=.002, seed=1)
        for i in range(13): a = g.uniform(-1, 1); t = i / 12; x = a * .055; y = lerp(.07, -.09, t); z = .225 - abs(a) * .03 - max(0, -y - .05) * .9; lock(b, H, [(x, y, z - .01), (x * 1.1, y - .02, z + .04), (x * 1.25, y - .085, z + .045)], .021, .6, col=g.uniform(.9, 1.15), w="Head", n=4)
        out.append(b); b = MB(); cap(b, H, FULL, .013, seed=2, top=.3); nape(b, H, .26, 8, .028, seed=3, sides=True, back=.01); out.append(b)
        b = MB(); b.use("glow"); ro = [(0, .07, .222), (0, .03, .238), (0, -.01, .240), (0, -.05, .228), (0, -.085, .200)]; [b.tube([H.p(*p), H.p(p[0], p[1] - .02, p[2] + .03), H.p(p[0], p[1] - .06, p[2] + .05 + .02 * (i % 2))], [.013, .012, .001], 5, "Head", tip=True) for i, p in enumerate(ro)]; out.append(b)
        b = MB(); cap(b, H, CROP, .011, seed=5); beard(b, H, .045, .9, 5, seed=2, r=.017); braid(b, H, [(0, -.10, .18), (0, -.17, .12), (0, -.12, -.12)], .021, 8); out.append(b); return out
    return S, H, clad(shirt=(.62, .56, .54), pants=(.40, .36, .36), wraps=(.55, .48, .46), shoes=(.30, .26, .26), sleeve=-1, vest=1.24), {"skin": dict(color="#8a5148", rough=.8), "hair": dict(color="#c9c2bb"), "cloth": dict(color="#7d6a66"), "accent": dict(color="#b2622e"), "glow": dict(color="#ff8a35", emit="#ff5a14", strength=1.3)}, {"ear": dict(length=.07, up=.2, back=.8, w=.9), "hair": hair, "body": extra, "head": hx, "head_kw": dict(iris=(1., .85, .6))}

RACES = {"human": human, "elf": elf, "dwarf": dwarf, "stoneborn": stoneborn, "fenn": fenn, "ashkin": ashkin}
def build(name):
    bl.reset(); S, H, style, slots, ext = RACES[name](); arm = bl.armature(bl.rig_bones(S.rig)); defs = {k: {**d, **slots.get(k, {})} for k, d in SLOTS.items()}
    b = body(S, style); hk = (ext or {}).get("head_kw", {}); h, R = head(H, **hk)
    for sd in "LR":
        if (ext or {}).get("ear", 1) is not None: ear(h, H, sd, **(ext or {}).get("ear", {}))
    if ext and "body" in ext: ext["body"](b, S)
    if ext and "head" in ext: ext["head"](h, H, R)
    b.paint([h], ground=True, grad=(0, .5, .8)); h.paint([b], dist=.12, ao=.6, edge=.3, noise=.01); parts = {"body": b, "head": h}
    for i, m in enumerate((ext or {}).get("hair", human_hair)(H)): parts[f"hair_{i}"] = m.paint([h], dist=.08, ao=.7, edge=.5, noise=.05)
    for n, f in armor.SETS.items(): parts[f"armor_{n}"] = f(S).paint([b], dist=.2, ao=.75, edge=.9, noise=.03, ground=True, grad=(0, .5, .85))
    for n, m in parts.items(): m.build(n, defs, arm, sharp=(ext or {}).get("sharp", {}).get(n.split("_")[0], 38.))
    t = {n: m.tris() for n, m in parts.items()}; worst = t["body"] + t["head"] + max([x for n, x in t.items() if n[0:4] == "hair"] + [0]) + max(x for n, x in t.items() if n[0:5] == "armor")
    print(name, t, "worst case", worst); assert worst <= 9000
    p = f"{bl.ASSETS}/characters/{name}.glb"; bl.export(p); bl.write_import(p)
if __name__ == "__main__":
    for r in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else RACES): build(r)
