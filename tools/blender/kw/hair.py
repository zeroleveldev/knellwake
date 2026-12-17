"""Hair, beards and head crests built on the head rings."""
from .body import *

def w_hair(H):
    c = H.S.rig.P["Chest"][2]; hz = H.o[2]
    def f(p):
        a = smooth(hz + .02, hz - .10, p[2]); b = smooth(hz - .08, hz - .22, p[2]); return {k: x for k, x in {"Head": 1 - a, "Neck": a * (1 - b) * .6, "Chest": a * b + a * (1 - b) * .4}.items() if x > .01}
    return f
def cap(b, H, line, grow=.012, n=14, rings=range(5, 14), col=.9, tuft=0., seed=0, top=0.):
    """skull cap: line[i] = hairline half-angle from the front for ring i (missing = ring not covered)"""
    b.use("hair", col, "Head"); f0 = len(b.F); g = np.random.default_rng(seed); prev = None; first = None
    for i in rings:
        if i not in line: continue
        h = line[i]; A = np.linspace(h, 360 - h, n + 1); gr = grow * (1 + top * smooth(9, 13, i))
        P = H.ring(i, gr, False, [-a for a in A]); P = P + (g.uniform(-tuft, tuft, P.shape) if tuft else 0)
        e = H.ring(i, -.003, False, [-A[0], -A[-1]]); row = [b.vert(e[0], "Head", .6)] + b.ring(P, "Head") + [b.vert(e[1], "Head", .6)]
        if prev: b.bridge(prev, row, closed=False, flip=True)
        else:
            lo = b.ring(H.ring(i, -.003, False, [-a for a in A]), "Head", .5); b.bridge(lo, row[1:-1], closed=False, flip=True)
        prev = row
    z, *_ = HEADR[13]; b.cap(prev, flip=True, peak=H.p(0, -.006, .236 + H.crown + grow * (1 + top)), w="Head"); b.orient(f0, lambda m: H.p(0, -.01, .12))
def lock(b, H, pts, r, flat=.5, seg=4, w=None, col=None, up=(0, 0, 1), tip=True, n=5):
    if col is not None: b.use("hair", col)
    p = [H.p(*q) for q in pts]; p = bez(*p, n=n); m = len(p); rr = [r * H.k * (.75 + .45 * np.sin(np.pi * min(1, i / (m - 1) * 1.25))) * (1 - (i / (m - 1)) ** 2 * .8) for i in range(m)]
    v0 = len(b.V); b.tube(p, rr, seg, w or w_hair(H), flat=flat, up=up, tip=tip)
    for i in range(v0, len(b.V)): b.S[i] = b.S[i] * lerp(.82, 1.18, (i - v0) / (len(b.V) - v0))
def braid(b, H, pts, r, n=8, w=None, seg=5, band=True):
    p = bez(*[H.p(*q) for q in pts], n=n * 2); b.use("hair", .95); m = len(p); b.tube(p, [r * H.k * (1.15 if i % 2 else .78) * (1 - .45 * i / m) for i in range(m)], seg, w or w_hair(H), up=(0, 1, 0))
    if band: b.use("accent", 1.); b.tube(p[-3:-1], [r * H.k * .85] * 2, 5, w or w_hair(H), up=(0, 1, 0))
FULL = {5: 118, 6: 108, 7: 100, 8: 82, 9: 62, 10: 50, 11: 34, 12: 0, 13: 0}
CROP = {6: 112, 7: 100, 8: 80, 9: 60, 10: 50, 11: 36, 12: 0, 13: 0}
HIGH = {9: 78, 10: 58, 11: 36, 12: 0, 13: 0}

def fringe(b, H, n=6, r=.02, drop=.03, sweep=.02, col=1.05, seed=0):
    g = np.random.default_rng(seed)
    for i in range(n):
        x = lerp(-.058, .058, i / (n - 1)); s = g.uniform(.7, 1.2); lock(b, H, [(x * .7, .035, .232), (x * .9 + sweep * .4, .100, .232), (x * 1.08 + sweep, .112 - abs(x) * .55, .196 - drop * s)], r * s, .45, col=col * g.uniform(.9, 1.08), up=(0, 1, .3), n=4)
def nape(b, H, zlen, n=7, r=.026, spread=1., sides=True, col=1., seed=1, back=0.):
    g = np.random.default_rng(seed)
    for i in range(n):
        a = np.radians(lerp(-112, 112, i / (n - 1)) if sides else lerp(-60, 60, i / (n - 1))); x, y = np.sin(a) * .078, -np.cos(a) * .10 - .012; l = zlen * g.uniform(.82, 1.12)
        lock(b, H, [(x * .9, y * .9, .17), (x * 1.16 * spread, y * 1.2, .10), (x * 1.25 * spread, y * 1.18 - back, .10 - l * .6), (x * 1.05 * spread, y * 1.1 - back * 1.6, .10 - l)], r * g.uniform(.85, 1.15), .45, col=col * g.uniform(.88, 1.08), up=(x, y, .01), n=5)
