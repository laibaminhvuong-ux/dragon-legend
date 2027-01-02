"""Heads and arm growths of the Majin race's player bodies (task J9): one original silhouette per form, for the slim and the fat line.
blender -b --factory-startup -t 6 -P tools/blender/char_majin.py -- <work>   then tools_bake_majin.gd --in=<work>
Space = Hair's head space (skull centre about (0, .05, -.008), +Z the face, +X the wearer's left); arm growths in the body's rest space.
Every piece is a set of fleshy limbs (rings with their own radius) and lumps, fused by a voxel remesh, relaxed and thinned out.
Vertex colour: R how far out the growth it is (0 root .. 1 tip), G groove (0 .. 1), B occlusion.
"""
import sys, json, math
import bpy, bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

WORK = sys.argv[sys.argv.index("--") + 1]
C, R = np.array([0, .050, -.008]), np.array([.108, .112, .119])
V = lambda *a: np.array(a, float)
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
def scalp(az, pol, k=.9):             # degrees: az 0 = face, 90 = wearer's left; pol 0 = crown
    a, p = math.radians(az), math.radians(pol); return C + R * k * V(math.sin(p) * math.sin(a), math.cos(p), math.sin(p) * math.cos(a))

def spline(P, n):
    """Catmull-Rom through the points, n samples."""
    P = np.array(P, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for s in np.linspace(0, len(P) - 1 - 1e-6, n):
        i = int(s); t = s - i; a, b, c, d = Q[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)

class Piece:
    def __init__(s): s.bm, s.ref = bmesh.new(), []
    def limb(s, pts, radii, flat=1.0, up=(0, 1, 0), rings=0, depth=.10, n=44, tone=(0, 1), seg=16):
        """A tapering limb through pts; radii follow its length; flat < 1 squashes the section along `up`; rings = grooves round it."""
        P = spline(pts, n); T = np.linspace(0, 1, n); r = np.interp(T, np.linspace(0, 1, len(radii)), radii); last = None; rows = []
        for i, t in enumerate(T):
            tg = unit(P[min(i + 1, n - 1)] - P[max(i - 1, 0)]); u = np.array(up, float) if last is None else last; u = unit(u - tg * (u @ tg)); last = u; sd = np.cross(tg, u)
            g = .5 - .5 * math.cos(t * rings * 2 * math.pi) if rings and t > .12 else 1.0; q = r[i] * (1 - depth * (1 - g) ** 3)
            row = []
            for j in range(seg):
                a = 2 * math.pi * j / seg; p = P[i] + sd * math.cos(a) * q + u * math.sin(a) * q * flat; row.append(s.bm.verts.new(p)); s.ref.append((p, tone[0] + (tone[1] - tone[0]) * t, (1 - g) ** 3))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for j in range(seg): s.bm.faces.new([a[j], a[(j + 1) % seg], b[(j + 1) % seg], b[j]])
        for row, p, k in ((rows[0], P[0], tone[0]), (rows[-1], P[-1] + unit(P[-1] - P[-2]) * r[-1] * .6, tone[1])):
            c = s.bm.verts.new(p); s.ref.append((p, k, 0))
            for j in range(seg): s.bm.faces.new([row[j], row[(j + 1) % seg], c])
    def web(s, a, b, end, thick, tone=(0, .8), nu=12, nv=26):
        """Skin stretched between two limbs (same number of points); end(q) = how far up it reaches, q from a to b."""
        G = []
        for z in (thick, -thick):
            G.append([])
            for j in range(nu + 1):
                q = j / nu; m = np.array(a) * (1 - q) + np.array(b) * q; row = []
                for i in range(nv + 1):
                    u = i / nv * end(q); x = u * (len(m) - 1); k = min(int(x), len(m) - 2); p = m[k] + (m[k + 1] - m[k]) * (x - k) + V(0, 0, z * (1 - .5 * i / nv)); row.append(s.bm.verts.new(p)); s.ref.append((p, tone[0] + (tone[1] - tone[0]) * u, 0))
                G[-1].append(row)
        F, K = G
        for j in range(nu):
            for i in range(nv): s.bm.faces.new([F[j][i], F[j + 1][i], F[j + 1][i + 1], F[j][i + 1]]); s.bm.faces.new([K[j][i], K[j][i + 1], K[j + 1][i + 1], K[j + 1][i]])
            for i in (0, nv): s.bm.faces.new([F[j][i], F[j + 1][i], K[j + 1][i], K[j][i]])
        for j in (0, nu):
            for i in range(nv): s.bm.faces.new([F[j][i], F[j][i + 1], K[j][i + 1], K[j][i]])
    def lump(s, c, r, tone=0, pleats=0, depth=.1, nu=40, nv=20, shape=lambda t: 1.0):
        """An ellipsoid; pleats = folds running from pole to pole."""
        rows = []
        for i in range(1, nv):
            th = math.pi * i / nv; row = []
            for j in range(nu):
                a = 2 * math.pi * j / nu; f = (.5 - .5 * math.cos(a * pleats)) if pleats else 1.0; k = (1 - depth * (1 - f) ** 2 * math.sin(th)) * shape(th / math.pi)
                p = np.array(c) + np.array(r) * V(math.sin(th) * math.sin(a) * k, math.cos(th), math.sin(th) * math.cos(a) * k); row.append(s.bm.verts.new(p)); s.ref.append((p, tone, (1 - f) ** 3))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for j in range(nu): s.bm.faces.new([a[j], a[(j + 1) % nu], b[(j + 1) % nu], b[j]])
        for row, q in ((rows[0], 1), (rows[-1], -1)):
            p = np.array(c) + V(0, r[1] * q, 0); v = s.bm.verts.new(p); s.ref.append((p, tone, 0))
            for j in range(nu): s.bm.faces.new([row[j], row[(j + 1) % nu], v])
    def done(s, tris, voxel=.0034, smooth=5):
        bmesh.ops.recalc_face_normals(s.bm, faces=s.bm.faces); me = bpy.data.meshes.new("p"); s.bm.to_mesh(me); ob = bpy.data.objects.new("p", me); bpy.context.collection.objects.link(ob)
        m = ob.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel; m = ob.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = smooth
        full = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); full.calc_loop_triangles(); n0 = len(full.loop_triangles)
        m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1, tris / n0); m.use_collapse_triangulate = True
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); me.calc_loop_triangles()
        v = np.array([x.co[:] for x in me.vertices]); n = np.array([x.vector[:] for x in me.vertex_normals]); t = np.array([x.vertices[:] for x in me.loop_triangles])
        kd = KDTree(len(s.ref)); [kd.insert(Vector(p), i) for i, (p, _, _) in enumerate(s.ref)]; kd.balance()
        col = []; bvh = BVHTree.FromPolygons([Vector(p) for p in v], t.tolist()); rays = np.random.default_rng(1).normal(size=(40, 3)); rays /= np.linalg.norm(rays, axis=1, keepdims=True)
        for p, m in zip(v, n):
            near = kd.find_n(Vector(p), 5); w = np.array([1 / (d + 1e-4) for _, _, d in near]); w /= w.sum(); k = sum(s.ref[i][1] * q for (_, i, _), q in zip(near, w)); g = sum(s.ref[i][2] * q for (_, i, _), q in zip(near, w))
            d = rays * np.where(rays @ m < 0, -1, 1)[:, None] + V(0, .35, 0) + m * .15; hit = sum(bvh.ray_cast(Vector(p + m * .003), Vector(unit(x)), .06)[0] is not None for x in d); col.append((np.clip(k, 0, 1), np.clip(g, 0, 1), 1 - hit / 40, 1))
        return {"v": np.round(v, 5).ravel().tolist(), "n": np.round(n, 4).ravel().tolist(), "c": np.round(col, 3).ravel().tolist(), "tri": t[:, ::-1].ravel().tolist()}

