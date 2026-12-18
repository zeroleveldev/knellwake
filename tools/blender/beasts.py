"""Four-legged enemies and all mounts. blender -b --python tools/blender/beasts.py -- [name ...]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.quadclips import *
I3 = np.eye(3)
def hx(h, sat=1.): c = np.array([int(h.lstrip("#")[i:i+2], 16) / 255 for i in (0, 2, 4)]); g = c @ v(.3, .59, .11); return g + (c - g) * sat
DEFS = lambda glow="#4fd6b0", strength=1.2, rough=.85: {"skin": dict(color="#ffffff", rough=rough), "glow": dict(color=glow, emit=glow, strength=strength)}
def shade(b, v0, f, v1=None):
    for i in range(v0, v1 or len(b.V)): b.S[i] = b.S[i] * f(b.V[i])
class HeadF:
    """head-local frame: f forward, x side, u up"""
    def __init__(s, q): s.o, s.R = q.hd, bone((0, np.cos(np.radians(q.hang)), np.sin(np.radians(q.hang))), (0, -np.sin(np.radians(q.hang)), np.cos(np.radians(q.hang))))
    def __call__(s, x, f, u): return s.o + s.R @ v(x, f, u)
    def rings(s, rows, n=2.2, seg=10): return [superring(s(0, f, c), s.R[:, 0], s.R[:, 2], hw, u, d, n, seg=seg) for f, c, hw, u, d in rows]
def tuft(b, p, d, l, r, w, flat=.45, up=(1, 0, 0), bend=(0, 0, -.25), n=4):
    d = norm(d); e = p + d * l + np.asarray(bend, float) * l; b.tube(bez(p - d * l * .15, p + d * l * .55, e, n=n), [r * .8, r, r * .7, r * .1][:n], 4, w, up=up, flat=flat, tip=True)
def legs(b, q, w, fr, hr, col, colp, seg=7, hoof=False, paw=(1., 1., 1.), claws=None, toes=True):
    """fr/hr radii (side, fore) at top, above elbow, elbow/knee, shin mid, hock, foot"""
    for f in FEET:
        F, sd, top, l1, l2, l3, foot, ank = q.leg[f]; rd = fr if F == "F" else hr; P = q.rig.P; mid = P[f"{F}Lower.{sd}"]; k = 1 if sd == "R" else -1; wl = w(F, sd); b.use("skin", col)
        t0 = top + v(-k * .25 * rd[0][0], 0, .02 * q.hip); low = foot + v(0, 0, .012 * q.hip); rd = [(rd[0][0] * .35, rd[0][1] * .45), (rd[0][0] * .85, rd[0][1] * .88)] + list(rd[1:]); pts = [t0 + v(-k * rd[1][0] * .5, 0, rd[1][1] * .72), t0 + v(0, 0, rd[1][1] * .35), lerp(top, mid, .42), mid, lerp(mid, ank, .5), ank, low]; v0 = len(b.V); limb(b, pts, rd, wl, seg); H = q.hip
        shade(b, v0, lambda p: lerp(colp, 1., smooth(.10 * H, .42 * H, p[2])))
        s_ = paw[0] * H; w2 = f"{F}Paw.{sd}"
        if hoof is not False:
            b.use("skin", np.asarray(hoof)); b.loft([superring(foot + v(0, y * s_, z * s_ - .035 * H), v(1,0,0), v(0,1,0), r * s_, r * s_ * 1.15, r * s_ * .9, 2.4, seg=7) for y, z, r in ((.018, .0, .062), (.010, .045, .052), (0, .078, .042))], w2)
        else:
            b.use("skin", np.asarray(col) * colp * .95); z0 = -.035 * H
            b.loft([foot + np.array([(a * x_ * s_, y * s_, z0 + z * s_) for a, z in ((1, 0), (1.08, h * .5), (.6, h), (-.6, h), (-1.08, h * .5), (-1, 0))]) for y, x_, h in ((-.055, .035, .05), (.0, .055, .085), (.06, .060, .075), (.105, .045, .045))], w2, flip=True)
            if toes:
                for x in ((-.036, 0, .036) if claws is None else (-.040, -.013, .013, .040)):
                    b.use("skin", np.asarray(col) * colp * .8); b.tube([foot + v(x, .07, .045 - .035 * H / max(s_, .01) * 0) * [s_, s_, s_] + v(0, 0, z0), foot + v(x * 1.15, .125, .032) * s_ + v(0, 0, z0), foot + v(x * 1.2, .150, .006) * s_ + v(0, 0, z0)], [.017 * s_, .016 * s_, .010 * s_], 4, w2, off=45)
                    if claws is not None: b.use("skin", claws); b.tube([foot + v(x * 1.2, .145, .016) * s_ + v(0, 0, z0), foot + v(x * 1.22, .185, .0) * s_ + v(0, 0, z0)], [.008 * s_, .001], 4, w2, tip=True)
def tail(b, q, rad, w, col, seg=6, tip=True):
    b.use("skin", col); n = len(rad); b.tube([q.tb - q.td * .04 + q.td * (q.taill + .04) * i / (n - 1) for i in range(n)], rad, seg, w, tip=tip)
def eyes(b, hf, x, f, u, r, col=1., mat="glow", w="Head", slit=1.):
    for k in (-1, 1): b.use(mat, col); b.rock(hf(k * x, f, u), hf.R, (r, r * 2.1, r * 1.5 * slit), 1, w, seg=5, rings=2, jit=0)

# ---- canines ------------------------------------------------------------------------------------------------------
def canine(name, pal, big=1., mane=1., gaunt=1., frost=False, ember=False, st=None, glow="#ffcf5a", strength=1.1, gain=1.45):
    q = Quad(L=.80 * big, hip=.66 * big, sho=.70 * big, wf=.105 * big, wh=.095 * big, neck=(.20 * big, 24), head=.31 * big, hang=-12, tail=(.50 * big, -42)); W, WL, WT = quad_weights(q); b = MB(); B = big; y0, y1 = -q.L / 2, q.L / 2
    c1, c2, c3, c4 = [np.clip(hx(c, sat) * gain, 0, .95) for c in pal]   # back, flank, belly, dark
    b.use("skin", 1.); H, Sh = q.hip, q.sho; nb, hd = q.nb, q.hd; g = gaunt
    rows = [(y0 - .13*B, H + .01*B, .045*B, .05*B, .06*B, 0), (y0 - .07*B, H, .090*B, .075*B, .11*B, 0), (y0 + .06*B, H - .01*B, .105*B, .085*B, .155*B, 0), (-.10*B, (H+Sh)/2 - .01*B, .092*B*g, .085*B, .135*B*g, 0), (.07*B, Sh - .03*B, .108*B, .085*B, .170*B, 0), (y1 - .08*B, Sh - .03*B, .138*B, .115*B, .235*B, 4), (y1 + .04*B, Sh + .0*B, .118*B, .125*B, .20*B, 18), (*lerp(nb, hd, .45)[1:], .098*B, .105*B, .125*B, 32), (*lerp(nb, hd, .92)[1:], .078*B, .078*B, .085*B, 22)]
    spine_loft(b, rows, W, 12)
    shade(b, 0, lambda p: lerp(c3, lerp(c2, c1, smooth(H * .99, H * 1.16, p[2])), smooth(H * .60, H * .84, p[2])))
    hf = HeadF(q); k = B * 1.2; v0 = len(b.V); b.use("skin", 1.); b.loft(hf.rings([(f*k, u*k, hw*k, up*k, dn*k) for f, u, hw, up, dn in ((-.05, .0, .060, .055, .065), (.02, .005, .088, .070, .075), (.085, .008, .080, .066, .055), (.125, .0, .052, .045, .036), (.185, -.006, .041, .032, .026), (.245, -.010, .034, .027, .022), (.275, -.010, .020, .018, .012))]), "Head", flip=True)
    shade(b, v0, lambda p: lerp(c2, c1, smooth(-.01 * k, .06 * k, (hf.R.T @ (p - hf.o))[2])) * lerp(1, .8, smooth(.12 * k, .26 * k, (hf.R.T @ (p - hf.o))[1])))
    b.use("skin", c4 * .6); b.rock(hf(0, .274*k, .004*k), hf.R, (.034*k, .028*k, .026*k), 1, "Head", seg=6, rings=2, jit=0)
    b.use("skin", c3 * .95); b.loft(hf.rings([(f*k, u*k, hw*k, up*k, dn*k) for f, u, hw, up, dn in ((.04, -.055, .052, .012, .022), (.11, -.050, .040, .010, .020), (.18, -.042, .031, .010, .016), (.235, -.036, .020, .008, .009))], seg=8), "Jaw", flip=True)
    b.use("skin", hx("#d9d0bd"))
    for s in (-1, 1):
        for f, l, jw in ((.235, .042, 0), (.20, .022, 0), (.165, .020, 0), (.225, .032, 1), (.185, .018, 1)): p0 = hf(s * (.026 if f > .2 else .033) * k, f*k, (-.030 if not jw else -.034) * k); b.tube([p0, p0 + hf.R @ v(0, .004, (-l if not jw else l)) * k], [.0075*k, .001], 4, "Jaw" if jw else "Head", tip=True)
        b.use("skin", c1 * .9); e = [hf(s * .050*k, -.005*k, .055*k), hf(s * .070*k, -.022*k, .105*k), hf(s * .078*k, -.035*k, .165*k)]; b.tube(e, [(.030*k, .016*k), (.026*k, .012*k), (.002, .002)], 4, "Head", up=hf.R[:, 1], tip=True); b.use("skin", hx("#d9d0bd"))
        b.use("skin", c4 * .7); b.tube([hf(s * .040*k, .118*k, .040*k), hf(s * .066*k, .085*k, .052*k), hf(s * .078*k, .04*k, .050*k)], [.010*k, .013*k, .004*k], 4, "Head"); b.use("skin", hx("#d9d0bd"))
    eyes(b, hf, .062*k, .096*k, .026*k, .011*k)
    b.use("skin", c1 * .92); g2 = np.random.default_rng(3)
    for i in range(int(19 * mane)):   # ruff down the neck and over the shoulders
        t = i / max(1, int(19 * mane) - 1); base = lerp(q.hd + v(0, -.03, .05) * B, v(0, y1 - .22*B, Sh + .06*B), t); s = (i % 3 - 1); p = base + v(s * .065*B, 0, -abs(s) * .035*B); b.use("skin", lerp(c4, c1, g2.uniform(.2, 1.)) * g2.uniform(.9, 1.1)); tuft(b, p, (s * .45, -1, .32), .15*B * g2.uniform(.8, 1.25) * mane ** .5, .046*B, W, bend=(0, -.1, -.35))
    for i in range(5): s = i - 2; b.use("skin", lerp(c3, c2, .5) * g2.uniform(.9, 1.1)); tuft(b, nb + v(s * .026*B, .02*B, -.13*B + abs(s) * .012*B), (s * .10, .10, -1), .12*B, .036*B, W, up=(1, 0, 0), bend=(0, -.3, 0))
    for s in (-1, 1):
        for i in range(3): b.use("skin", c2 * .95); tuft(b, v(s * .09*B, y0 - .02*B + i * .04*B, H - .06*B - i * .02*B), (s * .2, -1, -.7), .10*B, .028*B, W)
    r = B; legs(b, q, WL, [(.060*r,.105*r),(.064*r,.098*r),(.044*r,.054*r),(.034*r,.040*r),(.031*r,.035*r),(.033*r,.037*r)], [(.062*r,.125*r),(.072*r,.116*r),(.050*r,.068*r),(.035*r,.044*r),(.027*r,.038*r),(.031*r,.035*r)], lerp(c2, c1, .5), c4 / np.maximum(lerp(c2, c1, .5), .05), claws=hx("#2a2624"))
    tail(b, q, [.034*r, .055*r, .080*r, .084*r, .060*r, .004], WT, lerp(c1, c4, .3), 6)
    g3 = np.random.default_rng(9)
    if frost:
        for i in range(9): t = i / 8; b.use("glow", 1.) if i % 3 == 0 else b.use("skin", hx("#bcd6e4")); p = lerp(q.hd + v(0, -.05, .02) * B, v(0, y0, H + .04*B), t) + v((i % 2 * 2 - 1) * .035*B, 0, .02*B); b.crystal(p, (g3.uniform(-.4, .4), -.8, 1.), .16*B * g3.uniform(.7, 1.3) * (1.2 - t * .6), .021*B, 5, W, seed=i)
        for s in (-1, 1): b.use("skin", hx("#bcd6e4")); [b.crystal(hf(s * .05*k, .02*k, -.05*k), hf.R @ v(s * .5, .2 * j, -1), .07*k, .012*k, 4, "Jaw", seed=j) for j in (0, 1)]
    if ember:
        b.use("glow")
        for s in (-1, 1):
            for pts in ([(.14, .10), (.06, .02), (-.02, .06), (-.10, -.01)], [(.24, .0), (.20, -.10), (.23, -.17)], [(-.30, .04), (-.36, -.04), (-.34, -.12)]):
                P = []
                for y, z in pts: j = np.argmin([abs(r_[0] - y * B) for r_ in rows]); r_ = rows[j]; zz = np.clip(z * B, -r_[4] * .8, r_[3] * .8); rr = r_[2] * np.sqrt(max(0.05, 1 - (zz / (r_[3] if zz > 0 else r_[4])) ** 2)); P.append(v(s * (rr + .002), y * B, r_[1] + zz))
                b.tube(P, [.004] + [.009*B] * (len(P) - 2) + [.003], 4, W, off=45)
        for i in range(11): t = i / 10; p = lerp(q.hd + v(0, -.06, .05) * B, v(0, y0 - .08*B, H + .05*B), t); b.use("glow" if i % 2 else "skin", 1. if i % 2 else c4); tuft(b, p, (0, -.9, 1.), .15*B * (1.15 - t * .5), .024*B, W, bend=(0, -.2, .2))
    b.paint(ao=.5, dist=.18*B, edge=.45, noise=.06, ground=True, grad=(0, .30*B, .85))
    c = clips(q, st); export_creature("enemies", name, q.rig, {"body": b}, DEFS(glow, strength), c, q.solve, 4000, sharp=34.)
CAN = dict(kind="canine", walk=(1.5, .9), run=(6.6, .47), base=dict(nk=v(0, 14, 0), hd=v(0, 4, 0)), pant=2, wag=4, flex=18, rock=7, jaw=40)
def wolf(): canine("wolf", ("#3b3a3f", "#6b6258", "#9a8d78", "#24232a"), st=CAN, gain=1.75)
def rime_wolf(): canine("rime_wolf", ("#8fa3b5", "#c3d0d8", "#e4ebee", "#56697d"), big=1.16, mane=1.5, frost=True, gain=1.0, glow="#8fdcff", strength=1., st={**CAN, "walk": (1.6, 1.0), "run": (6.8, .52), "heavy": .4, "base": dict(nk=v(0, 6, 0), hd=v(0, 2, 0))})
def cinder_hound(): canine("cinder_hound", ("#2b2322", "#3d302c", "#6a3c2c", "#171313"), big=1.10, mane=.45, gaunt=.82, ember=True, gain=1.8, glow="#ff6a1f", strength=1.6, st={**CAN, "walk": (1.4, .8), "run": (7.2, .44), "pant": 5, "howl": "roar", "flex": 22, "base": dict(nk=v(0, 30, 0), hd=v(0, -2, 0), c=v(0, 0, -.06))})

# ---- bog spitter: a toad the size of a calf ----------------------------------------------------------------------------
def spitter():
    q = Quad(L=.62, hip=.42, sho=.44, wf=.25, wh=.23, fs=(.46, .40, .14), hs=(.56, .54, .20), neck=(.14, 16), head=.40, hang=4, tail=(.14, -30), spread=.12, hlean=30, flean=-6); W, WL, WT = quad_weights(q); b = MB()
    back, side, belly, dark, wart = [hx(c) for c in ("#5d6b3e", "#7d8a52", "#cfc79a", "#333d28", "#a3a860")]; y0, y1 = -q.L / 2, q.L / 2; g = np.random.default_rng(3); b.use("skin", 1.)
    rows = [(y0 - .16, .33, .07, .06, .08, 0), (y0 - .10, .36, .17, .11, .17, 0), (y0 + .02, .42, .26, .17, .25, 0), (-.06, .47, .32, .20, .30, 0), (.10, .49, .33, .20, .31, 0), (y1 - .06, .50, .30, .17, .28, 0), (y1 + .04, .50, .25, .13, .22, 0)]
    spine_loft(b, rows, W, 16, n=2.3); shade(b, 0, lambda p: lerp(belly, lerp(side, back, smooth(.50, .62, p[2])), smooth(.26, .44, p[2])))
    hf = HeadF(q); v0 = len(b.V); b.use("skin", 1.); b.loft(hf.rings([(-.10, .0, .22, .11, .06), (.0, .015, .265, .115, .055), (.12, .015, .255, .095, .045), (.22, .0, .205, .070, .036), (.295, -.014, .130, .042, .024), (.325, -.018, .060, .020, .014)], n=2.5, seg=14), "Head", flip=True); shade(b, v0, lambda p: lerp(side, back, smooth(.0, .08, (hf.R.T @ (p - hf.o))[2])))
    v0 = len(b.V); b.use("skin", 1.); b.loft(hf.rings([(-.08, -.085, .225, .03, .12), (.03, -.075, .255, .022, .15), (.13, -.062, .240, .018, .11), (.22, -.052, .190, .014, .060), (.29, -.046, .115, .010, .028), (.315, -.044, .05, .006, .012)], n=2.4, seg=12), "Jaw", flip=True); shade(b, v0, lambda p: lerp(belly * 1.05, side, smooth(-.10, -.05, (hf.R.T @ (p - hf.o))[2])))
    b.use("skin", hx("#8a3f3a")); b.loft(hf.rings([(-.06, -.052, .19, .008, .01), (.10, -.045, .20, .008, .01), (.22, -.038, .14, .006, .008), (.28, -.036, .07, .005, .006)], n=2.4, seg=8), "Jaw", flip=True); b.use("skin", hx("#b5574f")); b.tube([hf(0, .0, -.04), hf(0, .12, -.026), hf(0, .22, -.030)], [(.07, .022), (.065, .020), (.03, .012)], 6, "Jaw")
    for s in (-1, 1):
        b.use("skin", back * 1.1); b.rock(hf(s * .135, .055, .100), hf.R, (.115, .125, .105), 2, "Head", seg=8, rings=3, jit=.04); b.use("glow"); b.rock(hf(s * .168, .085, .108), hf.R, (.060, .075, .062), 2, "Head", seg=7, rings=3, jit=0); b.use("skin", hx("#14120c")); b.rock(hf(s * .192, .100, .110), hf.R, (.022, .050, .020), 2, "Head", seg=6, rings=2, jit=0)
        b.use("skin", dark); b.rock(hf(s * .035, .300, .012), hf.R, (.020, .016, .014), 1, "Head", seg=5, rings=1, jit=0)
        b.use("glow", 1.); [b.rock(hf(s * x, f, z), hf.R, (r_, r_ * 1.2, r_), i, "Jaw", seg=6, rings=2, jit=.1) for i, (x, f, z, r_) in enumerate(((.205, .0, -.12, .050), (.17, .09, -.135, .042), (.10, .13, -.160, .036)))]   # venom sacs under the jaw
    for i in range(34):
        y = g.uniform(y0 - .05, y1 + .02); a = g.uniform(-80, 80); A = np.radians(a); R_ = [np.interp(y, [r_[0] for r_ in rows], [r_[k] for r_ in rows]) for k in range(1, 5)]; r_ = g.uniform(.025, .065); b.use("glow", 1.) if i % 9 == 0 else b.use("skin", lerp(wart, dark, g.uniform(0, .6))); p = v(np.sin(A) * R_[1] * .97, y, R_[0] + np.cos(A) * R_[2] * .97); b.rock(p, frame_y(v(0, 1, 0), norm(v(np.sin(A), 0, np.cos(A)))), (r_, r_, r_ * .7), i, W, seg=5, rings=2, jit=.12)
    for i in range(6): s = i % 2 * 2 - 1; b.use("skin", dark * 1.5); tuft(b, v(s * (.06 + .05 * (i // 2)), -.05 + .09 * (i // 2), .66), (s * .5, -1, .3), .20, .035, W, bend=(s * .2, 0, -.5))   # draped weed
    legs(b, q, WL, [(.075, .085), (.072, .080), (.050, .056), (.042, .046), (.038, .042), (.040, .044)], [(.105, .150), (.115, .155), (.070, .085), (.048, .058), (.040, .048), (.042, .046)], lerp(side, back, .5), np.ones(3) * .7, paw=(1.9, 1, 1))
    b.fix_closed(); b.paint(ao=.5, dist=.2, edge=.5, noise=.07, ground=True, grad=(0, .25, .8))
    c = clips(q, dict(kind="toad", walk=(1.1, 1.0), run=(4.2, .62), gallop=BOUND, rst=.34, flex=10, rock=12, wag=0, breath=1.0, jaw=42, howl="roar", hits=(.55, .75, .65), girth=1.2, spit=True, base=dict(nk=v(0, 0, 0), hd=v(0, -6, 0), c=v(0, 0, -.03)), gg=dict(), pant=2)); export_creature("enemies", "spitter", q.rig, {"body": b}, DEFS("#d8e85a", .9, .68), c, q.solve, 4000, sharp=40.)

# ---- mounts -------------------------------------------------------------------------------------------------------
def mount(name, q, st, pal, trunk, fr, hr, deco, mats=None, hoof="#2c2522", claws=None, colp=.6, budget=6000, saddle=True, tailr=None, lean_col=None, head_rows=None, jaw_rows=None, ears=None, snout=None, eye=None, paw=1., gain=1.25, legmat="skin", ao=.5, sat=.68, folder="mounts", wild=False):
    """wild: an unsaddled animal with the full creature action set (attacks, hit, death, howl) instead of the riding set"""
    W, WL, WT = quad_weights(q); b = MB(); c1, c2, c3, c4 = [np.clip(hx(c, sat) * gain, 0, .97) for c in pal]; H = q.hip
    b.use("skin", 1.); spine_loft(b, trunk, W, 14); lo, hi = min(r_[1] - r_[4] for r_ in trunk[:6]), max(r_[1] + r_[3] for r_ in trunk[:6])
    shade(b, 0, lambda p: lerp(c3, lerp(c2, c1, smooth(.55, .95, (p[2] - lo) / (hi - lo))), smooth(.02, .38, (p[2] - lo) / (hi - lo))))
    hf = HeadF(q); v0 = len(b.V); b.use("skin", 1.); b.loft(hf.rings(head_rows, n=2.4), "Head", flip=True); shade(b, v0, lambda p: lerp(c2, c1, smooth(-.03, .07, (hf.R.T @ (p - hf.o))[2])) * lerp(1, snout or .7, smooth(q.headl * .55, q.headl * 1.0, (hf.R.T @ (p - hf.o))[1])))
    b.use("skin", c2 * .8); b.loft(hf.rings(jaw_rows, seg=8), "Jaw", flip=True); ex, ef, eu, er = eye
    if mats and "eyes" in mats: eyes(b, hf, ex, ef, eu, er)
    else: eyes(b, hf, ex, ef, eu, er * 1.25, hx("#15100e"), "skin"); eyes(b, hf, ex + er * .55, ef + er * .3, eu + er * .4, er * .4, hx("#f4efe2"), "skin")
    legs(b, q, WL, fr, hr, lerp(c2, c1, .4), np.ones(3) * colp, hoof=hx(hoof) if hoof else False, claws=hx(claws) if claws else None, paw=(paw, 1, 1))
    if tailr: tail(b, q, tailr, WT, c1, 7)
    ctx = dict(b=b, q=q, hf=hf, W=W, WT=WT, c=(c1, c2, c3, c4), H=H, trunk=trunk); deco(**ctx)
    b.paint(ao=ao, dist=.25, edge=.45, noise=.05, ground=True, grad=(0, .4, .85)); parts = {"body": b}; top = None
    # seat: marker bone on the spine where the rider's crotch goes
    i = min(range(len(trunk)), key=lambda j: abs(trunk[j][0] - SEATY)); y, z, hw, u, d, tl = trunk[i]; seat = v(0, y, z + u + .055)
    q.rig.bones.append(("Seat", "Spine", seat, bone((0, 1, 0)), .15)); q.rig.__init__(q.rig.bones)
    if saddle and not wild: parts["saddle"] = tack(q, trunk, W, seat)
    defs = {**DEFS(*(mats or {}).get("glow", ("#ffcf5a", 1.))), **{k: x for k, x in (mats or {}).items() if k not in ("glow", "eyes")}}; defs.update(cloth=dict(color="#5f3431", rough=.95), metal=dict(color="#b9a36a", rough=.4, metal=.6), hide=dict(color="#6b4630", rough=.8))
    export_creature(folder, name, q.rig, parts, defs, clips(q, st if wild else {**st, "mount": True}), q.solve, budget, sharp=36.)
SEATY = .02
def at_trunk(tr, y):
    tr = sorted(tr[:7], key=lambda r_: r_[0]); ys = [r_[0] for r_ in tr]; return [np.interp(y, ys, [r_[i] for r_ in tr]) for i in range(1, 5)]
def tack(q, tr, W, seat):
    m = MB(); sy = seat[1]
    def drape(y0, y1, deg, th, lift):
        def f(u_, t):
            y = lerp(y0, y1, t); z, hw, u, d = at_trunk(tr, y); a = np.radians(lerp(-deg, deg, u_)); dn = a if abs(a) < np.pi / 2 else a; n = v(np.sin(a), 0, np.cos(a)); r2 = u if np.cos(a) > 0 else d
            return v(np.sign(np.sin(a)) * abs(np.sin(a)) ** .9 * (hw + lift), y, z + np.sign(np.cos(a)) * abs(np.cos(a)) ** .9 * (r2 + lift)), n
        return f
    m.use("cloth", 1.); m.sheet(drape(sy - .27, sy + .24, 112, .012, .012), 12, 4, th=.012, w=W, rim=.6)
    m.use("hide", 1.); m.sheet(drape(sy - .17, sy + .16, 62, .03, .022), 8, 4, th=.028, w=W, rim=.6)
    for y, h, w_, dz in ((sy - .19, .10, .16, 0), (sy + .17, .085, .09, 0)):   # cantle and pommel
        z, hw, u, d = at_trunk(tr, y); m.use("hide", .9); m.tube(bez(v(-w_, y * 1., z + u * .86), v(-w_ * .7, y, z + u + h * 1.25), v(w_ * .7, y, z + u + h * 1.25), v(w_, y, z + u * .86), n=7), [.020, .026, .03, .032, .03, .026, .020], 6, W, up=(0, 1, 0))
    m.use("hide", .7); z, hw, u, d = at_trunk(tr, sy + .12)
    m.sheet(lambda a, t: (v(np.sin(2 * np.pi * a) * (hw + .010), sy + .12 + .035 * (t - .5) * 2, z + np.cos(2 * np.pi * a) * ((u if np.cos(2 * np.pi * a) > 0 else d) + .010)), v(np.sin(2 * np.pi * a), 0, np.cos(2 * np.pi * a))), 14, 1, th=.010, w=W, closed=True)
    for s in (-1, 1):   # stirrup leathers and irons
        z, hw, u, d = at_trunk(tr, sy + .04); t = v(s * (hw + .04), sy + .05, z + .02); e = t + v(s * .02, .02, -.34); m.use("hide", .8); m.tube([t, e], [(.018, .006)] * 2, 4, W, up=(1, 0, 0)); m.use("metal", .9); m.tube([e, e + v(0, .06, -.07), e + v(0, .055, -.125), e + v(0, -.055, -.125), e + v(0, -.06, -.07), e], .009, 4, W, up=(1, 0, 0))
        m.use("hide", .85); m.block(v(s * (hw + .035), sy - .27, z + .0), I3, (.09, .16, .17), .25, W)
    m.paint(ao=.5, dist=.15, edge=.6, noise=.05); return m
def trunk_rows(q, w=1., belly=1., nw=1., nd=1., wither=1., hipw=1.):
    L, H, S = q.L, q.hip, q.sho; y0, y1 = -L / 2, L / 2; n = lambda t: lerp(q.nb, q.hd, t)
    return [(y0 - .17*L, H + .0*H, .05*w, .06*w, .07*w, 0), (y0 - .11*L, H - .01*H, .115*w*hipw, .095*w, .15*w, 0), (y0 + .04*L, H - .02*H, .165*w*hipw, .125*w, .22*w, 0), (y0 + .24*L, H - .03*H, .165*w, .105*w, .23*w*belly, 0), (.06*L, (H+S)/2 - .04*H, .185*w, .115*w, .26*w*belly, 0), (y1 - .16*L, S - .05*S, .180*w, .145*w*wither, .27*w, 4), (y1 + .0*L, S - .03*S, .145*w, .15*w*wither, .25*w, 22), (*n(.28)[1:], .090*w*nw, .115*w*nd, .155*w*nd, 42), (*n(.62)[1:], .068*w*nw, .090*w*nd, .105*w*nd, 40), (*n(.97)[1:], .058*w*nw, .072*w*nd, .070*w*nd, 25)]
LEGF = lambda k=1., u=1.: [(.085*u,.135*u),(.078*u,.110*u),(.050*k,.058*k),(.034*k,.040*k),(.036*k,.042*k),(.030*k,.036*k)]
LEGH = lambda k=1., u=1.: [(.095*u,.185*u),(.092*u,.150*u),(.058*k,.074*k),(.036*k,.050*k),(.034*k,.044*k),(.031*k,.037*k)]
HOR = lambda k=1., j=1.: [(f*k, u*k, hw*k, a*k, d*k) for f, u, hw, a, d in ((-.07, .02, .050, .06, .07), (.0, .015, .078, .075, .105*j), (.10, .012, .080, .062, .085*j), (.22, .0, .060, .050, .055), (.36, -.012, .046, .042, .040), (.46, -.020, .052, .042, .038), (.515, -.026, .036, .026, .026))]
HJAW = lambda k=1.: [(f*k, u*k, hw*k, a*k, d*k) for f, u, hw, a, d in ((.06, -.075, .045, .02, .03), (.20, -.058, .035, .015, .022), (.36, -.052, .030, .014, .018), (.475, -.056, .026, .012, .016))]
HOOFED = dict(kind="hoof", walk=(1.7, 1.1), trot=(6., .62), run=(12., .50), flex=7, rock=8, wag=5, rst=.22, jaw=14, gt=dict(leanf=16), base=dict(nk=v(0, 6, 0), hd=v(0, 0, 0)), brun=dict(nk=v(0, 20, 0), hd=v(0, -8, 0)))
def ear_pair(b, hf, p, l, r, col, out=.5, back=-.2, w="Head"):
    for s in (-1, 1): b.use("skin", col); a = hf(s * p[0], p[1], p[2]); d = hf.R @ norm(v(s * out, back, 1)); b.tube([a, a + d * l * .45, a + d * l], [(r, r * .5), (r * 1.15, r * .45), .002], 5, w, up=hf.R[:, 1], tip=True)
def mane(b, q, n, l, r, col, W, lean=.5, rng=2, spread=.02, start=0., end=1.):
    g = np.random.default_rng(rng); dn = norm(q.hd - q.nb); up = np.cross(v(1, 0, 0), dn)
    for i in range(n): t = lerp(start, end, i / (n - 1)); s = i % 2 * 2 - 1; p = lerp(q.nb + v(0, -.10, .02), q.hd, t) + up * (.10 * (1 - t * .35)) * q.hip / 1.1 + v(s * spread, 0, 0); b.use("skin", col * g.uniform(.8, 1.15)); tuft(b, p, up * .5 + v(s * lean, -.35, 0), l * g.uniform(.8, 1.2), r, W, bend=(s * .25, -.1, -.75))
def horse():
    q = Quad(L=1.10, hip=1.22, sho=1.24, wf=.15, wh=.15, fs=(.24, .43, .26), hs=(.37, .33, .30), neck=(.62, 48), head=.52, hang=-38, tail=(.80, -62), hlean=14, flean=0)
    def deco(b, q, hf, W, WT, c, H, trunk):
        ear_pair(b, hf, (.045, -.02, .07), .15, .032, c[0], .25, -.1); mane(b, q, 17, .24, .050, c[3], W)
        for i in range(3): b.use("skin", c[3]); tuft(b, hf((i - 1) * .02, .0, .085), hf.R @ v((i - 1) * .2, 1, .1), .20, .030, "Head", bend=(0, 0, -.2))
        for i in range(7): a = i * 2 * np.pi / 7; o = v(np.cos(a) * .03, 0, np.sin(a) * .03); b.use("skin", c[3] * (.85 + .05 * (i % 4))); b.tube([q.tb + o * .6 + q.td * q.taill * t - v(0, .10 * np.sin(np.pi * t), 0) + o * 1.2 * t for t in (0, .2, .45, .75, 1.08)], [.020, .036, .044, .036, .003], 4, WT, up=(1, 0, 0), flat=.6, tip=True)
        b.use("skin", hx("#e8dfd0")); b.rock(hf(0, .10, .062), hf.R, (.045, .09, .02), 2, "Head", seg=6, rings=2, jit=.1)
        for f in FEET:
            F, sd, top, l1, l2, l3, foot, ank = q.leg[f]
            for j in range(5): a = j * 2 * np.pi / 5; b.use("skin", c[3] * 1.1); tuft(b, foot + v(np.cos(a) * .03, np.sin(a) * .035, .09), (np.cos(a) * .5, np.sin(a) * .5, -1), .11, .026, f"{F}Foot.{sd}", bend=(0, 0, 0))
    mount("horse", q, HOOFED, ("#5a3a28", "#8a5a3a", "#a8764e", "#1f1713"), trunk_rows(q, 1.18), LEGF(1.15, 1.15), LEGH(1.15, 1.15), deco, head_rows=HOR(), jaw_rows=HJAW(), eye=(.074, .10, .035, .020), tailr=None)
def antler(b, hf, s, k, mat, col, pal=0):
    g = [(.035, -.02, .07), (.10, -.07, .20), (.22, -.16, .34), (.30, -.16, .54), (.26, -.06, .76)]; P = [hf(0, 0, 0) + v(s * x, f + .0, u) * k for x, f, u in g]; b.use(mat, col); b.tube(P, [.030*k, .026*k, .022*k, .017*k, .002], 5, "Head", up=(0, 1, 0), tip=True)
    for i, d, l in ((1, (.15, 1, .35), .26), (2, (.35, .8, .6), .25), (3, (.9, .25, .5), .24), (3, (-.45, .6, .9), .19)): p = P[i]; d = norm(v(s * d[0], d[1], d[2])); b.tube([p, p + d * l * .55 * k + v(0, 0, .02), p + d * l * k + v(0, 0, .07)], [.018*k, .013*k, .002], 4, "Head", tip=True)
def elk():
    q = Quad(L=1.04, hip=1.24, sho=1.32, wf=.14, wh=.13, fs=(.24, .44, .27), hs=(.36, .34, .30), neck=(.58, 50), head=.46, hang=-22, tail=(.16, -50), hlean=16, flean=0)
    def deco(b, q, hf, W, WT, c, H, trunk):
        ear_pair(b, hf, (.06, -.03, .05), .17, .036, c[0], 1.4, -.5)
        for s in (-1, 1): antler(b, hf, s, 1.15, "skin", hx("#cdb892"))
        mane(b, q, 20, .20, .060, c[3] * 1.2, W, lean=.9, spread=.05); g = np.random.default_rng(4)
        for i in range(12): t = i / 11; b.use("skin", c[3] * g.uniform(.95, 1.4)); n = norm(q.hd - q.nb); p = lerp(q.nb + v(0, .06, -.10), q.hd, t * .85) - np.cross(v(1, 0, 0), n) * .085 + v((i % 3 - 1) * .05, 0, 0); tuft(b, p, (0, .1, -1), .22, .055, W, bend=(0, -.2, 0))
        for i in range(5): b.use("skin", hx("#efe3c8")); tuft(b, q.tb + v((i - 2) * .05, .02, -.02), ((i - 2) * .2, -1, -.6), .14, .04, WT)
    mount("elk", q, {**HOOFED, "trot": (6., .64), "run": (12., .52), "rock": 9}, ("#6b4a30", "#96704a", "#cbb088", "#3b2a20"), trunk_rows(q, 1.06, wither=1.15), LEGF(.92, 1.05), LEGH(.92, 1.05), deco, head_rows=HOR(.92, .9), jaw_rows=HJAW(.92), eye=(.068, .09, .035, .020), tailr=[.03, .045, .035, .004], colp=.5)
def glass_stag():
    q = Quad(L=1.0, hip=1.22, sho=1.28, wf=.13, wh=.12, fs=(.24, .44, .27), hs=(.36, .34, .30), neck=(.62, 58), head=.42, hang=-24, tail=(.22, -30), hlean=17, flean=0)
    def deco(b, q, hf, W, WT, c, H, trunk):
        ear_pair(b, hf, (.055, -.03, .05), .16, .028, c[1], 1.3, -.5); g = np.random.default_rng(5)
        for s in (-1, 1): antler(b, hf, s, 1.05, "glow", 1.)
        n = norm(q.hd - q.nb); up = np.cross(v(1, 0, 0), n)
        for i in range(8): t = i / 7; b.use("glow" if i % 2 else "skin", 1. if i % 2 else c[1]); b.crystal(lerp(q.nb + v(0, -.16, .04), q.hd - n * .06, t) + up * .075 * (1 - .3 * t), up + v(0, -.5, 0), .20 * (1 - .35 * abs(t - .4)), .026, 5, W, seed=i)
        for s in (-1, 1):
            for y, z, l in ((.32, .02, .17), (.22, .05, .13), (-.46, .03, .16), (-.36, .07, .12)): z0, hw, u, d = at_trunk(trunk, y); b.use("glow" if l > .15 else "skin", 1. if l > .15 else c[0]); b.crystal(v(s * hw * .85, y, z0 + z), (s * .8, -.7, .5), l, .026, 5, W, seed=int(l * 99))
        for i in range(3): b.use("glow"); b.crystal(q.tb + q.td * .03 * i, (0, -1, .1 + i * .35), .24 - .04 * i, .026, 5, WT, seed=i)
        for f in FEET: F, sd, top, l1, l2, l3, foot, ank = q.leg[f]; b.use("glow"); b.crystal(ank + v(0, -.02, .0), (0, -.8, .8), .10, .016, 4, f"{F}Foot.{sd}")
    mount("glass_stag", q, {**HOOFED, "trot": (6., .66), "run": (12., .54), "base": dict(nk=v(0, 0, 0), hd=v(0, 2, 0))}, ("#8fb6c9", "#c4dde6", "#e6f1f2", "#5a7c98"), trunk_rows(q, .95, belly=.88), LEGF(.82, .95), LEGH(.82, .95), deco, mats=dict(glow=("#7fe9ff", 1.1), eyes=1, skin=dict(color="#ffffff", rough=.18, metal=.25)), head_rows=HOR(.84, .85), jaw_rows=HJAW(.84), eye=(.062, .085, .03, .018), hoof="#4f7f96", colp=.62, gain=.95)
def ram():
    q = Quad(L=.92, hip=.98, sho=1.04, wf=.17, wh=.16, fs=(.24, .44, .27), hs=(.37, .34, .29), neck=(.34, 34), head=.42, hang=-36, tail=(.16, -60), hlean=15, flean=0)
    def deco(b, q, hf, W, WT, c, H, trunk):
        ear_pair(b, hf, (.07, -.02, .0), .13, .03, c[3] * 1.6, 2., -.6); g = np.random.default_rng(6)
        for s in (-1, 1):
            P, R = [], []
            for j in range(13): t = j / 12; a = np.radians(70 + 400 * t); r_ = lerp(.185, .075, t); P.append(hf(0, 0, 0) + hf.R @ v(s * (.06 + .17 * t), 0, 0) + v(0, -.10 + r_ * np.cos(a) * 1., -.01 + r_ * np.sin(a))); R.append(lerp(.075, .012, t ** .8) * (1 + .10 * (j % 2)))
            b.use("skin", hx("#b39a72")); b.tube(P, R, 6, "Head", up=(1, 0, 0), tip=True)
        for i in range(46):   # fleece clumps over the trunk
            y = g.uniform(-.60, .44) * q.L * 1.1; a = g.uniform(-115, 115); z, hw, u, d = at_trunk(trunk, y); A = np.radians(a); ca, sa = np.cos(A), np.sin(A)
            if abs(y) < .24 and abs(a) < 80: continue
            b.use("skin", lerp(c[1], c[2], g.uniform(0, 1))); n = norm(v(sa, -.1, ca)); b.rock(v(sa * hw * .98, y, z + ca * (u if ca > 0 else d) * .98), frame_y(v(0, 1, 0), n), (.17, .19, .085), i, W, seg=6, rings=2, jit=.16)
        for i in range(10): b.use("skin", lerp(c[1], c[2], g.uniform(0, 1))); t = i / 9; tuft(b, lerp(q.nb + v(0, .06, -.14), q.hd + v(0, .02, -.09), t) + v((i % 3 - 1) * .06, 0, 0), (0, .1, -1), .22, .06, W, bend=(0, -.15, 0))
        for i in range(3): b.use("skin", c[1]); tuft(b, hf((i - 1) * .015, .34, -.07), (0, 0, -1), .13, .028, "Jaw")
    mount("ram", q, {**HOOFED, "trot": (6., .56), "run": (12., .44), "rock": 7, "heavy": .6, "base": dict(nk=v(0, 2, 0), hd=v(0, 0, 0))}, ("#8c7f6c", "#b8aa92", "#dacdb4", "#3a2f2a"), trunk_rows(q, 1.16, belly=.95, nw=1.35, nd=1.25), LEGF(1.12, 1.25), LEGH(1.12, 1.2), deco, head_rows=HOR(.86, 1.05), jaw_rows=HJAW(.86), eye=(.066, .085, .03, .019), tailr=[.03, .05, .045, .004], colp=.42, paw=1.25, gain=1.05, budget=6500)
def ember_cat():
    q = Quad(L=1.14, hip=.98, sho=1.02, wf=.15, wh=.13, fs=(.42, .36, .16), hs=(.40, .37, .23), neck=(.30, 26), head=.34, hang=-8, tail=(1.05, -30), hlean=22, flean=-4)
    def deco(b, q, hf, W, WT, c, H, trunk):
        for s in (-1, 1): b.use("skin", c[0]); a = hf(s * .085, -.01, .085); b.tube([a, a + hf.R @ v(s * .025, -.02, .05), a + hf.R @ v(s * .05, -.03, .13)], [(.050, .022), (.042, .018), .003], 5, "Head", up=hf.R[:, 1], tip=True); b.use("skin", hx("#e8dccb")); [b.tube([hf(s * .04, f, -.045), hf(s * .04, f + .004, -.045 - l)], [.010, .001], 4, "Head", tip=True) for f, l in ((.235, .085), (.20, .03))]
        g = np.random.default_rng(8)
        for i in range(22): t = i / 21; s = i % 3 - 1; b.use("glow" if i % 4 == 0 else "skin", 1. if i % 4 == 0 else lerp(c[3], c[0], g.uniform())); p = lerp(q.hd + v(0, -.06, .07), v(0, .30, trunk[5][1] + trunk[5][3]), t) + v(s * .08, 0, -abs(s) * .03); tuft(b, p, (s * .7, -1, .45), .20 * g.uniform(.8, 1.2), .048, W, bend=(0, -.1, -.1))
        for s in (-1, 1):
            for y, n in ((-.52, 3), (-.36, 4), (.36, 3), (.48, 3)):
                z, hw, u, d = at_trunk(trunk, y); P = [v(s * (np.cos(np.radians(a)) * hw + .004), y + .03 * (j % 2), z + np.sin(np.radians(a)) * (u if a > 0 else d)) for j, a in enumerate(np.linspace(62, -22, n + 2))]; b.use("glow"); b.tube(P, [.004] + [.013] * n + [.003], 4, W, off=45)
        for i in range(5): b.use("glow" if i % 2 == 0 else "skin", 1. if i % 2 == 0 else c[3]); tuft(b, q.tb + q.td * q.taill * (.86 + .05 * i), q.td + v((i % 3 - 1) * .4, 0, .3), .20, .05, WT)
    cat = [(-.09, .0, .075, .07, .085), (.0, .012, .118, .095, .10), (.085, .016, .112, .080, .070), (.14, .0, .078, .052, .046), (.205, -.008, .066, .042, .038), (.255, -.012, .050, .032, .032), (.275, -.012, .028, .018, .018)]
    mount("ember_cat", q, {**HOOFED, "kind": "feline", "walk": (1.7, 1.15), "trot": (6., .60), "run": (12., .50), "flex": 24, "rock": 8, "wag": 12, "gallop": BOUND, "rst": .22, "jaw": 34, "base": dict(nk=v(0, 4, 0), hd=v(0, 2, 0), tw=v(14.)), "brun": dict(nk=v(0, 6, 0), hd=v(0, 0, 0))}, ("#4a2a22", "#8a4a2c", "#c98a56", "#211614"), trunk_rows(q, 1.0, belly=.82, nw=1.25, nd=.95, hipw=.92), LEGF(1.25, 1.1), LEGH(1.2, 1.1), deco, mats=dict(glow=("#ff7a22", 1.5), eyes=1), hoof=None, claws="#2a211d", head_rows=cat, jaw_rows=[(.05, -.085, .07, .02, .03), (.13, -.062, .052, .015, .026), (.20, -.052, .042, .012, .022), (.245, -.048, .026, .010, .014)], eye=(.088, .125, .035, .017), tailr=[.045, .042, .038, .036, .034, .004], colp=.6, paw=1.35, snout=1.15)
def strider_lizard():
    q = Quad(L=1.10, hip=.98, sho=.98, wf=.20, wh=.20, fs=(.42, .36, .17), hs=(.42, .37, .22), neck=(.46, 40), head=.42, hang=-10, tail=(1.45, -14), spread=.10, hlean=20, flean=-2)
    def deco(b, q, hf, W, WT, c, H, trunk):
        for i in range(17):
            t = i / 16; y = lerp(q.nb[1] - .05, -q.L * .62, t)
            if abs(y) < .28: continue
            z, hw, u, d = at_trunk(trunk, y); b.use("skin", c[3]); b.tube([v(0, y, z + u * .9), v(0, y - .03, z + u + .06), v(0, y - .09, z + u + .13)], [(.018, .05), (.014, .036), .002], 4, W, up=(0, 1, 0), tip=True)
        n = norm(q.hd - q.nb); up = np.cross(v(1, 0, 0), n)
        for i in range(7): p = lerp(q.nb, q.hd, i / 6) + up * .085; b.use("skin", hx("#d98a3a")); b.tube([p, p + up * .07 - n * .03, p + up * .16 - n * .11], [(.014, .05), (.011, .038), .002], 4, W, up=n, tip=True)
        for i in range(8): p = q.tb + q.td * q.taill * (.05 + i * .10) + v(0, 0, .085 * (1 - i * .10)); b.use("skin", c[3]); b.tube([p, p + v(0, -.02, .05), p + v(0, -.07, .10) * (1 - i * .07)], [(.014, .045), (.011, .032), .002], 4, WT, up=(0, 1, 0), tip=True)
        for s in (-1, 1):
            b.use("skin", hx("#d98a3a")); [b.tube([hf(s * .07, -.02, .0 + j * .04), hf(s * .13, -.09, .02 + j * .07), hf(s * .17, -.20, .02 + j * .11)], [(.035, .010), (.028, .008), .002], 4, "Head", up=(0, 0, 1), tip=True) for j in range(3)]
            b.use("skin", hx("#e8dccb")); [b.tube([hf(s * (.058 - j * .006), .14 + j * .055, -.022), hf(s * (.058 - j * .006), .145 + j * .055, -.055)], [.009, .001], 4, "Head", tip=True) for j in range(4)]
    liz = [(-.08, .0, .060, .06, .065), (.0, .01, .090, .070, .060), (.09, .014, .085, .060, .040), (.18, .0, .066, .040, .030), (.29, -.006, .050, .032, .024), (.375, -.008, .034, .022, .018), (.40, -.008, .018, .012, .012)]
    mount("strider_lizard", q, {**HOOFED, "kind": "lizard", "walk": (1.7, 1.0), "trot": (6., .52), "run": (12., .44), "flex": 10, "rock": 5, "wag": 14, "jaw": 26, "rst": .24, "gw": dict(lift=.16) if False else {}, "base": dict(nk=v(0, 2, 0), hd=v(0, 0, 0))}, ("#3f5a44", "#6f8a52", "#d0bd86", "#2a3a30"), trunk_rows(q, 1.02, belly=.82, nw=.95, nd=.85), LEGF(1.15, 1.05), LEGH(1.2, 1.1), deco, mats=dict(glow=("#ffb52e", .9), eyes=1), hoof=None, claws="#2a2a22", head_rows=liz, jaw_rows=[(.02, -.055, .07, .015, .030), (.13, -.040, .060, .012, .026), (.26, -.034, .044, .010, .020), (.37, -.030, .026, .008, .012)], eye=(.078, .085, .038, .018), tailr=[.12, .115, .095, .072, .045, .004], colp=.75, paw=1.45, snout=.95)
def old_antler():
    """the Gloamwood's oldest stag, come at a strider's call: an elk grown grey, its crown hung with moss and lit by storm"""
    q = Quad(L=1.10, hip=1.30, sho=1.40, wf=.15, wh=.14, fs=(.24, .44, .27), hs=(.36, .34, .30), neck=(.60, 52), head=.48, hang=-22, tail=(.16, -50), hlean=16, flean=0)
    def deco(b, q, hf, W, WT, c, H, trunk):
        ear_pair(b, hf, (.06, -.03, .05), .17, .036, c[0], 1.4, -.5); g = np.random.default_rng(9)
        for s_ in (-1, 1):
            antler(b, hf, s_, 1.55, "skin", hx("#d9cfb6"))
            for i, (x, f, u) in enumerate(((.10, -.07, .20), (.22, -.16, .34), (.30, -.16, .54), (.26, -.06, .76))): p = hf(0, 0, 0) + v(s_ * x, f, u) * 1.55; b.use("skin", hx("#6f7f45") * g.uniform(.8, 1.1)); tuft(b, p, (s_ * .1, -.1, -1), .14 + .05 * i, .028, "Head", bend=(0, 0, 0))
            for x, f, u in ((.22, -.16, .34), (.26, -.06, .76)): b.use("glow"); b.rock(hf(0, 0, 0) + v(s_ * x, f, u) * 1.55, I3, (.04, .04, .04), 1, "Head", seg=5, rings=2, jit=0)
        mane(b, q, 22, .26, .070, c[3] * 1.3, W, lean=.9, spread=.06)
        for i in range(14): t = i / 13; b.use("skin", c[3] * g.uniform(1.1, 1.6)); n = norm(q.hd - q.nb); p = lerp(q.nb + v(0, .06, -.10), q.hd, t * .85) - np.cross(v(1, 0, 0), n) * .09 + v((i % 3 - 1) * .05, 0, 0); tuft(b, p, (0, .1, -1), .30, .06, W, bend=(0, -.2, 0))
        for i in range(5): b.use("skin", hx("#efe3c8")); tuft(b, q.tb + v((i - 2) * .05, .02, -.02), ((i - 2) * .2, -1, -.6), .14, .04, WT)
    mount("old_antler", q, {**HOOFED, "trot": (6.5, .66), "run": (12., .54), "rock": 9, "hits": (.50, .60, .60), "howl": "howl", "jaw": 20}, ("#6e6a5c", "#9a9682", "#cdc6ae", "#3d3a32"), trunk_rows(q, 1.10, wither=1.2), LEGF(.95, 1.08), LEGH(.95, 1.08), deco,
          head_rows=HOR(.95, .9), jaw_rows=HJAW(.95), eye=(.068, .09, .035, .020), tailr=[.03, .045, .035, .004], colp=.5, mats={"glow": ("#9fd8ff", 1.)}, folder="enemies", wild=True, budget=4000)
ALL = dict(old_antler=old_antler, spitter=spitter, wolf=wolf, rime_wolf=rime_wolf, cinder_hound=cinder_hound, elk=elk, horse=horse, strider_lizard=strider_lizard, ram=ram, ember_cat=ember_cat, glass_stag=glass_stag)
if __name__ == "__main__":
    for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL): bl.reset(); ALL[n]()
