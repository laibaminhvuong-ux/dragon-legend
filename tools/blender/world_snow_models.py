# Snow village models (original): snow_cabins.glb (3 cabin variants), snow_props.glb (street props, firs, festival tree).
# Game axes in this file: x right, y up, z = the front of a building. One trim sheet (world_snow_atlas.py) + the bough
# sprite (world_sprites.py); no materials are embedded, world/snow_kit.gd assigns them.
# Vertex colour: r = ambient occlusion (baked by Cycles), g = open to the sky (snow settles), b = tone, a = 1 on logs (tinted per house).
# Each cabin is one mesh that snow_kit.gdshader fits to any footprint in the vertex shader; UV2 says how a vertex moves:
#   x = 100 body (corners and doorway keep their size, the stretch goes between them), 200 roof (scales evenly across),
#   300 drift (body + follows the ground); anything else: a rigid part, UV2 = its anchor (x, z), which follows the walls
# Run: ~/.local/bin/blender -b --factory-startup -t 6 -P tools/blender/world_snow_models.py -- godot/assets/models/snow [cabins|props]
import bpy, sys, os, math, random
from mathutils import Vector, Matrix, noise as mnoise
args = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(args[0]); ONLY = args[1] if len(args) > 1 else ""
S = 2048.0
STRIP = {"loga": (0, 256), "logb": (256, 256), "plank": (512, 320), "stone": (832, 384), "snow": (1216, 192), "beam": (1408, 128)}
CELL = {"end": (0, 1536, 512), "window": (512, 1536, 512), "knit": (1536, 1536, 256), "quilt": (1792, 1536, 256), "rug": (1536, 1792, 256), "burlap": (1792, 1792, 256)}
for i, k in enumerate("iron brass red wine green pine blue cream carrot coal gold purple leather glow ember ice".split()):
    CELL[k] = (1024 + (i % 4) * 128, 1536 + (i // 4) * 128, 128)
V = Vector
rnd = random.Random(7)
def n3(x, y, z=0.0): return mnoise.noise(V((x, y, z)))

class Part:
    """Collects faces with UVs for one exported node. `at` = its anchor (game coords)."""
    def __init__(self, name, at=(0, 0, 0), sky=1.0):
        self.name, self.at, self.sky = name, V(at), sky
        self.v, self.f, self.uv, self.c, self.mat, self.nrm = [], [], [], [], [], {}
        self.m = Matrix.Identity(4); self.material = 0
    def vert(self, p): self.v.append(self.m @ V(p)); return len(self.v) - 1
    def face(self, idx, uvs, tone=0.5, wood=0.0, sky=None):
        self.f.append(tuple(idx)); self.uv.extend(uvs); self.mat.append(self.material)
        self.c.extend([(1.0, self.sky if sky is None else sky, tone, wood)] * len(idx))

    def quad(self, pts, tex, tone=0.5, sky=None, u0=None, wood=0.0):
        """A flat quad a-b-c-d; a-b runs along the strip."""
        a, b, c, d = map(V, pts); ln, ht = (b - a).length, (d - a).length
        self.face([self.vert(p) for p in (a, b, c, d)], rect_uv(tex, ln, ht, u0), tone, wood, sky)

    def box(self, c, size, tex, bev=0.02, rot=None, tone=None, sky=None, ends=None, wood=0.0):
        """Chamfered box; the longest side of each face runs along the strip."""
        h = V(size) * 0.5; b = min(bev, min(h) * 0.6); c = V(c); r = rot or Matrix.Identity(3)
        tone = rnd.uniform(.35, .65) if tone is None else tone; ix = {}; u0 = rnd.random()
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    for ax in range(3):
                        p = [sx * h.x, sy * h.y, sz * h.z]
                        for k in range(3):
                            if k != ax: p[k] -= math.copysign(b, p[k])
                        ix[(sx, sy, sz, ax)] = self.vert(c + r @ V(p))
        loc = lambda k: V([k[i] * (h[i] - (0 if k[3] == i else b)) for i in range(3)])
        def add(keys, tx):
            pts = [loc(k) for k in keys]; n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
            if n.dot(sum(pts, V())) < 0: keys = keys[::-1]; pts = pts[::-1]; n = -n
            ax = max(range(3), key=lambda i: abs(n[i])); o = [i for i in range(3) if i != ax]
            o.sort(key=lambda i: -h[i]); la, lb = o
            uv = [cell_uv(tx, pts_[la] / (2 * h[la]) + .5, pts_[lb] / (2 * h[lb]) + .5) if tx in CELL else strip_uv(tx, pts_[la], pts_[lb], 2 * h[lb], u0 + ax * .31) for pts_ in pts]
            self.face([ix[k] for k in keys], uv, tone, wood, sky)
        long_ax = max(range(3), key=lambda i: h[i])
        for ax in range(3):
            for s in (-1, 1):
                k = [[a, b_] for a, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; keys = []
                for q in k: q.insert(ax, s); keys.append((*q, ax))
                add(keys, ends if ends and ax == long_ax else tex)
        for ax in range(3):   # edges along ax
            o = [i for i in range(3) if i != ax]
            for s1 in (-1, 1):
                for s2 in (-1, 1):
                    keys = []
                    for e, fa in ((-1, o[0]), (1, o[0]), (1, o[1]), (-1, o[1])):
                        q = [0, 0, 0]; q[ax] = e; q[o[0]] = s1; q[o[1]] = s2; keys.append((*q, fa))
                    add(keys, tex)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1): add([(sx, sy, sz, 0), (sx, sy, sz, 1), (sx, sy, sz, 2)], tex)

    def log(self, p0, p1, r, tex=None, sides=10, end="end", taper=0.0, wob=0.04, tone=None, wood=1.0, sky=None, step=1.1):
        """A round log with its own wobble, softened ends and end grain."""
        p0, p1 = V(p0), V(p1); d = p1 - p0; ln = d.length; d.normalize()
        up = V((0, 1, 0)) if abs(d.y) < .9 else V((0, 0, 1)); side = up.cross(d).normalized(); up = d.cross(side)
        tex = tex or rnd.choice(("loga", "logb")); tone = rnd.uniform(.25, .75) if tone is None else tone; sd = rnd.uniform(0, 99); u0 = rnd.random()
        ch = min(.035, r * .3); n = max(1, round((ln - 2 * ch) / step))
        secs = [(0, .84)] + [(ch + (ln - 2 * ch) * i / n, 1) for i in range(n + 1)] + [(ln, .84)]; rings = []
        for t, k in secs:
            ring = []; rr = r * (1 - taper * t / ln)
            for i in range(sides):
                a = math.tau * i / sides; w = 1 + wob * n3(math.cos(a) * 1.3 + sd, math.sin(a) * 1.3, t * .9) * 2
                ring.append(self.vert(p0 + d * t + (up * math.cos(a) + side * math.sin(a)) * rr * w * k))
            rings.append(ring)
        def uvp(i, t): a = i / sides; v = 2 * min(a, 1 - a); y, h = STRIP[tex]; return (u0 + t / 4, 1 - (y + 3 + v * (h - 6)) / S)
        for j in range(len(rings) - 1):
            for i in range(sides):
                k = (i + 1) % sides
                self.face((rings[j][k], rings[j][i], rings[j + 1][i], rings[j + 1][k]), [uvp(i + 1, secs[j][0]), uvp(i, secs[j][0]), uvp(i, secs[j + 1][0]), uvp(i + 1, secs[j + 1][0])], tone, wood, sky)
        for ring, flip in ((rings[0], False), (rings[-1], True)):
            uv = [cell_uv(end, .5 + .40 * math.sin(math.tau * i / sides), .5 + .40 * math.cos(math.tau * i / sides)) for i in range(sides)]
            q = [self.vert(self.m.inverted() @ self.v[i]) for i in ring]
            self.face(q[::-1] if flip else q, uv[::-1] if flip else uv, tone, wood * .4, sky)

    def lathe(self, c, prof, tex, sides=16, tone=.5, lump=0.0, sky=None, squash=(1, 1)):
        """Surface of revolution round y: prof = [(radius, y), ...] bottom to top."""
        c = V(c); rows = []; sd = rnd.uniform(0, 50)
        for r, y in prof:
            row = []
            for i in range(sides):
                a = math.tau * i / sides; q = r * (1 + lump * n3(math.cos(a) * 1.6 + sd, y * 1.8, math.sin(a) * 1.6))
                row.append(self.vert(c + V((math.sin(a) * q * squash[0], y, math.cos(a) * q * squash[1]))))
            rows.append(row)
        y0, y1 = prof[0][1], max(p[1] for p in prof); hh = max(y1 - y0, .01); rm = max(p[0] for p in prof)
        def uv(i, j):
            if tex in CELL: return cell_uv(tex, abs((i / sides * 2) % 2 - 1), min(1, max(0, (prof[j][1] - y0) / hh)))
            return strip_uv(tex, i / sides * math.tau * rm, prof[j][1] - y0 - hh / 2, hh, 0)
        for j in range(len(rows) - 1):
            for i in range(sides):
                k = (i + 1) % sides; self.face((rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i]), [uv(i, j), uv(i + 1, j), uv(i + 1, j + 1), uv(i, j + 1)], tone, 0, sky)
        for row, j, flip in ((rows[0], 0, True), (rows[-1], len(prof) - 1, False)):
            if prof[j][0] > .004: self.face(row[::-1] if flip else row, [uv(i, j) for i in range(sides)], tone, 0, sky)

    def ball(self, c, r, tex, sides=16, rings=9, squash=1.0, lump=0.0, tone=.5, sky=None):
        self.lathe(c, [(max(r * math.sin(math.pi * i / rings), .001), -r * squash * math.cos(math.pi * i / rings)) for i in range(rings + 1)], tex, sides, tone, lump, sky)

    def tube(self, pts, r, tex, sides=6, tone=.5, closed=False, squash=1.0):
        pts = [V(p) for p in pts]; rows = []; L = 0.0; us = []
        for i, p in enumerate(pts):
            a = pts[i - 1] if i or closed else p; b = pts[(i + 1) % len(pts)] if i < len(pts) - 1 or closed else p
            d = (b - a).normalized(); up = V((0, 1, 0)) if abs(d.y) < .95 else V((0, 0, 1)); s = up.cross(d).normalized(); up = d.cross(s)
            rr = r[i] if isinstance(r, (list, tuple)) else r
            rows.append([self.vert(p + (up * math.cos(math.tau * k / sides) + s * math.sin(math.tau * k / sides) * squash) * rr) for k in range(sides)])
            us.append(L); L += (pts[(i + 1) % len(pts)] - p).length
        m = len(pts) if closed else len(pts) - 1
        for j in range(m):
            q = (j + 1) % len(pts)
            for k in range(sides):
                l = (k + 1) % sides
                uv = [cell_uv(tex, abs(us[a] * 2 % 2 - 1), abs(b / sides * 2 - 1)) if tex in CELL else strip_uv(tex, us[a], (abs(b / sides * 2 - 1) - .5) * .2, .2, 0) for a, b in ((j, l), (j, k), (j, k), (j, l))]
                self.face((rows[j][l], rows[j][k], rows[q][k], rows[q][l]), uv, tone)

def cell_uv(tex, u, v):
    x, y, s = CELL[tex]; m = 5 if s < 500 else 2
    return ((x + m + min(1, max(0, u)) * (s - 2 * m)) / S, 1 - (y + m + (1 - min(1, max(0, v))) * (s - 2 * m)) / S)
def strip_uv(tex, u, v, vsize, u0):
    y, h = STRIP[tex]; k = min(512.0, (h - 6) / max(vsize, .001))
    return (u0 + u / 4, 1 - (y + h / 2 - v * k) / S)
def rect_uv(tex, ln, ht, u0=None):
    if tex in CELL: return [cell_uv(tex, *q) for q in ((0, 0), (1, 0), (1, 1), (0, 1))]
    u0 = rnd.random() if u0 is None else u0
    return [strip_uv(tex, u, v, ht, u0) for u, v in ((0, -ht / 2), (ln, -ht / 2), (ln, ht / 2), (0, ht / 2))]
def ry(a): return Matrix.Rotation(a, 3, "Y")
def rx(a): return Matrix.Rotation(a, 3, "X")
def rz(a): return Matrix.Rotation(a, 3, "Z")

# ------------------------------------------------------------------------------------------------ roof and snow
def roof(p, half, rise, y0, z0, z1, over, ridge="z", thick=.34, seed=0.0, cx=0.0, cz=0.0, rafters=True, icicles=True):
    """Gable roof: ridge along local z (z0..z1 with the gable overhang included). half = wall half span, eaves `over` further out."""
    old = p.m.copy()
    p.m = old @ Matrix.Translation((cx, 0, cz)) @ (Matrix.Rotation(math.pi / 2, 4, "Y") if ridge == "x" else Matrix.Identity(4))
    slope = math.atan2(rise, half); D = math.hypot(half, rise) * (half + over) / half; ln = z1 - z0; zm = (z0 + z1) / 2
    for s in (-1, 1):
        d = V((s * math.cos(slope), -math.sin(slope), 0)); n = V((s * math.sin(slope), math.cos(slope), 0)); top = V((0, y0 + rise, 0))
        k = max(1, round(D / .6))   # deck boards run along the ridge
        for i in range(k):
            a, b = top + d * D * i / k, top + d * D * (i + 1) / k
            q = [V((a.x, a.y, z0)), V((a.x, a.y, z1)), V((b.x, b.y, z1)), V((b.x, b.y, z0))]
            p.quad(q if s < 0 else [q[1], q[0], q[3], q[2]], "plank", .3, 0.0)   # underside
        e = top + d * D; r = rz(-s * slope)
        p.box(e + n * .03 + V((0, 0, zm)), (.10, .16, ln), "beam", .02, r)            # fascia
        for z in (z0 + .04, z1 - .04):                                                 # barge boards, crossing at the ridge
            p.box(top + d * (D / 2 - .16) + n * .02 + V((0, 0, z)), (D + .34, .2, .09), "beam", .02, r)
        if rafters:
            m = max(2, round(ln / .85))
            for i in range(m + 1): p.box(top + d * (D - .42) - n * .08 + V((0, 0, z0 + .2 + (ln - .4) * i / m)), (.8, .13, .11), "beam", .015, r, sky=0)
    # the snow blanket: one closed skin over both slopes, thick rounded lips over the eaves and gables
    prof = []; steps = max(3, round((D - .7) / .42))
    lip = [(.03, -.03, 1), (-.08, -.09, 1), (-.17, .02, 1), (-.16, .17, .8), (-.05, .29, .4), (.16, .34, 0)]
    line = [(a, b, l) for a, b, l in lip] + [(.16 + (D - .55) * i / steps, .35, 0) for i in range(1, steps + 1)]
    rows = [(z0 + .02, .0, .0), (z0 - .10, .25, .6), (z0 - .13, .6, 1), (z0 - .03, .92, .8), (z0 + .18, 1, .3)]
    m = max(3, round((ln - .4) / .4)); mid = [(z0 + .2 + (ln - .4) * i / m, 1, 0) for i in range(1, m)]
    rows = rows + mid + [(z1 + z0 - z, k, l) for z, k, l in rows[::-1]]; grid = []
    for z, k, droop in rows:
        row = []
        for s in (-1, 1):
            d = V((s * math.cos(slope), -math.sin(slope), 0)); n = V((s * math.sin(slope), math.cos(slope), 0)); e = V((0, y0 + rise, 0)) + d * D
            pts = []
            for a, b, l in line:
                th = b / .35 * thick * k * (1 + .38 * n3(a * .55 + seed + s * 9, z * .5, 3) + .16 * n3(a * 1.7, z * 1.6 + seed, s * 5)); q = e - d * (a * (k if a < 0 else 1)) + n * th
                q.y -= l * k * (.05 + .22 * max(0, n3(z * .75 + seed, s * 7.0, 1) + .12)); q.y -= droop * .06 * k
                pts.append(V((q.x, q.y, z)))
            if s > 0: pts = pts[::-1]; row.append(V((0, y0 + rise + thick * k * 1.12 / math.cos(slope) * .86, z)))
            row.extend(pts)
        grid.append([p.vert(q) for q in row])
    w = len(grid[0])
    for j in range(len(grid) - 1):
        for i in range(w - 1):
            uv = [((rows[jj][0]) / 4 + .3, 1 - (1220 + abs((ii / w * 4) % 2 - 1) * 184) / S) for jj, ii in ((j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1))]
            p.face((grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]), uv, .5)
    if icicles:
        for s in (-1, 1):
            z = z0 + .15; ex = s * (half + over + .1); ey = y0 + rise - math.sin(slope) * D
            while z < z1 - .1:
                if n3(z * .9 + seed, s * 3.0) > -.12:
                    l = rnd.uniform(.14, .46); dr = .02 + .18 * max(0, n3(z * .75 + seed, s * 7.0, 1) + .12)
                    p.lathe((ex, ey - dr - l + .02, z), [(.004, 0), (.018, l * .4), (.034, l)], "ice", 5, .5, sky=0)
                z += rnd.uniform(.13, .42)
    p.m = old

