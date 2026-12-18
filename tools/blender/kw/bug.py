"""Many-legged crawlers: body, head, two mandibles, two wing cases, abdomen and n legs with foot IK."""
from .creature import *
class Bug:
    def __init__(s, z=.34, hips=((.17, .20), (.21, .02), (.19, -.17)), feet=((.46, .46), (.60, .02), (.50, -.46)), knee=.24, head=(.34, .0), wing=(.04, .12, .10), abd=-.12, jaw=(.07, .16)):
        s.z = z; s.knee = knee; up = bone((0, 1, 0)); B = [("Root", None, (0, 0, 0), up, .2), ("Body", "Root", (0, 0, z), up, .25), ("Abdomen", "Body", (0, abd, z), bone((0, -1, 0)), .25), ("Head", "Body", (0, head[0], z + head[1]), up, .2)]
        for n, k in (("L", -1), ("R", 1)): B.append((f"Jaw.{n}", "Head", (k * jaw[0], head[0] + jaw[1], z + head[1] - .02), up, .15)); B.append((f"Wing.{n}", "Body", (k * wing[0], wing[1], z + wing[2]), bone((0, -1, 0)), .3))
        s.legs = []
        for i, ((hx_, hy), (fx, fy)) in enumerate(zip(hips, feet)):
            for n, k in (("L", -1), ("R", 1)):
                h, f = v(k * hx_, hy, z - .02), v(k * fx, fy, .01); m = lerp(h, f, .42); m[2] = z + knee; a, b = np.linalg.norm(m - h), np.linalg.norm(f - m); nm = f"{i+1}.{n}"
                R1, R2 = frame_y(m - h, v(0, 0, 1)), frame_y(f - m, v(k, 0, 1)); B += [(f"Leg{nm}", "Body", h, R1, a), (f"Shin{nm}", f"Leg{nm}", m, R2, b)]; s.legs.append((f"f{i+1}{n.lower()}", nm, k, f, a, b, R1, R2, h, m))
        s.rig = CRig(B); o = v(0, 0, 0); s.STAND = dict(c=o, b=o, hd=o, jw=v(0.), wg=v(0., 0.), ab=v(0.), ff=v(0.), **{l[0]: o for l in s.legs})
    def solve(s, P):
        """c offset | b ypr | hd ypr | jw mandible spread deg | wg wing open (pitch, spread) | ab abdomen pitch | f<i><l/r> foot offset | ff feet follow the body"""
        r = s.rig; R, X = {"Root": r.R0["Root"]}, {"Root": v(0, 0, 0)}; D = eul(*P["b"]); C = v(0, 0, s.z) + P["c"]; R["Body"], X["Body"] = D @ r.R0["Body"], C; R["Abdomen"] = D @ rx(float(P["ab"][0])) @ r.R0["Abdomen"]; R["Head"] = D @ eul(*P["hd"]) @ r.R0["Head"]
        for n, k in (("L", -1), ("R", 1)): R[f"Jaw.{n}"] = R["Head"] @ rz(-k * float(P["jw"][0])); R[f"Wing.{n}"] = D @ rz(k * float(P["wg"][1])) @ rx(-float(P["wg"][0])) @ r.R0[f"Wing.{n}"]
        ff = float(P["ff"][0])
        for ch, nm, k, f, a, b, R1, R2, h, m in s.legs:
            H = C + D @ (h - v(0, 0, s.z)); F = f + P[ch]; F = lerp(F, C + D @ (F - v(0, 0, s.z)), ff); d = F - H; L = np.linalg.norm(d); mx = (a + b) * .995
            if L > mx: F = H + d / L * mx; d = F - H; L = mx
            u = d / L; ca = np.clip((a * a + L * L - b * b) / (2 * a * L), -1, 1); pl = D @ v(k * .25, 0, 1); pl = norm(pl - u * (pl @ u)); M = H + u * a * ca + pl * a * np.sqrt(1 - ca * ca)
            tr = lambda R0, w: D @ align(R0[:, 1], D.T @ norm(w)) @ R0; R[f"Leg{nm}"], R[f"Shin{nm}"] = tr(R1, M - H), tr(R2, F - M)
        return R, X
    def gait(s, speed, st=.55, lift=.10, bob=.012, sway=3., k=1):
        def f(t, P, c):
            u = t / c.len; a = speed * c.len * st / 2
            for i, l in enumerate(s.legs):
                row, side = i // 2, i % 2; o = ((row + side) % 2) * .5 + row * .04; p = (u - o) % 1
                if p < st: d = v(0, a - 2 * a * p / st, 0)
                else: w = (p - st) / (1 - st); d = v(l[2] * .03 * np.sin(np.pi * w), -a + 2 * a * (w * w * (3 - 2 * w)), lift * np.sin(np.pi * w))
                P[l[0]] = P[l[0]] + d
            w = 2 * np.pi * u; P["c"] = P["c"] + v(0, 0, bob * np.cos(2 * w)); P["b"] = P["b"] + v(sway * np.sin(w), 1.2 * np.sin(2 * w), sway * np.cos(w)); P["hd"] = P["hd"] + v(-sway * 1.4 * np.sin(w), 2 * np.sin(2 * w), 0); P["jw"] = P["jw"] + 4 * np.sin(2 * w); P["ab"] = P["ab"] + 2 * np.sin(2 * w - 1)
        return f
