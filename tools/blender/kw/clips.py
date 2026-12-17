"""The shared humanoid animation library. Importing this module registers every clip in anim.CLIPS.

Hand positions are metres in chest space (origin midway between the shoulder joints, x right, y forward, z up), so torso
rotation carries the arms. D(dir, edge) is a blade orientation in the same space. Full arm reach is about 0.62 from (+-0.185,0,0).
"""
from .anim import *
D = W
UP, FWD, DOWN = (0, 0, 1), (0, 1, 0), (0, 0, -1)

class K:
    """Key collector: at(t, channels), step(foot, t0, t1, target)."""
    def __init__(s, base): s.k = {}; s.base = base; s.foot = {"fr": base["fr"], "fl": base["fl"]}
    def at(s, t, *ds, **kw):
        e = s.k.setdefault(round(t, 4), {})
        for d in ds: e.update(d)
        e.update(kw); return s
    def step(s, f, t0, t1, to, h=.07, heel=28):
        a = np.array(s.foot[f], float); b = np.array(to, float); b = np.concatenate([b, a[len(b):]]); m = (a + b) / 2; m[2] = max(a[2], b[2]) + h; m[4] = heel
        s.at(t0, **{f: a}); s.at((t0 + t1) / 2, **{f: m}); s.at(t1, **{f: b}); s.foot[f] = b; return s
    def keys(s): return sorted(s.k.items())
def clip(name, L, base, k, **kw):
    ks = k.keys() if isinstance(k, K) else k
    b = pose(base)
    if ks and ks[0][0] == 0: b = pose(b, **ks[0][1]); ks = ks[1:]
    return Clip(name, L, b, ks, **kw)

def wc(d):
    """Convert wrh / wrw (root-aligned hand position about the shoulder centre, root-aligned blade dir, edge) to chest space for this pose's torso."""
    d = dict(d); M = eul(*d["hr"]) @ eul(*(np.array(d["sp"], float) * .45)) @ eul(*(np.array(d["sp"], float) * .55))
    for h in "rl":
        if f"w{h}h" in d: d[f"{h}h"] = M.T @ v(*d.pop(f"w{h}h"))
        if f"w{h}w" in d: a, e = d.pop(f"w{h}w"); d[f"{h}w"] = D(M.T @ v(*a), M.T @ v(*e))
    return d

# ==== stances =====================================================================================================
G1 = pose(hp=(0, 0, -.075), hr=(30, 4, 0), sp=(-8, 8, -2), lk=(0, 2, 0), rh=(.25, .27, -.27), rw=D((.06, .58, .80), (0, .8, -.55)), rm=1, lh=(-.19, .33, -.22), lt=(20, 10),
          lw=D((0, .1, 1), (1, .35, 0)), fr=(.15, -.20, 0, 34, 0), fl=(-.10, .17, 0, -2, 0), re=(.5, -.6, -.6), le=(-.6, -.4, -.6))
G2 = pose(G1, hp=(0, 0, -.095), hr=(36, 5, 0), sp=(-8, 8, 0), rh=(.14, .34, -.20), rw=D((.16, .12, .97), (-.1, 1, -.1)), lg=1, gd=.24, fr=(.17, -.25, 0, 40, 0), fl=(-.12, .21, 0, -2, 0), re=(.6, -.3, -.7), le=(-.6, -.3, -.7))
GD = pose(G1, hp=(0, 0, -.13), hr=(22, 12, 0), sp=(-4, 14, 0), lk=(0, 4, 0), rh=(.20, .33, -.20), rw=D((-.25, .85, .35), (-.4, .3, -.8)), lh=(-.20, .36, -.10), lt=(-20, 5), fr=(.16, -.22, 0, 30, 12), fl=(-.12, .18, 0, -4, 0))
GS = pose(G1, hp=(0, 0, -.055), hr=(34, 3, 0), sp=(-8, 5, 0), rh=(.17, .36, -.10), rw=D((.24, .16, .96), (-.2, 1, -.1)), lg=1, gd=.42, re=(.7, -.3, -.6), le=(-.7, -.2, -.6))
GB = pose(G1, hp=(0, 0, -.06), hr=(48, 3, 0), sp=(4, 4, 0), rh=(.16, .30, -.36), rm=0, lh=(-.30, .40, -.26), lw=D((.35, .2, .9), (-.6, .8, 0)), lm=1, re=(.6, -.6, -.4), le=(-.7, -.3, -.6))
CB = dict(hp=v(0, 0, -.075))

