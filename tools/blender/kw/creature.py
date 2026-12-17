"""Creature rigs: a generic skeleton plus a digitigrade/unguligrade quadruped with paw IK, gaits and shared action clips."""
from .anim import *
from .mesh import *
from . import bl

class CRig:
    """bones: list of (name, parent, head, R, length)"""
    def __init__(s, bones):
        s.bones = bones; s.names = [b[0] for b in bones]; s.parent = {b[0]: b[1] for b in bones}; s.P = {b[0]: np.asarray(b[2], float) for b in bones}; s.R0 = {b[0]: b[3] for b in bones}
        s.off = {n: (s.R0[p].T @ (s.P[n] - s.P[p]) if p else s.P[n]) for n, p in s.parent.items()}; s.Rl = {n: (s.R0[p].T @ s.R0[n] if p else s.R0[n]) for n, p in s.parent.items()}
    def finish(s, R, X, free=()):
        """fill in bones the solver did not set (rest relative to parent) and positions of all non-free bones"""
        for n, p, *_ in s.bones:
            if n not in R: R[n] = R[p] @ s.Rl[n] if p else s.R0[n]
            if n not in X: X[n] = X[p] + R[p] @ s.off[n] if p else s.P[n]
        return R, X
def bone(y, z=(0, 0, 1)): return frame_y(v(*y), v(*z))

def bake(c, rig, solve):
    T, ps = c.poses(); q = {b: [] for b in rig.names}; pos = {b: [] for b in rig.names}; W = []
    for P in ps:
        R, X = rig.finish(*solve(P)); W.append((R, X))
        for b in rig.names:
            p = rig.parent[b]; a = m2q(R[p].T @ R[b] if p else R[b]); a = -a if q[b] and a @ q[b][-1] < 0 else a; q[b].append(a); pos[b].append(R[p].T @ (X[b] - X[p]) if p else X[b])
    return T, {b: np.array(a) for b, a in q.items()}, {b: np.array(a) for b, a in pos.items()}, W
def export_creature(path, name, rig, parts, defs, reg, solve, budget, sharp=38., extra_parts=None):
    """parts: {mesh name: MB}. reg: clips. Position tracks are written only for bones that really translate."""
    import json, os
    arm = bl.armature(rig.bones); t = 0
    for n, m in parts.items(): m.build(n, defs, arm, sharp=sharp); t += m.tris()
    assert t <= budget, (name, t, budget); keys = 0
    for c in reg.values():
        T, q, pos, _ = bake(c, rig, solve); mv = {b: x for b, x in pos.items() if np.abs(x - rig.off[b]).max() > .002 or b in (rig.names[0], rig.names[1])}
        keys += bl.action(arm, c.name, T, q, mv, rig.Rl, rig.off, tol=.3, ptol=.0015)
    p = f"{bl.ASSETS}/{path}/{name}.glb"; bl.export(p, anims=True); bl.write_import(p); write_timing(name, reg); print(name, "tris", t, "clips", len(reg), "keys", keys)
def write_timing(prefix, reg):
    import json, os
    tp = f"{bl.ASSETS}/anims/timing.json"; d = json.load(open(tp)); d = {k: x for k, x in d.items() if not k.startswith(prefix + "/")}; d.update({f"{prefix}/{c.name}": c.timing() for c in reg.values()})
    open(tp, "w").write("{\n" + ",\n".join(f'"{k}": {json.dumps(d[k])}' for k in sorted(d)) + "\n}\n")

