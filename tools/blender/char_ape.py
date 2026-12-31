"""The Great Ape (task GC): one sculpted body with a separate head and jaw, covered in layered fur locks.
  blender -b --factory-startup -t 5 -P tools/blender/char_ape.py -- <work>   then tools_bake_outfits.gd --ape=<work>
Shapes are blended distance fields, so muscles run into each other without seams. The skeleton is ApeBody.BONES (read from
ape_body.gd). Vertex data for ape.gdshader: UV = rest x, y; UV2 = rest z, kind (0 body, 1 lock, 2 eye, 3 tooth/claw, 4 mouth);
colour R = signed bare-skin field (0.5 = edge), G = mane tone, B = occlusion, A = signed face-paint field.
"""
import sys, json, re, os
import numpy as np, bpy, openvdb
from mathutils import Vector
from mathutils.bvhtree import BVHTree

WORK = sys.argv[sys.argv.index("--") + 1]
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/characters/ape_body.gd")
BONES = [(n, np.array([float(x) for x in v.split(",")])) for n, v in re.findall(r'\["([\w.]+)", "[\w.]*", Vector3\(([^)]+)\)\]', open(SRC).read())]
ID = {n: i for i, (n, _) in enumerate(BONES)}; POS = dict(BONES)
rng = np.random.default_rng(7)
A = lambda *x: np.array(x, float)
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------------------------------------- distance fields
class Field:
    def __init__(s): s.p = []
    def cone(s, a, b, r0, r1, bone, k=.04, flat=None):
        """Round cone a->b; flat = (axis, factor) squashes the section along an axis."""
        s.p.append(("c", A(*a), A(*b), r0, r1, bone, k, flat)); return s
    def ball(s, c, r, bone, k=.04): s.p.append(("e", A(*c), A(*r), 0, 0, bone, k, None)); return s
    def cut(s, c, r, k=.02): s.p.append(("-", A(*c), A(*r), 0, 0, None, k, None)); return s
    def both(s, f):
        for sd, L in ((1, "L"), (-1, "R")): f(sd, L)
        return s
    @staticmethod
    def one(q, p):
        kind, a, b, r0, r1, _, _, flat = q
        if kind != "c":
            k0 = np.linalg.norm((p - a) / b, axis=-1); k1 = np.linalg.norm((p - a) / (b * b), axis=-1)
            return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
        d = b - a; h = np.clip(((p - a) @ d) / (d @ d), 0, 1); v = p - a - h[..., None] * d
        if flat is not None: ax = unit(A(*flat[0])); v = v + np.outer(v @ ax, ax).reshape(v.shape) * (1 / flat[1] - 1)
        return np.linalg.norm(v, axis=-1) - (r0 + (r1 - r0) * h)
    def __call__(s, p):
        d = None
        for q in s.p:
            e, k = s.one(q, p), q[6]
            if d is None: d = e; continue
            if q[0] == "-": h = np.maximum(k - np.abs(d + e), 0) / k; d = np.maximum(d, -e) + h * h * k * .25
            else: h = np.maximum(k - np.abs(d - e), 0) / k; d = np.minimum(d, e) - h * h * k * .25
        return d
    def grad(s, p, e=.002): return unit(np.stack([s(p + A(*x)) - s(p - A(*x)) for x in ((e, 0, 0), (0, e, 0), (0, 0, e))], -1))
    def weights(s, p):
        W = np.zeros((len(p), len(BONES)))
        for q in s.p:
            if q[5]: W[:, ID[q[5]]] += np.exp(-np.maximum(s.one(q, p), -.05) / .028)
        return W
    def mesh(s, lo, hi, vox, tris):
        ax = [np.arange(l, h, vox) for l, h in zip(lo, hi)]; g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
        d = np.concatenate([s(c.reshape(-1, 3)).reshape(c.shape[:3]) for c in np.array_split(g, 12)]); grid = openvdb.FloatGrid(1.0); grid.copyFromArray(d.astype(np.float32))
        v, t, q = grid.convertToPolygons(isovalue=0.0); me = bpy.data.meshes.new("m"); me.from_pydata((v * vox + A(*lo)).tolist(), [], t.tolist() + q.tolist())
        o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
        m = o.modifiers.new("t", "TRIANGULATE"); m = o.modifiers.new("d", "DECIMATE"); m.ratio = min(1, tris / (len(t) + 2 * len(q)))
        e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); v = np.array([x.co[:] for x in e.vertices]); t = np.array([p.vertices[:] for p in e.polygons])
        for _ in range(3): v = v - s.grad(v) * s(v)[:, None]
        n = s.grad(v); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); bad = (f * n[t].mean(1)).sum(1) < 0; t[bad] = t[bad][:, ::-1]
        return v, n, t

