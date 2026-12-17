"""Numeric QA of the humanoid clips: loop closure, foot skate at reference speed, foot/weapon ground penetration, unreachable hands."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.anim import *
from kw import clips
TIP = {"1h": .88, "2h": 1.30, "dagger": .32, "staff": .95}
for c in CLIPS.values():
    T, q, hips, W_ = c.bake(); msg = []; ps = c.poses()[1]
    if c.loop:
        e = max(np.degrees(2*np.arccos(min(1, abs(a[0] @ a[-1])))) for a in q.values())
        if e > .5 or np.linalg.norm(hips[0]-hips[-1]) > .002: msg.append(f"loop gap {e:.1f}")
    sole = []
    for i, (R, X) in enumerate(W_):
        for s in "LR":
            F = X[f"Foot.{s}"]; pts = [F + R[f"Foot.{s}"] @ v(0, y, -ANKLE) for y in (-.06, .14)]; sole.append((i, s, min(p[2] for p in pts), F[:2], pts))
    lo = min(x[2] for x in sole)
    if lo < -.035: msg.append(f"foot {lo:.3f}@{[x[0] for x in sole if x[2]==lo][0]/30:.2f}")
    if c.speed and c.name not in ("ride_run",):
        d = {"walk_b": (0,-1), "run_b": (0,-1), "walk_l": (-1,0), "run_l": (-1,0), "walk_r": (1,0), "run_r": (1,0)}.get(c.name, (0,1)); sk = []
        for s in "LR":
            S = [x for x in sole if x[1] == s]
            for a, b in zip(S, S[1:]):
                pa, pb = a[4][1], b[4][1]
                if pa[2] < .008 and pb[2] < .008 and abs(ps[a[0]]['f'+s.lower()][2]) < .004 and abs(ps[b[0]]['f'+s.lower()][2]) < .004: sk.append(np.linalg.norm((pb-pa)[:2]*30 + np.array(d)*c.speed))
        msg.append(f"skate mean {np.mean(sk) if sk else -1:.2f} max {max(sk) if sk else -1:.2f} of {c.speed} m/s ({len(sk)} fr)")
    key = next((k for k in TIP if k in c.name), "2h" if c.name in ("leap_slam", "spin_attack") else "1h" if c.name == "dash_strike" or c.name.startswith("enemy") else None)
    if key and not c.name.startswith("enemy_s") or c.name in ("enemy_slash_1", "enemy_sweep", "enemy_slash_3"):
        z = [(X["Weapon.R"] + R["Weapon.R"][:, 1] * TIP[key])[2] for R, X in W_]
        if min(z) < -.04: msg.append(f"tip {min(z):.2f}@{int(np.argmin(z))/30:.2f}")
    if max(float(p["lg"][0]) for p in ps) == 1:
        off = lambda R, X: (lambda d: np.linalg.norm(d - R["Weapon.R"][:, 1] * (d @ R["Weapon.R"][:, 1])))(X["Weapon.L"] - X["Weapon.R"])
        g = max(off(R, X) for (R, X), p in zip(W_, ps) if float(p["lg"][0]) == 1)
        if g > .025: msg.append(f"left grip off {g:.3f}")
    if msg: print(f"{c.name:24s}", "; ".join(msg))
