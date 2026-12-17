"""Weapons. Grip at origin, blade along +Z here (+Y in Godot), cutting edge toward +Y here (-Z in Godot).
Shield face points -X (back of the left hand), bow shoots toward +Y (-Z in Godot) with a "draw" blend shape on string and limbs."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kw.mesh import *
from kw import bl
DEFS = {"metal": dict(color="#c3cad2", rough=.45, metal=.2), "cloth": dict(color="#6b5138", rough=.9), "accent": dict(color="#c49a50", rough=.45, metal=.2),
        "glow": dict(color="#4fd6b0", rough=.4, emit="#2fb892", strength=1.1)}
X, Y, Z = v(1,0,0), v(0,1,0), v(0,0,1)
def blade(b, secs, ridge=.45, edgecol=1.25):
    """secs: (z, half width, half thickness, y offset[, back scale]); point if half width tiny"""
    rs = []
    for q in secs:
        z, w, t, y = q[:4]; bk = q[4] if len(q) > 4 else 1.
        rs.append(np.array([(0, y + w, z), (-t, y + w * ridge, z), (-t, y - w * bk * ridge, z), (0, y - w * bk, z), (t, y - w * bk * ridge, z), (t, y + w * ridge, z)]))
    R = b.loft(rs, peak1=None)
    for r in R: b.S[r[0]] = b.S[r[0]] * edgecol; b.S[r[3]] = b.S[r[3]] * edgecol
    return R
def grip(b, z0, z1, r=.0155, wraps=5, col=1.):
    b.use("cloth", col); n = wraps * 2 + 1
    b.tube([(0, 0, z0 + (z1 - z0) * i / (n-1)) for i in range(n)], [(r * (1.0 if i % 2 else .86), r * (1.25 if i % 2 else 1.08)) for i in range(n)], 6, up=Y)
def pommel(b, z, r, mat="accent"): b.use(mat, 1.); b.rock((0, 0, z), np.eye(3), (r*1.7, r*2, r*2), 3, seg=6, rings=2, jit=.0)
def guard(b, z, half, th=.014, droop=0., mat="accent", flare=1.3):
    b.use(mat, 1.); P = [(0, y * half, z + droop * abs(y) ** 1.6) for y in (-1, -.72, -.2, .2, .72, 1)]
    b.tube(P, [(th*flare*.9, th*flare*.8), (th*.8, th*.7), (th*1.15, th*1.2), (th*1.15, th*1.2), (th*.8, th*.7), (th*flare*.9, th*flare*.8)], 6, up=Z)

def dagger(t, b):
    grip(b, -.055, .045, .0125, 3, (1, .8, 1.1, .6)[t-1]); pommel(b, -.072, .017, "metal" if t == 1 else "accent")
    guard(b, .052, (.042, .055, .062, .058)[t-1], .009, (0, .012, -.02, .03)[t-1], "metal" if t == 1 else "accent"); b.use("metal", (.78, 1.0, .72, .95)[t-1])
    if t == 1: blade(b, [(.055, .015, .005, 0), (.16, .0155, .005, 0), (.24, .012, .004, 0), (.30, .001, .001, .0)])
    elif t == 2: blade(b, [(.055, .019, .006, 0), (.12, .015, .006, 0), (.20, .0175, .005, 0), (.27, .013, .004, 0), (.335, .001, .001, 0)])
    elif t == 3: blade(b, [(.055, .018, .006, 0), (.11, .020, .006, -.006), (.17, .019, .006, .006), (.23, .016, .005, -.004), (.29, .012, .004, .006), (.35, .001, .001, .012)])
    else:
        blade(b, [(.055, .024, .007, 0), (.10, .017, .007, 0), (.20, .020, .006, .004), (.29, .013, .005, .012), (.36, .001, .001, .026)]); b.use("glow"); blade(b, [(.075, .0045, .0085, 0), (.20, .005, .0075, .003), (.27, .001, .005, .010)])
def sword(t, b):
    grip(b, -.085, .055, .014, 4, (1, .7, .55, .5)[t-1]); pommel(b, -.105, (.02, .023, .026, .024)[t-1], "metal" if t == 1 else "accent")
    guard(b, .064, (.085, .105, .10, .12)[t-1], .012, (0, .02, -.035, .05)[t-1], "metal" if t == 1 else "accent"); b.use("metal", (.74, 1.0, .66, .92)[t-1])
    if t == 1: blade(b, [(.065, .025, .007, 0), (.30, .0245, .0065, 0), (.44, .022, .006, 0), (.46, .019, .006, -.002), (.62, .020, .0055, 0), (.76, .015, .005, 0), (.84, .001, .001, 0)])
    elif t == 2: blade(b, [(.065, .030, .008, 0), (.12, .025, .008, 0), (.50, .0235, .0065, 0), (.76, .019, .005, 0), (.89, .001, .001, 0)]); b.use("metal", .55); blade(b, [(.075, .006, .0092, 0), (.48, .005, .0078, 0), (.56, .001, .005, 0)], edgecol=1)
    elif t == 3: blade(b, [(.065, .034, .009, 0), (.11, .022, .009, 0), (.30, .026, .008, .004), (.55, .031, .007, .014), (.70, .034, .006, .022), (.80, .026, .005, .034), (.90, .001, .001, .060)]); b.use("accent"); blade(b, [(.07, .009, .0105, 0), (.34, .006, .0095, .005), (.42, .001, .007, .008)], edgecol=1)
    else:
        for s in (-1, 1): blade(b, [(.075, .013, .009, s*.021), (.40, .010, .0075, s*.0175), (.58, .010, .006, s*.012), (.64, .009, .006, s*.008)])
        blade(b, [(.62, .021, .0065, 0), (.80, .016, .005, 0), (.93, .001, .001, 0)]); b.use("glow"); blade(b, [(.08, .010, .004, 0), (.60, .0065, .004, 0), (.66, .001, .002, 0)], edgecol=1)
        b.use("accent"); b.tube([(0, 0, .064), (0, 0, .10)], [(.020, .038), (.012, .028)], 6, up=Y)
def greatsword(t, b):
    grip(b, -.34, .065, .0165, 8, (1, .7, .55, .5)[t-1]); pommel(b, -.365, (.026, .030, .034, .032)[t-1], "metal" if t == 1 else "accent")
    guard(b, .078, (.13, .16, .15, .19)[t-1], .016, (.0, .035, -.05, .07)[t-1], "metal" if t == 1 else "accent"); b.use("metal", (.70, 1., .62, .9)[t-1])
    if t == 1: blade(b, [(.08, .040, .011, 0), (.50, .041, .010, 0), (.70, .037, .0095, 0), (.73, .031, .009, -.004), (.95, .034, .008, 0), (1.13, .027, .007, 0), (1.24, .001, .001, -.012)])
    elif t == 2:
        blade(b, [(.08, .028, .012, 0), (.20, .028, .012, 0), (.225, .052, .011, 0), (.27, .044, .011, 0), (.80, .039, .009, 0), (1.16, .031, .007, 0), (1.33, .001, .001, 0)]); b.use("metal", .5); blade(b, [(.24, .010, .0125, 0), (.86, .008, .010, 0), (.96, .001, .007, 0)], edgecol=1)
    elif t == 3:
        blade(b, [(.08, .044, .013, 0), (.16, .060, .013, 0), (.24, .046, .012, .002), (.60, .055, .011, .008), (.95, .066, .009, .018), (1.10, .062, .008, .026), (1.14, .048, .008, .030), (1.30, .001, .001, .085)])
        b.use("accent"); blade(b, [(.09, .018, .0155, 0), (.50, .010, .0135, .006), (.62, .001, .010, .009)], edgecol=1)
        for z in (.30, .48, .66): b.use("metal", .5); b.tube([(0, -.044, z), (0, -.085, z + .05)], [.012, .012], 4, up=X, tip=True)
    else:
        for s in (-1, 1): blade(b, [(.09, .022, .013, s*.034), (.35, .017, .011, s*.034), (.70, .015, .009, s*.026), (.92, .014, .008, s*.015)])
        blade(b, [(.88, .034, .009, 0), (1.14, .030, .007, 0), (1.36, .001, .001, 0)]); b.use("glow"); blade(b, [(.10, .020, .005, 0), (.60, .016, .005, 0), (.92, .007, .004, 0), (1.0, .001, .002, 0)], edgecol=1)
        b.use("accent")
        for z in (.36, .62): b.tube([(0, -.05, z), (0, 0, z + .012), (0, .05, z)], [(.008, .012), (.014, .014), (.008, .012)], 5, up=Z)
def haft(b, z0, z1, r, col=1., n=5, bend=0.): b.use("cloth", col); zz = [z0 + (z1-z0) * i / (n-1) for i in range(n)]; b.tube([(0, bend * np.sin(np.pi * max(0, (z - .1) / (z1 - .1))), z) for z in zz], [(r, r * 1.2)] * n, 6, up=Y)
def axehead(b, z, reach, h, th=.016, hook=.35, back=False, col=1., notch=0.):
    s = -1 if back else 1; b.use("metal", col); rs = []
    for u in (0, .3, .68, .92, 1.):
        hh = lerp(.035, h, u ** 1.5); y = s * (.012 + reach * u); t = th * (1 - .55 * u) if u < 1 else .001; dz = -hook * h * u ** 2; pts = []
        for a in (-1, -.5, .5, 1): pts.append((t, y - s * reach * .16 * (abs(a) ** 2) * (u > .9), z + dz + hh * a * (1 - notch * (a > 0) * (u > .9))))
        rs.append(np.array(pts + [(-p[0], p[1], p[2]) for p in pts[::-1]]))
    R = b.loft(rs, flip=not back)
    for i in R[-1]: b.S[i] = b.S[i] * 1.4
    for i in R[-2]: b.S[i] = b.S[i] * .8
def greataxe(t, b):
    haft(b, -.50, (.74, .80, .78, .86)[t-1], .0165, (1, .75, .55, .45)[t-1], 6, (.012, 0, .02, 0)[t-1]); grip(b, -.38, -.10, .019, 5, .55); grip(b, -.05, .08, .019, 3, .55)
    if t == 1: axehead(b, .62, .17, .125, col=.72); pommel(b, -.51, .02, "metal")
    elif t == 2: axehead(b, .66, .20, .165, hook=.2); axehead(b, .66, .10, .05, hook=0, back=True, col=.85); b.use("accent"); b.tube([(0,0,.60),(0,0,.73)], [(.024,.030)]*2, 6, up=Y); pommel(b, -.52, .024)
    elif t == 3:
        axehead(b, .64, .23, .20, hook=.55, col=.6); b.use("metal", .7); b.tube(bez((0, -.01, .66), (0, -.12, .68), (0, -.20, .58), n=5), [.022, .02, .015, .01, .002], 5, up=X, tip=True); b.use("accent"); b.tube([(0,0,.56),(0,0,.72)], [(.026,.032),(.022,.028)], 6, up=Y); b.use("metal", .7); blade(b, [(.76, .016, .010, 0), (.82, .020, .008, 0), (.95, .001, .001, 0)]); pommel(b, -.52, .026)
    else:
        axehead(b, .68, .21, .21, hook=.1, col=.9); axehead(b, .68, .21, .21, hook=.1, back=True, col=.9); b.use("glow"); b.rock((0,0,.68), np.eye(3), (.06,.075,.11), 2, seg=6, rings=3, jit=0)
        b.use("accent"); b.tube([(0,0,.53),(0,0,.60)], [(.020,.026),(.028,.034)], 6, up=Y); b.tube([(0,0,.76),(0,0,.83),(0,0,.95)], [(.026,.032),(.016,.02),(.002,.002)], 6, up=Y); pommel(b, -.52, .028)
def mace(t, b):
    haft(b, -.13, (.46, .50, .46, .50)[t-1], .0135, (1, .7, .55, .5)[t-1]); grip(b, -.10, .07, .0165, 4, .6); pommel(b, -.14, .020, "metal" if t < 2 else "accent")
    if t == 1: b.use("metal", .7); b.rock((0,0,.50), np.eye(3), (.115,.115,.14), 5, seg=7, rings=3, jit=.10); [b.tube([v(0,0,.50) + v(c,s_,0)*.045, v(0,0,.50)+v(c,s_,.05)*.085], [.013,.013], 4, tip=True) for c, s_ in [(np.cos(a), np.sin(a)) for a in ang(5)]]
    elif t in (2, 3):
        b.use("accent"); b.tube([(0,0,.40),(0,0,.44),(0,0,.58),(0,0,.64)], [.020,.030,.028,.010], 6)
        for a in ang(6 if t == 2 else 5):
            d = v(np.cos(a), np.sin(a), 0); n = v(-d[1], d[0], 0); b.use("metal", 1. if t == 2 else .6); P = [(.025, .42), (.072 if t == 2 else .09, .47), (.075 if t == 2 else .062, .53), (.052 if t == 2 else .085, .585), (.02, .61)]
            f = [b.vert(d * r + Z * z + n * .008 * (r < .07)) for r, z in P]; g = [b.vert(d * r + Z * z - n * .008 * (r < .07)) for r, z in P]; b.face(f); b.face(g[::-1]); b.bridge(f, g, flip=True)
    else:   # a bell for a head, its clapper lit
        b.use("accent"); prof = [(.015,.655),(.034,.645),(.052,.60),(.056,.54),(.066,.475),(.084,.44)]
        O = b.loft([superring(v(0,0,z), X, Y, r, r, seg=10) for r, z in prof], cap1=False, flip=True); I = b.ring(superring(v(0,0,.452), X, Y, .070, .070, seg=10), shade=.5); b.bridge(O[-1], I, flip=True); b.cap(I, flip=True)
        b.use("glow"); b.rock((0,0,.435), np.eye(3), (.05,.05,.06), 1, seg=6, rings=2, jit=0); b.tube([v(0,0,.585), v(0,0,.60)], [.0575,.0555], 10, n=2)
def staff(t, b):
    haft(b, -.80, (.78, .80, .82, .80)[t-1], .0155, (1, .75, .5, .42)[t-1], 8, (.025, .0, .03, 0)[t-1]); grip(b, -.10, .10, .019, 4, .55); b.use("metal" if t < 3 else "accent", .8); b.tube([(0,0,-.80),(0,0,-.74)], [.013,.020], 6)
    if t == 1:
        b.use("cloth", .9)
        for k in range(3): a = 2.1 * k; b.tube(bez((0,0,.72), v(np.cos(a)*.10, np.sin(a)*.10, .80), v(np.cos(a)*.08, np.sin(a)*.08, .95), v(np.cos(a)*.01, np.sin(a)*.01, 1.0), n=6), [.014,.013,.012,.010,.008,.003], 4, tip=True)
        b.use("glow", .9); b.crystal((0,0,.80), Z, .12, .026, 5, root=.5)
    elif t == 2:
        b.use("accent"); P = [v(0, np.sin(a)*.085, .90 - np.cos(a)*.085) for a in np.linspace(.15, 5.4, 12)]; b.tube(P, [.013]*11 + [.004], 5, up=X, tip=True); b.use("glow"); b.rock((0,0,.90), np.eye(3), (.065,.065,.065), 1, seg=7, rings=3, jit=0)
    elif t == 3:
        b.use("accent", .85)
        for s in (-1, 1): b.tube(bez((0,s*.01,.76),(0,s*.14,.82),(0,s*.14,.98),(0,s*.03,1.10), n=7), [.018,.017,.015,.013,.010,.007,.002], 5, up=X, tip=True)
        b.use("glow"); b.crystal((0,0,.86), Z, .16, .030, 6, seed=4, root=.5); b.crystal((0,.02,.83), (0,.6,1), .08, .014, 5, seed=5); b.crystal((0,-.02,.83), (0,-.6,1), .08, .014, 5, seed=6)
    else:
        b.use("accent"); b.tube([(0,0,.78),(0,0,.82)], [.02,.03], 6); P = [v(0, np.sin(a)*.13, .96 - np.cos(a)*.13) for a in np.linspace(0, 2*np.pi, 13)]; b.tube(P, [.012]*13, 5, up=X)
        prof = [(.010,1.035),(.026,1.025),(.036,.985),(.040,.94),(.056,.90)]; b.loft([superring(v(0,0,z), X, Y, r, r, seg=8) for r, z in prof], flip=True); b.use("glow"); b.rock((0,0,.888), np.eye(3), (.036,.036,.05), 1, seg=6, rings=2, jit=0)
        for a in (.8, 2.34, 3.94, 5.48): b.crystal(v(0, np.sin(a)*.13, .96 - np.cos(a)*.13), v(0, np.sin(a), -np.cos(a)), .07, .012, 4, seed=int(a*10))
def bow(t, b):
    L = (.56, .62, .64, .68)[t-1]; rec = (.02, .10, .13, .12)[t-1]; n = 9; deep = (.15, .16, .17, .18)[t-1]
    def limb(s, d):
        P = []
        for i in range(n):
            u = i / (n-1); P.append(v(0, .015 - deep * (1 + d * 1.1) * u ** 1.8 + rec * smooth(.72, 1.0, u) * (1 - d * .6), s * (.06 + (L * (1 - d * .10) - .06) * u)))
        return P
    def make(m, d):
        nock = []
        m.use("cloth", .55); m.tube([(0,.012,-.075),(0,.02,0),(0,.012,.075)], [(.013,.019),(.015,.022),(.013,.019)], 6, up=Y)
        for s in (1, -1):
            P = limb(s, d); m.use("cloth" if t < 3 else "metal", (1.0, .8, .62, .8)[t-1]); m.tube(P, [(lerp(.015, .007, i/(n-1)), lerp(.011, .006, i/(n-1))) for i in range(n)], 5, up=Y); nock.append(P[-1])
            if t >= 2: m.use("accent"); m.tube([P[-2]*.5+P[-1]*.5, P[-1] + (P[-1]-P[-2])*.25], [(.010,.009),(.004,.004)], 5, up=Y); m.tube([P[1], P[2]], [(.017,.014),(.0155,.0125)], 5, up=Y)
            if t == 3: m.use("metal", .6); [m.tube([P[i], P[i] + v(0, .055, s*.035)], [.010,.01], 4, up=X, tip=True) for i in (3, 5)]
            if t == 4: m.use("glow"); m.tube([P[i] + v(0,.012,0) for i in (2,3,4,5,6)], [.002,.005,.005,.004,.002], 4, up=Y)
        c = v(0, lerp((nock[0][1]+nock[1][1])/2, -.60, d), 0); m.use("cloth" if t < 4 else "glow", 1.5); m.tube([nock[0], c + Z*.001, nock[1]], [.0028]*3, 3, up=X)
    make(b, 0.); d = MB(); make(d, 1.); return {"draw": np.array(d.V)}
def shield(t, b):
    """outline in (y right-ish, z) plane, face toward -X"""
    shp = {1: [(a, .27, .27) for a in ang(12)], 2: None, 3: None, 4: None}[t]
    if t == 1: out = [(np.cos(a)*.27, np.sin(a)*.27) for a in ang(12)]
    elif t == 2: out = [(0,.33),(-.16,.31),(-.24,.26),(-.245,.05),(-.19,-.16),(-.09,-.31),(0,-.38),(.09,-.31),(.19,-.16),(.245,.05),(.24,.26),(.16,.31)]
    elif t == 3: out = [(0,.30),(-.13,.36),(-.25,.38),(-.22,.12),(-.25,-.10),(-.13,-.34),(0,-.48),(.13,-.34),(.25,-.10),(.22,.12),(.25,.38),(.13,.36)]
    else: out = [(0,.42),(-.14,.36),(-.24,.22),(-.28,0),(-.24,-.22),(-.14,-.36),(0,-.42),(.14,-.36),(.24,-.22),(.28,0),(.24,.22),(.14,.36)]
    P = np.array(out); dome = (.05, .075, .08, .085)[t-1]
    def ring(k, x, sh=1.): return b.ring([v(x, p[0]*k, p[1]*k) for p in P], shade=sh)
    b.use("cloth" if t == 1 else "metal", (1., .95, .6, .85)[t-1]); r = [ring(1., .012), ring(.86, -dome*.35), ring(.52, -dome*.8), ring(.2, -dome)]
    b.use("metal" if t < 3 else "accent", .85); rim0, rim1, rim2 = ring(1.0, .016), ring(1.035, -.008), ring(.90, -dome*.42); b.bridge(rim0, rim1, flip=True); b.bridge(rim1, rim2, flip=True)
    b.use("cloth" if t == 1 else "accent" if t == 2 else "metal", (1., .6, .6, .85)[t-1]); b.bridge(r[1], r[2], flip=True); b.bridge(r[2], r[3], flip=True); b.cap(r[3], flip=True)
    b.use("cloth", .55); bk = ring(.97, .016, .7); bk2 = ring(.5, -dome*.6+.016, .5); b.bridge(rim0, bk); b.bridge(bk, bk2); b.cap(bk2)
    b.use("metal" if t != 4 else "glow", 1.); b.rock((-dome-.008,0,0), np.eye(3), (.05,.12,.12) if t < 4 else (.04,.09,.15), 1, seg=8, rings=3, jit=0)
    if t == 1: b.use("metal", .7); [b.block((-.030, 0, z), np.eye(3), (.012, .46, .03), .2) for z in (.12, -.12)]
    if t == 3: b.use("accent"); [b.tube([v(-dome*.9, s*.05, z), v(-dome*.55-.02, s*.17, z+.05)], [(.014,.018),(.004,.004)], 4, up=X) for s in (-1,1) for z in (-.14,.02,.16)]
    if t == 4: b.use("accent"); [b.tube([v(-dome-.01, np.cos(a)*.07, np.sin(a)*.10), v(-dome*.5-.012, np.cos(a)*.20, np.sin(a)*.29)], [(.010,.016),(.005,.006)], 4, up=X) for a in ang(8)]
    b.xform(0, np.eye(3), (-.048, 0, 0)); b.use("cloth", .6); b.tube([(-.05,0,-.085),(-.004,0,-.055),(0,0,0),(-.004,0,.055),(-.05,0,.085)], [.012]*5, 5, up=X)
def focus(t, b):
    c = v(0, .03, .12)
    if t == 1:   # wayfarer's tome
        R = ry(0) @ rx(-25); b.use("accent", .55); [b.block(c + R @ v(0, s*.018, 0), R, (.135, .010, .17), .3) for s in (-1, 1)]; b.use("cloth", 1.8); b.block(c + R @ v(.006,0,0), R, (.118, .030, .155), .1); b.use("metal"); b.block(c + R @ v(.06,0,0), R, (.02, .05, .03), .2)
    elif t == 2: b.use("glow", .9); b.rock(c, np.eye(3), (.12,.12,.12), 2, seg=8, rings=4, jit=0); b.use("accent"); [b.tube([c + (rz(a) @ v(np.sin(q), 0, np.cos(q)))*.075 for q in np.linspace(-2.6, 2.6, 9)], [.006]*9, 4) for a in (0, 60, 120)]
    elif t == 3:  # lantern
        b.use("accent"); b.loft([superring(c + Z*z, X, Y, r, r, seg=6) for r, z in ((.05,-.09),(.055,-.07),(.04,-.06))], flip=False); b.loft([superring(c + Z*z, X, Y, r, r, seg=6) for r, z in ((.045,.06),(.062,.07),(.02,.11),(.012,.13))]); [b.tube([c + v(np.cos(a)*.046, np.sin(a)*.046, z) for z in (-.065, .065)], [.005]*2, 4) for a in ang(6)]; b.use("glow"); b.crystal(c - Z*.045, Z, .10, .028, 5, root=.1)
    else:
        b.use("accent"); prof = [(.012,.10),(.040,.085),(.056,.04),(.062,-.02),(.088,-.07)]; b.loft([superring(c + Z*z, X, Y, r, r, seg=10) for r, z in prof], flip=True); P = [c + v(0, np.cos(a)*.028, .12 + np.sin(a)*.028) for a in np.linspace(0, 2*np.pi, 8)]; b.tube(P, [.006]*8, 4, up=X); b.use("glow"); b.rock(c - Z*.08, np.eye(3), (.05,.05,.07), 1, seg=6, rings=3, jit=0); [b.crystal(c + v(np.cos(a)*.12, np.sin(a)*.12, -.02), Z, .06, .009, 4, seed=i, root=.6) for i, a in enumerate(ang(5))]

TYPES = dict(dagger=dagger, sword=sword, greatsword=greatsword, greataxe=greataxe, mace=mace, staff=staff, bow=bow, shield=shield, focus=focus)
def build(ty, t):
    bl.reset(); b = MB(); keys = TYPES[ty](t, b); b.paint(ao=.6, dist=.08, edge=.9, noise=.05, seed=t, rays=20)
    b.build(ty, DEFS, None, sharp=28., keys=keys); p = f"{bl.ASSETS}/weapons/{ty}_{t}.glb"; assert b.tris() <= 600, (ty, t, b.tris()); print(ty, t, b.tris(), end=" "); bl.export(p); bl.write_import(p)
if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(TYPES)
    for ty in a:
        for t in (1, 2, 3, 4): build(ty, t)
