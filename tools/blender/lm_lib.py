# Modelling kit for the landmark models (lm_models.py). Game axes: x right, y up, z = the front; metres; y of a part = its foot.
# Every corner carries what world/shaders/landmark_kit.gdshader reads: COLOR = tint + (kind * 8 + glow) / 255, UV = metres / 3,
# UV2.x = ambient occlusion baked by Cycles. No materials or images are exported.
import bpy, json, math, os, random, struct
import numpy as np
from contextlib import contextmanager
from mathutils import Matrix, Vector as V, noise
from mathutils.geometry import tessellate_polygon
KINDS = "plaster stone brick plank timber tile thatch panel enamel gold rock leaf paving crystal shell concrete glass dark light water cloth".split()
TAU = math.tau; sin, cos, pi = math.sin, math.cos, math.pi
def hexc(h): return ((h >> 16 & 255) / 255, (h >> 8 & 255) / 255, (h & 255) / 255)
def lerp(a, b, t): return a + (b - a) * t
def cuts(a, b, near=0.9, far=6.0):
    """Grid lines from a to b: close to both ends (for the baked shade), wide apart between."""
    L = b - a
    if L < near * 1.6: return [a, b]
    if L < near * 3: return [a, (a + b) / 2, b]
    n = max(1, round((L - 2 * near) / far)); return [a] + [a + near + (L - 2 * near) * i / n for i in range(n + 1)] + [b]

def pack(path):
    """Rewrites a one-mesh .glb with small attribute types and no repeated vertices (32 bytes each instead of 48)."""
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); raw = b[28 + n:]
    def get(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(raw, t, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    pr = j["meshes"][0]["primitives"][0]; A = pr["attributes"]; pad = lambda q: np.pad(q, ((0, 0), (0, 4 - q.shape[1])))
    pos = np.round(get(A["POSITION"]), 4).astype("<f4") + 0; nor = pad(np.round(get(A["NORMAL"]) * 127).astype("i1")); uv = np.round(get(A["TEXCOORD_0"]) * 2048).astype("<f4") / np.float32(2048) + 0
    uv2 = pad(np.round(get(A["TEXCOORD_1"]) * 255).astype("u1")); col = np.round(get(A["COLOR_0"]) / 257).astype("u1")
    rows = np.hstack([q.copy().view("u1").reshape(len(pos), -1) for q in (pos, nor, uv, uv2, col)]); _, first, back = np.unique(rows, axis=0, return_index=True, return_inverse=True)
    order = np.argsort(first); rank = np.empty_like(order); rank[order] = np.arange(len(order)); keep = first[order]; idx = rank[back.ravel()][get(pr["indices"]).ravel()].reshape(-1, 3)
    idx = idx[(idx[:, 0] != idx[:, 1]) & (idx[:, 1] != idx[:, 2]) & (idx[:, 0] != idx[:, 2])].ravel().astype("<u2" if len(keep) < 65535 else "<u4")
    pos = pos[keep]; out, views, acc = b"", [], []
    for q, ct, ty, norm in ((pos, 5126, "VEC3", 0), (nor[keep], 5120, "VEC3", 1), (uv[keep], 5126, "VEC2", 0), (uv2[keep], 5121, "VEC2", 1), (col[keep], 5121, "VEC4", 1), (idx, 5123 if idx.dtype == "<u2" else 5125, "SCALAR", 0)):
        d = q.tobytes(); v = dict(buffer=0, byteOffset=len(out), byteLength=len(d), target=34963 if ty == "SCALAR" else 34962)
        if ct in (5120, 5121): v["byteStride"] = 4
        views.append(v); acc.append(dict(bufferView=len(acc), componentType=ct, count=len(q), type=ty, **({"normalized": True} if norm else {}))); out += d + b"\0" * (-len(d) % 4)
    acc[0].update(min=[float(q) for q in pos.min(0)], max=[float(q) for q in pos.max(0)])
    pr["attributes"] = dict(POSITION=0, NORMAL=1, TEXCOORD_0=2, TEXCOORD_1=3, COLOR_0=4); pr["indices"] = 5; j["accessors"], j["bufferViews"], j["buffers"] = acc, views, [dict(byteLength=len(out))]
    j["extensionsUsed"] = ["KHR_mesh_quantization"]      # not "required": Godot reads the types but does not know the name
    h = json.dumps(j, separators=(",", ":")).encode(); h += b" " * (-len(h) % 4)
    with open(path, "wb") as f: f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(h) + len(out), len(h), 0x4E4F534A) + h + struct.pack("<II", len(out), 0x004E4942) + out)

