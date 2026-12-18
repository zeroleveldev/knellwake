"""Crawlers. blender -b --python tools/blender/bugs.py -- [scarab shardling]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.bug import *
from kw.foe import hx
I3 = np.eye(3)
def keep_glow(b):
    for f, i in zip(b.F, b.M):
        if b.mats[i] == "glow":
            for q in f: b.S[q] = np.ones(3)
def scarab():
    s = Bug(z=.36, hips=((.17, .22), (.23, .02), (.20, -.20)), feet=((.44, .56), (.66, .02), (.52, -.56)), knee=.20, head=(.36, -.03), wing=(.03, .16, .17), abd=-.10, jaw=(.085, .14)); z = s.z; b = MB(); g = np.random.default_rng(3)
    sh, hi, dk, gold, salt = [hx(c) for c in ("#3f8a8c", "#8ccbb4", "#38322d", "#b98a3e", "#d9d2c0")]
    b.use("skin", dk * 1.7); b.loft([superring((0, y, z + dz), v(1, 0, 0), v(0, 0, 1), w_, u, d, 2.3, seg=12) for y, dz, w_, u, d in ((-.46, .02, .06, .05, .05), (-.38, .02, .18, .10, .10), (-.15, .0, .28, .14, .15), (.08, .0, .27, .13, .15), (.24, .0, .20, .11, .12), (.32, -.01, .12, .08, .08))], lambda p: {"Abdomen": smooth(-.02, -.22, p[1]), "Body": 1 - smooth(-.02, -.22, p[1])}, flip=True)
    for i in range(4): y = -.36 + .13 * i; b.use("skin", gold * .7); P = superring((0, y, z - .0), v(1, 0, 0), v(0, 0, 1), .285 * np.sqrt(1 - (y / .55) ** 2) + .01, .12, .155, 2.3, seg=12); b.tube([P[j] for j in (7, 8, 9, 10, 11)], [(.012, .03)] * 5, 4, "Body" if y > -.1 else "Abdomen", up=(0, 0, 1))
    for n, k in (("L", -1), ("R", 1)):      # wing cases: thick ridged half-shells
        def f(u_, t): a = np.radians(lerp(2, 100, u_)); y = lerp(.20, -.54, t); r = np.sin(np.pi * (.16 + .80 * t) ** .85) ** .55; rd = .012 * np.cos(u_ * 6 * np.pi); p = v(k * np.sin(a) * (.315 * r + rd), y, z + .035 + np.cos(a) * (.205 * r + rd)); return p, v(k * np.sin(a), (t - .4) * .9, np.cos(a) * 1.3)
        b.use("metal_s", sh); v0 = len(b.V); O, I_ = b.sheet(f, 6, 6, .018, f"Wing.{n}", rim=gold)
        for j, row in enumerate(O):
            for i, q in enumerate(row): b.S[q] = b.S[q] * lerp(1., hi / sh * .9, .7 * (i % 2)) * lerp(1.1, .75, j / 6)
        b.use("skin", hx("#c9b27a") * .8); b.sheet(lambda u_, t: (v(k * lerp(.02, .24, u_) * np.sin(np.pi * (.2 + .7 * t)), lerp(.14, -.50, t), z + .17 - .10 * u_), v(0, 0, 1)), 2, 3, .004, f"Wing.{n}")
    b.use("metal_s", sh * 1.05); O, _ = b.sheet(lambda u_, t: (v(np.sin(np.radians(lerp(-98, 98, u_))) * lerp(.215, .295, t), lerp(.40, .17, t), z + .01 + np.cos(np.radians(lerp(-98, 98, u_))) * lerp(.14, .225, t)), v(np.sin(np.radians(lerp(-98, 98, u_))), .5, np.cos(np.radians(lerp(-98, 98, u_))))), 10, 2, .022, "Body", rim=gold)   # pronotum
    b.use("glow"); b.rock(v(0, .27, z + .225), rx(-20), (.10, .10, .035), 2, "Body", seg=6, rings=2, jit=0)      # sun disc
    for a in range(0, 360, 60): q = np.radians(a); b.use("metal", gold); p = v(0, .27, z + .215) + rx(-20) @ v(np.cos(q) * .062, np.sin(q) * .062, 0); b.tube([p, p + rx(-20) @ v(np.cos(q), np.sin(q), .2) * .05], [.012, .002], 4, "Body", tip=True)
    H = s.rig.P["Head"]; b.use("metal_s", sh * .9); b.loft([superring(H + v(0, y, dz), v(1, 0, 0), v(0, 0, 1), w_, u, d, 2.6, seg=10) for y, dz, w_, u, d in ((-.04, .02, .13, .09, .07), (.05, .01, .16, .085, .06), (.13, -.005, .15, .055, .045), (.19, -.02, .10, .025, .03))], "Head", flip=True)
    for i in range(5): x = (i - 2) * .045; b.use("metal", gold); b.tube([H + v(x, .16 - abs(x) * .3, -.01), H + v(x * 1.2, .235 - abs(x) * .4, .015)], [(.022, .012), .004], 4, "Head", tip=True)
    b.use("metal", gold * .9); b.tube([H + v(0, .06, .07), H + v(0, .12, .17), H + v(0, .10, .28), H + v(0, .02, .36)], [.040, .030, .020, .003], 6, "Head", tip=True)      # horn
    for n, k in (("L", -1), ("R", 1)):
        b.use("glow"); b.rock(H + v(k * .125, .075, .025), I3, (.045, .055, .045), 1, "Head", seg=6, rings=2, jit=0); J = s.rig.P[f"Jaw.{n}"]; b.use("skin", dk * 1.5); b.tube([J + v(0, -.03, 0), J + v(k * .055, .06, -.005), J + v(k * .035, .155, -.005), J + v(-k * .035, .21, .0)], [(.030, .022), (.030, .020), (.020, .015), .002], 5, f"Jaw.{n}", tip=True); b.tube([J + v(k * .03, .10, 0), J + v(-k * .015, .125, 0)], [.014, .002], 4, f"Jaw.{n}", tip=True)
        b.use("skin", dk); b.tube([H + v(k * .10, .12, .0), H + v(k * .19, .20, .06), H + v(k * .23, .31, .05)], [.009, .007, .012], 4, "Head")
    for l in s.legs:
        _, nm, k, f, a, bb, R1, R2, h, m = l; w = weight_leg(s, l); b.use("skin", dk * 1.8); d = norm(f - m); b.tube([h - v(k * .05, 0, 0), lerp(h, m, .4), m, lerp(m, f, .25), lerp(m, f, .8), f], [(.040, .032), (.050, .036), (.030, .028), (.034, .024), (.018, .016), .004], 6, w, up=(0, 1, 0), tip=True)
        b.use("metal_s", sh * .9); b.tube([lerp(h, m, .15) + v(0, 0, .022), lerp(h, m, .55) + v(0, 0, .028), m + v(0, 0, .018)], [(.030, .016), (.040, .018), .006], 4, f"Leg{nm}", up=(0, 0, 1), tip=True)
        for t in (.35, .55, .72): p = lerp(m, f, t); b.use("skin", gold * .8); b.tube([p, p + norm(v(k * .7, np.sign(f[1] + .01) * .5, -.2)) * .05], [.010, .001], 3, f"Shin{nm}", tip=True)
    for i in range(12): a = g.uniform(-70, 70); y = g.uniform(-.40, .10); n = "R" if a > 0 else "L"; r = np.sin(np.pi * (.16 + .8 * (.2 - y) / .74) ** .85) ** .55; q = np.radians(a); b.use("skin", salt * g.uniform(.8, 1.05)); b.rock(v(np.sin(q) * .325 * r, y, z + .045 + np.cos(q) * .215 * r), I3, (.05, .06, .04), i, f"Wing.{n}", seg=5, rings=2)      # salt crust
    b.fix_closed(); b.paint(ao=.5, dist=.15, edge=.6, noise=.05, ground=True, grad=(0, .3, .85)); keep_glow(b); d = dict(color="#ffffff", rough=.32, metal=.45)
    export_creature("enemies", "scarab", s.rig, {"body": b}, {"skin": dict(color="#ffffff", rough=.7), "metal": d, "metal_s": d, "glow": dict(color="#ffc24a", emit="#ffa51f", strength=1.2)}, clips(s, dict(walk=(1.3, .62), run=(4.6, .34), dead_z=-.10)), s.solve, 4000, sharp=36.)

def shardling():
    s = Bug(z=.46, hips=((.12, .13), (.12, -.13)), feet=((.44, .42), (.46, -.44)), knee=.24, head=(.18, .06), wing=(.10, -.02, .10), abd=-.14, jaw=(.06, .10)); z = s.z; b = MB(); g = np.random.default_rng(12)
    vi, pale, dk = hx("#7d6bb0", .8), hx("#b4b0cc"), hx("#3d3560")
    b.use("skin", dk * 1.3); b.rock(v(0, 0, z), I3, (.30, .40, .26), 3, "Body", seg=7, rings=3, jit=.14); b.use("glow"); b.rock(v(0, .06, z + .06), I3, (.20, .22, .24), 5, "Body", seg=6, rings=2, jit=.12)
    for i in range(11):      # a standing cluster like a burst geode
        a = i * 2.4; r = .05 + .012 * i; p = v(np.cos(a) * r, np.sin(a) * r * 1.2 - .03, z + .08); l = .46 - .025 * i; b.use("glow" if i % 4 == 1 else "skin", 1. if i % 4 == 1 else lerp(vi, pale, g.uniform())); b.crystal(p, (np.cos(a) * .10 * i ** .7, np.sin(a) * .10 * i ** .7 - .15, 1), l, .050 - .0015 * i, 5, "Body", seed=i)
    for i, (d, l) in enumerate((((0, -1, .35), .34), ((.45, -1, .2), .24), ((-.45, -1, .2), .24))): b.use("skin", lerp(vi, pale, .3 * i)); b.crystal(v(0, -.14, z + .0), d, l, .050, 5, "Abdomen", seed=i)
    for n, k in (("L", -1), ("R", 1)):      # side plates flare open like wing cases
        for i, (d, l, r_) in enumerate((((k * .9, -.35, .55), .34, .052), ((k * 1, .25, .35), .26, .044), ((k * .75, -.9, .2), .24, .040))): b.use("skin" if i != 1 else "glow", lerp(vi, pale, .35) if i != 1 else 1.); b.crystal(s.rig.P[f"Wing.{n}"] - v(k * .02, 0, .02), d, l, r_, 5, f"Wing.{n}", seed=i + 3)
        J = s.rig.P[f"Jaw.{n}"]; b.use("skin", pale); b.crystal(J, (k * .35, 1, -.15), .22, .030, 4, f"Jaw.{n}", seed=2, root=.35); b.crystal(J + v(k * .02, .0, .03), (k * .6, .8, .4), .12, .020, 4, f"Jaw.{n}", seed=4)
    H = s.rig.P["Head"]; b.use("skin", vi * .9); b.rock(H + v(0, .02, 0), rx(-10), (.20, .22, .16), 8, "Head", seg=6, rings=3, jit=.12); b.use("glow"); b.rock(H + v(0, .115, .02), I3, (.075, .05, .075), 2, "Head", seg=6, rings=2, jit=0)      # a single cold eye
    for x, l in ((-.05, .16), (.0, .22), (.05, .16)): b.use("skin", lerp(vi, pale, .5)); b.crystal(H + v(x, .0, .06), (x * 5, -.2, 1), l, .024, 4, "Head", seed=int(l * 99))
    for l in s.legs:
        _, nm, k, f, a, bb, R1, R2, h, m = l; b.use("skin", vi); b.crystal(h, m - h, a * 1.08, .042, 5, f"Leg{nm}", seed=1, root=.1); b.use("skin", pale); b.crystal(m + norm(m - f) * .10, f - m, bb + .10, .046, 5, f"Shin{nm}", seed=3, root=0); b.use("glow"); b.rock(m, I3, (.055, .055, .055), 2, f"Shin{nm}", seg=5, rings=1, jit=.1)
    b.fix_closed(); b.paint(ao=.5, dist=.15, edge=.9, noise=.08, ground=True, grad=(0, .3, .85)); keep_glow(b)
    export_creature("enemies", "shardling", s.rig, {"body": b}, {"skin": dict(color="#ffffff", rough=.22, metal=.2), "glow": dict(color="#d08cff", emit="#b964ff", strength=.9)}, clips(s, dict(walk=(1.5, .70), run=(4.8, .42), spin=True, crumble=True)), s.solve, 4000, sharp=12.)
ALL = dict(scarab=scarab, shardling=shardling)
if __name__ == "__main__":
    for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL): bl.reset(); ALL[n]()
