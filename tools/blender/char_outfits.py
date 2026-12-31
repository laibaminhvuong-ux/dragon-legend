"""The game's Blender-made outfits, all original designs (task GC):
  wayfarer  travel jacket, shirt, sash, coat tails, trousers, boots, forearm wraps
  ridge     "Ridge School" training gi: sleeveless asymmetric wrap, high-neck undershirt, wide sash, split-toe boots
  vanguard  "Orbit Vanguard" spacefarer armour: close suit, slanted chest plate over two lames, one shoulder guard, hip plates

Everything is generated here from the game's own body mesh, so it is re-runnable:
  1. godot --headless --path godot -s res://tools_bake_outfits.gd -- --dump=<work>
  2. nice blender -b --factory-startup -t 6 -P tools/blender/char_outfits.py -- <work> --outfit=ridge [--size=2048]
  3. godot --headless --path godot -s res://tools_bake_outfits.gd -- --bake=<work> --outfit=ridge     (writes godot/assets/characters/outfits)

Coordinates are the game's (metres, +Y up, +Z front, T-pose). A garment = the smoothed body surface pushed out by an offset
field and cut by iso-lines; folds are drawn as strokes, used three times: relief, normal map and painted shadow. Style: 1990s
cel animation, so few confident folds, flat colours and ink lines, no fabric noise.
"""
import bpy, bmesh, sys, json, math, os
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
WORK = argv[0]
SIZE = next((int(a[7:]) for a in argv if a.startswith("--size=")), 2048)

for o in list(bpy.data.objects): bpy.data.objects.remove(o)      # the start-up cube, light and camera

OUTFIT = next((a[9:] for a in argv if a.startswith("--outfit=")), "wayfarer")

# palette slots (UV2.x; the game tints them, see OutfitMesh.palette)
JACKET, SHIRT, PANTS, BOOTS, SASH, WRAP, LEATHER, TRIM, LINING, SOLE = range(10)

# ------------------------------------------------------------------------------------------------ body
def load_body(kind):
    d = json.load(open(f"{WORK}/{kind}.json"))
    b = {"v": np.array(d["v"]).reshape(-1, 3), "rest": np.array(d["rest"]).reshape(-1, 4)[:, :3], "tri": np.array(d["tri"]).reshape(-1, 3)[:, ::-1],
         "bones": np.array(d["bones"]).reshape(-1, 4), "weights": np.array(d["weights"]).reshape(-1, 4), "binds": d["binds"], "joints": d["joints"]}
    b["bvh"] = BVHTree.FromPolygons([Vector(p) for p in b["v"]], b["tri"].tolist())
    names = list(dict.fromkeys(b["binds"]))
    col = np.array([names.index(n) for n in b["binds"]])
    W = np.zeros((len(b["v"]), len(names)))
    for k in range(4):
        np.add.at(W, (np.arange(len(W)), col[b["bones"][:, k]]), b["weights"][:, k])
    b["names"], b["W"] = names, W / W.sum(1, keepdims=True)
    return b

MALE = load_body("hero_male")

def nearest(body, pts):
    """Closest body surface point: (triangle, barycentric)."""
    tri = np.zeros(len(pts), int); bc = np.zeros((len(pts), 3))
    for i, p in enumerate(pts):
        loc, _, f, _ = body["bvh"].find_nearest(Vector(p))
        a, b, c = (body["v"][k] for k in body["tri"][f])
        v0, v1, v2 = b - a, c - a, np.array(loc) - a
        d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
        den = d00 * d11 - d01 * d01
        w1 = (d11 * d20 - d01 * d21) / den if den else 0; w2 = (d00 * d21 - d01 * d20) / den if den else 0
        w = np.clip([1 - w1 - w2, w1, w2], 0, 1)
        tri[i], bc[i] = f, w / w.sum()
    return tri, bc

def interp(body, tri, bc, attr):
    return np.einsum("ij,ijk->ik", bc, attr[body["tri"][tri]])

# ------------------------------------------------------------------------------------------------ mesh helpers
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def obj_from(name, v, f):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in v], [], [tuple(int(i) for i in q) for q in f]); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    return o

def arrays(o):
    dg = bpy.context.evaluated_depsgraph_get(); me = o.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", v)
    t = np.empty(len(me.loop_triangles) * 3, int); me.loop_triangles.foreach_get("vertices", t)
    return v.reshape(-1, 3), t.reshape(-1, 3)

def normals(v, t):
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    n = np.zeros_like(v)
    for k in range(3): np.add.at(n, t[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

def edges_of(t):
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), axis=1)
    return np.unique(e, axis=0, return_counts=True)

def laplace(t, n):
    e, _ = edges_of(t)
    deg = np.bincount(e.ravel(), minlength=n).astype(float)
    def step(x):
        s = np.zeros_like(x)
        np.add.at(s, e[:, 0], x[e[:, 1]]); np.add.at(s, e[:, 1], x[e[:, 0]])
        return s / np.maximum(deg, 1).reshape(-1, *[1] * (x.ndim - 1))
    return step

def smooth(x, t, it, f=0.5, taubin=False):
    st = laplace(t, len(x))
    for i in range(it):
        k = f if not taubin or i % 2 == 0 else -f * 1.04
        x = x + (st(x) - x) * k
    return x

def clip(v, t, f, attrs=()):
    """Keeps the part of a triangle mesh where f > 0, cutting triangles along the iso-line."""
    f = np.where(np.abs(f) < 1e-6, 1e-6, f)
    cols = [v] + list(attrs)
    new = [list(map(np.asarray, c)) for c in cols]; cache = {}; out = []
    def cut(a, b):
        k = (min(a, b), max(a, b))
        if k not in cache:
            s = f[a] / (f[a] - f[b]); cache[k] = len(new[0])
            for c, n in zip(cols, new): n.append(c[a] + (c[b] - c[a]) * s)
        return cache[k]
    for tri in t:
        s = f[tri] > 0
        if s.all(): out.append(list(tri)); continue
        if not s.any(): continue
        while not (s[0] and not s[2]): tri = np.roll(tri, -1); s = np.roll(s, -1)
        a, b, c = tri
        if s[1]: p, q = cut(b, c), cut(c, a); out += [[a, b, p], [a, p, q]]
        else: p, q = cut(a, b), cut(c, a); out.append([a, p, q])
    out = np.array(out); used, inv = np.unique(out, return_inverse=True)
    return [np.array(n)[used] for n in new] + [inv.reshape(-1, 3)]

def grid(P, closed_u=False):
    """Points [rows][cols] -> verts, tris (outside = right-hand side of u x v)."""
    r, c = P.shape[:2]; idx = np.arange(r * c).reshape(r, c); t = []
    for i in range(r - 1):
        for j in range(c if closed_u else c - 1):
            a, b, d, e = idx[i, j], idx[i, (j + 1) % c], idx[i + 1, j], idx[i + 1, (j + 1) % c]
            t += [[a, b, e], [a, e, d]]
    return P.reshape(-1, 3), np.array(t)

def rim(v, t, depth):
    """Turns the open edges inward so hems have a visible thickness."""
    n = normals(v, t); e, c = edges_of(t); be = set(map(tuple, e[c == 1]))
    if not be: return v, t
    ids = sorted({i for p in be for i in p}); m = {i: len(v) + k for k, i in enumerate(ids)}
    v2 = np.vstack([v, v[ids] - n[ids] * depth]); add = []
    for tri in t:
        for a, b in ((tri[0], tri[1]), (tri[1], tri[2]), (tri[2], tri[0])):
            if (min(a, b), max(a, b)) in be: add += [[b, a, m[a]], [b, m[a], m[b]]]
    return v2, np.vstack([t, add])

def join(parts):
    v, t, n = [], [], 0
    for a, b in parts: v.append(a); t.append(b + n); n += len(a)
    return np.vstack(v), np.vstack(t)

def orient(v, t, centre):
    """Flips the triangles if most face the centre line."""
    c = v[t].mean(1); fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    return t if ((c - centre(c)) * fn).sum() > 0 else t[:, ::-1]

# ------------------------------------------------------------------------------------------------ the smoothed body form
def make_form():
    o = obj_from("form", MALE["v"], MALE["tri"])
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004); bm.to_mesh(o.data); bm.free()
    m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = 0.006
    v, t = arrays(o); bpy.data.objects.remove(o)
    v = smooth(v, t, 60, 0.55, True)
    v = smooth(v, t, 12, 0.5)          # muscles melt into broad planes
    fine = (v, t)
    o = obj_from("low", v, t); m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = 0.0185
    lv, lt = arrays(o); bpy.data.objects.remove(o)
    lv = smooth(lv, lt, 4, 0.5, True)
    bvh = BVHTree.FromPolygons([Vector(p) for p in v], t.tolist())   # back onto the fine form
    lv = np.array([bvh.find_nearest(Vector(p))[0] for p in lv])
    return fine, (lv, lt), bvh

FORM, FORM_LOW, FORM_BVH = make_form()

def ray(o, d, far=0.3):
    h = FORM_BVH.ray_cast(Vector(o), Vector(d), far)
    return h[3] if h[0] is not None else far

# ------------------------------------------------------------------------------------------------ folds as strokes
def fold(u, w, strokes):
    """Relief (m) and painted shadow (0..1) of tapered crease strokes [(u0,w0, u1,w1, width, depth, bend)] in a metric chart."""
    h = np.zeros_like(u); s = np.zeros_like(u)
    for u0, w0, u1, w1, width, depth, bend in strokes:
        du, dw = u1 - u0, w1 - w0; L = math.hypot(du, dw); tx, ty = du / L, dw / L
        a = ((u - u0) * tx + (w - w0) * ty) / L; b = (w - w0) * tx - (u - u0) * ty
        b = b - bend * L * 4 * a * (1 - a)
        taper = ss(-0.02, 0.25, a) * (1 - ss(0.45, 1.05, a))
        crease = np.exp(-(b / (0.45 * width)) ** 2); ridge = np.exp(-((b - 1.15 * width) / (0.8 * width)) ** 2) + 0.5 * np.exp(-((b + 1.1 * width) / (0.7 * width)) ** 2)
        h += depth * taper * (ridge * 0.8 - crease * 0.9)
        thick = np.maximum(0.34 * width * np.sqrt(np.clip(taper, 0, 1)), 1e-6)
        s = np.maximum(s, np.where(taper > 0.04, 1 - ss(0.8, 1.25, np.abs(b + 0.1 * width) / thick), 0))
    return h, s

