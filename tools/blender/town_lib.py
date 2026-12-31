# Mesh helpers for the town models (town_models.py). Game axes: x right, y up, z = the front of a building.
# A Part collects faces with UVs into the trim atlas (town_atlas.py) and vertex colour: r occlusion (baked by Cycles), g flutter,
# b tone, a tint channel (0 none, WALL, ROOF, ACC: coloured per building by build_kit.gdshader).
import bpy, math, os, random, json, struct
from mathutils import Vector as V, Matrix, noise as mnoise
S = 2048.0
#        y0, px high, metres per tile along u, metres high, features per tile (a closed ring repeats whole ones)
STRIP = {"plaster": (0, 192, 14.0, 1.3, 1), "roof": (192, 320, 8.8, 1.44, 22), "plank": (512, 256, 8.0, 1.0, 1), "thatch": (768, 192, 8.0, 1.3, 1),
         "beam": (960, 96, 6.0, .28, 1), "stone": (1056, 224, 10.0, 1.1, 1), "metal": (1280, 64, 10.0, .3, 8), "ribbon": (1344, 192, 14.4, 1.5, 8)}
CELL = {"window": (0, 1536, 512), "round": (512, 1536, 512), "door": (1024, 1536, 512)}
SW = "iron brass white dark red green leaf blue cream orange wood glow glowc glass clay grey".split()
for i, k in enumerate(SW): CELL[k] = (1536 + i % 4 * 128, 1536 + i // 4 * 128, 128)
WALL, ROOF, ACC = 1 / 3, 2 / 3, 1.0
rnd = random.Random(1)
def seed(n): rnd.seed(n)
def n3(x, y=0.0, z=0.0): return mnoise.noise(V((x, y, z)))
def tri(x): return abs((x + 1) % 2 - 1)
def lerp(a, b, t): return a + (b - a) * t
def ry(a): return Matrix.Rotation(a, 3, "Y")
def rx(a): return Matrix.Rotation(a, 3, "X")
def rz(a): return Matrix.Rotation(a, 3, "Z")
def cell_uv(t, u, v):
    x, y, s = CELL[t]; m = 6 if s < 500 else 2; u = min(1, max(0, u)); v = min(1, max(0, v))
    return ((x + m + u * (s - 2 * m)) / S, 1 - (y + m + (1 - v) * (s - 2 * m)) / S)
def strip_uv(t, u, v):
    y, h = STRIP[t][:2]; return (u, 1 - (y + 2 + (1 - min(1, max(0, v))) * (h - 4)) / S)

def circle(r, y, n=32, c=(0, 0), wave=None, sq=(1, 1)):
    """A ring round y, counter-clockwise from the front (+z). wave(a) -> (radius factor, y offset)."""
    out = []
    for i in range(n):
        a = math.tau * i / n; k, dy = wave(a) if wave else (1, 0)
        out.append(V((c[0] + math.sin(a) * r * k * sq[0], y + dy, c[1] + math.cos(a) * r * k * sq[1])))
    return out
def rrect(hx, hz, r, y, seg=3, door=0.0):
    """Rounded rectangle ring, same order as circle(), starting at the front's middle (door: extra points at +-door on the front)."""
    r = min(r, hx * .98, hz * .98); out = [V((0, y, hz))] + ([V((door, y, hz))] if door else [])
    for cx, cz, a0 in ((hx - r, hz - r, 0), (hx - r, -hz + r, 90), (-hx + r, -hz + r, 180), (-hx + r, hz - r, 270)):
        for i in range(seg + 1): a = math.radians(a0 + 90 * i / max(seg, 1)); out.append(V((cx + r * math.sin(a), y, cz + r * math.cos(a))))
    return out + ([V((-door, y, hz))] if door else [])

class Part:
    """fit: "" rigid part on its anchor `at`, "body" walls, "roof" above them (see build_kit.gdshader)."""
    def __init__(s, name, fit="", at=(0, 0, 0)):
        s.name, s.fit, s.at = name, fit, V(at); s.v, s.f, s.uv, s.c = [], [], [], []; s.m = Matrix.Identity(4)
    def put(s, pos, rot=0.0, k=1.0): s.m = Matrix.Translation(V(pos)) @ Matrix.Rotation(rot, 4, "Y") @ Matrix.Scale(k, 4); return s
    def vert(s, p): s.v.append(s.m @ V(p)); return len(s.v) - 1
    def face(s, idx, uv, tint=0.0, tone=.5, wind=0.0): s.f.append(tuple(idx)); s.uv.extend(uv); s.c.extend([(1.0, wind, tone, tint)] * len(idx))

    def loft(s, rings, tex, v=None, tint=0.0, tone=.5, closed=True, skip=None, flip=False, wind=0.0, u0=None, reps=None):
        """Skin over rings (lists of points, bottom to top). v: None = metres folded into the strip, "band" = every band starts at the
        strip's foot, (a, b) = the part of the strip the whole skin spans. skip(i, j) leaves a face out."""
        n = len(rings[0]); wide = max(rings, key=lambda r: sum((r[i] - r[i - 1]).length for i in range(n))); L = [0.0]
        for i in range(1, n + (1 if closed else 0)): L.append(L[-1] + (wide[i % n] - wide[i - 1]).length)
        arc = [0.0]
        for j in range(1, len(rings)): arc.append(arc[-1] + max((rings[j][i] - rings[j - 1][i]).length for i in (0, n // 2)))
        ids = [[s.vert(p) for p in r] for r in rings]; cell = tex in CELL
        if not cell:
            _, _, mu, mv, div = STRIP[tex]; rep = L[-1] / mu
            if closed and div > 1: rep = max(1, round(rep * div)) / div
            if reps: rep = reps
            u0 = rnd.randrange(div) / div if u0 is None else u0
        for j in range(len(rings) - 1):
            for i in range(n if closed else n - 1):
                if skip and skip(i, j): continue
                k = (i + 1) % n; q = [(i, i, j), (k, i + 1, j), (k, i + 1, j + 1), (i, i, j + 1)]; uv = []
                for _, li, jj in q:
                    if cell: uv.append(cell_uv(tex, .15 + .7 * tri(L[li] / 2.0), .15 + .7 * tri(arc[jj] / 1.5))); continue
                    if v == "band": vv = 0 if jj == j else min(1, (arc[j + 1] - arc[j]) / mv)
                    elif v: vv = lerp(v[0], v[1], arc[jj] / max(arc[-1], 1e-6))
                    else: vv = tri(arc[jj] / mv)
                    uv.append(strip_uv(tex, u0 + L[li] / max(L[-1], 1e-6) * rep, vv))
                f = [ids[jj][vi] for vi, _, jj in q]
                pts = [s.v[x] for x in f]
                if (pts[0] - pts[1]).length < 1e-5: f, uv = f[1:], uv[1:]
                elif (pts[2] - pts[3]).length < 1e-5: f, uv = f[:3], uv[:3]
                s.face(f[::-1] if flip else f, uv[::-1] if flip else uv, tint, tone(i, j) if callable(tone) else tone, wind)
        return s
    def lathe(s, c, prof, tex, n=20, wave=None, sq=(1, 1), **k):
        """Revolve prof = [(radius, y), ...] round y at c. Going up the outside then down the inside closes a thick shell."""
        c = V(c); return s.loft([[p + c for p in circle(max(r, .002), y, n, wave=wave, sq=sq)] for r, y in prof], tex, **k)
    def cap(s, ring, tex, tint=0.0, tone=.5, down=False, scale=None):
        """Fill a ring with a flat face (convex)."""
        c = sum(ring, V()) / len(ring); uv = []
        for p in ring:
            if tex in CELL:
                r = max(max(q.x - c.x for q in ring), 1e-3), max(max(q.z - c.z for q in ring), 1e-3)
                uv.append(cell_uv(tex, .5 + .45 * (p.x - c.x) / r[0], .5 + .45 * (p.z - c.z) / r[1]))
            else: d = max(max(abs(q.z - c.z) for q in ring), 1e-3); uv.append(strip_uv(tex, p.x / STRIP[tex][2], .5 + .5 * (p.z - c.z) / d))
        ids = [s.vert(p) for p in ring]; s.face(ids[::-1] if down else ids, uv[::-1] if down else uv, tint, tone); return s
    def floor(s, ring, tex, tint=0.0, tone=.5):
        """Floor in 1 m boards / paving: strips cut along x, clipped to the ring (convex)."""
        zs = [p.z for p in ring]; z0, z1, y, mv = min(zs), max(zs), ring[0].y, STRIP[tex][3]; n = max(1, math.ceil((z1 - z0) / mv))
        def span(z):
            xs = [];
            for a, b in zip(ring, ring[1:] + ring[:1]):
                if (a.z - z) * (b.z - z) <= 0 and abs(a.z - b.z) > 1e-6: xs.append(a.x + (b.x - a.x) * (z - a.z) / (b.z - a.z))
            return (min(xs), max(xs)) if xs else (0, 0)
        for i in range(n):
            a, b = lerp(z0 + .001, z1 - .001, i / n), lerp(z0 + .001, z1 - .001, (i + 1) / n); (l0, r0), (l1, r1) = span(a), span(b); u = rnd.random(); m = STRIP[tex][2]
            s.face([s.vert(p) for p in ((l1, y, b), (r1, y, b), (r0, y, a), (l0, y, a))], [strip_uv(tex, u + x / m, t) for x, t in ((l1, 0), (r1, 0), (r0, 1), (l0, 1))], tint, tone)
        return s
    def quad(s, pts, tex, tint=0.0, tone=.5, wind=0.0, both=False):
        """a-b-c-d counter-clockwise, a-b along the strip / the cell's foot."""
        a, b, c, d = map(V, pts); ln, ht = (b - a).length, (d - a).length
        if tex in CELL: uv = [cell_uv(tex, *q) for q in ((0, 0), (1, 0), (1, 1), (0, 1))]
        else: u = rnd.random() if tex != "ribbon" else rnd.randrange(8) / 8; k = ln / STRIP[tex][2]; w = min(1, ht / STRIP[tex][3]); uv = [strip_uv(tex, *q) for q in ((u, 0), (u + k, 0), (u + k, w), (u, w))]
        s.face([s.vert(p) for p in (a, b, c, d)], uv, tint, tone, wind)
        if both: s.face([s.vert(p) for p in (d, c, b, a)], uv[::-1], tint, tone, wind)
        return s
    def box(s, c, size, tex, bev=.03, rot=None, tint=0.0, tone=None, faces="xXyYzZ"):
        """Chamfered box (bev 0: plain, `faces` picks sides: lower case = minus). The longest side of a face runs along the strip."""
        h = V(size) * .5; b = min(bev, min(h) * .6); c = V(c); r = rot or Matrix.Identity(3); tone = rnd.uniform(.35, .65) if tone is None else tone; u0 = rnd.random(); ix = {}
        def vid(k):
            if k not in ix: ix[k] = s.vert(c + r @ V([k[i] * (h[i] - (0 if k[3] == i else b)) for i in range(3)]))
            return ix[k]
        def add(keys):
            pts = [V([k[i] * (h[i] - (0 if k[3] == i else b)) for i in range(3)]) for k in keys]; n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
            if n.dot(sum(pts, V())) < 0: keys, pts, n = keys[::-1], pts[::-1], -n
            ax = max(range(3), key=lambda i: abs(n[i])); o = sorted([i for i in range(3) if i != ax], key=lambda i: -h[i]); la, lb = o
            if tex in CELL: uv = [cell_uv(tex, p[la] / (2 * h[la]) + .5, p[lb] / (2 * h[lb]) + .5) for p in pts]
            else: mu, mv = STRIP[tex][2:4]; k = min(1 / mv, 1 / (2 * h[lb])); uv = [strip_uv(tex, u0 + ax * .31 + p[la] / mu, .5 + p[lb] * k) for p in pts]
            s.face([vid(k) for k in keys], uv, tint, tone)
        for ax in range(3):
            for sg in (-1, 1):
                if "xyz"[ax] in faces and sg < 0 or "XYZ"[ax] in faces and sg > 0:
                    keys = []
                    for q in ((-1, -1), (1, -1), (1, 1), (-1, 1)): q = list(q); q.insert(ax, sg); keys.append((*q, ax if b else 9))
                    add(keys)
        if b:
            for ax in range(3):
                o = [i for i in range(3) if i != ax]
                for s1 in (-1, 1):
                    for s2 in (-1, 1):
                        keys = []
                        for e, fa in ((-1, o[0]), (1, o[0]), (1, o[1]), (-1, o[1])): q = [0, 0, 0]; q[ax] = e; q[o[0]] = s1; q[o[1]] = s2; keys.append((*q, fa))
                        add(keys)
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1): add([(sx, sy, sz, 0), (sx, sy, sz, 1), (sx, sy, sz, 2)])
        return s
    def tube(s, pts, r, tex, n=6, tint=0.0, tone=.5, closed=False, ends=True, **k):
        pts = [V(p) for p in pts]; m = len(pts); rings = []; up0 = None
        for i, p in enumerate(pts):
            d = (pts[(i + 1) % m] if i < m - 1 or closed else p) - (pts[i - 1] if i or closed else p); d.normalize()
            side = d.cross(V((0, 1, 0)) if abs(d.y) < .95 else V((0, 0, 1))).normalized() if up0 is None else (up0 - d * up0.dot(d)).normalized(); up0 = side; o = d.cross(side)
            rr = r[i] if isinstance(r, (list, tuple)) else r; rings.append([p + (side * math.cos(math.tau * q / n) + o * math.sin(math.tau * q / n)) * rr for q in range(n)])
        if closed: rings.append(rings[0])
        s.loft(rings, tex, tint=tint, tone=tone, **k)
        if ends and not closed: s.cap(rings[0], tex if tex in CELL else "wood", tint, tone, True); s.cap(rings[-1], tex if tex in CELL else "wood", tint, tone)
        return s
    def ball(s, c, r, tex, n=12, rows=7, sq=1.0, lump=0.0, **k):
        c = V(c); sd = rnd.uniform(0, 50); rings = []
        for j in range(rows + 1):
            t = math.pi * j / rows; q = circle(max(r * math.sin(t), .002), -r * sq * math.cos(t), n)
            rings.append([c + p * (1 + lump * n3(p.x / r * 1.7 + sd, p.y / r * 1.7, p.z / r * 1.7)) for p in q])
        return s.loft(rings, tex, **k)

def link(p):
    conv = lambda q: (q[0], -q[2], q[1]); me = bpy.data.meshes.new(p.name); me.from_pydata([conv(q + p.at) for q in p.v], [], p.f)
    me.materials.append(bpy.data.materials.get("town") or bpy.data.materials.new("town")); me.polygons.foreach_set("use_smooth", [True] * len(p.f))
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for uv in p.uv for c in uv]); me.set_sharp_from_angle(angle=math.radians(42))
    w = {"body": (60.0, 1.0), "roof": (70.0, 1.0)}.get(p.fit, (p.at.x, 1.0 - p.at.z))   # glTF flips v
    me.uv_layers.new(name="UV2").data.foreach_set("uv", list(w) * len(me.loops)); me.uv_layers.active_index = 0; me.uv_layers[0].active_render = True
    k = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); k.data.foreach_set("color", [x for q in p.c for x in q])
    ob = bpy.data.objects.new(p.name, me); bpy.context.scene.collection.objects.link(ob); return ob