def gable(p, half, rise, y0, z, face, ridge="z", cx=0.0, cz=0.0):
    """Vertical boards closing a gable triangle at z (face = +1/-1: which way it looks)."""
    old = p.m.copy(); p.m = old @ Matrix.Translation((cx, 0, cz)) @ (Matrix.Rotation(math.pi / 2, 4, "Y") if ridge == "x" else Matrix.Identity(4))
    n = max(2, round(half * 2 / .58)); y, h = STRIP["plank"]
    for i in range(n):
        a, b = -half + 2 * half * i / n, -half + 2 * half * (i + 1) / n; ya, yb = y0 + rise * (1 - abs(a) / half), y0 + rise * (1 - abs(b) / half); u0 = rnd.random(); t = rnd.uniform(.3, .7)
        P = [(a, y0 - .02), (b, y0 - .02), (b, yb), (a, ya)]; uv = [(u0 + q[1] / 4, 1 - (y + 4 + (0 if q[0] == a else 1) * (h - 8)) / S) for q in P]
        if yb - y0 < .001: P, uv = [P[0], P[1], P[3]], [uv[0], uv[1], uv[3]]
        elif ya - y0 < .001: P, uv = P[:3], uv[:3]
        ids = [p.vert((q[0], q[1], z)) for q in P]
        p.face(ids if face > 0 else ids[::-1], uv if face > 0 else uv[::-1], t, .6, sky=.35)
    p.box((0, y0 + .02, z + face * .03), (2 * half + .1, .2, .14), "beam", .02, sky=.3)
    p.m = old