LEG_X = MALE["joints"]["DEF-thigh.L"][0]
def leg_chart(p):
    sx = np.where(p[:, 0] >= 0, 1.0, -1.0); a = np.arctan2(p[:, 0] * sx - LEG_X, p[:, 2] + 0.03)
    return a, sx            # 0 front, + outside, +-pi back
LEG_FOLDS = [  # u = angle * 0.1 m, w = height
    (-.13, .600, .05, .555, .015, .010, .10), (-.12, .505, .04, .530, .014, .009, -.10), (.13, .560, -.01, .505, .012, .007, .12),
    (-.09, .880, .10, .925, .014, .008, .10), (-.10, .835, .05, .800, .014, .008, .10),
    (.12, .455, -.03, .420, .013, .009, .08), (-.13, .440, -.01, .405, .013, .009, -.08)]
LEG_BACK = [(-.10, .575, .09, .545, .015, .009, .10), (.10, .520, -.08, .500, .014, .009, .10), (-.09, .850, .10, .875, .015, .009, -.14), (.10, .445, -.06, .415, .013, .009, .08)]
def leg_fold(p):
    a, sx = leg_chart(p); back = np.where(a > 0, a - np.pi, a + np.pi)
    vary = np.where(sx > 0, 0.0, 0.012)       # the two legs are not mirror copies
    h1, s1 = fold(a * 0.1, p[:, 1] + vary, LEG_FOLDS); h2, s2 = fold(back * 0.1, p[:, 1] - vary, LEG_BACK)
    return h1 + h2, np.maximum(s1, s2)

ARM_Y, ARM_Z = 1.4555, -0.069
SLEEVE_FOLDS = [(-.10, .215, .03, .290, .013, .009, .10), (-.11, .255, -.02, .345, .012, .008, -.08), (.12, .345, -.03, .325, .012, .008, .10), (.10, .225, .03, .300, .012, .006, .1)]
SIDE_FOLDS = [(.185, 1.335, .085, 1.265, .016, .009, .10), (.175, 1.285, .095, 1.205, .014, .008, .08)]
def jacket_fold(p):
    ax = np.abs(p[:, 0]); arm = ss(0.19, 0.23, ax) * ss(1.3, 1.36, p[:, 1])
    a = np.arctan2(p[:, 2] - ARM_Z, p[:, 1] - ARM_Y)        # 0 top, + front, pi underside
    under = np.where(a > 0, a - np.pi, a + np.pi)
    h1, s1 = fold(under * 0.07 * np.where(p[:, 0] > 0, 1, -1), ax, SLEEVE_FOLDS)
    h3, s3 = fold(a * 0.07 * np.where(p[:, 0] > 0, 1, -1) + 0.03, ax, [(-.05, .375, .06, .33, .012, .007, .1), (.07, .29, -.02, .27, .012, .005, .1)])
    h2, s2 = fold(ax + np.where(p[:, 2] < -.03, .012, 0), p[:, 1] + np.where(p[:, 0] > 0, 0, .012), SIDE_FOLDS)
    lerp = lambda x, y: x * (1 - arm) + y * arm
    return lerp(h2, h1 + h3), np.where(arm > .5, np.maximum(s1, s3), s2)

SHIRT_FOLDS = [(-.10, 1.06, .02, 1.13, .013, .007, .1), (.11, 1.05, .05, 1.14, .012, .006, .1), (-.02, 1.045, .03, 1.09, .011, .005, .1)]
def shirt_fold(p):
    a = np.arctan2(p[:, 0], p[:, 2] + 0.01) * 0.13; b = np.where(a > 0, a - .13 * np.pi, a + .13 * np.pi)
    h1, s1 = fold(a, p[:, 1], SHIRT_FOLDS); h2, s2 = fold(b, p[:, 1], SHIRT_FOLDS)
    return h1 + h2, np.maximum(s1, s2)

# ------------------------------------------------------------------------------------------------ cut lines (positive = keep) in body space
def neck_hole(p, rx, rz, z0=-0.035):
    return np.where(p[:, 1] > 1.40, (np.hypot(p[:, 0] / rx, (p[:, 2] - z0) / rz) - 1) * min(rx, rz), 1.0)
def opening(p):                      # the jacket's open front: a slim angular V, straight below the chest strap
    y = p[:, 1]; g = 0.034 + 0.040 * ss(1.30, 1.48, y) + 0.030 * (1 - ss(1.09, 1.24, y))
    return np.where(p[:, 2] > -0.01, np.abs(p[:, 0]) - g, 1.0)
def jacket_hem(p):                   # cropped, dipping to a point at the back
    ax = np.abs(p[:, 0]); back = 1 - ss(-0.06, 0.02, p[:, 2])
    return p[:, 1] - (1.118 - back * 0.045 * (1 - np.clip(ax / 0.13, 0, 1)) + 0.02 * ss(.05, .16, ax) * (1 - back))
SLEEVE_END = 0.402
def sleeve_end(p): return SLEEVE_END - np.abs(p[:, 0])
def yoke_edge(p):                    # leather shoulder guard: a tongue narrowing to a point past the shoulder
    ax = np.abs(p[:, 0]); half = 0.075 * (1 - ss(0.17, 0.325, ax) * 0.95)
    return np.minimum(np.minimum(half - np.abs(p[:, 2] + 0.068), ax - 0.105), np.where(p[:, 1] > 1.44, 1.0, -1.0))

# ------------------------------------------------------------------------------------------------ pieces: name -> (high, low) meshes
def halve(v, t):                       # every triangle into four
    e = np.sort(np.vstack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1); u, k = np.unique(e, axis=0, return_inverse=True); k = k.reshape(3, -1) + len(v); a, b, c = t.T
    return np.vstack([v, v[u].mean(1)]), np.vstack([np.column_stack(x) for x in ((a, k[0], k[2]), (k[0], b, k[1]), (k[2], k[1], c), (k[0], k[1], k[2]))])
def shell(low, off, cuts, depth, foldfn=None, pre=None, fine=False):
    v, t = FORM_LOW if low else FORM
    n = normals(v, t)
    if pre is not None: v, n, t = clip(v, t, pre(v), [n])
    if low and fine:                   # narrow strips need more points than the big cloth panels to keep clean edges
        v2, t2 = halve(v, t); n = halve(n, t)[0]; v, t = v2, t2
    p0 = v.copy()
    d = off(p0, n)
    if foldfn: d = d + foldfn(p0)[0]
    q = p0 + n * d[:, None]
    if not low: q = smooth(q, t, 6, .5, True)     # no voxel stair-steps in the cel shadow edge
    for c in cuts:
        f = c(p0)
        if low and OUTFIT != "wayfarer": q, p0, f = snap(q, p0, t, c, f)
        q, p0, t = clip(q, t, f, [p0])
    # weld slivers the cut left behind (snapped cuts leave none, only zero-width ones)
    q, t = weld(q, t, 0.0008 if not low or OUTFIT != "wayfarer" else 0.003)
    if low and OUTFIT != "wayfarer":   # even out the cut edges
        e = np.sort(np.vstack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1); u, n_ = np.unique(e, axis=0, return_counts=True); u = u[n_ == 1]
        for _ in range(6):
            acc = np.zeros_like(q); cnt = np.zeros(len(q))
            for a, b in (u.T, u.T[::-1]): np.add.at(acc, a, q[b]); np.add.at(cnt, a, 1)
            k = cnt == 2; q = q.copy(); q[k] = q[k] * .5 + acc[k] / 2 * .5
    return rim(q, t, depth)

def snap(q, p0, t, cut, f):
    """Slides vertices near a cut line onto it, so the cut leaves no slivers (they weld into teeth along the hem)."""
    e = edges_of(t)[0]; h = .38 * np.median(np.linalg.norm(q[e[:, 0]] - q[e[:, 1]], axis=1)); d = 2e-4
    g = np.stack([(cut(p0 + o) - cut(p0 - o)) / (2 * d) for o in np.eye(3) * d], 1); gg = (g * g).sum(1)
    step = -g * (f / np.maximum(gg, 1e-9))[:, None]; near = (gg > .05) & (gg < 9) & (np.linalg.norm(step, axis=1) < h)
    q, p0, f = q.copy(), p0.copy(), f.copy(); q[near] += step[near]; p0[near] += step[near]; f[near] = 0
    return q, p0, f

def weld(v, t, dist):
    bm = bmesh.new(); vs = [bm.verts.new(p) for p in v]
    for f in t:
        try: bm.faces.new([vs[i] for i in f])
        except ValueError: pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist); bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.delete(bm, geom=[x for x in bm.verts if not x.link_faces], context="VERTS")
    bm.verts.index_update()
    r = np.array([x.co[:] for x in bm.verts]), np.array([[x.index for x in f.verts] for f in bm.faces]); bm.free()
    return r

BOOT_TOP = 0.375
def pants_off(p, n):
    y = p[:, 1]; a, _ = leg_chart(p)
    d = np.interp(y, [.34, .365, .40, .44, .52, .62, .78, .90, .97, 1.02], [.008, .016, .044, .046, .030, .032, .030, .022, .014, .010])
    inner = np.clip(-n[:, 0] * np.sign(p[:, 0]), 0, 1) * ss(.5, .75, y)
    return d * (1 - .62 * inner) + .006 * ss(.45, .55, y) * (1 - ss(.62, .72, y)) * np.clip(np.cos(a), 0, 1)
def jacket_off(p, n):
    ax = np.abs(p[:, 0]); y = p[:, 1]; arm = ss(.17, .24, ax) * ss(1.24, 1.32, y)
    body = .022 + .022 * (1 - ss(1.10, 1.27, y))
    sl = .020 + .030 * ss(.24, SLEEVE_END, ax) + .012 * np.clip(-n[:, 1], 0, 1) * ss(.24, .34, ax)
    return body * (1 - arm) + sl * arm
def shirt_off(p, n): return .010 + .014 * ss(1.0, 1.06, p[:, 1]) * (1 - ss(1.08, 1.2, p[:, 1]))

def waist(theta, y, extra):
    d = np.array([math.sin(theta), 0, math.cos(theta)]); c = np.array([0, y, -0.012])
    return c + d * (ray(c, d) + extra)


