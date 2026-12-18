"""Flying serpent rig and the prism wyrmlet. blender -b --python tools/blender/wyrm.py"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.creature import *
from kw.foe import hx
I3 = np.eye(3); Z = 1.25; NB, NT = 4, 7; SL, TL = .115, .155
class Wyrm:
    def __init__(s):
        fw, bk, up = bone((0, 1, 0)), bone((0, -1, 0)), (0, 0, 1); B = [("Root", None, (0, 0, 0), fw, .2), ("Body", "Root", (0, 0, Z), fw, .2)]
        for i in range(NB): B.append((f"Neck{i+1}", f"Neck{i}" if i else "Body", (0, .14 + SL * i, Z), fw, SL))
        B += [("Head", f"Neck{NB}", (0, .14 + SL * NB, Z), fw, .25), ("Jaw", "Head", (0, .16 + SL * NB, Z - .03), fw, .2)]
        for i in range(NT): B.append((f"Tail{i+1}", f"Tail{i}" if i else "Body", (0, -.12 - TL * i, Z), bk, TL))
        for n, k in (("L", -1), ("R", 1)):
            B += [(f"Wing.{n}", "Body", (k * .08, .08, Z + .06), frame_y(v(k, 0, 0), v(0, 0, 1)), .42), (f"WingTip.{n}", f"Wing.{n}", (k * .50, .08, Z + .06), frame_y(v(k, 0, 0), v(0, 0, 1)), .55), (f"Claw.{n}", "Body", (k * .09, .10, Z - .07), bone((0, 0, -1), (0, 1, 0)), .16)]
        s.rig = CRig(B); z = v(0, 0, 0); s.STAND = dict(c=z, b=z, nk=v(0, 0), hd=z, jaw=v(3.), tl=v(0, 0), cu=v(0, 0), wg=v(0, 0), sw=v(0.), fl=v(0.), cl=v(0.), wv=v(1.))
        # wg wing (dihedral, tip dihedral) | sw sweep back | fl flap amplitude | nk neck (pitch per bone, yaw per bone) | cu neck S-curve (first half, second half) | tl tail (pitch, yaw) per bone | wv wave | cl claw swing
    def solve(s, P):
        r = s.rig; R, X = {"Root": r.R0["Root"]}, {"Root": v(0, 0, 0)}; D = eul(*P["b"]); R["Body"] = D @ r.R0["Body"]; X["Body"] = r.P["Body"] + P["c"]; ph = float(P.get("ph", v(0.))[0]); wv = float(P["wv"][0]); Q = D
        for i in range(NB): Q = Q @ eul(P["nk"][1] + wv * 3 * np.sin(ph - i * .5), P["nk"][0] + P["cu"][0 if i < NB // 2 else 1], 0); R[f"Neck{i+1}"] = Q @ r.R0[f"Neck{i+1}"]
        R["Head"] = slerpm(Q, eul(D_yaw(D), 0, 0), .75) @ eul(*P["hd"]) @ r.R0["Head"]; R["Jaw"] = R["Head"] @ rx(-float(P["jaw"][0])); Q = D
        for i in range(NT): Q = Q @ eul(P["tl"][1] + wv * 9 * np.sin(ph - 1.2 - i * .8), P["tl"][0] + wv * 3 * np.sin(2 * ph - i * .7), 0); R[f"Tail{i+1}"] = Q @ r.R0[f"Tail{i+1}"]
        f = float(P["fl"][0]); fp = float(P.get("fp", v(0.))[0])
        for n, k in (("L", -1), ("R", 1)):
            a = P["wg"][0] + f * np.cos(fp); t = P["wg"][1] + f * .9 * np.cos(fp - 1.0); sw = float(P["sw"][0]); A = D @ rz(k * -sw) @ ry(-k * a); R[f"Wing.{n}"] = A @ r.R0[f"Wing.{n}"]; R[f"WingTip.{n}"] = A @ rz(k * -sw * .9) @ ry(-k * t) @ r.R0[f"WingTip.{n}"]; R[f"Claw.{n}"] = D @ rx(-float(P["cl"][0])) @ r.R0[f"Claw.{n}"]
        return R, X
def clips(s):
    reg = {}; B = pose(s.STAND, b=v(0, -22, 0), cu=v(-16, 14), hd=v(0, 4, 0), tl=v(9, 0), cl=v(20.), fl=v(38.), wg=v(10, 0), sw=v(10.))
    def C(n, L, base, keys, beat=.42, **kw):
        m = max(1, round(L / beat)); w1 = max(1, round(L / 2.))
        def lay(t, P, c): k = 1 - (P["dead"][0] if "dead" in P else 0.); P["fp"] = v(2 * np.pi * m * t / c.len); P["ph"] = v(2 * np.pi * w1 * t / c.len); P["c"] = P["c"] + v(0, 0, -.035 * np.cos(P["fp"][0] - .9)) * min(1., P["fl"][0] / 30.); P["jaw"] = P["jaw"] + 2 * np.sin(P["ph"][0] * 2)
        return Clip(n, L, base, sorted(keys.items()), reg=reg, layers=[lay], **kw)
    C("idle", 2.1, B, {.6: dict(hd=v(-22, 2, 8)), 1.1: dict(hd=v(-20, 4, 6)), 1.6: dict(hd=v(16, 4, -6))}, loop=True)
    C("walk", 1.26, pose(B, b=v(0, -6, 0), cu=v(-14, 12), tl=v(4, 0)), {}, loop=True, speed=2.2); C("run", .84, pose(B, b=v(0, 8, 0), cu=v(-10, 8), tl=v(1, 0), fl=v(46.), sw=v(22.), cl=v(60.), c=v(0, 0, -.10)), {}, loop=True, speed=6.2)
    a = .50; C("attack_1", 1.15, B, {.34: dict(c=v(0, -.20, .12), b=v(0, -38, 0), nk=v(-8, 0), cu=v(-32, 30), hd=v(0, -4, 0), jaw=v(22.), tl=v(14, 0)), .42: dict(jaw=v(38.)), a: dict(c=v(0, .34, -.18), b=v(0, 14, 0), nk=v(4, 0), cu=v(2, -2), hd=v(0, 8, 0), jaw=v(0.), tl=v(-6, 0), cl=v(-20.)), .62: dict(c=v(0, .32, -.18), hd=v(10, 2, 24)), .78: dict(c=v(0, .14, -.04), hd=v(-6, 4, -10)), 1.15: B}, hits=[a], cancel=.85)
    a = .80; C("attack_2", 1.70, B, {.35: dict(c=v(0, -.18, .10), b=v(0, -40, 0), cu=v(-34, 34), hd=v(0, 16, 0), jaw=v(2.)), .66: dict(c=v(0, -.26, .14), b=v(0, -44, 0), cu=v(-38, 38), hd=v(0, 14, 0), jaw=v(6.), wg=v(24, 8)), a: dict(c=v(0, .08, .02), b=v(0, -10, 0), cu=v(-8, 6), hd=v(0, 2, 0), jaw=v(36.), wg=v(0, 0)), 1.15: dict(c=v(0, -.04, .04), hd=v(0, 6, 0), jaw=v(38.)), 1.28: dict(jaw=v(8.)), 1.70: B}, hits=[a], cancel=1.3)      # prism breath
    a = .70; C("attack_3", 1.45, B, {.36: dict(c=v(0, -.05, .10), b=v(-50, -14, -10), tl=v(6, -12), hd=v(24, 4, 0), sw=v(24.)), .52: dict(b=v(-62, -12, -14), tl=v(6, -16)), a: dict(c=v(0, -.02, -.08), b=v(150, 0, 24), tl=v(2, 12), hd=v(0, 0, 0), sw=v(34.)), .86: dict(b=v(270, 2, 16), tl=v(2, 18)), 1.06: dict(b=v(345, -12, 4), tl=v(6, 8), sw=v(14.)), 1.45: dict(B, b=v(360, -22, 0))}, hits=[a], cancel=1.1)      # tail whip
    C("hit", .45, B, {.08: dict(c=v(.04, -.18, .06), b=v(14, -44, -14), cu=v(-30, 34), hd=v(18, -18, 12), jaw=v(30.), wg=v(26, 14)), .22: dict(c=v(.02, -.10, -.04), b=v(-4, -16, 4)), .45: B}, cancel=.22)
    C("stagger", 1.1, B, {.12: dict(c=v(.08, -.22, .02), b=v(26, -46, -30), cu=v(-34, 36), hd=v(26, -20, 18), jaw=v(38.), wg=v(40, 10), fl=v(10.)), .40: dict(c=v(.10, -.16, -.46), b=v(-14, -4, 18), hd=v(-14, 20, -8), wg=v(44, -10), fl=v(14.), tl=v(-8, 4)), .70: dict(c=v(.04, -.06, -.28), fl=v(54.), wg=v(10, 0)), 1.1: B}, cancel=.9)
    C("howl", 1.7, B, {.35: dict(c=v(0, -.06, -.12), b=v(0, -8, 0), cu=v(-8, 20), hd=v(0, 22, 0), sw=v(30.)), .66: dict(c=v(0, 0, .22), b=v(0, -46, 0), cu=v(-20, -4), hd=v(0, -34, 0), jaw=v(40.), wg=v(26, 8), fl=v(24.), sw=v(-4.)), 1.2: dict(hd=v(6, -36, 4), jaw=v(42.), c=v(0, 0, .24)), 1.7: B}, hits=[.66], cancel=1.35)
    C("death", 1.7, B, {.14: dict(c=v(0, -.12, .16), b=v(10, -54, 16), hd=v(16, -30, 10), jaw=v(42.), wg=v(40, 16), fl=v(8.)), .50: dict(c=v(.05, .0, -.40), b=v(40, 10, 60), fl=v(0.), wg=v(56, 6), sw=v(10.), hd=v(0, 10, 10)), .78: dict(c=v(.10, .05, -1.10), b=v(70, 8, 18), wg=v(6, -4), nk=v(6, 10), cu=v(0, 0), hd=v(14, 4, 10), tl=v(1, 9), fl=v(0.), wv=v(0.), jaw=v(20.)), .90: dict(c=v(.10, .05, -1.06), wg=v(16, 8)), 1.05: dict(c=v(.10, .05, -1.13), b=v(72, 2, 8), wg=v(-5, -2), hd=v(16, 4, 14), tl=v(-1, 14), nk=v(1, 16)), 1.7: dict(c=v(.10, .05, -1.13), b=v(72, 2, 8), wg=v(-5, -2), jaw=v(12.))}); return reg
def wyrmlet():
    s = Wyrm(); b = MB(); P = s.rig.P; g = np.random.default_rng(2); dp, md, pl, be = [hx(c, .75) for c in ("#4a3f86", "#7a78c0", "#c3d4ee", "#d9cfe8")]
    def w(p):
        y = p[1]
        if y > .14: t = np.clip((y - .14) / SL, 0, NB + .99); i = int(t); e = smooth(.6, 1., t - i) * .5; N = [f"Neck{j+1}" for j in range(NB)] + ["Head"]; W = {N[i]: 1 - e}; i < NB and W.update({N[i+1]: e}); return W
        if y < -.12: t = np.clip((-.12 - y) / TL, 0, NT - .01); i = int(t); e = smooth(.6, 1., t - i) * .5; W = {f"Tail{i+1}": 1 - e}; i < NT - 1 and W.update({f"Tail{i+2}": e}); return W
        return {"Body": 1.}
    ys = [-.12 - TL * NT - .02, -1.0, -.82, -.62, -.42, -.26, -.10, .05, .16, .26, .38, .50, .62]; rr = [.006, .026, .038, .052, .068, .086, .105, .112, .098, .078, .064, .060, .066]
    b.use("skin", 1.); b.loft([superring((0, y, Z), v(1, 0, 0), v(0, 0, 1), r * .92, r * 1.05, r, 2.1, seg=9) for y, r in zip(ys, rr)], w, flip=True)
    for i in range(len(b.V)): p = b.V[i]; b.S[i] = b.S[i] * lerp(be, lerp(md, dp, smooth(0, .06, p[2] - Z)), smooth(-.06, .0, p[2] - Z))
    for i in range(16):      # prism fins along the spine
        y = lerp(.56, -1.05, i / 15); r = np.interp(y, ys, rr); l = .07 + .10 * np.sin(np.pi * min(1, (i + 2) / 13)); b.use("glow" if i % 3 == 1 else "skin", 1. if i % 3 == 1 else lerp(md, pl, g.uniform())); b.crystal(v(0, y, Z + r * .9), (0, -.8, 1), l, .020, 4, w, seed=i)
    b.use("skin", pl); [b.crystal(v(0, -1.10 - .03 * abs(k), Z), (k * .6, -1, .0), .30 - .08 * abs(k), .030, 4, f"Tail{NT}", seed=k + 3) for k in (-1, 0, 1)]
    H = P["Head"]; hp = lambda x, y, z: H + v(x, y, z); hr = lambda rows, n=2.4: [superring(hp(0, y, dz), v(1, 0, 0), v(0, 0, 1), hw, u, d, n, seg=9) for y, dz, hw, u, d in rows]
    v0 = len(b.V); b.use("skin", 1.); b.loft(hr([(-.04, .0, .062, .062, .055), (.04, .012, .084, .060, .040), (.11, .008, .066, .046, .030), (.20, -.004, .042, .030, .022), (.27, -.010, .026, .018, .014)]), "Head", flip=True)
    for i in range(v0, len(b.V)): b.S[i] = b.S[i] * lerp(md, dp, smooth(0, .05, b.V[i][2] - H[2]))
    b.use("skin", be * .9); b.loft(hr([(.01, -.045, .064, .012, .022), (.11, -.036, .050, .010, .018), (.20, -.032, .032, .008, .013), (.25, -.030, .018, .006, .008)]), "Jaw", flip=True)
    for k in (-1, 1):
        b.use("glow"); b.rock(hp(k * .062, .085, .030), rz(-k * 20), (.022, .044, .026), 1, "Head", seg=6, rings=2, jit=0); b.use("skin", pl); b.crystal(hp(k * .05, -.01, .045), (k * .5, -1, .45), .24, .022, 5, "Head", seed=1); b.crystal(hp(k * .070, -.02, .0), (k * .9, -.8, -.1), .14, .016, 4, "Head", seed=2); b.use("skin", dp); b.crystal(hp(k * .035, .075, .055), (k * .4, -.3, .5), .06, .014, 4, "Head", seed=2)
        for y, l in ((.235, .040), (.19, .026), (.15, .022)): b.use("skin", pl); b.tube([hp(k * (.028 + (.235 - y) * .2), y, -.018), hp(k * (.028 + (.235 - y) * .2), y, -.018 - l)], [.007, .001], 3, "Head", tip=True)
        n = "R" if k > 0 else "L"; C = P[f"Claw.{n}"]; b.use("skin", md); b.tube([C + v(0, 0, .03), C + v(k * .02, .02, -.08), C + v(k * .01, .05, -.15)], [.030, .020, .012], 5, f"Claw.{n}"); [b.tube([C + v(k * .01, .05, -.14), C + v(k * .01 + x, .10, -.17), C + v(k * .01 + x * 1.3, .115, -.215)], [.010, .008, .001], 3, f"Claw.{n}", tip=True) for x in (-.03, 0, .03)]
        # wings: crystal fingers with panes of glass between them
        A, T = P[f"Wing.{n}"], P[f"WingTip.{n}"]; wi, wt = f"Wing.{n}", f"WingTip.{n}"; b.use("skin", md); b.tube([A - v(k * .04, 0, 0), lerp(A, T, .5) + v(0, .03, .01), T], [.030, .022, .020], 5, lambda p: {wi: 1.}, up=(0, 0, 1)); tips = [v(k * .60, .02, .0), v(k * .50, -.26, -.01), v(k * .30, -.46, -.02), v(k * .03, -.52, -.02)]
        for j, e in enumerate(tips): b.use("skin", lerp(md, pl, .3 * j / 3)); b.tube([T, T + e * .55 + v(0, .02 * (3 - j), .015), T + e], [.016, .012, .002], 4, wt, up=(0, 0, 1), tip=True)
        root = [v(k * .07, -.12, Z + .05), v(k * .06, -.34, Z + .03)]; ww = lambda p: (lambda t: {wi: 1 - t, wt: t} if t > 0 else {wi: 1.})(smooth(T[0] * k - .14, T[0] * k + .06, p[0] * k))
        pan = [(T, T + tips[0], T + tips[1]), (T, T + tips[1], T + tips[2]), (T, T + tips[2], T + tips[3]), (T, T + tips[3], root[1]), (T, root[1], root[0]), (T, root[0], A)]
        for j, (o, p1, p2) in enumerate(pan):
            for sgn in (1, -1):      # thin double-sided panes, notched at the trailing edge
                m = lerp(p1, p2, .5); m = lerp(o, m, .80) if j < 4 else m; h = v(0, 0, .004 * sgn); b.use("pane", (1.0, .86, 1.08, .92, 1.0, .9)[j]); ids = [b.vert(q + h, ww, sh) for q, sh in ((o, .75), (lerp(o, p1, .97), 1.15), (m, 1.25), (lerp(o, p2, .97), 1.15))]; f0 = len(b.F); b.face((ids[0], ids[1], ids[2])); b.face((ids[0], ids[2], ids[3])); b.orient(f0, normal=v(0, 0, sgn))
    b.fix_closed(); b.paint(ao=.35, dist=.12, edge=.7, noise=.06)
    for f, i in zip(b.F, b.M):
        if b.mats[i] == "glow":
            for q in f: b.S[q] = np.ones(3)
    export_creature("enemies", "wyrmlet", s.rig, {"body": b}, {"skin": dict(color="#ffffff", rough=.28, metal=.15), "pane": dict(color="#b9a4f0", rough=.15, emit="#5a3fb0", strength=.45), "glow": dict(color="#f0a6ff", emit="#d870ff", strength=.9)}, clips(s), s.solve, 4000, sharp=20.)
if __name__ == "__main__": bl.reset(); wyrmlet()
