"""Original hairstyles (task GC) built from big, curved, layered clumps: windswept crop ("short"), tied-back mane
("ponytail") and long layered hair ("long"), and the Ridge School fighter's wind-torn crest ("ridge", "ridge_up" when powered up) and the Orbit
Vanguard's tall breaking wave ("comet", "comet_up"); the two manes of players' forms ("surge", "pelt").   blender -b --factory-startup -t 6 -P tools/blender/char_hair.py -- <work> [--only=a,b]
then tools_bake_outfits.gd --hair=<work>. Space = Hair's head space (skull centre about (0, .05, -.008), +Z the face, +X the
wearer's left). A clump is grown over the skull like combed hair, then leaves it; its section has a sharp ridge, so the cel
light splits it into a lit and a shadow plane. Vertex colour: R along the lock, G lock tone, B occlusion, A 0.5 = sculpted.
"""
import sys, json, math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

WORK = sys.argv[sys.argv.index("--") + 1]
C, R = np.array([0, .050, -.008]), np.array([.111, .113, .122])
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
def scalp(az, pol, k=1.0):             # degrees: az 0 = face, 90 = wearer's left; pol 0 = crown
    a, p = math.radians(az), math.radians(pol); return C + R * k * np.array([math.sin(p) * math.sin(a), math.cos(p), math.sin(p) * math.cos(a)])
def out(p): return unit((p - C) / R ** 2)

