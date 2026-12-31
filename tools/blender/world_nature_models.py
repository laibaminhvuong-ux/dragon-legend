# Trees, bushes and rocks for every planet (original): nature.glb. Colours come from the game (world/shaders/nature.gdshader,
# rock.gdshader), so one model serves every world. Geometry helpers are world_snow_models.py's.
# Vertex colour, plants: r = depth (dark inside and under the crown), g = how freely it moves in the wind, b = tone,
#   a = 0 bark, 0.5 a leaf-spray card (leaves.png), 1 a solid leaf mass. Rocks: r = baked AO, b = tone.
# Run: ~/.local/bin/blender -b --factory-startup -t 6 -P tools/blender/world_nature_models.py -- godot/assets/models/nature
import os, sys
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "world_snow_models.py")).read()
exec(src[:src.index("def roof(")]); exec(src[src.index("def link("):src.index("def main(")])
CARD = {"leaf": (0, 0), "frond": (1, 0), "tuft": (0, 1), "bough": (1, 1)}   # column, row from the top of leaves.png
def cuv(cell, u, v): c, r = CARD[cell]; return ((c + .01 + .98 * u) * .5, 1 - (r + .01 + .98 * (1 - v)) * .5)

class Plant(Part):
    def pv(self, q, n, col): i = self.vert(q); self.nrm[i] = V(n).normalized(); self.col[i] = col; return i
    def __init__(self, name): super().__init__(name); self.col = {}
    def pf(self, idx, uvs, tone, kind):
        self.f.append(tuple(idx)); self.uv.extend(uvs); self.mat.append(0); self.c.extend([(self.col[i][0], self.col[i][1], tone, kind) for i in idx])

    def limb(self, pts, radii, sides=7, flex=(0, 0), dark=(.9, .55), knob=.10):
        """Bark: a tapering tube through pts; uv = turns round, metres along."""
        pts = [V(q) for q in pts]; rows = []; L = 0.0; sd = rnd.uniform(0, 50); t = rnd.uniform(.3, .7)
        for i, q in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); up = V((0, 0, 1)) if abs(d.z) < .8 else V((1, 0, 0)); s = up.cross(d).normalized(); up = d.cross(s)
            k = i / (len(pts) - 1); row = []
            for j in range(sides + 1):
                a = math.tau * (j % sides) / sides; n = up * math.cos(a) + s * math.sin(a); r = radii[i] * (1 + knob * 2 * n3(math.cos(a) * 1.4 + sd, math.sin(a) * 1.4, L * .7))
                row.append(self.pv(q + n * r, n, (dark[0] + (dark[1] - dark[0]) * k, flex[0] + (flex[1] - flex[0]) * k)))
            rows.append((row, L)); L += (pts[min(i + 1, len(pts) - 1)] - q).length
        for (ra, la), (rb, lb) in zip(rows, rows[1:]):
            for j in range(sides): self.pf((ra[j + 1], ra[j], rb[j], rb[j + 1]), [((j + 1) / sides, la), (j / sides, la), (j / sides, lb), ((j + 1) / sides, lb)], t, 0)
        a = rows[-1][0]; self.pf(a[:sides], [(0, L)] * sides, t, 0) if radii[-1] > .1 else None

    def shade(self, q, n): c, r = self.crown; h = (q.y - (c.y - r)) / (2 * r); return max(.12, min(1, .30 + .45 * h + .28 * V(n).normalized().y))
    def mass(self, c, r, sub=2, squash=.86, lump=.16, flex=.6, tone=None):
        """One rounded leaf mass: a lumpy ball, flatter underneath."""
        import bmesh
        c = V(c); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0); ix = {}; sd = rnd.uniform(0, 60); t = rnd.uniform(.35, .65) if tone is None else tone
        for v in bm.verts:
            n = V((v.co.x, v.co.z, v.co.y)); k = 1 + lump * 2 * n3(n.x * 1.7 + sd, n.y * 1.7, n.z * 1.7); q = c + V((n.x, n.y * squash * (.72 if n.y < 0 else 1), n.z)) * r * k
            m = (n * .7 + (q - self.crown[0]).normalized() * .5).normalized(); ix[v.index] = self.pv(q, m, (self.shade(q, m), flex))
        for f in bm.faces: a = [ix[v.index] for v in f.verts][::-1]; self.pf(a, [(0, 0)] * 3, t, 1)
        bm.free()
    def sprays(self, c, r, n, size, cell="leaf", flex=.8, low=-.45, squash=.86):
        """Leaf cards over a mass: they lie along its surface and break the outline."""
        c = V(c); off = rnd.uniform(0, math.tau)
        for i in range(n):
            y = low + (1 - low) * (i + .5) / n; a = off + i * 2.39996; w = math.sqrt(max(0, 1 - y * y)); d = V((math.cos(a) * w, y, math.sin(a) * w))
            q = c + V((d.x, d.y * squash, d.z)) * r * rnd.uniform(.94, 1.06); s = V((0, 1, 0)).cross(d); s = s.normalized() if s.length > .1 else V((1, 0, 0)); u = d.cross(s)
            roll = rnd.uniform(-.5, .5); s, u = s * math.cos(roll) + u * math.sin(roll), u * math.cos(roll) - s * math.sin(roll); z = size * rnd.uniform(.85, 1.2) * .5
            o = d * z * .28; m = (d * .7 + (q - self.crown[0]).normalized() * .5).normalized(); sh = self.shade(q, m)
            idx = [self.pv(q + s * x * z + u * yy * z + (o if yy > 0 else -o * .2), m, (sh * (1 if yy > 0 else .86), flex)) for x, yy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            self.pf(idx, [cuv(cell, *e) for e in ((0, 0), (1, 0), (1, 1), (0, 1))], rnd.uniform(.3, .7), .5)
    def blade(self, base, yaw, ln, wd, tilt, curl, cell, segs=4, fold=.18, flex=(.1, 1), dark=(.5, 1)):
        """A frond or bough: the sprite on a bent, ridge-folded strip."""
        d = V((math.sin(yaw), 0, math.cos(yaw))); s = V((d.z, 0, -d.x)); base = V(base); x = y = 0.0; rows = []; t = rnd.uniform(.3, .7)
        for i in range(segs + 1):
            k = i / segs; c = base + d * x + V((0, y, 0)); f = V((0, fold * wd, 0)); n = d * .4 + V((0, .9, 0))
            col = (dark[0] + (dark[1] - dark[0]) * k, flex[0] + (flex[1] - flex[0]) * k * k)
            rows.append([self.pv(c - s * wd * .5 - f, n - s * .5, col), self.pv(c, n, col), self.pv(c + s * wd * .5 - f, n + s * .5, col)])
            x += math.cos(tilt) * ln / segs; y += math.sin(tilt) * ln / segs; tilt -= curl / segs
        for i in range(segs):
            for j in range(2): self.pf((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]), [cuv(cell, a / segs, b / 2) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))], t, .5)