SASH_Y = (.938, 1.040) if OUTFIT == "wayfarer" else (.935, 1.066)
def sash(low):
    nu, nv = (40, 7) if low else (260, 40); P = np.zeros((nv, nu, 3)); y0, y1 = SASH_Y
    base = [[waist(2 * math.pi * j / nu, y, 0) for j in range(nu)] for y in (y0, .99, y1)]
    if OUTFIT != "wayfarer":               # pulled tight: spans the hollow of the back instead of following it
        w = max(1, round(nu * .05)); B = np.array(base); c = np.array([[0, y, -.012] for y in (y0, .99, y1)])[:, None]; r = np.linalg.norm(B - c, axis=2, keepdims=True)
        R_ = np.max([np.roll(r, k, 1) for k in range(-w, w + 1)], 0); R_ = np.mean([np.roll(R_, k, 1) for k in range(-w, w + 1)], 0); base = c + (B - c) / r * np.maximum(r, R_)
    for i in range(nv):
        s = i / (nv - 1); 
        for j in range(nu):
            th = 2 * math.pi * j / nu; y = y0 + (y1 - y0) * s
            b = base[0][j] * (1 - s) ** 2 + base[1][j] * 2 * s * (1 - s) + base[2][j] * s * s
            r = b - np.array([0, b[1], -.012]); L = np.linalg.norm(r); r /= L
            k = s * 3 + .35 * math.sin(th - .5)                          # three overlapping wraps, slightly diagonal
            lap = .0065 * abs(math.sin(math.pi * k)) ** .5
            edge = math.sin(math.pi * min(1, max(0, .5 + (s - .5) * .98)))
            P[i, j] = np.array([0, y, -.012]) + r * (L + .026 + .010 * edge ** .6 + lap - (.02 if i in (0, nv - 1) else 0))
    v, t = grid(P, True)
    return v, orient(v, t, lambda c: c * [0, 1, 0] + [0, 0, -.012])

def ellipsoid(c, r, rot=0, low=False, squeeze=0.0):
    nu, nv = (12, 7) if low else (48, 28); P = np.zeros((nv, nu, 3))
    for i in range(nv):
        ph = math.pi * i / (nv - 1)
        for j in range(nu):
            th = 2 * math.pi * j / nu
            e = lambda x: math.copysign(abs(x) ** .8, x)
            q = np.array([e(math.sin(ph) * math.cos(th)) * r[0], e(math.cos(ph)) * r[1], e(math.sin(ph) * math.sin(th)) * r[2]])
            q *= 1 - squeeze * math.exp(-(q[0] / (r[0] * .35)) ** 2)
            P[i, j] = [c[0] + q[0] * math.cos(rot) - q[1] * math.sin(rot), c[1] + q[0] * math.sin(rot) + q[1] * math.cos(rot), c[2] + q[2]]
    v, t = grid(P, True)
    return weld(v, orient(v, t, lambda x: np.array(c)), 1e-5)

KNOT = waist(.52, .985, .052) if OUTFIT == "wayfarer" else waist(.80, .985, .056)
def knot(low):
    if OUTFIT != "wayfarer":               # a big flat bow-less knot over the left hip
        d = np.array([math.cos(.80), 0, -math.sin(.80)])
        return join([ellipsoid(KNOT, (.036, .044, .030), .3, low), ellipsoid(KNOT + d * .050 + [0, .020, 0], (.040, .027, .020), .45, low, .1), ellipsoid(KNOT - d * .048 + [0, .010, .008], (.036, .026, .020), -.35, low, .1)])
    return join([ellipsoid(KNOT + [0, 0, .006], (.030, .036, .024), .35, low), ellipsoid(KNOT + [.046, .012, -.014], (.036, .022, .015), .3, low, .1),
                 ellipsoid(KNOT + [-.044, .006, -.002], (.032, .021, .014), -.25, low, .1)])

def ribbon(pts, w0, w1, thick, low, point=0.0, face=(0, 0, 1)):
    """A flat cloth strip along a curve, slightly cupped, ending in a slanted cut."""
    n, m = (7, 5) if low else (60, 24); pts = np.array(pts); T = np.linspace(0, len(pts) - 1, n); P = np.zeros((n, m * 2, 3)); face = np.array(face, float)
    at = lambda x: np.array([np.interp(x, range(len(pts)), pts[:, k]) for k in range(3)])
    if len(pts) > 2:                       # Catmull-Rom
        def at(x):
            i = min(int(x), len(pts) - 2); f = x - i; q = [pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]]
            return .5 * (2 * q[1] + (q[2] - q[0]) * f + (2 * q[0] - 5 * q[1] + 4 * q[2] - q[3]) * f * f + (3 * q[1] - q[0] - 3 * q[2] + q[3]) * f ** 3)
    for i, x in enumerate(T):
        c = at(x); tg = at(min(x + .02, len(pts) - 1)) - at(max(x - .02, 0)); tg /= np.linalg.norm(tg); side = np.cross(face, tg); side /= np.linalg.norm(side); out = np.cross(tg, side)
        s = i / (n - 1); w = w0 + (w1 - w0) * s
        for j in range(m * 2):
            e = 1 if j < m else -1; k = (j if j < m else 2 * m - 1 - j) / (m - 1) * 2 - 1
            cup = .16 * w * (1 - k * k) + .0045 * math.sin(k * 4.2 + 1.2) * s
            P[i, j] = c + side * k * w + out * (cup + e * thick * (1 - k ** 8)) + tg * point * k * s ** 6
    v, t = grid(P, True)
    cap = []
    for i in (0, n - 1):
        for j in range(m - 1): a, b, c2, d2 = i * 2 * m + j, i * 2 * m + j + 1, i * 2 * m + 2 * m - 1 - j, i * 2 * m + 2 * m - 2 - j; cap += [[a, b, d2], [a, d2, c2]] if i else [[b, a, c2], [b, c2, d2]]
    t = np.vstack([t, cap]); vol = np.einsum("ij,ij->i", v[t[:, 0]], np.cross(v[t[:, 1]], v[t[:, 2]])).sum()
    return v, t if vol > 0 else t[:, ::-1]

def tails(low):                        # the sash's two hanging ends (their own mesh: the game sways it from the knot)
    k = KNOT
    if OUTFIT != "wayfarer":
        f = (math.sin(.80), 0, math.cos(.80)); d = np.array([math.cos(.80), 0, -math.sin(.80)]); o = np.array(f)
        return join([ribbon([k + [0, -.015, 0], k + d * .020 + o * .020 + [0, -.13, 0], k + d * .036 + o * .022 + [0, -.28, 0], k + d * .066 + o * .040 + [0, -.44, 0]], .024, .046, .0035, low, .040, f),
                     ribbon([k + [0, -.015, 0], k - d * .022 + o * .018 + [0, -.10, 0], k - d * .034 + o * .020 + [0, -.21, 0], k - d * .052 + o * .036 + [0, -.33, 0]], .022, .040, .0035, low, -.034, f)])
    return join([ribbon([k + [.004, -.012, 0], k + [.016, -.09, .012], k + [.030, -.19, .012], k + [.036, -.30, .020]], .020, .036, .0035, low, .030),
                 ribbon([k + [-.010, -.012, 0], k + [-.026, -.07, .010], k + [-.036, -.15, .010], k + [-.052, -.225, .018]], .018, .032, .0035, low, -.026)])

def coat_tails(low):                   # two pointed panels from the hips round the back, open at the back centre (tails fit through)
    out = []
    for s in (1, -1):
        nu, nv = (12, 10) if low else (100, 90); P = np.zeros((nv, nu, 3))
        for j in range(nu):
            k = j / (nu - 1); th = math.radians(62 + (173 - 62) * k)
            hem = .660 - .115 * ss(0, 1, np.float64(k)) ** 1.3 - .012 * (1 - abs(2 * k - 1))
            base = waist(s * th, .985, .024); d = np.array([s * math.sin(th), 0, math.cos(th)])
            hip = waist(s * th, .90, .034)
            for i in range(nv):
                q = i / (nv - 1); y = 1.0 + (hem - 1.0) * q
                r = np.interp(y, [.5, .90, .985, 1.0], [np.linalg.norm((hip - [0, .9, -.012])[[0, 2]]) + .072, np.linalg.norm((hip - [0, .9, -.012])[[0, 2]]), np.linalg.norm((base - [0, .985, -.012])[[0, 2]]), np.linalg.norm((base - [0, .985, -.012])[[0, 2]])])
                pleat = .013 * q * math.sin(k * math.pi * 3.2 + .6) * (1 - .3 * k)
                p = np.array([0, y, -.012]) + d * (r + pleat); need = np.interp(y, [.90, .945], [.050, .028])
                for _ in range(3):         # hang clear of the trousers (pants_off + folds + this cloth's own thickness); above that the sash covers it
                    loc, n = FORM_BVH.find_nearest(Vector(p))[:2]; p = p + d * max(0, need - np.array(n) @ (p - np.array(loc)))
                P[i, j] = p
        v, t = grid(P); out.append(rim(v, orient(v, t, lambda c: c * [0, 1, 0]), .007))
    return join(out)

def COLLAR_SEAT(x, z):                # the jacket's surface under a point of the neck line
    return 1.40 + ray((x, 1.40, z), (0, 1, 0), .2) + .008

def collar(low):
    nu, nv = (26, 5) if low else (200, 40); P = np.zeros((nv * 2, nu, 3)); a0 = .60
    for j in range(nu):
        k = j / (nu - 1); th = a0 + (2 * math.pi - 2 * a0) * k; f = .5 + .5 * math.cos(th)      # 1 front, 0 back
        top = .062 + .016 * f ** 2; bx, bz = math.sin(th) * .100, -.036 + math.cos(th) * .096
        seat = COLLAR_SEAT(bx, bz)
        for i in range(nv * 2):
            inside = i >= nv; q = (i if not inside else 2 * nv - 1 - i) / (nv - 1)
            r = .098 + .010 * q + .020 * q * q - (.0085 if inside else 0); y = seat + top * q
            P[i, j] = [math.sin(th) * r * 1.0, y, -.036 + math.cos(th) * r * .96]
    v, t = grid(P); cap = []
    for j in (0, nu - 1):
        for i in range(nv - 1): a, b, c, d = i * nu + j, (i + 1) * nu + j, (2 * nv - 1 - i) * nu + j, (2 * nv - 2 - i) * nu + j; cap += [[a, b, d], [a, d, c]] if j else [[b, a, c], [b, c, d]]
    n0 = len(t); t = orient(v[:], t, lambda c: np.array([0, 0, -.036]) + c * [0, 1, 0]) if False else t
    outer = t[: 2 * (nv - 1) * (nu - 1)]; flip = orient(v, outer, lambda c: c * [0, 1, 0] + [0, 0, -.036]) is not outer
    t = np.vstack([t, cap]); 
    return v, t[:, ::-1] if flip else t