# ------------------------------------------------------------------------------------------------ cabins
WALL, DOOR = .35, 1.9
def window(name, at, yaw, paint):
    """Framed window through a log wall; local +z looks out. Anchor = the wall's centre line."""
    p = Part(name, at); p.m = Matrix.Rotation(yaw, 4, "Y"); W, H = .86, .98
    for z, s in ((.235, 1), (-.235, -1)):
        q = [(-W / 2 * s, -H / 2, z), (W / 2 * s, -H / 2, z), (W / 2 * s, H / 2, z), (-W / 2 * s, H / 2, z)]
        p.face([p.vert(a) for a in q], rect_uv("window", W, H), .5, 0, 0)
    for z, sk in ((.25, .6), (-.25, 0)):
        for s in (-1, 1): p.box((s * (W / 2 + .05), 0, z), (.12, H + .16, .12), "beam", .02, sky=0)
        p.box((0, H / 2 + .07, z), (W + .34, .15, .15), "beam", .02, sky=sk); p.box((0, -H / 2 - .06, z * 1.12), (W + .34, .11, .22), "beam", .02, sky=sk)
    for s in (-1, 1):   # shutters
        c = V((s * (W / 2 + .30), 0, .245)); r = ry(-s * .10)
        p.box(c, (.36, H + .06, .05), paint, .012, r, sky=0)
        for y in (-.3, .3): p.box(c + V((0, y, .035)), (.33, .08, .035), "cream", .01, r, sky=0)
        p.box(c + V((0, 0, .03)), (.07, .5, .03), "cream", .01, r @ rz(s * .5), sky=0)
    p.lathe((0, -H / 2 - .02, .31), [(.5, 0), (.52, .03), (.42, .085), (.2, .11), (.001, .115)], "snow", 14, lump=.12, squash=(1, .26))
    return p