mir = lambda s, P: [V(p[0] * s, p[1], p[2]) for p in P]

def slim_base():
    """Two long flat petals drooping from the crown, a small bud between them."""
    p = Piece()
    for s in (1, -1):
        p.limb(mir(s, [scalp(70, 30, .8), (.090, .190, -.02), (.170, .185, -.045), (.222, .105, -.065), (.232, .000, -.060), (.208, -.085, -.035)]), [.042, .036, .042, .056, .050, .006], .34, (0, 0, 1), 0, 0)
    p.limb([scalp(0, 20, .8), (0, .175, .035), (0, .205, .055), (0, .212, .085)], [.030, .020, .017, .008], 1, (0, 0, 1), 0, 0, 24)
    return p.done(2400)

def slim_super():
    """A standing sail: seven thin spines fanned from ear to ear, swept back, skin stretched between them."""
    p = Piece(); tips = []
    for k in range(-3, 4):
        a = math.radians(k * 24); L = .285 - .030 * abs(k); d = V(math.sin(a), math.cos(a), 0); L *= 1.12; root = C + V(d[0] * .070, d[1] * .078, -.010)
        pts = spline([root, root + d * L * .38 + V(0, 0, -.004), root + d * L * .74 + V(0, 0, -.050), root + d * L + V(0, 0, -.135)], 12); tips.append(pts)
        p.limb(pts, [.021, .017, .013, .002], .9, (0, 0, 1), 0, 0, 40)
    for a, b in zip(tips, tips[1:]):        # the webs, scalloped between the spines
        p.web(a, b, lambda q: .94 - .40 * math.sin(math.pi * q) ** .7, .0075)
    p.limb([(-.098, .085, .035), (-.066, .128, .072), (0, .142, .086), (.066, .128, .072), (.098, .085, .035)], [.009, .014, .019, .014, .009], .8, (0, 0, 1), 0, 0, 40, (.1, .1))
    return p.done(3600, .0030, 6)