def strap(low):                        # a leather strap closing the jacket over the chest
    pts = []
    for x in np.linspace(-.115, .115, 9):
        o = np.array([x, 1.262 - .03 * x / .1, .3]); h = FORM_BVH.ray_cast(Vector(o), Vector((0, 0, -1)))[0]
        pts.append([x, o[1], h[2] + .034 - .016 * max(0, (abs(x) - .085) / .03)])
    return ribbon(pts, .013, .013, .003, low)
def buckle(low):
    z = FORM_BVH.ray_cast(Vector((0, 1.262, .3)), Vector((0, 0, -1)))[0][2] + .042; return ellipsoid((0, 1.262, z), (.021, .019, .006), .28, low)

def pouch(low):
    c = waist(-1.75, .925, .068); return join([ellipsoid(c, (.026, .040, .046), .12, low), ellipsoid(c + [-.006, .018, 0], (.027, .026, .049), .12, low)])

SHIN = np.array([MALE["joints"]["DEF-shin.L"][0], 0, 0])
def boot(low):
    """Left boot: an anime boot shape (narrow ankle, wide angular toe) lofted heel to toe and up the shaft."""
    nu, nv = (20, 15) if low else (120, 150); P = np.zeros((nv, nu, 3))
    # shaft rings going down, turning forward through the foot to the toe: centre (y, z), half sizes (x, along)
    R = [(.372, -.046, .066, .070, 0), (.30, -.046, .066, .070, 0), (.22, -.054, .056, .060, 0), (.145, -.066, .050, .058, .05), (.105, -.058, .052, .070, .35),
         (.078, -.030, .054, .074, .75), (.062, .010, .058, .062, 1.1), (.054, .052, .062, .050, 1.4), (.046, .096, .060, .042, 1.5), (.040, .130, .046, .034, 1.55), (.036, .150, .020, .018, 1.57)]
    R = np.array(R); x = np.linspace(0, len(R) - 1, nv)
    for i in range(nv):
        cy, cz, rx, ra, tilt = (np.interp(x[i], range(len(R)), R[:, k]) for k in range(5))
        if not low or True:                      # smooth the interpolation
            q = [np.interp(np.clip(x[i] + o, 0, len(R) - 1), range(len(R)), R[:, k]) for o in (-.4, .4) for k in range(5)]
            cy, cz, rx, ra, tilt = [(a + b + c) / 3 for a, b, c in zip((cy, cz, rx, ra, tilt), q[:5], q[5:])]
        for j in range(nu):
            th = 2 * math.pi * j / nu; e = lambda s: math.copysign(abs(s) ** .86, s)
            sx, sa = e(math.sin(th)) * rx, e(math.cos(th)) * ra
            y, z = cy + sa * math.sin(tilt), cz + sa * math.cos(tilt)
            P[i, j] = [LEG_X + sx + .006 * ss(0, .13, np.float64(z)), max(y, .014), z]
    v, t = grid(P, True); v2 = np.vstack([v, P[-1].mean(0)]); last = (nv - 1) * nu
    t = np.vstack([t, [[last + j, last + (j + 1) % nu, len(v)] for j in range(nu)]])
    return v2, orient(v2, t, lambda c: np.stack([np.full(len(c), LEG_X), np.minimum(np.maximum(c[:, 1], .05), .36), np.where(c[:, 1] > .11, -.05, c[:, 2].clip(-.09, .1))], 1))
def sole(low):
    n = 22 if low else 120; prof = [(0, .028), (1.0, .030), (1.05, .026), (1.05, .004), (1.0, -.002), (0, -.002)]; P = np.zeros((len(prof), n, 3)); c = np.array([LEG_X, 0, .008])
    for j in range(n):
        th = 2 * math.pi * j / n; s, k = math.sin(th), math.cos(th); w = .058 + .010 * ss(-.05, .09, np.float64(k * .14)) - .012 * ss(.9, 1.0, np.float64(k))
        x = math.copysign(abs(s) ** .8, s) * w; z = k * (.145 if k > 0 else .122)     # closed on top, the heel under the boot's heel
        for i, (m, y) in enumerate(prof): P[i, j] = c + [x * m, y, z * m]
    v, t = grid(P, True); return v, orient(v, t, lambda q: np.array([LEG_X, .012, .008]))
def boot_ring(low, y0, y1, extra, flare, dip, z0=-.046, bulge=.006, seg=22, x0=None):
    x0 = LEG_X if x0 is None else x0
    nu, nv = (seg, 6) if low else (160, 30); P = np.zeros((nv, nu, 3))
    for i in range(nv):
        s = i / (nv - 1)
        for j in range(nu):
            th = 2 * math.pi * j / nu; f = max(0, math.cos(th)) ** 3
            lo, hi = y0 - dip * f, y1 + dip * .6 * f; e = 1 if 0 < i < nv - 1 else 0
            r = np.interp((lo + (hi - lo) * s), [.10, .145, .22, .30, .372], [.064, .055, .058, .068, .070]) + extra + flare * s + bulge * math.sin(math.pi * s) - (0 if e else .014)
            P[i, j] = [x0 + math.sin(th) * r * .97, lo + (hi - lo) * s, z0 + math.cos(th) * r * 1.03]
    v, t = grid(P, True); return v, orient(v, t, lambda c: c * [0, 1, 0] + [x0, 0, z0])
def cuff(low): return boot_ring(low, .302, .378, .009, .012, .030)
def ankle_strap(low): return boot_ring(low, .150, .176, .006, .002, .0, -.060, .003)

def wrap(low):                         # left forearm: cloth bands wound to the wrist
    nu, nv = (18, 12) if low else (140, 200); P = np.zeros((nv, nu, 3)); x0, x1 = .535, .700
    prof = [[ray((x, ARM_Y, ARM_Z), (0, math.cos(2 * math.pi * j / nu), math.sin(2 * math.pi * j / nu)), .1) for j in range(nu)] for x in np.linspace(x0, x1, 8)]
    prof = np.array(prof); prof = (prof + np.roll(prof, 1, 1) + np.roll(prof, -1, 1)) / 3
    for i in range(nv):
        s = i / (nv - 1); x = x0 + (x1 - x0) * s
        for j in range(nu):
            th = 2 * math.pi * j / nu; k = (s * 5.0 + .25 * math.sin(th) + .10 * math.sin(2 * th + 1)) % 1.0
            r = np.interp(s * 7, range(8), prof[:, j]) + .010 + .0050 * (1 - k) ** .7 * (0 < s < 1) - (.008 if i in (0, nv - 1) else 0)
            P[i, j] = [x, ARM_Y + math.cos(th) * r, ARM_Z + math.sin(th) * r]
    v, t = grid(P, True); return v, orient(v, t, lambda c: c * [1, 0, 0] + [0, ARM_Y, ARM_Z])
def sleeve_cuff(low):                  # turned-back jacket cuff
    out = []
    for s in (1, -1):
        nu, nv = (20, 6) if low else (160, 30); P = np.zeros((nv, nu, 3))
        for j in range(nu):
            th = 2 * math.pi * j / nu; d = np.array([0, math.cos(th), math.sin(th)])
            r0 = ray((s * .375, ARM_Y, ARM_Z), d, .14)
            for i in range(nv):
                q = i / (nv - 1); x = SLEEVE_END + .008 - .050 * q + .010 * math.cos(th) * q
                off = np.interp(x, [.34, SLEEVE_END], [.043, .0505]) + .012 * max(0, -math.cos(th)) + .0085
                P[i, j] = np.array([s * x, ARM_Y, ARM_Z]) + d * (r0 + off - (.016 if i in (0, nv - 1) else 0))
        v, t = grid(P, True); out.append((v, orient(v, t, lambda c: c * [1, 0, 0] + [0, ARM_Y, ARM_Z])))
    return join(out)

def mirror(m): v, t = m; return v * [-1, 1, 1], t[:, ::-1]

# ------------------------------------------------------------------------------------------------ Ridge School pieces
def wrap_x(y, side):                   # the two wrap edges: 0 = the outer panel (wearer's right shoulder to the left hip), 1 = the inner one
    a = np.interp(y, [.90, 1.05, 1.28, 1.44, 1.50], [.155, .128, .048, -.050, -.088]) + .010 * np.sin(np.clip((y - 1.05) / .45, 0, 1) * np.pi)
    return a if side == 0 else -np.interp(y, [.90, 1.05, 1.28, 1.44, 1.50], [.110, .090, .010, -.062, -.088])
def edge_a(p): return (wrap_x(p[:, 1], 0) - p[:, 0]) * .88
def edge_b(p): return (p[:, 0] - wrap_x(p[:, 1], 1)) * .88
FRONT = lambda p: p[:, 2] > -.035
def gi_open(p): return np.where(FRONT(p), np.maximum(edge_a(p), edge_b(p)), back_neck(p))
def back_neck(p): return np.maximum(neck_hole(p, .090, .088), (1.525 - p[:, 1]) * .9)
def armhole(p):                        # sleeveless: wide stiff shoulders, cut deep under the arm
    ax, y = np.abs(p[:, 0]), p[:, 1]; return np.where(y > 1.30, .226 - .030 * (1 - ss(1.30, 1.42, y)) - ax, .3 - ax)
BORDER = .036
def border_a(p): e = np.where(FRONT(p), edge_a(p), back_neck(p)); return np.minimum(np.minimum(e, BORDER - e), np.where(p[:, 1] > .98, 1.0, -1.0))
def border_b(p): e = edge_b(p); return np.where(FRONT(p) & (p[:, 1] > 1.2), np.minimum(np.minimum(e, BORDER - e), .012 - edge_a(p)), np.where(FRONT(p), -1.0, np.minimum(back_neck(p), BORDER - back_neck(p))))
GI_FOLDS = [(.200, 1.330, .085, 1.235, .017, .010, .12), (.185, 1.250, .070, 1.150, .016, .010, .10), (.150, 1.085, .060, 1.175, .015, .009, -.12)]
def gi_fold(p):
    ax = np.abs(p[:, 0]); off = np.where(p[:, 2] < -.03, .014, 0); return fold(ax + off, p[:, 1] + np.where(p[:, 0] > 0, 0, .013) - off, GI_FOLDS)
def gi_off(p, n):
    y, ax = p[:, 1], np.abs(p[:, 0]); wing = ss(.150, .222, ax) * ss(1.38, 1.47, y)
    return .022 + .018 * ss(1.03, 1.09, y) * (1 - ss(1.10, 1.24, y)) + .022 * wing