class Style:
    def __init__(s, seed): s.v, s.n, s.uv, s.t, s.rgb, s.k, s.r = [], [], [], [], [], 0, np.random.default_rng(seed)
    def clump(s, root, flow, length, width, lift=.25, bend=(0, 0, 0), gravity=.3, thick=.40, clear=1.03, sink=.93, tip=2.3, rings=9, tone=None, to=None, flick=(0, 0, 0), cone=False):
        """Grows one lock from `root` (az, pol) along `flow` (world direction), hugging the skull until `lift` frees it."""
        p = scalp(*root, sink); o = out(p); d = unit(np.array(flow, float) - o * (np.array(flow, float) @ o) + o * lift); pts, ups = [p], [o]; h = length / (rings - 1); bend = np.array(bend, float)
        for i in range(rings - 1):
            t = (i + 1) / (rings - 1); d = unit(d + (bend + np.array([0, -gravity, 0])) * t * (3.2 / (rings - 1)) + np.array(flick) * t ** 3)
            if to is not None: d = unit(d * .35 + unit(np.array(to) - p) * .65) if np.linalg.norm(np.array(to) - p) > h else d
            p = p + d * h; q = (p - C) / (R * (clear + .02 * t)); L = np.linalg.norm(q)
            if L < 1 and t > .12: p = C + (p - C) / L; o = out(p); d = unit(d - o * min(0, d @ o) * 1.05)
            pts.append(p); ups.append(unit(out(p) * .9 + ups[-1] * .5))
        s.skin(pts, ups, width, thick, tip, tone, cone)
    def strand(s, line, width, up=(0, 0, -1), thick=.40, tip=2.3, rings=13, tone=None):
        """One lock along a smooth curve through the points of `line`; its ridge faces `up`."""
        L = np.array(line, float); L = np.vstack([2 * L[0] - L[1], L, 2 * L[-1] - L[-2]]); pts = []; m = len(L) - 3
        for q in np.linspace(0, m, rings):
            i = min(int(q), m - 1); t = q - i; a, b, c, d = L[i:i + 4]; pts.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        k = [ss(.0, .35, i / (rings - 1)) for i in range(rings)]; s.skin(pts, [unit(out(p) * (1 - f) + unit(np.array(up, float)) * f) for p, f in zip(pts, k)], width, thick, tip, tone)
    def skin(s, pts, ups, width, thick, tip, tone=None, cone=False):
        rings = len(pts); tone = s.r.uniform(0, 1) if tone is None else tone; P = []
        for i, (p, o) in enumerate(zip(pts, ups)):
            t = i / (rings - 1); tg = unit(pts[min(i + 1, rings - 1)] - pts[max(i - 1, 0)]); side = unit(np.cross(o, tg)); up = np.cross(tg, side)
            w = width * (1.06 if cone else .62 + .55 * ss(0, .35, t)) * max(0.0, 1 - t ** tip) ** .85 + .0004; th = w * thick
            # left edge, upper left, ridge (off-centre), upper right, right edge, underside
            P.append([p - side * w, p - side * w * .42 + up * th * .72, p + side * w * .12 + up * th * 1.12, p + side * w * .58 + up * th * .62, p + side * w, p - up * th * .55])
        P = np.array(P); planes = [(0, 1, 2), (2, 3, 4), (4, 5, 0)]
        for a, b, c in planes:                 # each plane shades smoothly on its own; the ridge and edges stay crisp
            G = P[:, [a, b, c]]; base = sum(map(len, s.v)); du = np.gradient(G, axis=1); dv = np.gradient(G, axis=0); n = np.cross(du, dv); n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-12)
            cen = P.mean(1, keepdims=True); 
            if ((G - cen) * n).sum() < 0: n = -n
            n[-1] = n[-2]; s.v.append(G.reshape(-1, 3)); s.n.append(n.reshape(-1, 3))
            T = np.repeat(np.linspace(0, 1, rings), 3); U = np.tile([a / 4 if a < 5 else 1, b / 4 if b < 5 else .5, c / 4], rings); s.uv.append(np.column_stack([U, T])); s.rgb.append(np.column_stack([T, np.full(len(T), tone)]))
            for i in range(rings - 1):
                for j in range(2):
                    q = [base + i * 3 + j, base + i * 3 + j + 1, base + i * 3 + j + 4, base + i * 3 + j + 3]; f = np.cross(G[i, j + 1] - G[i, j], G[i + 1, j] - G[i, j])
                    cw = f @ n[i, j] < 0; tri = [[q[0], q[1], q[2]], [q[0], q[2], q[3]]] if not cw else [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]; s.t += tri
        s.k += 1
    def cap(s, line, k=1.0, rings=9, segs=30):
        """The scalp under the clumps with a drawn hairline: line = [(az, pol)] for 0..180, mirrored."""
        az = np.linspace(-180, 180, segs + 1); pol = np.interp(np.abs(az), *zip(*line)); base = sum(map(len, s.v)); v = []
        for i in range(rings + 1):
            q = i / rings
            for a, m in zip(az, pol): v.append(scalp(a, m * q, k * (1 - .10 * ss(.75, 1, q))))
        v = np.array(v); s.v.append(v); s.n.append(np.array([out(p) for p in v])); s.uv.append(np.tile([.5, .1], (len(v), 1))); s.rgb.append(np.tile([.08, 0], (len(v), 1)))
        for i in range(rings):
            for j in range(segs): a = base + i * (segs + 1) + j; b = a + segs + 1; s.t += [[a, b, a + 1], [a + 1, b, b + 1]]
    def tube(s, c, axis, r, h, tone=0):
        """A tie: a short fat ring (tone -1 marks it: the shader draws it in the tie colour)."""
        axis = unit(np.array(axis, float)); a = unit(np.cross(axis, [0, 0, 1] if abs(axis[2]) < .9 else [1, 0, 0])); b = np.cross(axis, a); base = sum(map(len, s.v)); v, n = [], []
        for q, k in ((-1, .8), (-.6, 1.08), (0, 1.0), (.6, 1.08), (1, .8)):
            for j in range(15): th = 2 * math.pi * j / 14; d = a * math.cos(th) + b * math.sin(th); v.append(np.array(c) + axis * q * h + d * r * k); n.append(d)
        s.v.append(np.array(v)); s.n.append(np.array(n)); s.uv.append(np.tile([.5, .5], (75, 1))); s.rgb.append(np.tile([0, 1.0], (75, 1))); s.tie = (base, base + 75)
        for i in range(4):
            for j in range(14):
                q = base + i * 15 + j; T = [[q, q + 1, q + 15], [q + 1, q + 16, q + 15]]; x = np.vstack(s.v); f = np.cross(x[q + 1] - x[q], x[q + 15] - x[q]); s.t += T if f @ x[q] - f @ np.array(c) > 0 else [t[::-1] for t in T]
    def done(s):
        v, n, uv, rg, t = np.vstack(s.v), np.vstack(s.n), np.vstack(s.uv), np.vstack(s.rgb), np.array(s.t)
        bvh = BVHTree.FromPolygons([Vector(p) for p in v], t.tolist()); rays = np.random.default_rng(1).normal(size=(40, 3)); rays /= np.linalg.norm(rays, axis=1, keepdims=True); occ = []
        for p, m in zip(v, n):                 # occlusion towards the sky: where a lock lies under another one
            d = rays * np.where(rays @ m < 0, -1, 1)[:, None] + np.array([0, .35, 0]) + m * .15; hit = sum(bvh.ray_cast(Vector(p + m * .0025), Vector(unit(x)), .05)[0] is not None for x in d); occ.append(1 - hit / 40)
        a = np.full(len(v), .5)
        if hasattr(s, "tie"): a[s.tie[0]:s.tie[1]] = 0.25
        return {"v": np.round(v, 5).ravel().tolist(), "n": np.round(n, 4).ravel().tolist(), "uv": np.round(uv, 4).ravel().tolist(), "c": np.round(np.column_stack([rg, occ, a]), 3).ravel().tolist(), "tri": t[:, ::-1].ravel().tolist(), "clumps": s.k}
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

