"""Shared humanoid skeleton.

Every race uses the same bone names and the same REST ROTATIONS; only joint offsets differ. Animation clips hold
absolute local rotations, so they transfer. Two rules keep contacts exact on every race:
  * the whole leg chain (hips height, thigh, shin, ankle) is scaled by one number `leg`; Godot's
    Skeleton3D.motion_scale = leg scales the Hips position track, so feet stay planted;
  * shoulder width and the whole arm chain are scaled by one number `arm`, so both hands scale about the chest
    and a two-handed grip stays on the weapon axis.
Posture (hunch, long neck, ...) is expressed only as torso joint offsets.
"""
import numpy as np
from .mx import *

BONES = [("Root", None), ("Hips", "Root"), ("Spine", "Hips"), ("Chest", "Spine"), ("Neck", "Chest"), ("Head", "Neck")]
for s in "LR":
    BONES += [(f"Shoulder.{s}", "Chest"), (f"UpperArm.{s}", f"Shoulder.{s}"), (f"LowerArm.{s}", f"UpperArm.{s}"),
              (f"Hand.{s}", f"LowerArm.{s}"), (f"Weapon.{s}", f"Hand.{s}"),
              (f"UpperLeg.{s}", "Hips"), (f"LowerLeg.{s}", f"UpperLeg.{s}"), (f"Foot.{s}", f"LowerLeg.{s}")]
PARENT = dict(BONES); NAMES = [b for b, _ in BONES]
ARM_DOWN = 50.0  # A-pose angle below horizontal

THIGH, SHIN, ANKLE, HIP_H = .435, .40, .085, .96      # human leg chain
UPPER, FORE = .285, .255                              # human arm chain
GRIP = {"L": v(.028, .088, 0), "R": v(-.028, .088, 0)}  # grip point in hand space (palm side)
W_REL = rx(90)                                        # Weapon frame in Hand frame: blade = thumb side, edge = knuckles

class Rig:
    def __init__(s, leg=1., arm=1., spine=(0, 0, .10), chest=(0, 0, .16), neck=(0, -.015, .285), head=(0, .012, .075),
                 clav=(0, -.005, .215), hipw=1., hand=1.):
        s.leg, s.arm, s.handk = leg, arm, hand
        up = np.eye(3)[:, [0, 2, 1]] * [1, 1, -1]        # X right, Y up, Z back (identity in Godot)
        dn = cols(v(1,0,0), v(0,0,-1), v(0,1,0))
        s.R = {}; s.P = {}
        for b in ("Root", "Hips", "Spine", "Chest", "Neck", "Head"): s.R[b] = up
        s.P["Root"] = v(0, 0, 0); s.P["Hips"] = v(0, 0, HIP_H * leg)
        s.P["Spine"] = s.P["Hips"] + v(*spine); s.P["Chest"] = s.P["Spine"] + v(*chest)
        s.P["Neck"] = s.P["Chest"] + v(*neck); s.P["Head"] = s.P["Neck"] + v(*head)
        a = np.radians(ARM_DOWN)
        for sd, k in (("L", -1), ("R", 1)):
            d = v(k * np.cos(a), 0, -np.sin(a)); Ra = frame_y(d, v(0, 1, 0))
            s.R[f"Shoulder.{sd}"] = frame_y(v(k, 0, 0), v(0, 1, 0))
            s.P[f"Shoulder.{sd}"] = s.P["Chest"] + v(*clav) + v(k * .03 * arm, 0, 0)
            p = s.P["Chest"] + v(*clav) + v(k * .185 * arm, 0, 0)
            for b, l in ((f"UpperArm.{sd}", UPPER), (f"LowerArm.{sd}", FORE), (f"Hand.{sd}", 0)):
                s.R[b] = Ra; s.P[b] = p; p = p + d * l * arm
            s.R[f"Weapon.{sd}"] = Ra @ W_REL; s.P[f"Weapon.{sd}"] = s.P[f"Hand.{sd}"] + Ra @ GRIP[sd] * arm
            h = s.P["Hips"] + v(k * .095 * leg * hipw, 0, -.04 * leg)
            s.P[f"UpperLeg.{sd}"] = h; s.P[f"LowerLeg.{sd}"] = h + v(0, 0, -THIGH * leg); s.P[f"Foot.{sd}"] = h + v(0, 0, -(THIGH + SHIN) * leg)
            s.R[f"UpperLeg.{sd}"] = s.R[f"LowerLeg.{sd}"] = dn; s.R[f"Foot.{sd}"] = np.eye(3)
        s.off = {b: (s.R[p].T @ (s.P[b] - s.P[p]) if p else s.P[b]) for b, p in BONES}
        s.Rl = {b: (s.R[p].T @ s.R[b] if p else s.R[b]) for b, p in BONES}
        s.len = {b: .1 for b in NAMES}
        s.len.update({"Hips": .1, "Spine": .16, "Chest": .28, "Neck": .08, "Head": .2, "Root": .15})
        for sd in "LR":
            s.len.update({f"Shoulder.{sd}": .15*arm, f"UpperArm.{sd}": UPPER*arm, f"LowerArm.{sd}": FORE*arm, f"Hand.{sd}": .1*arm,
                          f"Weapon.{sd}": .2, f"UpperLeg.{sd}": THIGH*leg, f"LowerLeg.{sd}": SHIN*leg, f"Foot.{sd}": .16*leg})