def ridge_pants_off(p, n): a = pants_off(p, n); return a * (1 - .55 * ss(.74, .86, p[:, 1])) + .014 * ss(.42, .55, p[:, 1]) * (1 - ss(.72, .92, p[:, 1])) * np.clip(1.3 - np.clip(-n[:, 0] * np.sign(p[:, 0]), 0, 1), .3, 1)
def turtle_top(p): return 1.576 + .25 * np.clip(-p[:, 2] - .01, -.03, .08)
def turtle_off(p, n): return .0055 + .004 * ss(-.030, -.012, p[:, 1] - turtle_top(p))
def turtle_cut(p): return np.where(p[:, 1] > 1.44, turtle_top(p) - p[:, 1], np.where(p[:, 2] > 0, .15 - np.abs(p[:, 0]), -1.0))
def turtle_side(p): return np.where(p[:, 1] > 1.44, np.interp(p[:, 1], [1.44, 1.52, 1.555], [.21, .140, .098]) - np.hypot(p[:, 0], p[:, 2] + .045), 1.0)

def panel(low, a0, a1, hem, flare, off=.040, y_top=1.0):
    """One stiff cloth panel hanging from the sash between two angles (degrees); hem(k) = height of its lower edge."""
    nu, nv = (9, 7) if low else (90, 70); P = np.zeros((nv, nu, 3))
    for j in range(nu):
        k = j / (nu - 1); th = math.radians(a0 + (a1 - a0) * k); d = np.array([math.sin(th), 0, math.cos(th)]); h = hem(k)
        r0, r1 = (np.linalg.norm((waist(th, y, 0) - [0, y, -.012])) for y in (.985, .90))
        for i in range(nv):
            q = i / (nv - 1); y = y_top + (h - y_top) * q
            P[i, j] = np.array([0, y, -.012]) + d * (np.interp(y, [.60, .90, .935, .985], [r1 + off + .022 + flare * .30, r1 + off + .012, (r0 * .4 + r1 * .6) + .028, r0 + .020]) + .006 * q * math.sin(k * 9.0))
    v, t = grid(P); return rim(v, orient(v, t, lambda c: c * [0, 1, 0]), .008)
FLAPS = [(-62, 38, lambda k: .815 - .055 * math.sin(k * math.pi * .55), .10, .044), (30, 96, lambda k: .835 - .050 * k, .10, .036), (92, 268, lambda k: .800 - .050 * math.sin(math.pi * k) ** 2, .34, .052), (262, 304, lambda k: .835 - .02 * k, .10, .035)]
def flaps(low): return join([panel(low, *f) for f in FLAPS])

def tabi(low):
    """Soft split-toe boot: the shaft of `boot`, a low flat foot and the big toe parted from the others."""
    v, t = boot(low); g = ss(.070, .100, v[:, 2]) * np.exp(-((v[:, 0] - (LEG_X - .016)) / .0085) ** 2); v = v.copy()
    v[:, 1] -= g * np.maximum(v[:, 1] - .016, 0) * .80; v[:, 2] -= g * .028 * ss(.10, .14, v[:, 2]); big = ss(.08, .13, v[:, 2]) * (v[:, 0] < LEG_X - .016); v[:, 1] += big * .004 * (v[:, 1] > .02)
    v[:, 2] += (v[:, 0] < LEG_X - .016) * ss(.10, .14, v[:, 2]) * .006
    return v, t
def shin_wrap(low):                    # bone-white bands from the instep to below the knee
    nu, nv = (20, 15) if low else (150, 220); P = np.zeros((nv, nu, 3)); y0, y1 = .125, .352
    for i in range(nv):
        s = i / (nv - 1); y = y1 + (y0 - y1) * s
        for j in range(nu):
            th = 2 * math.pi * j / nu; k = (s * 6 + .30 * math.sin(th) + .12 * math.sin(2 * th + .7)) % 1.0
            r = np.interp(y, [.10, .145, .22, .30, .372], [.068, .055, .060, .069, .070]) + .004 + .0055 * (1 - k) ** .7 * (0 < s < 1) - (.010 if i in (0, nv - 1) else 0)
            z0 = np.interp(y, [.12, .16, .22, .30], [-.062, -.060, -.054, -.046]); P[i, j] = [LEG_X + math.sin(th) * r * .96, y, z0 + math.cos(th) * r * 1.03]
    v, t = grid(P, True); return v, orient(v, t, lambda c: np.stack([np.full(len(c), LEG_X), c[:, 1], np.full(len(c), -.053)], 1))
def wristband(low):
    nu, nv = (20, 8) if low else (150, 70); P = np.zeros((nv, nu, 3)); x0, x1 = .560, .705
    prof = np.array([[ray((x, ARM_Y, ARM_Z), (0, math.cos(2 * math.pi * j / nu), math.sin(2 * math.pi * j / nu)), .1) for j in range(nu)] for x in np.linspace(x0, x1, 8)]); prof = (prof + np.roll(prof, 1, 1) + np.roll(prof, -1, 1)) / 3
    for i in range(nv):
        s = i / (nv - 1)
        for j in range(nu):
            th = 2 * math.pi * j / nu; r = np.interp(s * 7, range(8), prof[:, j]) + (.017 if 0 < i < nv - 1 else -.002) + .003 * (1 - s)
            P[i, j] = [x0 + (x1 - x0) * s, ARM_Y + math.cos(th) * r, ARM_Z + math.sin(th) * r]
    v, t = grid(P, True); return v, orient(v, t, lambda c: c * [1, 0, 0] + [0, ARM_Y, ARM_Z])

# ------------------------------------------------------------------------------------------------ Orbit Vanguard pieces
def slant(p, y): return p[:, 1] - (y + .30 * np.minimum(np.abs(p[:, 0]), .13) + .16 * p[:, 0])   # plate edges: a chevron leaning to the sword side
PLATE, LAMES = 1.232, (1.158, 1.090)
def plate_top(p): return 1.440 + .06 * (1 - ss(-.09, .0, p[:, 2])) + .16 * ss(.055, .125, np.abs(p[:, 0])) - p[:, 1]
def plate_side(p): return np.where(p[:, 1] > 1.29, .176 - np.abs(p[:, 0]), .3 - np.abs(p[:, 0]))
def plate_edge(p): return np.minimum(np.minimum(slant(p, PLATE), plate_top(p)), plate_side(p))
def suit_off(p, n): return .0080 + .004 * ss(-.030, -.012, p[:, 1] - turtle_top(p))
def guard(x0, x1, off, low):                 # one overlapping plate of the left shoulder guard, lifting towards the arm
    cut = lambda p: guard_edge(p, x0, x1)
    return shell(low, lambda p, n: off + .022 * ss(x0, x1, p[:, 0]), [cut], .012, None, lambda p: np.minimum(np.minimum(p[:, 0] - x0 + .05, x1 + .05 - p[:, 0]), p[:, 1] - 1.34), True)
def guard_edge(p, x0, x1): return np.minimum(np.minimum(p[:, 0] - x0, x1 - p[:, 0]), (p[:, 1] - 1.418 - .5 * np.maximum(0, p[:, 0] - x1 + .05)) * .9)
GUARDS = {"guard_a": (.118, .232, .040), "guard_b": (.206, .318, .024)}
BELT_Y = (.940, 1.022)
def belt(low):
    nu, nv = (40, 6) if low else (220, 30); P = np.zeros((nv, nu, 3)); y0, y1 = BELT_Y
    for i in range(nv):
        s = i / (nv - 1); y = y0 + (y1 - y0) * s
        for j in range(nu): P[i, j] = waist(2 * math.pi * j / nu, y, .006 if i in (0, nv - 1) else .026 + .008 * math.sin(math.pi * s) ** .4)
    v, t = grid(P, True); return v, orient(v, t, lambda c: c * [0, 1, 0] + [0, 0, -.012])
def clasp(low): return ellipsoid(KNOT + [0, -.010, 0], (.030, .030, .022), 0, low)
def pennant(low):                            # a single cloth hanging from the clasp
    k = KNOT; f = np.array((math.sin(.80), 0, math.cos(.80))); d = np.array([math.cos(.80), 0, -math.sin(.80)])
    return ribbon([k + [0, -.025, 0], k + f * .024 + d * .006 + [0, -.14, 0], k + f * .030 + d * .014 + [0, -.28, 0], k + f * .046 + d * .030 + [0, -.42, 0]], .034, .060, .0035, low, .050, f)
GREAVE = (LEG_X + .010, -.070)               # centred on the calf, which sits behind and outside the shin bone
def greave(low): return boot_ring(low, .180, .345, .024, .012, .030, GREAVE[1], x0=GREAVE[0])

below = lambda y: (lambda p: p[:, 1] - y)
above = lambda y: (lambda p: y - p[:, 1])
WAYFARER = [   # name, palette slot, builder(low), mirrored copy, skin: None = from the body
    ("jacket", JACKET, lambda l: shell(l, jacket_off, [lambda p: neck_hole(p, .098, .094), opening, jacket_hem, sleeve_end], .010, jacket_fold, lambda p: np.minimum(np.minimum(p[:, 1] - 1.03, 1.60 - p[:, 1]), .45 - np.abs(p[:, 0]))), False),
    ("yoke", LEATHER, lambda l: shell(l, lambda p, n: jacket_off(p, n) + .0075, [yoke_edge], .010, None, lambda p: np.minimum(p[:, 1] - 1.40, .36 - np.abs(p[:, 0]))), False),
    ("shirt", SHIRT, lambda l: shell(l, shirt_off, [lambda p: neck_hole(p, .074, .078, -.030), below(1.0), above(1.50), lambda p: np.where((p[:, 1] < 1.20) | (p[:, 2] > .0), .125 + .06 * (p[:, 1] < 1.2) - np.abs(p[:, 0]), -1.0)], .004, shirt_fold, lambda p: np.minimum(np.minimum(p[:, 1] - .97, 1.53 - p[:, 1]), .24 - np.abs(p[:, 0]))), False),
    ("pants", PANTS, lambda l: shell(l, pants_off, [below(.340), above(1.0)], .004, leg_fold, lambda p: np.minimum(p[:, 1] - .30, 1.03 - p[:, 1])), False),
    ("collar", JACKET, collar, False), ("cuffs", TRIM, sleeve_cuff, False),
    ("sash", SASH, sash, False), ("knot", SASH, knot, False), ("tails", SASH, tails, False), ("coat", JACKET, coat_tails, False),
    ("strap", LEATHER, strap, False), ("buckle", TRIM, buckle, False), ("pouch", LEATHER, pouch, False),
    ("boot", BOOTS, boot, True), ("sole", SOLE, sole, True), ("cuff", LEATHER, cuff, True), ("ankle", LEATHER, ankle_strap, True), ("wrap", WRAP, wrap, True),
]