HAIRLINE = [(0, 58), (25, 60), (48, 74), (68, 100), (84, 104), (100, 88), (125, 118), (180, 132)]

def short():
    """Windswept crop: everything combed from a parting over the right temple across to the left and back."""
    s = Style(3); s.cap(HAIRLINE)
    for i, az in enumerate(np.linspace(112, 248, 7)): s.clump((az, 108), (math.sin(math.radians(az)) * .5 + .25, -1, math.cos(math.radians(az)) * .4), .066 + .012 * (i % 2), .024, .12, gravity=.1)
    for i, az in enumerate([72, 104, 134, 164, 194, 224, 256, 286]): s.clump((az, 78), (.75, -.8, -.45), .100 + .014 * (i % 3), .033, .24, (.25, .05, 0), .1)
    for i, az in enumerate([58, 96, 132, 170, 208, 246, 292]): s.clump((az, 50), (.95, -.35, -.55), .122 + .016 * (i % 2), .039, .38, (.15, .1, -.2), .25)
    for az, pol, f, L, w, l in [(-60, 34, (.9, .1, -.45), .150, .043, .50), (-10, 26, (.9, .1, -.25), .150, .044, .55), (200, 24, (.7, .1, -.8), .150, .043, .50), (110, 18, (1, -.1, -.5), .145, .041, .42)]: s.clump((az, pol), f, L, w, l, (.1, -.25, -.1), .35)
    # fringe: four broad clumps swept to the left brow, one falling free over the right eye
    s.clump((-52, 50), (-.35, -.8, .5), .082, .024, .22, (.5, 0, 0), .5); s.clump((-34, 44), (.05, -.5, .9), .110, .027, .34, (.75, -.2, -.5), .75)
    s.clump((-24, 36), (.55, -.2, .85), .132, .033, .46, (.9, -.3, -.5), .75); s.clump((-6, 34), (.8, -.1, .7), .138, .035, .46, (.6, -.3, -.7), .75); s.clump((20, 34), (1, -.2, .45), .128, .034, .42, (.2, -.3, -.7), .7)
    for sd in (1, -1): s.clump((sd * 74, 82), (0, -1, .15), .066, .015, .08, (0, 0, .1), .1)
    return s.done()