def cabin(tag, w, d, h, ridge, rise, paint, front_over, porch_gable):
    hw, hd = w / 2, d / 2; parts = []; r = .215; e = .30
    b = Part(tag + "_body"); cx, cz = hw - WALL / 2, hd - WALL / 2
    rows = lambda y0: [y0 + .4 * i for i in range(int((h - y0 + .12) / .4) + 1)]
    for y in rows(.44):
        for sg in (-1, 1): b.log((sg * cx, y, -hd - e + rnd.uniform(-.05, .05)), (sg * cx, y, hd + e + rnd.uniform(-.05, .05)), r)
    for y in rows(.24):
        b.log((-hw - e, y, -cz), (hw + e, y, -cz), r)
        if y < 2.5:
            for sg in (-1, 1): b.log((sg * 1.1, y, cz), (sg * (hw + e + rnd.uniform(-.05, .05)), y, cz), r)
        else: b.log((-hw - e, y, cz), (hw + e, y, cz), r)
    for sg in (-1, 1):   # dark core behind the logs: no light through the gaps
        b.box((sg * cx, h / 2, 0), (.16, h, d - .3), "beam", .01, tone=.2, sky=0); 
        sd = hw - 1.12; b.box((sg * (1.12 + sd / 2), h / 2, cz), (sd, h, .16), "beam", .01, tone=.2, sky=0)
    b.box((0, h / 2, -cz), (w - .3, h, .16), "beam", .01, tone=.2, sky=0); b.box((0, (h + 2.5) / 2, cz), (2.3, h - 2.5, .16), "beam", .01, tone=.2, sky=0)
    # stone footing, corner stones, step
    for sg in (-1, 1):
        n = max(3, round(d / 1.2))
        for i in range(n): b.box((sg * (hw + .02), .12, -hd + d * (i + .5) / n), (.34, .62 + rnd.uniform(-.06, .08), d / n + .02), "stone", .07)
        n = max(3, round((hw - 1.0) / 1.1))
        for i in range(n): b.box((sg * (1.0 + (hw - 1.0) * (i + .5) / n), .12, hd + .02), ((hw - 1.0) / n + .02, .6 + rnd.uniform(-.06, .08), .34), "stone", .07)
    n = round(w / 1.2)
    for i in range(n): b.box((-hw + w * (i + .5) / n, .12, -hd - .02), (w / n + .02, .62, .34), "stone", .07)
    b.box((0, -.02, hd + .38), (2.1, .2, .75), "stone", .05); b.box((0, .0, hd - .1), (1.94, .2, .6), "plank", .02, sky=0)
    # door frame: posts just outside the 1.9 m opening, a heavy lintel at 2.3 m
    for sg in (-1, 1): b.box((sg * (DOOR / 2 + .09), 1.22, cz), (.18, 2.3, .56), "beam", .03, sky=.0)
    b.box((0, 2.42, cz + .02), (2.7, .25, .62), "beam", .04, sky=.4)
    # floor and ceiling boards, ceiling beams
    k = max(4, round((d - .7) / .6)); z0 = -hd + WALL
    for i in range(k):
        za, zb = z0 + (d - .7) * i / k, z0 + (d - .7) * (i + 1) / k; X = hw - WALL
        for xa, xb in ((-X, 0), (0, X)):
            b.quad([(xa, .1, zb), (xb, .1, zb), (xb, .1, za), (xa, .1, za)], "plank", sky=0)
            b.quad([(xa, h - .06, za), (xb, h - .06, za), (xb, h - .06, zb), (xa, h - .06, zb)], "plank", .25, sky=0)
    for i in range(4): b.box((0, h - .17, -hd + d * (i + .5) / 4), (w - .6, .2, .18), "beam", .025, sky=0)
    b.box((hw * .0, (2.3 + h) / 2, -hd + .62), (1.0, h - 2.3, .5), "stone", .04, sky=0)   # flue above the hearth
    if ridge == "z" and front_over > .9:   # porch posts and rails
        zp = hd + front_over - .25
        for sg in (-1, 1):
            b.log((sg * (hw - .15), 0, zp), (sg * (hw - .15), h + .12, zp), .15, step=.9); b.log((sg * 1.35, 0, zp), (sg * 1.35, h + .12, zp), .13, step=.9)
            for y in (.5, 1.0): b.log((sg * 1.35, y, zp), (sg * (hw - .15), y, zp), .06, sides=7)
        b.log((-hw - .3, h + .1, zp), (hw + .3, h + .1, zp), .16)
    parts.append(b)
    f = Part(tag + "_roof")
    if ridge == "z":
        roof(f, hw, rise, h + .1, -hd - .7, hd + front_over, .62, "z", seed=w)
        gable(f, hw, rise, h + .1, cz + .1, 1); gable(f, hw, rise, h + .1, -cz - .1, -1); gz, gy = cz + .13, h + .1 + rise * .42
    else:
        roof(f, hd, rise, h + .1, -hw - .65, hw + .65, .62, "x", seed=w + 3)
        gable(f, hd, rise, h + .1, cx + .1, 1, "x"); gable(f, hd, rise, h + .1, -cx - .1, -1, "x"); gz, gy = 0, 0
    if gz:   # round loft window with a star-shaped bar
        f.m = Matrix.Translation((0, gy, gz)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        f.lathe((0, 0, 0), [(.40, 0), (.40, .10), (.30, .12), (.30, .05)], "beam", 16, sky=0); f.lathe((0, 0, 0), [(.31, .055), (.001, .06)], "glow", 16, sky=0)
        f.box((0, .07, 0), (.06, .05, .62), "beam", .01, sky=0); f.box((0, .07, 0), (.62, .05, .06), "beam", .01, sky=0); f.m = Matrix.Identity(4)
    ty = h + .1 + rise   # chimney stack above the ridge, over the hearth at the back
    zc = -hd + .75; yb = ty - (0 if ridge == "z" else rise * (1 - min(1, (hd - .75) / hd))) if ridge == "z" else h + .1 + rise * (1 - abs(zc) / hd)
    top = max(ty + .55, yb + 1.2); hgt = top - yb + .9
    f.box((0, top - hgt / 2, zc), (.86, hgt, .74), "stone", .06, ); f.box((0, top + .04, zc), (1.04, .16, .92), "stone", .05); f.box((0, top + .2, zc), (.5, .22, .42), "coal", .04, sky=0)
    f.lathe((0, top + .10, zc), [(.62, 0), (.66, .07), (.56, .17), (.40, .19), (.33, .12)], "snow", 16, lump=.1, squash=(1, .88)); parts.append(f)
    if porch_gable:   # a small gable roof over the door on brackets
        g = Part(tag + "_fix_porch", (0, 2.55, hd)); roof(g, .95, .75, .28, -.05, 1.25, .32, "z", thick=.24, seed=5, rafters=False)
        gable(g, .95, .75, .28, 1.05, 1)
        for sg in (-1, 1):
            g.box((sg * .98, .22, .62), (.13, .14, 1.25), "beam", .02, sky=0); g.box((sg * .98, -.14, .42), (.1, .1, 1.0), "beam", .02, rx(-.75), sky=0)
        parts.append(g)
    y = 1.5; mx = (1.3 + hw - 1.0) / 2 + .02
    for i, sg in enumerate((-1, 1)): parts.append(window(f"{tag}_fix_wf{i}", (sg * mx, y, cz), 0, paint)); parts.append(window(f"{tag}_fix_ws{i}", (sg * cx, y, hd * .12), sg * math.pi / 2, paint))
    # ---- inside ----
    D_ = Part(tag + "_fix_door", (-DOOR / 2 - .02, .1, hd - WALL), 0); D_.m = Matrix.Rotation(math.radians(82), 4, "Y")   # the leaf stands open, inwards
    for i in range(5): D_.box((.19 + i * .37, 1.1, 0), (.36, 2.16, .07), "plank", .012, tone=.3 + .1 * i)
    for yy in (.45, 1.75): D_.box((.92, yy, .05), (1.7, .14, .05), "beam", .015); D_.box((.35, yy, .085), (.7, .06, .02), "iron", .006)
    D_.lathe((1.66, 1.05, .08), [(.05, -.05), (.05, .05)], "brass", 8); parts.append(D_)
    q = Part(tag + "_fix_hearth", (0, .1, -hd + WALL), 0)
    for sg in (-1, 1): q.box((sg * .72, .6, .3), (.42, 1.2, .62), "stone", .05)
    q.box((0, 1.42, .3), (1.86, .5, .62), "stone", .05); q.box((0, 1.74, .36), (2.1, .12, .8), "beam", .03); q.box((0, 1.98, .27), (1.3, .4, .5), "stone", .05)
    q.box((0, .04, .55), (2.0, .1, 1.1), "stone", .03); q.quad([(-.52, .08, .06), (.52, .08, .06), (.52, 1.2, .06), (-.52, 1.2, .06)], "coal")
    for a, z in ((.25, .35), (-.3, .3), (.05, .42)): q.log((-.34, .17 + abs(a) * .2, z), (.34, .17 + a * .3, z + a * .3), .065, sides=7, wood=0)
    for x, s in ((-.18, .8), (.02, 1.15), (.2, .7)): q.lathe((x, .14, .33), [(.09 * s, 0), (.13 * s, .12 * s), (.08 * s, .3 * s), (.001, .5 * s)], "ember", 8, lump=.3); q.lathe((x, .14, .37), [(.05 * s, 0), (.07 * s, .1 * s), (.001, .28 * s)], "glow", 8)
    for x, t, hh in ((-.7, "red", .2), (-.5, "gold", .14), (.62, "blue", .18)): q.lathe((x, 1.8, .4), [(.05, 0), (.08, hh * .5), (.04, hh)], t, 9)
    parts.append(q)
    q = Part(tag + "_fix_bed", (hw - WALL, .1, -hd + WALL), 0)
    q.box((-.68, .26, 1.1), (1.25, .16, 2.1), "beam", .03); q.box((-.68, .55, .06), (1.3, 1.1, .1), "plank", .03); q.box((-.68, .4, 2.14), (1.3, .7, .1), "plank", .03)
    q.box((-.68, .44, 1.1), (1.12, .24, 1.96), "cream", .08); q.box((-.68, .5, 1.36), (1.2, .22, 1.4), "quilt", .09); q.box((-.68, .62, .38), (.8, .18, .42), "cream", .08); parts.append(q)
    q = Part(tag + "_fix_table", (-hw + 1.6, .1, -hd + 1.75), 0)
    q.box((0, .74, 0), (1.4, .08, .9), "plank", .02)
    for sx in (-.58, .58):
        for sz in (-.34, .34): q.box((sx, .36, sz), (.1, .72, .1), "beam", .02)
    for x, z in ((-.1, .85), (.35, -.8)): q.lathe((x, 0, z), [(.12, 0), (.1, .3), (.2, .36), (.2, .44)], "burlap", 12)
    q.lathe((.3, .78, .05), [(.1, 0), (.1, .03), (.05, .05), (.09, .1), (.1, .22), (.05, .3), (.02, .36)], "glow", 10); q.lathe((.3, .78, .05), [(.12, 0), (.12, .05)], "iron", 10); q.lathe((.3, 1.06, .05), [(.11, 0), (.03, .1)], "iron", 10)
    q.lathe((-.3, .78, .1), [(.05, 0), (.06, .11)], "red", 9); q.lathe((-.35, .78, -.2), [(.05, 0), (.16, .07)], "cream", 12); parts.append(q)
    q = Part(tag + "_fix_shelf", (-hw + WALL, .1, hd * .30), 0)
    q.box((.2, .95, 0), (.36, 1.9, .06), "plank", .01); q.box((.2, .95, -1.2), (.36, 1.9, .06), "plank", .01); q.box((.05, .95, -.6), (.04, 1.9, 1.2), "plank", .01)
    for i, yy in enumerate((.05, .65, 1.25, 1.88)):
        q.box((.2, yy, -.6), (.38, .05, 1.22), "plank", .01)
        if i < 3:
            for j in range(4): q.lathe((.22, yy + .03, -.2 - j * .27), [(.07, 0), (.09, .1), (.08, .2 + .05 * (j % 2)), (.04, .26 + .05 * (j % 2))], ("red", "cream", "green", "gold", "blue", "leather")[(i * 2 + j) % 6], 9)
    parts.append(q)
    q = Part(tag + "_fix_rug", (0, .1, .2), 0); q.box((0, .015, 0), (2.1, .03, 1.4), "rug", .01); parts.append(q)
    # ---- wind-packed snow round the walls, open at the door ----
    q = Part(tag + "_drift"); ring = []; stepm = .45
    def run(a, b_, nrm):
        a, b_ = V(a), V(b_); k_ = max(1, round((b_ - a).length / stepm))
        for i in range(k_): ring.append((a.lerp(b_, i / k_), V(nrm)))
    def corner(c, a0):
        for i in range(4): t = a0 + math.pi / 2 * i / 4; ring.append((V(c), V((math.sin(t), 0, math.cos(t)))))
    run((-hw, 0, hd), (hw, 0, hd), (0, 0, 1)); corner((hw, 0, hd), 0); run((hw, 0, hd), (hw, 0, -hd), (1, 0, 0)); corner((hw, 0, -hd), math.pi / 2)
    run((hw, 0, -hd), (-hw, 0, -hd), (0, 0, -1)); corner((-hw, 0, -hd), math.pi); run((-hw, 0, -hd), (-hw, 0, hd), (-1, 0, 0)); corner((-hw, 0, hd), math.pi * 1.5)
    cols = []
    for a, nn in ring:
        k_ = 1.0
        if nn.z > .5 and a.z > hd - .01: x = abs(a.x); k_ = min(1, max(0, (x - 1.25) / 1.0)); k_ = k_ * k_ * (3 - 2 * k_)
        H = (.42 + .42 * n3(a.x * .33 + w, a.z * .33, nn.x + 2 * nn.z)) ; out = 1.15 + .7 * n3(a.x * .4, a.z * .4 + 9, nn.x)
        pr = [(-.12, H), (.16, H * .97), (.36, H * .74), (.60 * out, H * .42), (.95 * out, H * .16), (1.35 * out, .025), (1.6 * out, -.12)]
        cols.append([q.vert(a + nn * o + V((0, (yy + .12) * k_ - .12, 0))) for o, yy in pr])
    for i in range(len(cols)):
        j = (i + 1) % len(cols)
        for k_ in range(6): q.face((cols[i][k_ + 1], cols[j][k_ + 1], cols[j][k_], cols[i][k_]), [(i_ * .11, 1 - (1225 + kk * 26) / S) for i_, kk in ((i, k_ + 1), (i + 1, k_ + 1), (i + 1, k_), (i, k_))], .5)
    parts.append(q); return parts

# ------------------------------------------------------------------------------------------------ street props
def props():
    out = []
    # lamp: iron post, a crook towards +z, a six-sided lantern with a snow cap (light at y 4.1, z 0.62)
    p = Part("lamp"); out.append(p)
    p.lathe((0, 0, 0), [(.30, -.1), (.30, .12), (.22, .2), (.20, .5), (.12, .62), (.085, .8), (.08, 2.6), (.11, 2.64), (.11, 2.72), (.075, 2.78), (.06, 4.3), (.1, 4.36), (.001, 4.5)], "iron", 10)
    p.tube([(0, 3.9, 0), (0, 4.45, .08), (0, 4.72, .32), (0, 4.70, .56), (0, 4.58, .62)], .04, "iron"); p.tube([(0, 3.7, .03), (0, 4.05, .26), (0, 4.5, .2)], .025, "iron", 5)
    p.lathe((0, 3.72, .62), [(.05, 0), (.19, .06), (.24, .14)], "iron", 6); p.lathe((0, 3.86, .62), [(.18, 0), (.25, .52)], "glow", 6, sky=0)
    for i in range(6): a = math.tau * i / 6; p.tube([(math.sin(a) * .2, 3.85, .62 + math.cos(a) * .2), (math.sin(a) * .27, 4.4, .62 + math.cos(a) * .27)], .022, "iron", 4)
    p.lathe((0, 4.37, .62), [(.33, 0), (.33, .04), (.10, .2), (.05, .28)], "iron", 6); p.lathe((0, 4.40, .62), [(.34, 0), (.36, .05), (.26, .16), (.10, .24), (.001, .25)], "snow", 12, lump=.12)
    p.lathe((0, 0, 0), [(.75, -.1), (.55, .06), (.3, .2), (.1, .26)], "snow", 14, lump=.25)
    p = Part("wreath"); out.append(p)   # hangs on the lamp post, facing +z
    for i in range(46):
        a = math.tau * i / 46; r0 = V((math.cos(a), math.sin(a), 0)); 
        for j in range(3):
            t = a + rnd.uniform(-.1, .1); c = V((math.cos(t) * .44, math.sin(t) * .44, 0)); dd = (r0 * rnd.uniform(-.7, .9) + V((-r0.y, r0.x, 0)) * .8 + V((0, 0, rnd.uniform(.0, .8)))).normalized()
            p.tube([c, c + dd * .10, c + dd * .19], [.035, .03, .002], ("pine", "green", "green")[j], 4)
    for i in range(9): a = math.tau * (i + .5) / 9; p.ball((math.cos(a) * .44, math.sin(a) * .44, .13), .05, "red", 8, 5)
    for s in (-1, 1): p.tube([(0, -.42, .16), (s * .16, -.33, .2), (s * .28, -.42, .18), (s * .15, -.5, .2), (0, -.42, .16)], .05, "red", 5); p.tube([(0, -.44, .16), (s * .1, -.62, .18), (s * .16, -.82, .14)], .045, "wine", 5)
    p.ball((0, -.42, .2), .07, "red", 8, 5)
    # snowman
    p = Part("snowman"); out.append(p)
    p.lathe((0, 0, 0), [(1.5, -.1), (1.15, .06), (.8, .2)], "snow", 20, lump=.25)
    p.ball((0, .74, 0), .86, "snow", 24, 14, .92, .10); p.ball((0, 1.95, 0), .63, "snow", 22, 12, .95, .09); p.ball((0, 2.86, .02), .46, "snow", 20, 12, .97, .06)
    for s in (-1, 1):
        p.ball((s * .16, 2.98, .43), .062, "coal", 9, 6); p.tube([(s * .5, 2.05, 0), (s * .85, 2.3, .05), (s * 1.25, 2.42, .12)], [.05, .04, .03], "leather", 6)
        for a in (-.5, .1, .7): p.tube([(s * 1.22, 2.41, .12), (s * (1.22 + .24 * math.cos(a)), 2.42 + .24 * math.sin(a), .14)], [.026, .01], "leather", 5)
        p.tube([(s * .10, 3.09, .42), (s * .24, 3.12, .39)], .018, "coal", 5)
    for i in range(5): a = (i - 2) * .32; p.ball((math.sin(a) * .23, 2.70 - math.cos(a) * .10, .43 - abs(a) * .06), .03, "coal", 7, 5)
    for i in range(3): p.ball((0, 1.70 + i * .26, .615 - abs(i - 1) * .035), .06, "coal", 9, 6)
    p.tube([(0, 2.86, .42), (0, 2.86, .64), (.01, 2.83, .92)], [.085, .06, .008], "carrot", 9)
    ring = [(math.sin(a) * .45, 2.43 + .03 * math.sin(3 * a), math.cos(a) * .43) for a in [math.tau * i / 18 for i in range(18)]]; p.tube(ring, .115, "knit", 8, closed=True)
    p.box((.27, 2.10, .52), (.2, .62, .07), "knit", .025, rx(-.12) @ rz(.12)); p.box((.12, 2.16, .56), (.2, .5, .07), "knit", .025, rx(-.10) @ rz(-.1))
    hat = Matrix.Translation((.04, 3.20, -.02)) @ Matrix.Rotation(-.13, 4, "Z"); p.m = hat
    p.lathe((0, 0, 0), [(.30, .0), (.50, -.02), (.52, .02), (.48, .05), (.31, .05), (.29, .3), (.32, .58), (.30, .62), (.001, .63)], "coal", 18); p.lathe((0, .06, 0), [(.315, 0), (.305, .13)], "red", 18)
    p.lathe((0, .62, 0), [(.31, 0), (.30, .05), (.16, .1), (.001, .11)], "snow", 14, lump=.15); p.m = Matrix.Identity(4)
    # gifts (unit about 1 m), four papers
    for i, (paper, rib, sz) in enumerate((("red", "gold", (1.05, .8, 1.05)), ("green", "cream", (.82, .62, .82)), ("blue", "cream", (1.25, .85, .9)), ("cream", "red", (.72, 1.0, .72)), ("gold", "wine", (.62, .46, .62)), ("purple", "gold", (.92, .7, .92)))):
        p = Part(f"gift{i}"); out.append(p); x, y, z = sz
        p.box((0, y * .42, 0), (x, y * .84, z), paper, .035); p.box((0, y * .9, 0), (x + .07, y * .22, z + .07), paper, .035, tone=.7)
        p.box((0, y * .5, 0), (x * .16, y * 1.03, z + .085), rib, .01, sky=.3); p.box((0, y * .5, 0), (x + .085, y * 1.03, z * .16), rib, .01, sky=.3)
        t = y * 1.02; b = min(x, z)
        for a in (.4, .4 + math.pi, 1.9, 1.9 + math.pi): c, s = math.cos(a), math.sin(a); p.tube([(0, t, 0), (c * b * .16, t + b * .2, s * b * .16), (c * b * .32, t + b * .17, s * b * .32), (c * b * .2, t + .03, s * b * .2), (0, t, 0)], b * .05, rib, 5, squash=1.6)
        p.ball((0, t + b * .06, 0), b * .07, rib, 8, 5)
        p.lathe((x * .22, t - .005, -z * .2), [(b * .26, 0), (b * .24, .035), (b * .1, .06), (.001, .062)], "snow", 12, lump=.3); p.lathe((0, 0, 0), [(max(x, z) * .85, -.06), (max(x, z) * .66, .05), (max(x, z) * .4, .10)], "snow", 14, lump=.2)
    # fence module, 2.4 m along x
    p = Part("fence"); out.append(p)
    for x in (-1.2, 0): p.log((x, -.2, 0), (x + .02, 1.12, 0), .085, sides=8, wood=0, step=.6); p.lathe((x + .02, 1.1, 0), [(.11, 0), (.12, .05), (.06, .11), (.001, .12)], "snow", 9, lump=.15)
    for y in (.42, .84): p.log((-1.3, y, .07), (1.3, y + rnd.uniform(-.05, .05), .07), .055, sides=7, wood=0); p.tube([(-1.2, y + .055, .07), (-.4, y + .07, .07), (.4, y + .065, .07), (1.2, y + .05, .07)], [.03, .055, .05, .03], "snow", 6)
    p.lathe((-.1, 0, 0), [(1.3, -.1), (1.1, .05), (.6, .14), (.001, .17)], "snow", 14, lump=.3, squash=(1, .42))
    # woodpile, 2.2 m along x, back at z = 0
    p = Part("woodpile"); out.append(p)
    for x in (-1.1, 1.1): p.log((x, -.1, .3), (x, 1.3, .3), .06, sides=7, wood=0)
    for j in range(5):
        for i in range(9 - j % 2): p.log((-.92 + i * .23 + (j % 2) * .115, .16 + j * .205, .02 + rnd.uniform(0, .05)), (-.92 + i * .23 + (j % 2) * .115, .16 + j * .205, .62 + rnd.uniform(-.06, .05)), .112, sides=8, wood=0, step=2, wob=.09)
    p.lathe((0, 1.14, .32), [(1.12, -.02), (1.18, .06), (1.02, .18), (.6, .24), (.001, .26)], "snow", 20, lump=.14, squash=(1, .38)); p.lathe((0, 0, .5), [(1.55, -.1), (1.3, .06), (.8, .2)], "snow", 16, lump=.25, squash=(1, .45))
    # sled, along x
    p = Part("sled"); out.append(p)
    for s in (-1, 1):
        p.tube([(-.85, .06, s * .3), (.5, .05, s * .3), (.82, .14, s * .3), (.98, .36, s * .3), (.86, .52, s * .3)], .035, "red", 6)
        for x in (-.55, .1, .55): p.box((x, .2, s * .3), (.06, .28, .06), "beam", .01)
    for i in range(4): p.box((-.05, .36, -.27 + i * .18), (1.5, .045, .155), "plank", .012)
    p.box((-.3, .52, 0), (.6, .32, .5), "burlap", .09); p.tube([(-.62, .46, 0), (-.62, .72, .0), (-.3, .72, 0), (.02, .7, 0), (.02, .46, 0)], .025, "red", 5); p.lathe((-.3, .67, 0), [(.32, 0), (.28, .05), (.001, .08)], "snow", 12, lump=.2, squash=(1, .8))
    p.tube([(.9, .5, .3), (1.3, .2, .15), (1.6, .05, -.1), (1.3, .03, -.3), (.9, .5, -.3)], .014, "leather", 5)
    # sign post: two boards, facing +z
    p = Part("sign"); out.append(p)
    p.log((0, -.2, 0), (.03, 2.7, 0), .1, sides=9, wood=0, step=.7); p.lathe((.03, 2.68, 0), [(.13, 0), (.15, .06), (.08, .15), (.001, .17)], "snow", 10, lump=.15)
    for y, s, t in ((2.2, 1, .06), (1.66, -1, -.05)):
        p.box((s * .42, y, .12), (1.5, .36, .07), "plank", .02, rz(t)); p.box((s * .42 + s * .82, y + s * .05, .12), (.27, .27, .068), "plank", .02, rz(t + math.pi / 4)); p.lathe((s * .42, y + .17, .12), [(.72, 0), (.74, .03), (.5, .08), (.001, .1)], "snow", 14, lump=.12, squash=(1, .1))
        for i in range(5): p.box((s * .42 - .45 + i * .2, y + (i - 2) * .2 * t, .165), (.11, .10 + .05 * (i % 2), .015), "coal", .004)   # painted marks, not text
    p.lathe((0, 0, 0), [(.8, -.1), (.55, .07), (.25, .2), (.05, .24)], "snow", 14, lump=.25)
    # camp fire ring
    p = Part("campfire"); out.append(p)
    for i in range(11): a = math.tau * i / 11; p.box((math.sin(a) * 1.25, .12, math.cos(a) * 1.25), (.55, .42, .42), "stone", .1, ry(a) @ rz(rnd.uniform(-.2, .2)))
    for i in range(7): a = math.tau * i / 7 + .2; p.log((math.sin(a) * .95, .05, math.cos(a) * .95), (-math.sin(a) * .12, 1.15, -math.cos(a) * .12), .1, sides=8, wood=0, step=.6)
    for i in range(3):   # seats
        a = 1.2 + i * 1.5; c = V((math.sin(a) * 2.7, .28, math.cos(a) * 2.7)); t = V((math.cos(a), 0, -math.sin(a))); p.log(c - t * .85, c + t * .85, .28, wood=0); p.tube([c - t * .7 + V((0, .27, 0)), c + V((0, .3, 0)), c + t * .7 + V((0, .27, 0))], [.1, .15, .09], "snow", 7)
    # mounds and drift heaps
    for i, (rr, hh, sq) in enumerate(((2.2, .55, .6), (1.3, .42, .8), (3.4, .7, .45))):
        p = Part(f"mound{i}"); out.append(p); p.lathe((0, 0, 0), [(rr, -.15), (rr * .92, .02), (rr * .72, hh * .45), (rr * .42, hh * .85), (rr * .15, hh), (.001, hh * 1.01)], "snow", 20, lump=.3, squash=(1, sq))
    # snow-capped boulders
    for i in range(3):
        p = Part(f"rock{i}"); out.append(p); rr = (1.0, 1.5, .7)[i]
        p.ball((0, rr * .45, 0), rr, "stone", 9, 6, .8, .55); p.lathe((0, rr * .80, 0), [(rr * .84, 0), (rr * .88, rr * .12), (rr * .66, rr * .34), (rr * .3, rr * .46), (.001, rr * .48)], "snow", 14, lump=.35); p.lathe((0, 0, 0), [(rr * 1.7, -.1), (rr * 1.35, .06), (rr * .9, .25)], "snow", 14, lump=.25)
    return out

def bough(p, base, yaw, ln, wd, droop, heavy, curl=.35, segs=4):
    """One bent fir bough: the sprite on a ridge-folded strip, normals turned up and out for soft painted light."""
    d = V((math.sin(yaw), 0, math.cos(yaw))); s = V((d.z, 0, -d.x)); rows = []; base = V(base); y = 0.0; x = 0.0; tilt = droop
    for i in range(segs + 1):
        c = base + d * x + V((0, y, 0)); w = wd * .5; f = .20 * wd
        rows.append([p.vert(c - s * w - V((0, f, 0))), p.vert(c), p.vert(c + s * w - V((0, f, 0)))])
        x += math.cos(tilt) * ln / segs; y -= math.sin(tilt) * ln / segs; tilt += curl / segs
        for k, ix in enumerate(rows[-1]): p.nrm[ix] = (d * .55 + V((0, .8, 0)) + s * (k - 1) * .45).normalized()
    t = rnd.uniform(.35, .65)
    for i in range(segs):
        for k in range(2):
            uv = [((.5 if heavy else 0) + .02 + .46 * (kk / 2), .01 + .95 * ii / segs) for ii, kk in ((i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k))]
            p.face((rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]), uv, t, i / segs)   # alpha = how far out (sway, shade)