torso = lambda p: np.minimum(np.minimum(p[:, 1] - .95, 1.62 - p[:, 1]), .30 - np.abs(p[:, 0]))
RIDGE = [
    ("gi", JACKET, lambda l: shell(l, gi_off, [gi_open, armhole, below(1.0)], .012, gi_fold, torso), False),
    ("border_a", TRIM, lambda l: shell(l, lambda p, n: gi_off(p, n) + .0085, [border_a], .009, None, torso, True), False),
    ("border_b", TRIM, lambda l: shell(l, lambda p, n: gi_off(p, n) + .0055, [border_b], .008, None, torso, True), False),
    ("turtle", SHIRT, lambda l: shell(l, turtle_off, [turtle_cut, turtle_side], .005, None, lambda p: np.minimum(np.minimum(p[:, 1] - 1.16, 1.63 - p[:, 1]), .2 - np.abs(p[:, 0]))), False),
    ("pants", PANTS, lambda l: shell(l, ridge_pants_off, [below(.330), above(.905)], .004, leg_fold, lambda p: np.minimum(p[:, 1] - .30, 1.03 - p[:, 1])), False),
    ("flaps", JACKET, flaps, False), ("sash", SASH, sash, False), ("knot", SASH, knot, False), ("tails", SASH, tails, False),
    ("boot", BOOTS, tabi, True), ("sole", SOLE, sole, True), ("shin", WRAP, shin_wrap, True), ("wristband", LEATHER, wristband, True),
]
VANGUARD = [
    ("suit", SHIRT, lambda l: shell(l, suit_off, [lambda p: turtle_top(p) - p[:, 1], lambda p: .690 - np.abs(p[:, 0]), below(.955)], .004, None, lambda p: np.minimum(np.minimum(p[:, 1] - .92, 1.64 - p[:, 1]), .73 - np.abs(p[:, 0]))), False),
    ("legs", PANTS, lambda l: shell(l, lambda p, n: .010 + .006 * ss(.55, .70, p[:, 1]) * (1 - ss(.82, .92, p[:, 1])), [below(.300), lambda p: np.where(p[:, 2] > 0, np.minimum(.975, .895 + .9 * np.maximum(np.abs(p[:, 0]) - .045, 0)), .975) - p[:, 1]], .004, None, lambda p: np.minimum(p[:, 1] - .27, 1.0 - p[:, 1])), False),
    ("plate", JACKET, lambda l: shell(l, lambda p, n: .032 + .006 * ss(1.33, 1.23, p[:, 1]), [lambda p: slant(p, PLATE), plate_top, plate_side], .014, None, torso), False),
    ("lame1", LEATHER, lambda l: shell(l, lambda p, n: np.full(len(p), .025), [lambda p: slant(p, LAMES[0]), lambda p: .022 - slant(p, PLATE)], .010, None, torso, True), False),
    ("lame2", LEATHER, lambda l: shell(l, lambda p, n: np.full(len(p), .018), [lambda p: slant(p, LAMES[1]), lambda p: .022 - slant(p, LAMES[0])], .008, None, torso, True), False),
    ("guard_a", JACKET, lambda l: guard(*GUARDS["guard_a"], l), False), ("guard_b", LEATHER, lambda l: guard(*GUARDS["guard_b"], l), False),
    ("flaps", JACKET, flaps, False), ("belt", LEATHER, belt, False), ("knot", TRIM, clasp, False), ("tails", SASH, pennant, False),
    ("boot", BOOTS, boot, True), ("sole", SOLE, sole, True), ("greave", JACKET, greave, True), ("wristband", LEATHER, wristband, True),
]
if OUTFIT == "vanguard": FLAPS = [(-36, 36, lambda k: .800 - .060 * (1 - abs(2 * k - 1)), .10, .034, .958), (42, 122, lambda k: .800 - .035 * math.sin(k * math.pi), .10, .040, .958), (238, 318, lambda k: .800 - .035 * math.sin(k * math.pi), .10, .040, .958)]
PIECES = {"wayfarer": WAYFARER, "ridge": RIDGE, "vanguard": VANGUARD}[OUTFIT]
SHOW_ARM = {"wayfarer": .34, "ridge": .15, "vanguard": .655}[OUTFIT]      # rest |x| from which the bare arm stays visible

# ------------------------------------------------------------------------------------------------ build
def material(o, img):
    m = bpy.data.materials.new(o.name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission"); geo = nt.nodes.new("ShaderNodeNewGeometry")
    add = nt.nodes.new("ShaderNodeVectorMath"); add.operation = "ADD"; add.inputs[1].default_value = (2, 2, 2)
    nt.links.new(geo.outputs["Position"], add.inputs[0]); nt.links.new(add.outputs[0], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
    if img: tx = nt.nodes.new("ShaderNodeTexImage"); tx.name = "bake"; tx.image = img; nt.nodes.active = tx
    o.data.materials.append(m)

highs, lows = [], []
for name, slot, build, mir in PIECES:
    hv, ht = build(False); lv, lt = build(True)
    h = obj_from(name + "_hi", hv, ht); l = obj_from(name, lv, lt)
    for o in (h, l):
        for p in o.data.polygons: p.use_smooth = True
    highs.append(h); lows.append(l)
    print(f"{name}: high {len(ht)} low {len(lt)} tris", flush=True)

bpy.ops.object.select_all(action="DESELECT")
for l in lows: l.select_set(True)
bpy.context.view_layer.objects.active = lows[0]
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0, scale_to_bounds=False)
bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(rotate=True, margin=0.0035, margin_method="FRACTION"); bpy.ops.object.mode_set(mode="OBJECT")

# ------------------------------------------------------------------------------------------------ bakes
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 1; sc.render.threads_mode = "FIXED"; sc.render.threads = 6
bk = sc.render.bake; bk.use_selected_to_active = True; bk.use_clear = False; bk.margin = 0; bk.cage_extrusion = 0.02; bk.max_ray_distance = 0.045
def image(n, col): i = bpy.data.images.new(n, SIZE, SIZE, float_buffer=True, alpha=True); i.colorspace_settings.name = "Non-Color"; i.generated_color = col; return i
I_POS, I_NRM, I_AO = image("pos", (0, 0, 0, 0)), image("nrm", (.5, .5, 1, 0)), image("ao", (1, 1, 1, 0))
for h in highs: material(h, None)
for l in lows: material(l, I_POS)
def bake(kind, img, samples=1):
    sc.cycles.samples = samples
    for k, (h, l) in enumerate(zip(highs, lows)):
        l.data.materials[0].node_tree.nodes["bake"].image = img
        for o in highs + lows: o.hide_render = kind != "AO" and o not in (h, l) or (o in lows and o is not l); o.select_set(False)
        h.select_set(True); l.select_set(True); bpy.context.view_layer.objects.active = l
        bpy.ops.object.bake(type=kind)
    a = np.empty(SIZE * SIZE * 4, np.float32); img.pixels.foreach_get(a); return a.reshape(SIZE, SIZE, 4)
body = obj_from("body", MALE["v"], MALE["tri"])
sc.world = bpy.data.worlds.new("w"); sc.world.light_settings.distance = .09
pos = bake("EMIT", I_POS); nrm = bake("NORMAL", I_NRM); print("baked normals", flush=True)
ao = bake("AO", I_AO, 24)[..., 0]; print("baked ao", flush=True)

# which piece owns each texel (rasterise the low UVs)
owner = np.full((SIZE, SIZE), -1, np.int8)
for k, l in enumerate(lows):
    l.data.calc_loop_triangles(); uv = np.empty(len(l.data.loops) * 2); l.data.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2) * SIZE
    for lt in l.data.loop_triangles:
        a, b, c = uv[list(lt.loops)]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int).clip(0); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int).clip(0, SIZE)
        X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9 or X.size == 0: continue
        u = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / d; w = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / d
        m = (u >= -.01) & (w >= -.01) & (u + w <= 1.01); owner[y0:y1, x0:x1][m] = k
names = [p[0] for p in PIECES]

# ------------------------------------------------------------------------------------------------ paint: R shade, G ink, B accent
P3 = pos[..., :3].reshape(-1, 3) - 2; own = owner.reshape(-1); hit = pos[..., 3].reshape(-1) > .5; aof = ao.reshape(-1)
shade, ink, accent = np.ones(len(own)), np.zeros(len(own)), np.zeros(len(own))
PX = .0016                                            # soft edge of painted lines (m)
def line(d, w): return 1 - ss(w - PX * .5, w + PX * .5, np.abs(d))
def band(d, a, b): return ss(a - PX * .5, a + PX * .5, d) * (1 - ss(b - PX * .5, b + PX * .5, d))
def form_of(p):                                       # garment point -> the form point it was pushed out from (cut lines live there)
    q = np.array([FORM_BVH.find_nearest(Vector(x))[0][:] for x in p]); return q
def star(u, v, r, waist_=.20):                        # the Wayfarer compass: a tall four-point star with a short diagonal one behind
    a = np.arctan2(v, u); rr = np.hypot(u, v)
    def pts(a, r): k = np.abs(((a / (np.pi / 2) + .5) % 1) - .5) * 2; return r * waist_ / (waist_ + k * (1 - waist_)) * (1 - .0 * k) * np.where(True, 1, 1) * (1 - .55 * k ** .5 * .0)
    big = rr - pts(a, r * (1 + .28 * np.abs(np.sin(a)) ** 6)); small = rr - pts(a + np.pi / 4, r * .52)
    return np.minimum(big, small)
def poly(u, v, pts):                                  # signed distance to a polygon (negative inside)
    d = np.full(len(u), 9.0); s = np.ones(len(u)); n = len(pts)
    for i in range(n):
        ax_, ay = pts[i]; bx, by = pts[i - 1]; ex, ey = bx - ax_, by - ay; wx, wy = u - ax_, v - ay; h = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1)
        d = np.minimum(d, np.hypot(wx - ex * h, wy - ey * h)); c1, c2, c3 = v >= ay, v < by, ex * wy > ey * wx; s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return d * s