# ==================================================================================================================
FEET = ("fl", "fr", "hl", "hr")
class Quad:
    """Parametric quadruped. Sizes in metres; y forward. Segment fractions are of the standing joint height."""
    def __init__(s, L=.75, hip=.72, sho=.74, wf=.11, wh=.10, fs=(.42, .33, .20), hs=(.40, .36, .26), neck=(.30, 48), head=.26, hang=-18, tail=(.5, -35), neck2=True, spread=0., hlean=24, flean=-4, sit=0.):
        s.__dict__.update(L=L, hip=hip, sho=sho, wf=wf, wh=wh, neckl=neck[0], neck_a=neck[1], headl=head, hang=hang, taill=tail[0], tail_a=tail[1], spread=spread)
        yh, yf = -L / 2, L / 2; B = []; up = np.eye(3)[:, [0, 2, 1]] * [1, 1, -1]; fw = lambda a: bone((0, np.cos(np.radians(a)), np.sin(np.radians(a))), (0, -np.sin(np.radians(a)), np.cos(np.radians(a))))
        zb = (hip + sho) / 2; s.C = v(0, 0, zb); sl = np.degrees(np.arctan2(sho - hip, L))
        B += [("Root", None, (0, 0, 0), up, .2), ("Hips", "Root", (0, yh, hip), fw(sl), L * .45), ("Spine", "Hips", (0, 0, zb), fw(sl), L * .3), ("Chest", "Spine", (0, L * .30, lerp(zb, sho, .6)), fw(sl), L * .25)]
        nb = v(0, yf + .04 * L, sho + .06 * sho); d = v(0, np.cos(np.radians(s.neck_a)), np.sin(np.radians(s.neck_a))); hd = nb + d * s.neckl; s.nb, s.hd = nb, hd
        B += [("Neck", "Chest", nb, fw(s.neck_a), s.neckl * .5), ("Neck2", "Neck", nb + d * s.neckl * .5, fw(s.neck_a), s.neckl * .5), ("Head", "Neck2", hd, fw(hang), head), ("Jaw", "Head", hd + fw(hang) @ v(0, head * .18, -head * .16), fw(hang), head * .7)]
        tb = v(0, yh - .12 * L, hip + .05 * hip); td = v(0, -np.cos(np.radians(s.tail_a)), np.sin(np.radians(s.tail_a))); s.tb, s.td = tb, td; tR = frame_y(td, v(0, np.sin(np.radians(s.tail_a)), np.cos(np.radians(s.tail_a))))
        for i in range(4): B.append((f"Tail{i+1}", f"Tail{i}" if i else "Hips", tb + td * s.taill * i / 4, tR, s.taill / 4))
        s.leg = {}
        for sd, k in (("L", -1), ("R", 1)):
            for f, y, w, h, fr, lean, par in (("F", yf - .02 * L, wf, sho, fs, flean, "Chest"), ("H", yh, wh, hip, hs, hlean, "Hips")):
                top = v(k * w, y, h * (.90 if f == "F" else .96)); l3 = h * fr[2]; l1, l2 = h * fr[0], h * fr[1]; foot = v(k * (w + spread), y + (.02 if f == "F" else -.02) * L, h * .035)
                ank = foot - rx(lean) @ v(0, 0, -l3); from_ = two_bone(top, ank, l1, l2, v(0, -1 if f == "F" else 1, 0), f == "F"); R1, R2, e = from_; mid = top + R1[:, 1] * l1; ank = e; R3 = frame_y(foot - ank, v(0, 1, 0)); l3 = np.linalg.norm(foot - ank)
                B += [(f"{f}Upper.{sd}", par, top, R1, l1), (f"{f}Lower.{sd}", f"{f}Upper.{sd}", mid, R2, l2), (f"{f}Foot.{sd}", f"{f}Lower.{sd}", ank, R3, l3), (f"{f}Paw.{sd}", f"{f}Foot.{sd}", foot, bone((0, 1, 0)), .08 * h)]
                s.leg[(f + sd).lower()] = (f, sd, top, l1, l2, l3, foot, ank)
        s.rig = CRig(B); z = v(0, 0, 0)
        s.STAND = dict(c=z, b=z, bend=z, nk=v(0, 0, 0), hd=v(0, 0, 0), jaw=v(2.), tl=v(0, 0), tw=v(0.), **{f: v(0, 0, 0, 0, 0) for f in FEET}, ff=v(0.), hl_=v(1.))
    def solve(s, P):
        """c body offset | b body yaw pitch roll | bend spine yaw pitch roll (front relative to back) | nk neck yaw pitch roll | hd head yaw pitch roll (world-ish, weight hl_)
        jaw open deg | tl tail yaw pitch | tw tail curl | f? paw x y z metatarsal-lean paw-pitch | ff 1 = feet follow the body"""
        r = s.rig; R, X = {}, {}; R["Root"] = r.R0["Root"]; X["Root"] = v(0, 0, 0)
        D = eul(*P["b"]); be = P["bend"]; Dh = D @ eul(*(-be * .5)); Dc = D @ eul(*(be * .5)); C = s.C + P["c"]
        R["Hips"] = Dh @ r.R0["Hips"]; R["Spine"] = D @ r.R0["Spine"]; R["Chest"] = Dc @ r.R0["Chest"]; X["Hips"] = C - Dh @ (r.P["Spine"] - r.P["Hips"]); X["Spine"] = C; X["Chest"] = C + D @ (r.P["Chest"] - r.P["Spine"])
        nk = P["nk"]; N1 = Dc @ eul(*(nk * .55)); N2 = Dc @ eul(*nk); R["Neck"] = N1 @ r.R0["Neck"]; R["Neck2"] = N2 @ r.R0["Neck2"]
        w = float(P["hl_"][0]); R["Head"] = slerpm(N2, eul(D_yaw(D), 0, 0), w) @ eul(*P["hd"]) @ r.R0["Head"]; R["Jaw"] = R["Head"] @ rx(-float(P["jaw"][0]))
        ty, tp = P["tl"]; cu = float(P["tw"][0])
        for i in range(4): R[f"Tail{i+1}"] = Dh @ eul(-ty * (i + 1) * .5, 0, 0) @ rx(-(tp * (.5 + .3 * i) + cu * i)) @ r.R0["Tail1"]
        ff = float(P["ff"][0])
        for f in FEET:
            F, sd, top, l1, l2, l3, foot, ank = s.leg[f]; par = "Chest" if F == "F" else "Hips"; A = X[par] + R[par] @ r.off[f"{F}Upper.{sd}"]; q = P[f]; Db = Dc if F == "F" else Dh
            t = foot + v(q[0], q[1], q[2]); Rf = rx(-q[3]); Rp = rx(-q[4])
            if ff > 0: t = lerp(t, C + Db @ (t - s.C), ff); Rf = slerpm(Rf, Db @ Rf, ff); Rp = slerpm(Rp, Db @ Rp, ff)
            an = t + Rf @ (ank - foot); mx = (l1 + l2) * .995
            for _ in range(12):   # roll over the toe rather than stretch
                if np.linalg.norm(an - A) < mx: break
                Rf = rx(-3 if F == "H" else -3) @ Rf; an = t + Rf @ (ank - foot)
            pole = Db @ v((.12 if sd == "R" else -.12) + (s.spread * 2 if sd == "R" else -s.spread * 2), -1 if F == "F" else 1, .1)
            R1, R2, e = two_bone(A, an, l1, l2, pole, F == "F"); R[f"{F}Upper.{sd}"], R[f"{F}Lower.{sd}"], R[f"{F}Foot.{sd}"], R[f"{F}Paw.{sd}"] = R1, R2, Rf @ r.R0[f"{F}Foot.{sd}"], Rp @ r.R0[f"{F}Paw.{sd}"]
        return R, X
    # -- gait layer
    def gait(s, speed, st, ph, lift=.10, bob=.015, pitch=2., flex=0., roll=2., z0=0., lean=0., neck=4., sway=.01, tail=8., leanf=22., k2=2, off=0., head=0.):
        H = s.hip
        def f(t, P, c):
            u = t / c.len; a = speed * c.len * st / 2; Ts = (1 - st) * c.len
            for n, o in zip(FEET, ph):
                p = (u - o) % 1; hind = n[0] == "h"
                if p < st: q = p / st; y = a - 2 * a * q; z = 0; e = lerp(-leanf * .5, leanf * 1.3, q); pw = 22 * smooth(.75, 1, q)
                else:
                    w = (p - st) / (1 - st); m = -speed * Ts * .35; y = (1+2*w)*(1-w)**2 * -a + w*w*(3-2*w) * a + m * (w*(1-w)**2 - w*w*(1-w)); z = lift * np.sin(np.pi * w ** .85) ** 1.2
                    e = lerp(leanf * 1.3, -leanf * .5, smooth(.1, .95, w)) + (38 if not hind else 26) * np.sin(np.pi * min(1, w * 1.3)); pw = lerp(22, -6, smooth(.3, 1, w)) + 40 * np.sin(np.pi * min(1, w * 1.4))
                P[n] = P[n] + v(0, y + (off if hind else -off * .0), z, e, pw)
            w = 2 * np.pi * u; P["c"] = P["c"] + v(sway * np.sin(w), 0, z0 + bob * np.cos(k2 * w + .6)); P["b"] = P["b"] + v(0, lean + pitch * np.sin(k2 * w + (0 if k2 == 2 else -.9)), roll * np.sin(w))
            P["bend"] = P["bend"] + v(-roll * 1.5 * np.sin(w + .5), flex * np.sin(w - .9) if flex else 0, -roll * np.sin(w)); P["nk"] = P["nk"] + v(0, neck * np.sin(k2 * w - .8) - (flex * .35 * np.sin(w - 1.2) if flex else 0), 0); P["hd"] = P["hd"] + v(0, head + neck * .4 * np.sin(k2 * w - 1.6), 0)
            P["tl"] = P["tl"] + v(tail * np.sin(w - 1.), tail * .5 * np.sin(k2 * w - 1.5))
        return f