# ==== idles =======================================================================================================
def shift(amp=.02, n=1):
    """slow weight shift from foot to foot"""
    def f(t, P, c):
        w = 2 * np.pi * n * t / c.len; P["hp"] = P["hp"] + v(amp * np.sin(w), 0, -.006 * abs(np.sin(w))); P["hr"] = P["hr"] + v(1.5 * np.sin(w + .4), 0, -1.6 * np.sin(w)); P["sp"] = P["sp"] + v(-2 * np.sin(w), 0, 2.4 * np.sin(w - .15))
    return f
def guard_bob(per=1.0, amp=.012):
    def f(t, P, c):
        w = 2 * np.pi * t / per; P["hp"] = P["hp"] + v(.008 * np.sin(w * .5 * 1), .006 * np.sin(w), -amp * (1 - np.cos(w)) / 2); P["sp"] = P["sp"] + v(1.2 * np.sin(w - .6), 1.2 * np.sin(w - .9), 0)
        P["rh"] = P["rh"] + v(.004, .008, .012) * np.sin(w - 1.1); P["lh"] = P["lh"] + v(-.004, .006, .010) * np.sin(w - 1.5)
    return f
relaxed = pose(sp=(0, 3, 0), hr=(6, 0, 0), fr=(.13, -.04, 0, 16, 0), fl=(-.11, .05, 0, -7, 0), rt=(-10, 4), lt=(-14, 8), rh=(.28, .07, -.555), lh=(-.265, .09, -.555))
Clip("idle", 4.0, relaxed, [(1.2, dict(lk=(0, 0, 0))), (2.0, dict(lk=(-9, 1, -1))), (2.9, dict(lk=(5, 2, 1)))], loop=True, layers=[breathe(period=2.0), shift(.018)])
Clip("idle_combat", 2.0, G1, [], loop=True, layers=[guard_bob()])
Clip("idle_combat_2h", 2.0, G2, [], loop=True, layers=[guard_bob()])
Clip("idle_combat_dagger", 1.6, GD, [], loop=True, layers=[guard_bob(.8, .02)])
Clip("idle_combat_staff", 2.0, GS, [], loop=True, layers=[guard_bob()])
Clip("idle_combat_bow", 2.0, GB, [], loop=True, layers=[guard_bob()])

