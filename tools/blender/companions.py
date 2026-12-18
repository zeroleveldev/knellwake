"""Summoned companions: the strider's hawk and the stormcaller's two posts. blender -b --python tools/blender/companions.py -- [hawk spark_post mending_post]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.creature import *
from kw.foe import hx
I3 = np.eye(3)
FLY = 1.7     # the hawk flies in-mesh at this height above its node, like the other fliers

# ==== grey hawk =====================================================================================================
class Hawk:
    def __init__(s):
        fw = bone((0, 1, 0)); B = [("Root", None, (0, 0, 0), bone((0, 0, 1), (0, -1, 0)), .2), ("Body", "Root", (0, 0, FLY), fw, .2), ("Neck", "Body", (0, .10, FLY + .03), fw, .06), ("Head", "Neck", (0, .15, FLY + .06), fw, .08), ("Tail", "Body", (0, -.12, FLY), bone((0, -1, 0)), .16)]
        for n, k in (("L", -1), ("R", 1)):
            out = bone((k, 0, 0), (0, 0, 1)); B += [(f"Wing1.{n}", "Body", (k * .05, .03, FLY + .03), out, .24), (f"Wing2.{n}", f"Wing1.{n}", (k * .29, .03, FLY + .03), out, .30), (f"Leg.{n}", "Body", (k * .035, .0, FLY - .04), bone((0, 0, -1), (0, 1, 0)), .08)]
        s.rig = CRig(B); z = v(0, 0, 0); s.STAND = dict(c=z, b=z, hd=z, w1=v(10, 0, 0), w2=v(0, 0), ph=v(0.), fl=v(0.), fan=v(0.), tl=v(0.), leg=v(0.))
    def solve(s, P):
        """c body offset | b body yaw pitch roll | hd head ypr (holds level against the body) | w1 wing lift, sweep, twist | w2 elbow fold, tip lift
        fl flap amplitude (deg), ph flap phase | fan tail spread | tl tail pitch | leg talons forward (deg)"""
        r = s.rig; R, X = {"Root": r.R0["Root"]}, {"Root": v(0, 0, 0)}; D = eul(*P["b"]); C = r.P["Body"] + P["c"]; R["Body"] = D @ r.R0["Body"]; X["Body"] = C
        lv = eul(P["b"][0], 0, 0) @ eul(*P["hd"]); R["Neck"] = slerpm(D, lv, .5) @ r.R0["Neck"]; R["Head"] = lv @ r.R0["Head"]; R["Tail"] = D @ rx(float(P["tl"][0])) @ r.R0["Tail"]
        ph, fl = float(P["ph"][0]), float(P["fl"][0]); beat = fl * np.sin(ph); lag = fl * .6 * np.sin(ph - 1.)
        for n, k in (("L", -1), ("R", 1)):
            lift, sweep, tw = P["w1"]; fold, tip = P["w2"]; W1 = D @ rz(k * sweep) @ ry(-k * (lift + beat)) @ rx(tw + .25 * fl * np.cos(ph)); R[f"Wing1.{n}"] = W1 @ r.R0[f"Wing1.{n}"]
            R[f"Wing2.{n}"] = W1 @ rz(-k * fold) @ ry(-k * (tip + lag - .3 * beat)) @ r.R0[f"Wing2.{n}"]; R[f"Leg.{n}"] = D @ rx(float(P["leg"][0])) @ r.R0[f"Leg.{n}"]
        return r.finish(R, X)
def hawk_clips(s):
    reg = {}; S = s.STAND
    def flap(n, amp, fold=0.):
        def f(t, P, c): w = 2 * np.pi * n * t / c.len; P["ph"] = v(w); P["fl"] = v(amp); P["c"] = P["c"] + v(0, 0, -.035 * amp / 40 * np.sin(w + 1.2)); P["b"] = P["b"] + v(0, 3 * amp / 40 * np.sin(w + 1.6), 0); P["w2"] = P["w2"] + v(fold * (1 + np.sin(w)) / 2, 0)
        return f
    def bank(a, n=1):
        def f(t, P, c): w = 2 * np.pi * n * t / c.len; P["b"] = P["b"] + v(4 * np.sin(w), 2 * np.sin(2 * w), a * np.sin(w)); P["c"] = P["c"] + v(.06 * np.sin(w), 0, .04 * np.sin(2 * w)); P["hd"] = P["hd"] + v(-6 * np.sin(w), 0, 0)
        return f
    C = lambda n, L, base, keys=(), **kw: Clip(n, L, base, sorted(dict(keys).items()), reg=reg, **kw)
    HOV = pose(S, b=v(0, -28, 0), hd=v(0, 18, 0), w1=v(15, 14, -10), tl=v(-20.), fan=v(1.), leg=v(30.))
    GL = pose(S, b=v(0, 4, 0), w1=v(8, 4, 4), w2=v(4, -4)); DV = pose(S, b=v(0, 55, 0), hd=v(0, -45, 0), w1=v(26, -50, 0), w2=v(70, 10), tl=v(-6.), c=v(0, 0, .2))
    C("flap", .52, HOV, loop=True, layers=[flap(1, 48, 30)]); C("idle", 1.04, HOV, [(.5, dict(hd=v(-24, 16, 6)))], loop=True, layers=[flap(2, 46, 28)])
    C("glide", 3.0, GL, loop=True, layers=[bank(18)], speed=4.); C("walk", 3.0, GL, loop=True, layers=[bank(14)], speed=4.)
    C("run", .46, pose(S, b=v(0, 10, 0), w1=v(6, 8, 4)), loop=True, layers=[flap(1, 40, 18)], speed=9.)
    C("dive", 1.0, DV, loop=True, layers=[lambda t, P, c: P.__setitem__("b", P["b"] + v(0, 0, 3 * np.sin(2 * np.pi * t / c.len)))], speed=14.); C("sprint", 1.0, DV, loop=True, layers=[lambda t, P, c: P.__setitem__("b", P["b"] + v(0, 0, 3 * np.sin(2 * np.pi * t / c.len)))], speed=14.)
    # stoop: climb two beats, fold, drop on the target with the talons thrown forward, then beat away
    a = .30; C("attack_1", .95, HOV, [(.0, dict(fl=v(46.))), (.12, dict(c=v(0, -.10, .18), b=v(0, -36, 0))), (.22, dict(c=v(0, -.04, .22), b=v(0, 40, 0), w1=v(24, -40, 0), w2=v(60, 10), hd=v(0, -30, 0), leg=v(0.))), (a, dict(c=v(0, .30, -.30), b=v(0, 10, 0), leg=v(100.), w1=v(40, 20, -20), w2=v(10, 0), hd=v(0, 10, 0))),
        (a + .10, dict(c=v(0, .26, -.34), b=v(0, -30, 0), leg=v(80.))), (.95, dict(c=v(0, 0, 0), b=HOV["b"], w1=HOV["w1"], w2=HOV["w2"], hd=HOV["hd"], leg=HOV["leg"]))], hits=[a], cancel=.6, layers=[flap(2, 44, 22)])
    C("hit", .4, HOV, [(.07, dict(c=v(.05, -.12, .06), b=v(20, -50, 25), hd=v(20, 0, 0))), (.4, dict(c=v(0, 0, 0), b=HOV["b"], hd=HOV["hd"]))], cancel=.22, layers=[flap(1, 50, 30)])
    C("stagger", .9, HOV, [(.15, dict(c=v(.1, -.25, -.20), b=v(40, -10, 60))), (.5, dict(c=v(.05, -.15, -.10), b=v(-10, -30, -20))), (.9, dict(c=v(0, 0, 0), b=HOV["b"]))], cancel=.7, layers=[flap(2, 50, 34)])
    def fall(t, P, c):
        k = 1 - smooth(.2, .9, t); P["ph"] = v(t * 40); P["fl"] = v(40 * k)
    C("death", 1.4, HOV, [(.15, dict(c=v(0, -.05, .1), b=v(10, -60, 30))), (.75, dict(c=v(.1, .1, -FLY + .10), b=v(40, 10, 160), w1=v(-5, 10, 0), w2=v(10, 0), leg=v(0.), hd=v(30, 30, 0))), (.9, dict(c=v(.1, .12, -FLY + .06), b=v(44, 4, 172))), (1.4, dict(c=v(.1, .12, -FLY + .055), b=v(44, 0, 176), hd=v(50, 40, 0)))], layers=[fall])
    C("howl", 1.2, HOV, [(.3, dict(hd=v(0, 0, 0), c=v(0, 0, .1))), (.5, dict(hd=v(0, -30, 0), w1=v(40, 20, -10))), (.9, dict(hd=v(0, -26, 0))), (1.2, dict(c=v(0, 0, 0), hd=HOV["hd"], w1=HOV["w1"]))], hits=[.5], cancel=.9, layers=[flap(3, 54, 30)])
    return reg
def hawk():
    s = Hawk(); b = MB(); g = np.random.default_rng(5); z = FLY; br, dk, pale, buff, bill = hx("#7b6f62"), hx("#3d3631"), hx("#e4dccb"), hx("#b9905e"), hx("#e0b84a")
    def wb(p):      # wing weights by span
        x = abs(p[0]); n = "R" if p[0] > 0 else "L"; a = smooth(.03, .09, x); e = smooth(.25, .33, x); return {"Body": 1 - a, f"Wing1.{n}": a * (1 - e), f"Wing2.{n}": a * e}
    # body, bib and back as one loft along y
    rows = [(-.13, .030, .030, .00), (-.08, .052, .050, .0), (-.02, .066, .070, -.005), (.04, .066, .072, -.002), (.09, .050, .060, .010), (.125, .036, .040, .030)]
    b.use("skin", br); R_ = [superring(v(0, y, z + dz), v(1,0,0), v(0,0,1), rx_, rz_ * 1.05, rz_ * .95, 2.2, seg=10) for y, rx_, rz_, dz in rows]; b.loft(R_, lambda p: {"Body": 1 - smooth(.08, .13, p[1]), "Neck": smooth(.08, .13, p[1])}, flip=True)
    for i in range(10): y = -.06 + .018 * i; b.use("skin", pale * g.uniform(.9, 1.05) if i % 2 else buff); b.tube([v(-.045, y, z - .055), v(0, y + .005, z - .071), v(.045, y, z - .055)], [.006] * 3, 3, "Body")
    # head with a hooked bill and a dark brow
    h = v(0, .165, z + .065); b.use("skin", br * 1.1); b.rock(h, I3, (.075, .085, .072), 1, "Head", seg=8, rings=3, jit=0); b.use("skin", pale); b.rock(h + v(0, .018, -.016), I3, (.062, .060, .045), 2, "Head", seg=7, rings=2, jit=0)
    b.use("skin", bill); b.tube([h + v(0, .035, .004), h + v(0, .062, .0), h + v(0, .078, -.012), h + v(0, .076, -.030)], [(.014, .016), (.011, .012), (.006, .008), .001], 5, "Head", tip=True)
    for k in (-1, 1): b.use("skin", dk * .4); b.rock(h + v(k * .030, .022, .010), I3, (.016, .016, .016), 1, "Head", seg=6, rings=2, jit=0); b.use("glow"); b.rock(h + v(k * .034, .026, .012), I3, (.008, .008, .008), 1, "Head", seg=5, rings=1, jit=0); b.use("skin", dk); b.tube([h + v(k * .012, .030, .028), h + v(k * .038, .018, .026), h + v(k * .046, -.005, .016)], [.007, .008, .004], 4, "Head")
    # wings: a thick sheet from shoulder to hand, then a fan of primaries that splay at the tip
    for k in (-1, 1):
        f = lambda u, t: (v(k * lerp(.04, .30, u), lerp(-.07 - .05 * u, .05 - .01 * u, t), z + .03 + .01 * np.sin(np.pi * t)), v(0, 0, 1))
        b.use("skin", br); b.sheet(f, 4, 2, .012, wb, rim=.8)
        for j in range(4): b.use("skin", (dk, br * .85, dk * 1.1, br)[j]); b.tube([v(k * (.06 + .06 * j), -.085 - .01 * j, z + .036), v(k * (.06 + .06 * j), -.12 - .012 * j, z + .036)], [(.024, .004), (.003, .002)], 3, wb, tip=True, up=(0, 0, 1))
        for i in range(6):
            a = np.radians(lerp(-62, 18, i / 5)); d = v(k * np.cos(a), np.sin(a), 0); p0 = v(k * .29, .02 - .022 * i, z + .035); l = (.16, .19, .21, .22, .21, .18)[i]; b.use("skin", (dk if i % 2 else br * .8)); b.tube([p0, p0 + d * l * .5, p0 + d * l], [(.022, .004), (.022, .004), (.006, .002)], 3, f"Wing2.{'R' if k > 0 else 'L'}", up=(0, 0, 1), tip=True)
        b.use("skin", bill); q = v(k * .035, .0, z - .07); b.tube([v(k * .035, .0, z - .03), q], [.010, .009], 4, f"Leg.{'R' if k > 0 else 'L'}"); [b.tube([q, q + v(x, .035, -.008)], [.005, .002], 3, f"Leg.{'R' if k > 0 else 'L'}", tip=True) for x in (-.012, 0, .012)]
    for i in range(7): a = np.radians(lerp(-28, 28, i / 6)); d = v(np.sin(a), -np.cos(a), 0); p0 = v(0, -.11, z + .01); b.use("skin", (br, dk)[i % 2]); b.tube([p0, p0 + d * .10, p0 + d * .19], [(.024, .004), (.022, .004), (.012, .002)], 3, "Tail", up=(0, 0, 1), tip=True)
    b.fix_closed(); b.paint(ao=.4, dist=.08, edge=.5, noise=.06, grad=(0, .5, .85))
    for f, m in zip(b.F, b.M):
        if b.mats[m] == "glow":
            for i in f: b.S[i] = np.ones(3)
    export_creature("enemies", "hawk", s.rig, {"body": b}, {"skin": dict(color="#ffffff", rough=.85), "glow": dict(color="#ffd27a", emit="#ffc04a", strength=.6)}, hawk_clips(s), s.solve, 1500, sharp=45.)

# ==== stormcaller posts =============================================================================================
class Post:
    def __init__(s, top=1.45):
        up = bone((0, 0, 1), (0, -1, 0)); s.top = top; s.rig = CRig([("Root", None, (0, 0, 0), up, .2), ("Body", "Root", (0, 0, .08), up, top * .6), ("Head", "Body", (0, 0, top), up, .3)]); z = v(0, 0, 0); s.STAND = dict(c=z, b=z, hd=z, lift=v(0.), sq=v(1.))
    def solve(s, P):
        """c body offset | b body lean (yaw spins the carving) | hd head ypr | lift head rises off the post"""
        r = s.rig; R, X = {"Root": r.R0["Root"]}, {"Root": v(0, 0, 0)}; D = eul(*P["b"]); R["Body"] = D @ r.R0["Body"]; X["Body"] = r.P["Body"] + P["c"]; R["Head"] = D @ eul(*P["hd"]) @ r.R0["Head"]; X["Head"] = X["Body"] + D @ (r.P["Head"] - r.P["Body"]) + v(0, 0, float(P["lift"][0]))
        return r.finish(R, X)
def post_clips(s, spin):
    reg = {}; S = s.STAND; C = lambda n, L, keys=(), **kw: Clip(n, L, S, sorted(keys), reg=reg, **kw)
    def hum(t, P, c): w = 2 * np.pi * t / c.len; P["lift"] = P["lift"] + v(.03 + .02 * np.sin(w)); P["hd"] = P["hd"] + v(spin * 360 * t / c.len, 2 * np.sin(2 * w), 2 * np.cos(2 * w))
    C("idle", 4.0, loop=True, layers=[hum])
    PU = [(.10, dict(lift=v(-.02), hd=v(-20, 0, 0), b=v(0, 0, 0))), (.22, dict(lift=v(.16), hd=v(40, 0, 0), b=v(0, -3, 0))), (.32, dict(lift=v(.10), hd=v(60, 0, 0))), (.6, dict(lift=v(0.), hd=v(0, 0, 0), b=v(0, 0, 0)))]
    C("pulse", .6, PU, hits=[.22], cancel=.4); C("attack_1", .6, PU, hits=[.22], cancel=.4)
    C("hit", .35, [(.06, dict(b=v(0, -4, 3), lift=v(-.03))), (.35, dict(b=v(0, 0, 0), lift=v(0.)))], cancel=.2)
    C("death", 1.2, [(.2, dict(lift=v(.12), hd=v(30, 10, 0))), (.5, dict(lift=v(-.04), hd=v(50, 40, 30), b=v(0, 6, 4))), (.9, dict(c=v(0, 0, -.30), b=v(0, 9, 6), lift=v(-.20), hd=v(60, 70, 50))), (1.2, dict(c=v(0, 0, -.32), b=v(0, 10, 6), lift=v(-.22)))])
    return reg
def carved(b, s, wood, seg=8, h=None):
    """the shared post: a split stake with a flared foot, banded and notched"""
    h = h or s.top; g = np.random.default_rng(3); W = "Body"; rows = [(.0, .16), (.05, .14), (.16, .095), (.5, .085), (.9, .080), (h - .12, .078), (h - .05, .090)]
    b.use("skin", wood); b.loft([superring(v(0, 0, z), v(1,0,0), v(0,1,0), r, r, None, 2.4, seg=seg) + np.r_[[g.uniform(-.006, .006, 3) for _ in range(seg)]] * (z > .1) for z, r in rows], W)
    for z in (.30, .62, h - .20): b.use("skin", wood * .55); b.tube([v(np.cos(a) * .092, np.sin(a) * .092, z + .012 * np.sin(3 * a)) for a in np.linspace(0, 2 * np.pi, 13)], [.014] * 13, 4, W)
    for i in range(5): a = i * 2 * np.pi / 5 + .3; b.use("skin", wood * .7); b.block(v(np.cos(a) * .15, np.sin(a) * .15, .035), rz(np.degrees(a)), (.07, .05, .07), .3, W, lite=True)
def spark_post():
    s = Post(); b = MB(); wood, cop, dk = hx("#6a5848"), hx("#b06a3c"), hx("#2b2522"); carved(b, s, wood)
    for z in (.45, .80): b.use("glow"); [b.block(v(np.cos(a) * .086, np.sin(a) * .086, z), rz(np.degrees(a)), (.012, .028, .10), .2, "Body", lite=True) for a in np.linspace(0, 2 * np.pi, 4, endpoint=False) + .4]
    T = s.top; H = "Head"; b.use("metal", cop); b.tube([v(0, 0, T - .06), v(0, 0, T + .02)], [.07, .06], 8, H)
    for k in range(3):    # three copper tines bent round a caged spark
        a = k * 2 * np.pi / 3; e = v(np.cos(a), np.sin(a), 0); b.use("metal", cop); b.tube([v(0, 0, T) + e * .04, v(0, 0, T + .08) + e * .14, v(0, 0, T + .26) + e * .13, v(0, 0, T + .40) + e * .03], [.016, .014, .012, .004], 5, H, tip=True)
    b.use("glow"); b.rock(v(0, 0, T + .20), I3, (.13, .13, .16), 2, H, seg=8, rings=3, jit=.12); b.use("metal", dk); b.tube([v(np.cos(a) * .10, np.sin(a) * .10, T + .06) for a in np.linspace(0, 2 * np.pi, 13)], [.012] * 13, 4, H)
    b.fix_closed(); b.paint(ao=.5, dist=.12, edge=.6, noise=.07, ground=True, grad=(0, .4, .85)); keep(b)
    export_creature("enemies", "spark_post", s.rig, {"body": b}, {"skin": dict(color="#ffffff", rough=.9), "metal": dict(color="#ffffff", rough=.4, metal=.6), "glow": dict(color="#b9c8ff", emit="#9fb4ff", strength=1.1)}, post_clips(s, 1), s.solve, 1500, sharp=40.)
def mending_post():
    s = Post(1.30); b = MB(); wood, leaf, rope = hx("#7a6a54"), hx("#6f8a4c"), hx("#b39a6a"); carved(b, s, wood); g = np.random.default_rng(4)
    for i in range(7): a = i * 2 * np.pi / 7; z = .35 + .09 * i; e = v(np.cos(a), np.sin(a), 0); b.use("skin", leaf * g.uniform(.8, 1.1)); b.tube([e * .08 + v(0, 0, z), e * .15 + v(0, 0, z + .05), e * .16 + v(0, 0, z + .13)], [(.03, .006), (.035, .006), .002], 3, "Body", up=e, tip=True)
    T = s.top; H = "Head"; b.use("skin", wood * 1.1); b.loft([superring(v(0, 0, T + z), v(1,0,0), v(0,1,0), r, r, None, 2., seg=10) for z, r in ((-.04, .07), (.02, .15), (.08, .21), (.10, .19), (.06, .15))], H, cap1=True)
    b.use("glow"); b.rock(v(0, 0, T + .10), I3, (.30, .30, .07), 1, H, seg=10, rings=2, jit=0)
    for i in range(5):   # hanging charms
        a = i * 2 * np.pi / 5 + .6; e = v(np.cos(a), np.sin(a), 0); p = e * .20 + v(0, 0, T + .06); b.use("skin", rope); b.tube([p, p + v(0, 0, -.14)], [.005, .005], 3, H); b.use("glow" if i % 2 else "skin", 1. if i % 2 else leaf); b.rock(p + v(0, 0, -.16), I3, (.035, .035, .05), i, H, seg=5, rings=2, jit=0)
    b.fix_closed(); b.paint(ao=.5, dist=.12, edge=.6, noise=.07, ground=True, grad=(0, .4, .85)); keep(b)
    export_creature("enemies", "mending_post", s.rig, {"body": b}, {"skin": dict(color="#ffffff", rough=.9), "glow": dict(color="#7ee8c8", emit="#4fd6b0", strength=1.)}, post_clips(s, -.5), s.solve, 1500, sharp=40.)
def keep(b):
    for f, m in zip(b.F, b.M):
        if b.mats[m] == "glow":
            for i in f: b.S[i] = np.ones(3)
ALL = dict(hawk=hawk, spark_post=spark_post, mending_post=mending_post)
if __name__ == "__main__":
    for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL): bl.reset(); ALL[n]()