def ponytail():
    """Combed back in broad clumps to a high tie; the tail falls in long points and kicks out; loose locks at the front."""
    s = Style(5); s.cap(HAIRLINE); knot = np.array([0, .140, -.128])
    for az in (180, 156, -156, 128, -128, 104, -104, 82, -82, 58, -58, 36, -36, 13, -13):
        pol = 116 if abs(az) > 120 else (92 if abs(az) > 78 else (66 if abs(az) > 50 else 52)); r = scalp(az, pol); f = knot - r
        s.clump((az, pol), (0, 1, -.3) if abs(az) > 78 else (0, .6, -1), np.linalg.norm(f) * 1.22, .031, .06 + .10 * (abs(az) < 40), gravity=0, thick=.44, clear=1.05 + .02 * (abs(az) < 60), tip=7, rings=10, to=knot)
    s.tube(knot + [0, .006, -.014], (0, .45, -1), .025, .012)
    for x, up, L, w in [(0, .75, .43, .040), (.30, .55, .37, .036), (-.30, .60, .36, .036), (.16, .25, .32, .034), (-.18, .20, .30, .034), (0, .05, .27, .032)]:
        s.clump((180, 50), (x, up, -1), L, w, .8, (x * .25, 0, .30), 1.25, .46, .98, .99, 2.8, 12, flick=(x * .30, .16, -.16))
    for az, f, L, w, b in [(-16, (-.75, .1, .9), .125, .022, (-.3, 0, -.5)), (10, (.7, .15, .9), .140, .026, (.45, 0, -.6)), (-2, (.1, -.1, 1), .085, .014, (.15, 0, -.2))]: s.clump((az, 47), f, L, w, .40, b, 1.5)
    for sd in (1, -1): s.clump((sd * 56, 64), (sd * .35, -1, .45), .150 + .012 * sd, .017, .16, gravity=.5, flick=(sd * .16, 0, .05))
    return s.done()

def long():
    """Long and layered: parted on the left, broad clumps down to the shoulder blades that kick outwards at the ends."""
    s = Style(8); s.cap(HAIRLINE)
    side = lambda az: (math.sin(math.radians(az)), math.cos(math.radians(az)))
    for i, az in enumerate(np.linspace(100, 260, 9)): x, z = side(az); s.clump((az, 96), (x * .15, -1, z * .15), .275 + .035 * (i % 2), .037, .04, gravity=1.0, clear=1.05, rings=12, tip=3, flick=(x * .16, 0, z * .16))
    for i, az in enumerate([74, 102, 134, 168, 202, 236, 262, 286]): x, z = side(az); s.clump((az, 62), (x * .5, -1, z * .5), .250 + .03 * (i % 3), .044, .08, gravity=1.3, clear=1.13, rings=12, tip=2.8, flick=(x * .22, .02, z * .18))
    for i, az in enumerate([64, 112, 158, 206, 252, 298]): x, z = side(az); s.clump((az, 28), (x, -.3, z), .235 + .02 * (i % 2), .050, .10, gravity=1.5, clear=1.21, rings=12, tip=2.6, flick=(x * .24, .04, z * .20))
    for az, pol, f, L, w in [(26, 30, (-.75, -.1, .8), .175, .036), (22, 25, (-1, -.05, .45), .190, .040), (40, 30, (.4, -.5, .8), .130, .030), (52, 28, (.8, -.4, .5), .165, .036)]: s.clump((az, pol), f, L, w, .14, (f[0] * .3, 0, -.5), 1.5, clear=1.13, rings=10, flick=(f[0] * .14, 0, .04))
    for sd in (1, -1): s.clump((sd * 62, 66), (sd * .3, -1, .35), .230, .025, .10, gravity=.9, clear=1.10, rings=11, flick=(sd * .14, 0, .08))
    return s.done()

