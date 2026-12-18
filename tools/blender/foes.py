"""Humanoid enemies on the shared skeleton. blender -b --python tools/blender/foes.py -- [name ...]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.foe import *
I3 = np.eye(3)

# ==== Gloamwood ====================================================================================================
def rootbound():
    S = Shape(Rig(leg=1.03, arm=1.20, spine=(0, -.01, .095), chest=(0, .02, .16), neck=(0, .045, .25), head=(0, .060, .050), clav=(0, .0, .215), hipw=1.1), tw=1.02, td=.95, armt=.92, legt=.96, hips=.84, hand=1.22, foot=1.2, neck=1.1, shoulder=1.05, jit=.12); S.claws = True; S.fist = .75; S.shoes = False
    def style(r, z):
        if r == "torso": return "bark", (.80 if z < 1.05 else 1.0 if z < 1.3 else .9)
        return "bark", {"leg": .85 if z > .3 else .65, "arm": .95 if z < .3 else .75, "hand": .62, "foot": .58}[r]
    F = Foe(S, {"bark": "#8a6b4c", "moss": "#75893c", "pale": "#b9996c", "glow": "#ffae3a", "dark": "#33261d"}, style=style, seed=3); b, g, T = F.b, F.g, S.w_torso
    # split chest with an amber heart burning behind ribs of root
    c = S.torso_ring(1.30, -.012, angles=[90])[0]; b.use("glow"); b.rock(c + v(0, .004, 0), I3, (.085, .05, .17), 2, T, seg=6, rings=3, jit=.2)
    for s in (-1, 1):
        for z0, dz, a1 in ((1.40, -.035, 88), (1.345, -.02, 92), (1.285, .0, 86), (1.225, .02, 91)): ridge(b, on_torso(S, [(90 - s * 62, z0), (90 - s * 38, z0 + .012), (90 - s * 18, z0 + dz * .3), (a1, z0 + dz)], .012), .017, T, "pale", .85)
        ridge(b, on_torso(S, [(90 - s * 50, 1.44), (90 - s * 42, 1.30), (90 - s * 48, 1.16), (90 - s * 30, 1.04), (90 - s * 45, .93)], .008), .020, T, col=.8)
        ridge(b, on_torso(S, [(270 + s * 50, 1.44), (270 + s * 30, 1.28), (270 + s * 42, 1.12), (270 + s * 25, .96)], .006), .024, T, col=.75)
    for sd in "LR":
        k = 1 if sd == "R" else -1; w, wl = S.w_arm(sd), S.w_leg(sd)
        for a0, da, cc in ((60, 70, .8), (150, -60, 1.1), (250, 50, .7)): ridge(b, on_arm(S, sd, [(a0 + da * t + 12 * np.sin(t * 9), .02 + .50 * t) for t in np.linspace(0, 1, 5)], .004), .013, w, "pale" if cc > 1 else "bark", cc)
        for a0, da, cc in ((70, 60, .75), (200, -50, 1.)): ridge(b, on_leg(S, sd, [(a0 + da * t + 10 * np.sin(t * 8), .80 - .72 * t) for t in np.linspace(0, 1, 5)], .004), .017, wl, "pale" if cc == 1. else "bark", cc)
        q = S.rig.P[f"Foot.{sd}"] * v(1, 1, 0)      # root toes
        b.use('bark', .62); b.rock(q + v(0, .03, .05), I3, (.12, .20, .12), 7, f"Foot.{sd}", seg=6, rings=2)
        for x, y, l in ((-.05, .10, .13), (.0, .13, .15), (.055, .10, .13), (k * .07, -.02, .10), (0, -.07, .11)): d = norm(v(x * 1.4, y, 0)); b.use("bark", .6); b.tube([q + v(x * .5, y * .4, .05), q + v(x, y, .03) + d * l * .5, q + v(x, y, .006) + d * l + v(g.uniform(-.03, .03), 0, 0)], [.026, .018, .003], 4, f"Foot.{sd}", tip=True)
        p = S.sh(sd); big = sd == "R"; b.use("bark", .75); b.rock(p + v(k * .02, -.005, .035), rz(20 * k) @ ry(k * 25), (.21, .20, .13) if big else (.16, .17, .11), 5, {f"Shoulder.{sd}": .6, f"UpperArm.{sd}": .4}, seg=7, rings=3)
        ws = {f"Shoulder.{sd}": .8, f"UpperArm.{sd}": .2}
        for i in range(3 if big else 1): twig(b, p + v(k * .03, -.04 + .04 * i, .08), (k * .5, -.5 + .3 * i, 1), .30 - .05 * i, .020, ws, g, 1, col=.7)
        for i in range(4): leaf(b, p + v(k * (.0 + .025 * i), .08 - .05 * i, .085), (k * .6, .5 - .35 * i, -.3), .13, .032, ws, col=g.uniform(.8, 1.2))
    for a, z in ((255, 1.42), (290, 1.40), (272, 1.44), (310, 1.43), (235, 1.43)): leaf(b, on_torso(S, [(a, z)], .0)[0], (np.cos(np.radians(a)), -.8, -.7), .20, .045, T, col=g.uniform(.7, 1.15))
    for i in range(5): leaf(b, on_torso(S, [(205 + 33 * i, 1.02)], .0)[0], (np.cos(np.radians(205 + 33 * i)) * .3, -.25, -1), .26, .05, S.w_skirt(), col=g.uniform(.6, .9))
    for a, z, l in ((250, 1.36, .24), (288, 1.30, .18)): twig(b, on_torso(S, [(a, z)])[0], (np.cos(np.radians(a)), -1, .9), l, .019, T, g, 1, col=.7)
    # head: a split stump with a deep cowl of bark, two embers, a crown of dead branches
    h = S.rig.P["Head"]; W = "Head"; b.use("bark", .95); n = 9
    rs = [(-.045, .052, .050, .01), (.0, .066, .075, .022), (.055, .080, .088, .02), (.115, .086, .085, .010), (.165, .080, .078, .0), (.205, .062, .062, -.008)]; r2 = []
    for i, (z, rx_, ry_, y) in enumerate(rs): r2.append(superring(h + v(0, y, z), v(1,0,0), v(0,1,0), rx_, ry_, None, 2.4, np.arange(n) * 360. / n + 10) + g.uniform(-.006, .006, (n, 3)))
    b.loft(r2, W)
    b.use("dark", .5); [b.rock(h + v(s * .034, .098, .105), rz(-s * 15), (.048, .035, .040), 3, W, seg=6, rings=2, jit=.1) for s in (-1, 1)]; b.rock(h + v(.004, .094, .022), I3, (.055, .035, .042), 4, W, seg=6, rings=2, jit=.2)
    b.use("glow"); [b.rock(h + v(s * .034, .112, .104), rz(-s * 15) @ ry(-s * 18), (.024, .016, .016), 3, W, seg=5, rings=2, jit=0) for s in (-1, 1)]
    for s in (-1, 1): ridge(b, [h + v(s * .004, .112, .115), h + v(s * .030, .118, .134), h + v(s * .070, .085, .150), h + v(s * .085, .03, .155)], .017, W, "bark", .7); ridge(b, [h + v(s * .060, .085, .135), h + v(s * .062, .090, .06), h + v(s * .045, .092, .0), h + v(s * .038, .080, -.07)], .014, W, "pale", .9)
    ridge(b, [h + v(0, .108, .14), h + v(.004, .122, .09), h + v(0, .112, .055)], .013, W, "pale", .9)
    for i in range(5): s = (i - 2) * 1.5; twig(b, h + v(s * .022, -.02 - .015 * abs(s), .19), (s * .30, -.15 + .12 * (i % 2), 1), .26 - .025 * abs(s), .016, W, g, 1, col=.65)
    for i in range(5): s = i - 2; leaf(b, h + v(s * .035, -.07, .15 - abs(s) * .02), (s * .25, -.5, -1), .20, .035, {"Head": .6, "Neck": .4}, col=g.uniform(.7, 1.1))
    for s in (-1, 0, 1): leaf(b, h + v(s * .028, .075, -.015), (s * .1, .15, -1), .13 - .03 * abs(s), .018, W, col=.8)
    F.finish("enemies", "rootbound", 4000, sharp=26., edge=.75, noise=.09)

def cowl(b, S, H, mat="cloth", col=1., drop=.0):
    """raised hood with a deep brow and a mantle over the shoulders"""
    n = 11; A = np.linspace(-128, 128, n); W = lambda p: {"Head": 1 - .75 * smooth(H.o[2] + .02, H.o[2] - .05, p[2]), "Neck": .75 * smooth(H.o[2] + .02, H.o[2] - .05, p[2])}
    rows = []   # each row sweeps from left cheek over the crown to right cheek; rows go brow -> nape
    for y, r, z0, fl in ((.150, .104, .112, 1.10), (.095, .126, .118, 1.), (.02, .134, .118, 1.), (-.065, .128, .118, .97), (-.135, .094, .110, .9), (-.195, .045, .120, .9)):
        rows.append([H.p(np.sin(np.radians(a)) * r * (.92 if abs(a) < 95 else .80), y - .035 * (abs(a) / 128) ** 2 * (y > .05), z0 + np.cos(np.radians(a)) * r * 1.22) for a in A])
    b.use(mat, col); O = [b.ring(q, W) for q in rows]; f0 = len(b.F); [b.bridge(O[i], O[i+1], closed=False) for i in range(len(O) - 1)]; b.cap(O[-1], peak=H.p(0, -.225, .105)); b.orient(f0, lambda m: H.p(0, .0, .11))
    inn = [b.ring([H.o + (p - H.o) * .97 + v(0, -.012, 0) for p in q], W, .35) for q in rows[:3]]; f0 = len(b.F); [b.bridge(inn[i], inn[i+1], closed=False) for i in range(2)]; b.orient(f0, lambda m: m + (m - H.p(0, .0, .11))); b.bridge(inn[0], O[0], closed=False)
    f0 = len(b.F); a = ang(14, 0); Rr = []
    for z, gr, dz, sdx in ((1.585, .052, .022, 0), (1.50, .050, .0, .02), (1.435, .050, -.005, .075), (1.365, .060, -.02, .095)): p = S.torso_ring(z, gr, seg=14); side = np.abs(np.cos(a)) ** 1.5; p = p + np.stack([np.cos(a) * side * sdx * S.rig.arm, 0 * a, dz + .016 * np.cos(a * 5) * (z < 1.4) + side * (z < 1.46) * .035], 1); Rr.append(b.ring(p, S.w_torso))
    [b.bridge(Rr[i], Rr[i+1]) for i in range(3)]; b.orient(f0, lambda m: v(0, 0, S.at(1.4)[0][2]))
def brigand():
    S = Shape(Rig(leg=1.0, arm=1.0), armt=1.04, tw=1.02); H = HeadShape(S, jaw=1.05, nose=1.1, brow=1.3)
    st = clad(shirt=(.95, .92, .85), pants=(.50, .46, .42), wraps=(.70, .62, .54), shoes=(.36, .30, .26), sleeve=.27, low=.36)
    F = Foe(S, {"skin": "#b08468", "hair": "#2c241f", "cloth": "#a8967a", "hood": "#66755a", "accent": "#9c4f34", "leather": "#8a6242", "metal": "#9a9c9e", "glow": "#cfe6a0"}, H, st, dict(iris=(1, 1, 1)), seed=5); b, g, T = F.b, F.g, S.w_torso
    torso(b, S, [(1.04, .020, "leather", .9), (1.16, .017, "leather", 1.), (1.28, .019, "leather", 1.), (1.40, .020, "leather", 1.05)], seg=14); belt(b, S, 1.035, .05, .034, mat="accent", col=.7)
    for i, (z, a) in enumerate(((1.34, 50), (1.34, 130), (1.24, 60), (1.24, 120), (1.14, 70), (1.14, 110))): b.use("metal", .85); b.rock(on_torso(S, [(a, z)], .022)[0], I3, (.024, .014, .024), i, T, seg=5, rings=1, jit=0)
    skirt(b, S, 1.02, .66, 14, 80, .030, .060, 3, 3, mat="leather", col=.85); skirt(b, S, 1.02, .62, 100, 166, .030, .060, 3, 3, mat="leather", col=.85); skirt(b, S, 1.02, .56, 190, 350, .032, .075, 6, 3, mat="hood", col=.75, hem=.015)
    cowl(b, S, H, "hood", 1.)
    f0 = len(b.F); m = [b.ring([H.p(x * 1.0, y, z) for x, y, z in r], "Head") for r in ([(-.078, .03, .085), (-.045, .092, .088), (0, .118, .094), (.045, .092, .088), (.078, .03, .085)], [(-.070, .03, .035), (-.045, .090, .035), (0, .108, .035), (.045, .090, .035), (.070, .03, .035)], [(-.05, .03, -.015), (-.030, .084, -.018), (0, .100, -.03), (.030, .084, -.018), (.05, .03, -.015)])]   # scarf over nose and mouth
    b.use("accent", 1.); [b.bridge(m[i], m[i+1], closed=False) for i in range(2)]; b.orient(f0, normal=v(0, 1, 0))
    pauldron(b, S, "L", -.055, .130, .026, .034, 112, 6, 3, "metal", .85, rim=1.15, lift=.016, mixw=.4, flare=.016); pauldron(b, S, "R", .0, .120, .018, .022, 95, 5, 2, "leather", .8, rim=.6, mixw=.6)
    for sd in "LR": sleeve(b, S, sd, [(.325, .012, "leather", .8), (.42, .013, "leather", .9), (.50, .018, "leather", .8)], 8); knee(b, S, sd, .058, "leather", .9)
    strap(b, S, 140, 1.43, 30, 1.06, g=.030, mat="accent", col=.75, n=6); b.use("metal", .8); p = on_torso(S, [(200, 1.0)], .05)[0]; b.tube([p + v(0, .10, .09), p, p + v(0, -.18, -.16)], [(.012, .02), (.012, .020), .003], 4, "Hips", tip=True); b.use("accent", .6); b.tube([p + v(0, .10, .09), p + v(0, .17, .145)], [.014, .012], 5, "Hips")
    for k in (-1, 1): b.use("glow"); b.rock(H.p(k * H.eyex, .092, .131), I3, (.018, .010, .010), 1, "Head", seg=5, rings=1, jit=0)
    F.finish("enemies", "brigand", 4000)

# ==== Mirefen ======================================================================================================
def drowned():
    S = Shape(Rig(leg=.97, arm=1.10, spine=(0, -.015, .095), chest=(0, .03, .155), neck=(0, .06, .24), head=(0, .055, .05), clav=(0, .01, .205)), tw=1.12, td=1.12, armt=1.02, legt=1.0, hips=1.05, belly=.34, hand=1.18, foot=1.1, neck=1.05, shoulder=1.05); S.claws = True; S.fist = .7
    H = HeadShape(S, k=1.06, jaw=1.12, wide=1.04, tall=1.04, nose=.45, nosew=1.2, brow=.7, cheek=-.04, chin=.0, eye=1.15, mouth=2.5)
    g = np.random.default_rng(2)
    def style(r, z):
        if r == "torso": return ("rag", .75) if z < 1.04 else ("skin", (1.0, 1.0, .96)) if z < 1.2 else ("rag", 1.0) if z < 1.40 else ("skin", .95)
        if r == "leg": return ("rag", .7) if z > .42 else ("skin", .75)
        if r == "arm": return ("skin", .95 - .35 * smooth(.2, .5, z))
        return "skin", .55
    F = Foe(S, {"skin": "#93a893", "hair": "#33402f", "rag": "#868c79", "kelp": "#4c6238", "rope": "#9c8a63", "shell": "#b9b6a4", "metal": "#6f5a48", "glow": "#bfe8d2", "dark": "#1c2320"}, H, style, dict(iris=(1, 1, 1), brows=False, lids=False), seed=4); b, g, T = F.b, F.g, S.w_torso
    for k in (-1, 1): b.use("glow"); b.rock(H.p(k * H.eyex * 1.04, .0905, .131), I3, (.030, .014, .020), 1, "Head", seg=6, rings=2, jit=0); b.use("dark", .8); b.rock(H.p(k * H.eyex * 1.04, .082, .131), I3, (.048, .020, .038), 1, "Head", seg=6, rings=2, jit=.1)
    b.use("dark", .6); b.rock(H.p(0, .083, .030), I3, (.062, .030, .050), 3, "Head", seg=7, rings=2, jit=.1)
    for i in range(4): s = i - 1.5; b.use("shell", .9); b.tube([H.p(s * .011, .100 - abs(s) * .004, .052), H.p(s * .011, .101 - abs(s) * .004, .036)], [.005, .001], 3, "Head", tip=True)
    for k in (-1, 1):
        for x, y, z, l in ((.030, .07, .205, .20), (.062, .05, .19, .24), (.078, .0, .18, .27), (.070, -.05, .17, .28), (.030, -.085, .18, .28)): p = H.p(k * x, y, z); b.use("hair", g.uniform(.8, 1.3)); b.tube(bez(H.p(k * x * .4, y * .5, .235), p, p + v(k * .012, (y > .03) * .01, -l * .5), p + v(k * .0, .02 * (y > 0), -l), n=5), [.012, .020, .017, .012, .002], 3, w_hair(H), up=(k, 0, 0), tip=True)
    for i in range(4): b.use("shell", g.uniform(.7, 1.1)); p = on_torso(S, [(g.uniform(200, 250), g.uniform(1.15, 1.40))], -.005)[0]; b.rock(p, I3, (.04, .035, .04), i, T, seg=5, rings=2)
    for d, a in ((.07, 95), (.12, 65), (.38, 90)): b.use("shell", g.uniform(.7, 1.1)); b.rock(on_arm(S, "L", [(a, d)], -.004)[0], I3, (.038, .034, .032), int(a), S.w_arm("L"), seg=5, rings=2)
    for z0, a in ((1.10, 0), (1.145, 60)): b.use("rope", .9); P = S.torso_ring(z0, .016, angles=np.linspace(a, a + 360, 13)); P[:, 2] += np.linspace(0, .045, 13); b.tube(P, .013, 3, T)
    b.use("rope", .8); p = on_torso(S, [(60, 1.10)], .02)[0]; b.tube([p, p + v(.02, .04, -.16), p + v(.03, .03, -.40), p + v(.02, .02, -.55)], [.013, .012, .011, .006], 4, S.w_skirt())
    for a, l, c in ((15, .36, .8), (55, .30, 1.0), (100, .40, .75), (150, .30, .95), (200, .42, .8), (245, .50, 1.), (290, .40, .7), (335, .46, .9)): skirt(b, S, 1.02, .98 - l, a, a + 34, .014, .055, 2, 2, mat="rag", col=c * .8, th=.005, hem=.02, point=.05)
    for sd, n in (("L", 4), ("R", 3)):
        k = 1 if sd == "R" else -1
        for i in range(n): p = S.sh(sd) + v(k * (.0 + .02 * i), .05 - .05 * i, .055); b.use("kelp", g.uniform(.7, 1.2)); b.tube([p, p + v(k * .05, .0, -.06), p + v(k * .075, 0, -.20), p + v(k * .06, 0, -.36 - .05 * i)], [(.020, .006), (.026, .006), (.020, .005), .002], 3, {f"Shoulder.{sd}": .6, f"UpperArm.{sd}": .4}, up=(0, 1, 0), tip=True)
    for a in (240, 270, 302): p = on_torso(S, [(a, 1.43)], .01)[0]; b.use("kelp", g.uniform(.7, 1.2)); b.tube([p + v(0, .04, .03), p + v(0, -.03, -.08), p + v(0, -.045, -.30), p + v(0, -.03, -.50)], [(.026, .006), (.034, .006), (.026, .005), .002], 3, T, up=(1, 0, 0), tip=True)
    b.use("metal", .9); q = S.rig.P["LowerLeg.R"] * v(1, 1, 0); L = S.rig.leg; P = S.leg_ring("R", .14, .014, angles=np.linspace(0, 360, 9)); b.tube(P, .016, 3, S.w_leg("R"))
    F.finish("enemies", "drowned", 4000, rough=.65, edge=.5, noise=.07)

# ==== Saltbone =====================================================================================================
def reaver():
    S = Shape(Rig(leg=1.04, arm=1.06), tw=.98, td=.95, armt=.94, legt=.92, hips=.92, shoulder=1.0); H = HeadShape(S, jaw=.95, nose=1.1, brow=1.4)
    st = clad(shirt=(.95, .92, .86), pants=(.80, .74, .66), wraps=(.95, .88, .76), shoes=(.42, .33, .26), sleeve=-1, low=.45, band=("sash", .8), vest=1.30)
    F = Foe(S, {"skin": "#9a6b4a", "hair": "#2a211c", "cloth": "#ab9772", "sash": "#93392b", "bone": "#c4b99f", "leather": "#6d4a33", "metal": "#c09a55", "glow": "#ffd27a"}, H, st, dict(iris=(1, 1, 1), brows=True), seed=6); b, g, T = F.b, F.g, S.w_torso
    b.use("cloth", 1.); n = 12      # turban: overlapping coils, veil and tail
    for i, (z, r, tilt) in enumerate(((.140, .100, 12), (.172, .104, -4), (.207, .092, 12), (.232, .070, -8))):
        P = [H.p(np.sin(a) * r * .92, np.cos(a) * r * 1.08 - .012, z + np.cos(a) * np.sin(np.radians(tilt)) * r - .030 * (.5 - .5 * np.cos(a)) * (i < 2)) for a in ang(n)]; b.use("cloth", (1.0, .86, 1.05, .9)[i]); b.tube(P + [P[0]], [(.036, .026)] * (n + 1), 4, "Head", up=(0, 0, 1), cap0=False, cap1=False)
    b.use("cloth", .9); b.rock(H.p(0, -.014, .195), I3, (.205, .235, .165), 2, "Head", seg=10, rings=3, jit=.03); b.use("glow"); b.rock(H.p(0, .100, .192), I3, (.030, .02, .036), 1, "Head", seg=6, rings=2, jit=0)
    f0 = len(b.F); m = [b.ring([H.p(x, y, z) for x, y, z in r], w) for r, w in (([(-.088, -.02, .10), (-.066, .075, .096), (0, .124, .100), (.066, .075, .096), (.088, -.02, .10)], "Head"), ([(-.084, -.02, .03), (-.060, .075, .03), (0, .112, .03), (.060, .075, .03), (.084, -.02, .03)], "Head"), ([(-.10, .0, -.06), (-.068, .080, -.07), (0, .115, -.10), (.068, .080, -.07), (.10, .0, -.06)], {"Head": .5, "Neck": .5}))]
    b.use("sash", 1.); [b.bridge(m[i], m[i+1], closed=False) for i in range(2)]; b.orient(f0, normal=v(0, 1, 0))
    for k, l in ((-1, .42), (1, .30)): p = H.p(k * .03, -.11, .15); b.use("sash", .95); b.tube([p, p + v(k * .02, -.05, -.06), p + v(k * .03, -.07, -l * .6), p + v(k * .03, -.05, -l)], [(.018, .010), (.030, .007), (.036, .006), (.030, .004)], 4, w_hair(H), up=(1, 0, 0))
    torso(b, S, [(1.06, .018, "cloth", 1.), (1.20, .014, "cloth", 1.), (1.34, .018, "cloth", .95), (1.44, .024, "cloth", .9)], seg=14)
    for a0, a1 in ((150, 30), (30, 150)): strap(b, S, a0, 1.44, a1, 1.08, g=.026, wd=.034, n=6, mat="leather", col=.9)
    for z in (1.045, 1.085): P = S.torso_ring(z, .028, angles=np.linspace(0, 360, 13)); b.use("sash", 1.0 if z > 1.06 else .8); b.tube(P, [(.028, .014)] * 13, 4, T, off=45, up=(0, 0, 1))
    for a0, a1, z1, c, mt in ((20, 78, .50, 1., "cloth"), (102, 160, .50, .95, "cloth"), (196, 265, .40, .9, "cloth"), (275, 344, .40, .95, "cloth"), (80, 100, .62, 1., "sash")): skirt(b, S, 1.04, z1, a0, a1, .026, .085 if mt == "cloth" else .05, 3, 3, mat=mt, col=c, hem=.012, rimcol=.7, th=.006)
    for sd in "LR":
        k = 1 if sd == "R" else -1; b.use("leather", 1.); sleeve(b, S, sd, [(.31, .012, "leather", 1.), (.49, .016, "leather", .9)], 8); P = [S.arm_ring(sd, d, *S.arm_r(d), grow=.018, angles=[a])[0] for d, a in ((.32, 0), (.36, 120), (.40, 240), (.44, 360), (.48, 480))]; [knee(b, S, sd, .055, "bone", .95)]
    sh = S.sh("L"); w = {"Shoulder.L": .65, "UpperArm.L": .35}      # shoulder of salt-bleached rib
    for i in range(4): a = .25 + i * .5; c0 = sh + v(.06, .10 - .055 * i, .03); b.use("bone", 1. - .06 * i); b.tube(bez(c0, c0 + v(-.04, 0, .10), c0 + v(-.18, -.01, .10), c0 + v(-.26 + .02 * i, -.02, -.02), n=5), [.020, .022, .020, .014, .002], 5, w, tip=True)
    for i in range(5): c = on_torso(S, [(70 + i * 10, 1.375 - .012 * abs(i - 2))], .028)[0]; b.use("bone", 1.); b.tube([c, c + v((i - 2) * .006, .012, -.05 - .015 * (2 - abs(i - 2)))], [.009, .001], 4, T, tip=True)
    skirt(b, S, 1.46, .86, 205, 335, .034, .10, 5, 4, mat="sash", col=.85, hem=.02, rimcol=.6, w=lambda p: (lambda t: {"Chest": 1 - t, "Spine": t * (1 - t * .6), "Hips": t * t * .6})(smooth(1.36, .95, p[2])))
    for k in (-1, 1): b.use("glow"); b.rock(H.p(k * H.eyex, .091, .131), I3, (.017, .010, .009), 1, "Head", seg=5, rings=1, jit=0)
    F.finish("enemies", "reaver", 4000, noise=.04)

def sentinel():
    S = Shape(Rig(leg=1.10, arm=1.18, spine=(0, 0, .105), chest=(0, .0, .175), neck=(0, .01, .27), head=(0, .03, .07), clav=(0, -.005, .23), hipw=1.35), tw=1.38, td=1.30, armt=1.35, legt=1.28, hips=1.0, hand=1.38, foot=1.3, neck=1.5, shoulder=1.45, jit=.035); S.shoes = False
    def style(r, z):
        if r == "torso": return ("stone", .8 if z < 1.05 else .95)
        return "stone", {"leg": .95 if z > .4 else .85, "arm": 1. if z < .28 else .88, "hand": .8, "foot": .75}[r]
    F = Foe(S, {"stone": "#a08c6a", "gold": "#b07a35", "metal": "#b8803a", "lapis": "#2f5c86", "dark": "#2a241d", "glow": "#ffb43c"}, style=style, seed=8); b, g, T = F.b, F.g, S.w_torso
    # broad collar, belt, kilt of stone slabs
    torso(b, S, [(1.36, .034, "metal", 1.), (1.40, .038, "lapis", 1.), (1.435, .036, "metal", .9), (1.47, .030, "lapis", .9), (1.50, .022, "metal", 1.)], seg=12); torso(b, S, [(1.00, .032, "metal", .9), (1.06, .030, "metal", .9)], seg=12)
    b.use("glow"); c = S.torso_ring(1.24, .004, angles=[90])[0]; b.rock(c, rx(90), (.15, .15, .05), 1, T, seg=8, rings=2, jit=0)
    for i in range(8): a = i * np.pi / 4 + .39; e = v(np.cos(a), 0, np.sin(a)); b.use("metal", 1.); b.tube([c + e * .095 + v(0, .008, 0), c + e * .165 + v(0, -.012, 0)], [(.022, .012), .003], 4, T, up=(0, 1, 0), tip=True)
    for a in range(20, 380, 36):
        if 70 < a < 110 or 250 < a < 290: continue
        skirt(b, S, 1.01, .66, a - 15, a + 15, .030, .070, 1, 2, mat="stone", col=g.uniform(.8, 1.05), th=.020)
    skirt(b, S, 1.01, .46, 76, 104, .046, .080, 1, 3, mat="lapis", col=1., th=.012, rimcol=(1.6, 1.2, .5)); skirt(b, S, 1.01, .50, 250, 290, .046, .080, 2, 3, mat="lapis", col=.9, th=.012)
    for sd in "LR":
        k = 1 if sd == "R" else -1; sleeve(b, S, sd, [(.18, .020, "metal", .95), (.225, .020, "metal", .95)], 8); sleeve(b, S, sd, [(.36, .020, "metal", .95), (.40, .022, "lapis", 1.), (.45, .020, "metal", .95), (.49, .024, "metal", .95)], 8)
        ws = {f"Shoulder.{sd}": .6, f"UpperArm.{sd}": .4}; p = S.sh(sd); b.use("stone", .95); b.block(p + v(k * .045, 0, .055), rz(0) @ ry(k * 24), (.30, .30, .15), .25, ws, taper=(.72, .72), lite=True); b.use("metal", 1.); b.block(p + v(k * .078, 0, .128), ry(k * 24), (.17, .18, .035), .3, ws, lite=True)
        legging(b, S, sd, [(.40, .022, "stone", 1.), (.30, .030, "stone", 1.), (.14, .022, "stone", .9)], 8); knee(b, S, sd, .080, "metal", 1.); legging(b, S, sd, [(.165, .032, "metal", .9), (.115, .034, "metal", .9)], 8)
        q = S.rig.P[f"Foot.{sd}"] * v(1, 1, 0); b.use("stone", .8); b.block(q + v(k * .005, .05, .060), I3, (.17, .34, .115), .22, f"Foot.{sd}", taper=(.75, .75), lite=True); b.use("stone", .7); [b.block(q + v(x, .225, .030), I3, (.045, .06, .055), .3, f"Foot.{sd}", lite=True) for x in (-.053, 0, .053)]
        vein(b, on_arm(S, sd, [(60, .05), (45, .10), (70, .14), (55, .18)], .004), .009, S.w_arm(sd))
    for pts in ([(112, 1.34), (122, 1.28), (116, 1.21), (134, 1.14), (126, 1.08)], [(262, 1.34), (248, 1.24), (258, 1.14)]): vein(b, on_torso(S, pts, .003), .0085, T)
    # jackal head with striped headcloth
    h = S.rig.P["Head"]; W = "Head"; hd = lambda x, y, z: h + v(x, y, z) * 1.25
    b.use("dark", 1.9); b.loft([superring(hd(0, y, z), v(1,0,0), rx(tl) @ v(0,0,1), w_ * 1.25, u * 1.25, d * 1.25, 2.6, seg=8) for y, z, w_, u, d, tl in ((-.05, .10, .062, .075, .075, 0), (.02, .105, .072, .078, .072, 0), (.065, .100, .062, .058, .058, -8), (.115, .082, .040, .034, .036, -12), (.185, .064, .030, .022, .026, -12), (.215, .057, .020, .014, .018, -12))], W, flip=True)
    b.use("metal", 1.); b.block(hd(0, .222, .060), rx(-12), (.040, .030, .034), .3, W, lite=True)
    for k in (-1, 1):
        b.use("dark", 1.9); b.tube([hd(k * .042, -.005, .165), hd(k * .052, -.010, .25), hd(k * .050, -.012, .335)], [(.030, .024), (.034, .020), .002], 5, W, up=(0, 1, 0), tip=True); b.use("metal", 1.); b.tube([hd(k * .043, .012, .18), hd(k * .052, .010, .245), hd(k * .050, .0, .31)], [(.014, .010), (.017, .008), .001], 4, W, up=(0, 1, 0), tip=True)
        b.use("glow"); b.rock(hd(k * .052, .070, .118), rz(-k * 24), (.040, .024, .020), 1, W, seg=6, rings=2, jit=0)
        for j in range(5): b.use("metal" if j % 2 == 0 else "lapis", 1.); z = .17 - .062 * j; b.block(hd(k * (.078 + .010 * j), -.02 - .006 * j, z), ry(-k * 10), (.062, .115, .078), .2, {"Head": 1 - .13 * j, "Chest": .13 * j}, lite=True)
    for j in range(4): b.use("metal" if j % 2 == 0 else "lapis", 1.); b.block(hd(0, -.085, .165 - .07 * j), I3, (.185, .07, .085), .2, {"Head": 1 - .2 * j, "Neck": .2 * j}, lite=True)
    b.use("metal", 1.); b.block(hd(0, -.015, .185), I3, (.19, .155, .030), .3, W, lite=True)
    F.finish("enemies", "sentinel", 4000, sharp=30., edge=.8, rough=.9, mrough=.35, metal=.6)

# ==== Hoarpeaks ====================================================================================================
def skull(b, H, W="Head", bone="bone", dark="dark", scale=1., jaw=0.):
    """bare skull on the head frame: cranium, cheekbones, sockets, teeth, jaw"""
    P = lambda x, y, z: H.p(x * scale, y * scale, .11 + (z - .11) * scale)
    b.use(bone, 1.); b.loft([np.array([P(np.sin(a) * w_, cy + np.cos(a) * d_, z) for a in ang(10)]) for z, w_, d_, cy in ((.068, .046, .060, .010), (.095, .060, .080, -.002), (.130, .070, .090, -.006), (.165, .078, .100, -.010), (.200, .074, .094, -.014), (.232, .046, .060, -.018))], W)
    for k in (-1, 1): b.use(dark, .5); b.rock(P(k * .030, .074, .132), rz(-k * 16), (.044, .040, .042), 2, W, seg=7, rings=2, jit=.05); b.use(bone, .95); b.tube([P(k * .012, .092, .156), P(k * .036, .090, .162), P(k * .064, .062, .150), P(k * .070, .030, .115)], [.007, .011, .010, .006], 4, W); b.tube([P(k * .022, .086, .098), P(k * .050, .074, .106), P(k * .070, .030, .112)], [.007, .011, .007], 4, W)
    b.use(dark, .5); b.rock(P(0, .088, .106), I3, (.018, .022, .026), 1, W, seg=5, rings=1, jit=0); b.use(bone, 1.1); b.block(P(0, .068, .078), I3, (.062, .038, .020), .3, W, lite=True)
    q = lambda x, y, z: P(x, y, z - jaw); b.use(bone, .9); b.tube([q(-.062, -.005, .085), q(-.056, .030, .048), q(-.026, .080, .036), q(.026, .080, .036), q(.056, .030, .048), q(.062, -.005, .085)], [(.011, .016)] * 6, 4, W, up=(0, 0, 1)); b.use(bone, 1.15); b.block(q(0, .072, .056), I3, (.056, .030, .016), .3, W, lite=True)
def revenant():
    S = Shape(Rig(leg=1.05, arm=1.08, neck=(0, .015, .275), head=(0, .03, .07)), tw=1.10, td=.98, armt=.92, legt=.90, hips=.92, hand=1.05, foot=1.1, neck=.62, shoulder=1.12); S.claws = True; S.fist = .85; H = HeadShape(S, k=1.02)
    def style(r, z):
        if r == "torso": return ("rag", .7) if z < 1.06 else ("mail", .8) if z < 1.44 else ("bone", .6)
        if r == "leg": return ("rag", .65) if z > .42 else ("wrap", .85)
        if r == "arm": return ("mail", .8) if z < .26 else ("bone", .75)
        return ("bone", .8) if r == "hand" else ("wrap", .55)
    F = Foe(S, {"bone": "#a9a89c", "rag": "#4d5a68", "mail": "#66707a", "metal": "#8d99a3", "wrap": "#6b6257", "fur": "#b8bdbd", "ice": "#b4dcec", "dark": "#12161c", "cape": "#3f5068", "glow": "#7fd4ff"}, style=style, seed=9); b, g, T = F.b, F.g, S.w_torso
    skull(b, H, jaw=.012); b.use("glow"); [b.rock(H.p(k * .030, .084, .130), I3, (.018, .014, .018), 1, "Head", seg=5, rings=1, jit=0) for k in (-1, 1)]
    f0 = len(b.F); A = np.linspace(-150, 150, 11); rows = []      # nasal helm with a broken crest of ice
    for z, r_, y in ((.150, .094, 0), (.185, .097, 0), (.222, .082, -.004), (.252, .048, -.008)): rows.append(b.ring([H.p(np.sin(np.radians(a)) * r_ * .92, np.cos(np.radians(a)) * r_ * 1.16 - .012 + y, z - .050 * smooth(70, 140, abs(a)) * (z < .16)) for a in np.arange(0, 360, 30)], "Head"))
    b.use("metal", .95); [b.bridge(rows[i], rows[i+1]) for i in range(3)]; b.cap(rows[-1], peak=H.p(0, -.015, .272)); b.orient(f0, lambda m: H.p(0, 0, .13)); b.use("metal", .8); b.tube([H.p(0, .104, .185), H.p(0, .110, .145), H.p(0, .104, .098)], [(.011, .008), (.010, .007), (.014, .006)], 4, "Head", up=(0, 1, 0)); b.tube([H.p(0, .10, .18), H.p(0, .05, .262), H.p(0, -.05, .262), H.p(0, -.115, .18)], [.010] * 4, 4, "Head")
    for i, (y, z, l) in enumerate(((.045, .25, .10), (.0, .262, .16), (-.045, .255, .13), (-.085, .225, .10))): b.use("ice" if i % 2 else "glow", 1.); b.crystal(H.p(0, y, z), (0, -.5 - .2 * i, 1), l, .017, 4, "Head", seed=i)
    for x in (-.028, .0, .030): b.use("ice", 1.); b.crystal(H.p(x, .078, .030), (x * 2, .1, -1), .06 + .05 * g.uniform(), .009, 4, "Head", seed=int(abs(x) * 999))      # frozen beard
    torso(b, S, [(1.12, .016, "metal", .75), (1.24, .022, "metal", .85), (1.36, .026, "metal", .9), (1.42, .016, "metal", .8)], seg=12); belt(b, S, 1.04, .05, .030, mat="wrap", col=.8, pouch=False)
    for i in range(4): b.use("dark", .8); c = on_torso(S, [(64 + 13 * i, 1.30 - .045 * i)], .026)[0]; b.rock(c, rz(20), (.05, .018, .022), i, T, seg=5, rings=1)
    for s in (-1, 1):      # fur mantle
        for i in range(5): a = 90 + s * (18 + 36 * i); p = S.torso_ring(1.455, .018, angles=[a])[0]; d = v(np.cos(np.radians(a)), np.sin(np.radians(a)) * .9, -.35); b.use("fur", g.uniform(.75, 1.05)); b.tube([p - d * .03, p + d * .06 + v(0, 0, .03), p + d * .135 + v(0, 0, -.06)], [(.050, .022), (.055, .026), .003], 5, T, up=(0, 0, 1), tip=True)
    skirt(b, S, 1.44, .42, 200, 340, .045, .13, 5, 5, mat="cape", col=1., hem=.05, rimcol=(1.6, 1.7, 1.7), point=.0, w=lambda p: (lambda t: {"Chest": (1 - t), "Hips": t * .75, "UpperLeg.R": t * .25 * (p[0] > 0), "UpperLeg.L": t * .25 * (p[0] <= 0)})(smooth(1.34, .88, p[2])))
    for a0, a1, z1, c in ((14, 56, .60, .9), (62, 88, .50, 1.), (94, 122, .58, .85), (126, 168, .52, .95)): skirt(b, S, 1.02, z1, a0, a1, .022, .055, 1, 3, mat="rag", col=c, th=.006, point=.06)
    pauldron(b, S, "R", -.06, .13, .032, .040, 112, 6, 3, "metal", .9, rim=1.2, lift=.02, mixw=.4, flare=.02); p = S.sh("R"); w = {"Shoulder.R": .6, "UpperArm.R": .4}
    for i, (d, l) in enumerate((((.5, -.4, 1), .24), ((.8, .1, .8), .18), ((.3, -.8, .7), .17), ((.9, -.5, .4), .14))): b.use("glow" if i == 0 else "ice", 1.); b.crystal(p + v(.06, -.03 * i + .02, .07), d, l, .028, 5, w, seed=i)
    for sd in "LR": sleeve(b, S, sd, [(.33, .012, "metal", .8), (.41, .013, "metal", .85), (.49, .018, "metal", .75)], 8); knee(b, S, sd, .060, "metal", .8)
    for i, (d, a) in enumerate(((.30, 80), (.36, 60), (.42, 95))): b.use("ice", 1.); b.crystal(on_arm(S, "L", [(a, d)], .01)[0], (-.6, .1 * i, .8), .10, .016, 4, S.w_arm("L"), seed=i)
    F.finish("enemies", "revenant", 4000)
def ice_golem():
    S = Shape(Rig(leg=1.02, arm=1.30, spine=(0, 0, .11), chest=(0, .03, .19), neck=(0, .07, .235), head=(0, .06, .02), clav=(0, -.01, .235), hipw=1.5), tw=1.55, td=1.50, armt=1.5, legt=1.45, hips=1.05, hand=1.5, foot=1.4, neck=1.4, shoulder=1.6, jit=.10); S.shoes = False
    F = Foe(S, {"ice": "#7795a8", "deep": "#3d5468", "snow": "#b4bec4", "rock": "#5a646e", "glow": "#7fe4ff", "dark": "#1a2a3a"}, style=lambda r, z: ("deep", 1.) if r in ("arm", "leg") else ("ice", .85), seed=10); b, g, T = F.b, F.g, S.w_torso
    def slab(p, R, size, w, mat="ice", col=1., seed=0, seg=6): b.use(mat, col); b.rock(p, R, size, seed, w, seg=seg, rings=2, jit=.16)
    slab(S.at(1.34)[0] + v(0, .05, .02), rx(10), (.64, .40, .36), T, "ice", 1., 1, 8); slab(S.at(1.14)[0] + v(0, .06, 0), I3, (.40, .32, .22), T, "deep", 1.1, 2, 7); slab(S.at(.98)[0] + v(0, .0, 0), I3, (.46, .34, .22), "Hips", "ice", .85, 3, 7)
    for i in range(7): a = 200 + i * 23; q = np.radians(a); p = S.torso_ring(1.42 - .03 * abs(i - 3), .06, angles=[a])[0]; b.use("glow" if i in (1, 4) else "ice", 1. if i in (1, 4) else 1.15); b.crystal(p - v(np.cos(q), np.sin(q), 0) * .05, (np.cos(q) * .6, np.sin(q), 1.2), .30 + .12 * (i % 2) + .06 * (3 - abs(i - 3)), .058, 5, T, seed=i)
    b.use("glow"); b.rock(S.torso_ring(1.27, .075, angles=[90])[0], I3, (.11, .10, .17), 5, T, seg=6, rings=2, jit=.1)      # caged heart of cold light
    for pts in ([(76, 1.22), (58, 1.17), (44, 1.20)], [(104, 1.22), (122, 1.16), (140, 1.19)]): vein(b, on_torso(S, pts, .085), .013, T)
    for sd in "LR":
        k = 1 if sd == "R" else -1; wa, wl = S.w_arm(sd), S.w_leg(sd); Ra, Rl = S.rig.R[f"UpperArm.{sd}"], S.rig.R[f"LowerArm.{sd}"]; big = 1.15 if sd == "R" else 1.
        slab(S.sh(sd) + v(k * .04, 0, .05), ry(k * 22), v(.40, .40, .30) * big, {f"Shoulder.{sd}": .55, f"UpperArm.{sd}": .45}, "ice", 1.1, 4, 7); slab(S.sh(sd) + v(k * .05, 0, .16), ry(k * 22), v(.32, .34, .13) * big, {f"Shoulder.{sd}": .55, f"UpperArm.{sd}": .45}, "snow", 1., 5, 7)
        for i, l in enumerate((.26, .20, .15)): b.use("glow" if i == 1 else "ice", 1. if i == 1 else 1.2); b.crystal(S.sh(sd) + v(k * .11, .07 - .10 * i, .13), (k * .9, -.3 * i, 1), l * big, .040, 5, {f"Shoulder.{sd}": .55, f"UpperArm.{sd}": .45}, seed=i)
        D, Fw, U, _ = S.arm_axes(sd); A = S.rig.arm
        slab(S.sh(sd) + D * .40 * A, frame_y(D, Fw)[:, [0, 2, 1]] * [1, -1, 1], v(.25, .27, .34) * big, f"LowerArm.{sd}", "ice", 1., 6, 7); P = S.rig.P[f"Hand.{sd}"]; R = S.rig.R[f"Hand.{sd}"]; slab(P + R @ v(0, .07, 0) * A, R, v(.21, .22, .25) * big, f"Hand.{sd}", "ice", .9, 7, 7)
        for i in range(3): b.use("ice", 1.25); b.crystal(S.sh(sd) + D * (.34 + .06 * i) * A + U * .12 * big, U + D * .5, .13, .028, 4, f"LowerArm.{sd}", seed=i + 5)
        for i in range(3): b.use("ice", 1.2); b.crystal(P + R @ v(k * .07, .14, .05 - .05 * i) * A * big, R @ v(-k * .1, 1, 0), .12, .026, 4, f"Hand.{sd}", seed=i)
        L = S.rig.leg; q = S.rig.P[f"UpperLeg.{sd}"] * v(1, 1, 0); slab(q + v(k * .01, .01, .66 * L), I3, (.27, .28, .34), f"UpperLeg.{sd}", "ice", .95, 8, 7); slab(q + v(0, .01, .26 * L), I3, (.25, .27, .36), f"LowerLeg.{sd}", "ice", 1., 9, 7); slab(q + v(0, .05, .075), I3, (.28, .40, .17), f"Foot.{sd}", "ice", .85, 10, 7); b.use("ice", 1.2); b.crystal(q + v(0, .10, .42 * L), (0, .7, 1), .15, .035, 5, f"LowerLeg.{sd}", seed=2)
    h = S.rig.P["Head"]; b.use("ice", 1.); b.rock(h + v(0, .05, .085), rx(-8), (.22, .24, .24), 11, "Head", seg=8, rings=3, jit=.08); slab(h + v(0, .145, .125), rx(-10), (.22, .10, .055), "Head", "snow", .95, 12); slab(h + v(0, .13, .015), I3, (.17, .13, .09), "Head", "ice", .85, 13)
    for k in (-1, 1): b.use("glow"); b.rock(h + v(k * .050, .162, .088), rz(-k * 22) @ ry(-k * 14), (.052, .03, .024), 1, "Head", seg=5, rings=1, jit=0); b.use("ice", 1.2); b.crystal(h + v(k * .075, .02, .15), (k * .8, -.2, 1), .20, .034, 5, "Head", seed=3); b.crystal(h + v(k * .035, .155, .0), (k * .2, .2, -1), .09, .014, 4, "Head", seed=3)
    b.use("snow", 1.); b.rock(h + v(0, .01, .195), I3, (.19, .20, .06), 3, "Head", seg=7, rings=2)
    F.finish("enemies", "ice_golem", 4000, sharp=16., edge=.9, ao=.55, rough=.5, noise=.05, sat=.8, gain=1.02)

# ==== Cinderreach ==================================================================================================
def ashen_soldier():
    S = Shape(Rig(leg=1.03, arm=1.04), tw=1.08, td=1.02, armt=1.06, legt=1.04, shoulder=1.1); S.fist = 1.
    def style(r, z):
        if r == "torso": return ("char", .8)
        if r == "leg": return ("char", .8) if z > .42 else ("metal", .55)
        return ("char", .75) if r in ("arm", "hand") else ("metal", .5)
    F = Foe(S, {"char": "#4a4340", "metal": "#6f6a68", "trim": "#8a5a3a", "cloth": "#7d2f22", "ash": "#8f8a84", "dark": "#0e0b0a", "glow": "#ff7a26"}, style=style, seed=11); b, g, T = F.b, F.g, S.w_torso; H = HeadShape(S, k=1.03)
    torso(b, S, [(1.05, .030, "metal", .8), (1.13, .020, "metal", .9), (1.25, .024, "metal", 1.), (1.37, .030, "metal", 1.), (1.45, .018, "trim", .9)], seg=14); collar(b, S, 1.455, 1.54, .036, .026, "metal", .85, seg=10); belt(b, S, 1.03, .05, .036, mat="trim", col=.7, pouch=False)
    for pts in ([(70, 1.40), (80, 1.34), (64, 1.28), (78, 1.21), (66, 1.14)], [(64, 1.28), (44, 1.24)], [(120, 1.38), (110, 1.31), (126, 1.25)], [(265, 1.40), (280, 1.30), (262, 1.22)]): vein(b, on_torso(S, pts, .031), .007, T)
    n = 10; P = lambda z, r, f: [H.p(np.sin(a) * r, np.cos(a) * r * f + (.012 if f > 1.1 else 0), z) for a in ang(n, 18)]      # bucket helm, slit, breaths, crest
    b.use("metal", .95); b.loft([np.array(P(*q)) for q in ((-.030, .078, 1.12), (.06, .092, 1.16), (.15, .096, 1.14), (.205, .088, 1.1), (.240, .052, 1.05))], "Head"); b.use("glow"); b.block(H.p(0, .108, .132), I3, (.118, .022, .016), .2, "Head", lite=True); b.block(H.p(0, .112, .06), I3, (.012, .016, .085), .2, "Head", lite=True)
    b.use("trim", 1.); b.tube([H.p(-.088, .05, .155), H.p(-.045, .108, .158), H.p(0, .124, .160), H.p(.045, .108, .158), H.p(.088, .05, .155)], [(.010, .012)] * 5, 4, "Head", up=(0, 0, 1)); b.tube([H.p(0, .118, .165), H.p(0, .086, .225), H.p(0, 0, .252), H.p(0, -.09, .215)], [.011] * 4, 4, "Head")
    for i in range(7): t = i / 6; y = lerp(.06, -.11, t); z = .25 - .07 * max(0, t - .3); b.use("glow" if i in (1, 3, 5) else "char", 1. if i in (1, 3, 5) else .9); b.tube([H.p(0, y, z - .01), H.p(0, y - .035, z + .06), H.p(0, y - .12, z + .10 - .05 * t)], [(.015, .022), (.013, .020), .002], 4, "Head", up=(1, 0, 0), tip=True)      # burning plume
    for i in range(10): a = 18 + i * 36; skirt(b, S, 1.01, .84, a - 15, a + 15, .034, .052, 1, 1, mat="metal" if i % 2 else "trim", col=.8, th=.012)
    skirt(b, S, 1.0, .44, 72, 108, .048, .070, 2, 4, mat="cloth", col=1., hem=.03, rimcol=(.35, .3, .3), point=.06); skirt(b, S, 1.0, .40, 235, 305, .048, .080, 3, 4, mat="cloth", col=.9, hem=.03, rimcol=(.35, .3, .3), point=.05)
    for sd in "LR":
        pauldron(b, S, sd, .06, .165, .020, .026, 98, 5, 1, "metal", .85, rim=1.1, mixw=.75); pauldron(b, S, sd, -.065, .10, .036, .044, 112, 6, 3, "metal", 1., rim=(1.5, 1.05, .7), lift=.022, mixw=.4, flare=.018)
        sleeve(b, S, sd, [(.325, .016, "metal", .9), (.40, .019, "metal", .95), (.50, .022, "metal", .85), (.53, .032, "trim", .9)], 8); knee(b, S, sd, .074, "metal", 1.); legging(b, S, sd, [(.41, .016, "metal", .9), (.28, .018, "metal", .9), (.10, .020, "metal", .85)], 8); vein(b, on_arm(S, sd, [(70, .34), (50, .39), (74, .44), (60, .48)], .022), .006, S.w_arm(sd))
    for i in range(3): b.use("ash", 1.); b.tube([S.sh("L") + v(-.02 - .05 * i, -.02, .11), S.sh("L") + v(-.03 - .06 * i, -.05, .17), S.sh("L") + v(-.05 - .07 * i, -.10, .25 - .03 * i)], [.020, .016, .002], 4, {"Shoulder.L": .6, "UpperArm.L": .4}, tip=True)
    F.finish("enemies", "ashen_soldier", 4000, noise=.10, edge=.8, glow=1., gain=1.7)
def magma_brute():
    S = Shape(Rig(leg=.90, arm=1.34, spine=(0, .0, .10), chest=(0, .06, .18), neck=(0, .12, .20), head=(0, .07, -.02), clav=(0, .0, .22), hipw=1.5), tw=1.75, td=1.75, armt=1.55, legt=1.6, hips=1.2, belly=.25, hand=1.7, foot=1.5, neck=1.6, shoulder=1.8, jit=.09); S.shoes = False
    F = Foe(S, {"rock": "#5a4c46", "crust": "#3a3230", "lava": "#ff6a1c", "ash": "#8a7d74", "glow": "#ff6f1e"}, style=lambda r, z: ("rock", .8) if r != "torso" else ("rock", .9), seed=12); b, g, T = F.b, F.g, S.w_torso
    def bo(p, R, size, w, mat="rock", col=1., seed=0, seg=7, rings=3): b.use(mat, col); b.rock(p, R, size, seed, w, seg=seg, rings=rings, jit=.13)
    c = S.at(1.36)[0]
    bo(c + v(0, -.10, .10), rx(16), (.86, .52, .44), T, "crust", 1.2, 1, 9); bo(c + v(-.16, .13, -.02), rz(12), (.36, .26, .30), T, "rock", 1.1, 2); bo(c + v(.17, .13, -.03), rz(-14), (.36, .26, .28), T, "rock", 1., 3); bo(S.at(1.0)[0] + v(0, -.03, .02), I3, (.56, .46, .24), "Hips", "crust", 1.2, 4, 8)
    b.use("glow"); b.rock(S.torso_ring(1.16, .0, angles=[90])[0], I3, (.36, .14, .24), 4, T, seg=8, rings=3, jit=.06)      # molten belly behind a cracked grate of crust
    for s in (-1, 0, 1): p = on_torso(S, [(90 - s * 30, 1.26), (90 - s * 26 + 7, 1.18), (90 - s * 30, 1.06)], .065); b.use("crust", 1.1); b.tube(p, [.045, .036, .050], 5, T)
    for a, z, l in ((232, 1.44, .20), (262, 1.47, .30), (292, 1.44, .23), (318, 1.40, .15)): p = S.torso_ring(z, .08, angles=[a])[0]; b.use("crust", 1.4); b.tube([p, p + v(0, -.06, l * .5), p + v(0, -.09, l)], [.085, .070, .052], 6, T); b.use("glow"); b.rock(p + v(0, -.092, l), I3, (.085, .085, .03), 1, T, seg=6, rings=1, jit=.1)      # chimney vents
    for pts in ([(205, 1.40), (222, 1.32), (212, 1.22)], [(340, 1.40), (325, 1.30), (338, 1.20)], [(262, 1.30), (278, 1.20), (266, 1.10)]): vein(b, on_torso(S, pts, .012), .017, T)
    for sd in "LR":
        k = 1 if sd == "R" else -1; big = 1.28 if sd == "R" else .95; D, Fw, U, _ = S.arm_axes(sd); A = S.rig.arm; R, Pp = S.rig.R[f"Hand.{sd}"], S.rig.P[f"Hand.{sd}"]; Rf = frame_y(D, Fw)[:, [0, 2, 1]] * [1, -1, 1]; ws = {f"Shoulder.{sd}": .55, f"UpperArm.{sd}": .45}
        bo(S.sh(sd) + v(k * .03, 0, .06), ry(k * 25), v(.40, .42, .32) * big, ws, "crust", 1.3, 5, 8); bo(S.sh(sd) + D * .40 * A, Rf, v(.28, .30, .40) * big, f"LowerArm.{sd}", "rock", 1.05, 6); bo(Pp + R @ v(0, .07, 0) * A, R, v(.28, .27, .30) * big, f"Hand.{sd}", "crust", 1.3, 7)
        for i in range(4): b.use("rock", 1.2); b.rock(Pp + R @ v(k * .055, .115, .085 - .057 * i) * A, R, (.085, .075, .07), i, f"Hand.{sd}", seg=5, rings=2)
        b.use("glow"); b.tube([p_ for p_ in S.arm_ring(sd, .275, *S.arm_r(.275), grow=.012, angles=np.linspace(0, 360, 8))], .020, 4, S.w_arm(sd)); b.tube([p_ for p_ in S.arm_ring(sd, .505, *S.arm_r(.505), grow=.018 * big, angles=np.linspace(0, 360, 8))], .018, 4, S.w_arm(sd))
        L = S.rig.leg; q = S.rig.P[f"UpperLeg.{sd}"] * v(1, 1, 0); bo(q + v(k * .02, .0, .66 * L), I3, (.32, .34, .36), f"UpperLeg.{sd}", "rock", 1., 8); bo(q + v(0, .0, .27 * L), I3, (.30, .32, .36), f"LowerLeg.{sd}", "crust", 1.3, 9); bo(q + v(0, .05, .085), I3, (.34, .44, .19), f"Foot.{sd}", "rock", .85, 10, 7, 2); b.use("glow"); b.tube([p_ for p_ in S.leg_ring(sd, .485, .012, angles=np.linspace(0, 360, 8))], .020, 4, S.w_leg(sd))
    h = S.rig.P["Head"]; W = "Head"; bo(h + v(0, .05, .10), rx(-6), (.30, .30, .26), W, "crust", 1.3, 11, 8); bo(h + v(0, .145, .165), rx(-18), (.30, .13, .075), W, "rock", 1.2, 12); bo(h + v(0, .14, -.005), rx(8), (.26, .20, .10), W, "rock", 1.1, 13)
    b.use("glow"); b.rock(h + v(0, .170, .055), I3, (.20, .07, .055), 2, W, seg=8, rings=2, jit=.05)
    for k in (-1, 1):
        b.use("glow"); b.rock(h + v(k * .070, .190, .125), rz(-k * 15) @ ry(-k * 20), (.060, .035, .024), 1, W, seg=5, rings=1, jit=0); b.use("ash", 1.); b.tube(bez(h + v(k * .13, .04, .15), h + v(k * .26, .04, .16), h + v(k * .28, .14, .25), h + v(k * .22, .22, .30), n=5), [.052, .046, .036, .022, .002], 6, W, tip=True)
        for j in range(2): b.use("rock", 1.4); b.tube([h + v(k * (.035 + .045 * j), .20 - .02 * j, .02), h + v(k * (.035 + .045 * j), .205 - .02 * j, .075)], [.016, .002], 4, W, tip=True)
    F.finish("enemies", "magma_brute", 4000, sharp=20., edge=.9, noise=.09, glow=1., gain=1.65)

# ==== Glasswild ====================================================================================================
def mirror_knight():
    S = Shape(Rig(leg=1.12, arm=1.08, spine=(0, 0, .105), chest=(0, 0, .175), neck=(0, -.005, .29), head=(0, .015, .075)), tw=1.02, td=.95, armt=.95, legt=.94, hips=.86, shoulder=1.1); S.fist = 1.
    F = Foe(S, {"metal": "#aebccb", "metal_d": "#59627f", "violet": "#5a4780", "cloth": "#4a3d6b", "glow": "#c9a2ff"}, style=lambda r, z: ("violet", .7) if not (r == "foot") else ("metal", .9), seed=13); b, g, T = F.b, F.g, S.w_torso; H = HeadShape(S, k=1.0)
    def keel(p, z): q = p.copy(); n = len(q); k = np.exp(-((z - 1.34) / .09) ** 2); q[n // 4, 1] += .050 * k; return q
    torso(b, S, [(1.04, .034, "metal_d", 1.), (1.09, .014, "metal", .9), (1.19, .018, "metal", 1.), (1.33, .026, "metal", 1.05), (1.43, .016, "metal", .95)], seg=12, shape=keel); collar(b, S, 1.45, 1.56, .034, .040, "metal", .95, seg=8)
    b.use("glow"); b.crystal(S.torso_ring(1.34, .060, angles=[90])[0] - v(0, 0, .03), (0, .1, 1), .10, .022, 6, T, seed=2)
    n = 8; X = lambda z, r, f, y=0.: np.array([H.p(np.sin(a) * r, np.cos(a) * r * f + y, z) for a in ang(n, 0)])      # faceless mirror visor drawn to a prow
    b.use("metal", 1.1); b.loft([X(-.055, .030, 1.5, .045), X(.01, .070, 1.35, .020), (X(.09, .088, 1.30, .008)), X(.17, .086, 1.22, .0), X(.225, .056, 1.2, -.012), X(.25, .020, 1.6, -.03)], "Head"); b.use("glow"); b.tube([H.p(0, .128, .155), H.p(0, .128, .10), H.p(0, .118, .03)], [(.004, .006), (.007, .008), (.003, .006)], 4, "Head", up=(0, 1, 0)); [b.tube([H.p(k * .012, .124, .122), H.p(k * .048, .100, .132), H.p(k * .072, .066, .142)], [(.006, .006), (.006, .006), .002], 4, "Head", tip=True) for k in (-1, 1)]
    for i, (y, l, a) in enumerate(((.02, .20, -.15), (-.03, .30, -.45), (-.075, .24, -.9))): b.use("metal" if i != 1 else "glow", 1.); b.crystal(H.p(0, y, .23 - .02 * i), (0, a, 1), l, .024, 4, "Head", seed=i)      # shard crest
    for k in (-1, 1): b.use("metal", 1.); b.crystal(H.p(k * .080, -.02, .13), (k * .9, -.8, .8), .17, .022, 4, "Head", seed=5)
    for sd in "LR":
        k = 1 if sd == "R" else -1; w = {f"Shoulder.{sd}": .6, f"UpperArm.{sd}": .4}; p = S.sh(sd)
        for i, (d, l, r_) in enumerate((((k * .8, 0, .6), .30, .085), ((k * 1., -.5, .25), .24, .065), ((k * .9, .55, .2), .22, .060), ((k * .35, -.3, 1.), .24, .055))): b.use("metal" if i != 3 else "glow", 1.05 - .08 * i); b.crystal(p + v(-k * .02, 0, .03), d, l, r_, 5, w, seed=i, root=.3)
        sleeve(b, S, sd, [(.13, .010, "metal_d", 1.), (.24, .012, "metal_d", 1.)], 6); sleeve(b, S, sd, [(.31, .022, "metal", 1.), (.40, .016, "metal", 1.), (.50, .020, "metal", .95)], 6); b.use("metal", 1.); b.crystal(S.arm_ring(sd, .33, *S.arm_r(.33), grow=.0, angles=[180 if k > 0 else 0])[0] * v(1, 1, 1), (k * .3, -1, .5), .16, .030, 4, f"LowerArm.{sd}", seed=3)
        legging(b, S, sd, [(.76, .012, "metal_d", 1.), (.66, .016, "metal", .9), (.54, .014, "metal", .9)], 6); legging(b, S, sd, [(.44, .020, "metal", 1.), (.34, .018, "metal", 1.), (.10, .016, "metal", .9)], 6); q = S.rig.P[f"LowerLeg.{sd}"]; b.use("metal", 1.1); b.crystal(q + v(0, .065, -.05), (0, .25, 1), .19, .045, 5, {f"UpperLeg.{sd}": .4, f"LowerLeg.{sd}": .6}, seed=4)
    for i in range(6): a = (35, 70, 110, 145, 215, 325)[i]; skirt(b, S, 1.02, .70 + .05 * (i % 2), a - 15, a + 15, .034, .065, 1, 2, mat="metal", col=1. - .1 * (i % 2), th=.010, point=.09, rimcol=1.3)
    skirt(b, S, 1.44, .30, 222, 318, .040, .17, 4, 5, mat="cloth", col=1., rimcol=(2., 1.7, 2.2), point=.10, w=lambda p: (lambda t: {"Chest": (1 - t), "Hips": t * .7, "UpperLeg.R": t * .3 * (p[0] > 0), "UpperLeg.L": t * .3 * (p[0] <= 0)})(smooth(1.34, .85, p[2])))
    for pts in ([(70, 1.30), (58, 1.24), (66, 1.17)], [(116, 1.36), (126, 1.29)], [(250, 1.36), (262, 1.28), (252, 1.2)]): vein(b, on_torso(S, pts, .024), .005, T)
    F.finish("enemies", "mirror_knight", 4000, sharp=14., edge=1., ao=.5, metal=.72, mrough=.16, noise=.06, glow=.8, sat=.9)
ALL = dict(rootbound=rootbound, brigand=brigand, drowned=drowned, reaver=reaver, sentinel=sentinel, revenant=revenant, ice_golem=ice_golem, ashen_soldier=ashen_soldier, magma_brute=magma_brute, mirror_knight=mirror_knight)
if __name__ == "__main__":
    for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL): bl.reset(); ALL[n]()