HUMAN = Rig()

def two_bone(a, t, l1, l2, pole, elbow):
    """Returns (R1, R2) world rotations. Middle joint moves toward `pole`."""
    d = t - a; L = np.linalg.norm(d); m = (l1 + l2)
    L2 = min(L, m * .9985); L2 = max(L2, abs(l1 - l2) + .02); d = norm(d)
    p = np.asarray(pole, float); p = p - d * (p @ d)
    if np.linalg.norm(p) < 1e-4: p = v(0, 1, 0) - d * d[1]
    p = norm(p); c = np.clip((l1*l1 + L2*L2 - l2*l2) / (2*l1*L2), -1, 1); s = np.sqrt(1 - c*c)
    mid = a + (d * c + p * s) * l1; end = a + d * L2
    y1, y2 = norm(mid - a), norm(end - mid); x = norm(np.cross(d, -p if elbow else p))
    return cols(x, y1, np.cross(x, y1)), cols(x, y2, np.cross(x, y2)), end

def W(d, e):
    """Weapon orientation as quaternion from blade direction and edge direction (chest space unless noted)."""
    y = norm(d); e = np.asarray(e, float); z = -norm(e - y * (e @ y)); return m2q(cols(np.cross(y, z), y, z))

# ---- pose channels -------------------------------------------------------------------------------------------------
# hp hips offset(3) | hr hips yaw,pitch,roll | sp torso yaw,pitch,roll relative to hips | lk head look yaw,pitch,roll (world)
# hw head look weight | rh, lh grip positions in hand frame (metres) | rw, lw weapon quats | rm, lm 1=oriented by weapon quat, 0=loose
# rt, lt loose-hand (twist, flex) | lg 1=left hand locked on weapon shaft at distance gd below right | re, le elbow pole
# fr, fl foot (x, y, z, yaw, pitch) | ff 1 = feet in hips space | kr, kl knee outward bias | cf 1 = hand frame is chest, 0 = root-at-chest-height
STAND = dict(hp=v(0,0,-.003), hr=v(0,0,0), sp=v(0,2,0), lk=v(0,0,0), hw=v(1), rh=v(.27,.07,-.565), lh=v(-.27,.07,-.565),
             rw=W((.12,.75,-.65),(0,-.6,-.7)), lw=W((-.1,.95,-.2),(0,-.2,-1)), rm=v(0.), lm=v(0.), rt=v(0,0), lt=v(0,0), lg=v(0.), gd=v(.24),
             re=v(.28,-.9,-.3), le=v(-.28,-.9,-.3), fr=v(.115,0,0,9,0), fl=v(-.115,0,0,-9,0), ff=v(0.), kr=v(.12), kl=v(.12), cf=v(1.), sh=v(0.,0.))
DIRCH = ("rh", "lh"); QCH = ("rw", "lw")