class Model:
    def __init__(s, name, seed=1):
        s.name = name; s.v = []; s.f = []; s.uv = []; s.c = []; s.xf = Matrix.Identity(4); s.r = random.Random(seed); s.fine = 1.0
    @contextmanager
    def at(s, x=0, y=0, z=0, ry=0, rx=0, rz=0, k=1):
        old = s.xf; kk = k if isinstance(k, tuple) else (k, k, k)
        s.xf = old @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rx, 4, 'X') @ Matrix.Rotation(rz, 4, 'Z') @ Matrix.Diagonal((*kk, 1))
        yield s
        s.xf = old
    def ring(s, n, r=0, y=0, off=0, cx=0, cz=0, arc=TAU, skip=()):
        """n places round a circle, each facing out."""
        for i in range(n):
            if i in skip: continue
            a = off + arc * i / (n if arc >= TAU - 1e-6 else max(n - 1, 1))
            with s.at(cx + sin(a) * r, y, cz + cos(a) * r, ry=a): yield i
    def code(s, kind, tint, glow=0):
        return (*(tint if isinstance(tint, tuple) else hexc(tint)), (KINDS.index(kind) * 8 + glow) / 255)
    def add(s, verts, faces, uvs, kind, tint, glow=0):
        b = len(s.v); s.v += [s.xf @ V(p) for p in verts]; c = s.code(kind, tint, glow); flip = s.xf.determinant() < 0
        for f, u in zip(faces, uvs):
            if flip: f, u = f[::-1], u[::-1]
            s.f.append([b + i for i in f]); s.uv += u; s.c += [c] * len(f)
    # --- solids ---
    def box(s, w, h, d, kind, tint, x=0, y=0, z=0, b=None, glow=0, taper=0, uvo=None):
        """Chamfered box standing on y. taper: the top is this much narrower on every side."""
        if b is None: b = 0 if min(w, h, d) < .12 else min(min(w, h, d) * .14, .16)   # a bevel under 2 cm is never seen
        b = min(b, w * .45, h * .45, d * .45); H = (w / 2, h / 2, d / 2)
        ln = [cuts(-H[i] + b, H[i] - b) for i in range(3)]; ou, ov = uvo or (s.r.random(), 0 if kind in ("stone", "brick", "tile", "concrete") else s.r.random())
        vs, fs, us, grid, at = [], [], [], {}, []
        for ax in range(3):
            A, B = [(1, 2), (2, 0), (0, 1)][ax]
            for sg in (1, -1):
                g = {}
                for i, p in enumerate(ln[A]):
                    for j, q in enumerate(ln[B]):
                        c = [0, 0, 0]; c[ax] = H[ax] * sg; c[A] = p; c[B] = q; g[i, j] = len(vs); vs.append(c); at.append(s._buv(c, ax, ou, ov))
                grid[ax, sg] = (g, A, B)
                for i in range(len(ln[A]) - 1):
                    for j in range(len(ln[B]) - 1):
                        f = [g[i, j], g[i + 1, j], g[i + 1, j + 1], g[i, j + 1]]
                        if sg < 0: f.reverse()
                        fs.append(f); us.append([at[k] for k in f])
        def pick(ax, sg, other, osg, k):       # vertex of face (ax,sg) on its edge towards face (other,osg), k-th along
            g, A, B = grid[ax, sg]; last = lambda q: len(ln[q]) - 1
            return g[(last(A) if osg > 0 else 0, k)] if other == A else g[(k, last(B) if osg > 0 else 0)]
        def put(f):
            n = (V(vs[f[1]]) - V(vs[f[0]])).cross(V(vs[f[2]]) - V(vs[f[0]])); m = sum((V(vs[k]) for k in f), V())
            if n.dot(m) < 0: f = f[::-1]
            fs.append(f); us.append([at[k] for k in f])     # shares the faces' own corners: 24 vertices a box, not 96
        for a in range(3 if b else 0):
            o = 3 - a - (a + 1) % 3; e = (a + 1) % 3
            for s1 in (1, -1):
                for s2 in (1, -1):
                    for k in range(len(ln[o]) - 1): put([pick(a, s1, e, s2, k), pick(a, s1, e, s2, k + 1), pick(e, s2, a, s1, k + 1), pick(e, s2, a, s1, k)])
        for sx in (1, -1) if b else ():
            for sy in (1, -1):
                for sz in (1, -1):
                    L = lambda q, sg: len(ln[q]) - 1 if sg > 0 else 0
                    put([pick(0, sx, 1, sy, L(2, sz)), pick(1, sy, 0, sx, L(2, sz)), pick(2, sz, 0, sx, L(1, sy))])
        if taper:
            for p in vs: t = 1 - taper * 2 * (p[1] / h + .5) / min(w, d); p[0] *= t; p[2] *= t
        s.add([(p[0] + x, p[1] + y + h / 2, p[2] + z) for p in vs], fs, us, kind, tint, glow)
    @staticmethod
    def _buv(p, ax, ou, ov): return ((p[0] / 3 + ou, -p[2] / 3 + ov) if ax == 1 else (((-p[2] if ax == 0 else p[0]) / 3 + ou), p[1] / 3 + ov))
    def lathe(s, prof, kind, tint, seg=24, x=0, y=0, z=0, a0=0, arc=TAU, glow=0, flat=False, tiles=None, fine=4.0):
        """Turned solid: prof = [(radius, height)], foot to top, outside. flat: faceted. Long runs are cut for the baked shade."""
        P = [prof[0]]
        for q in prof[1:]:
            L = math.dist(P[-1], q); n = max(1, math.ceil(L / fine - .2)); p = P[-1]; P += [(lerp(p[0], q[0], k / n), lerp(p[1], q[1], k / n)) for k in range(1, n + 1)]
        R = max(p[0] for p in P); around = tiles or max(1, round(TAU * R / 3)); off = 0 if kind in ("tile", "stone", "brick") else s.r.random()
        vs, fs, us, at = [], [], [], []; L = 0
        full = arc >= TAU - 1e-6; cols = seg if full else seg + 1
        for k, (r, h) in enumerate(P):
            if k: L += math.dist(P[k - 1], P[k])
            at.append(L)
            for i in range(cols): a = a0 + arc * i / seg; vs.append((x + sin(a) * r, y + h, z + cos(a) * r))
        for k in range(len(P) - 1):
            for i in range(seg):
                j = (i + 1) % cols; f = [k * cols + i, k * cols + j, (k + 1) * cols + j, (k + 1) * cols + i]; u0, u1 = i / seg * around * arc / TAU + off, (i + 1) / seg * around * arc / TAU + off
                uv = [(u0, at[k] / 3), (u1, at[k] / 3), (u1, at[k + 1] / 3), (u0, at[k + 1] / 3)]
                if P[k][0] < 1e-5: f, uv = f[1:], uv[1:]
                elif P[k + 1][0] < 1e-5: f, uv = f[:3], uv[:3]
                if flat: b = len(vs); vs += [vs[q] for q in f]; f = list(range(b, b + len(f)))
                fs.append(f); us.append(uv)
        s.add(vs, fs, us, kind, tint, glow)
    def tube(s, pts, rad, kind, tint, seg=8, glow=0, squash=1, closed=False, caps=True):
        """Swept round section; rad = number or a function of 0..1."""
        pts = [V(p) for p in pts]; n = len(pts); R = rad if callable(rad) else (lambda t: rad); vs, fs, us = [], [], []; L = 0; nr = None; Rm = max(R(i / max(n - 1, 1)) for i in range(n)); around = max(1, round(TAU * Rm / 3)) if Rm > .3 else .4
        rows = n + (1 if closed else 0)
        for k in range(rows):
            i = k % n; t = ((pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]) - (pts[i - 1] if closed or i else pts[0])).normalized()
            if nr is None: nr = t.orthogonal() if abs(t.y) > .95 else V((0, 1, 0))
            nr = (nr - t * nr.dot(t)).normalized(); bn = t.cross(nr); r = R(min(k / max(rows - 1, 1), 1))
            if k: L += (pts[i] - pts[(k - 1) % n]).length
            vs += [tuple(pts[i] + nr * cos(TAU * q / seg) * r + bn * sin(TAU * q / seg) * r * squash) for q in range(seg)]
            if k:
                for q in range(seg):
                    a, b = (k - 1) * seg + q, (k - 1) * seg + (q + 1) % seg; fs.append([a, b, b + seg, a + seg]); u = lambda qq: qq / seg * around
                    l0 = L - (pts[i] - pts[(k - 1) % n]).length; us.append([(l0 / 3, u(q)), (l0 / 3, u(q + 1)), (L / 3, u(q + 1)), (L / 3, u(q))] if kind != "timber" else [(u(q), l0 / 3), (u(q + 1), l0 / 3), (u(q + 1), L / 3), (u(q), L / 3)])
        if caps and not closed:
            for row, rev in ((0, True), (n - 1, False)):
                f = [row * seg + q for q in range(seg)]; f = f[::-1] if rev else f; fs.append(f); us.append([(cos(TAU * q / seg) * Rm / 3, sin(TAU * q / seg) * Rm / 3) for q in range(seg)])
        s.add(vs, fs, us, kind, tint, glow)
    def hoop(s, r, t, kind, tint, x=0, y=0, z=0, seg=36, sec=8, k=(1, 1), squash=1):
        s.tube([(x + sin(TAU * i / seg) * r * k[0], y, z + cos(TAU * i / seg) * r * k[1]) for i in range(seg)], t, kind, tint, sec, closed=True, squash=squash)
    def ball(s, r, kind, tint, x=0, y=0, z=0, seg=20, k=(1, 1, 1), glow=0, lump=0, freq=1.6, lo=-1.0):
        """Sphere (y = its centre); lump > 0 makes clumps, lo cuts it off below."""
        with s.at(x, y, z, k=k):
            rings = max(4, seg // 2); prof = [(cos(a) * r, sin(a) * r) for a in (lerp(math.asin(max(lo, -1)), pi / 2, i / rings) for i in range(rings + 1))]; prof[-1] = (0, r)
            if lo <= -1: prof[0] = (0, -r)
            n0 = len(s.v); s.lathe(prof, kind, tint, seg, glow=glow, fine=99)
            if lump:
                inv = s.xf.inverted(); o = s.r.random() * 50
                for i in range(n0, len(s.v)): p = inv @ s.v[i]; d = p.normalized(); s.v[i] = s.xf @ (p * (1 + lump * (abs(noise.noise(d * freq + V((o, 0, 0)))) * 2.2 - .4)))
    def plate(s, out, depth, kind, tint, x=0, y=0, z=0, b=.03, glow=0, back=True):
        """2D outline [(x, y)] (counter-clockwise from the front) pulled from z - depth to z, chamfered front edge. back False: it lies on a wall."""
        n = len(out); b = min(b, depth * .8); P = [V((p[0], p[1])) for p in out]; inn = []
        for i in range(n):
            e0, e1 = (P[i] - P[i - 1]).normalized(), (P[(i + 1) % n] - P[i]).normalized(); m = V((-(e0.y + e1.y), e0.x + e1.x)); m = m / max(m.length_squared, .5) * 2 * .5 * 2; inn.append(P[i] + m * b * .5 * 1.0)
        vs = [(p.x, p.y, 0) for p in inn] + [(p.x, p.y, -b) for p in P] + [(p.x, p.y, -depth) for p in P]; fs, us = [], []; o = (s.r.random(), s.r.random())
        for t in tessellate_polygon([[V((*p, 0)) for p in inn]]):
            a, bb, c = t; f = [a, bb, c] if (inn[bb] - inn[a]).cross(inn[c] - inn[a]) > 0 else [a, c, bb]; fs.append(f); us.append([(inn[i].x / 3 + o[0], inn[i].y / 3 + o[1]) for i in f])
            if not back: continue
            f = [i + 2 * n for i in f[::-1]]; fs.append(f); us.append([(-vs[i][0] / 3 + o[0], vs[i][1] / 3 + o[1]) for i in f])
        L = 0
        for i in range(n):
            j = (i + 1) % n; e = (P[j] - P[i]).length / 3
            fs.append([i + n, j + n, j, i]); us.append([(0, 0), (.01, 0), (.01, .01), (0, .01)])
            fs.append([i + 2 * n, j + 2 * n, j + n, i + n]); us.append([(0, L), (0, L + e), (depth / 3, L + e), (depth / 3, L)] if abs(P[j].y - P[i].y) > abs(P[j].x - P[i].x) else [(L, 0), (L + e, 0), (L + e, depth / 3), (L, depth / 3)]); L += e
        s.add([(p[0] + x, p[1] + y, p[2] + z) for p in vs], fs, us, kind, tint, glow)
    def surf(s, fn, nu, nv, kind, tint, thick=0, usize=None, vsize=None, under=None, glow=0):
        """Sheet fn(u, v) -> point, u/v 0..1; its front is where d/du x d/dv points. thick adds an underside and rims."""
        g = [[V(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
        U = usize or sum((g[i + 1][0] - g[i][0]).length for i in range(nu)); W = vsize or sum((g[nu // 2][j + 1] - g[nu // 2][j]).length for j in range(nv)); vs, fs, us = [], [], []; I = lambda i, j: i * (nv + 1) + j
        ou = s.r.random() if kind != "tile" else 0
        for r in g: vs += [tuple(p) for p in r]
        uv = lambda i, j: (i / nu * U / 3 + ou, j / nv * W / 3)
        for i in range(nu):
            for j in range(nv):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if (g[i][j + 1] - g[i + 1][j + 1]).length < 1e-5: q = q[:3]
                elif (g[i][j] - g[i + 1][j]).length < 1e-5: q = q[1:]
                fs.append([I(*p) for p in q]); us.append([uv(*p) for p in q])
        s.add(vs, fs, us, kind, tint, glow)
        if thick:
            N = [[V()] * (nv + 1) for _ in range(nu + 1)]
            for i in range(nu + 1):
                for j in range(nv + 1):
                    a = g[min(i + 1, nu)][j] - g[max(i - 1, 0)][j]; b = g[i][min(j + 1, nv)] - g[i][max(j - 1, 0)]
                    if a.length < 1e-5: a = g[min(i + 1, nu)][max(j - 1, 0)] - g[max(i - 1, 0)][max(j - 1, 0)]
                    N[i][j] = a.cross(b).normalized()
            lo = [[g[i][j] - N[i][j] * thick for j in range(nv + 1)] for i in range(nu + 1)]; uk, ut = under or (kind, tint)
            s.add([tuple(p) for r in lo for p in r], [f[::-1] for f in fs], [u[::-1] for u in us], uk, ut)
            edge = [(i, 0) for i in range(nu + 1)] + [(nu, j) for j in range(1, nv + 1)] + [(i, nv) for i in range(nu - 1, -1, -1)] + [(0, j) for j in range(nv - 1, 0, -1)]; ev, ef, eu = [], [], []
            for k in range(len(edge)):
                a, b = edge[k], edge[(k + 1) % len(edge)]; A, B, C, D = lo[a[0]][a[1]], lo[b[0]][b[1]], g[b[0]][b[1]], g[a[0]][a[1]]
                if (A - B).length < 1e-5: continue
                n = len(ev); ev += [tuple(A), tuple(B), tuple(C), tuple(D)]; ef.append([n, n + 1, n + 2, n + 3]); eu.append([(k * .1, 0), (k * .1 + .1, 0), (k * .1 + .1, .05), (k * .1, .05)])
            s.add(ev, ef, eu, uk, ut)
    # --- architecture ---
    def dome(s, r, h, kind, tint, seg=40, x=0, y=0, z=0, power=2.0, tiles=None, lip=0, glow=0):
        """Dome of radius r and height h; power 2 = round, > 2 boxier, < 2 pointed."""
        n = 12; prof = [(r * max(0, 1 - (i / n) ** power) ** (1 / power), h * i / n) for i in range(n + 1)] if power != 2 else [(r * cos(i / n * pi / 2), h * sin(i / n * pi / 2)) for i in range(n + 1)]; prof[-1] = (0, h)
        if lip: prof = [(r - lip, -lip), (r + lip * .4, -lip * .8), (r + lip * .5, 0)] + prof[1:]
        s.lathe(prof, kind, tint, seg, x, y, z, tiles=tiles, glow=glow)
    def onion(s, r, h, kind, tint, seg=28, x=0, y=0, z=0, finial=0xe0a838):
        """Bulbed dome with a gold spike."""
        P = [(.80, 0), (.96, .08), (1, .2), (.94, .33), (.76, .47), (.50, .60), (.28, .72), (.13, .84), (.05, .95), (0, 1)]
        s.lathe([(a * r, b * h) for a, b in P], kind, tint, seg, x, y, z, fine=1.2)
        s.spike(r * .13, h * .42, x, y + h * .93, z, finial)
    def spike(s, r, h, x=0, y=0, z=0, tint=0xe0a838, seg=10):
        s.lathe([(r * .5, 0), (r * .5, h * .10), (r * 1.5, h * .2), (r * 1.5, h * .27), (r * .5, h * .36), (r * 1.0, h * .45), (r * .45, h * .54), (0, h)], "gold", tint, seg, x, y, z)
    def cone_roof(s, r, h, kind, tint, seg=32, x=0, y=0, z=0, sag=.12, lip=.18, flare=.12, flat=False, spike=0, top=0):
        """Witch-hat roof: thick rounded eave, flared foot, sagging sides."""
        P = [(r - lip * 2, -lip * .3), (r, -lip * .5), (r + lip * .35, 0), (r - lip * .1, lip * .8)]; n = 7
        for i in range(1, n + 1):
            t = i / n; q = lerp(r, top, t) - r * sag * sin(pi * min(1, t * .95)) * (1.2 - t * .4) + flare * 0
            P.append((max(q, top) if i < n else top, lerp(lip * .8, h, t)))
        s.lathe(P, kind, tint, seg, x, y, z, flat=flat, fine=2.2)
        if spike: s.spike(spike * .16, spike, x, y + h - spike * .05, z)
    def hip(s, w, d, h, kind, tint, x=0, y=0, z=0, ridge=None, up=.5, thick=.22, curve=.45, under=None, cap=None, nu=10, nv=8, horns=0):
        """Four curved slopes with lifted corners; w x d = eave to eave. ridge = length of the top along x (0 = pyramid)."""
        ridge = max(0, w - d) if ridge is None else ridge; hx, hz = w / 2, d / 2
        def pt(u, v, side):
            t = u * 2 - 1; ex, ez = lerp(hx, ridge / 2, v), lerp(hz, 0, v); yy = h * (v * (1 - curve) + v * v * curve) + up * abs(t) ** 3.5 * (1 - v) ** 2.2
            q = [(t * ex, ez), (ex, -t * ez), (-t * ex, -ez), (-ex, t * ez)][side]; return (x + q[0], y + yy, z + q[1])
        for sd in range(4): s.surf(lambda u, v: pt(u, v, sd), nu if sd % 2 == 0 else max(4, int(nu * d / w)), nv, kind, tint, thick, under=under)
        ct = cap or tint; r = max(thick * .62, .07)
        for sd in range(4): s.tube([V(pt(1, i / nv, sd)) + V((0, r * .35, 0)) for i in range(nv + 1)], lambda t: r * (1.25 - .35 * t), "enamel", ct, 8)
        if ridge > .05: s.tube([(x - ridge / 2 - r, y + h + r * .6, z), (x + ridge / 2 + r, y + h + r * .6, z)], r * 1.5, "enamel", ct, 8)
        for sd in range(4 if horns else 0): p = V(pt(1, 0, sd)); o = V((p.x - x, 0, p.z - z)).normalized(); s.tube([p + V((0, r * .3, 0)), p + o * horns * .5 + V((0, horns * .25, 0)), p + o * horns * .7 + V((0, horns * .8, 0))], lambda t: r * (1.5 - 1.3 * t), "gold", 0xe0a838, 8)
    def gable(s, w, d, h, kind, tint, x=0, y=0, z=0, over=.5, thick=.24, curve=.25, flick=.0, wall=None, trim=0xf0e6d2, cap=None, sway=0, nu=8, nv=7, under=None):
        """Two slopes, ridge along z; w x d = the walls under it. wall = (kind, tint) fills the ends; trim = the boards on the gable edge."""
        hx = w / 2; k = 1 + over / hx; r = max(thick * .6, .08)
        def pt(u, v, sd):
            zz = lerp(d / 2 + over, -d / 2 - over, u) * sd; a = (1 - v) * k * hx; f = v * k - (k - 1); yy = h * (f - curve * f * (1 - f)) if f > 0 else h * f * (1 - curve) + flick * (f * hx) ** 2
            return (x + sd * a, y + yy - sway * (1 - (2 * u - 1) ** 2) * max(0, v), z + zz)
        for sd in (1, -1): s.surf(lambda u, v: pt(u, v, sd), nu, nv, kind, tint, thick, under=under or ("timber", 0x6a4630))
        s.tube([V(pt(i / nu, 1, 1)) + V((0, r * .3, 0)) for i in range(nu + 1)], r * 1.35, "enamel", cap or tint, 8)
        if trim is not None:
            for e in (0, 1):
                for sd in (1, -1):
                    P = [V(pt(e if sd > 0 else 1 - e, i / nv, sd)) for i in range(nv + 1)]; o = V((0, 0, .05 if e == 0 else -.05)); H = thick * 1.7
                    def bd(u, v, P=P, o=o, e=e): p = P[min(int(round(u * nv)), nv)]; return tuple(p + o + V((0, .05 - H * (v if (e == 0) == (sd > 0) else 1 - v), 0)))
                    s.surf(lambda u, v: bd(u, 1 - v), nv, 1, "enamel", trim, .10)
        if wall:
            n = 8; pr = [(-hx, -thick)] + [(hx, -thick)] + [(hx * (1 - i / n), h * (i / n - curve * i / n * (1 - i / n)) - thick * 1.15) for i in range(1, n + 1)] + [(-hx * (1 - i / n), h * (i / n - curve * i / n * (1 - i / n)) - thick * 1.15) for i in range(n - 1, 0, -1)]
            s.plate(pr, .3, wall[0], wall[1], x, y, z + d / 2, b=.01)
            with s.at(x, y, z - d / 2, ry=pi): s.plate(pr, .3, wall[0], wall[1], b=.01)
    def arch(s, w, h, n=10, pointed=0):
        """Outline of an arched opening, foot at y 0, h to the crown."""
        r = w / 2; y0 = h - r * (1 + pointed); return [(-r, 0), (r, 0)] + [(r * cos(pi * i / n), y0 + r * (1 + pointed) * sin(pi * i / n)) for i in range(n + 1)]
    def frame(s, out, t, depth, kind, tint, z=0, foot=False):
        """A moulding round an outline (the foot edge is left open unless foot)."""
        pts = out[1:] + out[:1] + ([out[1]] if foot else [])
        s.tube([(p[0], p[1], z) for p in pts], t, kind, tint, 6, squash=depth / t)
    def window(s, w, h, x=0, y=0, z=0, arched=False, frame=0xf3ead6, glow=2, bars=(1, 1), sill=True, glass=0x7fb4dc, shutters=None, box=None, hood=None, t=None):
        """Framed window standing proud of a wall whose face is at z (the pane sits 2 cm out)."""
        t = t or max(.05, min(.16, min(w, h) * .075))
        with s.at(x, y, z):
            out = s.arch(w, h, 10 if w > 1.6 else 7) if arched else [(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]; s.plate(out, .06, "glass", glass, z=.03, b=.005, glow=glow, back=False)
            s.frame(out, t, t * 1.2, "enamel", frame, z=.05, foot=True)
            for i in range(bars[0]): s.box(t * .7, h * .96, t * .8, "enamel", frame, -w / 2 + w * (i + 1) / (bars[0] + 1), 0, .05)
            for i in range(bars[1]): s.box(w, t * .7, t * .8, "enamel", frame, 0, h * (i + 1) / (bars[1] + 1) - t * .3, .05)
            if sill: s.box(w + t * 5, t * 1.5, t * 3.6, "enamel", frame, 0, -t * 1.9, t * 1.3)
            if hood: s.surf(lambda u, v: ((u - .5) * (w + .5), h + .42 - .30 * (1 - v), .02 + .5 * (1 - v)), 4, 2, "tile", hood, .07)
            if shutters:
                for sd in (1, -1):
                    with s.at(sd * (w / 2 + w * .24 + t), 0, .04, ry=-sd * .12):
                        s.box(w * .46, h, .06, "plank", shutters)
                        for yy in (.16, .78): s.box(w * .46, h * .07, .05, "enamel", shutters, 0, h * yy, .04)
            if box:
                s.box(w * .95, .24, .28, "timber", 0x7a5030, 0, -.30, .28)
                for i in range(max(3, int(w * 4))): xx = (i / max(3, int(w * 4) - 1) - .5) * w * .85 if w * 4 > 1 else 0; s.ball(.13, "leaf", 0x4c8c34, xx, -.02, .28 + s.r.uniform(-.05, .05), 8, lump=.2); s.ball(.075, "enamel", box, xx + .04, .07 + s.r.uniform(0, .05), .33, 7)
    def door(s, w, h, x=0, y=0, z=0, arched=True, tint=0x8a4a26, frame=0xd8c8a8, fk="stone", iron=0x3a3640, knob=True, light=False, t=.16):
        with s.at(x, y, z):
            out = s.arch(w, h) if arched else [(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]
            s.plate(out, .10, "plank", tint, z=.04, b=.01, back=False); s.frame(out, t, t * 1.4, fk, frame, z=.04)
            for yy in (.2, .62): s.box(w * .82, .10, .05, "panel", iron, 0, h * yy, .06)
            s.box(.05, h * (.98 if not arched else .9), .04, "panel", iron, 0, 0, .05)
            if knob:
                for sd in (1, -1): s.ball(.07, "gold", 0xe0b040, sd * .16, h * .44, .12, 8)
            if light: s.plate(s.arch(w * .42, w * .42), .04, "glass", 0xffd890, y=h * .66, z=.09, b=.004, glow=4)
    def lantern(s, x, y, z, r=.16, tint=0xffd890):
        s.lathe([(r * .5, -r * 1.3), (r, -r), (r * 1.1, 0), (r, r), (r * .5, r * 1.3)], "light", tint, 8, x, y, z, glow=4); s.lathe([(r * 1.35, r * 1.1), (r * .2, r * 1.9), (0, r * 2)], "panel", 0x3a3640, 8, x, y, z); s.lathe([(0, -r * 1.5), (r * .7, -r * 1.35), (r * .7, -r * 1.05)], "panel", 0x3a3640, 8, x, y, z)
    def column(s, r, h, kind, tint, x=0, y=0, z=0, cap=None, seg=16):
        c = cap or tint
        s.lathe([(r * 1.5, 0), (r * 1.5, r * .5), (r * 1.2, r * .7), (r * 1.25, r * .9), (r, r * 1.1)], "enamel", c, seg, x, y, z)
        s.lathe([(r, r * 1.05), (r * 1.05, h * .35), (r * .86, h - r * 1.6)], kind, tint, seg, x, y, z)
        s.lathe([(r * .86, h - r * 1.65), (r * 1.1, h - r * 1.5), (r * .95, h - r * 1.25), (r * 1.5, h - r * .55), (r * 1.55, h), (0, h)], "enamel", c, seg, x, y, z)
    def merlons(s, x0, z0, x1, z1, y, kind, tint, w=1.1, h=1.0, d=.7, gap=.8):
        L = math.hypot(x1 - x0, z1 - z0); n = max(2, int(L / (w + gap)))
        with s.at(x0, y, z0, ry=math.atan2(-(z1 - z0), x1 - x0)):
            for i in range(n): s.box(w, h, d, kind, tint, (i + .5) * L / n)
    def rock(s, r, tint, x=0, y=0, z=0, k=(1, .7, 1), seg=12): s.ball(r, "rock", tint, x, y, z, seg, k, lump=.22, freq=1.3)
    def bush(s, r, x=0, y=0, z=0, tint=0x4e9438, k=(1, .85, 1)):
        for i in range(4): a = i * 2.4 + s.r.random(); q = 0 if i == 0 else r * .55; s.ball(r * (.85 if i == 0 else s.r.uniform(.45, .62)), "leaf", tuple(min(1, c * s.r.uniform(.88, 1.14)) for c in hexc(tint)), x + sin(a) * q, y + r * (.5 if i == 0 else .35), z + cos(a) * q, 12, k, lump=.2, freq=2.4)
    def stairs(s, w, n, rise, run, kind, tint, x=0, y=0, z=0):
        """Steps going up towards -z; z = the foot of the first."""
        for i in range(n): s.box(w, rise * (i + 1), run * (n - i), kind, tint, x, y, z - run * i - run * (n - i) / 2, b=.04)
    def pane(s, R, H, a, da, e0, e1, x=0, y=0, z=0, frame=0xf3ead6, glass=0x58b8c8, glow=2, t=.14, out=1.012, bars=0, kind="glass", rnd=3.0, fk="enamel", nu=8, nv=5):
        """Rounded window lying on a dome (R wide, H high): azimuth a +- da, elevations e0..e1 (radians)."""
        def pt(u, v, o=out):
            uu, vv = u * 2 - 1, v * 2 - 1; q = (1 - abs(vv) ** rnd) ** (1 / rnd) if abs(vv) < 1 else 0; az = a + da * uu * q; el = lerp(e0, e1, v); return V((x + sin(az) * cos(el) * R * o, y + sin(el) * H * o, z + cos(az) * cos(el) * R * o))
        s.surf(lambda u, v: pt(u, v), nu, nv * 2, kind, glass, glow=glow)
        N = 28 if R * da > 1.2 else 20; P = []
        for i in range(N):
            b = TAU * i / N; c, d = cos(b), sin(b); k = (abs(c) ** rnd + abs(d) ** rnd) ** (-1 / rnd); az = a + da * c * k; el = lerp(e0, e1, d * k * .5 + .5); P.append(V((x + sin(az) * cos(el) * R * out, y + sin(el) * H * out, z + cos(az) * cos(el) * R * out)))
        s.tube(P, t, fk, frame, 6, closed=True)
        for i in range(bars): u = (i + 1) / (bars + 1); s.tube([pt(u, v / 4) for v in range(5)], t * .6, fk, frame, 6)
    def meridian(s, R, H, a, e0, e1, t, kind, tint, x=0, y=0, z=0, out=1.0, n=12, seg=8, squash=1):
        s.tube([(x + sin(a) * cos(e) * R * out, y + sin(e) * H * out, z + cos(a) * cos(e) * R * out) for e in (lerp(e0, e1, i / n) for i in range(n + 1))], t, kind, tint, seg, squash=squash)
    def globe_lamp(s, x, z, h=3.0, tint=0xf4efe4): s.lathe([(.22, 0), (.2, .2), (.08, .35), (.07, h - .5), (.2, h - .35), (.2, h - .3)], "enamel", tint, 10, x, 0, z); s.ball(.36, "light", 0xffe6b0, x, h, z, 12, glow=2)
    # --- finishing ---
    def export(s, path, ao=3.0, samples=40, ground=True):
        bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
        me = bpy.data.meshes.new(s.name); me.from_pydata([(p.x, -p.z, p.y) for p in s.v], [], s.f)
        if len(me.polygons) != len(s.f): raise SystemExit("bad faces in " + s.name)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for u in s.uv for c in u]); n = len(me.loops)
        me.polygons.foreach_set("use_smooth", [True] * len(s.f)); me.set_sharp_from_angle(angle=math.radians(61))
        ob = bpy.data.objects.new(s.name, me); sc.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
        sc.render.engine = "CYCLES"; sc.cycles.samples = samples; sc.render.threads_mode = "FIXED"; sc.render.threads = 3; sc.world = bpy.data.worlds.new("w"); sc.world.light_settings.distance = ao; sc.render.bake.target = "VERTEX_COLORS"
        if ground: g = bpy.data.meshes.new("g"); q = 300; g.from_pydata([(-q, -q, -.01), (q, -q, -.01), (q, q, -.01), (-q, q, -.01)], [], [(0, 1, 2, 3)]); go = bpy.data.objects.new("g", g); sc.collection.objects.link(go)
        a = me.color_attributes.new("ao", "FLOAT_COLOR", "CORNER"); me.color_attributes.active_color = a; bpy.ops.object.bake(type="AO")
        d = [0.0] * (n * 4); me.color_attributes["ao"].data.foreach_get("color", d); me.color_attributes.remove(me.color_attributes["ao"])
        nn = [0.0] * (n * 3); me.corner_normals.foreach_get("vector", nn); same = {}   # corners that share a point and a normal share their shade: no bake noise, far fewer vertices
        for i, l in enumerate(me.loops): same.setdefault((l.vertex_index, round(nn[i * 3], 1), round(nn[i * 3 + 1], 1), round(nn[i * 3 + 2], 1)), []).append(i)
        for g in same.values():
            t = sum(d[i * 4] for i in g) / len(g)
            for i in g: d[i * 4] = t
        u2 = me.uv_layers.new(name="UV2"); u2.data.foreach_set("uv", [q for i in range(n) for q in (round(min(1, d[i * 4]), 2), 1.0)])
        me.uv_layers.active_index = 0; me.uv_layers[0].active_render = True
        k = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); k.data.foreach_set("color", [q for c in s.c for q in c]); me.color_attributes.active_color = k; me.color_attributes.render_color_index = 0
        ob.modifiers.new("wn", "WEIGHTED_NORMAL").keep_sharp = True; ob.modifiers.new("tri", "TRIANGULATE").keep_custom_normals = True
        if ground: bpy.data.objects.remove(go)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_tangents=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="NONE", export_yup=True, export_animations=False); pack(path)
        xs = list(zip(*[tuple(p) for p in s.v])); print("MODEL", s.name, sum(len(f) - 2 for f in s.f), "tris", os.path.getsize(path) // 1024, "KB", [(round(min(q), 1), round(max(q), 1)) for q in xs], flush=True)