# ==== locomotion ==================================================================================================
def gait(speed, st, dirdeg=0., bob=.02, z0=-.02, run=False, lift=.09, sway=.02, hy=7., lean=3., arm=.2, hipturn=0., width=.085, toeoff=40, sy=2., armz=None, kick=0., roll=3., trail=0.):
    """Foot targets in phase-locked stance/swing; stance velocity equals -speed so feet do not slide at `speed`."""
    d = v(np.sin(np.radians(dirdeg)), np.cos(np.radians(dirdeg)), 0); back = np.cos(np.radians(dirdeg)) < -.1
    def f(t, P, c):
        u = t / c.len; a = speed * c.len * st / 2; Ts = (1 - st) * c.len
        for key, off, k in (("fl", 0., -1), ("fr", .5, 1)):
            p = (u + off) % 1
            if p < st:
                q = p / st; x = a - 2 * a * q; z = 0.; toe = toeoff * smooth(.5, 1., q) ** 1.3 if not back else -14 * smooth(.7, 1, q)
                pitch = toe - (16 if not run else 4) * (1 - smooth(0, .22, q)) * (1 if not back else -1.6)
                kz = 0
            else:
                w = (p - st) / (1 - st); m = -speed * Ts * (.32 if run else .55); h = lambda w: (1 + 2*w) * (1-w)**2 * -a + w*w*(3-2*w) * a + m * (w*(1-w)**2 - w*w*(1-w)); x = h(w)
                z = lift * np.sin(np.pi * w ** .8) ** 1.2 + kick * np.sin(np.pi * np.clip(w * 1.5, 0, 1)) ** 2
                e0, e1 = (toeoff, -(16 if not run else 4)) if not back else (-14, 16 * 1.6)
                pitch = lerp(e0, e1, smooth(.0, .9, w)) + (toeoff * .55 * np.sin(np.pi * np.clip(w * 1.6, 0, 1)) if not back else 0)
            w_ = width * (1 - .3 * abs(d[0])) if abs(d[0]) < .9 else width * 1.15
            x -= trail; P[key] = v(k * w_ + d[0] * x, d[1] * x + P["hp"][1] * .5, z, k * 7 + hipturn * .85, pitch)
        ph = 2 * np.pi * u; mid = st / 2 if run else .05 ; b2 = np.cos(2 * (ph - 2 * np.pi * mid))
        P["hp"] = P["hp"] + v(-sway * np.cos(ph - np.pi * st), 0, z0 - bob * b2)
        P["hr"] = v(hipturn + hy * np.cos(ph + .25) * (d[1] if not back else -1), lean * .35 + 1.5 * np.cos(2 * ph - 1.), roll * np.cos(ph - np.pi * st))
        P["sp"] = P["sp"] + v(-hipturn * .95 - sy * hy * np.cos(ph + .05) * (d[1] if not back else -1), lean * .65 + 2. * np.cos(2 * ph - 1.6) * (1.5 if run else .7), -roll * 1.35 * np.cos(ph - np.pi * st - .25))
        s = 1 if not back else -1; cR, cL = np.cos(ph - .12) * s, -np.cos(ph - .22) * s
        for hk, k, q in (("rh", 1, cR), ("lh", -1, cL)):
            am = arm * (.62 if hk == "rh" else 1.)
            if run: P[hk] = v(k * (.285 - .085 * max(q, 0)), .10 + am * q, (armz or -.36) + .13 * q * (am / .28) + .03 * abs(q))
            else: P[hk] = v(k * (.275 - .03 * max(q, 0)), .09 + am * q, -.56 + .06 * q * q + .02 * max(q, 0))
        P["lk"] = v(0, 2, 0) + v(1.5 * np.cos(ph), 1.2 * np.cos(2 * ph - 2), 0)
        P["sh"] = v(3 * cL, 3 * cR)
    return f
WALKP = pose(rt=(-14, 4), lt=(-14, 10)); RUNP = pose(rt=(-30, 2), lt=(-10, 10), re=(.55, -.8, -.2), le=(-.5, -.85, -.1))
def loco(name, L, base, speed, st, d, **kw): Clip(name, L, base, [], loop=True, speed=speed, layers=[gait(speed, st, d, **kw)])
loco("walk_f", 1.0, WALKP, 1.6, .60, 0, arm=.19, hy=8, lean=3)
loco("walk_b", 1.0, WALKP, 1.2, .62, 180, arm=.10, hy=5, lean=-1, lift=.07)
loco("walk_l", 1.0, WALKP, 1.2, .60, -90, arm=.07, hy=3, lean=3, hipturn=-18, lift=.07, width=.16, toeoff=22)
loco("walk_r", 1.0, WALKP, 1.2, .60, 90, arm=.07, hy=3, lean=3, hipturn=18, lift=.07, width=.16, toeoff=22)
loco("run_f", .6667, RUNP, 5.0, .30, 0, run=True, bob=.038, z0=-.065, lift=.10, kick=.20, hy=11, lean=15, arm=.28, width=.07, toeoff=52, sway=.015, sy=2.1, roll=4, trail=.09)
loco("run_b", .6667, RUNP, 3.4, .36, 180, run=True, bob=.03, z0=-.07, lift=.15, hy=7, lean=2, arm=.16, toeoff=30)
loco("run_l", .6667, RUNP, 4.2, .33, -90, run=True, bob=.034, z0=-.075, lift=.13, kick=.05, hy=4, lean=9, arm=.16, hipturn=-48, width=.12, toeoff=40)
loco("run_r", .6667, RUNP, 4.2, .33, 90, run=True, bob=.034, z0=-.075, lift=.13, kick=.05, hy=4, lean=9, arm=.16, hipturn=48, width=.12, toeoff=40)
loco("sprint", .5667, RUNP, 7.5, .235, 0, run=True, bob=.045, z0=-.07, lift=.12, kick=.30, hy=15, lean=25, arm=.36, width=.055, toeoff=58, sway=.01, sy=2.0, armz=-.33, roll=5, trail=.14)

