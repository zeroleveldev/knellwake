"""Hovering creature: body, hood, two free hands and hanging cloth tails that trail behind the motion."""
from .creature import *
class Float:
    def __init__(s, z=1.25, tails=((-.16, .06), (.16, .06), (-.13, -.12), (.13, -.12), (0, -.17)), tl=.80, hx_=.40, seg=3):
        up = bone((0, 0, 1), (0, -1, 0)); dn = bone((0, 0, -1), (0, 1, 0)); s.z = z; s.tails = tails; s.seg = seg; B = [("Root", None, (0, 0, 0), up, .2), ("Body", "Root", (0, 0, z), up, .25), ("Head", "Body", (0, .02, z + .30), up, .25)]
        for n, k in (("L", -1), ("R", 1)): B.append((f"Hand.{n}", "Body", (k * hx_, .26, z + .02), bone((0, 1, 0)), .15))
        s.tb = z - .10
        for i, (x, y) in enumerate(tails):
            for j in range(seg): B.append((f"Tail{i+1}_{j+1}", f"Tail{i+1}_{j}" if j else "Body", (x * (1 + j * .12), y * (1 + j * .12), s.tb - tl / seg * j), dn, tl / seg))
        s.rig = CRig(B); z0 = v(0, 0, 0); s.STAND = dict(c=z0, b=z0, hd=z0, ha=z0, hb=z0, rr=z0, lr=z0, tl=v(0, 0), wv=v(6.), sp=v(0.), hf=v(0.))
    def solve(s, P):
        """c body offset | b body ypr | hd head ypr | ha/hb (R/L) hand offset, rr/lr hand ypr | tl tail pitch, roll | wv wave degrees | ph phase | sp tail splay | hf 1 = hands in world space"""
        r = s.rig; R, X = {"Root": r.R0["Root"]}, {"Root": v(0, 0, 0)}; D = eul(*P["b"]); C = v(0, 0, s.z) + P["c"]; R["Body"] = D @ r.R0["Body"]; X["Body"] = C; R["Head"] = D @ eul(*P["hd"]) @ r.R0["Head"]
        hf = float(P["hf"][0])
        for n, a, o in (("R", P["ha"], P["rr"]), ("L", P["hb"], P["lr"])): h = r.P[f"Hand.{n}"] - r.P["Body"] + a; X[f"Hand.{n}"] = C + lerp(D @ h, h, hf); R[f"Hand.{n}"] = D @ eul(*o) @ r.R0[f"Hand.{n}"]
        ph = float(P.get("ph", v(0.))[0]); Dy = eul(P["b"][0], P["b"][1] * .3, P["b"][2] * .3)
        for i, (x, y) in enumerate(s.tails):
            for j in range(s.seg):
                w = float(P["wv"][0]) * (.5 + j * .6); a = ph - j * .95 + i * 1.7; sp = float(P["sp"][0]) * (1 - j * .3); L = np.hypot(x, y) + 1e-6
                R[f"Tail{i+1}_{j+1}"] = Dy @ eul(0, min(P["tl"][0] * (.6 + .45 * j) + w * np.sin(a) - sp * y / L, 89 - P['b'][1] * .3), P["tl"][1] * (.6 + .4 * j) + w * .7 * np.cos(a * 1.0 + 1) - sp * x / L) @ r.R0[f"Tail{i+1}_{j+1}"]
        return R, X
def tail_w(s, pre="Tail"):
    def f(i):
        def g(p):
            t = np.clip((s.tb - p[2]) / (s.rig.bones[5][4]), 0, s.seg - .001); j = int(t); e = smooth(.6, 1., t - j) * .5; W = {f"Tail{i+1}_{j+1}": 1 - e}
            if j < s.seg - 1: W[f"Tail{i+1}_{j+2}"] = e
            return W
        return g
    return f
