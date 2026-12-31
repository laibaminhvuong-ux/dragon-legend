# Painted sprites rendered from Blender geometry (original):
#   snow_boughs.png 1024: two fir boughs seen from above (left: light snow, right: heavy snow), base at the bottom edge
#   ../../fx/sky_cumulus.png 6144x768: a horizon panorama composed from four sculpted cumulus (all the way round x -3..42
#     degrees up), drawn by the shared sky shader; straight alpha
# Run: ~/.local/bin/blender -b --factory-startup -t 6 -P tools/blender/world_sprites.py -- godot/assets/models/snow [boughs|clouds]
import bpy, sys, os, math, random
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(args[0]); ONLY = args[1] if len(args) > 1 else ""

def lin(v):
    out = []
    for s in (16, 8, 0):
        c = (v >> s & 255) / 255; out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)

def reset(w, h, ortho):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = 48; s.cycles.use_denoising = False
    s.render.film_transparent = True; s.view_settings.view_transform = "Standard"; s.render.threads_mode = "FIXED"; s.render.threads = 6
    s.render.resolution_x, s.render.resolution_y = w, h; s.render.image_settings.color_mode = "RGBA"
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = ortho; c.clip_end = 200
    o = bpy.data.objects.new("c", c); s.collection.objects.link(o); s.camera = o
    return s, o

def emis(col):
    m = bpy.data.materials.new("m"); m.use_nodes = True; n = m.node_tree.nodes; n.clear()
    e = n.new("ShaderNodeEmission"); e.inputs[0].default_value = lin(col); o = n.new("ShaderNodeOutputMaterial")
    m.node_tree.links.new(e.outputs[0], o.inputs[0]); return m

def boughs():
    s, cam = reset(1024, 1024, 2.0); cam.location = (0, 0, 50)
    rnd = random.Random(4); strokes = {}
    def stroke(col, x, y, ang, ln, wd, z):
        """A brush stroke: a lens shape from (x, y) along ang."""
        d = Vector((math.cos(ang), math.sin(ang), 0)); p = Vector((-d.y, d.x, 0)); b = Vector((x, y, z))
        v, f = strokes.setdefault(col, ([], [])); i0 = len(v)
        pts = [b + d * ln * t + p * wd * k for t, k in ((0, .25), (.3, 1), (.7, .8), (1, 0), (.7, -.8), (.3, -1), (0, -.25))]
        v.extend(pts); f.append(tuple(range(i0, i0 + 7)))
    DARK, MID, LITE, TIP = 0x143c34, 0x1f5e42, 0x33824c, 0x5aa75c
    SN, SH = 0xf8fbff, 0xb9cdee
    for side, cx, snow in ((0, -0.5, 0.35), (1, 0.5, 0.8)):
        z = 0.0
        for i in range(44): stroke(0x4a2c20, cx + math.sin(i * .15) * .015, -1 + i * .04, math.pi / 2, .07, .016, 0.02)
        for lay, (col, spread, sc) in enumerate(((DARK, 1.0, 1.12), (MID, .9, 1.0), (LITE, .75, .82), (TIP, .6, .5))):
            for k in range(26):   # side twigs, long near the base, short at the tip
                t = k / 25; y = -0.97 + t * 1.68
                half = (0.40 * (1 - t) ** 0.75 + 0.06) * sc * (1 if t > .1 else .55 + 4.5 * t)
                for sg in (-1, 1):
                    a = math.pi / 2 - sg * (0.98 - 0.5 * t + rnd.uniform(-.07, .07))
                    n = max(3, int(half / 0.030))
                    for j in range(n):   # needles along the twig, both sides
                        q = j / n; px = cx + math.cos(a) * half * q; py = y + math.sin(a) * half * q
                        for nd in (-1, 1):
                            stroke(col, px, py, a + nd * rnd.uniform(.35, .75) * spread, .085 * (1.1 - .5 * q) * sc, .0085, lay * 0.1 + rnd.random() * .05)
            for j in range(16): stroke(col, cx, .60 + j * .012, math.pi / 2 + rnd.uniform(-.6, .6), .11 * sc, .009, lay * .1 + .05)
        for k in range(22):   # snow lying along the twigs: a blue underside stroke and a white one on it
            t = k / 21; y = -0.86 + t * 1.5
            half = 0.36 * (1 - t) ** 0.75 + 0.06
            for sg in (-1, 1):
                if rnd.random() > snow + .1: continue
                a = math.pi / 2 - sg * (0.98 - 0.5 * t); q0 = rnd.uniform(0, .25)
                for col, dz, off, k2 in ((SH, .5, -.012, 1.12), (SN, .6, .006, 1.0)):
                    q = q0
                    while q < (.55 + .4 * snow):
                        px = cx + math.cos(a) * half * q; py = y + math.sin(a) * half * q + off
                        stroke(col, px, py, a + rnd.uniform(-.3, .3), .10 * k2, (.018 + .022 * snow) * k2 * (1.1 - .5 * q), dz + rnd.random() * .05); q += .16
        for j in range(int(26 * snow)):
            for col, dz, off in ((SH, .5, -.014), (SN, .65, 0)):
                stroke(col, cx + rnd.uniform(-.03, .03), -0.9 + j * 1.5 / (26 * snow) + off, math.pi / 2 + rnd.uniform(-.5, .5), .11, .022 + .02 * snow, dz + rnd.random() * .05)
    for col, (v, f) in strokes.items():
        me = bpy.data.meshes.new("s"); me.from_pydata(v, [], f); me.materials.append(emis(col))
        s.collection.objects.link(bpy.data.objects.new("s", me))
    s.render.filepath = os.path.join(OUT, "snow_boughs.png"); bpy.ops.render.render(write_still=True)