def ridge_mark(u, v, r):
    """Our own mountain-and-comet mark: a split two-peak ridge under a comet arcing over it. Signed distance, r = half width."""
    u, v = u / r, v / r
    big = poly(u, v, [(-.95, -.62), (-.18, .42), (.10, .04), (-.12, -.16), (.06, -.62)]); small = poly(u, v, [(.20, -.62), (.06, -.22), (.42, .16), (.98, -.62)])
    a = np.arctan2(v + .55, u - .05); q = np.hypot(u - .05, v + .55); k = np.clip((a - .62) / 1.75, 0, 1); tail = np.maximum(np.abs(q - 1.30) - .115 * (1 - k) ** .8, np.maximum(.62 - a, a - 2.37) * q)
    hx, hy = .05 + 1.30 * math.cos(.62), -.55 + 1.30 * math.sin(.62); aa = np.arctan2(v - hy, u - hx); rr = np.hypot(u - hx, v - hy); head = rr - .19 * (1 + .55 * np.abs(((aa / (np.pi / 2) + .15) % 1) - .5))
    return np.minimum(np.minimum(big, small), np.minimum(tail, head)) * r

def orbit_mark(u, v, r):
    """Our own Orbit Vanguard mark: a ringed world with one moon. Signed distance, r = half width."""
    a, b = (u * .9 + v * .42) / r, (v * .9 - u * .42) / r; world = np.hypot(a, b) - .44
    ring = np.abs(np.hypot(a, b / .36) - .95) * .40 - .055; ring = np.where((b > 0) & (world < .10), 1.0, ring)
    return np.minimum(np.minimum(np.where((b < 0) & (ring < .07), 1.0, world), ring), np.hypot(a - .42, b - .72) - .13) * r

for k, name in enumerate(names):
    m = np.where((own == k) & hit)[0]
    if not len(m): print("no texels", name); continue
    p = P3[m]; s, g, c = np.ones(len(m)), np.zeros(len(m)), np.zeros(len(m)); ax = np.abs(p[:, 0]); y = p[:, 1]; z = p[:, 2]
    if name == "pants":
        f = leg_fold(form_of(p))[1]; s -= .42 * f; a, _ = leg_chart(p)
        g = np.maximum(g, line((a - 1.62) * .1, .0011) * (y > .40))                      # side seam
    elif name == "jacket":
        q = form_of(p); s -= .42 * jacket_fold(q)[1]
        edge = np.minimum(opening(q), np.where(np.abs(q[:, 0]) < .24, jacket_hem(q), 1)); c = band(edge, .0045, .0165); g = np.maximum(line(edge - .0045, .0010), line(edge - .0165, .0010))
        back = (z < -.02) & (ax < .16); e = star(p[:, 0], y - 1.315, .066); ring = np.abs(np.hypot(p[:, 0], y - 1.315) - .080) - .0042
        e = np.minimum(np.where(np.abs(np.sin(2 * np.arctan2(y - 1.315, p[:, 0]))) > .30, ring, 1), e)
        c = np.where(back, np.maximum(c, 1 - ss(-PX, 0, e)), c); g = np.where(back, np.maximum(g, line(e - .0010, .0014)), g)
        g = np.maximum(g, line(ax - .232 + .02 * (1.46 - y), .0011) * (y > 1.33) * (y < 1.62))   # armhole seam
    elif name == "shirt":
        s -= .42 * shirt_fold(form_of(p))[1]; d = (p[:, 0] + (y - 1.25) * .42); fr = z > .02
        c = band(d, .0, .010) * fr * (y > 1.0); g = np.maximum(line(d, .0011), line(d - .010, .0009)) * fr
    elif name == "yoke":
        q = form_of(p); e = yoke_edge(q); g = line(e - .010, .0011); c = band(np.hypot(ax - .262, z + .068), 0, .0075); g = np.maximum(g, line(np.hypot(ax - .262, z + .068) - .0075, .0011))
    elif name == "coat":
        th = np.arctan2(ax, z + .012); kk = (np.degrees(th) - 62) / 111; hem = .660 - .115 * ss(0, 1, kk) ** 1.3 - .012 * (1 - np.abs(2 * kk - 1)); r = np.hypot(p[:, 0], z + .012)
        e = np.minimum(y - hem, np.minimum(kk, 1 - kk) * np.radians(111) * r); c = band(e, .006, .021); g = np.maximum(line(e - .006, .0010), line(e - .021, .0010))
        s -= .35 * ss(.72, .80, np.cos(kk * np.pi * 3.2 + .6 + 1.2)) * ss(.96, .84, y) if False else .35 * (np.sin(kk * np.pi * 3.2 + .6) < -.72) * (y < .93)
    elif name == "collar":
        th = np.arctan2(p[:, 0], z + .036); f = .5 + .5 * np.cos(th); q = (y - np.array([COLLAR_SEAT(math.sin(a) * .100, -.036 + math.cos(a) * .096) for a in th])) / (.062 + .016 * f ** 2); c = band(q, .80, .97) ; g = line((q - .80) * .06, .0010)
    elif name in ("sash", "knot", "tails"):
        if name == "sash":
            th = np.arctan2(p[:, 0], z + .012); w = (y - SASH_Y[0]) / (SASH_Y[1] - SASH_Y[0]) * 3 + .35 * np.sin(th - .5); d = np.abs(w - np.round(w)) * .034; g = line(d, .0016); s -= .34 * band(np.where(w > np.round(w), d, 1), 0, .0075)
        if name == "tails": e = np.minimum(np.abs(y - (KNOT[1] - .305)), 1); 
    elif name == "wrap":
        th = np.arctan2(z - ARM_Z, y - ARM_Y); w = (ax - .535) / .165 * 5 + .25 * np.sin(th) + .10 * np.sin(2 * th + 1); fr = w % 1; d = np.minimum(fr, 1 - fr) * .033; g = line(d, .0013); s -= .34 * band((1 - fr) * .033, 0, .0085)
    elif name == "boot":
        # panel lines: a front seam, the toe cap and the heel counter
        cap = z - (.074 - (ax - LEG_X) ** 2 * 7); g = line(cap, .0013) * (y < .12); heel = z + .072 + (y - .06) * .35; g = np.maximum(g, line(heel, .0012) * (y < .14))
        d1 = y - (.232 + .05 * (z + .05)); d2 = y - (.205 + .05 * (z + .05)); fr = (z < -.03); s -= .40 * np.maximum(band(d1, 0, .0075), band(d2, 0, .006)) * fr
    elif name == "cuff":
        th = np.arctan2(ax - LEG_X, z + .046); f = np.maximum(0, np.cos(th)) ** 3; e = y - (.302 - .030 * f); c = band(e, .008, .017); g = np.maximum(line(e - .008, .0010), line(e - .017, .0010))
    elif name == "pouch":
        g = line(y - .932 + 6 * (z + .03) ** 2, .0014); c = band(np.hypot(y - .925, z - P3[m][:, 2].mean()), 0, .008)
    if name == "knot" and OUTFIT == "ridge": g = 1 - ss(.34, .44, aof[m])      # inked where its loops meet
    if name == "gi":
        q = form_of(p); s -= .42 * gi_fold(q)[1]; back = z < -.04
        e = np.where(back, ridge_mark(-p[:, 0], y - 1.285, .098), np.where((z > .02) & (p[:, 0] > 0), ridge_mark(p[:, 0] - .118, y - 1.372, .026), 1.0)); c = 1 - ss(-PX, 0, e); g = line(e - .0010, np.where(back, .0015, .0009)) * (e < .01)
        h = armhole(q); g = np.maximum(g, line(h - .012, .0011) * (y > 1.25) * (ax > .12))                     # stitched armhole hem
    elif name in ("border_a", "border_b"):
        q = form_of(p); e = np.where(FRONT(q), edge_a(q) if name == "border_a" else edge_b(q), back_neck(q)); g = line(e - BORDER * .5, .0009)
    elif name == "turtle": g = line(y - turtle_top(p) + .026, .0010)
    elif name == "flaps":
        th = np.degrees(np.arctan2(p[:, 0], z + .012)) % 360; e = np.full(len(m), 1.0)
        for (a0, a1, hem, *_) in FLAPS:
            kk = ((th - a0) % 360) / (a1 - a0); h = np.array([hem(x) for x in np.clip(kk, 0, 1)]); e = np.where(kk <= 1, np.minimum(e, np.maximum(y - h, 0)), e)
        c = band(e, .007, .021); g = np.maximum(line(e - .007, .0010), line(e - .021, .0010))
    elif name == "shin":
        th = np.arctan2(p[:, 0] - LEG_X, z + .053); w = (.352 - y) / .227 * 6 + .30 * np.sin(th) + .12 * np.sin(2 * th + .7); fr = w % 1; g = line(np.minimum(fr, 1 - fr) * .038, .0013); s -= .34 * band((1 - fr) * .038, 0, .0085)
    elif name == "wristband": e = np.minimum(ax - .560, .705 - ax); c = band(e, .010, .026); g = np.maximum(line(e - .010, .0010), line(e - .026, .0010))
    if name == "boot" and OUTFIT == "ridge": s[:] = 1; g = line(p[:, 0] - (LEG_X - .016), .0016) * (z > .068) * (y > .012); g = np.maximum(g, line(z - .010 - (ax - LEG_X) ** 2 * 8 + (y - .08) * .3, .0011) * (y > .03))
    if name == "plate":
        q = form_of(p); e = plate_edge(q); c = band(e, .006, .015); g = np.maximum(line(e - .006, .0010), line(e - .015, .0010)); f = (e > .016)
        g = np.maximum(g, line(p[:, 0] * .86 + (y - 1.33) * .5 - .015, .0013) * f * (z > -.02))                 # the breast is two plates meeting on a slant
        o = np.where(z < -.04, orbit_mark(-p[:, 0], y - 1.355, .074), np.where((z > .02) & (p[:, 0] < 0), orbit_mark(p[:, 0] + .088, y - 1.372, .024), 1.0)); c = np.maximum(c, 1 - ss(-PX, 0, o)); g = np.maximum(g, line(o - .0010, .0012) * (o < .01))
    elif name in ("lame1", "lame2"):
        q = form_of(p); e = slant(q, LAMES[name == "lame2"]); g = np.maximum(line(e - .009, .0011), line(ax - .070, .0012) * (e > .009)); s -= .34 * band(e, .0095, .0150)
    elif name in GUARDS:
        q = form_of(p); e = guard_edge(q, *GUARDS[name][:2]); c = band(e, .006, .015); g = np.maximum(line(e - .006, .0010), line(e - .015, .0010))
    elif name == "suit":
        g = np.maximum(line(y - turtle_top(p) + .026, .0010), np.maximum(line(ax - .400, .0011), line(ax - .455, .0011)) * (ax > .3)); c = band(y - turtle_top(p), -.026, .02)
    elif name == "legs": a, _ = leg_chart(p); g = np.maximum(line((a - 1.62) * .1, .0011), line(y - .640 - .10 * np.cos(a), .0012))
    elif name == "belt":
        th = np.arctan2(p[:, 0], z + .012); e = np.minimum(y - BELT_Y[0], BELT_Y[1] - y); g = np.maximum(line(e - .014, .0010), line(((th * 2.6 / np.pi * 4) % 1 - .5) * .035, .0011) * (e > .014))
    elif name == "greave": f = np.maximum(0, np.cos(np.arctan2(ax - GREAVE[0], z - GREAVE[1]))) ** 3; e = np.minimum(y - .180 + .030 * f, .350 - y + .018 * f); c = band(e, .008, .018); g = np.maximum(np.maximum(line(e - .008, .0010), line(e - .018, .0010)), line(ax - GREAVE[0], .0012) * (z > 0) * (e > .018))
    occ = np.where(aof[m] < .56, .62, 1.0); soft = .62 + .38 * ss(.50, .62, aof[m])      # contact shadows as a flat painted tone, not a gradient
    shade[m] = np.minimum(s, 1) * soft; ink[m] = g; accent[m] = c