# two-handed carry: blade back over the right shoulder, both hands on the grip, shoulders still rolling with the stride
def carry(t, P, c):
    w = 2 * np.pi * t / c.len; n = c.len < .9; P["sp"] = P["sp"] * v(.55, 1, 1) + v(10, 0, 0); P["rh"] = v(.15, .27 + .015 * np.sin(2 * w), -.19 + (.022 if n else .010) * np.sin(2 * w - .9)); P["lg"] = v(1.); P["gd"] = v(.22); P["rm"] = v(1.)
    P["rw"] = D((.30, -.62 + .03 * np.sin(2 * w - 1.4), .74), (.2, .75, .6)); P["re"] = v(.8, -.2, -.6); P["le"] = v(-.6, 0, -.8)
Clip("walk_2h", 1.0, WALKP, [], loop=True, speed=1.6, layers=[gait(1.6, .60, 0, arm=.1, hy=8, lean=3), carry])
Clip("run_2h", .6667, RUNP, [], loop=True, speed=5.0, layers=[gait(5.0, .30, 0, run=True, bob=.038, z0=-.065, lift=.10, kick=.20, hy=11, lean=13, width=.07, toeoff=52, sway=.015, sy=2.1, roll=4, trail=.09), carry])
Clip("sprint_2h", .5667, RUNP, [], loop=True, speed=7.5, layers=[gait(7.5, .235, 0, run=True, bob=.045, z0=-.07, lift=.12, kick=.30, hy=15, lean=22, width=.055, toeoff=58, sway=.01, sy=2.0, roll=5, trail=.14), carry])

# ==== air / dodge =================================================================================================
AIR = pose(hp=(0, 0, .05), sp=(0, 8, 0), rh=(.42, .16, -.28), lh=(-.42, .20, -.22), fr=(.12, -.12, .12, 10, 30), fl=(-.12, .16, .26, -8, 15), re=(.6, -.7, -.2), le=(-.6, -.7, -.2))
k = K(pose(WALKP)); k.at(.08, hp=(0, -.02, -.20), sp=(0, 24, 0), hr=(0, 12, 0), rh=(.30, -.14, -.50), lh=(-.30, -.14, -.50)); k.at(.20, hp=(0, .03, .10), sp=(0, -6, 0), hr=(0, 4, 0), rh=(.36, .32, -.05), lh=(-.36, .34, .0), lk=(0, -6, 0))
k.at(.08, fr=(.12, -.02, 0, 9, 4), fl=(-.12, .02, 0, -9, 0)); k.at(.18, fr=(.12, -.05, .04, 9, 48), fl=(-.12, .02, .06, -9, 46)); k.at(.32, fr=(.12, -.16, .16, 9, 42), fl=(-.12, .18, .32, -9, 16)); k.at(.5, AIR)
clip("jump", .5, WALKP, k, cancel=.2, hits=[.14])
def flutter(t, P, c):
    w = 2 * np.pi * t / c.len; P["rh"] = P["rh"] + v(.02 * np.sin(w), .03 * np.cos(w), .045 * np.sin(w)); P["lh"] = P["lh"] + v(.02 * np.cos(w), .03 * np.sin(w), .045 * np.cos(w + .5)); P["fr"] = P["fr"] + v(0, .05 * np.sin(w), .02 * np.cos(w), 0, 6 * np.sin(w)); P["fl"] = P["fl"] + v(0, -.05 * np.sin(w), .02 * np.sin(w), 0, 6 * np.cos(w)); P["sp"] = P["sp"] + v(2 * np.sin(w), 2 * np.cos(w), 0)