def slim_kid():
    """The skull itself drawn out into one long soft cone that flops over a shoulder and ends in a ball."""
    p = Piece(); p.lump((0, .080, -.014), (.108, .085, .114))
    p.limb([(0, .110, -.020), (.004, .185, -.030), (.045, .250, -.050), (.120, .255, -.070), (.180, .190, -.080), (.205, .105, -.075)], [.098, .080, .060, .043, .030, .020], 1, (0, 0, 1), 6, .13, 70, (0, .92))
    p.lump((.210, .062, -.073), (.036, .058, .036), 1)
    return p.done(3000)

def slim_pure():
    """A mane of long whips streaming from the brow over the back, two short feelers bent forward."""
    p = Piece()
    for az, pol, L, out, lift in [(0, 14, .74, 0, .15), (50, 30, .68, .13, .12), (-50, 30, .68, -.13, .12), (84, 54, .56, .21, .06), (-84, 54, .56, -.21, .06)]:
        a = scalp(az, pol, .85); up = unit(a - C)
        p.limb([a, a + up * .060 + V(0, .02, -.03), a + V(out * .55, lift * .75, -.15), a + V(out * 1.1, lift * .1 - L * .25, -.235), a + V(out * 1.35, -L * .62, -.235), a + V(out * 1.9, -L * .90, -.33)], [.036, .032, .028, .025, .019, .003], .85, (0, 1, .3), 11, .17, 80)
    for s in (1, -1): p.limb(mir(s, [scalp(24, 36, .85), (.060, .175, .085), (.085, .205, .140), (.080, .180, .185)]), [.018, .014, .011, .003], 1, (0, 1, 0), 0, 0, 26)
    return p.done(4200)

def fat_base():
    """A pleated dumpling knot, its twisted end flopped to one side, and rolled lobes at the ears."""
    p = Piece(); p.lump((0, .150, -.020), (.084, .062, .084), .15, 9, .24, 72, 22)
    p.limb([(0, .175, -.02), (.004, .222, -.02), (.030, .250, -.018), (.064, .243, -.010), (.084, .214, -.002)], [.040, .024, .021, .025, .010], 1, (0, 0, 1), 0, 0, 34, (.3, 1))
    for s in (1, -1): p.limb(mir(s, [(.090, .075, -.01), (.122, .060, -.012), (.134, .020, -.010), (.118, -.018, -.004)]), [.020, .023, .027, .018], .6, (1, 0, 0), 0, 0, 24, (.1, .9))
    return p.done(2800)

def fat_super():
    """A ram's brow: a heavy ridged plate over the skull and two thick ringed lobes out to the sides and up."""
    p = Piece()
    for s in (1, -1): p.limb(mir(s, [(.030, .105, -.01), (.115, .125, -.015), (.190, .118, -.005), (.245, .160, .010), (.255, .235, .020), (.225, .285, .030)]), [.052, .050, .046, .040, .029, .010], .9, (0, 0, 1), 7, .17, 66)
    for x in (0, .034, -.034): p.limb([(x * 1.15, .120, .082), (x, .162, .045), (x, .172, -.02), (x, .150, -.08), (x * .8, .090, -.118)], [.014, .023, .025, .021, .010], .9, (0, 1, 0), 0, 0, 34, (.1, .5))
    return p.done(3400)