# ------------------------------------------------------------------------------------------------ dilate and save
def dilate(img, mask, it=10):
    img, mask = img.copy(), mask.copy()
    for _ in range(it):
        acc = np.zeros_like(img); cnt = np.zeros(mask.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            r = np.roll(mask, (dy, dx), (0, 1)); acc += np.roll(img, (dy, dx), (0, 1)) * r[..., None]; cnt += r
        new = ~mask & (cnt > 0); img[new] = acc[new] / cnt[new][:, None]; mask |= new
    return img
mask = hit.reshape(SIZE, SIZE) & (owner >= 0)
def save(name, rgb, size=SIZE):
    rgb = rgb.reshape(size, SIZE // size, size, SIZE // size, 3).mean((1, 3)); i = bpy.data.images.new(name, size, size); i.colorspace_settings.name = "Non-Color"
    a = np.ones((size, size, 4), np.float32); a[..., :3] = rgb; i.pixels.foreach_set(a.ravel()); i.filepath_raw = f"{WORK}/{name}.png"; i.file_format = "PNG"; i.save()
base = np.zeros((SIZE, SIZE, 3)); base[..., 0] = 1
det = np.stack([shade, ink, accent], -1).reshape(SIZE, SIZE, 3); det[~mask] = base[~mask]
save(OUTFIT + "_detail", dilate(det, mask))
n3 = nrm[..., :3].astype(float); n3[~mask] = (.5, .5, 1); save(OUTFIT + "_normal", dilate(n3, mask), SIZE // 2)
print("coverage %.2f" % mask.mean(), flush=True)

# ------------------------------------------------------------------------------------------------ export: male mesh, female fit, skin
def soup(l):
    """Per-corner vertices merged by (position, uv)."""
    me = l.data; me.calc_loop_triangles(); uv = np.empty(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); vi = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", vi)
    key = np.round(np.column_stack([vi, uv * 8192])).astype(np.int64); u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
    t = np.array([list(lt.loops) for lt in me.loop_triangles]); vn = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("normal", vn)
    return co[vi[first]], vn.reshape(-1, 3)[vi[first]], uv[first], inv[t], vi[first]

acc = {k: [] for k in ("v", "n", "uv", "slot", "t", "g", "piece")}; base_i = base_g = 0
for (name, slot, _, mir), l in zip(PIECES, lows):
    v, n, uv, t, g = soup(l)
    for flip in ((False, True) if mir else (False,)):
        f = np.array([-1, 1, 1]) if flip else 1
        acc["v"].append(v * f); acc["n"].append(n * f); acc["uv"].append(uv); acc["slot"].append(np.full(len(v), slot)); acc["piece"].append(np.full(len(v), names.index(name)))
        acc["t"].append((t[:, ::-1] if flip else t) + base_i); acc["g"].append(g + base_g); base_i += len(v); base_g += g.max() + 1
V, N, UV, SLOT, PIECE, T, G = (np.concatenate(acc[k]) for k in ("v", "n", "uv", "slot", "piece", "t", "g"))
ng = G.max() + 1; GV = np.zeros((ng, 3)); GV[G] = V; GP = np.zeros(ng, int); GP[G] = PIECE; GT = G[T]
tri, bc = nearest(MALE, GV); W = interp(MALE, tri, bc, MALE["W"]); J = MALE["names"]
own_rest = interp(MALE, tri, bc, MALE["rest"]) - interp(MALE, tri, bc, MALE["v"])
idx = lambda *n: [names.index(x) for x in n if x in names]; is_ = lambda n: GP == (names.index(n) if n in names else -1)
W = np.where(np.isin(GP, idx("jacket", "pants", "shirt", "yoke", "gi", "border_a", "border_b", "flaps", "coat", "suit", "legs", "plate", "lame1", "lame2", "guard_a", "guard_b"))[:, None], smooth(W, GT, 6), W)   # looser cloth bends over a longer stretch
def rigid(pieces, **w):
    m = np.isin(GP, idx(*pieces)); W[m] = 0
    for b, x in w.items(): W[m, J.index("DEF-" + b.replace("_", ".") if b != "spine1" else "DEF-spine.001")] = x
rigid(("sash", "belt", "knot", "tails", "pouch"), hips=1.0)
m = is_("collar"); W[m] = 0; W[m, J.index("DEF-spine.003")] = .8; W[m, J.index("DEF-neck")] = .2
m = np.isin(GP, idx("strap", "buckle")); W[m] = 0; W[m, J.index("DEF-spine.003")] = .55; W[m, J.index("DEF-spine.002")] = .45
fz = ss(.03, .075, GV[:, 2]); side = GV[:, 0] > 0
for nm in ("sole", "boot"):
    m = is_(nm); low = m & (GV[:, 1] < .125); W[low] = 0
    for sd, sel in (("L", side), ("R", ~side)): W[low & sel, J.index("DEF-foot." + sd)] = (1 - fz)[low & sel]; W[low & sel, J.index("DEF-toe." + sd)] = fz[low & sel]
m = is_("flaps"); th = np.arctan2(GV[:, 0], GV[:, 2] + .012); q = np.clip((1.0 - GV[:, 1]) / .45, 0, 1); k = .92 * ss(.06, .5, q); left = ss(-.42, .42, np.sin(th))
B = W.copy(); W[m] = 0; W[m, J.index("DEF-hips")] = (1 - k)[m]; W[m, J.index("DEF-thigh.L")] = (k * left)[m]; W[m, J.index("DEF-thigh.R")] = (k * (1 - left))[m]
f = ss(.15, .55, np.abs(np.sin(th)))[:, None]; W[m] = (W * (1 - f) + B * f)[m]        # over the thighs the panels follow the leg like the trousers
order = np.argsort(-W, 1)[:, :4]; top = np.take_along_axis(W, order, 1); top[top < .004] = 0; top /= top.sum(1, keepdims=True)

FEMALE = load_body("hero_female")
def fit(body):
    """Carries the garments from the male body to another one: matching rest-space points, a smoothed warp, then a clearance pass."""
    rb = BVHTree.FromPolygons([Vector(p) for p in body["rest"]], body["tri"].tolist())
    rest = interp(MALE, tri, bc, MALE["rest"]); mv = interp(MALE, tri, bc, MALE["v"]); tgt = np.zeros_like(rest)
    for i, r in enumerate(rest):
        loc, _, f, _ = rb.find_nearest(Vector(r)); a, b, c = body["rest"][body["tri"][f]]; M = np.column_stack([b - a, c - a]); s = np.linalg.lstsq(M, np.array(loc) - a, rcond=None)[0]
        w = np.clip([1 - s.sum(), s[0], s[1]], 0, 1); w /= w.sum(); tgt[i] = w @ body["v"][body["tri"][f]]
    d = tgt - mv
    # smooth over neighbours in space, across pieces, so layers keep their order
    from mathutils.kdtree import KDTree
    kd = KDTree(len(GV)); [kd.insert(Vector(p), i) for i, p in enumerate(GV)]; kd.balance()
    nb = [[j for _, j, _ in kd.find_n(Vector(p), 24)] for p in GV]
    for _ in range(14): d = d[nb].mean(1)
    out = GV + d
    fn = normals(body["v"], body["tri"])
    FLOOR = np.where(np.isin(GP, idx("turtle", "shirt", "suit", "legs")), .004, np.where(np.isin(GP, idx("border_a", "border_b", "yoke", "strap", "sash", "knot", "plate", "lame1", "guard_a", "guard_b", "belt")), .017, np.where(is_("greave"), .020, np.where(is_("coat"), np.interp(GV[:, 1], [.90, .945], [.036, .010]), .010))))
    for _ in range(6):
        push = np.zeros_like(out); 
        for i, p in enumerate(out):
            loc, _, f, _ = body["bvh"].find_nearest(Vector(p)); nn = fn[body["tri"][f]].mean(0); nn /= np.linalg.norm(nn); gap = (p - np.array(loc)) @ nn
            if gap < FLOOR[i] and GP[i] not in idx("sole", "boot"): push[i] = nn * (FLOOR[i] - gap)
        if np.abs(push).max() < 1e-4: break
        out += push * .6 + push[nb].mean(1) * .6
    t2, b2 = nearest(body, out)
    return out, interp(body, t2, b2, body["rest"]) - interp(body, t2, b2, body["v"])
smooth_rest = lambda r: smooth(r, GT, 10)
out = {"names": J, "pieces": names, "tri": T[:, ::-1].ravel().tolist(), "uv": np.round(np.column_stack([UV[:, 0], 1 - UV[:, 1]]), 5).ravel().tolist(), "slot": SLOT.tolist(), "piece": PIECE.tolist(),
       "bones": order[G].ravel().tolist(), "weights": np.round(top[G], 4).ravel().tolist(), "show_arm": SHOW_ARM, "bodies": {}}
def pack(v, off, female):
    n = normals(v, GT)[G] if female else N
    out["bodies"]["hero_female" if female else "hero_male"] = {"v": np.round(v[G], 5).ravel().tolist(), "n": np.round(n, 4).ravel().tolist(), "rest": np.round((v + smooth_rest(off))[G], 5).ravel().tolist()}
pack(GV, own_rest, False); fv, fo = fit(FEMALE); pack(fv, fo, True)
fk = fv[(GP == names.index("knot"))].mean(0); out["bodies"]["hero_female"]["knot"] = fk.tolist(); out["bodies"]["hero_male"]["knot"] = GV[(GP == names.index("knot"))].mean(0).tolist()
json.dump(out, open(f"{WORK}/{OUTFIT}.json", "w")); print("exported", len(V), "verts", len(T), "tris", flush=True)