def fir(name, h, spread, whorls, n0, heavy_p, seed, far=False):
    global rnd
    rnd = random.Random(seed); p = Part(name); p.material = 1
    for w in range(whorls):
        k = w / (whorls - 1); y = h * (.09 + .80 * k ** .95); ln = spread * (1 - k) ** .85 + .055 * h; n = max(4, round(n0 * (1 - .55 * k)))
        for i in range(n):
            a = math.tau * (i + .5 * (w % 2)) / n + rnd.uniform(-.13, .13); l = ln * rnd.uniform(.88, 1.12)
            bough(p, (math.sin(a) * .05, y + rnd.uniform(-.08, .08) * ln, math.cos(a) * .05), a, l, l * (.95 if not far else 1.3), .10 + .30 * (1 - k) + rnd.uniform(-.06, .06), rnd.random() < heavy_p, .55, 2 if far else 4)
    for i in range(4):   # the leader: four shoots leaning in to one tip
        a = math.tau * i / 4 + .3; bough(p, (math.sin(a) * h * .012, h * .84, math.cos(a) * h * .012), a, h * .16, h * .075, -1.646, i % 2 == 0, 0, 2)
    p.material = 0
    p.lathe((0, 0, 0), [(.035 * h, -.4), (.022 * h, .5), (.004 * h, h * .9)], "leather", 7, sky=0)
    p.lathe((0, 0, 0), [(.001, h * .12), (spread * .26, h * .15), (spread * .17, h * .4), (.02, h * .84)], "pine", 9, tone=0, sky=0)
    if not far: p.lathe((0, 0, 0), [(spread * .75, -.2), (spread * .5, .06), (.2, .3)], "snow", 12, lump=.2)
    return p