def bend(a, b, n, sway):
    a, b = V(a), V(b); o = V((rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1))) * sway
    return [a.lerp(b, i / n) + o * math.sin(math.pi * i / n) for i in range(n + 1)]
def start(name, seed):
    global rnd
    rnd = random.Random(seed); return Plant(name)

def broadleaf(i, far):
    p = start(f"broadleaf{i}" + ("_far" if far else ""), 100 + i)
    h, masses = [(3.4, [(0, 5.4, 0, 2.0), (1.7, 4.6, .5, 1.45), (-1.6, 4.7, .7, 1.5), (.2, 4.5, -1.7, 1.5), (-.7, 6.4, -.4, 1.35), (.9, 6.1, .6, 1.2)]),
                 (3.8, [(0, 5.0, 0, 1.75), (.5, 6.6, .3, 1.6), (-.6, 6.1, -.5, 1.4), (0, 7.9, 0, 1.15), (-1.0, 4.7, .8, 1.15), (1.1, 4.9, -.7, 1.2)]),
                 (4.0, [(0, 6.0, 0, 1.9), (2.4, 5.3, .5, 1.4), (-2.2, 5.5, -.7, 1.5), (.4, 5.4, 2.1, 1.35), (-.5, 5.3, -2.2, 1.3), (1.0, 6.6, -.9, 1.2)])][i]
    masses = [(x * 1.15, y * 1.06, z * 1.15, q * 1.2) for x, y, z, q in masses]; p.crown = (V((0, h + 2.3, 0)), 3.4)
    p.limb(bend((0, -.4, 0), (0, h + 1.0, 0), 3, .25), [.50, .30, .25, .18] if not far else [.4, .28, .2, .14], 7 if not far else 4)
    if not far:
        for m in masses[1:5]: p.limb(bend((0, h * .72, 0), (m[0] * .8, m[1] - .3, m[2] * .8), 2, .15), [.15, .10, .05], 5, (0, .4), (.7, .4))
        for j in range(4): a = math.tau * j / 4 + rnd.uniform(-.4, .4); p.limb([(math.cos(a) * .2, .55, math.sin(a) * .2), (math.cos(a) * .55, .08, math.sin(a) * .55), (math.cos(a) * 1.0, -.25, math.sin(a) * 1.0)], [.20, .15, .05], 5)
    for x, y, z, r in (masses if not far else masses[:4]):
        p.mass((x, y, z), r * (1 if not far else 1.12), 2 if not far else 1, lump=.2 if not far else .3)
        if not far: p.sprays((x, y, z), r, round(9 + r * 4), r * 1.02 + .35)
    return p
