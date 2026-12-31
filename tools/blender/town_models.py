# Town buildings and street furniture (original designs), one glb per group; world/town_kit.gd fits them to the rules' footprints.
# Look: chunky rounded shapes, thick eaves, few confident details, bold colour (see the graphics spec). Sizes (BASE) are repeated in town_kit.gd.
# Run: ~/.local/bin/blender -b --factory-startup -t 3 -P tools/blender/town_models.py -- godot/assets/models/town [houses|city|alien|sites|props] [one model]
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, town_lib as T
from town_lib import *
args = sys.argv[sys.argv.index("--") + 1:]; OUT = os.path.abspath(args[0]); ONLY = args[1] if len(args) > 1 else ""; ONE = args[2] if len(args) > 2 else ""
rnd = T.rnd; TW, DOOR = .35, 1.9
def rows(a, b, step): n = max(1, round((b - a) / step)); return [lerp(a, b, i / n) for i in range(n + 1)]

# ------------------------------------------------------------------------------------------------ shared pieces
def window(at, yaw, w=1.0, h=1.15, tex="window", frame="cream", ft=0.0, shutters=True, box=False, inner=TW, hood=False):
    """Framed window on a wall; local +z looks out. inner = wall thickness when the room behind can be entered (0: solid)."""
    p = Part("win", "", at); p.m = Matrix.Rotation(yaw, 4, "Y"); e = .13
    p.quad([(-w / 2, -h / 2, .05), (w / 2, -h / 2, .05), (w / 2, h / 2, .05), (-w / 2, h / 2, .05)], tex)
    for s in (-1, 1): p.box((s * (w / 2 + e / 2), 0, .06), (e, h + .06, .16), frame, .025, tint=ft)
    p.box((0, h / 2 + e / 2, .08), (w + 2 * e + .1, e + .04, .22), frame, .03, tint=ft); p.box((0, -h / 2 - .07, .12), (w + 2 * e + .16, .13, .32), frame, .03, tint=ft)
    if inner:
        z = -inner - .04; p.quad([(w / 2, -h / 2, z), (-w / 2, -h / 2, z), (-w / 2, h / 2, z), (w / 2, h / 2, z)], tex)
        for s in (-1, 1): p.box((s * (w / 2 + .05), 0, z), (.12, h + .2, .08), "wood", 0); p.box((0, s * (h / 2 + .05), z), (w + .2, .12, .08), "wood", 0)
    if shutters:
        for s in (-1, 1):
            x = s * (w / 2 + e + w * .24); p.box((x, 0, .06), (w * .44, h + .1, .07), "white", .02, tint=ACC)
            for y in (-h * .3, h * .3): p.box((x, y, .11), (w * .36, .09, .05), "white", 0, tint=ACC, tone=.95)
    if box:
        p.box((0, -h / 2 - .24, .30), (w + .1, .24, .28), "wood", .02)
        for i in range(5): p.ball((-w / 2 + .1 + i * (w - .2) / 4, -h / 2 - .06 + rnd.uniform(-.02, .05), .32), .15, "leaf" if i % 2 else "green", 6, 4)
        for i in range(6): p.ball((-w / 2 + .05 + i * (w - .1) / 5, -h / 2 + .06, .36 + rnd.uniform(-.06, .08)), .065, ("red", "orange", "cream")[i % 3], 5, 3)
    if hood: p.box((0, h / 2 + .30, .26), (w + .6, .09, .62), "white", .03, rx(.35), ROOF)
    return p