def body():
    F = Field()
    F.cone((-.10, .86, -.02), (.10, .86, -.02), .205, .205, "hips", .06).ball((0, 1.02, -.02), (.285, .20, .215), "spine1", .08).ball((0, 1.17, -.05), (.335, .20, .245), "spine2", .08)
    F.ball((0, 1.38, -.07), (.43, .245, .285), "chest", .09).ball((0, 1.53, -.17), (.34, .17, .22), "chest", .10).cone((0, 1.56, -.04), (0, 1.74, .12), .20, .16, "neck", .08)
    for y, z, r in ((1.17, .150, .085), (1.045, .150, .082), (.935, .135, .075)): F.both(lambda s, L: F.ball((s * .078, y, z), (.085, r * .82, .065), "spine2" if y > 1.1 else "spine1", .018))
    def side(s, L):
        F.ball((s * .165, 1.355, .165), (.185, .135, .095), "chest", .022)                                      # pectoral
        F.ball((s * .30, 1.20, -.06), (.085, .22, .16), "spine2", .05)                                          # lat
        F.ball((s * .27, 1.575, -.09), (.20, .10, .16), "shoulder." + L, .08)                                   # trapezius
        F.ball((s * .475, 1.475, -.02), (.165, .175, .175), "arm." + L, .05)                                    # deltoid
        F.cone((s * .49, 1.42, -.01), (s * .545, 1.10, .03), .125, .100, "arm." + L, .03).ball((s * .515, 1.27, .065), (.09, .13, .08), "arm." + L, .025)
        F.cone((s * .55, 1.06, .03), (s * .572, .86, .055), .110, .138, "forearm." + L, .04).cone((s * .572, .86, .055), (s * .58, .69, .078), .138, .086, "forearm." + L, .04)
        F.ball((s * .582, .595, .088), (.072, .088, .100), "hand." + L, .03)                                    # palm, then a loose fist
        for i in range(4):
            z = .172 - i * .054; r = (.032, .035, .034, .030)[i]
            F.cone((s * .608, .565, z), (s * .612, .488 + .008 * i, z), r, r, "hand." + L, .012).cone((s * .612, .488 + .008 * i, z), (s * .545, .470 + .008 * i, z), r, r * .9, "hand." + L, .010)
        F.cone((s * .545, .600, .165), (s * .522, .520, .185), .036, .030, "hand." + L, .015)
        F.cone((s * .195, .78, -.01), (s * .228, .47, .055), .180, .125, "thigh." + L, .05).ball((s * .235, .62, .11), (.095, .15, .09), "thigh." + L, .03)
        F.cone((s * .23, .42, .065), (s * .232, .30, .02), .112, .118, "shin." + L, .035).cone((s * .232, .30, .02), (s * .23, .10, .005), .118, .078, "shin." + L, .04)
        F.cone((s * .23, .065, -.045), (s * .238, .062, .12), .062, .068, "foot." + L, .03, ((0, 1, 0), .9))
        for i in range(4): x = s * (.178 + .043 * i); F.cone((x, .050, .15), (x + s * .012, .036, .235 - .016 * i), .040 if i == 0 else .032, .032 if i == 0 else .026, "foot." + L, .010)
    F.both(side)
    T = ["tail1", "tail2", "tail3", "tail4", "tail_end"]
    for i in range(4): F.cone(POS[T[i]], POS[T[i + 1]], .062 - .007 * i, .055 - .007 * i, T[i], .03)
    return F