def pine(i, far):
    p = start(f"pine{i}" + ("_far" if far else ""), 200 + i); h, sp, wh = ((9.0, 2.6, 8), (7.2, 2.3, 7), (11.5, 2.7, 10))[i]
    p.limb([(0, -.4, 0), (0, h * .5, 0), (0, h * .97, 0)], [.34, .2, .04], 6 if not far else 3)
    n0 = 8 if not far else 5; wh = wh if not far else wh // 2 + 1
    for w in range(wh):
        k = w / (wh - 1); y = h * (.17 + .74 * k); ln = sp * (1 - k) ** .8 + .55; n = max(4, round(n0 * (1 - .45 * k)))
        for j in range(n):
            a = math.tau * (j + .5 * (w % 2)) / n + rnd.uniform(-.15, .15); l = ln * rnd.uniform(.85, 1.15)
            p.blade((math.sin(a) * .05, y, math.cos(a) * .05), a, l, l * (.72 if not far else 1.15), .08 - .42 * (1 - k), -.35, "bough", 2 if not far else 1, .22, (.05, .7), (.34 + .1 * k, .95))
    for j in range(3): p.blade((0, h * .86, 0), math.tau * j / 3, h * .15, h * .07, 1.3, 0, "bough", 1, .1, (.4, .8), (.6, 1))
    return p
def palm(i, far):
    p = start(f"palm{i}" + ("_far" if far else ""), 300 + i); h = (7.2, 6.0, 8.6)[i]; lx, lz = ((1.1, .3), (-.9, .8), (.5, -1.2))[i]; n = 7 if not far else 3
    pts = [V((lx * (k / n) ** 2, h * k / n - (.3 if k == 0 else 0), lz * (k / n) ** 2)) for k in range(n + 1)]
    p.limb(pts, [.34 if k == 0 else .23 - .09 * k / n for k in range(n + 1)], 7 if not far else 4, (0, .35), (.9, .7), .05); top = pts[-1]
    m = 11 if not far else 7
    for j in range(m): a = math.tau * j / m + rnd.uniform(-.14, .14); up = j % 2; p.blade(top + V((0, .05, 0)), a, rnd.uniform(3.0, 3.7), 1.5 if not far else 2.0, .75 if up else .30, 1.7 if up else 1.5, "frond", 5 if not far else 2, .20, (.35, 1), (.45, 1))
    if not far:
        for j in range(4): a = j * 1.7; p.crown = (top, 1.0); p.mass(top + V((math.cos(a) * .24, -.22, math.sin(a) * .24)), .17, 1, 1.0, 0, .35, .1)
    return p
def ajisa(i, far, tall):
    p = start(("ajisa_tall" if tall else "ajisa") + str(i) + ("_far" if far else ""), 400 + i + 10 * tall)
    h = ((9.0, 8.0, 10.6) if tall else (6.0, 5.6, 7.2))[i]; r = ((1.55, 1.4, 1.75) if tall else (2.3, 2.1, 2.6))[i]; bx, bz = ((.4, .2), (-.5, .1), (.1, -.5))[i]
    top = V((bx, h, bz)); p.crown = (top + V((0, r * .7, 0)), r * 1.15); w = 1 if tall else 1.15
    p.limb(bend((0, -.3, 0), top, 4 if not far else 2, .22), [.24 * w, .15 * w, .12 * w, .11 * w, .10 * w] if not far else [.2 * w, .13 * w, .1 * w], 7 if not far else 4, (0, .5), (1, .75), .03)
    c = top + V((0, r * .72, 0)); p.mass(c, r, 2, .94, .07 if not far else .05, .55)
    if not far:
        p.sprays(c, r * .99, 26, r * .78, "leaf", .6, -.8, .94)
        if i == 2: q = V((bx - .9, h * .80, bz + .5)); p.limb([(bx * .5, h * .62, bz * .5), q], [.09, .06], 5, (.2, .5)); p.mass(q + V((0, .4, 0)), .62, 1, .94, .1, .5); p.sprays(q + V((0, .4, 0)), .62, 10, .7, "leaf", .6, -.8, .94)
    return p
