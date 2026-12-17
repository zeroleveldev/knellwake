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
ALL = dict(rootbound=rootbound, brigand=brigand, drowned=drowned)
if __name__ == "__main__":
    for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL): bl.reset(); ALL[n]()