def head():
    F = Field(); F.ball((0, 1.80, .15), (.185, .175, .20), "head").cone((0, 1.71, .24), (0, 1.690, .415), .135, .100, "head", .06, ((0, 1, 0), .80))
    F.both(lambda s, L: F.ball((s * .118, 1.745, .295), (.075, .055, .070), "head", .03))                         # cheekbones
    F.both(lambda s, L: F.cut((s * .083, 1.796, .372), (.056, .034, .048), .02))                                  # eye sockets
    F.both(lambda s, L: F.cone((s * .010, 1.812, .392), (s * .178, 1.862, .276), .040, .036, "head", .02))        # the brow's V
    F.both(lambda s, L: F.cone((s * .052, 1.775, .375), (s * .062, 1.725, .478), .020, .024, "head", .012))       # two ridges down each side of the muzzle
    F.both(lambda s, L: F.cone((s * .098, 1.752, .350), (s * .100, 1.700, .450), .018, .021, "head", .012))
    F.cone((0, 1.80, .365), (0, 1.752, .490), .026, .030, "head", .02).cone((-.034, 1.735, .510), (.034, 1.735, .510), .031, .031, "head", .02)   # nose
    F.both(lambda s, L: F.cut((s * .030, 1.728, .543), (.014, .010, .016), .006))
    F.cut((0, 1.592, .43), (.115, .050, .16), .015)                                                               # roof of the mouth
    F.both(lambda s, L: F.cone((s * .17, 1.80, .10), (s * .285, 1.865, .025), .046, .010, "head", .02, ((0, 0, 1), .55)))   # swept, pointed ears
    return F

def jaw():
    F = Field(); F.both(lambda s, L: F.cone((s * .118, 1.655, .22), (s * .070, 1.592, .43), .050, .052, "jaw", .03)); F.cone((-.045, 1.585, .445), (.045, 1.585, .445), .054, .054, "jaw", .03).ball((0, 1.572, .34), (.10, .040, .13), "jaw", .03)
    F.cut((0, 1.650, .38), (.075, .045, .115), .015); return F

# ------------------------------------------------------------------------------------------------- surface marks
def skin(p, n, part):
    """Signed distance-like field: above 0 = bare skin."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    if part != "body":
        return np.minimum.reduce([(z - .235) * 1.2, .172 - x + .25 * (z - .3), 1.846 + .30 * x - y])
    chest = np.minimum((z - .03) * .9, .285 * np.sqrt(np.clip(1 - ((y - 1.18) / .315) ** 2, 0, 1)) - x)
    chest = np.where(np.abs(y - 1.18) > .315, -.1, chest)
    hand = np.where(x > .42, .655 - y, -1); foot = np.where(y < .4, .088 + .35 * np.clip(z - .04, 0, 1) - y, -1)
    return np.maximum.reduce([chest, hand, foot])
def paint(p):
    """The ridges beside the nose and a stroke under each eye."""
    x = np.abs(p[:, 0]); t = np.clip((p[:, 2] - .35) / .13, 0, 1)
    f = [np.linalg.norm(p - np.column_stack([np.sign(p[:, 0]) * (a + (b - a) * t), c + (d - c) * t, .35 + .13 * t]), axis=1) for a, b, c, d in ((.052, .062, 1.785, 1.725), (.098, .100, 1.752, 1.694))]
    return .023 - np.minimum(*f)
def mane(p):
    """0 fur .. 1 mane: head, shoulders and a saddle down the back."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    return np.maximum(ss(1.44, 1.62, y - .15 * x), ss(-.05, -.20, z) * ss(1.02, 1.25, y) * ss(.38, .20, x))

OUT = {k: [] for k in ("v", "n", "uv2", "c", "w", "t")}; COUNT = 0
def add(v, n, t, w, kind, sk, mn, pt):
    global COUNT
    OUT["v"].append(v); OUT["n"].append(n); OUT["t"].append(np.array(t) + COUNT); OUT["w"].append(w); COUNT += len(v)
    OUT["uv2"].append(np.column_stack([v[:, 2], np.full(len(v), kind)])); f = lambda a: np.broadcast_to(a, len(v))
    OUT["c"].append(np.column_stack([np.clip(.5 + f(sk) * 4, 0, 1), f(mn), np.ones(len(v)), np.clip(.5 + f(pt) * 10, 0, 1)]))