Clip("fall", .8, pose(AIR, sp=(0, 12, 0), lk=(0, 14, 0)), [], loop=True, layers=[flutter])
k = K(AIR); k.at(0, fr=(.12, -.04, .02, 10, 18), fl=(-.12, .06, .02, -8, 14), hp=(0, 0, 0)); k.at(.07, fr=(.13, -.04, 0, 14, 0), fl=(-.13, .07, 0, -12, 0), hp=(0, -.02, -.20)); k.at(.12, hp=(0, -.03, -.27), sp=(0, 32, 0), hr=(0, 14, 0), rh=(.40, .18, -.46), lh=(-.40, .22, -.44), lk=(0, 10, 0))
k.at(.28, hp=(0, 0, -.06), sp=(0, 10, 0), hr=(0, 4, 0), rh=(.32, .08, -.54), lh=(-.32, .10, -.54), lk=(0, 2, 0)); k.at(.45, WALKP); k.k[.45].pop("fr"); k.k[.45].pop("fl"); k.at(.45, fr=WALKP["fr"], fl=WALKP["fl"])
clip("land", .45, AIR, k, cancel=.15)

def roller(t0, t1, total, heading=0., cz=.36, crel=(0, .16, .13)):
    """Hips orbit a low ball centre while pitching through `total` degrees along `heading`."""
    def f(t, P, c):
        q = smooth(t0, t1, t) * .55 + np.clip((t - t0) / (t1 - t0), 0, 1) * .45; w = smooth(t0 - .04, t0 + .10, t) * (1 - smooth(t1 - .08, t1 + .06, t)); h = heading * smooth(0, t0 + .08, t) * (1 - smooth(t1 - .02, c.len - .06, t))
        ang_ = total * q; hr0 = P["hr"].copy(); R = eul(h, ang_, 0); off = R @ v(*crel); C = v(0, .0, cz + .04 * np.cos(np.radians(2 * ang_)))
        tgt = C - off - v(0, 0, HIP_H) + eul(h) @ v(0, crel[1], 0) * 0; P["hp"] = lerp(P["hp"], tgt, w); P["hr"] = v(hr0[0] + h, hr0[1] + ang_, hr0[2])
    return f
TUCK = dict(sp=(0, 74, 0), hw=0, ff=1, rh=(.20, .30, -.44), lh=(-.20, .30, -.44), fr=(.10, .17, .52, 4, 34), fl=(-.10, .13, .56, -4, 34), kr=.35, kl=.35, lt=(-40, 20), rm=0, rt=(-35, 10), re=(.8, -.4, -.3), le=(-.8, -.4, -.3))
def roll(name, total, heading, back=False):
    B = pose(RUNP, hp=(0, 0, -.06), sp=(0, 8, 0), rh=(.27, .16, -.42), lh=(-.27, .16, -.42)); k = K(B); s = -1 if back else 1
    k.at(.07, hp=(0, .0, -.26), hr=(0, 18 if not back else -8, 0), sp=(0, 34 if not back else 20, 0), rh=(.22, .46, -.30), lh=(-.22, .50, -.28), ff=0, hw=.5, fr=(.11, -.10, 0, 9, 30), fl=(-.11, .10, 0, -9, 10))
    k.at(.17, TUCK); k.at(.36, TUCK); k.at(.47, hw=.6, ff=0, sp=(0, 40, 0), hp=(0, 0, -.36), rh=(.30, .30, -.46), lh=(-.30, .34, -.44), fr=(.12, -.14, 0, 9, 34), fl=(-.12, .16, 0, -9, 0))
    k.at(.62, pose(B, hp=(0, 0, -.12), sp=(0, 14, 0), fr=(.12, -.10, 0, 9, 12), fl=(-.12, .12, 0, -9, 0))); k.at(.70, B); k.k[.70].update(hw=1)
    return clip(name, .70, B, k, cancel=.5, layers=[roller(.07, .46, total, heading)], extra={"iframes": [.04, .42]})