def spire(i, far):
    p = start(f"purple_spire{i}" + ("_far" if far else ""), 500 + i)
    for s in range((5, 4, 6)[i] if not far else 3):
        a = s * 2.4 + i; o = 0 if s == 0 else rnd.uniform(.7, 1.6); h = rnd.uniform(5.5, 8.5) * (1.1 if s == 0 else .68); b = V((math.cos(a) * o, 0, math.sin(a) * o))
        p.limb([b + V((0, -.3, 0)), b + V((0, h * .9, 0))], [.17, .03], 4)
        for w in range(6 if not far else 3):
            k = w / (5 if not far else 2)
            for j in range(4): an = math.tau * (j + .5 * (w % 2)) / 4 + a; l = h * (.30 - .14 * k); p.blade(b + V((0, h * (.05 + .72 * k), 0)), an, l, l * (.5 if not far else .8), 1.12, -.25, "bough", 1, .2, (.05, .6), (.35 + .2 * k, 1))
    return p
def dead(i, far):
    p = start(f"dead{i}" + ("_far" if far else ""), 600 + i)
    def grow(a, d, ln, r, lv, fx):
        b = a + d * ln; m = a.lerp(b, .5) + V((rnd.uniform(-1, 1), rnd.uniform(-.3, .3), rnd.uniform(-1, 1))) * ln * .10
        p.limb([a, m, b], [r, r * .8, r * .55], (7, 5, 4, 3)[lv] if not far else 3, (fx, fx + .15), (.95, .85))
        if lv >= (2 if far else 3): return
        for j in range(3 if lv < 2 else 2):
            t = V((rnd.uniform(-1, 1), rnd.uniform(.1, .7), rnd.uniform(-1, 1))).normalized(); grow(m.lerp(b, rnd.uniform(.2, 1)), (d * .55 + t * .85).normalized(), ln * rnd.uniform(.5, .72), r * .52, lv + 1, fx + .15)
    grow(V((0, -.3, 0)), V((rnd.uniform(-.15, .15), 1, rnd.uniform(-.15, .15))).normalized(), (2.8, 2.2, 3.4)[i], .36, 0, 0)
    if not far:
        for j in range(4): a = math.tau * j / 4 + i; p.limb([(math.cos(a) * .15, .4, math.sin(a) * .15), (math.cos(a) * .9, -.2, math.sin(a) * .9)], [.2, .05], 5)
    return p