def rigid(n, bone): W = np.zeros((n, len(BONES))); W[:, ID[bone]] = 1; return W

# ------------------------------------------------------------------------------------------------------ fur locks
def lock(p, n, flow, L, w, lift, wt, tone, curl=.35, rings=5):
    """A pointed clump: leaves the coat along `flow`, bends back towards it; a ridge splits it into two flat planes."""
    d = unit(unit(flow - n * (flow @ n)) + n * lift); q = p - n * w * .30 - d * L * .12; h = L * 1.12 / (rings - 1); P = []; o = n
    for i in range(rings):
        t = i / (rings - 1); side = unit(np.cross(d, o)); up = np.cross(side, d); a = w * (.72 + .42 * ss(0, .4, t)) * (1 - t ** 1.7) + .0005
        P.append([q - side * a, q + up * a * .62 + side * a * .15, q + side * a, q - up * a * .30]); d = unit(d - n * curl * lift * 1.6 / (rings - 1) + A(0, -.10, 0)); q = q + d * h
    P = np.array(P); V, N, T = [], [], []
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        G = P[:, [a, b]]; f = np.cross(G[1:, 0] - G[:-1, 0], G[:-1, 1] - G[:-1, 0]); f = unit(np.vstack([f, f[-1:]])); cen = P.mean(1)
        if ((G.mean(1) - cen) * f).sum() < 0: f = -f
        base = sum(map(len, V)); V.append(G.reshape(-1, 3)); N.append(np.repeat(f, 2, 0))
        for i in range(rings - 1):
            k = base + i * 2
            for tri in ((k, k + 1, k + 2), (k + 1, k + 3, k + 2)):
                X = np.vstack(V); c = np.cross(X[tri[1]] - X[tri[0]], X[tri[2]] - X[tri[0]]); T.append(tri if c @ f[i] > 0 else tri[::-1])
    V, N = np.vstack(V), np.vstack(N); V[:, 1] = np.maximum(V[:, 1], .003); add(V, unit(N * .75 + n * .25), T, np.repeat(wt[None], len(V), 0), 1, -.12, tone, -.05)

def flow_body(p, n):
    s = np.sign(p[0]) or 1.0; x = abs(p[0])
    if p[2] < -.23 and p[1] < 1.35 and x < .5 and (p[2] < -.30 or p[1] < .80):                                                  # tail: towards its tip
        T = [POS[k] for k in ("tail1", "tail2", "tail3", "tail4", "tail_end")]; i = min(range(4), key=lambda i: np.linalg.norm(p - (T[i] + T[i + 1]) / 2)); return T[i + 1] - T[i], .085, .030, .30
    if x > .40 and p[1] < 1.30: return A(s * .25, -1, -.45), .125 + .05 * ss(1.0, .8, p[1]), .044, .34                            # arms, long over the wrists
    if p[1] > 1.36: return A(s * (.4 + .9 * x), -.55 - .3 * x, -.75), .180, .060, .50                                                   # shoulders and hump
    if p[1] < .78: return A(s * .15, -1, -.35), .115 + .035 * ss(.45, .25, p[1]), .044, .28                                        # legs
    return A(s * .35, -1, -.30), .135, .050, .32
def flow_head(p, n):
    s = np.sign(p[0]) or 1.0; x = abs(p[0])
    if p[1] > 1.86: return A(p[0] * 2.2, .55, -1), .185, .044, .55                                                               # crest
    return A(s * .8, -.45 if p[1] > 1.70 else -.9, -.8), .150, .042, .50                                                              # cheeks, back of the head
def scatter(v, n, t, W, part, flow, gap):
    a = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); a = np.linalg.norm(a, axis=1); f = rng.choice(len(t), 9000, p=a / a.sum()); b = rng.dirichlet((1, 1, 1), 9000)
    P = (v[t[f]] * b[..., None]).sum(1); N = unit((n[t[f]] * b[..., None]).sum(1)); w = (W[t[f]] * b[..., None]).sum(1); S = skin(P, N, part); M = mane(P); kept = []
    for i in range(len(P)):
        fl, L, wd, li = flow(P[i], N[i]); g = gap * wd / .05
        if S[i] > -.012 or (part == "body" and (P[i][1] > 1.60 or (abs(P[i][0]) < .16 and P[i][1] < .72 and P[i][2] > -.2)) ) or any(np.linalg.norm(P[i] - q) < g for q in kept): continue
        kept.append(P[i]); k = rng.uniform(.85, 1.2); lock(P[i], N[i], fl + rng.normal(0, .12, 3), L * k, wd * k, li, w[i], np.clip(M[i] + rng.uniform(-.14, .14), 0, 1))
    return len(kept)