def D_yaw(D): y = D[:, 1]; return np.degrees(np.arctan2(y[0], y[1])) if abs(y[2]) < .98 else 0.
WALK4 = (.25, .75, 0., .5); TROT = (.5, 0., 0., .5); GALLOP = (.52, .40, .0, .12); BOUND = (.46, .42, 0., .04)
QLAG = {"b": -.02, "c": -.02, "nk": .01, "hd": .015, "jaw": .0, "tl": .06, "bend": -.01}

def quad_weights(s, belly=True):
    r = s.rig; P = r.P; yh, yc = P["Spine"][1], P["Chest"][1]; L = s.L
    def body(p):
        a = smooth(yh - .16 * L, yh + .10 * L, p[1]); b = smooth(yc - .16 * L, yc + .10 * L, p[1]); n = norm(s.hd - s.nb); t = (p - s.nb) @ n / s.neckl; c = smooth(-.28, .18, t); d = smooth(.30, .72, t); e = smooth(.88, 1.06, t)
        return {k: x for k, x in {"Hips": 1 - a, "Spine": a * (1 - b), "Chest": a * b * (1 - c), "Neck": b * c * (1 - d), "Neck2": b * d * (1 - e), "Head": b * e}.items() if x > .01}
    def leg(F, sd):
        _, _, top, l1, l2, l3, foot, ank = s.leg[(F + sd).lower()]; mid = P[f"{F}Lower.{sd}"]; par = "Chest" if F == "F" else "Hips"; B = [par] + [f"{F}{n}.{sd}" for n in ("Upper", "Lower", "Foot", "Paw")]
        pts = [top, mid, ank, foot]
        def f(p):
            z = p[2]; w0 = smooth(top[2] + .06 * s.hip, top[2] - .14 * s.hip, z); g = [w0]
            for j, q in enumerate(pts[1:]): h = (.07, .05, .025)[j] * s.hip; g.append(smooth(q[2] + h, q[2] - h, z))
            W = {B[0]: 1 - g[0], B[1]: g[0] * (1 - g[1]), B[2]: g[0] * g[1] * (1 - g[2]), B[3]: g[0] * g[1] * g[2] * (1 - g[3]), B[4]: g[0] * g[1] * g[2] * g[3]}; return {k: x for k, x in W.items() if x > .01}
        return f
    def tail(p):
        t = np.clip((p - s.tb) @ s.td / s.taill * 4, 0, 3.999); i = int(t); f = smooth(.65, 1.0, t - i); W = {f"Tail{i+1}": 1 - f * .5}
        if i < 3: W[f"Tail{i+2}"] = f * .5
        if t < .3: h = .5 * (1 - t / .3); W = {k: x * (1 - h) for k, x in W.items()}; W["Hips"] = h
        return W
    return body, leg, tail
def spine_loft(b, rows, w, seg=12, n=2.2, cap=True):
    """rows: (y, z, half width, up radius, down radius, tilt deg) rings stacked from tail to neck"""
    rs = []
    for y, z, hw, u, d, tl in rows: U = rx(tl) @ v(0, 0, 1); rs.append(superring((0, y, z), v(1, 0, 0), U, hw, u, d, n, seg=seg))
    return b.loft(rs, w, cap, cap, flip=True)
def limb(b, pts, rad, w, seg=7, up=(0, 1, 0), cap1=True):
    """leg loft through points with (side, fore-aft) radii"""
    v0 = len(b.V); b.tube(pts, rad, seg, w, up=up, n=2.3); return v0