def ridge(up=0.0):
    """Ridge School: a few huge spikes torn to the wearer's left like snow off a ridge line, one forked forelock and a long
    nape tail. up = 1: powered up, the same clumps stand steeper, longer and spread wider."""
    s = Style(12); s.cap(HAIRLINE); m = lambda a, b: a + (b - a) * up; mv = lambda a, b: tuple(m(x, y) for x, y in zip(a, b))
    # the crest: five spikes from the right temple over the crown, each leaning further over to the left
    for az, pol, f, g, L, w in [(-64, 34, (-.08, 1, .12), (-.45, 1, .05), .185, .052), (-40, 22, (.25, 1, .10), (-.10, 1, .10), .225, .060), (70, 10, (.80, .85, -.05), (.32, 1, -.05), .270, .066), (92, 36, (1, .42, -.05), (.85, .85, -.10), .245, .060), (98, 62, (1, .02, -.15), (1, .38, -.20), .190, .048)]:
        s.clump((az, pol), mv(f, g), L * m(1, 1.16), w, m(.75, .95), mv((.12, -.02, -.05), (.02, .06, -.02)), m(.10, 0), .62, 1.0, .86, 1.45, 11, cone=True)
    # behind it: four broad ones blown back and left
    for az, pol, f, g, L, w in [(205, 34, (.30, .75, -1), (-.10, 1, -.70), .235, .060), (150, 44, (.75, .25, -1), (.60, .75, -.90), .240, .058), (235, 66, (-.45, .05, -1), (-.70, .45, -.90), .165, .046), (178, 74, (.35, -.20, -1), (.15, .30, -1), .190, .050)]:
        s.clump((az, pol), mv(f, g), L * m(1, 1.12), w, m(.65, .85), mv((.10, 0, 0), (0, .06, 0)), m(.10, 0), .58, 1.0, .86, 1.5, 11, cone=True)
    # undercut: short flat locks over the ears and nape
    for az, pol, w in [(118, 104, .026), (146, 110, .027), (-116, 104, .026), (-146, 110, .027), (-96, 74, .034), (-128, 78, .036), (124, 82, .036)]: a = math.radians(az); s.clump((az, pol), (math.sin(a) * .4 + .1, -1, math.cos(a) * .4 - .2), .092, w, .20, gravity=0, thick=.40, tip=1.5)
    # the forked forelock over the right eye, and one point at the left temple
    s.clump((-14, 48), mv((-.30, .55, 1), (-.45, 1, .85)), m(.150, .170), .030, m(.75, .9), mv((-.10, -.75, -.10), (-.15, -.30, .10)), m(.55, .25), .5, 1.02, .90, 1.7, 11)
    s.clump((-7, 46), mv((.12, .60, 1), (.10, 1, .85)), m(.130, .160), .028, m(.75, .9), mv((.34, -.75, -.10), (.30, -.30, .05)), m(.55, .25), .5, 1.02, .90, 1.7, 11)
    s.clump((40, 50), (.9, -.10, .75), .105, .030, .45, (.10, -.20, -.30), .35, .5); s.clump((-50, 54), (-.8, -.2, .7), .090, .026, .40, (-.05, -.3, -.3), .4, .5)
    for sd in (1, -1): s.clump((sd * 74, 82), (0, -1, .15), .066, .015, .08, (0, 0, .1), .1)
    # nape tail
    s.tube(scalp(180, 122, 1.10), (0, -.75, -.65), .019, .010)
    s.clump((180, 118), mv((.10, -.55, -1), (.20, .15, -1)), .40, .036, m(.7, .9), mv((.14, 0, .10), (.25, .10, -.05)), m(1.25, .10), .60, .98, 1.02, 2.2, 14, flick=mv((.22, .10, -.12), (.10, .20, 0)))
    s.clump((180, 118), mv((-.12, -.60, -1), (-.15, -.05, -1)), .27, .024, m(.7, .9), mv((-.05, 0, .10), (-.15, .05, 0)), m(1.25, .15), .60, .98, 1.02, 2.2, 12, flick=mv((-.16, .08, -.10), (-.10, .15, 0)))
    return s.done()