def clouds():
    s, cam = reset(2048, 1024, 8.0); cam.location = (0, -50, 0); cam.rotation_euler = (math.pi / 2, 0, 0)
    m = bpy.data.materials.new("cloud"); m.use_nodes = True; nt = m.node_tree; n = nt.nodes; n.clear(); L = nt.links.new
    geo = n.new("ShaderNodeNewGeometry"); at = n.new("ShaderNodeAttribute"); at.attribute_name = "body"   # xyz: direction from the cloud's core
    def vec(op, a, b):
        x = n.new("ShaderNodeVectorMath"); x.operation = op
        for i, v in enumerate((a, b)):
            if hasattr(v, "links"): L(v, x.inputs[i])
            else: x.inputs[i].default_value = v
        return x
    def num(op, a, b):
        x = n.new("ShaderNodeMath"); x.operation = op
        for i, v in enumerate((a, b)):
            if hasattr(v, "links"): L(v, x.inputs[i])
            else: x.inputs[i].default_value = v
        return x.outputs[0]
    nz = n.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 5.0; nz.inputs["Detail"].default_value = 2; L(geo.outputs["Position"], nz.inputs["Vector"])
    sun = Vector((-0.5, -0.45, 0.74)).normalized()
    k = num("ADD", num("MULTIPLY", vec("DOT_PRODUCT", geo.outputs["Normal"], sun).outputs["Value"], 0.62), num("MULTIPLY", vec("DOT_PRODUCT", at.outputs["Vector"], sun).outputs["Value"], 0.62))
    k = num("ADD", k, num("MULTIPLY", num("SUBTRACT", nz.outputs[0], 0.5), 0.5))
    r = n.new("ShaderNodeValToRGB"); e = r.color_ramp.elements   # paint tones: deep shade, shade, light, highlight
    e[0].position = 0.0; e[0].color = lin(0x9fb3da); e[1].position = 1.0; e[1].color = lin(0xffffff)
    for p, c in ((0.12, 0xa9bbdf), (0.19, 0xc0cfea), (0.44, 0xc9d6ee), (0.50, 0xe6e9f3), (0.72, 0xeeeef2), (0.78, 0xfffdf8)): x = e.new(p); x.color = lin(c)
    em = n.new("ShaderNodeEmission"); o = n.new("ShaderNodeOutputMaterial"); L(k, r.inputs[0]); L(r.outputs[0], em.inputs[0]); L(em.outputs[0], o.inputs[0])
    rnd = random.Random(33)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24); unit = bpy.context.object.data; bpy.data.objects.remove(bpy.context.object)
    uv = [v.co.copy() for v in unit.vertices]; uf = [tuple(p.vertices) for p in unit.polygons]
    shapes = [(-2, 1, [(-.95, .7, .42), (-.35, 1.15, .55), (.3, 1.45, .55), (.95, .75, .45)], 1.6), (2, 1, [(-1.0, .5, .36), (-.1, .8, .5), (.65, 1.3, .55), (1.2, .6, .34)], 1.65),
        (-2, -1, [(-1.2, .4, .3), (-.45, .62, .4), (.35, .55, .4), (1.15, .38, .3)], 1.75), (2, -1, [(-.6, .85, .48), (.1, 1.5, .55), (.7, .95, .45)], 1.25)]
    for cx, cy, towers, half in shapes:
        base = cy - .78; v = []; f = []; body = []
        def ball(x, y, z, rr, core):
            c = Vector((cx + x, y, base + z)); i0 = len(v)
            for q in uv:
                p = c + q * rr
                if p.z < base: p.z = base + (p.z - base) * .25   # a flat-ish underside
                v.append(p); body.append((p - core).normalized())
            f.extend(tuple(i0 + i for i in t) for t in uf)
        for tx, top, rad in towers:
            core = Vector((cx + tx, .1, base + top * .35))
            for q in range(6): ball(tx, .25, .1 + q / 6 * top * .8, rad * (.75 - .06 * q), core)
            for lay in range(3):   # big puffs, then smaller ones on their skin
                for _ in range((9, 26, 46)[lay]):
                    h = rnd.random() ** .8; w = rad * math.sqrt(max(0.0, 1 - (h * .92) ** 2)); a = rnd.uniform(-math.pi, .0) if lay else rnd.uniform(0, math.tau)
                    d = w * (.45, .8, .95)[lay]; ball(tx + math.cos(a) * d, math.sin(a) * d * .8, .12 + h * (top - .2), rad * (.52, .27, .15)[lay] * (1.1 - .35 * h) * rnd.uniform(.8, 1.15), core)
        for i in range(34):
            x = rnd.uniform(-1, 1); ball(x * half, rnd.uniform(-.5, .2), .06 + rnd.random() * .14 * (1 - abs(x)), rnd.uniform(.12, .24) * (1.15 - abs(x) * .8), Vector((cx, .2, base + .1)))
        me = bpy.data.meshes.new("cl"); me.from_pydata(v, [], f); me.materials.append(m)
        me.attributes.new("body", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", [c for b in body for c in b])
        for p in me.polygons: p.use_smooth = True
        s.collection.objects.link(bpy.data.objects.new("cl", me))
    tmp = os.path.join(bpy.app.tempdir, "cumulus.png"); s.render.filepath = tmp; bpy.ops.render.render(write_still=True); panorama(tmp)

def panorama(sprites):
    import numpy as np
    def load(path):
        im = bpy.data.images.load(path); a = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(a); return a.reshape(im.size[1], im.size[0], 4)
    a = load(sprites); W, H, DEG = 6144, 768, 6144 / 360; out = np.zeros((H, W, 4), np.float32); rnd = random.Random(8)
    cells = [a[512:, :1024], a[512:, 1024:], a[:512, :1024], a[:512, 1024:]]
    def put(cell, az, base_el, width, flip, haze):
        c = cell[:, ::-1] if flip else cell; w = int(width * DEG); h = w // 2
        yy = (np.arange(h) + .5) / h * c.shape[0] - .5; xx = (np.arange(w) + .5) / w * c.shape[1] - .5   # box/bilinear resize
        k = max(1, round(c.shape[1] / w)); src = c
        if k > 1: hh, ww = c.shape[0] // k * k, c.shape[1] // k * k; q = c[:hh, :ww].copy(); q[..., :3] *= q[..., 3:]; q = q.reshape(hh // k, k, ww // k, k, 4).mean((1, 3)); q[..., :3] /= np.maximum(q[..., 3:], 1e-4); src = q; yy /= k; xx /= k
        y0 = np.clip(yy.astype(int), 0, src.shape[0] - 2); x0 = np.clip(xx.astype(int), 0, src.shape[1] - 2); fy = np.clip(yy - y0, 0, 1)[:, None, None]; fx = np.clip(xx - x0, 0, 1)[None, :, None]
        t = (src[y0][:, x0] * (1 - fx) + src[y0][:, x0 + 1] * fx) * (1 - fy) + (src[y0 + 1][:, x0] * (1 - fx) + src[y0 + 1][:, x0 + 1] * fx) * fy
        v = np.arange(h) / h; t[..., 3] *= np.clip((v - .06) / .10, 0, 1)[:, None] ** .8          # the base melts away
        t[..., :3] = t[..., :3] * (1 - haze) + np.array([.80, .88, .97]) * haze
        yb = int((base_el + 3) * DEG - h * .10); ys = np.arange(h) + yb; ok = (ys >= 0) & (ys < H); xs = (np.arange(w) + int(az * DEG)) % W
        al = t[ok][..., 3:]; o = out[np.ix_(ys[ok], xs)]; na = al + o[..., 3:] * (1 - al)
        out[np.ix_(ys[ok], xs)] = np.concatenate([(t[ok][..., :3] * al + o[..., :3] * o[..., 3:] * (1 - al)) / np.maximum(na, 1e-4), na], -1)
    for i in range(15): put(cells[2 if i % 3 else rnd.randrange(4)], i * 24 + rnd.uniform(-8, 8), rnd.uniform(-1, 2), rnd.uniform(16, 26), rnd.random() < .5, .45)   # far bank
    for i, (az, el, wd, c) in enumerate(((8, 3, 46, 0), (66, 7, 30, 2), (104, 2, 52, 3), (163, 9, 27, 1), (196, 3, 50, 1), (252, 6, 34, 2), (290, 2, 56, 0), (340, 12, 22, 2))): put(cells[c], az, el, wd, i % 2 == 1, .08)
    for i in range(7): put(cells[2], i * 51 + rnd.uniform(-12, 12), rnd.uniform(20, 32), rnd.uniform(9, 17), rnd.random() < .5, .12)
    im = bpy.data.images.new("sky", W, H, alpha=True); im.alpha_mode = "CHANNEL_PACKED"; im.pixels.foreach_set(out.ravel())
    p = os.path.abspath(os.path.join(OUT, "..", "..", "fx")); os.makedirs(p, exist_ok=True)
    im.filepath_raw = os.path.join(p, "sky_cumulus.png"); im.file_format = "PNG"; im.save()

if ONLY in ("", "boughs"): boughs()
if ONLY in ("", "clouds"): clouds()