def model(name, parts, ao=1.1, ground=True):
    """Joins parts into one object `name`, bakes ambient occlusion into the colour's red."""
    obs = [link(p) for p in parts if p.f]; bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    o = obs[0]; bpy.context.view_layer.objects.active = o
    if len(obs) > 1: bpy.ops.object.join()
    o.name = name; me = o.data; me.name = name
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = 24; s.render.threads_mode = "FIXED"; s.render.threads = 3
    s.world = s.world or bpy.data.worlds.new("w"); s.world.light_settings.distance = ao; s.render.bake.target = "VERTEX_COLORS"; g = None
    if ground: gm = bpy.data.meshes.new("g"); gm.from_pydata([(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [], [(0, 1, 2, 3)]); g = bpy.data.objects.new("g", gm); s.collection.objects.link(g)
    a = me.color_attributes.new("ao", "FLOAT_COLOR", "CORNER"); me.color_attributes.active_color = a; o.select_set(True)
    if os.environ.get("TOWN_FAST"): a.data.foreach_set("color", [1.0] * len(me.loops) * 4)   # shape check without the bake
    else: bpy.ops.object.bake(type="AO")
    n = len(me.loops); ca = [0.0] * n * 4; cb = [0.0] * n * 4; me.color_attributes["ao"].data.foreach_get("color", ca); me.color_attributes["Col"].data.foreach_get("color", cb)
    for i in range(n): cb[i * 4] = ca[i * 4]
    me.color_attributes["Col"].data.foreach_set("color", cb); me.color_attributes.remove(me.color_attributes["ao"]); me.color_attributes.active_color = me.color_attributes["Col"]; me.color_attributes.render_color_index = 0
    if g: bpy.data.objects.remove(g)
    o.modifiers.new("wn", "WEIGHTED_NORMAL").keep_sharp = True; o.modifiers.new("tri", "TRIANGULATE").keep_custom_normals = True; o.hide_render = True
    print("MODEL", name, sum(len(p.vertices) - 2 for p in me.polygons), "tris", flush=True); return o

def export(path, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_tangents=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", export_image_format="NONE", export_yup=True, export_animations=False)
    pack_colors(path)


def pack_colors(path):
    """Standard glTF UNORM8 vertex paint; AO/tint needs no 16-bit channels."""
    with open(path, "rb") as f: raw = f.read()
    length = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + length])
    binary = raw[28 + length:]
    colors = {p["attributes"]["COLOR_0"] for m in doc["meshes"] for p in m["primitives"] if "COLOR_0" in p["attributes"]}
    replacements = {}
    for ai in colors:
        a = doc["accessors"][ai]
        if a["componentType"] != 5123 or not a.get("normalized"): continue
        view = doc["bufferViews"][a["bufferView"]]
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        values = struct.unpack_from("<%dH" % (a["count"] * 4), binary, start)
        replacements[a["bufferView"]] = bytes(round(v / 257) for v in values)
        a["componentType"] = 5121
    packed = bytearray()
    for i, view in enumerate(doc["bufferViews"]):
        while len(packed) % 4: packed.append(0)
        chunk = replacements.get(i, binary[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]])
        view["byteOffset"], view["byteLength"] = len(packed), len(chunk)
        packed.extend(chunk)
    while len(packed) % 4: packed.append(0)
    doc["buffers"][0]["byteLength"] = len(packed)
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546c67, 2, 28 + len(header) + len(packed)))
        f.write(struct.pack("<II", len(header), 0x4e4f534a)); f.write(header)
        f.write(struct.pack("<II", len(packed), 0x004e4942)); f.write(packed)
