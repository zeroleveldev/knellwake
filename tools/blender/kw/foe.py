"""Builder for enemies and bosses on the shared humanoid skeleton. Everything is merged into one mesh; slot palettes are baked
into the vertex colours so a foe costs one draw call for matt parts plus one each for metal and glow."""
from races import *
from .armor import *
def hx(h, sat=1.): c = np.array([int(h.lstrip("#")[i:i+2], 16) / 255 for i in (0, 2, 4)]); g = c @ v(.3, .59, .11); return g + (c - g) * sat
MATS = {"skin": dict(color="#ffffff", rough=.85), "metal": dict(color="#ffffff", rough=.42, metal=.55), "glow": dict(color="#ffffff", emit="#ffffff", strength=1.)}
class Foe:
    def __init__(s, S, pal, H=None, style=None, head_kw=None, seed=1):
        """pal: slot -> sRGB hex. Any slot name may be used in b.use(); 'metal*' slots are shiny and 'glow' emits."""
        s.S, s.H, s.pal, s.g = S, H, pal, np.random.default_rng(seed); s.b = body(S, style) if style else MB(); s.R = None
        if H: h, s.R = head(H, **(head_kw or {})); s.b.merge(h)
    def finish(s, folder, name, budget, sharp=38., ao=.65, dist=.25, edge=.6, noise=.05, grad=(0, .5, .8), glow=1.2, rough=.85, metal=.55, mrough=.42, post=None, gain=1.25, sat=.68):
        b = s.b; b.fix_closed(); cut = b.cull(.05); nm, M = [], []
        for i, m in enumerate(b.M):
            n = b.mats[m]; k = "glow" if n == "glow" else "metal" if n.startswith("metal") else "skin"
            if k not in nm: nm.append(k)
            M.append(nm.index(k)); b.C[i] = b.C[i] * (1. if k == "glow" else np.minimum(hx(s.pal.get(n, "#ffffff"), sat) * gain, 1.))
        b.mats, b.M = nm, M; b.paint(ao=ao, dist=dist, edge=edge, noise=noise, ground=True, grad=grad)
        # glow keeps its full colour: undo the shading there
        for f, m in zip(b.F, b.M):
            if b.mats[m] == "glow":
                for i in f: b.S[i] = np.ones(3)
        if post: post(b)
        g = s.pal.get("glow", "#ffffff"); defs = {"skin": {**MATS["skin"], "rough": rough}, "metal": {**MATS["metal"], "metal": metal, "rough": mrough}, "glow": dict(color=g, emit=g, rough=.4, strength=glow)}
        arm = bl.armature(bl.rig_bones(s.S.rig)); b.build("body", {k: defs[k] for k in nm}, arm, sharp=sharp); t = b.tris(); print(folder, name, "tris", t, "culled", cut); assert t <= budget, (name, t)
        p = f"{bl.ASSETS}/{folder}/{name}.glb"; bl.export(p); bl.write_import(p)
def twig(b, p, d, l, r, w, g, depth=1, mat="bark", col=.8, bend=.35, tip=True):
    """crooked branch with side shoots"""
    d = norm(d); P = [np.asarray(p, float) - d * r * 1.2]; e = d
    for i in range(3): e = norm(e + g.uniform(-bend, bend, 3)); P.append(P[-1] + e * l / 3)
    b.use(mat, col); b.tube(P, [r, r * .8, r * .55, r * .06], 4 if depth else 3, w, tip=True)
    if depth:
        for i in ((1, 2) if l > .2 else (2,)): q = norm(np.cross(e, g.normal(size=3))); twig(b, P[i], norm(e + q * 1.1), l * .45, r * .5, w, g, depth - 1, mat, col, bend)
def ridge(b, P, r, w, mat="bark", col=1., seg=3, up=(0, 0, 1)): b.use(mat, col); b.tube(P, [r * .5] + [r] * (len(P) - 2) + [r * .3], seg, w, up=up, off=45, cap0=False, tip=True)
def leaf(b, p, d, l, wd, w, mat="moss", col=1., up=(1, 0, 0)): d = norm(d); b.use(mat, col); b.tube([p, p + d * l * .5, p + d * l + v(0, 0, -l * .25)], [(wd * .4, .006), (wd, .008), .002], 3, w, up=up, tip=True)