def solve(P, rig=HUMAN):
    R, X = {}, {}; R0 = rig.R
    g = lambda k: P[k]
    def place(b):
        p = PARENT[b]; X[b] = X[p] + R[p] @ rig.off[b]
    R["Root"] = R0["Root"]; X["Root"] = v(0, 0, 0)
    Dh = eul(*g("hr")); R["Hips"] = Dh @ R0["Hips"]; X["Hips"] = rig.P["Hips"] + g("hp") * rig.leg
    sp = g("sp"); D1 = Dh @ eul(*(sp * .45)); D2 = D1 @ eul(*(sp * .55))
    R["Spine"] = D1 @ R0["Spine"]; place("Spine"); R["Chest"] = D2 @ R0["Chest"]; place("Chest"); place("Neck")
    rv = rotvec(D2.T @ eul(*g("lk"))); a = np.linalg.norm(rv); lim = np.radians(72)
    if a > lim: rv = rv / a * lim
    rv = rv * float(g("hw")[0]); R["Neck"] = D2 @ expm(rv * .4) @ R0["Neck"]; place("Head"); R["Head"] = D2 @ expm(rv) @ R0["Head"]
    mid = X["Chest"] + D2 @ ((rig.P["UpperArm.L"] + rig.P["UpperArm.R"]) / 2 - rig.P["Chest"])
    cf = float(g("cf")[0]); Fr = slerpm(np.eye(3), D2, cf); org = mid
    Rw = None; sh = g("sh")
    for sd, k in (("R", 1), ("L", -1)):
        lo = sd.lower(); tgt = org + Fr @ (g(lo + "h") * rig.arm)
        wq = Fr @ q2m(g(lo + "w")); m = float(g(lo + "m")[0]); lg = float(g("lg")[0]) if sd == "L" else 0.
        place(f"Shoulder.{sd}"); pole = Fr @ g(lo + "e")
        if lg > 0:   # grip slides up the shaft when the full spacing is out of reach
            sh_ = X["Shoulder.L"] + D2 @ R0["Shoulder.L"] @ rig.off["UpperArm.L"]; gd = float(g("gd")[0])
            for _ in range(24):
                on = X["Weapon.R"] + Rw @ v(0, -gd * rig.arm, 0)
                if np.linalg.norm(on - sh_) < (UPPER + FORE + .035) * rig.arm or gd < .10: break
                gd -= .0125
            tgt = lerp(tgt, on, lg)
        # clavicle follows the arm: raise when reaching up, protract when reaching forward / across
        rest = D2 @ R0[f"Shoulder.{sd}"]; pivot = X[f"Shoulder.{sd}"] + rest @ rig.off[f"UpperArm.{sd}"]
        dl = D2.T @ norm(tgt - pivot); reach = np.linalg.norm(tgt - pivot) / ((UPPER + FORE) * rig.arm)
        up = np.clip(dl[2] + .35, 0, 1.35) * 22 + sh[0 if sd == "L" else 1]; fw = np.clip(dl[1], -.6, 1) * 16 * min(reach, 1) + np.clip(-k * dl[0], 0, 1) * 12
        R[f"Shoulder.{sd}"] = D2 @ rz(k * fw) @ ry(-k * up) @ R0[f"Shoulder.{sd}"]; place(f"UpperArm.{sd}"); A = X[f"UpperArm.{sd}"]
        Rh = None; Rr = None; gp = GRIP[sd] * rig.arm
        for it in range(7):
            wr = tgt - (Rh @ gp if Rh is not None else norm(tgt - A) * .07)
            R1, R2, end = two_bone(A, wr, UPPER * rig.arm, FORE * rig.arm, pole, True)
            if it == 6:     # orientation settled: last pass only re-aims the arm so the grip lands exactly
                rel = R2.T @ Rh; sw = align(v(0,1,0), rel[:, 1]); tw = sw.T @ rel; ta = np.clip(np.degrees(np.arctan2(tw[0,2], tw[0,0])), -125, 125); break
            t, f = g(lo + "t"); loose = R2 @ ry(t * k) @ rx(f)
            want = wq
            if lg > 0:   # free to spin about the shaft: keep knuckles in line with the forearm
                y = Rw[:, 1]; e = R2[:, 1]; e = e - y * (e @ y); z = -norm(e); want = slerpm(wq, cols(np.cross(y, z), y, z), lg); mm = max(m, lg)
            else: mm = m
            Hd = slerpm(loose, want @ W_REL.T, mm)
            # split wrist: twist into forearm, limit the swing, rest goes to grip slack
            rel = R2.T @ Hd; y = rel[:, 1]; sw = align(v(0,1,0), y); tw = sw.T @ rel; ta = np.degrees(np.arctan2(tw[0,2], tw[0,0]))
            sv = rotvec(sw); sa = np.linalg.norm(sv); lm = np.radians(50)
            if sa > lm: sv = sv / sa * (lm + (sa - lm) * .25)
            ta = np.clip(ta, -125, 125); new = R2 @ expm(sv) @ ry(ta); Rh = new if Rh is None else slerpm(Rh, new, .65)
        R[f"UpperArm.{sd}"] = R1; R[f"LowerArm.{sd}"] = R2 @ ry(ta * .5); place(f"LowerArm.{sd}"); place(f"Hand.{sd}"); R[f"Hand.{sd}"] = Rh
        place(f"Weapon.{sd}"); R[f"Weapon.{sd}"] = slerpm(Rh @ W_REL, want, mm)
        if sd == "R": Rw = R["Weapon.R"]
    ff = float(g("ff")[0]); hb = X["Hips"] - Dh @ (rig.P["Hips"])
    for sd, k in (("R", 1), ("L", -1)):
        f = g("f" + sd.lower()); place(f"UpperLeg.{sd}"); A = X[f"UpperLeg.{sd}"]; l1, l2 = THIGH * rig.leg, SHIN * rig.leg
        def foot(pitch):
            Rf = rz(-f[3]) @ rx(-pitch); piv = v(0, .115, -ANKLE) if pitch >= 0 else v(0, -.045, -ANKLE)
            an = v(f[0], f[1], f[2] + ANKLE) + rz(-f[3]) @ piv - Rf @ piv; an = an * rig.leg
            if ff > 0:
                an = lerp(an, hb + Dh @ an, ff); Rf = slerpm(Rf, Dh @ Rf, ff)
            lo_ = min(an[2] + (Rf @ v(0, y, -ANKLE))[2] * rig.leg for y in (-.06, .14))
            return Rf, an - v(0, 0, min(0, lo_))     # never below the floor
        pitch = f[4]; Rf, an = foot(pitch)
        if ff < .5:
            n = 0
            while np.linalg.norm(an - A) > (l1 + l2) * .992 and 0 <= pitch < 62 and n < 40: pitch += 2; n += 1; Rf, an = foot(pitch)
        yawdir = rz(-f[3]) @ v(0, 1, 0); yawdir = lerp(yawdir, Dh @ yawdir, ff); hf = Dh @ v(0, 1, 0)
        pole = norm(yawdir) * .7 + hf * .4 + Dh @ v(k * float(g("k" + sd.lower())[0]), 0, 0) + (v(0, 0, .25) if ff < .5 else Dh @ v(0, 0, .25))
        R1, R2, end = two_bone(A, an, l1, l2, pole, False)
        R[f"UpperLeg.{sd}"], R[f"LowerLeg.{sd}"], R[f"Foot.{sd}"] = R1, R2, Rf; place(f"LowerLeg.{sd}"); place(f"Foot.{sd}")
    return R, X

def local(R, rig=HUMAN):
    return {b: (R[p].T @ R[b] if p else R[b]) for b, p in BONES}

def mirror(P):
    """Left/right mirrored pose."""
    Q = {k: np.array(x, float) for k, x in P.items()}
    sx = v(-1, 1, 1)
    def mq(q):
        m = q2m(q); f = np.diag([-1., 1, 1]); return m2q(f @ m @ f)
    Q["hp"] = P["hp"] * sx; Q["hr"] = P["hr"] * v(-1, 1, -1); Q["sp"] = P["sp"] * v(-1, 1, -1); Q["lk"] = P["lk"] * v(-1, 1, -1)
    for a, b in (("rh", "lh"), ("re", "le")): Q[a], Q[b] = P[b] * sx, P[a] * sx
    for a, b in (("rm", "lm"), ("rt", "lt"), ("kr", "kl")): Q[a], Q[b] = P[b], P[a]
    Q["rw"], Q["lw"] = mq(P["lw"]), mq(P["rw"]); Q["fr"], Q["fl"] = P["fl"] * v(-1, 1, 1, -1, 1), P["fr"] * v(-1, 1, 1, -1, 1); Q["sh"] = P["sh"][::-1]
    return Q