def festival_tree():
    """About 12.4 m, trunk and core the size the collision expects."""
    global rnd
    t = fir("xtree", 11.6, 4.3, 15, 13, .38, 41); rnd = random.Random(5); lights = Part("xtree_lights"); LC = [(1, .25, .2), (1, .78, .25), (.3, .65, 1), (.35, 1, .5), (1, .95, .8)]
    def cone_at(k): return (4.3 * (1 - k) ** .85 + .3) * .86
    trn = 9.0; N = 190; gar = []
    for i in range(N):   # string lights wind round the tree
        q = i / (N - 1); y = .7 + 9.6 * q; k = max(0, y / 11.6 - .10) / .80; r = cone_at(min(k, 1)) * .97; a = trn * math.tau * q ** .8
        P = V((math.sin(a) * r, y - r * .16 + .10 * math.sin(i * 1.3), math.cos(a) * r)); gar.append(P)
        n0 = len(lights.c); lights.ball(P + V((0, .04, 0)), .085, "cream", 6, 4, 1.25); c = LC[i % 5]; lights.c[n0:] = [(*c, rnd.random())] * (len(lights.c) - n0)
    for i in range(46):   # baubles hang under the bough tips
        q = (i + .5) / 46; y = 1.2 + 8.6 * q; k = max(0, y / 11.6 - .10) / .80; r = cone_at(k) * .93; a = i * 2.39996; rr = .23 - .07 * q
        P = V((math.sin(a) * r, y - r * .2 - .2, math.cos(a) * r)); t.ball(P, rr, ("red", "gold", "blue", "wine")[i % 4], 14, 9, sky=0); t.lathe(P + V((0, rr * .92, 0)), [(.05, 0), (.05, .06)], "brass", 6, sky=0)
    pts = []   # star: a five-pointed solid
    for i in range(10): a = math.tau * i / 10; r = .78 if i % 2 == 0 else .32; pts.append(V((math.sin(a) * r, 11.95 + math.cos(a) * r, 0)))
    fr, bk = t.vert((0, 11.95, .24)), t.vert((0, 11.95, -.24)); ids = [t.vert(q) for q in pts]
    for i in range(10): j = (i + 1) % 10; uv = [cell_uv("glow" if i % 2 else "gold", u, v) for u, v in ((.2, .2), (.8, .3), (.5, .8))]; t.face((ids[j], ids[i], fr), uv); t.face((ids[i], ids[j], bk), uv)
    return [t, lights]