def crystal(i, far):   # feet run 1.4 deep: on slopes, and on the coarser far terrain, short ones hung in the air
    p = start(f"crystal{i}" + ("_far" if far else ""), 700 + i)
    for s in range((6, 5, 7)[i] if not far else 3):
        a = s * 2.4 + i; o = .1 if s == 0 else rnd.uniform(.4, 1.0); lean = V((math.cos(a), 0, math.sin(a))); up = (V((0, 1, 0)) + lean * (.05 if s == 0 else rnd.uniform(.2, .6))).normalized(); h = (4.6 if s == 0 else rnd.uniform(1.6, 3.4)); r = h * .13; t = rnd.uniform(.2, .8)
        sd = up.cross(V((1, 0, .2))).normalized(); fw = up.cross(sd); b = lean * o; n = 6
        ring = lambda k, q: [b + up * q + (sd * math.cos(math.tau * j / n) + fw * math.sin(math.tau * j / n)) * r * k * (1.25 if j % 3 == 0 else .9) for j in range(n)]
        e = 1.1 / (h * .55 + .3); lo, mid, hi = ring(.75 - .25 * e, -1.4), ring(1, h * .55), ring(.78, h * .8); tip = b + up * h + sd * r * .3
        for j in range(n):
            q = (j + 1) % n
            for pts, sh in (((lo[q], lo[j], mid[j], mid[q]), (max(0, .35 - .45 * e),) * 2 + (.8, .8)), ((mid[q], mid[j], hi[j], hi[q]), (.8, .8, .95, .95)), ((hi[q], hi[j], tip), (.95, .95, 1))):
                nn = (pts[1] - pts[0]).cross(pts[2] - pts[0]); nn = nn if nn.dot(pts[0] - (b + up * h * .5)) > 0 else -nn; ok = (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(nn) > 0
                idx = [p.pv(e, nn, (c, 0)) for e, c in zip(pts, sh)]; p.pf(idx if ok else idx[::-1], [(0, 0)] * len(pts), (t + .37 * j) % 1, 1)
    return p
def giant(i, far):
    p = start(f"giant{i}" + ("_far" if far else ""), 800 + i); h = (23.0, 21.0, 26.0)[i]; p.crown = (V((0, h + 3, 0)), 12)
    for s in range(3):
        a0 = s / 3 * math.tau; pts = [(math.cos(a0) * 3.4, -.8, math.sin(a0) * 3.4)] + [(math.cos(a0 + t * 2.4) * (2.2 - 1.3 * t), h * t, math.sin(a0 + t * 2.4) * (2.2 - 1.3 * t)) for t in (.08, .22, .38, .54, .7, .86, 1)]
        p.limb(pts, [2.0, 1.6, 1.45, 1.3, 1.15, 1.0, .8, .6], 9 if not far else 5)
    ms = [(0, h + 5.5, 0, 6.6)] + [(math.cos(a) * 7.6, h + 2.4 + rnd.uniform(-1.2, 1.6), math.sin(a) * 7.6, rnd.uniform(4.0, 5.2)) for a in (i + math.tau * j / 6 for j in range(6))]
    for m in ms:
        if m[0] and not far: p.limb(bend((0, h * .74, 0), (m[0] * .8, m[1] - 1, m[2] * .8), 3, .8), [.9, .7, .5, .25], 6, (0, .1), (.7, .4))
        p.mass(m[:3], m[3], 2, .7, .16, .15)
        if not far: p.sprays(m[:3], m[3], 34, 3.0, "leaf", .25, -.35, .7)
    return p
def bush(i, far):
    p = start(f"bush{i}" + ("_far" if far else ""), 900 + i); p.crown = (V((0, .45, 0)), .9)
    if i < 2:
        for x, y, z, r in ([(0, .5, 0, .62), (.55, .34, .2, .44), (-.5, .32, -.15, .46)], [(0, .42, 0, .55), (.35, .3, -.4, .4)])[i]:
            p.mass((x, y, z), r, 1, .85, .2, .3)
            if not far: p.sprays((x, y, z), r, 9, r * 1.25, "leaf", .5, -.2)
    else:   # a spray of long leaves
        for j in range(12 if not far else 6): a = j * 2.4; p.blade((0, 0, 0), a, rnd.uniform(.8, 1.25), .42, 1.25 - .07 * j, 1.1, "frond", 3 if not far else 1, .15, (0, .8), (.3, 1))
    return p

def rock(i):
    """A chunky boulder: a lump cut by a few big flat planes, edges softened."""
    import bmesh
    global rnd
    rnd = random.Random(40 + i); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0); ax = ((1, .8, .82), (1, .72, 1), (.86, 1.15, .8), (1, .55, .7), (1, .95, .9))[i]
    for v in bm.verts: v.co *= 1 + .22 * n3(v.co.x * 1.1 + i * 9, v.co.y * 1.1, v.co.z * 1.1)
    for k in range(15):
        a = k * 2.4 + rnd.uniform(-.3, .3); z = 1 - 1.75 * (k + .5) / 15; w = math.sqrt(max(0, 1 - z * z)); n = V((math.cos(a) * w, math.sin(a) * w, z))
        r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * rnd.uniform(.66, .84), plane_no=n, clear_outer=True); ed = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if ed: bmesh.ops.contextual_create(bm, geom=ed)
    bmesh.ops.dissolve_limit(bm, angle_limit=.14, verts=bm.verts[:], edges=bm.edges[:]); bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .3], offset=.045, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.dissolve_degenerate(bm, dist=.004, edges=bm.edges[:]); bm.verts.index_update(); p = Part(f"rock{i}")
    for v in bm.verts: p.vert((v.co.x * ax[0], v.co.z * ax[1], -v.co.y * ax[2]))
    for f in bm.faces: p.face([v.index for v in f.verts], [(0, 0)] * len(f.verts), rnd.uniform(.3, .7))
    bm.free(); return p

bpy.ops.wm.read_factory_settings(use_empty=True); allo = []; seen = {}
for fn in (broadleaf, pine, palm, spire, dead, crystal, giant, bush, lambda i, f: ajisa(i, f, 0), lambda i, f: ajisa(i, f, 1)):
    for i in range(3):
        for far in (False, True): p = fn(i, far); o = link(p); finish(o, p, False); o.hide_render = fn is crystal; allo.append(o); seen[p.name] = tris(p)
for i in range(5): p = rock(i); o = link(p); o.data.set_sharp_from_angle(angle=math.radians(24)); bake_ao([o], .8); finish(o, p); o.hide_render = True; allo.append(o); seen[p.name] = tris(p)
export(os.path.join(OUT, "nature.glb"), allo); print("TRIS", seen)
