"""The Frost race's own bodies for player fighters (task J8), original designs: horns, shells, arm guards and tails of four stages.
  first   slight: a keeled shell cap, two short ringed horns lying back along the skull, single shoulder scutes, a banded tail
  second  massive: a brow visor, ram horns that curl round the cheeks, a ruff of nape scutes, stacked pauldrons, a mace tail
  third   lean: a low mask and a raised fan of blades with skin between them, cheek blades, fins on shoulders, arms and tail
  final   bare and smooth: one thin streamlined shell with swept ear fins, a plain tail

  1. godot --headless --path godot -s res://tools_bake_outfits.gd -- --dump=<work>
  2. blender -b --factory-startup -t 6 -P tools/blender/char_frost.py -- <work>
  3. godot --headless --path godot -s res://tools_bake_frost.gd -- --bake=<work>      (writes godot/assets/characters/frost)

Everything is laid out in the mannequin's rest space (metres, +Y up, +Z front, T-pose), where men and women share one head, and
then carried onto each body; the game shapes it with BodySculpt like the body itself. Per vertex: UV = (way along the part 0..1,
metres to its edge), UV2 = (palette slot, number of growth rings), colour R = occlusion.
"""
import sys, json, math, os
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

WORK = sys.argv[sys.argv.index("--") + 1]
SHELL, RIM, HORN, TIP, SKIN, DARK = range(6)          # palette slots (FrostBody.palette)
A = lambda *x: np.array(x, float)
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def tent(x, c, w): return np.clip(1 - np.abs(x - c) / w, 0, 1)
def lut(pts): xs, ys = zip(*pts); return lambda x: np.interp(x, xs, ys)
def curve(pts, n):
    """Catmull-Rom through the points, n samples evenly spaced along it."""
    p = np.array(pts, float); p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); o = []
    for i in range(1, len(p) - 2):
        t = np.linspace(0, 1, 24, endpoint=False)[:, None]
        o.append(.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2 + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    o = np.vstack(o + [p[-2:-1]]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]
    return np.stack([np.interp(np.linspace(0, s[-1], n), s, o[:, k]) for k in range(3)], 1)

class Body:
    """One body of the game in rest space: where its surface is, and how far that is from its real place."""
    def __init__(s, kind):
        d = json.load(open(f"{WORK}/{kind}.json")); s.v = np.array(d["v"]).reshape(-1, 3); s.r = np.array(d["rest"]).reshape(-1, 4)[:, :3]
        s.t = np.array(d["tri"]).reshape(-1, 3); s.bvh = BVHTree.FromPolygons([Vector(p) for p in s.r], s.t.tolist()); s.move = s.v - s.r
        # the skull without its ears: radius by direction, holes and ears smoothed away
        s.az, s.pol = np.linspace(-180, 180, 73), np.linspace(0, 150, 51); R = np.array([[s.ray(C, sph(a, p)) for p in s.pol] for a in s.az])
        k = np.array([1, 2, 3, 2, 1]) / 9.
        for _ in range(3):
            Q = np.vstack([R[-3:-1], R, R[1:3]]); Q = sum(w * Q[i:i + len(R)] for i, w in enumerate(k)); Q = np.pad(Q, ((0, 0), (2, 2)), "edge"); R = sum(w * Q[:, i:i + len(s.pol)] for i, w in enumerate(k))
        s.R = R
    def ray(s, o, d):
        """Distance from o along d to the outermost skin within reach."""
        p, far, at = Vector(o), 0.0, 0.0
        for _ in range(6):
            h = s.bvh.ray_cast(p, Vector(d), .30 - at)
            if h[0] is None: break
            at += h[3] + 1e-4; far = at; p = Vector(o) + Vector(d) * at
        return far
    def skull(s, az, pol):
        a = (np.clip(az, -180, 180) + 180) / 5; p = np.clip(pol, 0, 149.9) / 3; i, j = np.minimum(a.astype(int), 71), p.astype(int); f, g = a - i, p - j
        return s.R[i, j] * (1 - f) * (1 - g) + s.R[i + 1, j] * f * (1 - g) + s.R[i, j + 1] * (1 - f) * g + s.R[i + 1, j + 1] * f * g
    def head(s, az, pol, off):
        az, pol, off = np.broadcast_arrays(np.asarray(az, float), np.asarray(pol, float), np.asarray(off, float)); return C + np.stack([sph(a, p) for a, p in zip(az.ravel(), pol.ravel())]).reshape(az.shape + (3,)) * (s.skull(az, pol) + off)[..., None]
    def arm(s, x, phi, off, side):
        """On the arm: x out from the spine, phi round its axis (0 up / outside, 90 front)."""
        q = math.radians(phi); d = A(0, math.cos(q), math.sin(q)); return A(side * x, 1.44, -.065) + d * (s.ray(A(side * x, 1.44, -.065), d) + off)
    def shift(s, p):
        """How this body's surface nearest to p is moved from rest space."""
        loc, _, f, _ = s.bvh.find_nearest(Vector(p)); w = np.array([1 / (np.linalg.norm(s.r[k] - A(*loc)) + 1e-5) for k in s.t[f]]); return (s.move[s.t[f]] * w[:, None]).sum(0) / w.sum()

C = A(0, 1.690, -.005)
def sph(az, pol): a, p = math.radians(az), math.radians(pol); return A(math.sin(p) * math.sin(a), math.cos(p), math.sin(p) * math.cos(a))

class Mesh:
    def __init__(s, body, bone="DEF-head"): s.b, s.bone, s.parts = body, bone, []   # bone: of parts that name none
    def grid(s, P, uv, slot, bone, rings=0, root=None, closed=False, crease=35, flip=False):
        """Points [rows][cols]; root = a rest point: the part is stiff and moves with it, else it follows the skin under it."""
        r, c = P.shape[:2]; idx = np.arange(r * c).reshape(r, c); t = []
        for i in range(r - 1):
            for j in range(c if closed else c - 1):
                a, b, d, e = idx[i, j], idx[i, (j + 1) % c], idx[i + 1, j], idx[i + 1, (j + 1) % c]; t += [[a, b, e], [a, e, d]]
        v = P.reshape(-1, 3); t = np.array(t); t = t[:, ::-1] if flip else t
        slot = np.broadcast_to(np.asarray(slot, float).reshape(-1, 1) if np.ndim(slot) == 1 else slot, (r, c)).ravel()
        s.parts.append([v, t, np.asarray(uv, float).reshape(-1, 2), slot, bone or s.bone, rings, root, crease]); return s
    def cap(s, edge, thick, bone="DEF-head", cols=60, rows=12, slot=SHELL, bulge=0.0, rings=0):
        """A shell over the skull down to pol = edge(|az|) degrees; thick(az, t) metres, a real edge turned in to the skin."""
        az = np.linspace(-180, 180, cols + 1)[:-1]; t = np.r_[np.linspace(0, 1, rows) ** .85, 1.0]; E = edge(np.abs(az)); P, uv = [], []
        for k, q in enumerate(t):
            last = k == rows; off = np.array([thick(a, q) + .031 * ss(0, .7, tent(abs(a), 97, 46)) * ss(0, .7, tent(edge(abs(a)) * q, 104, 32)) for a in az]) if not last else np.full(cols, -.006)
            P.append(s.b.head(az, E * q, off)); uv.append(np.stack([np.full(cols, q), np.full(cols, 0 if last else 0)], 1))
        P = np.array(P); uv = np.array(uv); d = np.cumsum(np.linalg.norm(np.diff(P[::-1], axis=0), axis=2), axis=0)[::-1]; uv[:-1, :, 1] = d - d[-1]; uv[-1, :, 1] = -1
        return s.grid(P, uv, slot, bone, rings, closed=True, crease=30)
    def horn(s, pts, r, slot=HORN, bone=None, root=None, n=18, sides=10, flat=1.0, keel=.0, ring=0.0, rings=0, up=(0, 1, 0), tip=TIP, tipat=.72, power=1.0, follow=False):
        """A tapered sweep: flat squashes it to a blade, keel sharpens its leading edge, ring cuts growth steps."""
        p = curve(pts, n); tg = unit(np.gradient(p, axis=0)); u = unit(A(*up)); P, uv = [], []
        rad = r if callable(r) else (lambda q: r * (1 - q ** (1.6 * power)) ** .8)
        for i in range(n):
            q = i / (n - 1); u = unit(u - tg[i] * (u @ tg[i])); w = np.cross(tg[i], u); k = rad(q) * (1 + ring * ((1 - (q * rings) % 1) - .5) if rings else 1) + .0006
            row = []
            for j in range(sides):
                a = 2 * math.pi * j / sides; x, y = math.cos(a), math.sin(a); m = 1 + keel * max(0, x) ** 6; row.append(p[i] + u * x * k * m + w * y * k * flat)
            P.append(row); uv.append([[q, .05]] * sides)
        slots = np.where(np.linspace(0, 1, n) > tipat, tip, slot)
        return s.grid(np.array(P), np.array(uv), slots, bone, rings, None if follow else (A(*root) if root is not None else p[0]), closed=True, crease=50, flip=True)
    def blade(s, pts, width, thick, slot=SHELL, bone=None, root=None, n=12, up=(0, 1, 0), lead=.5, rings=0):
        """A flat pointed plate along a curve: width(q) across `up`, sharp on both edges, a raised spine at `lead`."""
        p = curve(pts, n); tg = unit(np.gradient(p, axis=0)); u = unit(A(*up)); P, uv = [], []
        for i in range(n):
            q = i / (n - 1); u = unit(u - tg[i] * (u @ tg[i])); w = np.cross(tg[i], u); W = width(q) + .0006; h = thick * min(1, W / .012); a, b = p[i] + u * W * (1 - lead) * 2 * .5, p[i] - u * W * lead
            m = p[i]; P.append([a, m + w * h, b, m - w * h]); uv.append([[q, 0], [q, W * .5], [q, 0], [q, W * .5]])
        P = np.array(P); uv = np.array(uv); R = p[0] if root is None else A(*root)
        return s.grid(P, uv, slot, bone, rings, R, closed=True, crease=18, flip=True)
    def scute(s, place, h, keel, bone, slot=SHELL, rows=9, cols=9, shape=None, rings=0, edge=-.004, root=None):
        """A shield-shaped plate: place(x -1..1, t 0..1, off) puts it on the body; round at t 0, pointed at t 1."""
        f = shape or lut([(0, .55), (.12, .86), (.35, 1), (.6, .88), (.82, .52), (1, .02)]); P, uv = [], []
        for t in np.linspace(0, 1, rows):
            row = [place(f(t) * x, t, h * (1 - .55 * abs(x) ** 2.4) * (.72 + .28 * math.sin(math.pi * min(1, t * 1.1))) + keel * max(0, 1 - abs(x) * 2.2) * (1 - .3 * t)) for x in np.linspace(-1, 1, cols)]; P.append(row); uv.append([[t, 1]] * cols)
        P = np.array(P); uv = np.array(uv); c = np.abs(np.linspace(-1, 1, cols)); half = np.linalg.norm(P[:, 0] - P[:, -1], axis=1) / 2; L = np.linalg.norm(P[0, cols // 2] - P[-1, cols // 2])
        uv[..., 1] = np.minimum((1 - c)[None] * half[:, None], np.minimum(np.linspace(0, 1, rows), 1 - np.linspace(0, 1, rows))[:, None] * L)
        s.grid(P, uv, slot, bone, rings, root, crease=30)
        ring = [(0, j) for j in range(cols)] + [(i, cols - 1) for i in range(1, rows)] + [(rows - 1, j) for j in range(cols - 2, -1, -1)] + [(i, 0) for i in range(rows - 2, 0, -1)]   # the edge goes down into the skin
        top = np.array([P[i, j] for i, j in ring]); q = np.linspace(0, 1, rows); x = np.linspace(-1, 1, cols); low = np.array([place(f(q[i]) * x[j] * .97, q[i], edge) for i, j in ring])
        return s.grid(np.array([top, low]), np.tile([[.5, 0]], (2, len(ring), 1)), slot, bone, 0, root, closed=True)
    def both(s, f):
        for sd, L in ((1, "L"), (-1, "R")): f(sd, L)
        return s
    def done(s):
        """Welds, splits hard edges, adds occlusion and carries everything onto the body."""
        V, N, UV, SL, B, T, REST = [], [], [], [], [], [], []; base = 0
        for v, t, uv, slot, bone, rings, root, crease in s.parts:
            e1, e2 = v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]; fn = np.cross(e1, e2); ok = np.linalg.norm(fn, axis=1) > 1e-10; t, fn = t[ok], fn[ok]
            # the game's winding is clockwise: faces look out of the part (away from its middle line / the skin)
            keys = np.unique(np.round(v, 5), axis=0, return_inverse=True)[1].ravel(); ring = {}
            for f, tri in enumerate(t):
                for k in tri: ring.setdefault(keys[k], []).append(f)
            un = unit(fn); lim = math.cos(math.radians(crease)); made = {}
            vo, no, uo, so, to = [], [], [], [], []
            for f, tri in enumerate(t):
                c = []
                for k in tri:
                    near = [g for g in ring[keys[k]] if un[g] @ un[f] > lim]; n = unit(fn[near].sum(0)); key = (k, tuple(np.round(n, 2)))
                    if key not in made: made[key] = len(vo); vo.append(v[k]); no.append(n); uo.append(uv[k]); so.append(slot[t[f]].min() if slot[t[f]].max() != slot[t[f]].min() else slot[k])
                    c.append(made[key])
                to.append(c)
            vo = np.array(vo); mv = np.array([s.b.shift(p) for p in vo]) if root is None else np.tile(s.b.shift(root), (len(vo), 1))
            V.append(vo); REST.append(vo if root is None else np.tile(root, (len(vo), 1))); N.append(np.array(no)); UV.append(np.array(uo)); SL.append(np.column_stack([so, np.full(len(vo), rings)])); B += [bone] * len(vo); T.append(np.array(to) + base); base += len(vo)
            s.parts[len(V) - 1].append(mv)
        v, n, t = np.vstack(V), np.vstack(N), np.vstack(T); mv = np.vstack([p[-1] for p in s.parts])
        bvh = BVHTree.FromPolygons([Vector(p) for p in np.vstack([v, s.b.r])], t.tolist() + (s.b.t + len(v)).tolist()); g = np.random.default_rng(1).normal(size=(36, 3)); g = unit(g); occ = []
        for p, m in zip(v, n): d = g * np.where(g @ m < 0, -1, 1)[:, None] + A(0, .25, 0) + m * .2; occ.append(1 - sum(bvh.ray_cast(Vector(p + m * .003), Vector(unit(x)), .05)[0] is not None for x in d) / 36)
        names = sorted(set(B)); r = lambda x, k=5: np.round(x, k).ravel().tolist()
        return {"v": r(v + mv), "rest": r(np.vstack(REST)), "n": r(n, 4), "uv": r(np.vstack(UV)), "uv2": r(np.vstack(SL), 2), "occ": r(np.array(occ), 3), "tri": t.ravel().tolist(), "names": names, "bone": [names.index(x) for x in B]}

# ------------------------------------------------------------------------------------------------ parts shared by the stages
def shoulder(m, sd, L, x0, x1, half, h, keel, turn=0.0, rings=0, tilt=0.0):
    """A scute over the deltoid, its point down the arm."""
    m.scute(lambda x, t, off: m.b.arm(x0 + (x1 - x0) * t + tilt * x * x, turn + x * half, off, sd), h, keel, "DEF-upper_arm." + L, rings=rings)
def forearm(m, sd, L, x0, x1, half, h, keel, turn=-12, rings=0):
    """A guard along the outside of the forearm, its point towards the elbow."""
    m.scute(lambda x, t, off: m.b.arm(x1 + (x0 - x1) * t, turn + x * half, off, sd), h, keel, "DEF-forearm." + L, rings=rings)
TAIL = [(0, .92, -.09), (0, .80, -.20), (.01, .56, -.33), (.04, .33, -.44), (.10, .18, -.60), (.18, .17, -.79), (.23, .29, -.93), (.22, .42, -.97)]
def tail(m, r, n=40, bands=12, step=.10, plates=SHELL, pts=TAIL, belly=.55):
    """Banded: every band a little wider at its front edge; the upper side is shell, the underside skin."""
    p = curve(pts, n * 2); tg = unit(np.gradient(p, axis=0)); u = A(0, 0, -1); P, uv, sl = [], [], []; sides = 12
    for i in range(n * 2):
        q = i / (n * 2 - 1); u = unit(u - tg[i] * (u @ tg[i])); w = np.cross(tg[i], u); k = r(q) * (1 + step * (.5 - (q * bands) % 1)); row = []
        for j in range(sides): a = 2 * math.pi * j / sides; row.append(p[i] + (u * math.cos(a) * 1.05 + w * math.sin(a)) * k)
        P.append(row); uv.append([[q, .05]] * sides); sl.append([plates if math.cos(2 * math.pi * j / sides) > belly - .02 else SKIN for j in range(sides)])
    m.grid(np.array(P), np.array(uv), np.array(sl, float), "DEF-hips", 0, A(0, .92, -.09), closed=True, crease=32, flip=True)
    return p, tg
def dorsal(p, q):
    """A point on the tail's upper side and its frame (along, out)."""
    i = int(q * (len(p) - 1)); t = unit(np.gradient(p, axis=0)[i]); u = A(0, 0, -1)
    for k in range(i + 1): g = unit(np.gradient(p, axis=0)[k]); u = unit(u - g * (u @ g))
    return p[i], t, u
ROOT = A(0, .92, -.09)

# ------------------------------------------------------------------------------------------------ the four stages
def first(b):
    H = Mesh(b)
    H.cap(lut([(0, 47), (12, 54), (30, 55), (46, 60), (60, 80), (68, 112), (78, 128), (100, 128), (118, 116), (150, 128), (180, 149)]),
          lambda a, t: .007 + .004 * ss(.0, .5, t) + (.0075 * tent(abs(a), 0, 13) + .006 * tent(abs(a), 180, 16)) * ss(0, .25, t) * (1 - .4 * t) + .0055 * tent(abs(a), 44, 12) * ss(.15, .5, t), rows=14, cols=72, rings=3)
    def horns(s, L):
        o = b.head(s * 47, 38, .004); H.horn([o, o + A(s * .022, .030, -.010), o + A(s * .050, .050, -.055), o + A(s * .066, .050, -.115), o + A(s * .064, .072, -.160)], .0215, root=o, ring=.13, rings=7, keel=.22, tipat=.66, up=(0, 1, .2))
        q = b.head(s * 20, 41, .008); H.horn([q, q + A(s * .004, .012, .003), q + A(s * .006, .022, -.006)], .0095, root=q, n=6, sides=7, tipat=2)
    H.both(horns)
    S = Mesh(b); S.both(lambda s, L: shoulder(S, s, L, .165, .315, 62, .015, .008, -4, 4))
    F = Mesh(b); F.both(lambda s, L: forearm(F, s, L, .475, .655, 62, .010, .007, -12, 4))
    T = Mesh(b, "DEF-hips"); p, _ = tail(T, lut([(0, .060), (.12, .052), (.5, .034), (.85, .022), (1, .010)]), bands=13)
    o, t, u = dorsal(p, .93); T.blade([o, o + t * .06, o + t * .15], lut([(0, .012), (.35, .046), (1, 0)]), .010, root=ROOT, up=u, slot=HORN)
    return H, S, F, T

def second(b):
    H = Mesh(b)
    H.cap(lut([(0, 57), (16, 56), (40, 60), (54, 74), (62, 104), (70, 124), (84, 132), (100, 130), (122, 118), (180, 142)]),
          lambda a, t: .013 + .010 * tent(abs(a), 0, 24) * ss(0, .3, t) + .016 * ss(.62, .93, t) * (1 - ss(38, 62, abs(a))) + .006 * tent(abs(a), 62, 14) * ss(.4, .8, t) + .006 * tent(abs(a), 180, 20), rows=15, cols=72, rings=4)
    def horns(s, L):
        o = b.head(s * 62, 47, -.006)   # out of the temples, up and back, round behind the ear and forward past the jaw
        H.horn([o, o + A(s * .045, .040, -.012), o + A(s * .092, .038, -.070), o + A(s * .112, -.040, -.118), o + A(s * .116, -.128, -.078), o + A(s * .118, -.150, .012), o + A(s * .134, -.112, .078), o + A(s * .156, -.058, .096)],
               lambda q: .044 * (1 - .28 * q) * (1 - q ** 5) ** .7, root=o, n=40, sides=12, ring=.15, rings=15, keel=.16, tipat=.80, up=(s * .4, 1, 0))
        q = b.head(s * 17, 30, .018); H.horn([q, q + A(s * .004, .020, .004), q + A(s * .008, .040, -.008)], .015, root=q, n=7, sides=7, tipat=.6)
    H.both(horns)
    for k, (az, w, pol, L) in enumerate(((180, 24, 98, 38), (150, 20, 100, 34), (-150, 20, 100, 34))):
        H.scute(lambda x, t, off, az=az, w=w, pol=pol, L=L: b.head((az + x * w + 180) % 360 - 180, pol + L * t, off + .016 + .030 * t * t), .008, .006, "DEF-head", rows=7, cols=7, rings=3)
    S = Mesh(b)
    def pads(s, L):
        shoulder(S, s, L, .235, .385, 74, .020, .008, -4, 3); shoulder(S, s, L, .185, .330, 80, .034, .010, -4, 3); shoulder(S, s, L, .135, .270, 76, .050, .012, -6, 3)
        for x, h, l in ((.175, .052, .075), (.235, .046, .055)): o = b.arm(x, -6, h - .006, s); S.horn([o, o + A(s * .012, l * .5, -.004), o + A(s * .034, l, -.012)], .020, bone="DEF-upper_arm." + L, root=o, n=8, sides=8, tipat=.55)
    S.both(pads)
    F = Mesh(b)
    def arms(s, L):
        forearm(F, s, L, .445, .690, 84, .019, .009, -10, 4)
        for x, l in ((.650, .038), (.590, .046), (.530, .038)): o = b.arm(x, -16, .018, s); F.horn([o, o + A(-s * .010, l * .6, -.004), o + A(-s * .030, l, -.008)], .015, bone="DEF-forearm." + L, root=o, n=7, sides=7, tipat=.5)
    F.both(arms)
    T = Mesh(b, "DEF-hips"); p, _ = tail(T, lut([(0, .088), (.12, .078), (.5, .056), (.85, .042), (1, .038)]), bands=10, step=.16)
    for q in (.16, .27, .38, .49, .60, .71, .82):
        o, t, u = dorsal(p, q); r = lut([(0, .080), (.5, .054), (1, .036)])(q); o = o + u * (r - .008); T.horn([o, o + u * .030 + t * .008, o + u * .056 + t * .030], .020 - .006 * q, root=ROOT, n=7, sides=7, tipat=.55, up=t)
    o, t, u = dorsal(p, 1.0); w = np.cross(t, u); ball = [[o + t * .012 + (t * -math.cos(a) * 1.1 + (u * math.cos(c) + w * math.sin(c)) * math.sin(a)) * .068 for c in np.linspace(0, 2 * math.pi, 15)[:-1]] for a in np.linspace(0.02, math.pi - .02, 9)]
    T.grid(np.array(ball), np.array([[[i / 8, .05]] * 14 for i in range(9)]), SHELL, "DEF-hips", 0, ROOT, closed=True, crease=40, flip=True)
    for a in range(6):
        d = unit(u * math.cos(a * math.pi / 3) + w * math.sin(a * math.pi / 3) + t * (.35 if a % 2 else -.1)); c = o + t * .012 + d * .058; T.horn([c, c + d * .028, c + d * .058], .018, root=ROOT, n=6, sides=7, tipat=.5, up=t)
    return H, S, F, T

def third(b):
    H = Mesh(b)
    H.cap(lut([(0, 62), (10, 53), (26, 50), (44, 58), (58, 84), (66, 114), (76, 127), (100, 127), (122, 112), (150, 120), (180, 140)]),
          lambda a, t: .0095 + .010 * tent(abs(a), 0, 9) * ss(.1, .6, t) + .007 * tent(abs(a), 52, 10) * ss(.3, .8, t) + .005 * tent(abs(a), 180, 14), rows=14, cols=72)
    # the fan: nine blades out of the crown in one sheet that leans back, skin stretched between them
    fan = [(0, .250), (21, .232), (42, .196), (62, .152), (80, .104)]; roots, tips = [], []
    for a, L in [(-x, l) for x, l in fan[:0:-1]] + fan:
        q = math.radians(a); d = unit(A(math.sin(q), math.cos(q) * .92, -.60 - .10 * abs(math.sin(q)))); o = b.head(math.copysign(98, a), 1 + .82 * abs(a), -.012)
        back = A(0, .35, -1); mid = o + d * L * .5 + back * L * .03; end = o + d * L + back * L * .16; roots.append(o); tips.append((mid, end))
        H.blade([o, mid, end], lut([(0, .009), (.14, .020), (.4, .018), (.75, .011), (1, 0)]), .0085, slot=HORN, root=A(0, 1.79, -.02), n=12, up=np.cross(d, A(0, .3, 1)), rings=0)
    for i in range(len(roots) - 1):
        a, b_ = curve([roots[i], *tips[i]], 9)[:8], curve([roots[i + 1], *tips[i + 1]], 9)[:8]; P = []
        for k in range(7):
            q = k / 6; cut = 1 - .40 * math.sin(math.pi * .5); P.append([a[0] * 0 + (lambda w, z: np.array([np.interp(z * 7, range(8), (a * (1 - w) + b_ * w)[:, c]) for c in range(3)]) + A(0, 0, -.006) * math.sin(math.pi * w))(w, q * (.90 - .34 * math.sin(math.pi * w))) for w in np.linspace(0, 1, 7)])
        P = np.array(P); uv = np.array([[[k / 6, .05]] * 7 for k in range(7)]); H.grid(P, uv, DARK, "DEF-head", 0, A(0, 1.79, -.02), flip=False); H.grid(P - A(0, 0, .0015), uv, DARK, "DEF-head", 0, A(0, 1.79, -.02), flip=True)
    def cheeks(s, L):
        o = b.head(s * 68, 112, .004); H.blade([o, o + A(s * .030, .004, -.055), o + A(s * .060, .034, -.150)], lut([(0, .020), (.3, .024), (1, 0)]), .008, root=o, up=(0, 1, .1), n=10)
        o = b.head(s * 84, 92, .004); H.blade([o, o + A(s * .030, .014, -.045), o + A(s * .056, .046, -.115)], lut([(0, .015), (.3, .018), (1, 0)]), .007, root=o, up=(0, 1, .1), n=9)
    H.both(cheeks)
    S = Mesh(b)
    def pads(s, L):
        shoulder(S, s, L, .160, .330, 58, .014, .010, -4, 0)
        for x, l, k in ((.185, .150, .030), (.245, .105, .024)): o = b.arm(x, -8, .012, s); S.blade([o, o + A(s * .030, l * .55, -.018), o + A(s * .090, l, -.060)], lut([(0, k), (.35, k * 1.05), (1, 0)]), .009, bone="DEF-upper_arm." + L, root=o, up=(s * .6, -.2, .9), n=10, slot=HORN)
    S.both(pads)
    F = Mesh(b)
    def arms(s, L):
        forearm(F, s, L, .455, .690, 56, .011, .009, -10, 0); o = b.arm(.640, -14, .006, s)
        F.blade([o, o + A(-s * .060, .050, -.010), o + A(-s * .170, .078, -.020), o + A(-s * .235, .074, -.022)], lut([(0, .010), (.25, .036), (.6, .026), (1, 0)]), .008, bone="DEF-forearm." + L, root=o, up=(0, 1, 0), n=12, slot=HORN)
    F.both(arms)
    T = Mesh(b, "DEF-hips"); p, _ = tail(T, lut([(0, .056), (.12, .046), (.5, .029), (.85, .018), (1, .010)]), bands=16, step=.08)
    for q, l in ((.10, .060), (.20, .078), (.30, .084), (.40, .080), (.50, .070), (.60, .058), (.70, .046)):
        o, t, u = dorsal(p, q); T.blade([o + u * .012, o + u * l * .7 + t * l * .35, o + u * l + t * l * 1.1], lut([(0, .030), (.4, .020), (1, 0)]), .006, root=ROOT, up=t, n=7, slot=HORN)
    o, t, u = dorsal(p, .95); w = np.cross(t, u)
    for d in (u, -u): T.blade([o, o + t * .07 + d * .050, o + t * .03 + d * .105], lut([(0, .020), (.4, .020), (1, 0)]), .007, root=ROOT, up=t, n=8, slot=HORN)
    T.blade([o, o + t * .08, o + t * .20], lut([(0, .012), (.35, .026), (1, 0)]), .009, root=ROOT, up=u, slot=HORN)
    return H, S, F, T

def final(b):
    H = Mesh(b)
    H.cap(lut([(0, 36), (26, 31), (46, 40), (60, 74), (74, 118), (84, 127), (100, 126), (120, 108), (150, 114), (180, 132)]),
          lambda a, t: .0055 + .009 * tent(abs(a), 0, 12) * ss(.1, .5, t) + .085 * ss(100, 180, abs(a)) ** 1.3 * math.sin(math.pi * min(1, t * 1.05) ** 1.5) ** 2, rows=14, cols=72, rings=2)
    def fins(s, L):
        o = b.head(s * 84, 92, .006); H.blade([o, o + A(s * .020, .020, -.075), o + A(s * .026, .074, -.205)], lut([(0, .010), (.15, .026), (.35, .027), (1, 0)]), .009, root=o, up=(0, 1, .3), n=10)
    H.both(fins)
    S = Mesh(b); S.both(lambda s, L: shoulder(S, s, L, .170, .300, 56, .012, .0, -4))
    F = Mesh(b); F.both(lambda s, L: forearm(F, s, L, .480, .670, 46, .007, .003, -12))
    T = Mesh(b, "DEF-hips"); tail(T, lut([(0, .060), (.12, .050), (.5, .034), (.85, .020), (1, .004)]), bands=1, step=0, belly=.80)
    return H, S, F, T

if __name__ == "__main__":
    out = {}
    only = [a[7:] for a in sys.argv if a.startswith("--only=")]
    for kind in ("hero_male", "hero_female"):
        b = Body(kind)
        for f in (first, second, third, final):
            if only and f.__name__ not in only: continue
            for name, m in zip(("head", "shoulder", "forearm", "tail"), f(b)):
                d = m.done(); out[f"{f.__name__}_{kind}_{name}"] = d; print(f.__name__, kind, name, len(d["tri"]) // 3, "tris", len(d["v"]) // 3, "verts", flush=True)
    json.dump(out, open(WORK + "/frost.json", "w"))