# ------------------------------------------------------------------------------------------------ to Blender, bake, export
def link(p, fit=False):
    conv = lambda q: (q[0], -q[2], q[1]); at = V(p.at); me = bpy.data.meshes.new(p.name); me.from_pydata([conv(q + at) for q in p.v], [], p.f)
    for m in ("atlas", "bough"):
        me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
    me.polygons.foreach_set("material_index", p.mat); me.polygons.foreach_set("use_smooth", [True] * len(p.f))
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for uv in p.uv for c in uv]); me.set_sharp_from_angle(angle=math.radians(52))
    if fit:
        kind = p.name[2:]; k = {"body": 100.0, "roof": 200.0, "drift": 300.0}.get(kind); w = (k, 1.0) if k else (at.x, 1.0 - at.z)   # glTF flips v
        me.uv_layers.new(name="UV2").data.foreach_set("uv", list(w) * len(me.loops)); me.uv_layers.active_index = 0; me.uv_layers[0].active_render = True
    if p.nrm:
        me.update(); base = [tuple(n.vector) for n in me.corner_normals]
        me.normals_split_custom_set([conv(p.nrm[l.vertex_index]) if l.vertex_index in p.nrm else base[i] for i, l in enumerate(me.loops)])
    ob = bpy.data.objects.new(p.name, me); bpy.context.scene.collection.objects.link(ob)
    if not p.nrm: ob.modifiers.new("wn", "WEIGHTED_NORMAL").keep_sharp = True
    ob.modifiers.new("tri", "TRIANGULATE").keep_custom_normals = True   # tangents need triangles
    return ob