def small(F, lo, hi, vox, tris, bone, kind, sk=-.1):
    v, n, t = F.mesh(lo, hi, vox, tris); add(v, n, t, rigid(len(v), bone), kind, sk, 0, -.05)

info = {}
for part, F, lo, hi, vox, tris, flow, gap in (("body", body(), (-.80, -.03, -1.0), (.80, 1.95, .40), .015, 11000, flow_body, .070), ("head", head(), (-.34, 1.50, -.10), (.34, 2.04, .60), .008, 5200, flow_head, .062), ("jaw", jaw(), (-.22, 1.48, .12), (.22, 1.76, .54), .008, 1300, None, 0)):
    v, n, t = F.mesh(lo, hi, vox, tris); W = F.weights(v)
    add(v, n, t, W, 0, skin(v, n, part), mane(v) if part != "jaw" else np.ones(len(v)), paint(v) if part == "head" else -.05); info[part] = len(t)
    if flow: info[part + " locks"] = scatter(v, n, t, W, part, flow, gap)
    else:                                                                  # beard: a fan under the jaw
        for s in (1, -1):
            for i in range(6): q = i / 5; p = A(s * (.125 - .075 * q), 1.625 - .065 * q, .24 + .17 * q); lock(p, unit(A(s * .8, -.7, .1)), A(s * (.5 - .3 * q), -1, -.35 + .2 * q), .15 - .03 * q, .040, .35, rigid(1, "jaw")[0], .9)
for s, L in ((1, "L"), (-1, "R")):
    small(Field().ball((s * .082, 1.795, .345), (.043, .024, .028), "head"), (min(s * .03, s * .14), 1.75, .29), (max(s * .03, s * .14), 1.84, .40), .004, 160, "head", 2)
    small(Field().cone((s * .078, 1.600, .468), (s * .102, 1.705, .500), .023, .004, "jaw"), (min(s * .04, s * .14), 1.55, .42), (max(s * .04, s * .14), 1.73, .55), .005, 160, "jaw", 3)        # tusks
    for i, x in enumerate((.018, .050)): small(Field().cone((s * x, 1.660, .478 - .012 * i), (s * x, 1.612, .482 - .012 * i), .015, .005, "head"), (min(s * x - .025, s * x + .025), 1.59, .44), (s * x + .025, 1.69, .51), .005, 60, "head", 3)
small(Field().ball((0, 1.640, .33), (.105, .040, .125), "head"), (-.13, 1.58, .18), (.13, 1.70, .48), .008, 260, "head", 4)

v, n, uv2, c, W, t = (np.vstack(OUT[k]) for k in ("v", "n", "uv2", "c", "w", "t"))
bvh = BVHTree.FromPolygons([Vector(p) for p in v], t.tolist()); rays = unit(rng.normal(size=(28, 3)))
for i in range(len(v)):
    d = unit(rays * np.where(rays @ n[i] < 0, -1, 1)[:, None] + A(0, .30, 0) + n[i] * .2); c[i, 2] = 1 - sum(bvh.ray_cast(Vector(v[i] + n[i] * .004), Vector(x), .11)[0] is not None for x in d) / 28
top = np.argsort(-W, axis=1)[:, :4]; w = np.take_along_axis(W, top, 1); w /= w.sum(1, keepdims=True)
R = lambda a, k=4: np.round(a, k).ravel().tolist()
json.dump({"v": R(v, 5), "n": R(n), "uv": R(v[:, :2]), "uv2": R(uv2), "c": R(c, 3), "bones": top.ravel().tolist(), "weights": R(w, 5), "tri": t[:, ::-1].ravel().tolist()}, open(f"{WORK}/ape.json", "w"))
print("exported ape", len(t), "tris", len(v), "verts", info)