roll("dodge_f", 360, 0); roll("dodge_b", -360, 0, True); roll("dodge_l", 360, -80); roll("dodge_r", 360, 80)

# ==== block, parry, reactions =====================================================================================
BL = pose(G1, hp=(0, -.02, -.13), hr=(24, 6, 0), sp=(-6, 12, 0), lh=(-.02, .40, -.08), lw=D((.05, -.08, 1), (1, .1, 0)), lm=1, rh=(.34, .12, -.30), rw=D((.42, .42, .80), (.1, .85, -.5)), le=(-.8, .1, -.7))
Clip("block", 1.6, BL, [], loop=True, layers=[guard_bob(.8, .01)])
k = K(BL); k.at(.06, hp=(0, -.12, -.17), hr=(30, -4, 0), sp=(-2, 2, 3), lh=(.0, .28, -.04), rh=(.30, .10, -.34), lk=(0, 6, 0), lw=D((.1, -.35, 1), (1, .1, 0))); k.at(.14, hp=(0, -.10, -.19)); k.at(.35, BL)
k.step("fr", .02, .12, (.16, -.30, 0), h=.03); k.step("fr", .18, .32, BL["fr"][:3], h=.03); clip("block_hit", .35, BL, k, cancel=.18)
k = K(BL); k.at(.06, hr=(34, 4, 0), sp=(8, 10, 0), lh=(.12, .30, -.16)); k.at(.14, hr=(8, 8, 0), sp=(-22, 10, 4), lh=(-.42, .44, .06), lw=D((-.35, .2, .9), (.4, 1, 0)), hp=(-.01, .05, -.12), rh=(.36, .02, -.28)); k.at(.21, lh=(-.52, .28, .10), sp=(-27, 8, 5), hp=(-.01, .06, -.12)); k.at(.34, lh=(-.46, .30, .0)); k.at(.55, G1)
clip("parry", .55, BL, k, hits=[.12], cancel=.3, lag={"hr": -.02, "lw": .02})
k = K(BL); k.at(.10, hp=(0, -.16, -.10), hr=(18, -20, 0), sp=(0, -22, 0), lh=(-.50, .12, .28), rh=(.50, .05, .22), lk=(0, -14, 0), lm=0, rw=D((.5, -.2, .8), (0, .9, .2)), hw=.7)
k.at(.26, hp=(0, -.22, -.16), hr=(22, -10, 4), sp=(6, 2, 6), lh=(-.46, .16, -.10), rh=(.46, .02, -.22)); k.at(.50, hp=(.02, -.18, -.26), hr=(20, 18, 2), sp=(0, 34, 0), lh=(-.28, .30, -.46), rh=(.30, .14, -.48), lk=(0, 26, 0), rw=D((.2, .7, -.5), (0, -.5, -.8))); k.at(.85, hp=(.01, -.12, -.23), sp=(0, 30, 0)); k.at(1.2, G1, lm=1)
k.step("fr", .04, .2, (.18, -.44, 0)); k.step("fl", .16, .34, (-.16, -.04, 0)); k.step("fr", .9, 1.04, G1["fr"][:3]); k.step("fl", 1.02, 1.18, G1["fl"][:3]); clip("guard_break", 1.2, BL, k, cancel=1.0)