def comet(up=0.0):
    """Orbit Vanguard: cropped sides under one tall wave that climbs off the forehead and breaks back to the wearer's right."""
    s = Style(21); s.cap(HAIRLINE); m = lambda a, b: a + (b - a) * up
    # the wave: a rank of broad locks along the front, tallest on the left, all curling over the same way
    for az, pol, L, w in [(46, 48, .215, .046), (24, 44, .270, .054), (2, 42, .285, .056), (-20, 44, .245, .052), (-42, 48, .185, .044)]:
        s.clump((az, pol), (.10, 1, .42), L * m(1, 1.14), w, m(.80, .95), (m(-.26, -.06), m(-.02, .10), m(-.62, -.34)), m(.12, 0), .55, 1.0, .88, 1.9, 13, flick=(m(-.34, .04), m(-.30, .10), m(-.10, -.05)))
    # the swell behind it, lower with every rank
    for az, pol, L, w in [(70, 22, .225, .054), (-70, 20, .195, .052), (150, 34, .205, .052), (-150, 34, .185, .050), (180, 62, .165, .048)]:
        a = math.radians(az); s.clump((az, pol), (math.sin(a) * .3 - .15, .75, -.75), L * m(1, 1.14), w, m(.55, .85), (m(-.22, -.04), m(-.10, .08), -.10), m(.20, 0), .52, 1.0, .88, 1.8, 11, flick=(m(-.22, .02), m(.10, .06), 0))
    # close-cropped sides and nape
    for az, pol, w in [(70, 72, .030), (-70, 72, .030), (98, 74, .034), (-98, 74, .034), (128, 80, .036), (-128, 80, .036), (112, 104, .025), (-112, 104, .025), (142, 108, .027), (-142, 108, .027), (166, 112, .027), (-166, 112, .027)]: a = math.radians(az); s.clump((az, pol), (math.sin(a) * .15, -.55, -1 if abs(az) < 120 else -.2), .084, w, .10, gravity=0, thick=.36, tip=1.6)
    # one loose lock falling from the wave past the left eyebrow
    s.clump((30, 47), (.35, .35, 1), .130, .017, .60, (.12, -.80, -.12), .7, .45, 1.03, .92, 1.8, 11)
    for sd in (1, -1): s.clump((sd * 74, 82), (0, -1, .15), .060, .014, .08, (0, 0, .1), .1)
    return s.done()

def drape(s, az, pol, a, x, y, z, width, tone=None, sweep=.0, kick=.0, rings=13, thick=.58):
    """A lock of a mane: from the scalp at (az, pol) over the back of the head and down the back. a = -1..1 across the back,
    x / z = half width and distance behind the head at the shoulder blades, y = where it ends. The game bends it with the
    back (characters/mane.gd), so it is shaped for somebody standing straight."""
    p = scalp(az, pol, .95); q = scalp(az * .5 + 90 * np.sign(az) if abs(az) < 90 else az, min(pol + 42, 96), 1.16); zz = -z - .030 * (1 - a * a)
    s.strand([p, p * .45 + q * .55 + out(q) * .018, q, (a * x * .88, -.085, zz * .86), (a * x, -.085 + (y + .085) * .38, zz), (a * x * .92 + sweep * .45, -.085 + (y + .085) * .72, zz * .98), (a * x * .70 + sweep, y, zz * .92 - kick)],
             width, (a * .75 + s.r.uniform(-.75, .75), .15, -1), thick, 2.6, rings, tone)

def hairline(s, roots, L, w):
    """Small locks that start right on the hairline and lie back, so the scalp's edge never shows as a rim."""
    for i, (az, pol) in enumerate(roots): a = math.radians(az); s.clump((az, pol + 1.5), (math.sin(a) * .7, 1, .10), L * (1 + .3 * (i % 2)), w, .30, (0, 0, -.35), .15, .5, 1.03, .94, 1.8, 9)

