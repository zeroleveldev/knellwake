"""Clip description, evaluation, key reduction. Pure numpy; see bl.py for the Blender side."""
import numpy as np
from .mx import *
from .rig import *

FPS = 30
CLIPS = {}
# body leads, weapon trails: positive = later. Applied to strikes via lag=SWING
SWING = {"hr": -.035, "hp": -.03, "sp": -.018, "rw": .012, "lh": .02, "lw": .03, "lk": -.02, "sh": -.02}
SOFT = {"sp": .02, "lk": .04, "lh": .05, "rh": .03, "rw": .05, "lw": .06, "sh": .03}

def pose(base=STAND, **kw):
    P = {k: np.array(x, float) for k, x in base.items()}
    for k, x in kw.items():
        if k not in P: raise KeyError(k)
        x = np.atleast_1d(np.array(x, float))
        if x.shape != P[k].shape: raise ValueError(f"{k}: {x.shape} != {P[k].shape}")
        P[k] = x
    return P

def tip_length(n):
    for k, l in (("2h", 1.30), ("dagger", .32), ("staff", .95), ("spin_attack", 1.3), ("leap_slam", 1.3), ("1h", .9), ("dash_strike", .9), ("enemy_", .95), ("golem", 0)):
        if k in n: return l
    return 0
class Clip:
    def __init__(s, name, length, base, keys, loop=False, hits=(), cancel=None, speed=None, lag=None, layers=(), extra=None, tip=None, reg=None):
        s.name, s.len, s.loop, s.hits, s.speed = name, np.ceil(length * FPS - 1e-3) / FPS, loop, list(hits), speed
        s.cancel = cancel if cancel is not None else (0.0 if loop else s.len); s.lag = lag or {}; s.tip = tip if tip is not None else tip_length(name); s.layers = list(layers); s.extra = extra or {}
        s.base = pose(base); tr = {}
        for t, kw in [(0.0, base)] + list(keys):
            t = s.len + t if t < 0 else t
            assert t <= s.len + 1e-4, (name, t)
            kw = kw if isinstance(kw, dict) else dict(kw)
            for k, x in kw.items():
                x = np.atleast_1d(np.array(x, float)); assert k in s.base and x.shape == s.base[k].shape, (name, k, x.shape)
                L = tr.setdefault(k, [])
                if L and abs(L[-1][0] - t) < 1e-6: L[-1] = (t, x)
                else: assert not L or t > L[-1][0], (name, k, t); L.append((t, x))
        s.tr = tr; (CLIPS if reg is None else reg)[name] = s

    def poses(s):
        n = max(2, round(s.len * FPS) + 1); T = np.arange(n) / FPS; out = [dict() for _ in T]
        for k, L in s.tr.items():
            kt = np.array([a for a, _ in L]); kv = np.array([b for _, b in L]); per = s.len if s.loop else 0.
            t = T - s.lag.get(k, 0.)
            if not s.loop: t = np.clip(t, 0, s.len)
            if k in QCH:
                for i in range(1, len(kv)):
                    if kv[i] @ kv[i-1] < 0: kv[i] = -kv[i]
                y = pchip(kt, kv, t, per); y /= np.linalg.norm(y, axis=1, keepdims=True)
            elif k in DIRCH:
                r = np.linalg.norm(kv, axis=1); d = pchip(kt, kv / r[:, None], t, per); d /= np.linalg.norm(d, axis=1, keepdims=True)
                y = d * pchip(kt, r, t, per)[:, None]
            else: y = pchip(kt, kv, t, per)
            for i in range(n): out[i][k] = np.array(y[i])
        for i, t in enumerate(T):
            for f in s.layers: f(t, out[i], s)
        if s.loop: out[-1] = out[0]
        return T, out

    def bake(s, rig=HUMAN):
        T, ps = s.poses(); q = {b: [] for b in NAMES}; hips = []; world = []
        for P in ps:
            R, X = solve(P, rig)
            if s.tip:   # keep the blade out of the floor by lifting it about the grip
                for _ in range(3):
                    y = R["Weapon.R"][:, 1]; z = X["Weapon.R"][2] + y[2] * s.tip
                    if z > .01: break
                    want = np.clip((.02 - X["Weapon.R"][2]) / s.tip, -.95, .5); h = v(y[0], y[1], 0)
                    if np.linalg.norm(h) < .2: h = R["Hips"] @ v(0, 0, -1) * v(1, 1, 0)
                    y2 = norm(h) * np.sqrt(1 - want * want) + v(0, 0, want); Q = align(y, y2) @ R["Weapon.R"]; cf = float(P["cf"][0])
                    P["rw"] = m2q((R["Chest"] @ HUMAN.R["Chest"].T).T @ Q if cf > .5 else Q); P["rm"] = np.maximum(P["rm"], 1.); R, X = solve(P, rig)
            L = local(R, rig); hips.append(X["Hips"]); world.append((R, X))
            for b in NAMES:
                a = m2q(L[b])
                if q[b] and a @ q[b][-1] < 0: a = -a
                q[b].append(a)
        return T, {b: np.array(a) for b, a in q.items()}, np.array(hips), world

    def timing(s):
        d = {"length": round(s.len, 3), "hits": [round(h, 3) for h in s.hits], "cancel": round(s.cancel, 3), "loop": s.loop}
        if s.speed: d["speed"] = round(s.speed, 3)
        d.update(s.extra); return d