def beard(b, H, length=.09, width=1., n=7, full=True, col=.95, seed=3, r=.022, must=True):
    g = np.random.default_rng(seed); b.use("hair", col * .85, "Head"); hw = H.jaw
    if full:
        f0 = len(b.F); P = []
        for i, gr in ((5, .004), (4, .010), (3, .012), (2, .013), (1, .012)):
            A = np.linspace(-100, 100, 12) if i < 5 else np.linspace(-100, 100, 12); P.append(b.ring(H.ring(i, gr * (1.), False, list(A)), "Head"))
            if i in (5, 4, 3):  # leave the mouth open
                for k in (4, 5, 6, 7): b.V[P[-1][k]] = H.ring(i, -.006, False, [A[k]])[0] if i != 3 else b.V[P[-1][k]] * 1
        for q in range(len(P) - 1): b.bridge(P[q + 1], P[q], closed=False, flip=True)
        b.orient(f0, lambda m: H.p(0, -.02, .06))
    for i in range(n):
        u = i / (n - 1) * 2 - 1; x = u * .052 * hw * width; y = .088 - abs(u) * .040; L = length * (1 - .45 * abs(u) ** 1.5) * g.uniform(.9, 1.1)
        lock(b, H, [(x, y - .012, .030), (x * 1.1, y + .018, .004 - L * .25), (x * .8, y + .012, -L * .7), (x * .45, y + .004, -L)], r * g.uniform(.9, 1.12), .6, col=col * g.uniform(.88, 1.1), up=(0, 1, 0), n=5, w=lambda p: {"Head": 1.})
    if must:
        for k in (-1, 1): lock(b, H, [(k * .002, .104, .066), (k * .03, .106, .062), (k * .052, .088, .038 - length * .15)], .0115, .8, col=col * 1.1, n=4, w="Head", up=(0, 1, 0))

def human_hair(H):
    out = []
    b = MB(); cap(b, H, CROP, .013, tuft=.002, seed=1); fringe(b, H, 6, .019, .022, .018); nape(b, H, .055, 7, .022); out.append(b)
    b = MB(); cap(b, H, FULL, .016, tuft=.002, seed=2, top=.4)
    for k in (-1, 1): lock(b, H, [(k * .012, .055, .238), (k * .06, .115, .230), (k * .094, .07, .13), (k * .088, .045, .02)], .024, .5, col=1.05, up=(k, .3, 0), n=6); lock(b, H, [(k * .02, .03, .245), (k * .085, .07, .22), (k * .105, .02, .10), (k * .095, .0, -.04)], .028, .5, col=.95, up=(k, 0, 0), n=6)
    nape(b, H, .24, 7, .030, sides=False, back=.012); out.append(b)
    b = MB(); cap(b, H, HIGH, .012, seed=3); b.use("accent", 1.); b.tube([H.p(0, -.066, .222), H.p(0, -.088, .240)], [.021, .019], 6, "Head")
    for a in (-.9, -.3, .3, .9): lock(b, H, [(a * .01, -.085, .238), (a * .05, -.15, .27), (a * .07, -.17, .15), (a * .04, -.15, .04)], .022, .6, col=1. + a * .1, up=(0, 1, 0), n=6)
    b.use("hair", .5, "Head"); lo = [b.ring(H.ring(i, .002, False, list(np.linspace(105, 255, 8))), "Head") for i in (6, 7, 8, 9)]; f0 = len(b.F); [b.bridge(lo[i], lo[i+1], closed=False, flip=True) for i in range(3)]; b.orient(f0, lambda m: H.p(0, -.01, .12)); out.append(b)
    b = MB(); cap(b, H, CROP, .012, tuft=.003, seed=5); fringe(b, H, 5, .018, .006, -.02, seed=4); nape(b, H, .05, 7, .02, seed=8); beard(b, H, .065); out.append(b)
    b = MB(); cap(b, H, FULL, .014, seed=6, top=.5); fringe(b, H, 5, .019, -.004, -.03, seed=9); braid(b, H, [(0, -.10, .16), (.0, -.15, .08), (.03, -.13, -.10), (.10, .03, -.22)], .027, 9)
    for k in (-1, 1): lock(b, H, [(k * .02, .06, .236), (k * .074, .095, .20), (k * .084, .062, .09)], .016, .5, col=1.1, up=(k, .3, 0), n=5)
    out.append(b); return out
