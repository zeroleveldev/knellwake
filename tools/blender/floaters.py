"""Hovering enemies. blender -b --python tools/blender/floaters.py -- [wisp]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.floater import *
from kw.foe import hx
I3 = np.eye(3)
def wisp_clips(s):
    reg = {}; S = s.STAND; B = pose(S, c=v(0, 0, 0), b=v(0, 8, 0), hd=v(0, 2, 0))
    def C(name, L, keys, per=1.6, amp=1., **kw):
        n = max(1, round(L / per))
        def lay(t, P, c):
            w = 2 * np.pi * n * t / c.len; k = 1 - P.get("dead", v(0.))[0]; P["ph"] = v(w); P["c"] = P["c"] + v(.025 * np.sin(w * .5 if n % 2 == 0 else w), 0, .045 * np.sin(w)) * amp * k; P["ha"] = P["ha"] + v(0, 0, .03 * np.sin(w - .9)) * k; P["hb"] = P["hb"] + v(0, 0, .03 * np.sin(w - 1.5)) * k; P["b"] = P["b"] + v(0, 0, 3 * np.sin(w)) * amp * k
        base = kw.pop("base", B); return Clip(name, L, base, sorted(keys.items()), reg=reg, layers=[lay], **kw)
    C("idle", 3.2, {1.0: dict(hd=v(-18, 4, 8)), 1.6: dict(hd=v(-20, 4, 10)), 2.4: dict(hd=v(14, 0, -6))}, loop=True)
    C("walk", 1.6, {}, loop=True, speed=1.6, base=pose(B, b=v(0, 18, 0), hd=v(0, -10, 0), tl=v(-20, 0), ha=v(0, .04, -.04), hb=v(0, .04, .02)))
    C("run", .9, {}, per=.9, amp=.7, loop=True, speed=5., base=pose(B, b=v(0, 38, 0), hd=v(0, -28, 0), tl=v(-42, 0), wv=v(9.), c=v(0, 0, -.12), ha=v(-.04, -.16, -.10), hb=v(.04, -.22, -.06)))
    a = .60; C("attack_1", 1.25, {.38: dict(c=v(0, -.16, .06), b=v(26, -8, 0), ha=v(.06, -.34, .26), rr=v(0, -50, 0), hb=v(.06, .10, .04), tl=v(14, 0)), .50: dict(c=v(0, -.20, .08), b=v(30, -10, 0), ha=v(.07, -.38, .28)), a: dict(c=v(0, .26, -.04), b=v(-22, 22, 0), ha=v(-.22, .34, .06), rr=v(0, 10, 0), hb=v(-.10, -.16, .02), tl=v(-34, 0)), .70: dict(c=v(0, .28, -.06), b=v(-30, 24, 0), ha=v(-.36, .24, -.10)), .92: dict(ha=v(-.2, .1, -.1), tl=v(12, 0)), 1.25: B}, hits=[a], cancel=.95)      # lantern swing
    a = .75; C("attack_2", 1.45, {.30: dict(ha=v(-.22, .10, .12), hb=v(.22, .10, .12), b=v(0, 16, 0), hd=v(0, 10, 0), c=v(0, 0, -.10)), .60: dict(c=v(0, -.14, .16), b=v(0, -16, 0), hd=v(0, -14, 0), ha=v(-.14, -.10, .30), hb=v(.14, -.10, .30), sp=v(24.), tl=v(16, 0)), a: dict(c=v(0, .14, .04), b=v(0, 22, 0), hd=v(0, 0, 0), ha=v(-.22, .34, .06), hb=v(.22, .34, .06), rr=v(0, -70, 0), lr=v(0, -70, 0), sp=v(0.), tl=v(-30, 0)), .95: dict(ha=v(-.20, .34, .04), hb=v(.20, .34, .04), c=v(0, .05, .05)), 1.45: B}, hits=[a], cancel=1.1)      # fog bolt
    a = .95; C("attack_3", 1.75, {.45: dict(c=v(0, 0, -.22), b=v(0, 26, 0), hd=v(0, 22, 0), ha=v(-.30, -.06, -.06), hb=v(.30, -.06, -.06), sp=v(-10.)), .80: dict(c=v(0, 0, -.26), b=v(0, 30, 0), hd=v(0, 26, 0)), a: dict(c=v(0, 0, .30), b=v(0, -14, 0), hd=v(0, -24, 0), ha=v(.34, -.10, .40), hb=v(-.34, -.10, .40), rr=v(0, -60, 0), lr=v(0, -60, 0), sp=v(58.), wv=v(12.)), 1.12: dict(c=v(0, 0, .34), sp=v(50.)), 1.35: dict(ha=v(.2, 0, .1), hb=v(-.2, 0, .1), sp=v(14.)), 1.75: B}, hits=[a], cancel=1.35)      # burst
    C("hit", .45, {.08: dict(c=v(.04, -.22, .06), b=v(14, -22, -10), hd=v(16, -18, 10), tl=v(34, 0), ha=v(.1, .1, .12), hb=v(-.1, .1, .10)), .24: dict(b=v(-4, 10, 4), tl=v(-10, 0)), .45: B}, cancel=.22)
    C("stagger", 1.1, {.12: dict(c=v(.08, -.30, .04), b=v(30, -30, -22), hd=v(24, -20, 16), tl=v(44, 12), ha=v(.16, .1, .2), hb=v(-.16, .1, .14)), .45: dict(c=v(.12, -.24, -.30), b=v(-30, 26, 14), hd=v(-20, 26, -10), tl=v(-16, -8), ha=v(.05, 0, -.22), hb=v(-.05, 0, -.26)), .75: dict(c=v(.04, -.1, -.22), b=v(-10, 24, 4)), 1.1: B}, cancel=.9)
    C("howl", 1.8, {.35: dict(c=v(0, 0, -.12), b=v(0, 22, 0), hd=v(0, 18, 0), ha=v(-.2, 0, .04), hb=v(.2, 0, .04)), .70: dict(c=v(0, 0, .20), b=v(0, -12, 0), hd=v(0, -30, 0), ha=v(.16, -.1, .34), hb=v(-.16, -.1, .34), sp=v(30.), wv=v(11.)), 1.25: dict(hd=v(0, -32, 4), c=v(0, 0, .22), sp=v(26.)), 1.8: B}, hits=[.7], cancel=1.4, per=.9)
    k = C("death", 1.7, {.15: dict(c=v(0, -.14, .16), b=v(0, -24, 0), hd=v(0, -34, 0), ha=v(.2, 0, .3), hb=v(-.2, 0, .3), sp=v(40.)), .50: dict(c=v(0, -.05, -.20), b=v(20, 10, 10), hd=v(10, 20, 0), sp=v(10.)), .95: dict(c=v(0, .0, -.98), b=v(40, 62, 12), hd=v(0, 22, 14), tl=v(80, 0), sp=v(16.), wv=v(2.), ha=v(.10, .02, .02), hb=v(-.1, .10, .0), hf=v(0.)), 1.10: dict(c=v(0, .02, -1.10), b=v(44, 78, 12), tl=v(125, 0), sp=v(6.), ha=v(.1, -.10, .06), hb=v(-.1, -.10, .02)), 1.7: dict(c=v(0, .02, -1.13), b=v(44, 82, 12), tl=v(130, 0), sp=v(4.), wv=v(.5))}); lay0 = k.layers[0]
    def still(t, P, c): f = 1 - smooth(.5, 1., t); Q = {a: x.copy() for a, x in P.items()}; lay0(t, P, c); [P.__setitem__(a, lerp(Q[a], P[a], f)) for a in ("c", "b", "ha", "hb")]
    k.layers = [still]; return reg
def wisp():
    s = Float(); b = MB(); g = np.random.default_rng(7); z = s.z; cl, dk, pale = hx("#7f8b86"), hx("#2a3231"), hx("#c9d4c8")
    # ragged shroud: shoulders to waist, open at the front over a burning core
    A = np.linspace(112, 428, 15); rows = [(.34, .085, .075), (.27, .150, .100), (.20, .215, .130), (.08, .215, .145), (-.06, .200, .145), (-.18, .215, .165)]
    O = [b.ring([v(np.cos(np.radians(a)) * rx_ * (1 + .05 * np.sin(a * .2)), np.sin(np.radians(a)) * ry_, z + h + (.02 * np.sin(a * .12 + i) if i > 2 else 0)) for a in A], "Body") for i, (h, rx_, ry_) in enumerate(rows)]; f0 = len(b.F); b.use("skin", cl); [b.bridge(O[i], O[i+1], closed=False) for i in range(5)]; b.orient(f0, lambda m: v(0, 0, m[2]))
    I_ = [b.ring([b.V[i] * v(.90, .90, 1) for i in r], "Body", .35) for r in O]; f0 = len(b.F); [b.bridge(I_[i], I_[i+1], closed=False) for i in range(5)]; b.orient(f0, lambda m: m * v(2, 2, 1)); b.use("skin", cl * .8); [b.bridge([r[e] for r in I_], [r[e] for r in O], closed=False, flip=e == 0) for e in (0, -1)]
    tw = tail_w(s)
    for i, (x, y) in enumerate(s.tails):      # hanging strips
        th = np.arctan2(y, x); T = v(-np.sin(th), np.cos(th), 0); n = v(np.cos(th), np.sin(th), 0); c0 = v(x * 1.02, y * .96, s.tb + .05); b.use("skin", cl * g.uniform(.75, 1.05)); pr = None
        for j in range(6): t = j / 5; hw = lerp(.105, .035, t ** 1.4) * (1 + .12 * np.sin(j * 2.1 + i)); c = c0 + v(0, 0, -t * .88) + n * .05 * np.sin(t * 2.5); r = b.ring([c - T * hw + n * .008, c + n * .030, c + T * hw + n * .008, c - n * .004], tw(i), 1 - .45 * t); pr is not None and b.bridge(pr, r); pr = r; j == 0 and b.cap(r, flip=True)
        b.cap(pr, peak=c + v(0, 0, -.12), w=f"Tail{i+1}_{s.seg}")
    # hood, empty but for two pale lights
    H = v(0, .02, z + .30); hs = [(.135, .100, .00), (.09, .122, .0), (.02, .130, .0), (-.06, .118, .004), (-.125, .078, .012), (-.19, .030, .010)]; AA = np.linspace(-138, 138, 11)
    R = [b.ring([H + v(np.sin(np.radians(a)) * r * .95, y - .04 * (abs(a) / 138) ** 2 * (y > .05), .145 + dz + np.cos(np.radians(a)) * r * 1.25) for a in AA], "Head") for y, r, dz in hs]; f0 = len(b.F); b.use("skin", cl * 1.06); [b.bridge(R[i], R[i+1], closed=False) for i in range(5)]; b.cap(R[-1], peak=H + v(0, -.24, .13)); b.orient(f0, lambda m: H + v(0, 0, .14))
    inn = [b.ring([H + v(0, 0, .14) + (b.V[i] - H - v(0, 0, .14)) * .95 - v(0, .012, 0) for i in r], "Head", .3) for r in R[:3]]; f0 = len(b.F); [b.bridge(inn[i], inn[i+1], closed=False) for i in range(2)]; b.orient(f0, lambda m: m * 2 - H - v(0, 0, .14)); b.bridge(inn[0], R[0], closed=False)
    b.use("skin", dk * .45); b.rock(H + v(0, -.01, .13), I3, (.20, .18, .26), 2, "Head", seg=8, rings=4, jit=.03); b.use("glow"); [b.rock(H + v(k * .038, .076, .155), rz(-k * 20) @ ry(-k * 14), (.036, .02, .022), 1, "Head", seg=6, rings=2, jit=0) for k in (-1, 1)]
    b.use("glow"); b.crystal(v(0, .02, z - .12), (0, 0, 1), .38, .062, 7, "Body", seed=3, root=.35); [b.crystal(v(k * .05, .03, z + .02), (k * .5, .1, 1), .16, .022, 5, "Body", seed=k + 4) for k in (-1, 1)]      # the drowned flame
    for n, k in (("L", -1), ("R", 1)):      # spectral hands
        P = s.rig.P[f"Hand.{n}"]; w = f"Hand.{n}"; b.use("skin", pale * .9); b.loft([superring(P + v(0, y, 0), v(1, 0, 0), v(0, 0, 1), hw, h, None, 2.2, seg=7) for y, hw, h in ((-.15, .012, .012), (-.06, .028, .024), (.0, .040, .022), (.05, .048, .020), (.075, .040, .014))], w, flip=True)
        for i in range(4): x = (i - 1.5) * .024; l = (.95, 1.1, 1.05, .85)[i]; b.tube([P + v(x, .065, 0), P + v(x * 1.25, .12 * l, .006), P + v(x * 1.3, .165 * l, -.030), P + v(x * 1.2, .175 * l, -.075)], [.012, .011, .009, .001], 4, w, tip=True)
        b.tube([P + v(-k * .035, .01, 0), P + v(-k * .075, .05, -.01), P + v(-k * .08, .09, -.035)], [.012, .010, .001], 4, w, tip=True)
        b.use("skin", cl * .85); b.loft([superring(P + v(0, y, dz), v(1, 0, 0), v(0, 0, 1), hw, h, h * 1.5, 2., seg=8) for y, hw, h, dz in ((-.17, .030, .03, 0), (-.10, .052, .042, -.01), (-.03, .062, .046, -.02))], w, flip=True, cap1=False); b.use("skin", dk); b.cap(list(range(len(b.V) - 8, len(b.V))), flip=True)
    P = s.rig.P["Hand.R"] + v(0, .12, -.10); w = "Hand.R"; m = hx("#8d7a52")      # lantern
    b.use("metal", m); b.tube([P + v(0, 0, .02), P + v(0, 0, -.05)], [.006, .006], 4, w); b.loft([P + np.stack([np.cos(ang(6)) * r, np.sin(ang(6)) * r, np.full(6, h)], 1) for h, r in ((-.095, .078), (-.080, .074), (-.045, .020))], w); b.loft([P + np.stack([np.cos(ang(6)) * r, np.sin(ang(6)) * r, np.full(6, h)], 1) for h, r in ((-.275, .055), (-.262, .075), (-.245, .070))], w)
    for a in ang(6): b.tube([P + v(np.cos(a) * .066, np.sin(a) * .066, -.25), P + v(np.cos(a) * .070, np.sin(a) * .070, -.085)], .006, 4, w)
    b.use("glow"); b.rock(P + v(0, 0, -.17), I3, (.085, .085, .13), 4, w, seg=7, rings=3, jit=.08)
    b.fix_closed(); b.paint(ao=.45, dist=.18, edge=.5, noise=.05)
    for f, i in zip(b.F, b.M):
        if b.mats[i] == "glow":
            for q in f: b.S[q] = np.ones(3)
    export_creature("enemies", "wisp", s.rig, {"body": b}, {"skin": dict(color="#ffffff", rough=.9), "metal": dict(color="#ffffff", rough=.4, metal=.6), "glow": dict(color="#8fe0c6", emit="#62d6b4", strength=.9)}, wisp_clips(s), s.solve, 4000, sharp=40.)
ALL = dict(wisp=wisp)
if __name__ == "__main__":
    for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL): bl.reset(); ALL[n]()