def surge():
    """Super Saiyar 3: the whole head of hair thrown back off the forehead in rolling waves, then one heavy fall down the
    back to the waist that swings to the wearer's right and ends in a crescent of points."""
    s = Style(31); s.cap([(0, 54), (10, 50), (20, 56), (32, 51), (48, 66), (68, 92), (84, 98), (100, 88), (125, 118), (180, 132)])
    # the fall, three layers deep: an inner one that closes the gaps, a broad one, and the long outer one from the crown
    for i, a in enumerate(np.linspace(-1, 1, 7)): drape(s, 180 - a * 74, 92, a, .190, -.54 - .05 * (i % 2) + .06 * abs(a), .150, .050, sweep=-.03)
    for i, a in enumerate(np.linspace(-.92, .92, 6)): drape(s, 180 - a * 84, 66, a, .205, -.62 - .055 * ((i + 1) % 2) + .08 * abs(a), .205, .052, sweep=-.055, kick=.02 + .04 * (i % 2))
    for i, a in enumerate((-.90, -.52, -.14, .24, .60, .95)): drape(s, 180 - a * 100, 38, a, .185, (-.56, -.68, -.77, -.69, -.58, -.46)[i], .250, (.050, .056, .060, .054, .056, .046)[i], sweep=-.085, kick=(.07, .02, .04, .03, .07, .10)[i], rings=15)
    # the waves: broad clumps that roll up from the hairline and break backwards, highest left of the middle
    for az, pol, f, L, w, l in [(-58, 60, (-.60, .70, -.30), .200, .038, .55), (-38, 56, (-.55, 1, -.20), .225, .042, .70), (-17, 53, (-.32, 1, .00), .250, .046, .80), (4, 52, (.10, 1, .05), .275, .048, .86), (24, 54, (.42, 1, .00), .300, .048, .88), (44, 57, (.70, .85, -.20), .235, .042, .70), (62, 61, (.75, .55, -.30), .195, .038, .55)]:
        s.clump((az, pol), f, L, w, l, (-.05, .02, -.62), .22, .62, 1.03, .90, 1.7, 13, flick=(az * .003, .05, -.25))
    for az, pol, L, w in [(-70, 30, .215, .050), (-24, 24, .235, .054), (26, 22, .245, .056), (72, 30, .215, .050), (0, 6, .215, .054)]:
        a = math.radians(az); s.clump((az, pol), (math.sin(a) * .45, .75, -.75), L, w, .50, (0, -.08, -.30), .45, .50, 1.04, .90, 2.0, 12, flick=(math.sin(a) * .15, .12, -.15))
    hairline(s, [(-50, 63), (-38, 57), (-27, 62), (-15, 54), (-4, 59), (8, 53), (19, 60), (31, 55), (43, 62), (54, 63)], .110, .021)
    # two thin forelocks fall back over the brow, the longer one on the left
    s.clump((16, 50), (.25, .55, 1), .165, .017, .62, (.10, -.85, -.10), .7, .45, 1.03, .92, 1.8, 12); s.clump((-9, 50), (-.30, .50, 1), .120, .013, .60, (-.10, -.85, -.10), .7, .45, 1.03, .92, 1.8, 11)
    # temples: one long lock in front of each ear down to the jaw, a shorter one behind it
    for sd in (1, -1):
        s.clump((sd * 66, 72), (sd * .25, -.75, .35), .170 + .015 * sd, .022, .22, (0, 0, -.05), .6, .42, 1.06, .93, 2.4, 11, flick=(sd * .22, .05, .10)); s.clump((sd * 84, 78), (sd * .35, -1, -.10), .150, .024, .15, gravity=.5, clear=1.06, flick=(sd * .20, .05, 0))
        s.clump((sd * 78, 52), (sd * .8, .15, -.8), .190, .046, .40, (0, -.15, -.2), .5, .5, 1.05, .9, 2.0, 11, flick=(sd * .18, .10, 0))
    return s.done()