k = K(G1); k.at(.07, hp=(0, -.09, -.09), hr=(20, -12, -3), sp=(14, -16, -5), lk=(8, -12, -6), hw=.6, rh=(.36, .20, -.18), lh=(-.34, .26, -.08)); k.at(.16, hp=(0, -.12, -.14), sp=(8, 6, -4), hr=(24, -2, -3), lk=(6, 12, -4), hw=.9); k.at(.42, G1); k.step("fr", .02, .13, (.17, -.31, 0)); k.step("fr", .22, .38, G1["fr"][:3], h=.04)
clip("hit_f", .42, G1, k, cancel=.22)
k = K(G1); k.at(.07, hp=(0, .10, -.11), hr=(34, 18, 3), sp=(-14, 2, 6), lk=(0, -18, 4), hw=.5, rh=(.40, .06, -.20), lh=(-.40, .10, -.16)); k.at(.17, hp=(0, .12, -.16), sp=(-8, 24, 4), lk=(0, 14, 0), hw=.9); k.at(.42, G1); k.step("fl", .02, .13, (-.11, .32, 0)); k.step("fl", .22, .38, G1["fl"][:3], h=.04)
clip("hit_b", .42, G1, k, cancel=.22)
k = K(G1); k.at(.08, hp=(0, -.10, -.08), hr=(10, -18, -6), sp=(22, -22, -8), lk=(14, -16, -8), hw=.5, rh=(.48, .10, .02), lh=(-.42, .24, .05)); k.at(.24, hp=(-.04, -.22, -.15), hr=(34, -8, 5), sp=(-10, -2, 8), lk=(-6, 6, 6), rh=(.46, .16, -.20), lh=(-.46, .20, -.14), hw=.8)
k.at(.46, hp=(.03, -.26, -.24), hr=(26, 20, -3), sp=(4, 30, -4), lk=(4, 24, -4), rh=(.34, .20, -.46), lh=(-.26, .32, -.40)); k.at(.75, hp=(.02, -.18, -.20), sp=(0, 24, 0)); k.at(1.05, G1); k.step("fr", .04, .18, (.22, -.46, 0)); k.step("fl", .18, .34, (-.18, -.12, 0)); k.step("fr", .34, .48, (.20, -.52, 0), h=.04); k.step("fl", .70, .86, G1["fl"][:3]); k.step("fr", .84, 1.0, G1["fr"][:3])
clip("stagger", 1.05, G1, k, cancel=.85)
LIEB = dict(hp=(0, -.30, -.835), hr=(4, -88, 0), sp=(0, 2, 0), hw=.75, lk=(12, -74, 0), ff=1, fr=(.17, -.075, .02, 30, 12), fl=(-.15, -.03, .27, -14, 58), rh=(.52, .02, -.28), lh=(-.46, -.02, -.36), kr=.4, kl=.3, rm=0, lm=0, rt=(-70, 5), lt=(-60, 10), re=(.5, -.2, -.6), le=(-.5, -.2, -.6))
k = K(G1); k.at(.10, hp=(0, -.10, -.03), hr=(14, -26, 0), sp=(10, -14, 0), lk=(0, -20, 0), hw=.4, rh=(.46, .28, .10), lh=(-.46, .30, .12), rm=.3); k.at(.28, hp=(0, -.22, -.34), hr=(8, -62, 0), sp=(0, 20, 0), hw=.3, ff=.4, rh=(.50, .26, -.10), lh=(-.50, .28, -.06), fl=(-.12, .18, .24, -6, 10), fr=(.14, .10, .14, 10, 10), rm=0)
k.at(.40, hp=(0, -.28, -.80), hr=(5, -84, 0), sp=(0, 22, 0), ff=.9); k.at(.48, LIEB, hp=(0, -.30, -.78), sp=(0, 10, 0), fl=(-.14, .24, .30, -10, 30), fr=(.16, .14, .16, 20, 10)); k.at(.62, LIEB, hp=(0, -.30, -.845)); k.at(1.0, LIEB)
clip("knockdown", 1.0, G1, k, cancel=1.0)
k = K(pose(G1, **LIEB)); k.at(.18, hr=(-20, -66, 14), sp=(-14, 30, 10), hp=(-.04, -.24, -.80), lh=(-.50, -.12, -.40), rh=(.26, .30, -.30), fl=(-.14, .22, .34, -10, 10), fr=(.14, .26, .40, 12, 10)); k.at(.42, hr=(-34, -10, 16), sp=(-10, 44, 4), hp=(-.10, -.10, -.66), lh=(-.50, -.04, -.48), rh=(.30, .36, -.36), ff=0, fl=(-.20, .16, 0, -30, 0), fr=(.16, -.16, 0, 10, 46), lk=(0, 10, 0), hw=1)
k.at(.66, hr=(0, 24, 4), sp=(0, 38, 0), hp=(0, .02, -.38), lh=(-.26, .38, -.42), rh=(.30, .20, -.42), fl=(-.11, .19, 0, -6, 0), fr=(.16, -.20, 0, 26, 34)); k.at(.95, G1)
clip("get_up", .95, pose(G1, **LIEB), k, cancel=.75, extra={"iframes": [0, .7]})
k = K(G1); k.at(.14, hp=(0, -.08, -.08), hr=(22, -10, -4), sp=(12, -20, -6), lk=(10, -22, -8), hw=.6, rh=(.42, .14, -.10), lh=(-.30, .30, -.04)); k.at(.42, hp=(.02, -.06, -.26), hr=(20, 10, 2), sp=(4, 22, 4), lk=(0, 28, 6), lh=(-.04, .24, -.28), rh=(.36, .10, -.48), rm=.5)
k.at(.72, hp=(.02, -.02, -.47), hr=(14, 6, 2), sp=(2, 20, 4), ff=0, fr=(.16, -.30, .0, 24, 60), fl=(-.12, -.26, .0, -10, 60), lh=(-.02, .22, -.32), rh=(.32, .08, -.54), hw=.5, rm=0); k.at(.95, hp=(.02, -.04, -.50), hr=(10, -4, 6), sp=(0, 4, 10), lk=(10, -14, 10)); k.at(1.22, hp=(.14, .08, -.74), hr=(30, 52, 30), sp=(6, 12, 6), hw=.2, lh=(-.18, .40, -.16), rh=(.40, .30, -.20), ff=.25); k.at(1.36, hp=(.18, .14, -.845), hr=(34, 84, 14), sp=(4, 2, 2), hw=.0, ff=.8, fr=(.14, -.04, .03, 24, 50), fl=(-.14, .04, .06, -24, 50), lh=(-.40, .24, .10), rh=(.48, .16, -.26), rt=(60, 0), lt=(60, 0))
k.at(1.5, hp=(.18, .14, -.825), ff=1); k.at(1.65, hp=(.18, .14, -.85), hr=(34, 87, 8), sp=(4, 0, 0)); k.at(1.9, hp=(.18, .14, -.852))
clip("death", 1.9, G1, k)
k = K(G1); k.at(.12, hp=(0, -.12, -.06), hr=(0, -20, -8), sp=(30, -24, -10), lk=(30, -20, -10), hw=.5, rh=(.50, .10, .08), lh=(-.44, .24, .12), rm=.3); k.at(.34, hp=(-.04, -.26, -.18), hr=(-30, -26, -10), sp=(10, -14, -8), rh=(.48, .22, -.02), lh=(-.48, .10, .0), rm=0); k.step("fr", .06, .24, (.20, -.40, 0)); k.step("fl", .22, .42, (-.04, -.50, 0))
k.at(.62, hp=(-.08, -.42, -.50), hr=(-40, -50, -10), sp=(4, 6, -6), hw=.3, ff=.35); k.at(.78, LIEB, hp=(-.10, -.46, -.80), hr=(-42, -82, -4), sp=(0, 14, 0)); k.at(.90, hp=(-.10, -.46, -.80), fl=(-.14, .24, .30, -18, 10), fr=(.17, .14, .10, 24, 20)); k.at(1.1, LIEB, hp=(-.10, -.46, -.845), hr=(-42, -88, -2), lk=(-60, -70, 0), sp=(0, 0, 0), fl=(-.17, -.05, .18, -40, 40)); k.at(1.6, hp=(-.10, -.46, -.848))
clip("death_2", 1.6, G1, k)
from . import clips_attack, clips_misc, clips_enemy  # noqa