def weight_leg(s, l):
    _, nm, k, f, a, b, R1, R2, h, m = l
    def g(p): t = (p - m) @ norm(f - m); e = smooth(-.03, .03, t); return {f"Leg{nm}": 1 - e, f"Shin{nm}": e}
    return g
def clips(s, st):
    reg = {}; S = s.STAND; B = pose(S, **st.get("base", {})); Z = s.z; F = [l[0] for l in s.legs]; z = v(0, 0, 0)
    def C(n, L, base, keys, **kw): return Clip(n, L, base, sorted(keys.items()), reg=reg, **kw)
    def br(t, P, c): w = 2 * np.pi * t / 1.6; P["c"] = P["c"] + v(0, 0, .008 * np.sin(w)); P["jw"] = P["jw"] + 5 * np.sin(w * 2); P["ab"] = P["ab"] + 2 * np.sin(w - .8); P["wg"] = P["wg"] + v(1 + np.sin(w), 0)
    front = [f for f in F if f[1] == "1"]; fl, fr = "f1l", "f1r"
    C("idle", 3.2, B, {.8: dict(hd=v(-16, 4, 0)), 1.2: dict(hd=v(-18, 4, 6)), 1.7: {"hd": v(12, -6, 0), fr: z}, 1.85: {fr: v(0, .05, .09)}, 2.0: {fr: v(.02, .07, 0)}, 2.6: {"hd": v(14, 0, -4), fr: v(.02, .07, 0)}, 2.75: {fr: v(.01, .03, .07)}, 2.9: {fr: z}}, loop=True, layers=[br])
    wv, wl = st["walk"]; rv, rl = st["run"]; C("walk", wl, B, {}, loop=True, speed=wv, layers=[s.gait(wv)]); C("run", rl, pose(B, c=v(0, 0, -.02), b=v(0, 4, 0)), {}, loop=True, speed=rv, layers=[s.gait(rv, .5, .13, .022, 5.)])
    a = .50; C("attack_1", 1.1, B, {.32: dict(c=v(0, -.13, -.05), b=v(0, -8, 0), hd=v(0, 10, 0), jw=v(34.)), .42: dict(c=v(0, -.15, -.06), jw=v(42.)), a: dict(c=v(0, .20, .0), b=v(0, 6, 0), hd=v(0, 2, 0), jw=v(-14.)), .60: dict(c=v(0, .22, .0), hd=v(0, -14, 0), jw=v(-16.), ab=v(-8.)), .76: dict(hd=v(0, 4, 0), jw=v(-10.)), 1.1: B}, hits=[a], cancel=.82)
    a = .80; up_ = {f: v(0, .10, .30) for f in front}; C("attack_2", 1.6, B, {.35: dict(c=v(0, -.06, -.12), b=v(0, 8, 0), wg=v(10., 4.)), .60: {**up_, "c": v(0, -.10, .10), "b": v(0, -34, 0), "hd": v(0, -6, 0), "jw": v(30.), "wg": v(50., 24.), "ab": v(14.)}, .68: {"b": v(0, -38, 0)}, a: {**{f: v(0, .12, .0) for f in front}, "c": v(0, .12, -.15), "b": v(0, 12, 0), "jw": v(6.), "wg": v(8., 4.), "ab": v(-6.)}, .95: {**{f: v(0, .12, .0) for f in front}, "c": v(0, .10, -.13)}, 1.2: {f: v(0, .06, .07) for f in front}, 1.6: B}, hits=[a], cancel=1.2)
    a = .70
    if st.get("spin"):
        n = 7; ks = {.45: dict(c=v(0, 0, -.10), b=v(-60, 0, 0), wg=v(0., 0.)), .55: dict(b=v(-70, 0, 0))}
        for i in range(1, n + 1): ks[.55 + .09 * i] = dict(b=v(-70 + 430 * i / n, 0, 8 * np.sin(i)), c=v(0, 0, .16 * np.sin(np.pi * i / n)), ff=v(1.), wg=v(30. * np.sin(np.pi * i / n), 40. * np.sin(np.pi * i / n)))
        ks[1.75] = dict(B, b=v(360, 0, 0)); k = C("attack_3", 1.75, B, ks, hits=[.80], cancel=1.35)
    else: C("attack_3", 1.4, B, {.30: dict(b=v(0, 14, 0), c=v(0, .04, -.06), ab=v(-14.)), .52: dict(b=v(0, 22, 0), c=v(0, .05, -.02), ab=v(-34.), hd=v(0, -12, 0), wg=v(46., 30.)), a: dict(b=v(0, 26, 0), c=v(0, .02, .02), ab=v(-46.), wg=v(64., 38.), jw=v(26.)), .86: dict(b=v(0, 22, 0), ab=v(-30.), wg=v(50., 32.)), 1.4: B}, hits=[a], cancel=1.0)
    C("hit", .40, B, {.07: dict(c=v(.02, -.10, -.06), b=v(10, -10, -8), hd=v(14, -8, 8), jw=v(26.), wg=v(14., 6.)), .20: dict(c=v(.01, -.05, -.07), b=v(-3, 3, 2)), .40: B}, cancel=.22)
    C("stagger", 1.1, B, {.10: dict(c=v(.06, -.14, .04), b=v(18, -18, -20), hd=v(20, -12, 10), jw=v(40.), wg=v(40., 24.)), .35: dict(c=v(.08, -.12, -.18), b=v(6, 4, -8), hd=v(-10, 14, 0), wg=v(20., 10.)), .70: dict(c=v(.04, -.08, -.17), b=v(-4, 6, 4), hd=v(8, 16, 0)), 1.1: B}, cancel=.9)
    C("howl", 1.5, B, {.35: dict(c=v(0, -.04, -.10), b=v(0, 6, 0), hd=v(0, 10, 0)), .65: dict(c=v(0, -.03, .06), b=v(0, -16, 0), hd=v(0, -12, 0), jw=v(40.), wg=v(58., 34.), ab=v(8.)), .78: dict(wg=v(40., 24.), jw=v(20.)), .90: dict(wg=v(60., 34.), jw=v(42.)), 1.02: dict(wg=v(42., 24.)), 1.14: dict(wg=v(58., 32.), b=v(0, -14, 0)), 1.5: B}, hits=[.65], cancel=1.2)
    dl = st.get("dead_z", -.5 * Z); D_ = {f: v((-1 if f[2] == "l" else 1) * -.22, 0, .12 + .03 * i) for i, f in enumerate(F)}
    if st.get("crumble"): C("death", 1.5, B, {.12: dict(c=v(0, -.08, .10), b=v(8, -16, 10), jw=v(40.), wg=v(50., 40.)), .45: dict(c=v(0, 0, -.6 * Z), b=v(16, 12, 14), hd=v(10, 24, 10), wg=v(20., 60.)), .62: dict(c=v(0, 0, -.72 * Z), b=v(20, 8, 20), hd=v(14, 36, 14), jw=v(60.), wg=v(0., 80.), ab=v(16.)), .8: dict(c=v(0, 0, -.70 * Z)), 1.5: dict(c=v(0, 0, -.72 * Z))})
    else: C("death", 1.7, B, {.12: dict(c=v(0, -.10, .10), b=v(8, -26, 10), jw=v(40.), wg=v(40., 20.)), .42: {**{f: x * .5 for f, x in D_.items()}, "c": v(.10, 0, .26), "b": v(10, -10, 100), "ff": v(.9), "wg": v(16., 8.)}, .66: {**D_, "c": v(.16, 0, dl), "b": v(12, 4, 178), "ff": v(1.), "wg": v(4., 2.)}, .78: {"c": v(.16, 0, dl + .03), "b": v(13, 0, 170)}, .92: {"c": v(.16, 0, dl), "b": v(13, 2, 180), **{f: x + v(0, .05 * (-1) ** i, .03) for i, (f, x) in enumerate(D_.items())}}, 1.15: {f: x + v(0, -.04 * (-1) ** i, -.04) for i, (f, x) in enumerate(D_.items())}, 1.7: {**{f: x * 1.35 for f, x in D_.items()}, "c": v(.16, 0, dl), "hd": v(0, -20, 0), "jw": v(20.)}})
    return reg