def pelt():
    """Super Saiyar 4: an animal's coat rather than a haircut: short tiers of pointed locks laid back from a widow's peak, two
    long tufts swept back from the temples like horns, whiskers down to the jaw and a ruff that ends between the shoulders."""
    s = Style(44); s.cap([(0, 57), (12, 52), (26, 47), (36, 50), (52, 62), (68, 96), (84, 104), (100, 88), (125, 118), (180, 132)])
    for i, a in enumerate(np.linspace(-1, 1, 7)): drape(s, 180 - a * 78, 96, a, .165, -.20 - .05 * (i % 2) + .03 * abs(a), .150, .046, kick=.02, rings=11)
    for i, a in enumerate(np.linspace(-.9, .9, 6)): drape(s, 180 - a * 86, 70, a, .185, -.245 - .055 * ((i + 1) % 2), .195, .050, sweep=a * .05, kick=.06, rings=12)
    for i, a in enumerate((-.66, -.22, .22, .66)): drape(s, 180 - a * 104, 42, a, .150, (-.17, -.235, -.215, -.19)[i], .232, .052, sweep=a * .06, kick=.10, rings=12)
    hairline(s, [(-44, 53), (-34, 48), (-24, 54), (-13, 54), (-5, 62), (4, 60), (13, 55), (24, 53), (33, 48), (44, 54)], .100, .021)
    # the crown in tiers, every lock lying back over the next
    for az, pol, L, w in [(0, 52, .150, .036), (-20, 47, .165, .040), (20, 47, .165, .040), (-42, 46, .160, .040), (42, 46, .160, .040)]:
        a = math.radians(az); s.clump((az, pol), (math.sin(a) * .5, .65, -.55), L, w, .42, (0, -.05, -.35), .30, .5, 1.03, .90, 2.0, 11, flick=(0, .16, -.1))
    for az, pol, L, w in [(-58, 26, .190, .046), (-12, 22, .200, .048), (28, 20, .195, .048), (70, 28, .185, .046), (150, 12, .180, .046), (-130, 18, .180, .046)]:
        a = math.radians(az); s.clump((az, pol), (math.sin(a) * .5, .45, -.9), L, w, .42, (0, -.05, -.15), .35, .5, 1.03, .90, 1.9, 11, flick=(math.sin(a) * .1, .20, 0))
    for sd in (1, -1):
        # the horns: one long tuft over each temple with a smaller one under it
        s.clump((sd * 62, 52), (sd * .62, .42, -.75), .290 + .02 * sd, .046, .50, (0, .04, -.22), .0, .55, 1.04, .88, 1.6, 13, cone=True, flick=(sd * .06, .14, 0)); s.clump((sd * 78, 64), (sd * .8, .10, -.55), .215, .040, .55, (0, .04, -.25), .0, .5, 1.04, .88, 1.6, 12, cone=True, flick=(0, .16, 0))
        # whiskers: three locks from the temple along the jaw
        for az, pol, L, w, y in [(70, 84, .125, .022, -.9), (80, 92, .135, .025, -.8), (92, 96, .140, .027, -.6)]: s.clump((sd * az, pol), (sd * .30, y, .10), L, w, .26, (sd * .05, 0, -.10), .2, .45, 1.05, .92, 2.0, 10, flick=(sd * .22, .04, -.06))
    return s.done()

MAKERS = {"short": short, "ponytail": ponytail, "long": long, "ridge": ridge, "ridge_up": lambda: ridge(1.0), "comet": comet, "comet_up": lambda: comet(1.0), "surge": surge, "pelt": pelt}
only = next((a[7:].split(",") for a in sys.argv if a.startswith("--only=")), MAKERS)   # --only=surge,pelt: just these
out_ = {k: MAKERS[k]() for k in only}
json.dump(out_, open(f"{WORK}/hair.json", "w"))
print({k: (v["clumps"], len(v["tri"]) // 3) for k, v in out_.items()})