def bake_ao(obs, dist, ground=True):
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = 40; s.render.threads_mode = "FIXED"; s.render.threads = 6
    s.world = s.world or bpy.data.worlds.new("w"); s.world.light_settings.distance = dist; s.render.bake.target = "VERTEX_COLORS"
    g = None
    if ground: me = bpy.data.meshes.new("g"); me.from_pydata([(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [], [(0, 1, 2, 3)]); g = bpy.data.objects.new("g", me); s.collection.objects.link(g)
    for o in obs:
        a = o.data.color_attributes.new("ao", "FLOAT_COLOR", "CORNER"); o.data.color_attributes.active_color = a
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.bake(type="AO")
    if g: bpy.data.objects.remove(g)

def finish(o, p, ao=True):
    me = o.data; n = len(me.loops); c = [x for q in p.c for x in q]
    if ao:
        a = [0.0] * (n * 4); me.color_attributes["ao"].data.foreach_get("color", a)
        for i in range(n): c[i * 4] = a[i * 4]
        me.color_attributes.remove(me.color_attributes["ao"])
    k = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); k.data.foreach_set("color", c); me.color_attributes.active_color = k; me.color_attributes.render_color_index = 0

def export(path, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_tangents=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", export_image_format="NONE", export_yup=True, export_animations=False)
    print("exported", path, sum(len(o.data.loop_triangles) or 0 for o in obs))

def tris(p): return sum(len(f) - 2 for f in p.f)
def main():
    global rnd
    if ONLY in ("", "cabins"):
        bpy.ops.wm.read_factory_settings(use_empty=True); allo = []
        for tag, a in (("a", (7.8, 6.4, 3.7, "x", 2.5, "green", .7, True)), ("b", (7.7, 6.1, 4.15, "z", 2.75, "red", .95, False)), ("c", (10.2, 8.7, 4.25, "z", 3.3, "blue", 1.55, False))):
            rnd = random.Random(ord(tag)); ps = cabin(tag, *a); obs = [link(p, True) for p in ps]; bake_ao(obs, 1.1)
            for o, p in zip(obs, ps): finish(o, p)
            bpy.ops.object.select_all(action="DESELECT")
            for o in obs: o.select_set(True)
            bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); obs[0].name = "cabin_" + tag; obs[0].hide_render = True
            allo.append(obs[0]); print("cabin", tag, sum(map(tris, ps)), "tris", {p.name: tris(p) for p in ps})
        export(os.path.join(OUT, "snow_cabins.glb"), allo)
    if ONLY in ("", "props"):
        bpy.ops.wm.read_factory_settings(use_empty=True); rnd = random.Random(3); ps = props(); allo = []
        firs = [fir("fir0", 9.5, 2.9, 10, 9, .55, 11), fir("fir1", 7.2, 2.5, 8, 9, .75, 12), fir("fir2", 12.5, 3.2, 12, 9, .4, 13)] + [fir(f"fir{i}_far", *a, .6, 11 + i, True) for i, a in enumerate(((9.5, 2.9, 8, 6), (7.2, 2.5, 7, 6), (12.5, 3.2, 10, 6)))]
        for p in ps + firs + festival_tree():
            o = link(p); ao = not p.name.startswith(("fir", "xtree"))
            if ao: bake_ao([o], .6)
            else:   # firs: painted depth, dark at the trunk and under the skirt
                for i, l in enumerate(o.data.loops):
                    if p.name != "xtree_lights": q = p.v[l.vertex_index]; c = list(p.c[i]); c[0] = min(1, .38 + .75 * (c[3] if o.data.polygons and p.nrm.get(l.vertex_index) else .4)); p.c[i] = tuple(c)
            finish(o, p, ao); o.hide_render = True; allo.append(o); print(p.name, tris(p))
        export(os.path.join(OUT, "snow_props.glb"), allo)
main()
