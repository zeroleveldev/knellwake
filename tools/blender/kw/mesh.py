"""Mesh builder: welded lofts, tubes, thick sheets, bevelled blocks, with painted shading (AO, edge wear, gradients)."""
import numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Vector
from .mx import *
from . import bl

def ang(n, off=90.): return np.radians(off + np.arange(n) * 360. / n)
def superring(c, X, Y, rx, ryf, ryb=None, n=2., angles=None, seg=12):
    """Ring of points. X is sideways, Y is 'front'; ryf/ryb are the front/back radii. angle 90 = front."""
    a = ang(seg) if angles is None else np.radians(np.asarray(angles, float)); ryb = ryf if ryb is None else ryb
    co, si = np.cos(a), np.sin(a); e = 2. / n
    x = np.sign(co) * np.abs(co) ** e * rx; y = np.sign(si) * np.abs(si) ** e * np.where(si > 0, ryf, ryb)
    return np.asarray(c) + x[:, None] * np.asarray(X) + y[:, None] * np.asarray(Y)

def norm_rows(a): return a / np.linalg.norm(a, axis=1, keepdims=True)
class MB:
    def __init__(s): s.V, s.F, s.M, s.C, s.W, s.S = [], [], [], [], [], []; s.mat, s.col, s.w = "skin", v(1, 1, 1), {"Root": 1.}; s.mats = []; s.nosh = set()
    # -- state
    def use(s, mat=None, col=None, w=None):
        if mat: s.mat = mat
        if col is not None: s.col = np.atleast_1d(np.asarray(col, float)) * np.ones(3)
        if w is not None: s.w = w
        return s
    def vert(s, p, w=None, shade=1.):
        w = w if w is not None else s.w
        if isinstance(w, str): w = {w: 1.}
        s.V.append(np.asarray(p, float)); s.W.append(dict(w(p) if callable(w) else w)); s.S.append(shade * np.ones(3)); return len(s.V) - 1
    def ring(s, pts, w=None, shade=1.): return [s.vert(p, w, shade) for p in pts]
    def face(s, idx, col=None):
        idx = [i for k, i in enumerate(idx) if i != idx[k-1]]
        if len(set(idx)) < 3: return
        if s.mat not in s.mats: s.mats.append(s.mat)
        s.F.append(tuple(idx)); s.M.append(s.mats.index(s.mat)); s.C.append(s.col if col is None else np.asarray(col, float) * np.ones(3))
    def bridge(s, a, b, closed=True, flip=False, col=None):
        n = len(a)
        for i in range(n if closed else n - 1):
            j = (i + 1) % n; q = (a[i], a[j], b[j], b[i]); s.face(q[::-1] if flip else q, col)
    def cap(s, r, flip=False, peak=None, w=None, col=None):
        if peak is not None:
            c = s.vert(peak, w if w is not None else s.W[r[0]])
            for i in range(len(r)): f = (r[i], r[(i+1) % len(r)], c); s.face(f[::-1] if flip else f, col)
        else: s.face(tuple(r[::-1]) if flip else tuple(r), col)
    # -- shapes
    def loft(s, rings, w=None, cap0=True, cap1=True, flip=False, peak0=None, peak1=None, cols=None, mats=None):
        """rings: list of (n,3) arrays. Faces point outward if rings run CCW seen from the end looking back to the start."""
        R = [s.ring(r, w[i] if isinstance(w, list) else w) for i, r in enumerate(rings)]
        for i in range(len(R) - 1):
            if mats: s.mat = mats[i]
            s.bridge(R[i], R[i+1], flip=flip, col=cols[i] if cols else None)
        if cap0: s.cap(R[0], flip=not flip, peak=peak0)
        if cap1: s.cap(R[-1], flip=flip, peak=peak1)
        return R
    def tube(s, path, rad, seg=5, w=None, flat=1., up=(0, 0, 1), tip=False, cap0=True, cap1=True, n=2., twist=0., off=0.):
        """Tapered tube along a path. rad scalar/list or list of (rx, ry). flat scales the second axis. tip closes to a point."""
        P = np.asarray(path, float); m = len(P)
        if np.isscalar(rad): pass
        elif any(np.ndim(r) for r in rad): rad = [tuple(r) if np.ndim(r) else (r, r) for r in rad]
        rad = np.broadcast_to(np.asarray(rad, float).reshape((-1, 1) if np.ndim(rad) < 2 else (m, 2)), (m, 1 if np.ndim(rad) < 2 else 2))
        rings = []; u = np.asarray(up, float)
        for i in range(m):
            t = norm(P[min(i+1, m-1)] - P[max(i-1, 0)]); a = np.cross(t, u)
            if np.linalg.norm(a) < 1e-3: a = np.cross(t, v(1, 0.01, 0))
            a = norm(a); u = np.cross(a, t); r1, r2 = rad[i][0], rad[i][-1] * (flat if rad.shape[1] == 1 else 1)
            th = ang(seg, off + 90 + twist * i); e = 2. / n; co, si = np.cos(th), np.sin(th)
            rings.append(P[i] + (np.sign(co)*abs(co)**e * r1)[:, None] * a + (np.sign(si)*abs(si)**e * r2)[:, None] * u)
        # ring runs a->u, with t = u x a ... outward winding needs flip
        if tip:
            R = [s.ring(r, w) for r in rings[:-1]]
            for i in range(len(R) - 1): s.bridge(R[i], R[i+1], flip=True)
            if cap0: s.cap(R[0], flip=False)
            s.cap(R[-1], flip=True, peak=P[-1], w=w); return R
        return s.loft(rings, w, cap0, cap1, flip=True)
    def sheet(s, fn, nu, nv, th=.01, w=None, closed=False, col=None, rim=None):
        """Thick curved plate: fn(u, v) -> (point, outward normal); u, v in 0..1."""
        O, I = [], []; f0 = len(s.F); chk = []
        for j in range(nv + 1):
            o, i_ = [], []
            for i in range(nu + (0 if closed else 1)):
                p, n = fn(i / nu, j / nv); n = norm(n); o.append(s.vert(p + n * th, w)); i_.append(s.vert(p, w, .55))
            O.append(o); I.append(i_)
        a, c_, d_ = s.V[O[0][0]], s.V[O[0][1]], s.V[O[1][0]]; flip_ = np.cross(c_ - a, d_ - a) @ (a - s.V[I[0][0]]) < 0
        for j in range(nv): s.bridge(O[j], O[j+1], closed=closed, col=col); s.bridge(I[j], I[j+1], closed=closed, flip=True, col=col)
        rc = rim if rim is not None else col
        s.bridge(I[0], O[0], closed=closed, col=rc); s.bridge(O[-1], I[-1], closed=closed, col=rc)
        if not closed:
            L = [(O[j][0], I[j][0]) for j in range(nv + 1)]; Rr = [(O[j][-1], I[j][-1]) for j in range(nv + 1)]
            for j in range(nv): s.face((L[j][1], L[j][0], L[j+1][0], L[j+1][1])[::-1], rc); s.face((Rr[j][0], Rr[j][1], Rr[j+1][1], Rr[j+1][0])[::-1], rc)
        if flip_: s.F[f0:] = [f[::-1] for f in s.F[f0:]]
        return O, I
    def block(s, c, R, size, bev=.2, w=None, taper=(1, 1), n=1, lite=False):
        """Bevelled box: 8-sided prism with chamfered ends. R columns = local axes, size = full extents."""
        hx, hy, hz = np.asarray(size, float) / 2; b = min(hx, hy) * bev * 2; bz = min(b, hz * .6); c = np.asarray(c, float); R = np.asarray(R, float)
        def r(z, k, tx, ty):
            x, y = hx * k * tx, hy * k * ty; e = b
            x0, y0 = max(x - e, x * .2), max(y - e, y * .2)
            return np.array([(x, -y0, z), (x, y0, z), (x0, y, z), (-x0, y, z), (-x, y0, z), (-x, -y0, z), (-x0, -y, z), (x0, -y, z)]) @ R.T + c
        if lite: return s.loft([r(-hz, 1, 1, 1), r(hz, 1, *taper)], w)
        k = 1 - b / max(hx, hy) * .7
        return s.loft([r(-hz, k, 1, 1), r(-hz + bz, 1, 1, 1), r(hz - bz, 1, *taper), r(hz, k, *taper)], w)
    def rock(s, c, R, size, seed=0, w=None, seg=7, rings=4, jit=.18, facet=True):
        """Irregular faceted boulder / crystal body."""
        g = np.random.default_rng(seed); c = np.asarray(c, float); h = np.asarray(size, float) / 2; rs = []
        for j in range(1, rings + 1):
            ph = np.pi * (j / (rings + 1)); z = -np.cos(ph); r = np.sin(ph) ** .7; off = g.uniform(0, .5)
            a = ang(seg, off * 360 / seg); q = np.stack([np.cos(a) * r, np.sin(a) * r, np.full(seg, z * .92)], 1) * (1 + g.uniform(-jit, jit, (seg, 1))); rs.append((q * h) @ np.asarray(R).T + c)
        s.loft(rs, w, peak0=c - np.asarray(R)[:, 2] * h[2], peak1=c + np.asarray(R)[:, 2] * h[2])
    def crystal(s, base, d, length, rad, seg=5, w=None, seed=0, root=.25):
        g = np.random.default_rng(seed); d = norm(d); X = frame_y(d, v(.3, .2, 1)); a = ang(seg, g.uniform(0, 90)); k = 1 + g.uniform(-.25, .25, seg)
        mk = lambda t, r: np.asarray(base) + d * t + (np.cos(a) * k * r)[:, None] * X[:, 2] + (np.sin(a) * k * r)[:, None] * X[:, 0]
        tipo = X[:, 0] * rad * g.uniform(-.35, .35) + X[:, 2] * rad * g.uniform(-.35, .35)
        s.loft([mk(-length * root, rad * .5), mk(length * .12, rad * .92), mk(length * .68, rad), ], w, peak1=np.asarray(base) + d * length + tipo)
    # -- editing
    def orient(s, f0, centre=None, normal=None):
        """Flip every face from f0 on if, on balance, they point toward `centre` (or against `normal(face centroid)`)."""
        tot = 0.
        for f in s.F[f0:]:
            p = np.array([s.V[i] for i in f]); n = np.cross(p[1] - p[0], p[2] - p[0]); m = p.mean(0); tot += n @ (m - centre(m) if centre else normal)
        if tot < 0: s.F[f0:] = [f[::-1] for f in s.F[f0:]]
    def mirror_from(s, v0, f0, swap=True):
        """Append x-mirrored copy of everything from vertex v0 / face f0 onward."""
        n = len(s.V); m = {}
        for i in range(v0, n):
            p = s.V[i] * v(-1, 1, 1); w = {(b[:-1] + {"L": "R", "R": "L"}[b[-1]] if swap and b[-2:] in (".L", ".R") else b): x for b, x in s.W[i].items()}
            s.V.append(p); s.W.append(w); s.S.append(s.S[i].copy()); m[i] = len(s.V) - 1
        for k in range(f0, len(s.F)):
            s.F.append(tuple(m[i] for i in s.F[k][::-1])); s.M.append(s.M[k]); s.C.append(s.C[k])
    def mark(s): return len(s.V), len(s.F)
    def xform(s, v0, R, t=(0, 0, 0), k=1.):
        for i in range(v0, len(s.V)): s.V[i] = np.asarray(R) @ (s.V[i] * k) + np.asarray(t)
    def merge(s, o):
        n = len(s.V); s.V += o.V; s.W += o.W; s.S += o.S
        for m in o.mats:
            if m not in s.mats: s.mats.append(m)
        for f, m, c in zip(o.F, o.M, o.C): s.F.append(tuple(i + n for i in f)); s.M.append(s.mats.index(o.mats[m])); s.C.append(c)
    def tris(s): return sum(len(f) - 2 for f in s.F)
    def fix_closed(s):
        """Turn inside-out closed shells the right way round (negative signed volume)."""
        p = list(range(len(s.V))); E = {}
        def f(i):
            while p[i] != i: p[i] = p[p[i]]; i = p[i]
            return i
        for q in s.F:
            for i in q[1:]: p[f(i)] = f(q[0])
        for q in s.F:
            for i in range(len(q)): E.setdefault(f(q[0]), {}).setdefault((min(q[i], q[i-1]), max(q[i], q[i-1])), []).append(1)
        vol = {}
        for q in s.F:
            r = f(q[0]); o = s.V[r]
            for i in range(1, len(q) - 1): vol[r] = vol.get(r, 0) + (s.V[q[0]] - o) @ np.cross(s.V[q[i]] - o, s.V[q[i+1]] - o)
        bad = {r for r, x in vol.items() if x < 0 and all(len(c) == 2 for c in E[r].values())}
        s.F = [q[::-1] if f(q[0]) in bad else q for q in s.F]; return len(bad)
    def cull(s, dist=.05, n=None):
        """Drop faces (of the first n) that another shell covers closely in every outward direction."""
        T = BVHTree.FromPolygons([Vector(p) for p in s.V], s.F); g = np.random.default_rng(1); D = norm_rows(g.normal(size=(14, 3))); keep = []; n = len(s.F) if n is None else n
        for k, f in enumerate(s.F):
            if k >= n: keep.append(k); continue
            P = np.array([s.V[i] for i in f]); N = sum(np.cross(P[i] - P[0], P[i+1] - P[0]) for i in range(1, len(P) - 1)); L = np.linalg.norm(N)
            if L < 1e-12: continue
            N = N / L; m = P.mean(0); hid = True
            for p in [m] + [lerp(q, m, .12) for q in P]:
                for d in [N] + list(norm_rows(D + N * 1.3)):
                    h = T.ray_cast(Vector(p + N * .0015), Vector(d), dist)
                    if h[0] is None: hid = False; break
                if not hid: break
            if not hid: keep.append(k)
        r = len(s.F) - len(keep); s.F = [s.F[k] for k in keep]; s.M = [s.M[k] for k in keep]; s.C = [s.C[k] for k in keep]; return r
    # -- painting
    def normals(s):
        V = np.array(s.V); N = np.zeros_like(V)
        for f in s.F:
            p = V[list(f)]; n = np.zeros(3)
            for i in range(1, len(f) - 1): n += np.cross(p[i] - p[0], p[i+1] - p[0])
            for i in f: N[i] += n
        return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    def paint(s, occl=(), ao=.75, dist=.3, edge=.5, grad=None, noise=.03, seed=1, rays=28, ground=False, cool=(.82, .9, 1.06)):
        """Multiply vertex shade by ambient occlusion (cool shadows), convex edge highlights, height gradient and noise.
        grad = (z0, z1, dark) darkens toward z0."""
        V = np.array(s.V); N = s.normals(); g = np.random.default_rng(7)
        VV = [Vector(p) for p in V]; FF = list(s.F)
        for o in occl: k = len(VV); VV += [Vector(p) for p in o.V]; FF += [tuple(i + k for i in f) for f in o.F]
        if ground: k = len(VV); VV += [Vector(p) for p in ((-9,-9,0),(9,-9,0),(9,9,0),(-9,9,0))]; FF.append((k, k+1, k+2, k+3))
        T = BVHTree.FromPolygons(VV, FF); D = g.normal(size=(rays, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True)
        nb = [set() for _ in V]
        for f in s.F:
            for i in range(len(f)): nb[f[i]].add(f[i-1]); nb[f[i-1]].add(f[i])
        cv = np.zeros(len(V))
        for i, q in enumerate(nb):
            if q: d = V[list(q)] - V[i]; L = np.linalg.norm(d, axis=1).mean() + 1e-9; cv[i] = -(d.mean(0) @ N[i]) / L
        rn = np.random.default_rng(seed); cool = np.asarray(cool)
        for i in range(len(V)):
            hit = 0.
            if ao > 0:
                o = Vector(V[i] + N[i] * .004)
                for d in D:
                    d = d + N[i] * 1.02; d = d / np.linalg.norm(d); h = T.ray_cast(o, Vector(d), dist)
                    if h[0] is not None: hit += 1 - .6 * h[3] / dist
            a = 1 - ao * hit / rays; c = np.ones(3) * a + (1 - a) * (cool - 1) * .6
            c = c * (1 + np.clip(cv[i] * edge, -.35, .45)) * (1 + rn.uniform(-noise, noise))
            if grad: c = c * lerp(grad[2], 1., smooth(grad[0], grad[1], V[i][2]))
            s.S[i] = s.S[i] * np.clip(c, .08, 1.6)
        return s
    def build(s, name, matdefs, arm=None, sharp=38., keys=None):
        """matdefs: name -> kwargs for bl.material"""
        mats = [bl.material(m, **matdefs[m]) for m in s.mats]; cc = []
        for f, c in zip(s.F, s.C):
            for i in f: cc.append(c * s.S[i])
        # painted in sRGB-ish relative space; convert to linear for COLOR_0
        c = np.clip(np.array(cc), 0, 1); c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
        return bl.mesh_object(name, s.V, s.F, s.M, c, mats, s.W if arm else None, arm, sharp, keys)
def bez(*p, n=6):
    """Bezier of any degree through control points."""
    P = np.array(p, float); out = []
    for t in np.linspace(0, 1, n):
        Q = P
        while len(Q) > 1: Q = Q[:-1] * (1 - t) + Q[1:] * t
        out.append(Q[0])
    return np.array(out)