def port(at, yaw, r=.6, ft=0.0, frame="cream", inner=TW, hood=False, tilt=0.0, fit=""):
    """Round window with a fat rim."""
    p = Part("port", fit, at if not fit else (0, 0, 0)); p.m = (Matrix.Translation(V(at)) if fit else Matrix.Identity(4)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Rotation(-tilt, 4, "X")
    def disc(z, rr, flip):
        ring = [V((math.cos(math.tau * i / 16) * rr, math.sin(math.tau * i / 16) * rr, z)) for i in range(16)]; uv = [cell_uv("round", .5 + .42 * q.x / rr, .5 + .42 * q.y / rr) for q in ring]
        ids = [p.vert(q) for q in ring]; p.face(ids[::-1] if flip else ids, uv[::-1] if flip else uv)
    disc(.07, r, False)
    prof = [(1.0, .05), (1.02, .17), (1.12, .2), (1.24, .15), (1.28, -.05)]
    p.loft([[V((math.cos(-math.tau * i / 20) * r * a, math.sin(-math.tau * i / 20) * r * a, z)) for i in range(20)] for a, z in prof], frame, tint=ft)
    if inner: disc(-inner - .05, r, True)
    if hood:
        arc = [math.radians(200 - 220 * i / 10) for i in range(11)]
        p.loft([[V((math.cos(a) * r * k, math.sin(a) * r * k, z)) for a in arc] for k, z in ((1.3, .5), (1.42, .5), (1.42, -.5))], "white", closed=False, tint=ROOF)
        p.loft([[V((math.cos(a) * r * 1.3, math.sin(a) * r * 1.3, z)) for a in arc] for z in (-.5, .5)], "white", closed=False, tint=ROOF, flip=False)
    return p
def arch(at, w=DOOR, spring=1.62, th=.80, z0=-.72, z1=.34, tex="plaster", tint=0.0, key=True):
    """Round-topped door surround, open in the middle, hiding the cut edges of the wall behind it."""
    p = Part("arch", "", at); r = w / 2; path = [(1, 0), (1, spring * .5), (1, spring)] + [(math.cos(math.pi * i / 10), None, math.sin(math.pi * i / 10)) for i in range(1, 10)] + [(-1, spring), (-1, spring * .5), (-1, 0)]
    def ln(k, z): return [V((q[0] * (r + k), q[1], z)) if q[1] is not None else V((q[0] * (r + k), spring + q[2] * (r + k), z)) for q in path]
    p.loft([ln(0, z0), ln(0, z1 - .06), ln(.06, z1), ln(th - .06, z1), ln(th, z1 - .06), ln(th, z0), ln(0, z0)], tex, tint=tint, closed=False, flip=True)
    if key: p.box((0, spring + r + th * .55, z1 - .02), (.42, .5, .2), "white", .05, tint=ACC)
    p.box((0, .05, (z0 + z1) / 2), (w + .3, .10, z1 - z0), "plank", 0, tone=.3); p.box((0, .05, z1 + .22), (w + .8, .10, .7), "stone", .03); return p
def door_leaf(at, side=-1, h=2.25):
    p = Part("leaf", "", at); p.box((side * (DOOR / 2 + .60), h / 2 + .04, .11), (.92, h, .08), "door", .015, tint=ACC); return p
def shut_door(at, w=1.5, h=2.4, canopy=True, tint=ACC, jamb="cream", jt=0.0, deep=1.3):
    """A closed door for buildings that open into their own map."""
    p = Part("door", "", at); p.quad([(-w / 2, 0, .06), (w / 2, 0, .06), (w / 2, h, .06), (-w / 2, h, .06)], "door", ACC)
    for s in (-1, 1): p.box((s * (w / 2 + .15), h / 2 + .08, .06), (.3, h + .16, .26), jamb, .04, tint=jt)
    p.box((0, h + .22, .08), (w + .8, .34, .34), jamb, .05, tint=jt); p.box((0, .05, .4), (w + 1.2, .1, .9), "stone", .03)
    if canopy:
        p.box((0, h + .62, deep / 2), (w + 1.3, .16, deep), "white", .05, tint=tint)
        for s in (-1, 1): p.tube([(s * (w / 2 + .5), h + 1.3, .05), (s * (w / 2 + .5), h + .68, deep - .15)], .035, "iron", 5, ends=False); p.ball((s * (w / 2 + .42), h - .2, .3), .15, "glow", 8, 5)
    return p
def bush(p, c, r, flowers=0, tex="green", sq=.8):
    p.ball(c, r, tex, 11 if r > .5 else 8, 7 if r > .5 else 5, sq, .2, tone=rnd.uniform(.4, .8)); c = V(c)
    for _ in range(flowers):
        a = rnd.uniform(0, math.tau); h = rnd.uniform(.2, .8); p.ball(c + V((math.sin(a) * r * .95 * math.cos(h), r * sq * math.sin(h), math.cos(a) * r * .95 * math.cos(h))), r * .13, rnd.choice(("red", "orange", "cream", "brass")), 5, 3)
def rail(p, ring, h=.9, tex="cream", tint=0.0, step=1):
    p.tube([q + V((0, h, 0)) for q in ring], .06, tex, 5, tint, closed=True); p.tube([q + V((0, h * .5, 0)) for q in ring], .035, tex, 4, tint, closed=True)
    for q in ring[::step]: p.box(q + V((0, h / 2, 0)), (.08, h, .08), tex, 0, tint=tint)

# ------------------------------------------------------------------------------------------------ square walk-in houses
def shell(W, D, H, tex="plaster", tint=WALL, base="stone", r=.32):
    """Thick rounded walls with the doorway cut in the front, stone plinth, floor boards, ceiling. Returns [walls]."""
    p = Part("walls", "body"); hx, hz, d = W / 2, D / 2, DOOR / 2; n = len(rrect(1, 1, .1, 0, 3, .5)); DH = 2.32
    door = lambda i, j: i in (0, n - 1)
    ys = [-.05, .5, 1.1, 1.7, DH]; up = [DH, 2.7, H - .35, H]
    if tex == "plank": ys = [-.05, .58, 1.16, 1.74, DH]; up = [DH] + rows(DH, H, .8)[1:]
    v = "band" if tex == "plank" else None
    p.loft([rrect(hx, hz, r, y, 3, d) for y in ys], tex, v, tint, skip=door); p.loft([rrect(hx, hz, r, y, 3, d) for y in up], tex, v, tint)
    p.loft([rrect(hx - TW, hz - TW, .02, y, 3, d) for y in (0, 1.2, DH)], "plaster", None, 0, .75, skip=door, flip=True); p.loft([rrect(hx - TW, hz - TW, .02, y, 3, d) for y in (DH, H)], "plaster", None, 0, .75, flip=True)
    for s in (-1, 1): p.quad([(s * d, 0, hz - TW * (s > 0)), (s * d, 0, hz - TW * (s < 0)), (s * d, DH, hz - TW * (s < 0)), (s * d, DH, hz - TW * (s > 0))][::-1 if s > 0 else -1][::-1], "beam")
    p.quad([(-d, DH, hz - TW), (d, DH, hz - TW), (d, DH, hz), (-d, DH, hz)], "beam")
    if base:
        b = .07; p.loft([rrect(hx + b, hz + b, r + b, y, 3, d) for y in (-.45, .42)] , base, "band", skip=door); p.loft([rrect(hx + b, hz + b, r + b, .42, 3, d), rrect(hx - .02, hz - .02, r, .50, 3, d)], base, (.8, 1), tone=.9, skip=door)
    p.floor(rrect(hx - TW + .02, hz - TW + .02, .02, .10, 0), "plank", 0, .3); p.quad([(-d, .10, hz), (d, .10, hz), (d, .10, hz - TW), (-d, .10, hz - TW)], "plank", 0, .3)
    p.cap(rrect(hx - TW + .02, hz - TW + .02, .02, H - .04, 0), "plaster", 0, .8, down=True)
    return p
def doorway(D, post="beam", leaf=True):
    """Timber frame of the open doorway, step and an open leaf."""
    p = Part("frame", "", (0, 0, D / 2)); d = DOOR / 2
    for s in (-1, 1): p.box((s * (d + .09), 1.2, .02), (.22, 2.5, .24), post, .03)
    p.box((0, 2.47, .04), (DOOR + .7, .28, .30), post, .04); p.box((0, .05, .45), (DOOR + .7, .10, .8), "stone", .03); p.box((0, .05, .95), (DOOR + 1.1, .09, .5), "stone", .03)
    return [p, door_leaf((0, 0, D / 2))] if leaf else [p]
def hip(W, D, H, rise, over=.75, r=.5, curve=1.35, tex="roof", steps=None, ridge=True, thick=.2, tint=ROOF, soffit=True):
    """Four-sided roof with a bell curve: real tile courses, a fat eave, ridge rolls."""
    p = Part("roof", "roof"); hx, hz = W / 2, D / 2; run = hz + over; k = steps or round(math.hypot(run, rise) / .36)
    def ring(t, up=0.0): y = H - .28 + (rise + .28) * (t ** curve); a = run * (1 - t); return rrect(max(hx - hz, .05) + a + .03, a + .03, r * (1 - t) + .02, y + up)
    lip = .055 if tex == "roof" else 0
    if tex == "roof":
        for i in range(k):
            j = i % 4; p.loft([ring(i / k, lip), ring((i + 1) / k, .01)], tex, (j / 4 + .004, (j + 1) / 4 - .004), tint, tone=rnd.uniform(.4, .65)); p.loft([ring(i / k, -.04), ring(i / k, lip)], "white", tint=tint, tone=.35)
    else: p.loft([ring(i / k) for i in range(k + 1)], tex, (.02, .98), tint)
    e = ring(0, .0); low = [q - V((0, thick, 0)) for q in e]; p.loft([low, [q + V((0, lip, 0)) for q in e]], "white" if tex == "roof" else tex, tint=tint, tone=.8)
    if soffit: inn = rrect(hx - .05, hz - .05, .3, H - .06); p.loft([[q + V((0, 0, 0)) for q in inn], low], "plank", (0, 1), 0, .15)
    if ridge:
        xr = max(hx - hz, .05); p.tube([(-xr - .15, H + rise + .05, 0), (xr + .15, H + rise + .05, 0)], .17, "white", 8, tint, .75)
        for sx in (-1, 1):
            for sz in (-1, 1):
                pts = []
                for i in range(9): t = i / 8; y = H - .28 + (rise + .28) * t ** curve; a = run * (1 - t); q = r * (1 - t) * .29; pts.append((sx * (xr + a - q), y + .07, sz * (a - q)))
                p.tube(pts, .11, "white", 6, tint, .75)
            p.ball((sx * (xr + .15), H + rise + .18, 0), .24, "white", 8, 6, tint=ACC)
    return p
def gable(W, D, H, rise, over=.7, fz=.75, sag=.12, wall="plaster", wt=WALL, trim=ACC, tex="roof", curl=.0):
    """Two slopes, ridge along z, with a slight sag, tile courses, painted barge boards; closes both gable walls."""
    p = Part("roof", "roof"); hx, hz = W / 2, D / 2; L = hz + fz; n = round(math.hypot(hx + over, rise) / .36)
    def pt(t, z, up=0.0):   # t 0 eave .. 1 ridge
        x = (hx + over) * (1 - t); y = H + rise * (1 - x / hx) if x <= hx else H - rise * (x - hx) / hx * .72; y -= math.sin(math.pi * t) * sag; return x, y + up + curl * abs(z / L) ** 3
    zs = [lerp(-L, L, i / 8) for i in range(9)]
    for s in (-1, 1):
        for i in range(n):
            j = i % 4; a = [V((s * pt(i / n, z, .06)[0], pt(i / n, z, .06)[1], z)) for z in zs]; b = [V((s * pt((i + 1) / n, z)[0], pt((i + 1) / n, z, .01)[1], z)) for z in zs]; c = [q - V((0, .1, 0)) for q in a]
            if s > 0: a, b, c = a[::-1], b[::-1], c[::-1]
            p.loft([a, b], tex, (j / 4 + .004, (j + 1) / 4 - .004), ROOF, rnd.uniform(.4, .65), closed=False); p.loft([c, a], "white", tint=ROOF, tone=.35, closed=False)
        under = [[V((s * pt(t, z)[0], pt(t, z, -.10 - .05 * t)[1], z)) for z in zs][::-s] for t in (0, .3, .6, .85, 1)]; p.loft(under, "plank", "band", 0, .15, closed=False, flip=True)
        for z in (-L, L):   # barge boards follow the slope
            q = [V((s * pt(t, z)[0], pt(t, z, -.02)[1], z)) for t in (0, .33, .66, 1)]
            for u, w in zip(q, q[1:]): d = w - u; p.box((u + w) / 2, (d.length + .06, .30, .13), "white", .03, rz(math.atan2(d.y, d.x)), trim, .7)
    for f in (-1, 1):   # gable walls
        z = f * (hz - .02); ts = [min(1, k * .9 / rise) for k in range(math.ceil(rise / .9) + 1)]
        p.loft([[V((x * hx * max(1 - t, .002), H - .02 + (rise - .1) * t, z)) for x in (-1, -.5, 0, .5, 1)][::f] for t in ts], wall, "band", wt, closed=False)
    p.tube([(0, pt(1, z)[1] + .06, z) for z in (-L - .1, -L * .5, 0, L * .5, L + .1)], .17, "white", 8, ROOF, .75)
    return p
def chimney(x, y, z, h=1.5, w=.7):
    p = Part("chim", "roof"); p.box((x, y + h / 2, z), (w, h, w), "stone", .05); p.box((x, y + h + .06, z), (w + .24, .2, w + .24), "stone", .05)
    for s in (-1, 1): p.lathe((x + s * w * .2, y + h + .16, z), [(.12, 0), (.1, .32), (.07, .32)], "clay", 8)
    return p
def dormer(x, y, z, r=.42):
    """Little round-topped roof window, facing the front."""
    p = Part("dorm", "roof"); w = r + .3; prof = [(-w, 0), (-w, .55)] + [(-math.cos(math.pi * i / 8) * w, .55 + math.sin(math.pi * i / 8) * w) for i in range(1, 8)] + [(w, .55), (w, 0)]
    p.loft([[V((x + a * k, y + b * k, zz)) for a, b in prof][::-1] for k, zz in ((1, z), (1, z - 2.0))][::-1], "plaster", tint=WALL, closed=False)
    f = [V((x + a, y + b, z)) for a, b in prof]; c = [p.vert(q) for q in f]; p.face(c[::-1], [strip_uv("plaster", q.x / 14, .5 + (q.y - y - .6) / 2.6) for q in f][::-1], WALL)
    ar = prof[1:-1]; p.loft([[V((x + a * k, y + .55 + (b - .55) * k, zz)) for a, b in ar] for k, zz in ((1.02, z + .22), (1.2, z + .22), (1.2, z - 2.0))], "white", tint=ROOF, closed=False, flip=False, tone=.7)
    return [p, port((x, y + .62, z), 0, r, inner=0, fit="roof")]
def timber(W, D, H):
    """Dark posts, rails and braces laid over plaster."""
    p = Part("timb", "body"); hx, hz = W / 2, D / 2; o = .03
    for sx in (-1, 1):
        for sz in (-1, 1): p.box((sx * (hx - .10), H / 2, sz * (hz - .10)), (.34, H, .34), "beam", .05)
    for sz in (-1, 1):
        p.box((0, H - .14, sz * (hz + o)), (W - .3, .28, .16), "beam", .03)
        for sx in (-1, 1):
            if sz < 0: p.box((sx * hx * .36, H / 2, sz * (hz + o)), (.2, H, .13), "beam", .03)
            p.box((sx * (hx - .62), H - .72, sz * (hz + o)), (.16, 1.25, .11), "beam", .02, rz(sx * .72))
    for sx in (-1, 1):
        p.box((sx * (hx + o), H - .14, 0), (.16, .28, D - .3), "beam", .03)
        for z in (-hz * .02,): p.box((sx * (hx + o), H / 2, z), (.13, H, .2), "beam", .03)
        for s in (-1, 1): p.box((sx * (hx + o), H - .72, s * (hz - .62)), (.11, 1.25, .16), "beam", .02, rx(s * -.72))
    return p
def porch(D, H=2.75, w=3.3, deep=1.25, tex="roof"):
    p = Part("porch", "", (0, 0, D / 2)); k = 4
    for i in range(k):
        a, b = i / k, (i + 1) / k; f = lambda t, up: [V((-w / 2, H + .75 * t + up, deep * (1 - t))), V((w / 2, H + .75 * t + up, deep * (1 - t)))]
        p.loft([f(a, .05), f(b, .0)], tex, (i / 4 + .004, (i + 1) / 4 - .004), ROOF, closed=False); p.loft([f(a, -.08), f(a, .05)], "white", tint=ROOF, tone=.35, closed=False)
    p.quad([(w / 2, H - .08, deep), (-w / 2, H - .08, deep), (-w / 2, H + .62, 0), (w / 2, H + .62, 0)], "plank", 0, .15)
    for s in (-1, 1): p.box((s * (w / 2 - .2), H / 2, deep - .16), (.2, H, .2), "beam", .04); p.box((s * (w / 2 - .2), H - .08, deep * .5), (.16, .18, deep), "beam", .03); p.box((s * w / 2, H + .30, deep / 2), (.09, .2, deep * 1.18), "white", .02, rx(math.atan2(.75, deep)), ACC)
    p.box((0, H - .10, deep - .16), (w, .2, .2), "beam", .04); return p
def side_windows(W, D, H, y=1.75, **k):
    out = [window((2.35 if W < 8.5 else 2.55, y, D / 2), 0, 1.0, 1.15, **{**k, "shutters": False, "box": True})]
    for s in (-1, 1): out.append(window((s * W / 2, y, -.05 * D), s * math.pi / 2, **k))
    return out + [window((-W * .24, y, -D / 2), math.pi, **k), window((W * .24, y, -D / 2), math.pi, **k)]
def lantern(at, yaw=0.0):
    p = Part("lant", "", at); p.m = Matrix.Rotation(yaw, 4, "Y"); p.tube([(0, .3, 0), (0, .38, .3), (0, .22, .36)], .03, "iron", 5); p.lathe((0, -.16, .36), [(.08, 0), (.13, .05), (.13, .3), (.04, .4)], "glow", 8); p.lathe((0, .13, .36), [(.18, 0), (.03, .16)], "iron", 8); return p
HOUSE = {"farm_a": (8.8, 7.4, 3.7), "farm_b": (8.4, 7.4, 3.8), "farm_c": (9.0, 7.6, 3.6), "harbor_a": (8.2, 6.6, 4.1), "harbor_b": (8.4, 6.8, 4.1)}
def house(tag):
    W, D, H = HOUSE[tag]; ps = []
    if tag == "farm_a": ps = [shell(W, D, H), hip(W, D, H, 3.6), chimney(-2.6, H + 1.0, -1.2, 2.6), *dormer(1.7, H + .55, D / 2 - .55), *side_windows(W, D, H), *doorway(D), lantern((-1.45, 2.35, D / 2))]
    if tag == "farm_b": ps = [shell(W, D, H), timber(W, D, H), gable(W, D, H, 3.7, curl=.35), porch(D), chimney(2.1, H + .9, -1.6, 2.9), port((0, H + 1.5, D / 2), 0, .55, inner=0, fit="roof"), *side_windows(W, D, H), *doorway(D)]
    if tag == "farm_c":
        ps = [shell(W, D, H, base="stone", r=.6), hip(W, D, H, 3.5, .95, 2.2, .72, "thatch", 12, False, .42, 0), chimney(3.0, H + .4, -.6, 3.0, .9), *side_windows(W, D, H), *doorway(D), lantern((-1.45, 2.35, D / 2))]
        q = Part("ridge", "roof"); q.tube([(-1.5, H + 3.42, 0), (-.7, H + 3.62, 0), (.7, H + 3.62, 0), (1.5, H + 3.42, 0)], .34, "thatch", 8, tone=.9)
        for x in (-1.1, -.4, .4, 1.1): q.tube([(x, H + 3.0, -.75), (x, H + 3.95, 0), (x, H + 3.0, .75)], .07, "wood", 5)
        ps += [q, *dormer(-.1, H + .5, D / 2 - .2, .4)]
    if tag == "harbor_a":
        ps = [shell(W, D, H, "plank"), gable(W, D, H, 3.5, wall="plank", trim=0, curl=.15), porch(D, 2.8, 3.2, 1.2), port((0, H + 1.45, D / 2), 0, .6, inner=0, fit="roof"), *side_windows(W, D, H), *doorway(D, "cream"), chimney(-2.0, H + .9, -1.4, 2.7, .6)]
        q = Part("corn", "body")
        for sx in (-1, 1):
            for sz in (-1, 1): q.box((sx * (W / 2 - .1), H / 2, sz * (D / 2 - .1)), (.34, H, .34), "cream", .04)
        ps.append(q); q = Part("ring", "", (-3.1, 1.9, D / 2)); q.tube([(math.cos(math.tau * i / 14) * .34, math.sin(math.tau * i / 14) * .34, .16) for i in range(14)], .1, "red", 6, closed=True); ps.append(q)
        for a in range(4): t = math.tau * a / 4 + .4; q.box((math.cos(t) * .34, math.sin(t) * .34, .16), (.14, .23, .23), "cream", .02, rz(t + math.pi / 2))
    if tag == "harbor_b":
        ps = [shell(W, D, H, "plank", r=.3), hip(W, D, H, 2.9, .8, .7, 1.15, ridge=False), *side_windows(W, D, H, hood=True), *doorway(D, "cream"), lantern((-1.45, 2.35, D / 2))]
        q = Part("cup", "roof"); c = (0, H + 2.0, 0); q.loft([[p + V(c) for p in rrect(1.15, 1.0, .25, y)] for y in (0, .5)], "plank", "band", WALL); q.loft([[p + V(c) for p in rrect(1.1, .95, .25, y)] for y in (.5, 1.5)], "ribbon", (0, 1), 0, reps=.5)
        q.loft([[p + V(c) for p in rrect(a, b, .3, y)] for a, b, y in ((1.05, .9, 1.5), (1.5, 1.35, 1.42), (1.52, 1.37, 1.58))], "white", tint=ROOF, tone=.7)
        for i in range(4): q.loft([[p + V(c) for p in rrect(max(.03, 1.52 * (1 - t)), max(.03, 1.37 * (1 - t)), .3 * (1 - t) + .02, 1.6 + 1.15 * t ** 1.2)] for t in (i / 4, (i + 1) / 4)], "roof", (i / 4, i / 4 + .24), ROOF)
        q.tube([(0, H + 4.6, 0), (0, H + 6.0, 0)], .05, "iron", 5); q.quad([(.05, H + 5.45, 0), (.9, H + 5.6, 0), (.9, H + 5.75, 0), (.05, H + 5.95, 0)], "white", ACC, wind=.6, both=True); ps.append(q)
    return ps
def room(round_=False):
    """Simple furniture; every piece rides on its anchor."""
    out = []; P = lambda x, z: out.append(Part("f", "", (x, 0, z))) or out[-1]; zt = -.9 if not round_ else -1.0; xt = -1.5 if not round_ else 0
    q = P(xt, zt); q.lathe((0, .66, 0), [(.02, 0), (.78, 0), (.82, .05), (.78, .10), (.01, .10)], "wood", 16); q.lathe((0, .1, 0), [(.34, 0), (.1, .12), (.09, .56)], "wood", 8); q.lathe((.1, .77, .1), [(.05, 0), (.13, .08), (.15, .16), (.1, .16), (.05, .04)], "blue", 9); q.lathe((-.3, .77, -.1), [(.2, 0), (.24, .03), (.0, .02)], "cream", 10)
    q.floor(circle(1.6, .115, 20), "plaster", ACC, .5)
    for a in (.8, 2.9, 4.9): c = (math.sin(a) * 1.15, .1, math.cos(a) * 1.15); q.lathe(c, [(.2, 0), (.17, .4), (.24, .42), (.24, .5), (.0, .53)], "wood", 9)
    if not round_:
        q = P(3.2, -2.3); q.box((0, .32, 0), (1.3, .3, 2.1), "wood", .05); q.box((0, .56, .1), (1.2, .22, 1.85), "white", .08, tint=ROOF); q.box((0, .60, -.75), (1.0, .22, .45), "cream", .09); q.box((0, .75, -1.05), (1.35, 1.1, .12), "wood", .06)
        q = P(-3.7, .9); q.box((.1, .95, 0), (.45, 1.9, 1.5), "wood", .04)
        for y in (.45, 1.0, 1.5):
            for z in (-.5, -.2, .1, .42): q.box((.36, y, z), (.1, rnd.uniform(.24, .36), .2), rnd.choice(("red", "blue", "green", "cream", "orange")), 0)
    else:
        q = P(-2.6, -1.6); q.box((0, .3, 0), (1.9, .3, 1.1), "wood", .05, ry(.95)); q.box((0, .52, 0), (1.8, .2, 1.0), "white", .08, ry(.95), ROOF)
        q = P(2.7, -1.5); q.box((0, .6, 0), (1.1, 1.2, .5), "wood", .05, ry(-1.05)); q.ball((0, 1.36, 0), .2, "leaf", 7, 5, lump=.3)
    return out

# ------------------------------------------------------------------------------------------------ round walk-in houses: radius 5.5, wall 3.4
R, WH, NG = 5.5, 3.4, 52
def drum(tex="plaster", tint=WALL, bulge=0.0, base="stone", inner=.82):
    """The hollow round wall with its doorway, plinth, floor and ceiling."""
    p = Part("wall", "body"); n = NG   # the gap: two faces either side of the front = +-14 degrees: 1.9 m clear at the smallest radius (4), hidden by arch() at the largest (7)
    ys = [-.05, .55, 1.3, 2.5] if tex != "plank" else [-.05, .85, 1.7, 2.5]; f = lambda y: R + .06 + bulge * math.sin(math.pi * min(1, max(0, y / WH)))
    sk = lambda i, j: i < 2 or i >= n - 2; v = "band" if tex == "plank" else None
    p.loft([circle(f(y), y, n) for y in ys], tex, v, tint, skip=sk); p.loft([circle(f(y), y, n) for y in (2.5, 3.0, WH + .02)], tex, v, tint)
    p.loft([circle(R - TW, y, n) for y in (0, 1.3, 2.5)], "plaster", None, 0, inner, skip=sk, flip=True); p.loft([circle(R - TW, y, n) for y in (2.5, WH)], "plaster", None, 0, inner, flip=True)
    if base: p.loft([circle(R + .20, y, n) for y in (-.5, .48)], base, "band", skip=sk); p.loft([circle(R + .20, .48, n), circle(R + .04, .58, n)], base, (.8, 1), tone=.9, skip=sk)
    p.floor(circle(R - .1, .10, 24), "plank", 0, .3); p.cap(circle(R - .1, WH - .05, 24), "plaster", 0, .8, down=True); return p
def around(r, a): return (math.sin(a) * r, 0, math.cos(a) * r)
def at_wall(a, y, r=R + .05): return (math.sin(a) * r, y, math.cos(a) * r)
def eave(over=.55, tex="white", tint=ROOF, y=WH, th=.26, r=R):
    p = Part("eave", "roof"); p.lathe((0, y, 0), [(r - .1, -.10), (r + over - .12, -.12), (r + over, 0), (r + over - .02, th - .06), (r + over - .14, th), (r - .3, th + .06)], tex, NG, tint=tint, tone=.75); return p
def ribbed(y0, r0, h, n=10, a=ROOF, b=WALL, bt="cream", amp=.045, sub=4, top=.0):
    """Umbrella dome: alternating coloured gores that bulge between ribs."""
    p = Part("dome", "roof"); N = n * sub; rw = 9; w = lambda ang: (1 + amp * abs(math.sin(ang * n / 2)), 0); rings = []
    for j in range(rw + 1): t = math.pi / 2 * j / rw * (1 - top); rings.append(circle(max(r0 * math.cos(t), .02), y0 + h * math.sin(t), N, wave=w))
    p.loft(rings, "plaster", tint=a, skip=lambda i, j: i // sub % 2 == 1); p.loft(rings, "plaster" if bt == "cream" else bt, tint=b, skip=lambda i, j: i // sub % 2 == 0, tone=.6)
    for i in range(n):
        ang = math.tau * i / n; q = [V((math.sin(ang) * r0 * math.cos(t), y0 + h * math.sin(t), math.cos(ang) * r0 * math.cos(t))) for t in [math.pi / 2 * k / 7 * (1 - top) for k in range(8)]]; p.tube(q, .07, "white", 5, a, .85, ends=False)
    return p
def cupola(p, y, r=1.0, h=1.0, tint=ROOF, n=16):
    p.lathe((0, y, 0), [(r * 1.15, 0), (r * 1.15, .16), (r, .2)], "white", n, tint=tint); p.loft([circle(r * .95, y + v, n) for v in (.15, .15 + h)], "ribbon", (0, 1), reps=.5); p.lathe((0, y + .12 + h, 0), [(r * .9, .0), (r * 1.4, -.04), (r * 1.42, .1), (r * .95, .42), (r * .4, .75), (.12, 1.0)], "white", n, tint=tint, tone=.8)
    p.ball((0, y + h + 1.2, 0), .2, "brass", 8, 6)
def round_windows(ps, kind="wide", r=R + .06, **k):
    for a in (.72, -.72, 1.45, -1.45, 2.35, -2.35):
        if kind == "wide": ps.append(window(at_wall(a, 1.75, r), a, 1.35, 1.25, shutters=False, box=abs(a) < 1, ft=0, **k))
        else: ps.append(port(at_wall(a, 1.85, r), a, .55, **k))
def city(tag):
    ps = [drum(), arch((0, 0, R), tint=0, tex="plaster"), door_leaf((0, 0, R + .02))][:2]
    if tag == "a":
        round_windows(ps); ps += [eave(), ribbed(WH + .2, R + .15, 4.5)]; q = Part("top", "roof"); cupola(q, WH + 4.45, .95, .75); ps.append(q)
    if tag == "b":   # two storeys: a balcony with plants round a smaller drum
        round_windows(ps, "port"); q = Part("top", "roof"); q.lathe((0, WH, 0), [(R - .1, -.12), (R + .5, -.1), (R + .55, .16), (R + .5, .24), (3.6, .24)], "white", NG, tint=ROOF, tone=.75); rail(q, circle(R + .3, WH + .24, 24), .85, "cream", step=2)
        r2 = 3.75; q.loft([circle(r2, WH + y, 32) for y in (.2, .8)], "plaster", tint=WALL); q.loft([circle(r2 - .05, WH + y, 32) for y in (.8, 2.2)], "ribbon", (0, 1)); q.loft([circle(r2, WH + y, 32) for y in (2.2, 2.7)], "plaster", tint=WALL)
        q.lathe((0, WH + 2.6, 0), [(r2 - .1, 0), (r2 + .75, -.05), (r2 + .8, .14)], "white", 32, tint=ROOF, tone=.7)
        for i in range(8): t0, t1 = i / 8, (i + 1) / 8; g = lambda t, u: circle(max(.03, (r2 + .8) * (1 - t)), WH + 2.75 + 2.1 * t ** 1.25 + u, 32); q.loft([g(t0, .05), g(t1, 0)], "roof", (i % 4 / 4 + .004, i % 4 / 4 + .246), ROOF); q.loft([g(t0, -.05), g(t0, .05)], "white", tint=ROOF, tone=.35)
        q.lathe((0, WH + 4.7, 0), [(.35, 0), (.4, .15), (.12, .3), (.05, 1.6), (.0, 1.6)], "white", 8, tint=ACC)
        for a in (.5, 1.3, 2.6, 3.7, 4.6, 5.6): q.lathe(V(around(4.75, a)) + V((0, WH + .24, 0)), [(.26, 0), (.34, .42), (.26, .42)], "clay", 9); bush(q, V(around(4.75, a)) + V((0, WH + .9, 0)), .46, 5, rnd.choice(("green", "leaf")))
        ps.append(q)
    if tag == "c":   # smooth shell with big hooded round windows and a planted ring
        round_windows(ps); ps.append(eave(.4)); q = Part("top", "roof"); q.lathe((0, WH + .15, 0), [((R + .1) * math.cos(t), 4.2 * math.sin(t)) for t in [math.pi / 2 * i / 9 for i in range(9)]] + [(.02, 4.2)], "plaster", NG, tint=WALL)
        for k, t in ((0, .30), (1, 1.05)): q.lathe((0, WH + .15 + 4.2 * math.sin(t), 0), [((R + .16) * math.cos(t), -.16), ((R + .30) * math.cos(t), 0), ((R + .12) * math.cos(t), .18)], "white", NG, tint=ROOF, tone=.8)
        for i in range(4): a = math.pi / 4 + i * math.pi / 2; ps.append(port((math.sin(a) * 4.55, WH + 2.55, math.cos(a) * 4.55), a, .8, ROOF, "white", 0, True, .25, "roof"))
        for i in range(9): a = math.tau * i / 9; bush(q, V(around(2.55, a)) + V((0, WH + 3.95, 0)), .5, 3, "green" if i % 2 else "leaf")
        q.lathe((0, WH + 4.2, 0), [(1.0, 0), (1.05, .9), (.8, 1.2), (.2, 1.4)], "metal", 14, tint=ROOF); q.tube([(.5, WH + 5.2, 0), (.5, WH + 7.0, 0)], .05, "iron", 5); q.ball((.5, WH + 7.0, 0), .14, "red", 7, 5); ps.append(q)
    return ps

# ------------------------------------------------------------------------------------------------ city blocks (solid)
def office(tag, H):
    W, D = 15.0, 12.0; hx, hz = W / 2, D / 2; p = Part("block", "body"); q = Part("top", "roof"); ps = [p, q]; r = 2.6 if tag == "a" else 1.0; F = 4.0; n = round(H / F); fh = [4.4 + (H - 4.4) * i / (n - 1) for i in range(n)]
    p.loft([rrect(hx, hz, r, y, 5) for y in (-.05, .7)], "stone", "band"); p.loft([rrect(hx, hz, r, .7, 5), rrect(hx - .14, hz - .14, r, .72, 5)], "stone", (.8, 1), tone=.9); p.loft([rrect(hx - .12, hz - .12, r, y, 5) for y in (.7, 3.2)], "ribbon", (0, 1), ACC if tag == "b" else 0, .55); p.loft([rrect(hx, hz, r, y, 5) for y in (3.2, 4.4)], "plaster", tint=WALL)
    led = lambda y, t=0.0, o=.28: p.loft([rrect(hx + a, hz + a, r + a, y + b, 5) for a, b in ((-.02, -.16), (o, -.14), (o + .03, .06), (o - .05, .12), (-.02, .12))], "white", tint=t, tone=.8)
    led(4.4, ROOF, .4)
    for y0, y1 in zip(fh, fh[1:]):
        k = (y1 - y0); p.loft([rrect(hx, hz, r, y, 5) for y in (y0, y0 + k * .28)], "plaster", tint=WALL); p.loft([rrect(hx - .16, hz - .16, r, y, 5) for y in (y0 + k * .28, y0 + k * .78)], "ribbon", (0, 1), 0 if tag == "a" else WALL); p.loft([rrect(hx, hz, r, y, 5) for y in (y0 + k * .78, y1)], "plaster", tint=WALL)
        p.loft([rrect(hx - .16, hz - .16, r, y0 + k * .28, 5), rrect(hx, hz, r, y0 + k * .28, 5)][::-1], "white", tone=.9); p.loft([rrect(hx, hz, r, y0 + k * .78, 5), rrect(hx - .16, hz - .16, r, y0 + k * .78, 5)][::-1], "white", tone=.4)
        if y1 < H - .1: led(y1, 0, .16)
    if tag == "a":   # fins, barrel penthouse
        for sz in (-1, 1):
            for x in (-3.4, 3.4): p.box((x, H / 2 + 2.2, sz * (hz + .1)), (.42, H - 4.4, .5), "white", .05, tint=ROOF, tone=.8)
        q.loft([rrect(hx + a, hz + a, r + a, H + b, 5) for a, b in ((0, -.1), (.45, -.05), (.5, .25), (.4, .5), (.1, .5), (.05, .1))], "white", tint=ROOF, tone=.8); q.cap(rrect(hx, hz, r, H + .12, 5), "grey")
        bx, bz = 4.6, 3.6; arc = lambda z, k=1.0: [V((math.cos(math.pi * i / 14) * bx * k, H + .1 + math.sin(math.pi * i / 14) * 3.9 * k, z)) for i in range(15)]
        q.loft([arc(bz)[::1], arc(-bz)[::1]], "metal", (0, 1), ROOF, closed=False, reps=.5, flip=True); q.loft([arc(bz + .25, 1.05), arc(bz - .3, 1.05)], "white", tint=0, closed=False, tone=.9, flip=True); q.loft([arc(-bz + .3, 1.05), arc(-bz - .25, 1.05)], "white", closed=False, tone=.9, flip=True)
        for s in (-1, 1):
            a = arc(s * bz); ids = [q.vert(v) for v in a]; q.face(ids if s > 0 else ids[::-1], [cell_uv("cream", .5 + v.x / 12, (v.y - H) / 4) for v in (a if s > 0 else a[::-1])]); q.quad([(-2.9 * s, H + .5, s * (bz + .06)), (2.9 * s, H + .5, s * (bz + .06)), (2.9 * s, H + 2.4, s * (bz + .06)), (-2.9 * s, H + 2.4, s * (bz + .06))], "ribbon", ROOF)
        for x, z in ((6.1, 4.6), (-6.1, 4.6), (6.1, -4.6), (-6.1, -4.6)): q.box((x, H + .5, z), (1.3, .8, 1.3), "wood", .06); bush(q, (x, H + 1.3, z), .85, 6)
    else:   # corner drum with a cap, roof garden, water tank
        c = (hx - 1.7, 0, hz - 1.5); p.lathe(c, [(2.5, 4.4), (2.5, H + 0)], "plaster", 24, tint=ROOF)
        for y0, y1 in zip(fh, fh[1:]): k = y1 - y0; p.lathe(c, [(2.56, y0 + k * .25), (2.56, y0 + k * .8)], "ribbon", 24, v=(0, 1), tint=0); [p.lathe(c, [(2.5, y - .08), (2.74, y - .06), (2.74, y + .06), (2.5, y + .08)], "white", 24, tone=.9) for y in (y0 + k * .25, y0 + k * .8)]
        q.lathe(c, [(2.5, H - .1), (2.5, H + 1.6)], "plaster", 24, tint=ROOF); q.lathe(c, [(2.52, H + .4), (2.52, H + 1.4)], "ribbon", 24, v=(0, 1)); q.lathe(c, [(2.4, H + 1.6), (3.0, H + 1.55), (3.05, H + 1.8), (2.6, H + 2.5), (1.7, H + 3.4), (.7, H + 4.1), (.12, H + 4.9), (.05, H + 6.2)], "white", 24, tint=ACC, tone=.8)
        q.loft([rrect(hx + a, hz + a, r + a, H + b, 5) for a, b in ((0, -.1), (.3, -.06), (.34, .7), (.05, .7), (.05, .1))], "white", tint=0, tone=.85); q.cap(rrect(hx, hz, r, H + .12, 5), "leaf")
        for x, z in ((-5.5, 4), (-3, 4.2), (-5.8, -3.8), (0, -4.2), (4.5, -4), (-.5, 3.9)): bush(q, (x, H + .7, z), rnd.uniform(.7, 1.1), 5, rnd.choice(("green", "leaf")))
        for x in (-1, 1):
            for z in (-1, 1): q.box((-3.4 + x * .9, H + .8, -.6 + z * .9), (.16, 1.6, .16), "iron", 0)
        q.lathe((-3.4, H + 1.5, -.6), [(1.45, 0), (1.5, 2.0), (1.6, 2.0), (.1, 3.1)], "plank", 16, tint=ACC)
    for s in (-1, 1):   # striped shop awnings either side of the door
        for i in range(8):
            x0, x1 = s * 1.9 + (i - (8 if s < 0 else 0)) * .5, 0; x1 = x0 + .5; m = Part("awn", "body"); ps.append(m)
            m.loft([[V((x0, 2.75 - .30, hz + 1.25)), V((x1, 2.75 - .30, hz + 1.25))], [V((x0, 2.75, hz + 1.25)), V((x1, 2.75, hz + 1.25))], [V((x0, 3.45, hz)), V((x1, 3.45, hz))]], "white", tint=ACC if i % 2 else 0, closed=False, tone=.8); m.quad([(x1, 2.7, hz + 1.25), (x0, 2.7, hz + 1.25), (x0, 3.4, hz), (x1, 3.4, hz)], "white", ACC if i % 2 else 0, .3)
    ps.append(shut_door((0, 0, hz), 1.9, 2.6, True, ROOF, deep=1.4)); return ps
TR = 6.5
def tower(tag, H):
    p = Part("shaft", "body"); q = Part("top", "roof"); ps = [p, q]; n = 32; F = 3.7; k = round((H - 5) / F); f = (H - 5) / k
    p.lathe((0, 0, 0), [(TR + .55, -.4), (TR + .5, .5), (TR - .1, .72)], "stone", n, v=(0, 1)); p.loft([circle(TR + .02, y, n) for y in (.6, 3.3)], "ribbon", (0, 1), 0); p.lathe((0, 0, 0), [(TR, 3.3), (TR + .7, 3.35), (TR + .75, 3.7), (TR + .6, 3.85), (TR, 4.0), (TR, 5.0)], "white", n, tint=ROOF, tone=.75)
    rad = {"a": lambda y: TR, "b": lambda y: TR * (1 - .16 * math.sin(math.pi * min(1, (y - 5) / (H - 5)) * .9)), "c": lambda y: TR * lerp(1.0, .74, min(1, (y - 5) / (H * .55)))}[tag]
    for i in range(k):
        y = 5 + i * f; r0, r1 = rad(y), rad(y + f); a = lambda t: lerp(r0, r1, t); garden = tag == "b" and i % 4 == 3
        if tag == "a": p.loft([circle(a(t) + o, y + f * t, n) for t, o in ((0, 0), (.24, 0))], "plaster", tint=WALL); p.loft([circle(a(t) - .12, y + f * t, n) for t in (.24, .80)], "ribbon", (0, 1)); p.loft([circle(a(.80), y + f * .8, n), circle(a(1), y + f, n)], "plaster", tint=WALL); p.lathe((0, y + f * .24, 0), [(a(.24) - .12, .0), (a(.24) + .14, .0), (a(.24) + .14, -.14), (a(.24), -.16)][::-1], "white", n, tone=.85)
        else:
            p.loft([circle(a(t) - o, y + f * t, n) for t, o in ((0, 0), (.30, 0), (.302, .12))], "plaster", tint=WALL); p.loft([circle(a(t) - .1, y + f * t, n) for t in (.30, .86)], "ribbon", (0, 1)); o = 1.05 if garden else .26
            p.lathe((0, y + f, 0), [(a(.86) - .1, -f * .14), (a(1) + o - .1, -.22), (a(1) + o, -.08), (a(1) + o, .1), (a(1) - .02, .12)], "white", n, tint=ROOF if garden else 0, tone=.8)
            if garden:
                for g in range(11): an = math.tau * g / 11 + i; bush(p, V(around(a(1) + .6, an)) + V((0, y + f + .32, 0)), rnd.uniform(.42, .62), 2, rnd.choice(("green", "leaf")))
    if tag == "a":   # fins run into a ribbed crown
        for g in range(8): a = math.tau * (g + .5) / 8; p.box(V(around(TR + .16, a)) + V((0, (H + 4.6) / 2, 0)), (.5, H - 4.4, .62), "white", .06, ry(a), ROOF, .75)
        q.lathe((0, H, 0), [(TR, -.2), (TR + .6, 0), (TR + .65, .5), (TR + .3, .75), (TR - .4, .8)], "white", n, tint=ROOF, tone=.8); ps.append(ribbed(H + .6, TR - .3, 4.9, 8)); cupola(q, H + 5.3, 1.1, .9); q.tube([(0, H + 7.2, 0), (0, H + 11.0, 0)], [.12, .03], "iron", 6)
    if tag == "b":   # open crown garden under a floating ring roof
        r = rad(H); q.lathe((0, H, 0), [(r, -.1), (r + .8, .1), (r + .85, .5), (r - .1, .55), (.1, .55)], "white", n, tint=ROOF, tone=.8); rail(q, circle(r + .6, H + .5, 20), .9, "cream")
        for g in range(8): a = math.tau * g / 8; q.tube([V(around(r - .7, a)) + V((0, H + .5, 0)), V(around(r - .5, a)) + V((0, H + 3.6, 0))], .2, "cream", 8); bush(q, V(around(r - 1.9, a + .4)) + V((0, H + 1.0, 0)), .75, 4, rnd.choice(("green", "leaf")))
        q.lathe((0, H + .5, 0), [(1.7, 0), (1.7, 3.2)], "ribbon", 16, v=(0, 1)); q.lathe((0, H + 3.5, 0), [(.1, 0), (r + .3, 0), (r + .7, .25), (r + .55, .6), (r * .7, 1.3), (r * .35, 2.4), (.5, 3.6), (.12, 5.2), (.02, 8.0)], "white", n, tint=ROOF, tone=.75)
    if tag == "c":   # a wide observation disc and a needle
        r = rad(H); w = 2.0; q.lathe((0, H, 0), [(r - .1, -1.6), (r * 1.35, -.5), (r * w - .3, .35), (r * w, .75), (r * w - .05, 1.0)], "white", 40, tint=WALL, tone=.6); q.lathe((0, H, 0), [(r * w - .12, 1.0), (r * w - .45, 2.5)], "ribbon", 40, v=(0, 1)); q.lathe((0, H, 0), [(r * w - .5, 2.5), (r * w + .15, 2.5), (r * w + .2, 2.8), (r * 1.5, 3.7), (r * .9, 4.3), (r * .5, 4.9)], "white", 40, tint=ROOF, tone=.75)
        for g in range(12): a = math.tau * g / 12; q.tube([V(around(r * w - .02, a)) + V((0, H + 1.0, 0)), V(around(r * w - .35, a)) + V((0, H + 2.5, 0))], .1, "white", 5, ROOF, ends=False)
        cupola(q, H + 4.8, r * .48, 1.1, ACC); q.tube([(0, H + 6.6, 0), (0, H + 12.0, 0)], [.2, .04], "iron", 6); q.ball((0, H + 9.0, 0), .3, "red", 8, 6)
    ps.append(shut_door((0, 0, TR), 1.7, 2.5, True, ACC, deep=.9)); return ps

# ------------------------------------------------------------------------------------------------ other worlds (round, walk-in)
def pod(tag):   # Nameck: seed-pod houses under leaf-scale roofs
    ps = [drum(bulge=.30), arch((0, 0, R + .1), tex="plaster", tint=ROOF, key=False)]
    for a in (.75, -.75, 1.7, -1.7, 2.7, -2.7): ps.append(port(at_wall(a, 1.9, R + .30), a, .62, ROOF, "white"))
    q = Part("top", "roof")
    if tag == "a":
        hem = lambda n, d: (lambda a: (1 + .02 * abs(math.sin(a * n / 2)), -d * abs(math.sin(a * n / 2))))
        for r0, y0, r1, y1, n, d, t in ((R + .75, WH + .25, 4.0, WH + 2.5, 14, .75, .35), (5.0, WH + 2.45, 2.3, WH + 4.3, 11, .7, .55), (3.25, WH + 4.35, .9, WH + 6.1, 8, .6, .8)):
            N = n * 6; f = lambda k, dy=0: [lerp(r0, r1, k), y0 + (y1 - y0) * math.sin(k * math.pi / 2) + dy]; rg = []
            for k in (0, .35, .7, 1): r, y = f(k); w = 1 - k; rg.append(circle(r, y, N, wave=lambda a, w=w, n=n, d=d: (1 + .035 * abs(math.sin(a * n / 2)), -d * w * abs(math.sin(a * n / 2)))))
            q.loft(rg, "plaster", tint=ROOF, tone=lambda i, j, t=t: t + .12 * (i // 6 % 2)); q.loft([[p - V((p.x * .03, .16, p.z * .03)) for p in rg[0]], rg[0]], "cream", tone=.8)
            ri, yi = (R - .2, WH - .1) if t < .4 else (r0 * .78, y0 - .12)   # an underside along the hem closes the gap over the wall or the tier below
            q.loft([circle(ri, yi, N), [p - V((p.x * .03, .16, p.z * .03)) for p in rg[0]]], "white", tone=.3)
        pts = [(0, WH + 5.6, 0), (.05, WH + 6.6, 0), (.35, WH + 7.5, 0), (.95, WH + 8.0, 0), (1.5, WH + 7.8, 0), (1.55, WH + 7.35, 0)]; q.tube(pts, [1.15, .62, .4, .28, .17, .07], "plaster", 10, 0); q.ball((1.55, WH + 7.0, 0), .3, "glowc", 9, 6)
    else:
        q.lathe((0, WH - .1, 0), [(R - .2, 0), (R + .5, -.05), (R + 1.0, .25)], "plank", 48, v=(0, 1), tone=.8); prof = [(R + 1.0, .25), (R + 1.12, .55), (R + .8, 1.1)] + [((R + .8) * math.cos(t), 1.1 + 3.7 * math.sin(t)) for t in [math.pi / 2 * i / 7 for i in range(1, 7)]] + [(.02, 4.8)]; q.lathe((0, WH - .1, 0), prof, "plaster", 40, tint=ROOF)
        for a, t, r in ((.3, .35, .95), (1.4, .75, .7), (2.2, .3, .8), (3.3, .6, 1.0), (4.3, .28, .75), (5.2, .7, .85), (5.9, .25, .6), (3.0, 1.2, .55)):
            c = V((math.sin(a) * (R + .8) * math.cos(t), WH + 1.0 + 3.7 * math.sin(t), math.cos(a) * (R + .8) * math.cos(t))); nn = V((c.x, (c.y - WH) * 1.6, c.z)).normalized(); s1 = nn.cross(V((0, 1, 0))).normalized(); s2 = s1.cross(nn)
            ring = [c + (s1 * math.cos(-math.tau * i / 12) + s2 * math.sin(-math.tau * i / 12)) * r for i in range(12)]; q.loft([[v + nn * (-.35) for v in ring], [v + nn * .02 for v in ring], [c + (v - c) * .6 + nn * .16 for v in ring], [c + nn * .20 + (v - c) * .01 for v in ring]], "cream", tone=.8)
        q.tube([(0, WH + 4.4, 0), (.1, WH + 5.6, 0), (-.25, WH + 6.5, 0)], [.35, .16, .08], "plaster", 8, ROOF); q.ball((-.3, WH + 6.7, 0), .3, "glowc", 9, 6)
    r = Part("feet", "body")
    for a in (.42, -.42, 1.25, -1.25, 2.2, -2.2, math.pi): r.tube([V(around(R + .55, a)) - V((0, .3, 0)), V(around(R + .42, a)) + V((0, .6, 0)), V(around(R + .22, a)) + V((0, 1.5, 0))], [.42, .3, .08], "stone", 8)
    return ps + [q, r]
def clay(tag):   # Grain: kiln houses with roof poles and market cloth
    ps = [drum(bulge=.12, base="stone"), arch((0, 0, R + .04), tex="plaster", tint=WALL)]
    for a in (.8, -.8, 1.65, -1.65, 2.6, -2.6): ps.append(window(at_wall(a, 1.95, R + .12), a, .85, .95, shutters=True, frame="wood"))
    q = Part("top", "roof")
    if tag == "a":
        y, r = WH, R + .1
        for i in range(5): r2 = [4.75, 3.75, 2.65, 1.55, .5][i]; h = [1.05, 1.1, 1.05, .9, .7][i]; q.lathe((0, y, 0), [(r - .05, -.05), (r + .22, .0), (r + .25, .2), (r + .05, .28), (lerp(r, r2, .35), h * .6), (r2, h)], "plaster", 40, tint=WALL if i % 2 == 0 else ROOF, tone=.6); y += h; r = r2
        q.lathe((0, y, 0), [(.5, 0), (.62, .3), (.3, .7), (.05, 1.1)], "clay", 12)
        for lv, rr, m in ((WH + .75, 5.0, 10), (WH + 1.9, 4.1, 8), (WH + 2.95, 3.1, 6)):
            for i in range(m): a = math.tau * (i + .5) / m; q.tube([V(around(rr - .8, a)) + V((0, lv, 0)), V(around(rr + .85, a)) + V((0, lv + .06, 0))], .09, "wood", 6)
    else:
        ps.append(eave(.35, "white", 0, th=.3)); q.lathe((0, WH + .2, 0), [(R - .3, 0), (R - .25, .9), (R * .86, 1.9), (R * .66, 2.9), (R * .4, 3.6), (.9, 3.95)], "plaster", 40, tint=WALL); q.lathe((0, WH + .75, 0), [(R - .18, 0), (R - .14, .55), (R - .5, .6)], "white", 40, tint=ROOF); q.lathe((0, WH + 3.9, 0), [(1.2, 0), (1.25, .5), (1.5, .5), (1.5, .65), (.9, 1.3), (.1, 2.0)], "white", 16, tint=ROOF)
        for i in range(12): a = math.tau * i / 12; q.box(V(around(R + .02, a)) + V((0, WH + .75, 0)), (.55, .8, .55), "plaster", .1, ry(a), WALL)
        q.tube([(0, WH + 5.7, 0), (0, WH + 8.2, 0)], .06, "wood", 5); q.quad([(.05, WH + 7.4, 0), (1.5, WH + 7.55, 0), (1.5, WH + 7.7, 0), (.05, WH + 8.15, 0)], "white", ACC, wind=.8, both=True)
    m = Part("awn", "", (0, 0, R))
    for i in range(6): x0 = -1.8 + i * .6; pts = [[V((x0, 2.72, 2.1)), V((x0 + .6, 2.72, 2.1))], [V((x0, 2.98, 2.05)), V((x0 + .6, 2.98, 2.05))], [V((x0, 3.12, 1.1)), V((x0 + .6, 3.12, 1.1))], [V((x0, 3.5, .1)), V((x0 + .6, 3.5, .1))]]; m.loft(pts, "white", tint=ACC if i % 2 else 0, closed=False, tone=.8, wind=.25); m.loft([[v - V((0, .05, 0)) for v in r_] for r_ in pts[1:]], "white", tint=ACC if i % 2 else 0, closed=False, tone=.2, flip=True, wind=.25)
    for s in (-1, 1): m.tube([(s * 1.72, 0, 2.0), (s * 1.72, 3.0, 2.0)], .07, "wood", 6)
    return ps + [q, m]
def crystal(tag):   # Yardran: smooth shells with crystal crowns
    ps = [drum(bulge=.2), arch((0, 0, R + .06), tex="plaster", tint=ACC, key=False)]
    for a in (.75, -.75, 1.6, -1.6, 2.6, -2.6): ps.append(port(at_wall(a, 1.9, R + .2), a, .6, ACC, "white"))
    q = Part("top", "roof")
    def shard(c, d, h, r, t):
        c, d = V(c), V(d).normalized(); a = d.cross(V((0, 0, 1)) if abs(d.z) < .9 else V((1, 0, 0))).normalized(); b = d.cross(a); ring = lambda k, o: [c + d * o + (a * math.cos(math.tau * i / 6) - b * math.sin(math.tau * i / 6) * -1) * r * k for i in range(6)]
        pr = [ring(.8, 0), ring(1.0, h * .35), ring(.86, h * .74), ring(.02, h)]
        for i in range(6):
            for j in range(3): k = (i + 1) % 6; f = [pr[j][i], pr[j][k], pr[j + 1][k], pr[j + 1][i]]; q.quad(f, "white", t, .3 + .6 * ((i * 2 + j) % 5) / 4) if j < 2 else q.face([q.vert(v) for v in f[:3]], [cell_uv("white", *u) for u in ((.1, .1), (.9, .1), (.5, .9))], t, .5 + .5 * (i % 2))
    if tag == "a":
        q.lathe((0, WH, 0), [(R - .1, -.05), (R + .45, 0), (R + .5, .3), (R + .1, .6)] + [((R + .1) * math.cos(t), .6 + 2.4 * math.sin(t)) for t in [math.pi / 2 * i / 6 for i in range(1, 5)]], "plaster", NG, tint=WALL); q.lathe((0, WH, 0), [(R + .42, .0), (R + .58, .15), (R + .42, .34)], "white", NG, tint=ACC)
        shard((0, WH + 1.8, 0), (0.05, 1, 0), 5.8, 1.5, ROOF)
        for i in range(7): a = math.tau * i / 7 + .3; shard(V(around(1.7, a)) + V((0, WH + 1.9, 0)), V(around(.62, a)) + V((0, 1, 0)), rnd.uniform(2.2, 3.6), rnd.uniform(.55, .85), ROOF if i % 3 else ACC)
        for i in range(9): a = math.tau * i / 9; shard(V(around(4.1, a)) + V((0, WH + 1.9, 0)), V(around(.8, a)) + V((0, 1, 0)), rnd.uniform(1.1, 1.8), .34, ACC if i % 2 else ROOF)
    else:   # three tilted shells winding up to a light
        for k, (r, y, tl, a) in enumerate(((R + .7, 0, .10, 0), (4.6, 1.55, .13, 2.1), (3.1, 2.95, .16, 4.2), (1.7, 4.1, .18, .6))):
            m = Matrix.Translation(V((0, WH + y, 0))) @ Matrix.Rotation(a, 4, "Y") @ Matrix.Rotation(tl if k else 0, 4, "X"); q.m = m; q.lathe((0, 0, 0), [(r - .8, -.35 if k else -.1), (r - .1, -.1), (r, .14), (r - .15, .36), (r * .8, 1.0), (r * .55, 1.7), (r * .3, 2.0)], "plaster", 40, tint=ROOF if k % 2 == 0 else WALL, tone=.65); q.lathe((0, 0, 0), [(r - .06, -.02), (r + .08, .13), (r - .06, .30)], "white", 40, tint=ACC)
        q.m = Matrix.Identity(4); q.tube([(0, WH + 5.4, 0), (0, WH + 7.0, 0)], [.4, .12], "plaster", 8); q.ball((0, WH + 7.4, 0), .55, "glowc", 12, 8)
        for i in range(5): a = .7 + i * 1.15; shard(V(around(R + .1, a)) + V((0, WH + .5, 0)), V(around(.5, a)) + V((0, 1, 0)), 1.5, .34, ACC)
    return ps + [q]

# ------------------------------------------------------------------------------------------------ single sites
def shrine(big):
    p = Part("sh"); W = 14.0 if big else 7.0; h = W / 2; A = 4.0 if big else 2.95; k = 1.0 if big else .55
    p.loft([rrect(h, h, .25, y, 2) for y in (-.3, .55)], "stone", "band"); p.floor(rrect(h, h, .25, .55, 2), "stone", tone=.8); i = h - (1.1 if big else .5)
    p.loft([rrect(i, i, .15, y, 2) for y in (.5, 1.2, A - .5, A)], "plaster", tint=WALL); p.loft([rrect(i + .05, i + .05, .15, y, 2) for y in (.5, .95)], "plank", (0, 1), ACC, .5); cols = [-i, -i * .36, i * .36, i] if big else [-i, i]
    for x in cols:
        for z in cols:
            if max(abs(x), abs(z)) > i - .1: p.lathe((x * 1.04, .5, z * 1.04), [(.38 * k + .1, 0), (.36 * k + .08, .25), (.26 * k + .08, .3), (.24 * k + .08, A - .9), (.4 * k + .08, A - .6)], "white", 12, tint=ACC, tone=.6)
    for s in (0, 1, 2, 3):
        m = Matrix.Rotation(s * math.pi / 2, 4, "Y"); p.m = m
        if s:
            if big: p.quad([(-1.6, 1.3, i + .06), (1.6, 1.3, i + .06), (1.6, 2.9, i + .06), (-1.6, 2.9, i + .06)], "ribbon", ACC)
            else: p.quad([(-.9, 1.25, i + .06), (.9, 1.25, i + .06), (.9, 2.2, i + .06), (-.9, 2.2, i + .06)], "ribbon", ACC, .5)
        p.box((0, A - .22, i + .08), (2 * i + .6, .4, .3), "beam", .05)
    p.m = Matrix.Identity(4)
    def roof(hx, y, rise, over, inner):
        n = max(4, round(math.hypot(hx + over - inner, rise) / .36)); cv = lambda a: 1 + .0 * a
        def ring(t, up=0.0):
            w = lerp(hx + over, inner, t); pts = rrect(w, w, .12, 0, 2); out = []
            for q in pts: c = min(abs(q.x), abs(q.z)) / w; out.append(V((q.x, y + rise * t ** 1.7 + (1 - t) ** 2 * .75 * k * c ** 3 + up, q.z)))
            return out
        def fine(rg):   # points along the edges so the eave can sweep up at the corners
            out = []
            for a, b in zip(rg, rg[1:] + rg[:1]):
                m = max(1, round((a - b).length / 1.1)); out += [a.lerp(b, u / m) for u in range(m)]
            return out
        base = fine(rrect(hx + over, hx + over, .12, 0, 2)); par = [(q.x / (hx + over), q.z / (hx + over)) for q in base]
        def rg(t, up=0.0): w = lerp(hx + over, inner, t); return [V((a * w, y + rise * t ** 1.7 + (1 - t) ** 2 * 1.0 * k * min(abs(a), abs(b)) ** 4 + up, b * w)) for a, b in par]
        for j in range(n): p.loft([rg(j / n, .05), rg((j + 1) / n, 0)], "roof", (j % 4 / 4 + .004, j % 4 / 4 + .246), ROOF, rnd.uniform(.4, .65)); p.loft([rg(j / n, -.05), rg(j / n, .05)], "white", tint=ROOF, tone=.35)
        p.loft([rg(0, -.26), rg(0, .05)], "white", tint=ACC, tone=.8); lo = rg(0, -.26); p.loft([[V((a * hx * .96, y - .15, b * hx * .96)) for a, b in par], lo], "plank", (0, 1), 0, .2)
        for sx in (-1, 1):
            for sz in (-1, 1): p.tube([(sx * lerp(hx + over, inner, t), y + rise * t ** 1.7 + (1 - t) ** 2 * k * .85 + .1, sz * lerp(hx + over, inner, t)) for t in [u / 6 for u in range(7)]], .15 * k + .05, "white", 6, ROOF, .8); p.ball((sx * (hx + over), y + k * .85 + .2, sz * (hx + over)), .2 * k + .1, "brass", 8, 6)
    if big:
        roof(i, A, 2.0, 1.9, 4.0); p.loft([rrect(3.9, 3.9, .15, y, 2) for y in (5.4, 7.6)], "plaster", tint=WALL); p.loft([rrect(3.96, 3.96, .15, y, 2) for y in (6.1, 7.2)], "ribbon", (0, 1), ACC); rail(p, rrect(4.9, 4.9, .2, 5.75, 1), .8, "white", ACC); roof(3.9, 7.6, 4.0, 1.7, .5); t, z = 11.6, h
    else: roof(i, A, 2.6, .95, .3); t, z = 5.5, h
    p.lathe((0, t, 0), [(.75 * k, 0), (.8 * k, .3 * k), (.3 * k, .5 * k), (.3 * k, .9 * k)], "brass", 14); p.ball((0, t + 1.35 * k, 0), .62 * k, "glowc", 14, 9); d = shut_door((0, 0, i), 1.7 if big else 1.3, 2.5 if big else 2.1, False, jamb="white", jt=ACC); d.at = V((0, .5 if big else .5, i)); s = Part("step")
    for j in range(2): s.box((0, .16 + j * .2, h + .42 - j * .4), (3.2 * (1 if big else .7), .32 + j * .1, .8), "stone", .03)
    for sx in (-1, 1): s.lathe((sx * (2.1 if big else 1.5), .5, h - .45), [(.24, 0), (.26, .1), (.1, .2), (.1, .7), (.3, .8), (.26, 1.1), (.42, 1.16), (.08, 1.5)], "stone", 8, v=(.4, .9)); s.box((sx * (2.1 if big else 1.5), 1.47, h - .45), (.38, .26, .38), "glow", .04)
    return [p, d, s]
def ruin(tag, H):
    """The shell of a concrete block, torn open: whole bays low down, a ragged skyline, slabs, bent bars, creeper."""
    W, D = 12.0, 10.0; p = Part("ruin", "body"); F = 3.2; n = max(2, round(H / F)); f = H / n; nx, nz = 5, 4; sd = {"a": 3.1, "b": 17.7, "c": 41.3}[tag]
    def brk(x, z): return max(1.2, n * (.62 + .55 * n3(x * .16 + sd, z * .16, sd) + .16 * (x / W * (1 if tag != "b" else -1) * 2)))
    for s in range(4):
        L, dd, m = (W, D / 2, nx) if s % 2 == 0 else (D, W / 2, nz); rot = Matrix.Rotation(s * math.pi / 2, 4, "Y"); bw = L / m
        for i in range(m):
            for j in range(n):
                xm = -L / 2 + (i + .5) * bw; w = rot @ V((xm, 0, dd)); top = brk(w.x, w.z)
                if j > top: continue
                y0, y1 = j * f, (j + 1) * f; x0, x1 = xm - bw / 2, xm + bw / 2; p.m = rot; part = j + 1 > top; t = rnd.uniform(.3, .6); door = s == 0 and i == nx // 2 and j == 0
                if part:   # torn panel
                    a, b, c = (y0 + f * rnd.uniform(.12, .85) for _ in range(3)); pts = [V((x0, y0, dd)), V((x1, y0, dd)), V((x1, a, dd)), V((xm, b, dd)), V((x0, c, dd))]
                    for sg, zz in ((1, 0), (-1, -.32)):
                        q = [v + V((0, 0, zz)) for v in pts]; uv = [strip_uv("plaster", v.x / 14 + .1 * s, .5 + (v.y - y0) / 8) for v in q]; ids = [p.vert(v) for v in q]; p.face(ids[::sg], uv[::sg], WALL, t)
                    e = pts[2:]; p.loft([[v for v in e], [v - V((0, 0, .32)) for v in e]], "stone", (.1, .4), closed=False, tone=.9, flip=True)
                    if rnd.random() < .6: q = rnd.choice(e); p.tube([q - V((0, .3, .16)), q + V((rnd.uniform(-.2, .2), .5, -.16)), q + V((rnd.uniform(-.7, .7), .9, rnd.uniform(-.5, .3)))], .035, "iron", 4)
                    continue
                ww, wh = bw * .62, f * .52; yc = y0 + f * .55; p.loft([[V((xm + a * k + (0), yc + b * k2, dd + z)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, k2, z in ((bw / 2, f / 2, 0), (ww / 2, wh / 2, 0), (ww / 2, wh / 2, -.4))] if False else [[V((x0, y0, dd)), V((x1, y0, dd)), V((x1, y1, dd)), V((x0, y1, dd))], [V((xm + a * ww / 2, yc + b * wh / 2, dd)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [V((xm + a * ww / 2, yc + b * wh / 2, dd - .38)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]], "plaster", tint=WALL, tone=t)
                g = [(xm + a * ww / 2, yc + b * wh / 2, dd - .36) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; p.quad(g, "dark"); p.quad([(x1, y0, dd - .4), (x0, y0, dd - .4), (x0, y1, dd - .4), (x1, y1, dd - .4)], "plaster", WALL, .2); [p.quad([(x, y0, dd - .4 * (sg < 0)), (x, y0, dd - .4 * (sg > 0)), (x, y1, dd - .4 * (sg > 0)), (x, y1, dd - .4 * (sg < 0))], "stone", 0, .6) for x, sg in ((x1, 1), (x0, -1))]
                if rnd.random() < .45: a = rnd.uniform(.25, .8); p.quad([g[0], g[1], V(g[1]).lerp(V(g[2]), a) + V((0, 0, .08)), V(g[0]).lerp(V(g[3]), rnd.uniform(.1, .7)) + V((0, 0, .08))], "ribbon", WALL, .3)
                elif rnd.random() < .3: p.box((xm, yc, dd - .1), (ww * 1.1, .22, .08), "plank", 0, rz(rnd.uniform(-.5, .5)), tone=.2)
        p.m = Matrix.Identity(4)
    for j in range(1, n + 1):   # floors, bitten where the walls are gone
        ring = [];
        for q in rrect(W / 2 + .12, D / 2 + .12, .1, j * f, 1): ring.append(q)
        fr = []
        for a, b in zip(ring, ring[1:] + ring[:1]): m = max(1, round((a - b).length / 1.6)); fr += [a.lerp(b, u / m) for u in range(m)]
        fr = [q if brk(q.x, q.z) > j - .5 else V((q.x * .45 + n3(q.x, j) * 1.5, q.y, q.z * .45 + n3(q.z, j) * 1.5)) for q in fr]
        if sum(brk(q.x, q.z) > j - .5 for q in fr) < 5: break
        c = V((0, j * f, 0)); lo = [q - V((0, .34, 0)) for q in fr]; p.loft([lo, fr], "stone", (.1, .45), tone=.75)
        for rg, dn in ((fr, False), (lo, True)):
            cc = c - V((0, .34 if dn else 0, 0))
            for a, b in zip(rg, rg[1:] + rg[:1]): t3 = [cc, a, b] if not dn else [cc, b, a]; p.face([p.vert(v) for v in t3], [cell_uv("grey", .5 + v.x / 16, .5 + v.z / 16) for v in t3], 0, .5)
    q = Part("rub", "body")
    for i in range(22): a = rnd.uniform(.3, math.tau - .3); x, z = math.sin(a) * (W / 2 + rnd.uniform(-.1, .8)), math.cos(a) * (D / 2 + rnd.uniform(-.1, .8)); s = rnd.uniform(.35, 1.2); q.box((x, s * .2, z), (s, s * .7, s * .8), "stone" if i % 3 else "plaster", .06, ry(a) @ rx(rnd.uniform(-.5, .5)), WALL if i % 3 == 0 else 0)
    for i in range(9):   # creeper
        s = i % 4; rot = Matrix.Rotation(s * math.pi / 2, 4, "Y"); L, dd = (W, D / 2) if s % 2 == 0 else (D, W / 2); x = rnd.uniform(-.45, .45) * L; hh = rnd.uniform(1.5, min(7, H * .6)); q.m = rot
        for k in range(int(hh / .55)): bush(q, (x + n3(k * .5, i) * 1.4, k * .55 + .2, dd + .05), rnd.uniform(.3, .55) * (1 - k * .55 / hh * .5), 0, rnd.choice(("green", "leaf")))
    d = Part("door", "", (0, 0, D / 2)); return [p, q]
def windmill():
    p = Part("mill"); H = 14.0; p.lathe((0, 0, 0), [(3.12, -.4), (3.05, .7), (2.98, 1.3)], "stone", 20, v=(0, 1)); p.lathe((0, 0, 0), [(lerp(3.0, 1.85, y / H), y) for y in (1.1, 3, 4.6, 7, 10, 12.4, H)], "plaster", 20, tint=WALL)
    p.lathe((0, 4.4, 0), [(2.4, -.5), (3.75, 0), (3.8, .16), (2.4, .2)], "plank", 20, v=(0, 1), tone=.3); rail(p, circle(3.65, 4.6, 14), .85, "wood")
    for i in range(10): a = math.tau * i / 10; p.tube([V(around(2.62, a)) + V((0, 3.2, 0)), V(around(3.55, a)) + V((0, 4.4, 0))], .08, "wood", 5, ends=False)
    p.lathe((0, H, 0), [(1.8, -.3), (2.5, -.15), (2.55, .1)], "white", 20, tint=ROOF, tone=.8)
    for i in range(8): g = lambda t, u: circle(max(.05, 2.55 * (1 - t ** 1.4)), H + .1 + 3.0 * t + u, 20); t0, t1 = i / 8, (i + 1) / 8; p.loft([g(t0, .05), g(t1, 0)], "roof", (i % 4 / 4 + .004, i % 4 / 4 + .246), ROOF); p.loft([g(t0, -.05), g(t0, .05)], "white", tint=ROOF, tone=.35)
    p.ball((0, H + 3.2, 0), .28, "brass", 8, 6); p.tube([(0, 13, 1.2), (0, 13, 3.0)], .24, "wood", 8); ps = [p, shut_door((0, 0, 2.93), 1.5, 2.4, False, jamb="beam")]
    for a, y in ((math.pi / 2, 2.2), (-math.pi / 2, 2.2), (.0, 6.6), (2.4, 7.2), (-2.2, 9.5), (0, 9.6)): r = lerp(3.0, 1.85, y / H); ps.append(window((math.sin(a) * r, y, math.cos(a) * r), a, .75, .9, shutters=False, inner=0))
    return ps
def sails():
    p = Part("sails"); p.lathe((0, 0, 0), [(.0, 0)], "brass", 8) if False else p.ball((0, 0, .1), .42, "brass", 10, 7)
    for i in range(4):
        p.m = Matrix.Rotation(i * math.pi / 2, 4, "Z"); p.box((0, 4.3, 0), (.2, 8.6, .18), "beam", .04)
        for x in (.45, 1.0, 1.5): p.box((x, 5.1, .0), (.07, 6.6, .07), "wood", 0)
        for k in range(8): p.box((.75, 1.9 + k * .92, .04), (1.6, .07, .07), "wood", 0)
        p.quad([(.14, 1.9, -.05), (1.5, 1.9, -.12), (1.5, 8.3, -.12), (.14, 8.3, -.05)], "plaster", ACC if i % 2 else 0, .8, both=True)
    p.m = Matrix.Identity(4); return [p]
def lighthouse():
    p = Part("lh"); H = 22.0; f = lambda y: lerp(2.42, 1.5, y / H); p.lathe((0, 0, 0), [(2.75, -.4), (2.7, .6), (2.45, .8)], "stone", 24, v=(0, 1)); m = 6
    for i in range(m): y0, y1 = .7 + (H - .7) * i / m, .7 + (H - .7) * (i + 1) / m; p.lathe((0, 0, 0), [(f(y), y) for y in (y0, (y0 + y1) / 2, y1)], "plaster", 24, tint=ROOF if i % 2 else WALL); p.lathe((0, y1, 0), [(f(y1), -.1), (f(y1) + .09, 0), (f(y1), .1)], "white", 24, tone=.8)
    p.lathe((0, H, 0), [(1.4, -1.0), (2.5, -.1), (2.6, .0), (2.6, .18), (1.2, .2)], "white", 24, tone=.8); rail(p, circle(2.45, H + .16, 16), .95, "cream"); p.lathe((0, H + .15, 0), [(1.35, 0), (1.35, .5)], "plaster", 16, tint=ROOF); p.lathe((0, H + .6, 0), [(1.3, 0), (1.3, 1.6)], "glow", 16); p.ball((0, H + 1.4, 0), .6, "glow", 10, 7)
    for i in range(8): a = math.tau * i / 8; p.box(V(around(1.34, a)) + V((0, H + 1.4, 0)), (.09, 1.7, .09), "iron", 0, ry(a))
    p.lathe((0, H + 2.2, 0), [(1.2, 0), (1.85, -.05), (1.88, .15), (1.5, .6), (.8, 1.25), (.25, 1.6), (.2, 1.9)], "white", 20, tint=ROOF, tone=.75); p.ball((0, H + 4.2, 0), .28, "brass", 8, 6); p.tube([(0, H + 4.3, 0), (0, H + 5.6, 0)], .04, "iron", 5)
    ps = [p, shut_door((0, 0, 2.36), 1.4, 2.3, False)]
    for a, y in ((.5, 6), (2.5, 9), (4.4, 12), (0.2, 15), (math.pi, 5)): ps.append(port((math.sin(a) * f(y), y, math.cos(a) * f(y)), a, .42, inner=0))
    return ps

# ------------------------------------------------------------------------------------------------ street furniture
def props():
    out = {}; P = lambda n: out.setdefault(n, Part(n))
    p = P("lamp"); p.lathe((0, 0, 0), [(.34, 0), (.34, .12), (.22, .2), (.2, .55), (.12, .65), (.08, 1.2), (.07, 4.3)], "white", 10, tint=ROOF)
    for s in (-1, 1): p.tube([(0, 4.2, 0), (s * .15, 4.7, 0), (s * .5, 4.95, 0), (s * .78, 4.8, 0)], .05, "white", 6, ROOF); p.lathe((s * .78, 4.62, 0), [(.30, 0), (.26, .12), (.05, .2)], "white", 10, tint=ROOF); p.ball((s * .78, 4.45, 0), .27, "glow", 10, 7)
    p.ball((0, 4.75, 0), .13, "brass", 7, 5)
    p = P("post_lamp"); p.box((0, .15, 0), (.5, .3, .5), "stone", .05); p.box((0, 1.6, 0), (.18, 3.0, .18), "beam", .04); p.box((.35, 2.95, 0), (1.1, .14, .14), "beam", .03); p.box((.3, 2.65, 0), (.7, .1, .1), "beam", .02, rz(-.75)); p.tube([(.75, 2.9, 0), (.75, 2.68, 0)], .02, "iron", 4); p.lathe((.75, 2.2, 0), [(.1, 0), (.17, .05), (.17, .36), (.1, .4)], "glow", 8); p.lathe((.75, 2.58, 0), [(.26, 0), (.05, .22)], "iron", 8)
    p = P("pod_lamp"); p.tube([(0, 0, 0), (.05, 1.2, 0), (.0, 2.2, 0), (.35, 2.9, 0), (.85, 2.95, 0)], [.2, .12, .09, .07, .05], "white", 8, ROOF); p.ball((.95, 2.62, 0), .3, "glowc", 10, 7, 1.2); p.lathe((.95, 2.8, 0), [(.36, -.12), (.3, .12), (.04, .28)], "white", 10, tint=ROOF)
    p = P("stone_lamp"); p.lathe((0, 0, 0), [(.5, 0), (.5, .15), (.2, .3), (.16, 1.1), (.4, 1.25), (.4, 1.35)], "stone", 8, v=(.3, .9)); p.box((0, 1.6, 0), (.5, .5, .5), "glow", .04); p.lathe((0, 1.82, 0), [(.75, 0), (.72, .1), (.2, .4), (.12, .6)], "stone", 8, v=(.4, 1)); 
    p = P("fountain"); p.lathe((0, 0, 0), [(6.45, -.4), (6.4, .55), (6.6, .6), (6.62, .85), (6.4, .95), (5.8, .95), (5.75, .4)], "white", 40, tint=WALL, tone=.7); p.lathe((0, 0, 0), [(6.47, .05), (6.46, .45)], "stone", 40, v=(.35, .7)); p.cap(circle(5.8, .72, 40), "glass"); p.lathe((0, .5, 0), [(1.4, 0), (1.3, .5), (.55, .8), (.45, 1.6), (.8, 1.9), (2.6, 2.3), (2.75, 2.55), (2.5, 2.6)], "white", 28, tint=WALL, tone=.7); p.cap(circle(2.52, 3.02, 28), "glass"); p.lathe((0, 3.0, 0), [(.5, 0), (.32, .4), (.3, .9), (.6, 1.1), (1.3, 1.35), (1.35, 1.5), (1.2, 1.52)], "white", 20, tint=WALL, tone=.7); p.cap(circle(1.2, 4.48, 20), "glass"); p.lathe((0, 4.4, 0), [(.22, 0), (.2, .5), (.42, .75), (.38, 1.2), (.05, 1.6)], "brass", 12)
    for i in range(8):   # arcs of water
        a = math.tau * i / 8; d = V(around(1, a)); q = [d * (2.68 + .9 * t) + V((0, 3.0 + .5 * t - 2.7 * t * t, 0)) for t in (0, .2, .45, .7, .95)]; p.tube(q, [.1, .1, .12, .15, .2], "glowc", 5, ends=False); q = [d * (1.3 + .55 * t) + V((0, 4.45 + .3 * t - 1.75 * t * t, 0)) for t in (0, .3, .6, .95)]; p.tube(q, [.06, .07, .08, .1], "glowc", 5, ends=False)
    p = P("planter"); p.lathe((0, 0, 0), [(1.0, 0), (1.2, .5), (1.28, .5), (1.28, .66), (1.0, .66), (.98, .5)], "white", 20, tint=WALL, tone=.75); p.cap(circle(1.0, .55, 16), "wood"); bush(p, (0, 1.0, 0), .8, 9); [bush(p, V(around(.65, a)) + V((0, .75, 0)), .4, 3, "leaf") for a in (.3, 2.4, 4.5)]
    p = P("tree_round"); p.lathe((0, 0, 0), [(.95, 0), (1.1, .4), (.85, .42), (.8, .28)], "white", 16, tint=WALL, tone=.75); p.cap(circle(.84, .32, 12), "wood"); p.tube([(0, .3, 0), (.05, 1.5, 0), (-.05, 2.6, .05)], [.2, .14, .12], "wood", 7); [p.ball(c, q, t, 14, 9, .9, .16, tone=o, wind=.12) for c, q, t, o in (((0, 3.5, 0), 1.25, "green", .4), ((.75, 3.3, .45), .85, "green", .6), ((-.8, 3.4, .2), .8, "green", .5), ((.1, 3.35, -.8), .85, "green", .35), ((-.25, 4.35, .1), .85, "leaf", .5), ((.55, 4.0, -.2), .7, "leaf", .35), ((-.2, 3.75, .85), .6, "leaf", .6))]
    p = P("bench"); [p.box((0, .5, z), (2.0, .08, .2), "wood", .02) for z in (-.24, 0, .24)]; [p.box((0, y, -.4), (2.0, .16, .07), "wood", .02, rx(-.15)) for y in (.78, 1.0)]; [p.box((s * .8, .4, -.1), (.1, .8, .5), "white", .03, tint=ROOF) for s in (-1, 1)]
    p = P("well"); p.lathe((0, 0, 0), [(1.15, -.2), (1.12, .8), (1.22, .85), (1.2, 1.0), (.85, 1.0), (.82, .3)], "stone", 16, v=(0, 1)); p.cap(circle(.85, .5, 14), "glass"); [p.box((s * 1.0, 1.7, 0), (.16, 1.7, .16), "beam", .03) for s in (-1, 1)]; p.tube([(-1.0, 2.1, 0), (1.0, 2.1, 0)], .08, "wood", 6)
    for s in (-1, 1): f = lambda t, up: [V((-1.4, 2.35 + .95 * t + up, s * 1.25 * (1 - t))), V((1.4, 2.35 + .95 * t + up, s * 1.25 * (1 - t)))][::s]; [p.loft([f(i / 4, .04), f((i + 1) / 4, 0)], "roof", (i / 4, i / 4 + .245), ROOF, closed=False) for i in range(4)]; p.quad([f(0, 0)[1], f(0, 0)[0], f(1, -.02)[0], f(1, -.02)[1]], "plank", 0, .2)
    p.lathe((.1, 1.3, 0), [(.16, 0), (.22, .36), (.18, .36)], "wood", 9); p.tube([(.1, 1.6, 0), (.1, 2.1, 0)], .02, "cream", 4)
    p = P("hay"); p.m = Matrix.Translation(V((0, .72, 0))) @ Matrix.Rotation(math.pi / 2, 4, "Z"); p.lathe((0, -.65, 0), [(.02, .02), (.68, 0), (.75, .08), (.75, 1.22), (.68, 1.3), (.02, 1.28)], "thatch", 16); [p.lathe((0, y, 0), [(.76, 0), (.78, .04), (.76, .08)], "wood", 16) for y in (-.35, .25)]
    p = P("barrel"); p.lathe((0, 0, 0), [(.32, 0), (.42, .3), (.42, .65), (.33, .95), (.28, .95), (.26, .85)], "plank", 12, v=(0, 1), tone=.2); p.cap(circle(.3, .86, 12), "wood"); [p.lathe((0, y, 0), [(.405, 0), (.42, .05), (.405, .1)], "iron", 12) for y in (.2, .66)]
    p = P("crate"); p.box((0, .45, 0), (.9, .9, .9), "beam", .02, tone=.8); [p.box((sx * .42, .45, sz * .42), (.12, .94, .12), "wood", .02) for sx in (-1, 1) for sz in (-1, 1)]; [p.box((0, .88, s * .42), (.9, .1, .12), "wood", .02) for s in (-1, 1)]
    for i in range(7): p.ball((rnd.uniform(-.28, .28), .95 + .06 * (i % 2), rnd.uniform(-.28, .28)), .14, ("orange", "red", "leaf")[i % 3], 7, 5)
    p = P("fence"); [p.box((x, .5, 0), (.14, 1.1, .14), "wood", .03) for x in (-1.1, 0, 1.1)]; [p.box((0, y, .05), (2.4, .12, .06), "wood", .02, rz(r)) for y, r in ((.38, .01), (.76, -.015))]
    p = P("stall"); [p.box((sx * 1.4, 1.3, sz * .9), (.12, 2.6, .12), "wood", .02) for sx in (-1, 1) for sz in (-1, 1)]; p.box((0, .85, .5), (3.0, .12, 1.1), "wood", .03); p.quad([(-1.45, .1, 1.0), (1.45, .1, 1.0), (1.45, .82, 1.0), (-1.45, .82, 1.0)], "white", ACC, both=True)
    for i in range(6): x0 = -1.65 + i * .55; r = [[V((x0, 2.25, 1.55)), V((x0 + .55, 2.25, 1.55))], [V((x0, 2.5, 1.5)), V((x0 + .55, 2.5, 1.5))], [V((x0, 3.0, 0)), V((x0 + .55, 3.0, 0))], [V((x0, 2.5, -1.3)), V((x0 + .55, 2.5, -1.3))]]; p.loft(r, "white", tint=ROOF if i % 2 else 0, closed=False, tone=.8, wind=.15); p.loft([[v - V((0, .04, 0)) for v in q] for q in r[1:]], "white", tint=ROOF if i % 2 else 0, closed=False, tone=.2, flip=True, wind=.15)
    for i in range(24): p.ball((-1.25 + i % 8 * .36, 1.0 + .03 * (i % 3), .2 + i // 8 * .3), .14, ("orange", "red", "leaf", "brass")[i % 8 // 2], 6, 4)
    p = P("boat"); st = [(-4.0, .25, .9), (-3.2, 1.15, .55), (-1.5, 1.5, .4), (.8, 1.5, .4), (2.8, 1.05, .6), (4.0, .08, 1.15)]
    def hull(k, o=0.0): return [[V((sx * w * f, y0, z)) for (z, w, top) in st for sx, f, y0 in ()] for _ in ()]
    side = lambda s: [[V((s * w * f, lerp(-.75, top + .25, g), z * (1 if g > .5 else .92))) for z, w, top in st] for f, g in ((.05, 0), (.62, .22), (.92, .6), (1.0, .88), (1.06, 1.0), (.94, 1.0), (.88, .8))]
    for s in (-1, 1): r = side(s); r = r if s < 0 else [q[::-1] for q in r]; p.loft(r[:3], "plaster", tint=WALL, closed=False); p.loft(r[2:4], "plank", (0, 1), ROOF, closed=False); p.loft(r[3:], "wood", closed=False); p.loft([[q * .97 for q in x] for x in r[1:5]], "wood", closed=False, tone=.2, flip=True)
    p.floor([V((x, .55, z)) for x, z in ((-1.2, 1.8), (1.2, 1.8), (1.35, .6), (1.35, -1.5), (.9, -3.1), (-.9, -3.1), (-1.35, -1.5), (-1.35, .6))], "plank", 0, .4); p.loft([[q + V((0, 0, -1.3)) for q in rrect(.95, 1.1, .2, y)] for y in (.5, 1.1)], "plank", (0, 1), 0, .8); p.loft([[q + V((0, 0, -1.3)) for q in rrect(.92, 1.07, .2, y)] for y in (1.1, 1.9)], "ribbon", (0, 1), reps=.375); p.loft([[q + V((0, 0, -1.3)) for q in rrect(a, a + .15, .25, y)] for a, y in ((.9, 1.88), (1.15, 1.86), (1.18, 2.0), (.7, 2.2), (.05, 2.25))], "white", tint=ROOF, tone=.8); p.tube([(0, .5, 1.3), (0, 4.4, 1.2)], .07, "wood", 6); p.tube([(0, 4.3, 1.2), (0, 1.4, 3.9)], .02, "cream", 4); p.quad([(.03, 3.7, 1.2), (.8, 3.85, 1.2), (.8, 4.0, 1.2), (.03, 4.25, 1.2)], "white", ACC, wind=.7, both=True); [p.ball((s * 1.55, .55, z), .2, "orange", 8, 5) for s in (-1, 1) for z in (-.6, .9)]
    p = P("pier"); [p.box((rnd.uniform(-.05, .05), .12, -2.85 + i * .39), (4.0, .1, .36), "wood", .02, tone=rnd.uniform(.2, .9)) for i in range(16)]; [p.box((x, -.02, 0), (.22, .2, 6.2), "beam", .03) for x in (-1.5, 0, 1.5)]; [p.lathe((x, -3.6, 2.2), [(.24, 0), (.22, 4.4), (.18, 4.5), (.02, 4.5)], "wood", 9, tone=.3) for x in (-1.95, 1.95)]; [p.lathe((x, .75, 2.2), [(.27, 0), (.29, .08), (.27, .16), (.1, .17)], "cream", 9) for x in (-1.95, 1.95)]
    for k, s in (("rubble0", 5), ("rubble1", 9)):
        p = P(k)
        for i in range(s): z = rnd.uniform(.35, 1.0); a = rnd.uniform(0, 7); d = rnd.uniform(0, .8); p.box((math.sin(a) * d, z * .22, math.cos(a) * d), (z, z * .6, z * .75), ("stone", "plaster", "grey")[i % 3], .06, ry(a) @ rx(rnd.uniform(-.6, .6)) @ rz(rnd.uniform(-.4, .4)))
        for i in range(3): p.tube([(.1 * i, .1, 0), (.3 * i - .3, .7, .2), (.6 * i - .6, 1.0, .1)], .03, "iron", 4)
    p = P("bonfire"); [p.box(V(around(1.15, math.tau * i / 9)) + V((0, .14, 0)), (.5, .34, .4), "stone", .08, ry(math.tau * i / 9)) for i in range(9)]; [p.tube([V(around(.75, a)) + V((0, .1, 0)), V(around(-.1, a)) + V((0, 1.0, 0))], .1, "wood", 7) for a in (0, 1.3, 2.5, 3.8, 5.0)]
    for i, a in enumerate((0, 1.6, 2.9, 4.4)): p.lathe(V(around(.28 if i else 0, a)) + V((0, .15, 0)), [(.28, 0), (.34, .35), (.2, .9), (.02, 1.7 - .2 * i)], "glow", 7, wind=.5)
    p = P("wheat")
    for i in range(16):
        x, z, h = -.95 + i * .127, rnd.uniform(-.18, .18), rnd.uniform(.75, 1.0); l = rnd.uniform(-.12, .12); yw = rnd.uniform(0, 3.1); dx, dz = math.cos(yw) * .035, math.sin(yw) * .035
        p.quad([(x - dx, 0, z - dz), (x + dx, 0, z + dz), (x + l + dx * .6, h, z + dz), (x + l - dx * .6, h, z - dz)], "leaf", tone=.7, wind=.35, both=True); p.quad([(x + l - dx * 2, h - .1, z - dz * 2), (x + l + dx * 2, h - .1, z + dz * 2), (x + l * 1.3 + dx, h + .26, z + dz), (x + l * 1.3 - dx, h + .26, z - dz)], "brass", wind=.5, both=True)
    p = P("cabbage")
    for i in range(3):
        c = (-.66 + i * .66, .16, rnd.uniform(-.06, .06)); p.ball(c, .17, "leaf", 7, 5, tone=.9)
        for k in range(5): a = math.tau * k / 5 + i; d = V(around(1, a)); s = V((d.z, 0, -d.x)); q = V(c); p.quad([q + d * .1 - s * .08 - V((0, .12, 0)), q + d * .1 + s * .08 - V((0, .12, 0)), q + d * .32 + s * .14 + V((0, .1, 0)), q + d * .32 - s * .14 + V((0, .1, 0))], "green", both=True)
    p = P("furrow"); p.loft([[V((x * k, y, z)) for x, y in ((.5, -.08), (.28, .10), (.1, .15), (-.1, .15), (-.28, .10), (-.5, -.08))] for k, z in ((1, 1.0), (1, -1.0))], "wood", closed=False, tone=.35)
    p = P("scarecrow"); p.box((0, 1.0, 0), (.1, 2.0, .1), "wood", .02); p.box((0, 1.45, 0), (1.5, .08, .08), "wood", .02); p.lathe((0, .85, 0), [(.34, 0), (.3, .5), (.18, .75)], "white", 9, tint=ACC); [p.lathe((s * .5, 1.36, 0), [(.12, 0), (.12, .18)], "white", 7, tint=ACC) for s in (-1, 1)]; p.ball((0, 1.85, 0), .22, "cream", 9, 6); p.lathe((0, 1.95, 0), [(.45, 0), (.44, .05), (.2, .1), (.05, .5)], "thatch", 12)
    p = P("pylon"); p.lathe((0, -10, 0), [(.95, 0), (.62, 1.6), (.5, 9.0)], "plaster", 14, tint=0, tone=.8); p.lathe((0, -1.1, 0), [(.5, 0), (1.5, .75), (1.55, .95), (.1, 1.0)], "white", 14, tint=ROOF, tone=.8); p.box((0, -.02, 0), (2.9, .3, 1.4), "white", .08, tint=ROOF)
    p = P("rail"); p.box((0, .28, 0), (1.05, .5, 10.0), "metal", .1, tint=0, tone=.8); [p.box((s * .85, .52, 0), (.26, .12, 10.0), "white", .02, tint=ACC) for s in (-1, 1)]; [p.box((0, .5, -4 + i * 2), (1.6, .1, .5), "grey", 0) for i in range(5)]
    p = P("train")
    for i in range(3):   # a fat round tram
        z = (i - 1) * 6.4; e = lambda s: [(s * 3.0, .78), (s * 2.4, .97)]; ring = lambda k, zz, y0=1.75: [V((math.sin(a) * 1.35 * k, y0 + math.cos(a) * 1.25 * k, zz)) for a in [math.tau * j / 16 for j in range(16)]]; nose = 2.0
        zz = [(-3.05, .8), (-2.8, .95), (-2.2, 1), (2.2, 1), (2.8, .95), (3.05, .8)]
        if i == 2: zz = zz[:4] + [(3.2, .9), (4.2, .62), (4.6, .3), (4.7, .02)]
        if i == 0: zz = [(-4.7, .02), (-4.6, .3), (-4.2, .62), (-3.2, .9)] + zz[2:]
        rg = [ring(k, z + q) for q, k in zz]; p.loft(rg, "white", tint=WALL, skip=lambda a, b: a in (3, 4, 11, 12) and 0 <= b < 99, flip=True); [p.loft([[r[k] for r in rg] for k in ks], "ribbon", (0, 1), ROOF, closed=False, reps=.5, flip=fl) for ks, fl in (((5, 4, 3), True), ((11, 12, 13), False))]
        for s in (-1, 1):
            if len(rg) == 6: ids = [p.vert(v) for v in rg[0 if s < 0 else -1]]; [p.face(ids[::o], [cell_uv("dark", .5, .5)] * 16) for o in (1, -1)]
    return out

GROUPS = {"houses": lambda: {**{"house_" + t: (lambda t=t: house(t)) for t in HOUSE}, "room": lambda: room(), "room_round": lambda: room(True)},
    "city": lambda: {**{"dome_city_" + t: (lambda t=t: city(t)) for t in "abc"}, **{f"office_{t}{h}": (lambda t=t, h=h: office(t, float(h))) for t in "ab" for h in (15, 23)}, **{f"tower_{t}{h}": (lambda t=t, h=h: tower(t, float(h))) for t in "abc" for h in (37, 54)}},
    "alien": lambda: {**{"dome_pod_" + t: (lambda t=t: pod(t)) for t in "ab"}, **{"dome_clay_" + t: (lambda t=t: clay(t)) for t in "ab"}, **{"dome_crystal_" + t: (lambda t=t: crystal(t)) for t in "ab"}},
    "sites": lambda: {"shrine_big": lambda: shrine(True), "shrine_small": lambda: shrine(False), **{f"ruin_{t}{h}": (lambda t=t, h=h: ruin(t, float(h))) for t, h in (("a", 9), ("b", 16), ("c", 24))}, "windmill": windmill, "sails": sails, "lighthouse": lighthouse},
    "props": lambda: {n: (lambda p=p: [p]) for n, p in props().items()}}
for g, make in GROUPS.items():
    if ONLY and g not in ONLY.split(","): continue
    bpy.ops.wm.read_factory_settings(use_empty=True); seed(5); obs = []
    for name, build in make().items():
        if ONE and not name.startswith(ONE): continue
        seed(sum(map(ord, name))); obs.append(model(name, build(), .5 if g == "props" else 1.2, name not in ("sails", "rail", "pylon", "train", "pier")))
    export(os.path.join(OUT, ("test_" if ONE else "town_") + g + ".glb"), obs)
print("ALL DONE")