# ---- layers ----------------------------------------------------------------------------------------------------
def breathe(amp=1., period=None, sway=1.):
    def f(t, P, c):
        w = 2 * np.pi * t / (period or c.len); b = np.sin(w)
        P["sp"] = P["sp"] + v(.5 * sway * np.sin(w + 1), -1.6 * b * amp, 0); P["hp"] = P["hp"] + v(.006 * sway * np.sin(w + .6), 0, -.004 * (1 - b) * amp)
        P["rh"] = P["rh"] + v(.003, .004, .007) * amp * np.sin(w - .5); P["lh"] = P["lh"] + v(-.003, .004, .007) * amp * np.sin(w - .7)
        P["lk"] = P["lk"] + v(1.5 * sway * np.sin(w + 2), .8 * np.sin(w - .9), 0); P["sh"] = P["sh"] + 2.5 * amp * np.sin(w - .2)
    return f
def tremble(amp, freq, t0=0, t1=99):
    def f(t, P, c):
        if t0 <= t <= t1:
            k = np.sin(np.pi * np.clip((t - t0) / (min(t1, c.len) - t0), 0, 1)) if t1 < 99 else 1
            n = np.sin(t * freq * 2 * np.pi); m = np.sin(t * freq * 1.37 * 2 * np.pi + 1)
            P["sp"] = P["sp"] + v(n, m, m * .6) * amp * k; P["rh"] = P["rh"] + v(n, m, n) * .006 * amp * k; P["lh"] = P["lh"] + v(m, n, -n) * .006 * amp * k
    return f

# ---- key reduction ----------------------------------------------------------------------------------------------
def reduce_quat(T, Q, tol):
    """Indices kept so that slerp between them stays within tol degrees."""
    def rec(a, b, keep):
        if b - a < 2: return
        u = ((T[a+1:b] - T[a]) / (T[b] - T[a]))[:, None]; q0, q1 = Q[a], Q[b]; d = np.clip(q0 @ q1, -1, 1); th = np.arccos(abs(d)); q1 = q1 if d >= 0 else -q1
        I = q0 * (1 - u) + q1 * u if th < 1e-4 else (np.sin((1-u)*th) * q0 + np.sin(u*th) * q1) / np.sin(th)
        I /= np.linalg.norm(I, axis=1, keepdims=True)
        e = np.degrees(2 * np.arccos(np.clip(np.abs((I * Q[a+1:b]).sum(1)), 0, 1))); i = int(np.argmax(e))
        if e[i] > tol: m = a + 1 + i; keep.add(m); rec(a, m, keep); rec(m, b, keep)
    k = {0, len(T) - 1}; rec(0, len(T) - 1, k)
    if len(k) == 2 and abs(Q[0] @ Q[-1]) > 1 - 1e-8: k = {0}
    return sorted(k)
def reduce_vec(T, V, tol):
    def rec(a, b, keep):
        if b - a < 2: return
        u = ((T[a+1:b] - T[a]) / (T[b] - T[a]))[:, None]; e = np.linalg.norm(V[a] * (1-u) + V[b] * u - V[a+1:b], axis=1); i = int(np.argmax(e))
        if e[i] > tol: m = a + 1 + i; keep.add(m); rec(a, m, keep); rec(m, b, keep)
    k = {0, len(T) - 1}; rec(0, len(T) - 1, k)
    if len(k) == 2 and np.linalg.norm(V[0] - V[-1]) < 1e-5: k = {0}
    return sorted(k)