def fat_kid():
    """A jelly cap: a wide soft dome with a scalloped, dripping brim, lifted over the face."""
    p = Piece(); n = 11
    p.lump((0, .108, -.022), (.150, .086, .146), .05, 0, 0, 60, 24, lambda t: 1.0 if t < .5 else 1 - (t - .5) * .9)
    for i in range(n):
        a = 2 * math.pi * (i + .5) / n; d = V(math.sin(a), 0, math.cos(a)); c = V(0, .100, -.022) + d * V(.128, 0, .124); face = max(0, math.cos(a)) ** 2; L = (.060 + .022 * (i % 2)) * (1 - .78 * face)
        p.limb([c + V(0, .020 + .014 * face, 0), c + d * .020 + V(0, -.006 + .016 * face, 0), c + d * .026 + V(0, -L * .6 + .012 * face, 0), c + d * .020 + V(0, -L - .010, 0)], [.030, .034, .030, .016], .8, d, 0, 0, 20, (.25, 1))
    p.limb([(0, .165, -.02), (0, .212, -.022), (.006, .232, -.02)], [.030, .018, .024], 1, (0, 0, 1), 0, 0, 20, (.3, 1))
    return p.done(3400)

def fat_pure():
    """A beard of heavy tentacles from the jaw, a ridge of blunt thorns from the brow to the nape."""
    p = Piece()
    for az, L, w in [(34, .200, .022), (-34, .180, .022), (62, .260, .028), (-62, .275, .028), (92, .235, .030), (-92, .220, .030)]:
        a = math.radians(az); d = V(math.sin(a), 0, math.cos(a)); b = V(0, -.022, -.004) + d * V(.082, 0, .078)
        p.limb([b - d * .018, b + d * .032 + V(0, -.018, 0), b + d * .060 + V(0, -L * .45, 0), b + d * .062 + V(0, -L * .85, .004), b + d * .105 + V(d[2] * .02, -L, .006)], [w * .9, w, w * .88, w * .62, .004], .95, (0, .2, 1), 7, .17, 46)
    for pol, h, w in [(-38, .070, .030), (-10, .120, .040), (22, .150, .044), (55, .135, .042), (88, .095, .036)]:
        t = math.radians(pol); d = V(0, math.cos(t), -math.sin(t)); b = C + R * .88 * d
        p.limb([b, b + d * h * .55 + V(0, .004, -.012), b + d * h + V(0, .004, -.040)], [w, w * .74, w * .16], .85, (1, 0, 0), 0, 0, 20, (0, 1))
    return p.done(4200)

def arm(kind):
    """Growths at the left elbow, pointing back when the arm hangs (rest pose: arm along +X at y 1.44, z -.066)."""
    p = Piece(); y, z = 1.44, -.066
    if kind == "blade": p.limb([(.60, y, z - .012), (.545, y, z - .060), (.455, y, z - .125), (.350, y, z - .165)], [.014, .040, .034, .003], .36, (0, 1, 0), 0, 0, 30)
    if kind == "thorn":
        for x, h in ((.585, .070), (.50, .120)): p.limb([(x, y, z - .010), (x - .010, y, z - .055), (x - .05, y, z - .055 - h * .6), (x - .085, y, z - .055 - h)], [.030, .024, .014, .002], .8, (0, 1, 0), 0, 0, 24)
    if kind == "knob":
        for x, r in ((.60, .019), (.545, .024), (.485, .029)): p.limb([(x, y, z - .020), (x - .004, y, z - .052), (x - .008, y, z - .070)], [r * 1.15, r * 1.1, r * .7], .95, (0, 1, 0), 0, 0, 16)
    return p.done(700)

out = {f.__name__: f() for f in (slim_base, slim_super, slim_kid, slim_pure, fat_base, fat_super, fat_kid, fat_pure)}
out.update({"arm_" + k: arm(k) for k in ("blade", "thorn", "knob")})
json.dump(out, open(f"{WORK}/majin.json", "w")); print({k: len(v["tri"]) // 3 for k, v in out.items()})
