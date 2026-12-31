# Builds the landmark models: godot/assets/models/landmarks/<type>.glb. Our own designs on the footprints, doors and heights of the
# code-built landmarks (those pieces stay the collision source, so a wall here must stand where the piece stands).
#   nice ~/.local/bin/blender -b --factory-startup -t 3 -P tools/blender/lm_models.py -- [type ...]
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lm_lib import *
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/assets/models/landmarks"))
CREAM, WHITE, GOLD, WOOD = 0xf0e2c4, 0xf4efe4, 0xe0a838, 0x7a4c2c
ACCENT = (1.0, 0.0, 1.0)     # repainted per building by the shader's `accent`
MODELS = {}
def model(ao=3.0, **k):
    def reg(f): MODELS[f.__name__] = (f, dict(ao=ao, **k)); return f
    return reg

def corner_posts(m, w, d, h, x, y, z, t=.3, kind="timber", tint=WOOD):
    for sx in (1, -1):
        for sz in (1, -1): m.box(t, h, t, kind, tint, x + sx * w / 2, y, z + sz * d / 2)
def skirt(m, w, d, h, x, y, z, kind="stone", tint=0xb8ae9c, out=.12, b=None): m.box(w + out * 2, h, d + out * 2, kind, tint, x, y, z, b=b)

# ------------------------------------------------------------------------------------------------ childhood places
@model(ao=2.0)
def kamecottage(m):
    W, TEAL, CORAL, TRIM = 0xf3ead8, 0x1f8a8c, 0xe8694c, 0xfaf4e6
    m.box(15, .3, 11, "plank", 0xd8b98a, -1, 0, 0, b=.06); 
    for z in (-5.5, 5.5): m.box(15.2, .16, .3, "timber", 0xa87848, -1, .06, z)
    for x in (-8.5, 6.5): m.box(.3, .16, 11.2, "timber", 0xa87848, x, .06, 0)
    skirt(m, 7, 7, .55, 1, .25, 0, "stone", 0xc8b89c); m.box(7, 3.8, 7, "plank", W, 1, .3, 0, b=.05); corner_posts(m, 7, 7, 3.75, 1, .3, 0, .34, "enamel", CORAL)
    for z in (3.52, -3.52): m.box(6.7, .24, .16, "enamel", CORAL, 1, 3.86, z)
    m.gable(7, 7, 3.3, "tile", TEAL, 1, 4.3, 0, over=.62, thick=.28, curve=.32, flick=.10, wall=("plank", W), trim=TRIM, cap=CORAL, sway=.12)
    for z, r in ((4.35, 0), (-4.35, pi)):   # a wave curl on each gable tip
        with m.at(1, 7.75, z, ry=r): m.tube([(0, -.15, 0), (0, .25, .12), (0, .62, .1), (0, .85, -.12), (0, .72, -.32), (0, .55, -.22)], lambda t: .15 - .08 * t, "enamel", CORAL, 8)
    # the wing
    skirt(m, 4.6, 6, .55, -4.8, .25, -.4, "stone", 0xc8b89c); m.box(4.6, 3.2, 6, "plank", W, -4.8, .3, -.4, b=.05); corner_posts(m, 4.6, 6, 3.2, -4.8, .3, -.4, .28, "enamel", CORAL)
    m.hip(6.0, 7.4, 2.5, "tile", TEAL, -4.8, 3.42, -.4, up=.35, ridge=.01, cap=CORAL, thick=.2); m.ball(.28, "gold", GOLD, -4.8, 6.1, -.4, 12)
    m.box(1.7, 1.7, 2.2, "plank", W, -4.8, 3.6, 1.1); m.gable(1.7, 2.2, .85, "tile", TEAL, -4.8, 5.2, 1.1, over=.32, thick=.14, wall=("plank", W), trim=TRIM, cap=CORAL, nu=4, nv=4)
    m.window(.85, .95, -4.8, 3.95, 2.2, arched=True, frame=TRIM, bars=(1, 0))
    m.window(1.7, 1.3, -4.8, 1.45, 2.6, frame=TRIM, bars=(2, 1), shutters=TEAL, box=CORAL)
    with m.at(-7.1, 1.5, -.4, ry=-pi / 2): m.window(1.5, 1.2, -1.2, 0, 0, frame=TRIM); m.window(1.5, 1.2, 1.4, 0, 0, frame=TRIM)
    m.window(1.6, 1.3, -.35, 1.7, 3.5, frame=TRIM, bars=(1, 1), shutters=TEAL, box=CORAL)
    with m.at(4.5, 1.6, 0, ry=pi / 2):
        for x in (-1.9, 1.3): m.window(1.3, 1.4, x, 0, 0, arched=True, frame=TRIM, shutters=TEAL)
    with m.at(0, 1.6, -3.5, ry=pi): m.window(1.4, 1.3, -2.6, 0, 0, frame=TRIM); m.window(1.4, 1.3, .6, 0, 0, frame=TRIM)
    # porch
    m.box(3.6, .36, 2.7, "plank", 0xc8a06c, 2.4, .3, 4.8); m.box(1.7, .2, .75, "plank", 0xc8a06c, 0, .3, 5.6)
    def awn(u, v): return (.35 + 4.1 * u, 4.02 - .85 * v - .10 * sin(pi * v), 3.45 + 2.95 * v)
    m.surf(lambda u, v: awn(u, 1 - v), 8, 5, "tile", TEAL, .16, under=("timber", 0x8a6040))
    m.tube([awn(i / 8, 1.0) for i in range(9)], .13, "enamel", CORAL, 8)
    for px in (.7, 4.1):
        m.lathe([(.17, 0), (.17, .16), (.10, .28), (.085, 1.5), (.10, 2.3), (.18, 2.5)], "enamel", TRIM, 10, px, .66, 5.9)
        m.tube([(px, 2.5, 5.9), (px + (.3 if px < 2 else -.3), 2.95, 5.95), (px + (.75 if px < 2 else -.75), 3.12, 5.95)], .06, "enamel", CORAL, 6)
    m.door(1.4, 2.4, 2.6, .66, 3.52, tint=0x1f7a86, frame=TRIM, fk="enamel", light=True, t=.12); m.lantern(1.45, 2.75, 3.85, .16)
    # chimney and a fish weathervane
    m.box(.8, 2.0, .8, "brick", 0xc88a6a, 3.0, 5.4, -1.6); m.box(1.05, .22, 1.05, "stone", 0xd8ccb4, 3.0, 7.35, -1.6)
    m.lathe([(.22, 0), (.17, .45), (.2, .5)], "enamel", CORAL, 10, 3.0, 7.55, -1.6)
    m.tube([(1, 7.5, -2.2), (1, 9.2, -2.2)], .05, "panel", 0x5a6068, 6); m.box(1.3, .06, .06, "panel", 0x5a6068, 1, 8.55, -2.2)
    m.ball(.36, "gold", GOLD, 1.05, 9.3, -2.2, 14, (1.5, .8, .4))
    with m.at(.35, 9.3, -2.2): m.plate([(0, 0), (-.45, -.32), (-.32, 0), (-.45, .32)][::-1], .08, "gold", GOLD, z=.04)
    # sea things: coiled rope, float, surfboard
    for i in range(3): m.hoop(.34 - i * .03, .07, "cloth", 0xe0c890, -1.7, .38 + i * .12, 3.1 + 1.0, 14, 6)
    with m.at(-7.75, .35, 2.2, rz=.12, ry=.5): m.ball(1.0, "enamel", CORAL, 0, 1.25, 0, 14, (.36, 1.25, .07)); m.box(.07, 2.3, .03, "enamel", TRIM, 0, .15, .065)

@model(ao=2.0)
def paozucabin(m):
    LOG, ROOF, STONE = 0xa8703c, 0x9c4a2a, 0xa49c8e
    skirt(m, 8, 6, .6, 0, 0, 0, "stone", STONE, .6); m.box(8, 3.0, 6, "timber", 0xb98a52, 0, .6, 0, b=.05)
    for k in range(7):   # round logs, ends crossing at the corners
        y = .82 + k * .4
        for s in (1, -1):
            m.tube([(-4.35, y, s * 3), (4.35, y, s * 3)], .215, "timber", LOG if k % 2 else 0x9c6636, 8); m.tube([(s * 4, y + .2, -3.35), (s * 4, y + .2, 3.35)], .215, "timber", LOG if k % 2 else 0x9c6636, 8)
    with m.at(0, 3.8, 0, ry=pi / 2): m.gable(6, 8, 2.6, "tile", ROOF, 0, 0, 0, over=1.0, thick=.3, curve=.3, flick=.09, wall=("timber", 0xb98a52), trim=0x6e4626, cap=0x7a3a22, sway=.22)
    for sx in (1, -1):   # crossed ridge horns
        for r in (.5, -.5):
            with m.at(sx * 4.85, 6.35, 0, ry=pi / 2, rz=r): m.box(.2, 1.5, .16, "timber", 0x6e4626, 0, -.3, 0)
    # round door
    with m.at(0, 1.95, 3.18):
        out = [(1.08 * cos(TAU * i / 24), 1.08 * sin(TAU * i / 24)) for i in range(24)]; m.plate(out, .16, "plank", 0x8a4a28, z=.06); m.tube([(x * 1.1, y * 1.1, .04) for x, y in out], .16, "timber", 0x5e3a20, 8, closed=True)
        for y in (-.45, .45): m.box(1.75, .13, .05, "panel", 0x3a3640, 0, y - .06, .07)
        m.ball(.09, "gold", GOLD, .6, 0, .12, 8);
        m.surf(lambda u, v: ((u - .5) * 2.3, 1.16 - (1 - v) * .62 - .05 * cos(u * TAU * 3), .24 + .04 * sin(u * TAU * 3)), 18, 3, "cloth", 0x2f62a8, .03); m.tube([(-1.3, 1.16, .24), (1.3, 1.16, .24)], .05, "timber", 0x5e3a20, 6)
    for sx in (1, -1):
        m.window(1.0, 1.1, sx * 2.55, 1.75, 3.2, frame=0x6e4626, shutters=0xb8382c, box=0xf0c040)
        with m.at(sx * 4.2, 2.0, 0, ry=sx * pi / 2): m.window(1.2, .95, 0, 0, 0, frame=0x6e4626)
        with m.at(sx * 1.55, 3.3, 3.42, rz=pi / 4): m.box(.42, .42, .08, "enamel", 0xc8302a, 0, -.21, 0); m.box(.2, .2, .1, "gold", GOLD, 0, -.1, .02)
    m.tube([(2.6, 3.75, 3.75), (2.6, 3.4, 3.75)], .025, "panel", 0x3a3640, 5); m.ball(.33, "light", 0xff7a4a, 2.6, 3.1, 3.75, 12, (1, 1.2, 1), glow=1)
    for y in (2.72, 3.44): m.lathe([(.2, 0), (.2, .07), (0, .07)], "panel", 0x3a3640, 10, 2.6, y, 3.75)
    # field-stone chimney
    m.box(1.0, 2.7, 1.0, "stone", STONE, -2.4, 4.4, -1.2, taper=.07); m.box(1.15, .2, 1.15, "stone", 0xb8b0a2, -2.4, 7.0, -1.2)
    for i in range(14): a = i * 1.9; s = m.r.choice((1, -1)); x = -4.5 + 9 * m.r.random(); m.rock(m.r.uniform(.22, .42), 0x9a9284, x, .14, s * 3.72, (1.3, .7, .8), 8)
    m.box(1.7, .22, .7, "stone", 0xb8b0a2, 0, 0, 4.0); m.box(1.7, .4, .5, "stone", 0xb8b0a2, 0, 0, 3.7)

@model(ao=5.0)
def budokaihall(m):
    STONE, OCHRE, RED, JADE, STRAW = 0xe4dccb, 0xecc478, 0xb83a2c, 0x2f8a72, 0xc49a50
    # the ring: great slabs in a frame, a carved ring in the middle, corner stones
    m.box(40, 1.45, 40, "stone", 0xc9bfac, 0, 0, 0, b=.05)
    for i in range(5):
        for j in range(5): m.box(7.0, .3, 7.0, "paving", STONE if (i + j) % 2 else 0xdacfb8, -14.4 + i * 7.2, 1.29, -14.4 + j * 7.2, b=.05)
    for s in (1, -1): m.box(40.3, .42, 2.0, "enamel", 0xd8cdb8, 0, 1.18, s * 19.1, b=.09); m.box(2.0, .42, 36.4, "enamel", 0xd8cdb8, s * 19.1, 1.18, 0, b=.09)
    for r in (4.2, 5.2): m.hoop(r, .07, "gold", 0xd0a040, 0, 1.56, 0, 48, 6)
    for i in range(8):
        with m.at(0, 0, 0, ry=TAU * i / 8): m.box(.5, .06, 2.2, "enamel", RED, 0, 1.55, 2.6, b=.02)
    for sx in (1, -1):
        for sz in (1, -1): m.lathe([(1.0, 0), (1.0, .5), (.8, .7), (.7, 1.7), (.95, 1.95), (.95, 2.15), (.4, 2.4)], "stone", 0xc9bfac, 8, sx * 20.6, 0, sz * 20.6, flat=True)
    for sd in range(4):
        with m.at(ry=sd * pi / 2):
            for t in range(3): m.box(8, .4 * (t + 1), 3 - t, "paving", STONE, 0, 0, 20 + (3 - t) / 2, b=.05)
            for s in (1, -1): m.box(.6, 1.5, 3.2, "stone", 0xc9bfac, s * 4.3, 0, 21.5, b=.08)
    m.box(4.5, .09, 12, "paving", 0xe6d8bc, 0, 0, 26); Z = 34.0
    m.box(96, .07, 14, "leaf", 0x62ac42, 0, 0, 27, b=0)
    # the compound wall, tiled cap, red posts
    for s in (1, -1):
        m.box(40.4, 1.0, 1.4, "stone", 0xb8ac98, s * 24.8, 0, Z, b=.06); m.box(40.2, 3.0, 1.15, "plaster", OCHRE, s * 24.8, 1.0, Z, b=.03)
        with m.at(s * 24.8, 3.95, Z, ry=pi / 2): m.gable(1.2, 40, .75, "tile", JADE, over=.35, thick=.16, curve=.1, trim=None, nu=20, nv=2)
        for i in range(8): m.box(.55, 3.4, 1.5, "enamel", RED, s * (5.2 + i * 5.62), .7, Z, b=.05)
        for i in range(7): 
            with m.at(s * (8.0 + i * 5.62), 2.45, Z - .6, ry=pi): m.plate([(.75 * cos(TAU * k / 14), .75 * sin(TAU * k / 14)) for k in range(14)], .12, "enamel", 0xf3e2b4, z=.08); m.plate([(.45 * cos(TAU * k / 14), .45 * sin(TAU * k / 14)) for k in range(14)], .12, "enamel", JADE, z=.13)
    # the long hall: plaster between timber posts, lattice windows, a deep straw roof
    H = Z + 9
    m.box(80, 1.0, 16.4, "stone", 0xb8ac98, 0, 0, H, b=.08); m.box(80, 6.0, 16, "plaster", 0xf1e6ce, 0, 1.0, H, b=.05)
    for f, r in ((-1, pi), (1, 0)):
        with m.at(0, 0, H + f * 8.0, ry=r):
            for i in range(17): m.box(.45, 6, .35, "timber", 0x7a3a26, -40 + i * 5, 1.0, .05)
            m.box(80, .4, .3, "timber", 0x7a3a26, 0, 5.4, .08)
            for i in range(16):
                if f > 0 or abs(-37.5 + i * 5) > 6: m.window(2.6, 2.4, -37.5 + i * 5, 2.4, .02, frame=0x7a3a26, bars=(2, 1), sill=False, glow=3, glass=0xf0cf8a)
    for s in (1, -1):
        with m.at(s * 40, 0, H, ry=s * pi / 2):
            for x in (-7.8, -2.6, 2.6, 7.8): m.box(.45, 6, .35, "timber", 0x7a3a26, x, 1.0, .05)
            m.window(3, 2.6, 0, 2.2, .02, frame=0x7a3a26, bars=(2, 1), glow=3, glass=0xf0cf8a)
    with m.at(0, 7.0, H, ry=pi / 2): m.gable(16.5, 80, 6.0, "thatch", STRAW, over=1.9, thick=.65, curve=.35, flick=.02, wall=("plaster", 0xf1e6ce), trim=0x7a3a26, cap=0x9a6e34, sway=.5, nu=26, nv=8)
    for i in range(13):   # ridge ties
        with m.at(-36 + i * 6, 13.0 - .5 * (1 - (i / 6 - 1) ** 2), H): m.box(.5, .55, 1.7, "timber", 0x7a4a2a, 0, -.12, 0)
    for s in (1, -1): m.tube([(s * 41.0, 12.8, H), (s * 42.6, 13.6, H), (s * 43.6, 15.2, H), (s * 43.2, 16.8, H), (s * 42.2, 16.9, H)], lambda t: .55 - .4 * t, "gold", GOLD, 10)
    # gatehouse
    g = Z + 1
    m.box(9.2, .8, 5.2, "stone", 0xb8ac98, 0, 0, g, b=.08); m.box(9, 5.7, 5, "plaster", 0xf1e6ce, 0, .8, g, b=.05); corner_posts(m, 9, 5, 6.5, 0, 0, g, .6, "enamel", RED)
    m.hip(11.6, 7.6, 3.0, "tile", JADE, 0, 6.35, g, up=.8, ridge=4, horns=1.1, cap=GOLD, thick=.35, under=("timber", 0x7a3a26))
    with m.at(0, 0, Z - 1.5, ry=pi):
        m.box(4.6, 4.6, .5, "timber", 0x7a3a26, 0, 0, .02); m.plate(m.arch(3.4, 4.0), .1, "dark", 0x241c20, z=.33)
        for s in (1, -1):
            with m.at(s * 1.7, 0, .42, ry=-s * .5): m.box(1.5, 3.3, .14, "plank", 0x9c3a28, -s * .75, .05, 0); [m.ball(.09, "gold", GOLD, -s * .75 + x, y, .08, 6) for x in (-.4, 0, .4) for y in (.8, 1.8, 2.8)]
            m.column(.33, 4.7, "enamel", RED, s * 2.9, 0, .45, cap=GOLD)
            m.lantern(s * 3.75, 3.6, .8, .42, 0xffb070); m.tube([(s * 3.75, 4.4, .8), (s * 3.75, 5.2, .5)], .04, "panel", 0x3a3640, 5)
        m.box(6.4, .5, .9, "enamel", RED, 0, 4.55, .45); 
        # sign on the porch roof
        m.box(27.6, 5.0, .5, "timber", 0x7a3a26, 0, 8.3, .35 + 2 - .0 - 4.75, b=.12); m.box(26.0, 3.9, .3, "enamel", 0xf6ecd2, 0, 8.85, .35 - 2.5, b=.08)
        for s in (1, -1): m.ball(.5, "gold", GOLD, s * 13.8, 13.4, -2.4, 10); m.tube([(s * 11, 6.5, -4), (s * 11, 9, -3)], .25, "timber", 0x7a3a26, 6)
    # drum tower over the hall
    t = Z + 6
    m.box(9, 9, 7, "plaster", 0xf1e6ce, 0, 8.5, t, b=.05); corner_posts(m, 9, 7, 9, 0, 8.5, t, .55, "enamel", RED)
    for y in (13.2, 16.9): m.box(9.3, .4, 7.3, "timber", 0x7a3a26, 0, y - .4, t)
    with m.at(0, 14.9, Z + 2.5, ry=pi):
        o = lambda r: [(r * cos(TAU * i / 28), r * sin(TAU * i / 28)) for i in range(28)]
        m.plate(o(2.05), .35, "gold", GOLD, z=.25, b=.1); m.plate(o(1.6), .2, "enamel", RED, z=.32, b=.05)
        for a in (0, TAU / 3, 2 * TAU / 3): m.tube([(sin(a + q * .28) * (1.25 - q * .14), cos(a + q * .28) * (1.25 - q * .14), .36) for q in range(8)], lambda t: .2 - .17 * t, "enamel", 0xf6ecd2, 8)
    for s in (1, -1):
        with m.at(s * 4.5, 14.2, t, ry=s * pi / 2): m.window(2.6, 1.9, 0, 0, .02, arched=True, frame=0x7a3a26, bars=(2, 0), glow=3, glass=0xf0cf8a)
    m.hip(13.2, 11.2, 4.2, "tile", JADE, 0, 17.35, t, up=1.3, ridge=2.4, horns=1.6, cap=GOLD, thick=.4, under=("timber", 0x7a3a26), curve=.55)
    m.box(3, 2.2, 3, "plaster", 0xf1e6ce, 0, 20.9, t); corner_posts(m, 3, 3, 2.2, 0, 20.9, t, .28, "enamel", RED)
    m.hip(5.4, 5.4, 2.3, "tile", JADE, 0, 22.9, t, up=.7, horns=.7, cap=GOLD, thick=.28, under=("timber", 0x7a3a26), curve=.6); m.spike(.32, 2.6, 0, 25.0, t)
    for s in (1, -1):   # banners down the wall
        for x in (12, 20, 28, 36):
            m.tube([(s * x, 0, Z - 1.6), (s * x, 7.4, Z - 1.6)], .09, "timber", 0x7a4a2a, 6); m.ball(.2, "gold", GOLD, s * x, 7.5, Z - 1.6, 8)
            with m.at(s * x, 0, Z - 1.72, ry=pi): m.surf(lambda u, v: (.05 + 1.35 * u, 2.6 + 4.4 * v, .10 * sin(v * 5 + u * 4 + x)), 4, 8, "cloth", (RED, JADE, 0xe0a02c)[int(x / 8) % 3], .03)

# ------------------------------------------------------------------------------------------------ the capital
@model(ao=4.0)
def capsulehq(m):
    """A great seed pod: ivory lobes between raised ribs, sea-green glass, coral crown."""
    IV, RIB, SEA, CORAL = 0xf1e2bd, 0xfaf3e0, 0x2fa3a8, 0xe8734a; H = 11.52
    m.lathe([(16.6, 0), (16.7, .5), (16.3, .95), (15.9, 1.0)], "concrete", 0xc9bfa8, 64); m.dome(16, H, "plaster", IV, 64, tiles=20)
    for i in range(16):
        a = TAU * (i + .5) / 16
        m.meridian(16, H, a, .06, 1.12, lambda t: .27 - .1 * t, "enamel", RIB, out=1.004, n=16)
    for i in range(16):
        a = TAU * i / 16; fr = min(abs(a), TAU - abs(a))
        if fr > .5: m.pane(16, H, a, .125, .16, .40, frame=RIB, bars=1)
        if fr > .75: m.pane(16, H, a, .11, .56, .76, frame=RIB)
    m.lathe([(7.2, 10.35), (7.5, 10.5), (7.35, 10.9), (6.6, 11.0)], "enamel", CORAL, 48); m.lathe([(5.4, 10.9), (5.4, 11.9), (5.7, 12.0), (5.6, 12.25), (4.9, 12.35)], "plaster", RIB, 40)
    for i in range(12): 
        with m.at(ry=TAU * i / 12): m.window(1.7, .62, 0, 11.12, 5.4, frame=RIB, sill=False, bars=(0, 0), glass=0x58b8c8)
    m.dome(5.0, 1.7, "enamel", SEA, 40, 0, 12.3, 0); m.lathe([(.5, 0), (.6, .5), (.2, .9), (.12, 2.6), (.3, 2.8), (0, 3.1)], "enamel", CORAL, 12, 0, 13.9, 0)
    # entrances: a sea-green shell over the left door, a tall framed arch on the right
    for x, w, h, dw, dh in ((-5.5, 5.2, 4.6, 3.0, 3.6), (5.5, 4.8, 5.4, 3.0, 5.0)):
        m.box(w, h - .5, 3.6, "plaster", IV, x, 0, 14.1, b=.12); m.box(w + .4, .55, 3.9, "enamel", RIB, x, h - .55, 14.1, b=.2); m.box(w + .3, .6, 3.8, "concrete", 0xc9bfa8, x, 0, 14.1, b=.08)
        with m.at(x, .05, 15.92):
            m.plate(m.arch(dw, dh, pointed=0), .1, "glass", 0x3f8f98, z=.05, glow=3); m.frame(m.arch(dw, dh), .24, .3, "enamel", CORAL if x < 0 else RIB, z=.06)
            for q in (-.5, 0, .5): m.box(.09, dh - 1.4 * abs(q) - .2, .1, "enamel", RIB, q * dw * .62, 0, .08)
            m.box(dw, .1, .1, "enamel", RIB, 0, 2.3, .08); m.box(dw + 1.2, .14, 1.4, "paving", 0xe0b49a, 0, -.05, .7)
    m.surf(lambda u, v: (-5.5 + sin((u - .5) * 2.5) * (1.4 + .75 * (1 - v)), 3.9 + cos((u - .5) * 2.5) * (1.0 + .1 * v) - .7 + .35 * v, 15.6 + 2.5 * (1 - v)), 14, 5, "enamel", SEA, .12)
    for i in range(5): u = (i + .5) / 5 - .5; m.tube([(-5.5 + sin(u * 2.5) * (2.2 - .15 * k), 3.96 + cos(u * 2.5) * (1.0 + .02 * k) - .7 + .07 * k, 18.1 - .5 * k) for k in range(5)], .07, "enamel", RIB, 6)
    for x in (-7.1, -3.9): m.lathe([(.18, 0), (.16, .2), (.08, .4), (.08, 3.5), (.14, 3.65)], "enamel", RIB, 10, x, 0, 18.0)
    # ringed tower
    T = (12.5, -6); m.lathe([(5.3, 0), (5.2, 1.0), (4.7, 1.8), (4.6, 28.0)], "plaster", IV, 40, T[0], 0, T[1], fine=3.4)
    for k in range(5):
        y = 12.0 + k * 3.0; m.lathe([(4.62, y), (4.95, y + .1), (4.95, y + .3), (4.62, y + .45)], "enamel", RIB, 40, T[0], 0, T[1]); m.lathe([(4.62, y + .45), (4.72, y + .6), (4.72, y + 1.85), (4.62, y + 1.95)], "glass", 0x58b8c8, 40, T[0], 0, T[1], glow=2, tiles=6)
        for i in range(12):
            a = TAU * i / 12
            with m.at(T[0], y + .5, T[1], ry=a): m.box(.22, 1.45, .2, "enamel", RIB, 0, 0, 4.72, b=.03)
    m.lathe([(4.6, 26.9), (5.25, 27.3), (5.4, 27.8), (5.1, 28.2), (4.6, 28.3)], "enamel", CORAL, 40, T[0], 0, T[1]); m.dome(4.6, 4.4, "enamel", SEA, 40, T[0], 28.2, T[1])
    for i in range(8): m.meridian(4.6, 4.4, TAU * i / 8, .05, 1.45, .12, "enamel", RIB, T[0], 28.2, T[1], n=8, seg=6)
    for i in range(3):   # leaf fins up the tower
        a = -.5 + i * 2.1
        with m.at(T[0], 0, T[1], ry=a): m.surf(lambda u, v: (.15, .1 + 11 * v, lerp(4.4, 4.62 + 2.6 * (1 - v) ** 1.7, 1 - u)), 3, 9, "enamel", RIB, .3)
    m.spike(.35, 2.6, T[0], 32.4, T[1], CORAL)
    # lookout bulb on its stalk
    S = (-12, -10); m.lathe([(2.6, 0), (2.1, 2.5), (1.7, 9), (1.55, 16), (1.9, 19), (3.6, 20.6)], "plaster", IV, 28, S[0], 0, S[1])
    m.lathe([(3.4, 20.2), (4.7, 21.2), (5.2, 22.3)], "plaster", IV, 40, S[0], 0, S[1]); m.lathe([(5.1, 22.2), (5.5, 22.4), (5.5, 22.7), (5.15, 22.8)], "enamel", CORAL, 40, S[0], 0, S[1]); m.lathe([(5.1, 22.75), (5.15, 23.6), (4.85, 24.7)], "glass", 0x58b8c8, 40, S[0], 0, S[1], glow=2, tiles=8)
    for i in range(12):
        a = TAU * i / 12; m.tube([(S[0] + sin(a) * r, y, S[1] + cos(a) * r) for r, y in ((5.15, 22.7), (5.22, 23.6), (4.92, 24.75))], .11, "enamel", RIB, 6)
    m.lathe([(4.85, 24.65), (5.05, 24.75), (4.95, 25.05), (3.9, 26.3), (2.2, 27.2), (0, 27.55)], "enamel", SEA, 40, S[0], 0, S[1]); m.spike(.25, 2.0, S[0], 27.4, S[1], CORAL)
    # side pod
    m.lathe([(9.4, 0), (9.45, .45), (9.0, .8)], "concrete", 0xc9bfa8, 44, -20, 0, 2); m.dome(9, 7.2, "plaster", IV, 44, -20, 0, 2, tiles=12)
    for i in range(12): m.meridian(9, 7.2, TAU * (i + .5) / 12, .08, 1.2, lambda t: .22 - .08 * t, "enamel", RIB, -20, 0, 2, n=10, seg=6)
    for i in range(12):
        if abs(i - 3) > 1: m.pane(9, 7.2, TAU * i / 12, .16, .25, .58, -20, 0, 2, frame=RIB)
    m.lathe([(3.1, 6.75), (3.2, 6.95), (2.8, 7.15)], "enamel", CORAL, 32, -20, 0, 2); m.dome(2.8, 1.1, "enamel", SEA, 32, -20, 6.95, 2)

@model(ao=2.5)
def capsulehouse(m):
    IV, RIB, STONE = 0xf4ecd8, 0xfbf6ea, 0xc4baa6; A = ACCENT
    m.lathe([(6.35, 0), (6.35, .35), (6.05, .5)], "stone", STONE, 44); m.lathe([(6, .4), (6, 1.6)], "plaster", IV, 44); m.dome(6, 4.8, "plaster", IV, 44, 0, 1.6, 0, tiles=9)
    m.lathe([(6.0, 1.36), (6.24, 1.44), (6.28, 1.62), (6.2, 1.8), (5.95, 1.86)], "enamel", A, 44)
    for i in range(10):
        a = TAU * (i + .5) / 10
        if min(a, TAU - a) > .4: m.pane(6, 4.8, a, .2, .13, .47, 0, 1.6, 0, frame=RIB, bars=1, t=.1)
        else: m.pane(6, 4.8, a * 1.0, .16, .5, .78, 0, 1.6, 0, frame=RIB, t=.09)
    for i in range(5): a = TAU * i / 5 + pi; m.pane(6, 4.8, a, .2, .68, .9, 0, 1.6, 0, frame=RIB, t=.09) if min(a % TAU, TAU - a % TAU) > .5 else None
    m.lathe([(2.95, 5.5), (3.05, 5.68), (2.7, 6.05), (1.5, 6.95), (0, 7.3)], "enamel", A, 36)
    for i in range(6): a = TAU * i / 6; m.tube([(sin(a) * r, y, cos(a) * r) for r, y in ((2.98, 5.72), (2.7, 6.08), (1.5, 6.98), (.2, 7.32))], .08, "enamel", RIB, 6)
    m.lathe([(.35, 7.2), (.4, 7.55), (.15, 7.7), (.06, 8.6), (.16, 8.75), (0, 8.95)], "enamel", RIB, 12)
    # porch
    m.box(2.7, 2.5, 1.7, "plaster", IV, 0, 0, 5.95, b=.12); m.box(2.95, .28, 1.95, "enamel", RIB, 0, 2.42, 5.95, b=.1); m.box(3.0, .4, 1.9, "stone", STONE, 0, 0, 5.95, b=.05)
    m.door(1.4, 2.25, 0, .06, 6.82, tint=A, frame=RIB, fk="enamel", light=True, t=.12); m.box(2.2, .12, 1.0, "paving", 0xdcc0a4, 0, 0, 7.3)
    m.surf(lambda u, v: (sin((u - .5) * 2.4) * 1.25, 2.12 + cos((u - .5) * 2.4) * .72 - .25 * (1 - v), 6.7 + 1.35 * (1 - v)), 12, 4, "enamel", A, .09)
    for sx in (1, -1):
        m.lantern(sx * 1.1, 1.75, 6.95, .13)
        with m.at(sx * 2.6, 0, 6.35, ry=sx * .35): m.box(1.7, .5, .7, "stone", STONE, 0, 0, 0); [m.bush(.42, x, .35, 0) for x in (-.5, .4)]; [m.ball(.09, "enamel", c, x, .95, .22, 7) for x, c in ((-.6, 0xf2b0c0), (-.2, 0xf6d050), (.3, 0xf2b0c0), (.65, 0xf6d050))]
    with m.at(3.3, 5.0, -1.9): m.lathe([(.4, 0), (.4, 1.3), (.52, 1.4), (.5, 1.65), (.3, 1.7)], "enamel", RIB, 14)

@model(ao=2.5)
def guildhall(m):
    STONE, WALL, OAK, SLATE, G = 0xa89c8a, 0xf0e4c8, 0x7a4c2c, 0x35608c, 5.2; hw, hd = 7.0, 5.6
    m.box(14.6, .2, 11.6, "plank", 0x9a6a40, 0, -.1, 0, b=.03); m.box(9.0, .2, 1.4, "stone", STONE, 0, -.1, hd + .9, b=.04)
    m.box(14, G, .6, "plaster", WALL, 0, 0, -hd, b=.03); m.box(14.2, 1.0, .8, "stone", STONE, 0, 0, -hd, b=.08)
    for s in (1, -1):
        m.box(.6, G - .45, 11.2, "plaster", WALL, s * hw, 0, 0, b=.03); m.box(2.8, G, .6, "plaster", WALL, s * 5.6, 0, hd, b=.03); m.box(.8, 1.0, 11.4, "stone", STONE, s * hw, 0, 0, b=.08); m.box(3.0, 1.0, .82, "stone", STONE, s * 5.6, 0, hd, b=.08)
        for z in (-5.5, -2.8, 0, 2.8, 5.5): m.box(.2, G - 1.6, .4, "timber", OAK, s * 7.34, 1, z, b=.03)
        m.box(.2, .35, 11.4, "timber", OAK, s * 7.36, 4.3, 0, b=.04); m.box(.2, .3, 11.2, "timber", OAK, s * 7.34, 1.0, 0, b=.03)
        with m.at(s * 7.3, 2.0, 0, ry=s * pi / 2): [m.window(1.5, 1.7, x, 0, .02, arched=True, frame=OAK, glass=0xf0cf8a, glow=3, bars=(1, 1), box=0xe0705a) for x in (-4.15, -1.4, 1.4, 4.15)]
        for x in (4.2, 7.0): m.box(.42, G - .5 * (x > 5), .24, "timber", OAK, s * x, 0, hd + .36, b=.05)
        with m.at(s * 5.6, 1.0, hd + .33, rz=-s * .55): m.box(.26, 0.01, .1, "timber", OAK, 0, 0, 0)
        # hanging banner
        m.surf(lambda u, v: (s * 5.6 + (u - .5) * 1.5, 1.5 + 2.9 * v + (-.45 * (1 - abs(u * 2 - 1)) + .22) * (1 - v), hd + .44 + .05 * sin(u * 6 + v * 3)), 8, 6, "cloth", SLATE, .03); m.tube([(s * 5.6 - .9, 4.42, hd + .5), (s * 5.6 + .9, 4.42, hd + .5)], .07, "gold", GOLD, 8)
        star(m, s * 5.6, 3.1, hd + .53, .45)
        m.box(.14, .14, .7, "timber", OAK, s * 4.5, 3.95, hd + .55); m.lantern(s * 4.5, 3.45, hd + .8, .26)
    # carved arch and sign
    m.box(14.2, .9, .85, "timber", 0x5e3a20, 0, 4.25, hd, b=.08)
    for s in (1, -1): m.tube([(s * 4.2, 2.6, hd), (s * 3.9, 3.5, hd), (s * 3.1, 4.2, hd)], .17, "timber", 0x5e3a20, 8)
    m.box(6.8, 1.15, .2, "timber", 0x5e3a20, 0, 4.12, hd + .46, b=.06)
    for y in (4.1, 5.2): m.box(7.0, .13, .24, "gold", GOLD, 0, y, hd + .47, b=.03)
    # roof with a swept eave, plaster and beam gables
    m.gable(14.2, 11.4, 3.6, "tile", SLATE, 0, 5.2, 0, over=.75, thick=.32, curve=.3, flick=.03, wall=("plaster", WALL), trim=0x5e3a20, cap=0x284a70, sway=.12, nu=10, nv=9)
    for zf, ry in ((hd + .12, 0), (-hd - .12, pi)):
        with m.at(0, 5.2, zf, ry=ry):
            for x in (-3.4, 3.4): m.box(.34, 1.45, .16, "timber", OAK, x, 0, .06, b=.03)
            m.box(12.5, .32, .18, "timber", OAK, 0, -.02, .06, b=.03)
            m.tube([(1.12 * cos(TAU * i / 32), 1.55 + 1.12 * sin(TAU * i / 32), .1) for i in range(32)], .12, "gold", GOLD, 8, closed=True); m.plate([(1.05 * cos(TAU * i / 28), 1.55 + 1.05 * sin(TAU * i / 28)) for i in range(28)], .08, "enamel", 0x284a70, z=.08)
            star(m, 0, 1.55, .12, .95)
    # lantern cupola and the star vane
    m.box(2.2, 1.5, 2.2, "plaster", WALL, 0, 8.2, -1, b=.05); m.box(2.5, .22, 2.5, "timber", 0x5e3a20, 0, 9.05, -1)
    for sx in (1, -1):
        for sz in (1, -1): m.box(.24, 1.3, .24, "timber", 0x5e3a20, sx * .98, 9.2, -1 + sz * .98)
    m.box(1.8, 1.1, 1.8, "light", 0xffce80, 0, 9.25, -1, glow=1); m.hip(3.4, 3.4, 1.6, "tile", SLATE, 0, 10.35, -1, up=.35, cap=0x284a70, thick=.16, curve=.5)
    m.spike(.12, 1.5, 0, 11.75, -1); star(m, 0, 12.85, -1, .6, .1)
def star(m, x, y, z, r, d=.07):
    for k in range(2):
        with m.at(x, y, z, rz=k * pi / 4): m.plate([((r if i % 2 == 0 else r * .3) * (1 if k == 0 or i % 2 else .62) * sin(TAU * i / 8), (r if i % 2 == 0 else r * .3) * (1 if k == 0 or i % 2 else .62) * cos(TAU * i / 8)) for i in range(8)][::-1], d, "gold", GOLD, z=d * (.8 - k * .4), b=.02)

# ------------------------------------------------------------------------------------------------ sky, castles, forts
@model(ao=5.0)
def lookoutpalace(m):
    TILE, WH, IND, ROSE, AQ = 0xf2eee2, 0xfaf5ea, 0x3a56a8, 0xd2527c, 0x6fc0d8; Z = 16.0
    # the floating disc: inlaid rings, a rolled rim, a carved bowl beneath with hanging lamps
    for r0, r1, t, k in ((0, 7, 0xf6e6c4, "paving"), (7, 8.2, IND, "enamel"), (8.2, 24, TILE, "paving"), (24, 25, 0xe0b45a, "enamel"), (25, 38.4, 0xe6e4e0, "paving")):
        m.lathe([(r1, .045), (r0, .045)] if r0 else [(r1, .045), (0, .045)], k, t, 72, fine=6)
    m.lathe([(38.4, -1.0), (39.7, -1.2), (40.1, -.7), (39.9, -.05), (39.2, .1), (38.4, .05)], "enamel", WH, 72)
    m.lathe([(0, -40.6), (3, -40), (9, -38), (17, -33.5), (25, -26.5), (32, -17.5), (36.5, -9), (38.4, -1)], "stone", 0xcfc6b4, 72, fine=5)
    for y, r in ((-9.5, 36.6), (-21, 29.8), (-32, 19.4)): m.lathe([(r - .3, y - .7), (r + .8, y - .5), (r + .9, y + .3), (r + .1, y + .8)], "enamel", 0xe0b45a if y > -10 else WH, 64)
    for i in range(16): m.meridian(38.6, 40.0, TAU * i / 16, -.05, -1.35, lambda t: 1.0 - .5 * t, "enamel", WH, 0, -.9, 0, n=14)
    m.lathe([(0, -46), (.7, -44.8), (1.7, -43.4), (1.2, -42.2), (2.2, -41.2), (2.2, -40.3)], "gold", GOLD, 20)
    for i in range(16):   # an eight-fold flower in the floor
        a = TAU * i / 16; r = 6.2 if i % 2 == 0 else 4.0
        m.surf(lambda u, v: (sin(a + (u - .5) * .30 * (1 - abs(v * 2 - 1))) * lerp(r, 1.2, v), .055, cos(a + (u - .5) * .30 * (1 - abs(v * 2 - 1))) * lerp(r, 1.2, v)), 2, 4, "enamel", ROSE if i % 2 else IND)
    # the hall
    m.lathe([(10.2, 0), (10.2, .25), (9.9, .3), (9.9, .55), (9.3, .6)], "paving", TILE, 48, 0, 0, Z); m.lathe([(8.8, .5), (8.8, 5.6)], "plaster", WH, 48, 0, 0, Z)
    for i in range(16):
        a = TAU * i / 16
        with m.at(0, 0, Z, ry=a): m.window(1.7, 3.9, 0, 1.0, 8.82, arched=True, frame=GOLD, bars=(1, 1), sill=False, glass=AQ, t=.1)
        with m.at(0, 0, Z, ry=a + pi / 16): m.column(.34, 5.4, "enamel", WH, 0, .5, 9.25, cap=GOLD, seg=12)
    m.lathe([(8.9, 5.5), (9.9, 5.7), (10.2, 6.1), (10.1, 6.5), (9.5, 6.6)], "enamel", IND, 48, 0, 0, Z); m.dome(9.6, 5.3, "gold", GOLD, 56, 0, 6.5, Z)
    for i in range(16): m.meridian(9.6, 5.3, TAU * i / 16, .04, 1.05, .16, "enamel", WH, 0, 6.5, Z, n=8, seg=6)
    m.lathe([(5.6, 11.2), (5.6, 11.6), (5.1, 11.8), (5.0, 14.7)], "plaster", WH, 40, 0, 0, Z)
    for i in range(10):
        with m.at(0, 0, Z, ry=TAU * i / 10): m.window(1.25, 2.3, 0, 12.1, 5.05, arched=True, frame=GOLD, sill=False, glass=AQ, bars=(1, 0))
    m.lathe([(5.0, 14.6), (5.7, 14.8), (5.9, 15.15), (5.6, 15.5), (4.8, 15.5)], "enamel", IND, 40, 0, 0, Z); m.onion(4.7, 6.0, "gold", GOLD, 40, 0, 15.4, Z)
    # moon tower
    X = (-11.0, Z + 8.0); m.lathe([(4.0, 0), (4.0, .5), (3.5, .7), (3.4, 9.0)], "plaster", WH, 32, X[0], 0, X[1])
    for i in range(8):
        with m.at(X[0], 0, X[1], ry=TAU * i / 8): m.window(1.0, 1.9, 0, 6.3, 3.42, arched=True, frame=GOLD, sill=False, glass=AQ, bars=(0, 0)); m.window(.8, 1.5, 0, 2.6, 3.46, arched=True, frame=GOLD, sill=False, glass=AQ, bars=(0, 0))
    m.lathe([(3.4, 8.7), (4.1, 9.0), (4.2, 9.35), (3.7, 9.6)], "enamel", IND, 32, X[0], 0, X[1]); m.onion(3.9, 5.2, "tile", IND, 32, X[0], 9.4, X[1])
    # rose barrel-vault wings
    for s in (1, -1):
        wx = s * 15
        m.box(11.4, .5, 8.6, "paving", TILE, wx, 0, Z, b=.08); m.box(11, 4.3, 7, "plaster", WH, wx, .4, Z, b=.06)
        m.surf(lambda u, v: (wx - 5.75 + 11.5 * u, 4.55 + sin(pi * v) * 3.6, Z + cos(pi * v) * 3.95), 6, 16, "tile", ROSE, .25, under=("enamel", WH))
        for e in (-5.75, -1.9, 1.9, 5.75): m.tube([(wx + e, 4.55 + sin(pi * k / 14) * 3.68, Z + cos(pi * k / 14) * 4.03) for k in range(15)], .2 if abs(e) > 5 else .12, "gold", GOLD, 8)
        for e, ry in ((5.45, pi / 2), (-5.45, -pi / 2)):
            with m.at(wx + e, 4.55, Z, ry=ry): m.plate([(3.7 * cos(pi * k / 14), 3.4 * sin(pi * k / 14)) for k in range(15)], .2, "plaster", WH, z=.1); m.plate([(1.6 * cos(TAU * k / 20), 1.4 + 1.1 * sin(TAU * k / 20)) for k in range(20)], .1, "glass", AQ, z=.16, glow=2); m.tube([(1.65 * cos(TAU * k / 20), 1.4 + 1.15 * sin(TAU * k / 20), .16) for k in range(20)], .11, "gold", GOLD, 6, closed=True)
        for f, ry in ((3.5, 0), (-3.5, pi)):
            with m.at(wx, 0, Z + f, ry=ry):
                for k in range(4): m.window(1.9, 3.2, -3.9 + k * 2.6, .7, .02, arched=True, frame=GOLD, sill=False, glass=AQ, bars=(1, 1))
                for k in range(5): m.column(.24, 4.2, "enamel", WH, -5.2 + k * 2.6, .4, .3, cap=GOLD, seg=10)
                m.box(11.5, .35, .7, "enamel", IND, 0, 4.4, .25, b=.08)
    with m.at(0, 0, Z - 9.0, ry=pi): m.door(2.4, 3.9, 0, .5, .2, tint=0x9a5030, frame=GOLD, fk="gold", t=.2); m.box(3.6, .3, 1.2, "paving", TILE, 0, .05, .9); m.box(3.2, .5, .5, "paving", TILE, 0, .05, .4)

def round_tower(m, x, z, r, h, tint, roof, y0=0, rh=6.0, slits=3, kind="stone", flag=None, band=0xd8cbb0, over=1.24):
    m.lathe([(r * 1.16, 0), (r * 1.12, 1.0), (r * 1.02, 2.2), (r, h * .5), (r * .97, h - 1.0)], kind, tint, 28, x, y0, z); m.lathe([(r * .96, h - 1.2), (r * 1.14, h - .7), (r * 1.16, h - .1), (r * 1.0, h)], "stone", band, 28, x, y0, z)
    for i in range(slits):
        with m.at(x, y0, z, ry=.4 + i * TAU / slits): m.plate(m.arch(.7, 1.6), .1, "dark", 0x241c20, y=h * .66, z=r + .06); m.frame([(p[0], p[1] + h * .66) for p in m.arch(.7, 1.6)], .11, .16, "stone", band, z=r + .04, foot=True)
    m.cone_roof(r * over, rh, "tile", roof, 32, x, y0 + h, z, spike=2.6)
    if flag: m.surf(lambda u, v: (x + .1 + 1.7 * u, y0 + h + rh + 1.1 + .8 * v * (1 - u * .8) + .4 * u, z + .14 * sin(u * 5)), 6, 2, "cloth", flag, .03)

@model(ao=4.0)
def firekeep(m):
    ST, BAND, WALL, ROOF = 0xa89a88, 0xcdbea4, 0xf0dfc0, 0x5a3c78; F = 0xe0602c; Hh = 15.0
    m.lathe([(25.2, -.5), (23.6, .8), (21.8, 1.12), (0, 1.12)], "rock", 0x6a5850, 48, fine=5)
    for i in range(26): a = TAU * i / 26 + m.r.random() * .2; m.rock(m.r.uniform(.6, 1.5), 0x75625a, sin(a) * 23.4, .3, cos(a) * 23.4, seg=9)
    def wall(x0, z0, x1, z1):
        L = math.hypot(x1 - x0, z1 - z0); cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        with m.at(cx, 0, cz, ry=math.atan2(-(z1 - z0), x1 - x0)):
            m.box(L, 7, 1.6, "stone", ST, b=.06); m.box(L, 1.5, 2.1, "stone", ST, b=.2); m.box(L, .4, 2.0, "stone", BAND, 0, 6.5, 0, b=.08)
            n = int(L / 2.6)
            for i in range(n): m.box(1.35, 1.25, 1.1, "stone", BAND, -L / 2 + (i + .5) * L / n, 6.85, 0, b=.1)
    for a, b in (((-Hh, -Hh), (Hh, -Hh)), ((Hh, -Hh), (Hh, Hh)), ((Hh, Hh), (3.5, Hh)), ((-3.5, Hh), (-Hh, Hh)), ((-Hh, Hh), (-Hh, -Hh))): wall(*a, *b)
    for x in (Hh, -Hh):
        for z in (Hh, -Hh): round_tower(m, x, z, 3.2, 13.4, ST, ROOF, rh=6.8, flag=F, band=BAND, over=1.36)
    # gate with an ox-horned lintel
    m.box(7, 9, 3, "stone", ST, 0, 0, Hh, b=.1); m.box(7.5, .5, 3.5, "stone", BAND, 0, 8.5, Hh, b=.1); [m.box(1.4, 1.3, 1.1, "stone", BAND, x, 8.95, Hh + .9, b=.1) for x in (-2.4, 0, 2.4)]
    with m.at(0, 0, Hh + 1.52):
        m.plate(m.arch(4.0, 6.6), .1, "dark", 0x20181c, z=.02); m.frame(m.arch(4.4, 6.9), .36, .4, "stone", BAND, z=.05)
        for x in (-1.5, -.75, 0, .75, 1.5): m.box(.16, 6.1 - .9 * abs(x), .14, "panel", 0x4a4650, x, .3, .06)
        for y in (1.6, 3.2, 4.8): m.box(3.8, .16, .16, "panel", 0x4a4650, 0, y, .08)
        for s in (1, -1): m.tube([(s * .7, 7.45, .3), (s * 1.7, 7.4, .6), (s * 2.5, 7.9, .75), (s * 2.7, 8.8, .7)], lambda t: .36 - .32 * t, "shell", 0xf4e6cc, 10)
        m.ball(.62, "gold", GOLD, 0, 7.5, .35, 14, (1, 1, .6))
    for s in (1, -1): round_tower(m, s * 4.3, Hh + .6, 1.5, 11, ST, ROOF, rh=4.2, slits=0, band=BAND, over=1.36)
    # the keep
    m.box(18, 1.4, 14, "stone", ST, -1.5, .9, -2, b=.15); m.box(18, 8.7, 14, "plaster", WALL, -1.5, 1, -2, b=.05); corner_posts(m, 18, 14, 8.8, -1.5, 1, -2, .8, "stone", BAND)
    m.box(18.5, .5, 14.5, "stone", BAND, -1.5, 5.4, -2, b=.1); m.hip(20.6, 16.6, 6.4, "tile", ROOF, -1.5, 9.8, -2, up=.6, ridge=6, cap=GOLD, thick=.35, curve=.5, horns=.9, under=("timber", 0x5e3a28))
    for k in range(7):
        for row in range(2):
            if row or k not in (3,): m.window(1.15, 1.8, -9 + k * 2.5, 2.4 + row * 3.7, 5.03, arched=True, frame=BAND, glass=0xffca70, glow=3, bars=(1, 0), t=.12) if -9 + k * 2.5 < 5.6 else None
    m.door(2.0, 3.0, -1.5, 1.1, 5.03, tint=0x8a3a26, frame=BAND)
    for k in range(3):
        x = -7 + k * 5.5; m.box(2.4, 2.9, 3, "plaster", WALL, x, 10.4, 3.9, b=.05); m.gable(2.4, 3.0, 1.5, "tile", ROOF, x, 13.2, 3.9, over=.45, thick=.2, wall=("plaster", WALL), trim=BAND, cap=GOLD, nu=4, nv=5); m.window(1.2, 1.9, x, 11, 5.42, arched=True, frame=BAND, glass=0xffca70, glow=3, bars=(1, 0))
    with m.at(-1.5, 0, -9.0, ry=pi): [m.window(1.15, 1.8, x, y, .03, arched=True, frame=BAND, glass=0xffca70, glow=3, bars=(1, 0)) for x in (-6.5, -2.2, 2.2, 6.5) for y in (2.4, 6.1)]
    m.box(7, 10.6, 10, "plaster", WALL, 9, .3, -.5, b=.05); m.box(7.4, 1.6, 10.4, "stone", ST, 9, .3, -.5, b=.15); corner_posts(m, 7, 10, 10.4, 9, .3, -.5, .7, "stone", BAND)
    m.gable(7, 10, 3.8, "tile", ROOF, 9, 11, -.5, over=.8, thick=.32, curve=.35, flick=.08, wall=("plaster", WALL), trim=BAND, cap=GOLD)
    m.door(1.9, 3.1, 9, .9, 4.54, tint=0x8a3a26, frame=BAND); m.window(2.0, 2.6, 9, 6.2, 4.52, arched=True, frame=BAND, glass=0xffca70, glow=3); m.plate([(.8 * cos(TAU * i / 20), 12.1 + .8 * sin(TAU * i / 20)) for i in range(20)], .1, "glass", 0xffca70, 9, 0, 4.62, glow=3); 
    with m.at(12.5, 0, -.5, ry=pi / 2): [m.window(1.3, 2.2, x, 6, .02, arched=True, frame=BAND, glass=0xffca70, glow=3) for x in (-3, 0, 3)]

@model(ao=5.0)
def kingcastle(m):
    CR, SH, ROOF, GR, R = 0xf5dfb8, 0xe2b98a, 0x4a72b0, 0x3f8f7c, 20.0
    m.lathe([(20.9, 0), (20.9, .7), (20.3, 1.1), (19.9, 1.2)], "stone", 0xcab48e, 72); m.dome(R, 14.4, "plaster", CR, 72, tiles=24)
    for i in range(20):
        a = TAU * (i + .5) / 20; m.meridian(R, 14.4, a, .05, .92, lambda t: .42 - .18 * t, "enamel", SH, n=14)
    for i in range(20):
        a = TAU * i / 20
        if min(a, TAU - a) > .3: m.pane(R, 14.4, a, .085, .22, .46, frame=0xfaf0d8, glass=0xf2c878, glow=3, bars=1, rnd=2.4, t=.18); m.pane(R, 14.4, a, .06, .62, .74, frame=0xfaf0d8, glass=0xf2c878, glow=3, rnd=2, t=.13)
    # portal
    m.box(9, 8.4, 5.2, "plaster", CR, 0, 0, 16.9, b=.1); m.box(9.6, 1.2, 5.6, "stone", 0xcab48e, 0, 0, 16.9, b=.15)
    m.surf(lambda u, v: (-5.1 * cos(pi * u), 8.7 + 3.0 * sin(pi * u), 19.95 - 6.5 * v), 20, 3, "tile", ROOF, .35, under=("enamel", 0xfaf0d8)); m.plate([(4.7 * cos(pi * k / 16), 8.5 + 2.9 * sin(pi * k / 16)) for k in range(17)], .3, "plaster", CR, z=19.6); m.tube([(5.1 * cos(pi * k / 18), 8.7 + 3.05 * sin(pi * k / 18), 19.95) for k in range(19)], .3, "gold", GOLD, 10)
    m.door(5.0, 8.0, 0, 0, 19.55, tint=0x9a4a2a, frame=0xfaf0d8, fk="enamel", t=.34)
    for s in (1, -1): m.column(.5, 8.4, "enamel", 0xfaf0d8, s * 3.9, 0, 20.0, cap=GOLD); m.lantern(s * 2.95, 5.6, 20.2, .35)
    star(m, 0, 10.0, 19.68, 1.0, .14); m.stairs(8, 2, .16, .7, "paving", 0xe6d2a8, 0, 0, 21.0)
    with m.at(0, 10.9, 13.9, rx=pi / 2 - .75): m.lathe([(2.0, -.3), (2.1, 0), (1.8, .3), (1.5, .32), (1.4, .15), (0, .2)], "gold", GOLD, 28)
    # stepped central tower
    m.lathe([(10.8, 12.2), (10.4, 13.0), (9.6, 13.3), (9.2, 17.8)], "plaster", CR, 48); m.lathe([(9.1, 17.6), (10.2, 17.9), (10.4, 18.3), (9.6, 18.6), (8.5, 18.7)], "enamel", SH, 48)
    for i in range(18):
        with m.at(ry=TAU * i / 18): m.window(1.3, 2.9, 0, 14.0, 9.42, arched=True, frame=0xfaf0d8, glass=0xf2c878, glow=3, sill=False, bars=(1, 0), t=.13)
    m.lathe([(8.5, 18.5), (7.6, 20.5), (6.9, 22.4), (7.4, 23.6), (8.7, 24.1)], "tile", ROOF, 48); m.lathe([(8.4, 23.9), (8.9, 24.2), (8.9, 25.0), (8.4, 25.3), (6.2, 25.3)], "enamel", SH, 48)
    for i in range(18):
        with m.at(ry=TAU * i / 18): m.box(.7, .8, .4, "enamel", 0xfaf0d8, 0, 25.1, 8.55, b=.08)
    with m.at(0, 19.0, 8.25, rx=-.4): m.window(2.6, 3.2, 0, 0, .25, arched=True, frame=GOLD, glass=0xf2c878, glow=3, bars=(1, 1), t=.2)
    m.lathe([(6.2, 25.2), (6.0, 30.0)], "plaster", CR, 40)
    for i in range(8):
        with m.at(ry=TAU * i / 8): m.window(2.0, 2.0, 0, 26.6, 6.08, arched=True, frame=0xfaf0d8, glass=0xf2c878, glow=3, sill=False, bars=(1, 0), t=.14)
    m.lathe([(6.0, 29.8), (6.8, 30.1), (6.9, 30.5), (6.2, 30.8)], "gold", GOLD, 40); m.onion(6.4, 8.6, "tile", ROOF, 44, 0, 30.5, 0, finial=GOLD); m.spike(.42, 6, 0, 38.4, 0)
    for i in range(12):   # sun crown
        with m.at(0, 25.0, 0, ry=TAU * i / 12): m.tube([(0, 0, 8.6), (0, .9, 10.6), (0, 2.6, 12.2), (0, 4.6, 12.9)], lambda t: .34 - .3 * t, "gold", GOLD, 8)

@model(ao=1.0)
def kingtower(m):
    """Side tower of the king's castle: radius 1, 5 high (scaled by the builder)."""
    CR, SH, ROOF = 0xf5dfb8, 0xe2b98a, 0x4a72b0
    m.lathe([(1.22, -.6), (1.18, .15), (1.08, .4), (1.0, 2.6), (.98, 4.8)], "plaster", CR, 28, tiles=8, fine=1.3)
    for y in (2.75, 4.2): m.lathe([(1.0, y - .06), (1.1, y), (1.1, y + .07), (1.0, y + .12)], "enamel", SH, 28)
    for i in range(4):
        with m.at(ry=.4 + i * pi / 2): m.window(.36, .72, 0, 3.2, 1.0, arched=True, frame=0xfaf0d8, glass=0xf2c878, glow=3, bars=(1, 0), t=.04)
    m.lathe([(.98, 4.7), (1.2, 4.9), (1.24, 5.05), (1.1, 5.12)], "gold", GOLD, 28); m.onion(1.18, 1.75, "tile", ROOF, 28, 0, 5.05, 0)

@model(ao=5.0)
def pilavpalace(m):
    SA, WL, DM, CO = 0xe6c890, 0xf6e8c8, 0x2a9a94, 0xd8644a; y = 0.0
    for w, d, h in ((50, 42, 6), (42, 34, 6), (34, 26, 5)):
        m.box(w, h - .3, d, "stone", SA, 0, y, 0, b=.12); m.box(w + .6, .42, d + .6, "enamel", WL, 0, y + h - .46, 0, b=.1); m.box(w + .5, .9, d + .5, "stone", 0xcfae78, 0, y, 0, b=.12)
        for f, r in ((d / 2, 0), (-d / 2, pi)):   # blind arches with coral tiles
            with m.at(0, y, f, ry=r):
                n = int(w / 5.2)
                for i in range(n):
                    x = -w / 2 + (i + .5) * w / n
                    if r == 0 and abs(x) < 6.6: continue
                    m.plate(m.arch(2.7, h - 1.7, pointed=.25), .1, "enamel", CO if i % 2 else DM, x, .95, .06); m.frame([(p[0] + x, p[1] + .95) for p in m.arch(2.7, h - 1.7, pointed=.25)], .2, .24, "enamel", WL, z=.07)
        for f, r in ((w / 2, pi / 2), (-w / 2, -pi / 2)):
            with m.at(f, y, 0, ry=r):
                n = int(d / 5.2)
                for i in range(n): x = -d / 2 + (i + .5) * d / n; m.plate(m.arch(2.7, h - 1.7, pointed=.25), .1, "enamel", CO if i % 2 else DM, x, .95, .06); m.frame([(p[0] + x, p[1] + .95) for p in m.arch(2.7, h - 1.7, pointed=.25)], .2, .24, "enamel", WL, z=.07)
        y += h
    for i in range(30): sh = 17 * (i + 1) / 30; m.box(10, .62, .84, "paving", 0xeedcae, 0, sh - .62, 36.6 - i * .8, b=.05)
    for s in (1, -1):   # stair cheeks
        m.surf(lambda u, v: (s * 5.45, lerp(-.2, 17.0 * v + .9, u if s < 0 else 1 - u), 37.2 - 24 * v), 1, 12, "plaster", 0xe6c890, .8, usize=9); m.tube([(s * 5.05, 1.0 + 17 * k / 8, 37.2 - 24 * k / 8) for k in range(9)], .5, "enamel", WL, 8)
        m.lathe([(1.0, 0), (1.0, 2.2), (1.2, 2.4), (1.2, 2.7)], "stone", SA, 16, s * 5.4, 0, 37.4); m.onion(1.0, 1.6, "tile", DM, 16, s * 5.4, 2.7, 37.4)
        m.plate(m.arch(4, 4.6, pointed=.25), .1, "dark", 0x2a1c20, s * 8, 0, 21.2); m.frame([(p[0] + s * 8, p[1]) for p in m.arch(4, 4.6, pointed=.25)], .3, .4, "enamel", WL, z=21.2)
    t = 17.0
    m.box(30, 7.6, 22, "plaster", WL, 0, t, -1, b=.08); m.box(30.8, .8, 22.8, "stone", SA, 0, t, -1, b=.1); m.box(30.8, .5, 22.8, "enamel", CO, 0, t + 7.5, -1, b=.12)
    for f, r, w, n in ((10, 0, 30, 9), (-12, pi, 30, 9), (0, pi / 2, 22, 6), (0, -pi / 2, 22, 6)):
        with m.at((15 if r > 0 else -15) if n == 6 else 0, t, f if n == 9 else -1, ry=r):
            for i in range(n):
                x = -w / 2 + (i + .5) * w / n
                if r == 0 and i == n // 2: m.door(3.0, 5.2, x, .1, .1, tint=0x9a4a2a, frame=DM, fk="enamel", t=.24); continue
                m.window(1.6, 3.4, x, 2.0, .03, arched=True, frame=DM, glass=0xf2c060, glow=3, bars=(1, 1), t=.14)
            for i in range(int(w / 1.7)): m.plate([(-.55, 0), (.55, 0), (.55, .5), (0, 1.15), (-.55, .5)], .45, "enamel", WL, -w / 2 + (i + .5) * w / int(w / 1.7), 7.95, .25, b=.06)
    m.box(18, 6, 14, "plaster", WL, 0, t + 7.7, -1, b=.08); m.box(18.7, .45, 14.7, "enamel", CO, 0, t + 13.6, -1, b=.1)
    for f, r in ((6, 0), (-8, pi)):
        with m.at(0, t + 8.6, f, ry=r): [m.window(1.5, 3.2, x, .2, .03, arched=True, frame=DM, glass=0xf2c060, glow=3, bars=(1, 1), t=.14) for x in (-3, 0, 3)]
    m.lathe([(8.4, 0), (8.0, .4), (8.0, 2.7), (8.5, 2.9), (8.6, 3.3), (8.0, 3.5)], "plaster", WL, 44, 0, t + 13.9, -1)
    for i in range(16):
        with m.at(0, t + 14.5, -1, ry=TAU * i / 16): m.window(1.1, 1.7, 0, 0, 8.02, arched=True, frame=DM, glass=0xf2c060, glow=3, sill=False, bars=(0, 0), t=.1)
    m.lathe([(8.0, 0), (8.5, 1.3), (8.4, 2.8), (7.4, 4.9), (5.4, 6.7), (3.0, 7.8), (1.6, 8.4)], "tile", DM, 52, 0, t + 17.3, -1)
    for i in range(12): a = TAU * i / 12; m.tube([(sin(a) * r, t + 17.3 + h, -1 + cos(a) * r) for r, h in ((8.0, 0), (8.52, 1.3), (8.42, 2.8), (7.42, 4.9), (5.42, 6.7), (3.0, 7.85), (1.6, 8.4))], .16, "gold", GOLD, 6)
    m.lathe([(1.9, 0), (1.9, .5), (1.2, .8), (1.1, 1.6), (1.6, 1.9), (0, 2.0)], "panel", 0xb8bcc4, 20, 0, t + 25.5, -1)   # listening dish
    with m.at(0, t + 28.2, -1, rz=-.8): m.lathe([(0, -.35), (1.2, -.2), (2.2, .4), (2.8, 1.3), (2.65, 1.35), (2.05, .55), (1.1, 0), (0, -.1)], "panel", 0xd8dce2, 28); m.tube([(0, -.1, 0), (0, 2.0, 0)], .08, "panel", 0x8a929e, 6); m.ball(.25, "light", 0xff6a4a, 0, 2.1, 0, 10, glow=3)
    for x in (10, -10):
        for z in (-9, 7): m.box(6, 5, 6, "plaster", WL, x, t + 7.9, z, b=.08); m.box(6.5, .4, 6.5, "enamel", CO, x, t + 12.7, z, b=.1); m.onion(3.3, 5.0, "tile", DM, 28, x, t + 13.0, z); [m.window(1.3, 2.6, x, t + 9.3, z + 3.02, arched=True, frame=DM, glass=0xf2c060, glow=3, bars=(1, 0)) for _ in (0,)]
    for x, z in ((-15.5, -11.5), (15.5, -11.5), (-15.5, 11.5), (15.5, 11.5), (-6.5, 11.5), (6.5, 11.5)):
        h = 20.0 if abs(x) > 10 else 15.0
        m.lathe([(1.6, 0), (1.55, .8), (1.25, 1.2), (1.15, h * .58), (1.75, h * .62), (1.75, h * .66), (1.1, h * .67), (1.05, h - .8), (1.65, h - .3), (1.65, h), (1.2, h + .1)], "plaster", WL, 20, x, t, z)
        for y in (h * .2, h * .4, h * .8): m.lathe([(1.12, y), (1.3, y + .1), (1.3, y + .3), (1.12, y + .4)], "enamel", DM, 20, x, t, z)
        m.onion(1.5, 3.0, "tile", CO, 20, x, t + h, z)

@model(ao=4.0)
def musclefort(m):
    BR, TR, ST, IC = 0xb8563a, 0xe8d8b8, 0x8a8e98, 0xf2f6fa; 
    m.lathe([(14.2, 0), (13.8, 1.6), (13.2, 2.2), (13.0, 7.0)], "brick", BR, 56, fine=2.4); m.lathe([(14.3, 0), (14.4, 1.0), (13.7, 1.7), (13.2, 1.8)], "stone", ST, 56); m.lathe([(13.0, 6.5), (13.8, 6.9), (13.9, 7.5), (11.0, 7.5), (6, 7.45)], "stone", TR, 56)
    for i in range(22):
        with m.at(ry=TAU * i / 22): m.box(2.0, 1.4, 1.2, "brick", BR, 0, 7.4, 13.1, b=.08); m.box(2.2, .28, 1.4, "stone", TR, 0, 8.72, 13.1, b=.08)
    for i in range(14):
        with m.at(ry=TAU * (i + .5) / 14): m.window(1.5, 2.2, 0, 3.2, 13.12, arched=True, frame=TR, glass=0xffc868, glow=3, bars=(2, 1), t=.16)
    with m.at(0, 0, 13.25): m.door(3.4, 4.8, 0, 0, .15, tint=0x6a4430, frame=TR, t=.3); m.box(5, .3, 2, "stone", ST, 0, 0, .8)
    m.lathe([(8.9, 7.3), (8.6, 8.4), (8.3, 9.0), (6.4, 32.5), (6.3, 34)], "brick", BR, 44, fine=2.8)
    for k, y in enumerate((13.5, 20.5, 27.5)): r = 8.6 - 2.4 * (y - 7) / 27; m.lathe([(r - .05, y), (r + .45, y + .3), (r + .5, y + .8), (r, y + 1.1)], "stone", TR, 44)
    for i in range(6):   # buttress ribs
        a = TAU * i / 6 + .52; m.tube([(sin(a) * r, y, cos(a) * r) for r, y in ((9.2, 7.4), (8.0, 14), (7.4, 21), (6.8, 28), (6.4, 33.5))], lambda t: .7 - .25 * t, "stone", TR, 8)
    for row in range(4):
        for k in range(6):
            wy = 9.9 + row * 6.6; r = 8.6 - 2.4 * (wy + 1 - 7) / 27
            with m.at(ry=TAU * k / 6): m.window(1.5, 2.3, 0, wy, r + .04, arched=True, frame=TR, glass=0xffc868, glow=3, bars=(1, 1), t=.15)
    m.lathe([(6.3, 33.5), (7.0, 34.6), (8.6, 36.2), (9.5, 37.0)], "stone", TR, 44); m.lathe([(9.4, 36.9), (9.4, 41.8)], "brick", BR, 48); m.lathe([(9.3, 41.6), (10.1, 41.9), (10.2, 42.5), (0, 42.5)], "stone", TR, 48, fine=4)
    for i in range(12):
        with m.at(ry=TAU * i / 12): m.box(.5, 1.6, 1.6, "stone", TR, 0, 35.5, 8.4, b=.1); 
        with m.at(ry=TAU * (i + .5) / 12): m.window(2.0, 2.2, 0, 38.4, 9.42, arched=True, frame=TR, glass=0xffc868, glow=3, bars=(1, 1), t=.16)
    for i in range(16):
        with m.at(ry=TAU * i / 16): m.box(1.8, 1.2, 1.1, "brick", BR, 0, 42.4, 9.3, b=.08); m.box(2.0, .26, 1.3, "stone", TR, 0, 43.5, 9.3, b=.08)

@model(ao=4.0)
def korrinspire(m):
    """A carved needle: a coiled vine of stone up the shaft, a gourd-shaped house on a saucer of clouds and tiles."""
    SA, CV, WL, RF, CO = 0xe4cd9c, 0xcfae74, 0xf6ebd2, 0x3f7fb8, 0xd8644a
    m.lathe([(9.4, 0), (9.2, 1.2), (8.0, 1.8), (7.6, 3.6), (6.2, 4.4), (5.9, 7.2), (4.6, 8.2), (3.3, 9.2)], "stone", CV, 28)
    for i in range(8):
        with m.at(ry=TAU * i / 8): m.box(1.5, 5.2, 1.2, "stone", SA, 0, 0, 7.4, taper=.25, b=.15); m.ball(.75, "stone", CV, 0, 5.5, 7.2, 10)
    ring = [(3.0, 0), (3.45, .25), (3.5, .75), (3.05, 1.0)]
    m.lathe([(3.0, 8.5), (2.75, 398)], "stone", SA, 14, fine=26)
    for k in range(48): m.lathe([(r, 11.6 + k * 8 + y) for r, y in ring], "stone", CV if k % 5 else CO, 14)
    n = 380; m.tube([(sin(k * .33) * 3.0, 10 + k * 386 / n, cos(k * .33) * 3.0) for k in range(n)], .38, "stone", CV, 5)
    T = 400.0
    m.lathe([(2.9, T - 6), (3.2, T - 3), (4.6, T - .5), (8.5, T + 1.4), (13.0, T + 3.0), (15.4, T + 4.3)], "stone", SA, 48)
    for i in range(12): a = TAU * i / 12; m.tube([(sin(a) * r, y, cos(a) * r) for r, y in ((3.0, T - 5.5), (4.8, T - .8), (8.7, T + 1.1), (13.2, T + 2.7), (15.2, T + 4.0))], lambda t: .5 - .15 * t, "stone", CV, 8)
    m.lathe([(15.2, T + 4.2), (16.0, T + 4.4), (16.1, T + 4.9), (15.4, T + 5.1)], "enamel", CO, 60); m.lathe([(15.1, T + 5.0), (15.1, T + 7.2)], "plaster", WL, 60)
    for i in range(18):
        with m.at(ry=TAU * i / 18): m.window(2.7, 1.5, 0, T + 5.35, 15.02, frame=CV, glass=0xffcf80, glow=3, bars=(2, 0), sill=False, t=.13)
        with m.at(ry=TAU * (i + .5) / 18): m.box(.5, 2.1, .5, "enamel", CO, 0, T + 5.05, 15.1, b=.08)
    m.lathe([(15.3, T + 7.0), (16.9, T + 6.9), (17.1, T + 7.2), (14.0, T + 8.2), (9.0, T + 9.4), (5.0, T + 10.6), (3.4, T + 11.6)], "tile", RF, 60)
    for i in range(12): a = TAU * i / 12; m.tube([(sin(a) * r, y, cos(a) * r) for r, y in ((17.1, T + 7.3), (14.0, T + 8.3), (9.0, T + 9.5), (5.0, T + 10.7), (3.4, T + 11.7))], .18, "gold", GOLD, 6)
    m.lathe([(3.4, T + 11.4), (3.9, T + 12.2), (3.6, T + 13.6), (2.2, T + 14.6), (1.6, T + 15.3), (1.9, T + 16.2), (1.5, T + 17.0), (0, T + 17.6)], "plaster", WL, 28); m.lathe([(1.75, T + 14.9), (2.0, T + 15.1), (1.7, T + 15.4)], "gold", GOLD, 28); m.spike(.25, 2.0, 0, T + 17.4, 0)

@model(ao=2.0)
def namekdome(m):
    """A great pale sea shell the family moved into: overlapping bands, a curled crest, round sea-glass windows."""
    SH, LIP, GL, MOSS = 0xeaf3ec, 0x8fc7b4, 0x3c8fa8, 0xd8a860; SZ = 1.35
    with m.at(k=(1, 1, SZ)):
        m.lathe([(3.86, 0), (3.84, .22), (3.62, .34)], "enamel", LIP, 40); m.dome(3.6, 3.24, "shell", SH, 40, tiles=6)
        for i, a in enumerate((.72, 1.45, 2.2, -.72, -1.45, -2.2)): m.pane(3.6, 3.24, a, .17, .28, .56, frame=LIP, glass=GL, t=.10, rnd=2, glow=3)
        m.pane(3.6, 3.24, pi, .2, .3, .62, frame=LIP, glass=GL, t=.1, rnd=2, glow=3); m.pane(3.6, 3.24, 0, .17, .86, 1.12, frame=LIP, glass=GL, t=.1, rnd=2, glow=3)
    for z in (-3.6, -2.4, -1.1, .3, 1.7, 3.0):   # shell bands lie over the back like roof slates
        k = math.sqrt(max(1 - (z / 4.86) ** 2, 0)); m.tube([(cos(pi * q / 18) * 3.66 * k, sin(pi * q / 18) * 3.30 * k + .02, z - .5 * sin(pi * q / 18)) for q in range(19)], lambda t: .10 + .07 * sin(pi * t), "enamel", LIP, 8)
    for s in (1, -1):   # horns that curl like a snail's
        m.lathe([(.50, 0), (.52, .15), (.40, .3)], "enamel", LIP, 14, s * 1.15, 2.78, .9); m.tube([(s * 1.15, 2.8, .9), (s * 1.6, 3.9, .75), (s * 2.25, 4.8, .35), (s * 2.6, 5.3, -.3), (s * 2.45, 5.35, -.85), (s * 2.2, 5.05, -.95)], lambda t: .40 - .30 * t, "shell", SH, 12)
        for q in (.3, .55): m.hoop(.38 - q * .2, .05, "enamel", MOSS, s * (1.15 + q * 1.1), 2.8 + q * 3.2, .9 - q * .5, 14, 6)
    with m.at(0, 0, 4.78, rx=-.16):
        o = [(.72 * cos(TAU * i / 24), 1.05 + 1.05 * sin(TAU * i / 24)) for i in range(24)]; m.plate(o, .5, "enamel", 0x3f7f86, z=.12); m.tube([(x * 1.12, (y - 1.05) * 1.1 + 1.05, .08) for x, y in o], .15, "enamel", LIP, 8, closed=True)
        m.plate([(.3 * cos(TAU * i / 14), 1.5 + .3 * sin(TAU * i / 14)) for i in range(14)], .1, "glass", 0xbfe8d8, z=.17, glow=4); m.ball(.08, "gold", GOLD, .42, .95, .17, 8)
    m.box(1.9, .16, 1.0, "stone", 0xcfd8c8, 0, 0, 5.3); 
    for x, z, r in ((3.2, 3.2, .34), (-3.4, 2.7, .42), (3.9, -1.5, .4), (-3.7, -2.4, .34)): m.rock(r, 0xb8c8b8, x, .08, z, seg=9); m.bush(r * .8, x + .35, 0, z + .3, 0x4fae8a)

@model(ao=4.0)
def tyrantship(m):
    """A cruel iron lotus: plum hull, ivory petals round the rim, a violet light ring and one great eye."""
    HU, H2, IV, GO, VI = 0x54406a, 0x3a2c4c, 0xe8dcc8, 0xd8a040, 0xc060ff; R, K, CY = 14.0, .34, 5.5; hy = lambda r: CY + R * K * math.sqrt(max(1 - (r / R) ** 2, 0))
    m.lathe([(10.4, -.5), (11.0, .6), (12.2, 3.1)], "panel", H2, 60); m.lathe([(R * cos(a), CY + R * K * sin(a)) for a in (lerp(-.62, 1.5707, i / 16) for i in range(17))], "panel", HU, 72, tiles=20)
    m.lathe([(13.85, 5.2), (14.3, 5.35), (14.35, 5.95), (13.85, 6.15)], "gold", GO, 72); m.lathe([(11.4, 1.3), (11.75, 1.45), (12.0, 2.3), (11.8, 2.4)], "light", VI, 60, glow=2)
    for i in range(18):   # petals
        with m.at(ry=TAU * (i + .5) / 18):
            m.surf(lambda u, v: ((u - .5) * 3.7 * sin(pi * min(1, v * .86 + .14)) ** .7, 4.9 - 4.4 * v + .5 * v * v, 13.75 + 1.1 * sin(v * 2.6) - 1.5 * v * v - .7 * abs(u * 2 - 1) ** 2), 6, 7, "enamel", IV, .22)
            m.tube([(0, 4.9 - 4.4 * v + .5 * v * v, 13.98 + 1.1 * sin(v * 2.6) - 1.5 * v * v) for v in (0, .2, .4, .6, .8)], lambda t: .14 - .08 * t, "gold", GO, 6)
    for i in range(12):   # spines on the upper hull
        a = TAU * i / 12; m.tube([(sin(a) * r, hy(r) + .05, cos(a) * r) for r in (13.4, 11.5, 9.0, 6.6)], lambda t: .30 - .1 * t, "enamel", H2, 8); b = a + TAU / 24
        if i not in (0, 11): m.lathe([(.95, -.2), (.95, .15), (.75, .35), (0, .5)], "light" if i % 2 else "gold", VI if i % 2 else GO, 16, sin(b) * 11.2, hy(11.2), cos(b) * 11.2, glow=2)
    with m.at(0, hy(10.8) - .1, 10.8, rx=.65): m.lathe([(2.6, -.6), (2.6, .1), (2.2, .45), (1.8, .5)], "gold", GO, 32); m.dome(1.95, 1.0, "light", VI, 28, 0, .25, 0, glow=1); m.ball(.7, "dark", 0x180c24, 0, 1.0, 0, 16, (.35, .5, 1.6))
    t = hy(0); m.lathe([(5.4, t - .5), (5.2, t + .2), (4.4, t + .45), (3.7, t + .4)], "enamel", H2, 48); m.lathe([(4.6, t + .4), (4.75, t + .55), (4.4, t + .7)], "gold", GO, 48); m.lathe([(3.8, t + .3), (0, t + .3)], "dark", 0x180c24, 40)
    for i in range(6):
        with m.at(0, t + .3, 0, ry=TAU * i / 6): m.tube([(0, 0, 5.0), (0, 1.3, 5.5), (0, 2.6, 5.1), (0, 3.5, 4.0)], lambda q: .42 - .38 * q, "enamel", IV, 8)

@model(ao=4.0)
def heetersship(m):
    """A trader's barge shaped like a whale: ribbed belly, a bright glass back, a tall tail tower."""
    HU, H2, BR, RED = 0xb9b4dc, 0x7a78b8, 0xd8a048, 0xc8402c
    def hull(rx, ry, rz, y, a0, a1, kind, tint, seg=56, glow=0):
        with m.at(0, y, 0, k=(rx, ry, rz)): 
            n0 = len(m.v); m.lathe([(cos(a), sin(a)) for a in (lerp(a0, a1, i / 12) for i in range(13))], kind, tint, seg, tiles=16, fine=9, glow=glow)
    hull(18.2, 5.0, 7.7, 5.4, -1.2, .52, "panel", HU); hull(12.9, 3.5, 6.35, 7.4, .02, 1.5707, "glass", 0x3fa0a0, glow=2)
    with m.at(0, 0, 0, k=(1, 1, .43)): m.lathe([(18.2, 5.1), (18.75, 5.3), (18.8, 6.0), (18.1, 6.2)], "gold", BR, 64)
    with m.at(-1, 0, 0, k=(1, 1, .5)): m.lathe([(12.7, 7.3), (13.3, 7.5), (13.3, 7.9), (12.7, 8.0)], "enamel", H2, 60)
    for x in (-10, -6.7, -3.4, 0, 3.4, 6.7, 10): k = math.sqrt(1 - (x / 12.9) ** 2); m.tube([(x, 7.4 + sin(pi * q / 16) * 3.56 * k, cos(pi * q / 16) * 6.45 * k) for q in range(17)], .16, "enamel", H2, 6)
    m.tube([(12.9 * cos(pi * q / 20), 7.4 + 3.58 * sin(pi * q / 20), 0) for q in range(21)], .2, "enamel", H2, 6)
    for i in range(9):   # belly pleats
        x = -14 + i * 3.5; k = math.sqrt(1 - (x / 18.4) ** 2); m.tube([(x * (1 - .1 * abs(cos(q))), 5.4 + 5.05 * k * sin(q), 7.75 * k * cos(q)) for q in (lerp(-pi + .1, -.1, j / 14) for j in range(15))], .22, "enamel", H2, 6)
    for s in (1, -1):
        for x in (-12.5, 12.0 - 3.5, -8.5, 4.5, -4.5): k = math.sqrt(1 - (x / 18.2) ** 2); m.ball(.62, "glass", 0xffd27a, x, 5.0, s * 7.55 * k, 14, (1, 1, .45), glow=4); m.tube([(x + .72 * cos(TAU * q / 16), 5.0 + .72 * sin(TAU * q / 16), s * (7.6 * k + .05)) for q in range(16)], .13, "gold", BR, 6, closed=True)
        for x in (-11, 11): m.ball(2.6, "enamel", H2, x, 3.0, s * 6.6, 24, (2.0, .85, .85)); sx = 1 if x > 0 else -1; m.tube([(x + 4.6 * sx, 3.0 + 1.35 * sin(TAU * q / 20), s * 6.6 + 1.35 * cos(TAU * q / 20)) for q in range(20)], .32, "gold", BR, 8, closed=True); m.ball(1.2, "light", 0x7ae0ff, x + 4.55 * sx, 3.0, s * 6.6, 14, (.3, 1, 1), glow=2)
    X = 14.5; m.lathe([(4.6, 5), (3.8, 7), (3.4, 10), (3.05, 14), (2.9, 16.2)], "panel", HU, 36, X, 0, 0)
    for y in (12.0, 15.6): m.lathe([(3.1, y), (3.45, y + .15), (3.45, y + .5), (3.0, y + .7)], "gold", BR, 36, X, 0, 0)
    m.lathe([(2.9, 16.2), (3.0, 16.5), (3.0, 17.6), (2.8, 17.9)], "glass", 0x3fa0a0, 36, X, 0, 0, glow=2); m.lathe([(3.4, 17.8), (3.5, 18.1), (2.6, 19.2), (1.0, 20.0), (0, 20.2)], "enamel", H2, 36, X, 0, 0); m.spike(.25, 2.2, X, 20.0, 0)
    for i in range(8):
        with m.at(X, 16.2, 0, ry=TAU * i / 8): m.box(.25, 1.7, .25, "enamel", H2, 0, 0, 2.95)
    for s in (1, -1): m.surf(lambda u, v: (X + 2.4 + 7.5 * v, 10.6 + 2.8 * v * v, s * (.4 + 4.6 * v + 1.5 * (u - .5) * (1 - v * .6)) + 1.4 * (u - .5) if s > 0 else s * (.4 + 4.6 * v + 1.5 * (.5 - u) * (1 - v * .6)) + 1.4 * (u - .5)), 4, 7, "enamel", H2, .35)
    with m.at(X, 0, 3.42): m.plate([(-1.75, 7.6), (1.75, 7.6), (1.95, 11.0), (0, 12.0), (-1.95, 11.0)], .3, "gold", BR, z=.12, b=.08); m.plate([(-1.45, 7.9), (1.45, 7.9), (1.6, 10.85), (0, 11.65), (-1.6, 10.85)], .2, "enamel", 0xf6f0e4, z=.2, b=.04); [m.box(.52, 2.4, .12, "enamel", RED, x, 8.3, .22) for x in (-.75, .75)]; m.box(1.5, .5, .12, "enamel", RED, 0, 9.3, .22)
    with m.at(0, 0, 7.1): m.box(4.2, 4.2, 1.0, "enamel", H2, 0, .2, -.2, b=.25); m.plate(m.arch(2.7, 3.5), .1, "dark", 0x241c34, 0, .4, .36); m.frame([(p[0], p[1] + .4) for p in m.arch(2.7, 3.5)], .2, .26, "gold", BR, z=.36)
    m.surf(lambda u, v: ((u - .5) * 2.8, .95 - 1.0 * (1 - v), 7.2 + 2.9 * (1 - v)), 2, 4, "panel", 0x9a98b4, .2)

@model(ao=1.6)
def capsuleship(m):
    """A pot-bellied little rocket: ivory shell, coral fins, one round door."""
    IV, CO, SEA, G = 0xf4ead0, 0xe0583c, 0x2fa3a8, 3.6
    m.lathe([(1.5, G - 2.9), (2.3, G - 2.2), (2.85, G - 1.1), (3.0, 3.6), (2.8, G + 1.2), (2.2, G + 2.2), (1.2, G + 3.0), (.5, G + 3.4), (0, G + 3.5)], "enamel", IV, 44, fine=1.0)
    for y, r in ((3.2, 3.0), (3.9, 3.0)): m.lathe([(r - .06, y - .12), (r + .14, y - .06), (r + .14, y + .06), (r - .06, y + .12)], "enamel", CO, 44)
    m.lathe([(2.2, G + 2.08), (2.36, G + 2.12), (2.3, G + 2.24), (1.34, G + 3.08), (.62, G + 3.52), (0, G + 3.66)], "enamel", CO, 40); m.spike(.13, 1.3, 0, G + 3.5, 0)
    m.lathe([(1.0, .35), (1.45, .5), (1.6, .95), (1.3, 1.1)], "panel", 0x7a808c, 28); m.lathe([(0, .55), (1.05, .5)], "dark", 0x241c20, 24)
    for i in range(6): m.pane(3.0, 2.7, TAU * i / 6 + .52, .17, .28, .58, 0, G, 0, frame=CO if i % 2 else SEA, glass=0x58b8c8, glow=3, t=.09, rnd=2)
    for i in range(4):   # legs on the old spots
        a = pi / 2 - (TAU * i / 4 + .4); m.tube([(sin(a) * r, y, cos(a) * r) for r, y in ((2.6, 2.7), (3.0, 1.9), (3.05, 1.0), (2.95, .2))], lambda t: .3 - .1 * t, "enamel", CO, 10); m.lathe([(.55, 0), (.5, .14), (.2, .26)], "panel", 0x7a808c, 14, sin(a) * 2.95, 0, cos(a) * 2.95)
    with m.at(0, 0, 0): m.pane(3.0, 2.7, 0, .30, -.42, .22, 0, G, 0, frame=CO, glass=IV, kind="enamel", t=.12, rnd=2.4, glow=0, out=1.055); m.pane(3.0, 2.7, 0, .13, -.12, .12, 0, G, 0, frame=SEA, glass=0x58b8c8, t=.07, rnd=2, out=1.07, glow=3)
    for i in range(4): m.box(1.0, .09, .22, "panel", 0x9aa0ac, 0, .35 + i * .5, 3.75 - i * .28)
    for s in (1, -1): m.tube([(s * .55, .05, 3.95), (s * .55, 2.35, 2.75)], .06, "panel", 0x7a808c, 6)

@model(ao=2.0)
def farmhouse(m):
    ST, WL, OAK, RF, BARN = 0xb0a48e, 0xf2e2b8, 0x7a4c2c, 0xc2502e, 0xb0402e
    m.box(7.3, .7, 5.3, "stone", ST, 0, 0, 0, b=.1); m.box(7, 2.5, 5, "plaster", WL, 0, .6, 0, b=.05); corner_posts(m, 7, 5, 3.0, 0, 0, 0, .32)
    for z, r in ((2.5, 0), (-2.5, pi)):
        with m.at(0, 0, z, ry=r): m.box(7, .26, .16, "timber", OAK, 0, 2.6, .02); [m.box(.24, 2.2, .14, "timber", OAK, x, .7, .02) for x in (-1.2, 1.2)]
    with m.at(0, 3.15, 0, ry=pi / 2): m.gable(5, 7, 2.6, "tile", RF, over=.7, thick=.26, curve=.35, flick=.1, wall=("plank", 0xc89a5c), trim=OAK, cap=0x8a3420, sway=.14)
    m.door(1.2, 2.1, 0, .05, 2.52, tint=0x3f7a6a, frame=OAK, fk="timber", light=True, t=.13); m.box(1.8, .16, .8, "stone", ST, 0, 0, 3.0)
    for x in (-2.35, 2.35): m.window(1.15, 1.1, x, 1.15, 2.52, frame=0xf6eed8, shutters=0x3f7a6a, box=0xf0c040)
    for s in (1, -1):
        with m.at(s * 3.5, 1.2, 0, ry=s * pi / 2): m.window(1.1, 1.1, -1.0, 0, .02, frame=0xf6eed8); m.window(1.1, 1.1, 1.0, 0, .02, frame=0xf6eed8); m.window(.8, .8, 0, 2.5, .05, arched=True, frame=0xf6eed8, sill=False) 
    m.box(.8, 2.2, .8, "brick", 0xc07a58, -2.0, 3.9, -.9); m.box(1.0, .18, 1.0, "stone", ST, -2.0, 6.05, -.9); m.lathe([(.2, 0), (.16, .4)], "enamel", RF, 10, -2.0, 6.2, -.9)
    # the little barn
    m.box(3, 1.9, 2.4, "plank", BARN, 6, 0, -1, b=.05); corner_posts(m, 3, 2.4, 1.9, 6, 0, -1, .2, "enamel", 0xf6eed8); m.gable(3, 2.4, 1.2, "thatch", 0xd0a050, 6, 1.95, -1, over=.4, thick=.3, curve=.2, wall=("plank", BARN), trim=0xf6eed8, cap=0xa87a38)
    with m.at(6, 0, .22): m.box(1.5, 1.6, .08, "plank", 0x8a3024, 0, 0, 0); [m.tube([(-.7 * s, .1, .08), (.7 * s, 1.5, .08)], .06, "enamel", 0xf6eed8, 6) for s in (1, -1)]; m.frame([(-.78, 0), (.78, 0), (.78, 1.66), (-.78, 1.66)], .07, .09, "enamel", 0xf6eed8, z=.05)
    # hay cart where the old truck stood
    m.box(2.3, .16, 1.4, "plank", 0xa8743c, -6, .72, 3); 
    for z in (2.32, 3.68): m.box(2.4, .5, .1, "plank", 0xb8834a, -6, .85, z)
    m.box(.1, .5, 1.4, "plank", 0xb8834a, -7.15, .85, 3)
    for x, z in ((-6.5, 2.7), (-5.6, 3.3), (-6.2, 3.3), (-5.5, 2.7)): m.ball(.52, "thatch", 0xe0b454, x, 1.12, z, 12, (1.1, .75, 1), lump=.12)
    for z in (2.15, 3.85): 
        with m.at(-6, .55, z, rx=pi / 2): m.hoop(.5, .08, "timber", OAK, 0, 0, 0, 20, 6); [m.tube([(sin(q) * .48, 0, cos(q) * .48), (-sin(q) * .48, 0, -cos(q) * .48)], .035, "timber", OAK, 5) for q in (0, pi / 3, 2 * pi / 3)]
    for z in (2.6, 3.4): m.tube([(-4.9, .75, z), (-4.0, .45, z)], .05, "timber", OAK, 6)

@model(ao=1.6)
def kingkaihouse(m):
    """A teapot of a house: round cream belly, a red scalloped lid with a knob, a spout for a chimney."""
    WL, RF, OAK = 0xf0e0c0, 0xd0402c, 0x7a4c2c
    m.lathe([(4.45, 0), (4.4, .4), (4.1, .55), (3.7, .56)], "stone", 0xb8ae9a, 40); m.lathe([(4.0 * cos(a), 4.0 * sin(a)) for a in (.1, .3, .5, .7, .86)], "plaster", WL, 44)
    m.lathe([(2.55, 2.95), (3.35, 2.75), (3.5, 2.95), (3.0, 3.35), (2.1, 3.95), (1.1, 4.45), (.7, 4.6)], "tile", RF, 40); m.lathe([(.75, 4.5), (.95, 4.65), (.7, 4.85), (.45, 4.9)], "gold", GOLD, 24); m.ball(.62, "enamel", RF, 0, 5.3, 0, 16)
    for i in range(8): a = TAU * i / 8 + .39; m.tube([(sin(a) * r, y, cos(a) * r) for r, y in ((3.5, 3.0), (3.0, 3.42), (2.1, 4.02), (1.1, 4.5))], .07, "gold", GOLD, 6)
    for a in (.95, -.95, 1.9, -1.9, pi): m.pane(4, 4, a, .17, .24, .56, frame=OAK, glass=0xffd890, glow=3, bars=1, rnd=2, t=.1)
    m.box(1.9, 2.25, 1.4, "plaster", WL, 0, 0, 3.5, b=.1); m.gable(1.9, 1.5, .8, "tile", RF, 0, 2.3, 3.55, over=.35, thick=.18, wall=("plaster", WL), trim=OAK, cap=GOLD, nu=4, nv=5); m.door(1.35, 2.05, 0, .02, 4.2, tint=0x3f7a8a, frame=OAK, fk="timber", light=True, t=.11); m.lantern(-1.15, 1.8, 4.0, .13); m.lantern(1.15, 1.8, 4.0, .13)
    m.tube([(-3.2, 1.7, -1.2), (-4.2, 2.3, -1.5), (-4.6, 3.2, -1.7), (-4.7, 4.3, -1.75)], lambda t: .5 - .18 * t, "enamel", WL, 12); m.hoop(.34, .09, "gold", GOLD, -4.7, 4.3, -1.75, 16, 6)
    m.box(1.6, .15, .8, "stone", 0xb8ae9a, 0, 0, 4.8)

@model(ao=5.0)
def beeruscastle(m):
    ST, WL, RF, ROSE = 0xb9a6cc, 0x7a52a8, 0x2f9c94, 0xe07a9a; O = pi / 8
    def octo(prof, kind, tint, y=0, **k):
        with m.at(ry=O): m.lathe([(r / cos(O), h) for r, h in prof], kind, tint, 8, 0, y, 0, flat=True, **k)
    for w, y in ((30, 0), (24, 2)):
        m.box(w, 1.75, w, "stone", ST, 0, y, 0, b=.12); m.box(w + .3, .36, w + .3, "paving", 0xe0d0e4, 0, y + 1.64, 0, b=.1)
        for sx in (1, -1):
            for sz in (1, -1): x, z = sx * (w / 2 - 1), sz * (w / 2 - 1); m.lathe([(.7, 0), (.6, .4), (.35, .6), (.35, 1.3), (.8, 1.6), (.8, 1.8)], "gold", GOLD, 12, x, y + 2, z); m.ball(.62, "light", 0xffb0d0, x, y + 4.2, z, 12, glow=1)
    for k in range(4): m.box(8, .5, .94, "paving", 0xe0d0e4, 0, .5 * k, 15.0 + (3 - k) * .9 + .45, b=.05); m.box(6, .5, .84, "paving", 0xe0d0e4, 0, 2 + .5 * k, 12.0 + (3 - k) * .8 + .4, b=.05)
    y = 4.0
    for i, (r, h) in enumerate(((9.0, 9.0), (7.5, 8.0), (6.0, 7.5), (4.6, 7.0), (3.2, 6.0))):
        ap = cos(O)
        octo([(r * ap + .5, 0), (r * ap + .5, .35), (r * ap + .1, .8), (r * ap * .96, h - 1.4), (r * ap * .96, h)], "plaster", WL, y, tiles=8); octo([(r * ap + .55, -.02), (r * ap + .6, .3), (r * ap + .25, .5)], "gold", GOLD, y)
        for k in range(8):
            with m.at(0, y, 0, ry=TAU * k / 8):
                f = r * ap * .975
                if i == 0 and k == 0: m.door(3.3, 5.2, 0, 0, f + .35, tint=0x8a3a5a, frame=GOLD, fk="gold", t=.26); m.plate([(-1.0, 5.9), (0, 5.4), (1.0, 5.9), (.8, 7.0), (0, 6.6), (-.8, 7.0)], .2, "gold", GOLD, z=f + .3)
                else: m.window(r * .30, h * .42, 0, h * .32, f + .02, arched=True, frame=GOLD, glass=0xffa8c0, glow=3, bars=(1, 1), sill=True, t=.13)
            with m.at(0, y, 0, ry=TAU * (k + .5) / 8): m.lathe([(.38, 0), (.32, h - 1)], "enamel", 0xe8d4ee, 8, 0, .3, r * .97, flat=False)
        y += h; e = r * 1.5
        for k in range(8):   # swept roof, eight leaves with raised tips
            a0 = TAU * k / 8 + O; a1 = a0 + TAU / 8; ti = r * .72 if i < 4 else .5; hh = 2.6 if i < 4 else 4.6
            def rf(u, v): 
                e2 = lerp(e, ti, v); p = V((sin(a0) * (1 - u) + sin(a1) * u, 0, cos(a0) * (1 - u) + cos(a1) * u)) * e2; return (p.x, y - .7 + hh * (.45 * v + .55 * v * v) + 1.1 * abs(2 * u - 1) ** 3 * (1 - v) ** 2, p.z)
            m.surf(rf, 6, 6, "tile", RF, .22, under=("enamel", ROSE)); m.tube([V(rf(0, q / 6)) + V((0, .08, 0)) for q in range(7)], lambda t: .2 - .06 * t, "gold", GOLD, 6)
            p = V(rf(0, 0)); o = V((p.x, 0, p.z)).normalized(); m.tube([p, p + o * .5 + V((0, .3, 0)), p + o * .75 + V((0, 1.0, 0)), p + o * .5 + V((0, 1.5, 0))], lambda t: .22 - .19 * t, "gold", GOLD, 7)
        y += .5
    m.lathe([(.7, 0), (.5, .8), (.35, 3.6)], "gold", GOLD, 14, 0, y + 3.0, 0); m.ball(1.5, "light", 0xffd890, 0, y + 7.6, 0, 24, glow=1); m.hoop(2.2, .15, "gold", GOLD, 0, y + 7.6, 0, 40)
    with m.at(0, y + 7.6, 0, rx=pi / 2): m.hoop(1.95, .11, "gold", GOLD, 0, 0, 0, 36)
    m.spike(.25, 2.2, 0, y + 9.4, 0)

@model(ao=4.0)
def zenopalace(m):
    WL, NAVY, AQ = 0xfaf3e6, 0x34408c, 0xe88aa8; y = 0.0
    for i, (w, h, d) in enumerate(((40.0, 7.0, 14.0), (28.0, 7.0, 12.0), (20.0, 7.0, 10.0))):
        m.box(w, h, d, "plaster", WL, 0, y, 0, b=.08); m.box(w + 1.0, .7, d + 1.0, "enamel", 0xe8dcc8, 0, y, 0, b=.12); m.box(w + .7, .45, d + .7, "gold", GOLD, 0, y + h - .55, 0, b=.08)
        for f, r in ((d / 2, 0), (-d / 2, pi)):
            with m.at(0, y, f, ry=r):
                n = int(w / 3.3)
                for k in range(n + 1): m.box(.5, h - 1.1, .4, "enamel", 0xe8dcc8, -w / 2 + k * w / n, .6, .06, b=.08)
                for k in range(n):
                    x = -w / 2 + (k + .5) * w / n
                    if abs(x) > 3.4 or i: m.window(1.7, 3.6, x, 1.6, .02, arched=True, frame=GOLD, glass=0xffc878, glow=3, bars=(1, 1), t=.13)
        for s in (1, -1):
            with m.at(s * w / 2, y, 0, ry=s * pi / 2): [m.window(1.7, 3.6, x, 1.6, .02, arched=True, frame=GOLD, glass=0xffc878, glow=3, bars=(1, 1), t=.13) for x in (-3, 0, 3)]
        if i < 2: m.hip(w + 3.6, d + 3.6, 1.9, "tile", NAVY, 0, y + h - .2, 0, up=.6, ridge=w - 8, cap=GOLD, thick=.26, curve=.4, horns=.6)
        y += h
    m.door(5.0, 5.0, 0, 0, 7.05, arched=False, tint=0xb86a3a, frame=GOLD, fk="gold", t=.25); m.gable(6.4, 2.4, 1.7, "tile", NAVY, 0, 5.3, 7.9, over=.6, thick=.24, wall=("plaster", WL), trim=GOLD, cap=GOLD)
    for s in (1, -1): m.column(.38, 5.4, "enamel", AQ, s * 3.1, 0, 8.7, cap=GOLD)
    m.stairs(8, 2, .16, .7, "paving", 0xeadfca, 0, 0, 10.6)
    m.hip(37.5, 20, 7.0, "tile", NAVY, 0, y - .1, 0, up=2.4, ridge=17, cap=GOLD, thick=.6, curve=.6, horns=2.6, under=("enamel", WL), nu=16, nv=10)
    for s in (1, -1): m.tube([(s * 9.2, y + 6.6, 0), (s * 10.6, y + 7.6, 0), (s * 11.2, y + 9.2, 0), (s * 10.6, y + 10.6, 0), (s * 9.7, y + 10.7, 0)], lambda t: .75 - .5 * t, "gold", GOLD, 12)
    m.lathe([(1.5, 0), (1.2, .8), (1.5, 1.2), (.9, 1.6)], "gold", GOLD, 20, 0, y + 6.7, 0); m.ball(1.3, "light", 0xffe6a8, 0, y + 9.4, 0, 18, glow=1)
    with m.at(0, y + 9.4, 0, rx=pi / 2): m.hoop(1.8, .16, "gold", GOLD, 0, 0, 0, 32)

@model(ao=3.0)
def htcpalace(m):
    WL, OR, AQ, TI = 0xfaf5ea, 0xe07a3a, 0x4fbcc8, 0xe8ecee
    m.box(54, .42, 11, "paving", TI, 0, 0, 0, b=.06); m.box(16, .42, 4, "paving", TI, 0, 0, 7.5, b=.06)
    for k in range(3):
        with m.at(0, 0, 5.6 + k * 1.3, k=(1, 1, .45)): m.lathe([(8 - k * .2, 0), (8 - k * .2, .34 - k * .13), (7.9 - k * .2, .4 - k * .13), (0, .4 - k * .13)], "paving", 0xd4e4ea if k % 2 else TI, 44, fine=5)
    for s in (1, -1):
        w = s * 11.5; m.box(13, 4.9, 7, "plaster", WL, w, .4, -.5, b=.06); m.box(13.3, .6, 7.3, "enamel", 0xd8dce0, w, .4, -.5, b=.1); m.box(13.8, .4, 7.9, "gold", GOLD, w, 5.05, -.5, b=.08)
        m.surf(lambda u, v: (w - 6.8 + 13.6 * u, 5.4 + sin(pi * v) * 2.15, -.5 + cos(pi * v) * 3.9), 6, 14, "tile", OR, .2)
        for e in (-6.8, -3.4, 0, 3.4, 6.8): m.tube([(w + e, 5.4 + sin(pi * k / 12) * 2.22, -.5 + cos(pi * k / 12) * 3.98) for k in range(13)], .16, "gold", GOLD, 6)
        for e, r in ((6.62, pi / 2), (-6.62, -pi / 2)):
            with m.at(w + e, 5.3, -.5, ry=r): m.plate([(3.75 * cos(pi * k / 12), 2.05 * sin(pi * k / 12)) for k in range(13)], .2, "plaster", WL, z=.08)
        for f, r in ((3.0, 0), (-4.0, pi)):
            with m.at(w, 0, f, ry=r):
                for x in (-4.2, 0, 4.2): o = [(x + 1.35 * cos(TAU * k / 24), 3.0 + .85 * sin(TAU * k / 24)) for k in range(24)]; m.plate(o, .06, "glass", 0x9ad8f0, z=.05, glow=2); m.tube([(a, b, .05) for a, b in o], .15, "gold", GOLD, 8, closed=True); m.box(.09, 1.6, .08, "enamel", WL, x, 2.2, .07)
                for x in (-6.2, -2.1, 2.1, 6.2): m.box(.55, 4.5, .4, "enamel", 0xe4e6e8, x, .5, .05, b=.08)
    Z = -.8; m.lathe([(5.4, .4), (5.3, .9), (5.0, 1.0), (5.0, 7.0)], "plaster", WL, 44, 0, 0, Z)
    for k in range(6): a = -1.05 + k / 5 * 2.1; m.column(.36, 6.6, "enamel", 0xf4f4f0, sin(a) * 5.6, .4, Z + cos(a) * 5.6, cap=GOLD)
    m.lathe([(5.0, 6.8), (6.2, 7.0), (6.5, 7.35), (6.3, 7.7), (5.9, 7.75)], "enamel", AQ, 48, 0, 0, Z); m.dome(6.0, 4.35, "gold", GOLD, 52, 0, 7.6, Z)
    for k in range(16): m.meridian(6.0, 4.35, TAU * k / 16, .05, 1.35, .13, "enamel", WL, 0, 7.6, Z, n=8, seg=6)
    m.lathe([(1.7, 11.75), (1.8, 12.0), (1.4, 12.2)], "enamel", AQ, 24, 0, 0, Z); m.onion(1.25, 3.0, "gold", GOLD, 24, 0, 12.1, Z)
    m.door(3.0, 4.2, 0, .4, 4.2, tint=0x3f7a9a, frame=GOLD, fk="gold", t=.22)
    with m.at(0, 9.1, 4.35, rx=-.35): m.plate([(1.35 * cos(TAU * k / 28), 1.35 * sin(TAU * k / 28)) for k in range(28)], .4, "enamel", WL, z=.12); m.tube([(1.4 * cos(TAU * k / 28), 1.4 * sin(TAU * k / 28), .1) for k in range(28)], .18, "gold", GOLD, 8, closed=True); [m.box(.09, .28, .06, "enamel", AQ, sin(TAU * k / 12) * 1.08, cos(TAU * k / 12) * 1.08 - .14, .13) for k in range(12)]; m.box(.12, .95, .06, "timber", 0x3a2a20, 0, 0, .15); m.box(.6, .12, .06, "timber", 0x3a2a20, .28, -.05, .15)

@model(ao=4.0)
def rrfortress(m):
    ST, BA, WL, RF, RED = 0x9c948c, 0xc4b8a4, 0xe0d4bc, 0x46506a, 0xc23a2c
    def wall(x0, z0, x1, z1):
        L = math.hypot(x1 - x0, z1 - z0)
        with m.at((x0 + x1) / 2, 0, (z0 + z1) / 2, ry=math.atan2(-(z1 - z0), x1 - x0)):
            m.box(L, 8, 2, "stone", ST, b=.06); m.box(L, 1.6, 2.6, "stone", ST, b=.2); m.box(L, .45, 2.4, "stone", BA, 0, 7.5, 0, b=.08); n = int(L / 2.6)
            for i in range(n): m.box(1.35, 1.25, 1.2, "stone", BA, -L / 2 + (i + .5) * L / n, 7.9, 0, b=.1)
    c = [(-30, -22), (30, -22), (30, 22), (-30, 22)]
    for i in range(4): wall(*c[i], *c[(i + 1) % 4])
    for x, z in c: round_tower(m, x, z, 3.1, 12.4, ST, RF, rh=5.2, band=BA, flag=RED, over=1.3)
    m.box(9, 10.4, 3.4, "stone", ST, 0, 0, 21.6, b=.1); m.box(9.6, .6, 4.0, "stone", BA, 0, 9.9, 21.6, b=.1); [m.box(1.4, 1.3, 1.2, "stone", BA, x, 10.4, 22.6, b=.1) for x in (-3.6, -1.2, 1.2, 3.6)]
    with m.at(0, 0, 23.32): m.plate(m.arch(5.6, 6.8), .1, "panel", 0x5a6070, z=.02); m.frame(m.arch(6.0, 7.1), .4, .45, "stone", BA, z=.05); [m.box(5.4 - .5 * (y > 4), .2, .16, "panel", 0x3c414e, 0, y, .05) for y in (1.0, 2.2, 3.4, 4.6)]; m.box(.18, 6.5, .2, "panel", 0x3c414e, 0, 0, .05); m.box(5.4, .9, .2, "cloth", RED, 0, 8.2, .05)
    with m.at(-4, 0, 2):   # the long wing
        m.box(44, 11.8, 14, "plaster", WL, 0, 0, 0, b=.05); m.box(44.6, 2.2, 14.6, "stone", ST, 0, 0, 0, b=.15); m.box(44.8, .5, 14.8, "stone", BA, 0, 7.6, 0, b=.1)
        for f, r in ((7, 0), (-7, pi)):
            with m.at(0, 0, f, ry=r):
                for k in range(12): x = -20.2 + k * 3.67; m.window(1.7, 3.9, x, 2.8, .02, arched=True, frame=BA, glass=0xffc868, glow=3, bars=(1, 2), t=.15); m.window(1.5, 1.9, x, 8.9, .02, frame=BA, glass=0xffc868, glow=3, t=.13)
                for k in range(13): m.box(.6, 9.6, .5, "stone", BA, -22 + k * 3.67, 2, .1, b=.08)
        with m.at(0, 12, 0, ry=pi / 2): m.gable(14, 44, 6, "tile", RF, over=1.0, thick=.4, curve=.35, flick=.03, wall=("plaster", WL), trim=BA, cap=RED, nu=16)
        for k in range(5): x = -16 + k * 8; m.box(2.2, 2.6, 3, "plaster", WL, x, 12.6, 5.0, b=.05); m.gable(2.2, 3.0, 1.4, "tile", RF, x, 15.1, 5.0, over=.4, thick=.18, wall=("plaster", WL), trim=BA, cap=RED, nu=4, nv=4); m.window(1.1, 1.7, x, 13.2, 6.52, arched=True, frame=BA, glass=0xffc868, glow=3, bars=(1, 0))
    # keep
    m.lathe([(9.8, 0), (9.4, 1.6), (8.6, 3), (8.0, 26)], "stone", ST, 48, 18, 0, 8)
    for y in (9, 17.5): m.lathe([(8.3, y), (8.8, y + .2), (8.8, y + .7), (8.2, y + .9)], "stone", BA, 48, 18, 0, 8)
    m.lathe([(8.0, 25.5), (9.4, 27.2), (9.6, 29.0), (9.2, 29.2)], "stone", BA, 48, 18, 0, 8)
    for i in range(10):
        with m.at(18, 0, 8, ry=TAU * i / 10): m.window(1.7, 3.4, 0, 19.6, 8.12, arched=True, frame=BA, glass=0xffc868, glow=3, t=.18); m.window(1.5, 2.6, 0, 11.4, 8.4, arched=True, frame=BA, glass=0xffc868, glow=3, t=.16)
        with m.at(18, 0, 8, ry=TAU * (i + .5) / 10): m.box(.7, 1.8, 1.7, "stone", ST, 0, 25.2, 8.8, b=.12)
    m.cone_roof(10.6, 12.6, "tile", RF, 48, 18, 29, 8, lip=.35, sag=.13); m.spike(.5, 5.0, 18, 41, 8)
    for x, z in ((-28, 4), (-10, -8), (6, -10)): round_tower(m, x, z, 2.7, 18.4, WL, RF, rh=6.6, kind="plaster", band=BA, over=1.36)
    m.box(3, 1.4, 3, "panel", 0x9aa0ac, -22, 12.0, -14)
    with m.at(-22, 15, -14, ry=.8, rx=-.9): m.lathe([(0, -.4), (1.5, -.2), (2.8, .5), (3.6, 1.7), (3.4, 1.75), (2.6, .7), (1.4, .05), (0, -.1)], "panel", 0xc8ccd4, 32); m.tube([(0, 0, 0), (0, 2.6, 0)], .09, "panel", 0x7a808c, 6); m.ball(.3, "light", 0xff5a3a, 0, 2.7, 0, 10, glow=3)
    m.tube([(-22, 13, -14), (-22, 15, -14)], .4, "panel", 0x7a808c, 10)

# ------------------------------------------------------------------------------------------------ the smaller places
def circle(r, n=24, x=0, y=0): return [(x + r * cos(TAU * i / n), y + r * sin(TAU * i / n)) for i in range(n)]
def rod(m, a, b, t, kind="panel", tint=0x7a808c, seg=6): m.tube([a, b], t, kind, tint, seg)

@model(ao=4.0)
def friezaship(m):
    """A war turtle: teal scutes between bone ridges, a gold rim, amber lamps and six clawed legs."""
    SH, BONE, GO, DK, AM = 0x2f6f74, 0xe6dac0, 0xd8a040, 0x23323c, 0xffb84a; R, K, CY = 14.0, .42, 6.0
    hy = lambda r: CY + R * K * math.sqrt(max(1 - (r / R) ** 2, 0))
    m.lathe([(R * cos(a), CY + R * K * sin(a)) for a in (lerp(-1.5707, 0, i / 8) for i in range(9))], "panel", DK, 36); m.lathe([(R * cos(a), CY + R * K * sin(a)) for a in (lerp(0, 1.5707, i / 8) for i in range(9))], "shell", SH, 48, tiles=12)
    m.lathe([(13.7, 5.35), (14.5, 5.6), (14.65, 6.0), (14.5, 6.35), (13.7, 6.6)], "gold", GO, 48)
    for i in range(12):   # scutes: outer row, inner row offset by half
        a = TAU * i / 12; m.tube([(sin(a) * r, hy(r) + .05, cos(a) * r) for r in (13.6, 12.2, 10.4, 8.6)], .26, "enamel", BONE, 6)
    for r, t in ((8.6, .3), (4.4, .26)): m.hoop(r, t, "enamel", BONE, 0, hy(r) + .05, 0, 36, 6)
    for i in range(6): a = TAU * (i + .5) / 6; m.tube([(sin(a) * r, hy(r) + .05, cos(a) * r) for r in (8.6, 6.4, 4.4)], .24, "enamel", BONE, 6)
    for i in range(12):
        a = TAU * (i + .5) / 12; m.lathe([(.85, -.15), (.85, .16), (.65, .3)], "gold", GO, 10, sin(a) * 11.6, hy(11.6) - .02, cos(a) * 11.6); m.ball(.62, "light", AM, sin(a) * 11.6, hy(11.6) + .15, cos(a) * 11.6, 8, (1, .5, 1), glow=2)
    m.lathe([(3.2, 11.45), (3.3, 11.9), (2.7, 12.2)], "gold", GO, 32); m.dome(2.7, 1.3, "glass", 0x58b8c8, 28, 0, 12.1, 0, glow=2)
    for i in range(6): m.meridian(2.7, 1.3, TAU * i / 6, 0, 1.45, .1, "enamel", BONE, 0, 12.1, 0, n=5, seg=5)
    m.hoop(9.2, .35, "light", 0xff6a9a, 0, 1.75, 0, 40, 6)
    for i in range(6):   # legs on the old spots
        a = pi / 2 - TAU * i / 6; f = lambda r, y: (sin(a) * r, y, cos(a) * r)
        m.tube([f(8.4, 4.0), f(9.4, 3.2), f(9.9, 1.8), f(9.7, .5)], lambda t: 1.0 - .4 * t, "shell", SH, 8); m.ball(.95, "enamel", BONE, *f(9.85, 2.4), 10, (1, .8, 1))
        with m.at(sin(a) * 9.7, 0, cos(a) * 9.7, ry=a):
            m.lathe([(1.0, 0), (.9, .4), (.4, .7)], "panel", DK, 14)
            for q in (-.6, 0, .6): m.tube([(sin(q) * .7, .4, cos(q) * .7), (sin(q) * 1.3, .4, cos(q) * 1.3), (sin(q) * 1.75, .04, cos(q) * 1.75)], lambda t: .24 - .2 * t, "enamel", BONE, 6)

GINGER = 0xc8743a
def arch_pane(m, w, h, frame=0xfaf2e0, glass=0x7fb4dc, glow=3):
    """A lighter Model.window: arched, no bars, no sill."""
    o = m.arch(w, h, 6); m.plate(o, .06, "glass", glass, z=.03, b=.005, glow=glow); m.frame(o, .11, .13, "enamel", frame, z=.05, foot=True)
def ginger_window(m, R, a, y, w, h):
    with m.at(sin(a) * R, y, cos(a) * R, ry=a): arch_pane(m, w, h)
def ginger_dome(m, R, H, y, n, seg):
    """Honey-brown shingles under icing-white ribs and a scalloped icing edge."""
    m.lathe([(R - .3, y - .3), (R + .42, y - .2), (R + .5, y + .05), (R + .1, y + .28)] + [(R * cos(q), y + H * sin(q)) for q in (lerp(.07, 1.5, i / 7) for i in range(8))] + [(0, y + H)], "tile", GINGER, seg, fine=3.6)
    for i in range(n): m.meridian(R, H, TAU * (i + .5) / n, .06, 1.35, lambda t: .17 - .07 * t, "enamel", 0xfaf2e0, 0, y, 0, out=1.008, n=7, seg=5)
    m.tube([(sin(TAU * i / (n * 8)) * (R + .46), y - .12 - .22 * abs(sin(pi * i / 8)), cos(TAU * i / (n * 8)) * (R + .46)) for i in range(n * 8)], .13, "enamel", 0xfaf2e0, 4, closed=True)

@model(ao=2.5)
def gingerhouse(m):
    WL, OAK, IC, TE = 0xf4e4c4, 0x7a4c2c, 0xfaf2e0, 0x2f7f78
    m.lathe([(9.35, 0), (9.35, .4), (9.15, .55)], "stone", 0xb8a890, 44); m.lathe([(9.15, .4), (9.03, 2.6)], "plaster", WL, 44); ginger_dome(m, 9.0, 4.5, 2.6, 10, 48)
    for i in range(10):
        a = TAU * (i + .5) / 10
        if .4 < a < TAU - .4: ginger_window(m, 9.1, a, .95, 1.15, 1.6)
        b = TAU * i / 10; rod(m, (sin(b) * 9.14, .5, cos(b) * 9.14), (sin(b) * 9.02, 2.5, cos(b) * 9.02), .15, "timber", OAK) if i else None
    m.lathe([(.85, 6.7), (.8, 7.3), (1.05, 7.35), (1.0, 7.55), (.5, 8.0), (0, 8.15)], "enamel", TE, 16); m.ball(.2, "gold", GOLD, 0, 8.25, 0, 10)
    # the porch: a barrel of shingles over a round-topped door
    m.box(4, 3.55, 2.3, "plaster", WL, 0, 0, 9.0, b=.08); m.plate(m.arch(3.9, 5.5), .3, "plaster", WL, 0, 0, 10.18, b=.02)
    m.surf(lambda u, v: (cos(pi * u) * -2.15, 3.55 + sin(pi * u) * 2.1, 7.0 + 3.6 * (1 - v)), 14, 2, "tile", GINGER, .2)
    m.tube([(-cos(pi * i / 14) * 2.12, 3.5 + sin(pi * i / 14) * 2.05, 10.62) for i in range(15)], .16, "enamel", IC, 6)
    m.door(1.6, 3.2, 0, .04, 10.2, tint=TE, frame=OAK, fk="timber", light=True, t=.14); m.box(2.6, .14, 1.0, "stone", 0xb8a890, 0, 0, 10.7); m.plate(circle(.42, 18), .1, "glass", 0xffd890, 0, 4.4, 10.24, glow=3); m.tube([(x, y + 4.4, 10.26) for x, y in circle(.46, 18)], .09, "enamel", IC, 6, closed=True)
    for s in (1, -1): m.lantern(s * 1.45, 2.5, 10.42, .16); m.box(1.5, .45, .6, "timber", OAK, s * 2.9, 0, 9.75); m.bush(.4, s * 2.6, .35, 9.75); m.bush(.38, s * 3.2, .35, 9.75, 0xd86a4a)

@model(ao=2.5)
def gingertower(m):
    WL, OAK, IC, TE = 0xf4e4c4, 0x7a4c2c, 0xfaf2e0, 0x2f7f78; rw = lambda y: 5.2 - .2 * y / 16
    m.lathe([(5.7, 0), (5.65, .7), (5.2, .95)], "stone", 0xb8a890, 40); m.lathe([(5.2, .6), (5.0, 16)], "plaster", WL, 32, fine=4)
    for r in range(4):
        y = 3.6 + r * 3.6; m.lathe([(rw(y) - .05, y - .2), (rw(y) + .16, y - .1), (rw(y) + .16, y + .1), (rw(y) - .05, y + .2)], "timber", OAK, 32)
        for k in range(6):
            a = TAU * k / 6 + r * .5
            if not (r == 0 and k == 0): ginger_window(m, rw(1.9 + r * 3.6) + .01, a, 1.25 + r * 3.6, .95, 1.7)
    m.lathe([(5.0, 15.5), (5.45, 15.95), (5.45, 16.3), (5.0, 16.4)], "enamel", IC, 32); ginger_dome(m, 5.1, 5.1, 16.4, 8, 32)
    for k in range(4):   # dormers
        with m.at(ry=TAU * k / 4 + pi / 4): m.box(1.3, 1.5, 1.3, "plaster", WL, 0, 17.4, 4.0, b=.04); m.gable(1.3, 1.5, .7, "tile", GINGER, 0, 18.95, 4.0, over=.25, thick=.13, trim=IC, wall=("plaster", WL), cap=TE, nu=1, nv=2); m.window(.7, 1.05, 0, 17.65, 4.66, arched=True, frame=IC, bars=(1, 0), sill=False, glow=3)
    m.lathe([(1.0, 21.2), (.95, 21.8), (1.2, 21.9), (.9, 22.4), (.3, 23.0), (.14, 24.2), (.3, 24.35), (0, 24.7)], "enamel", TE, 14)
    m.door(1.6, 2.6, 0, .04, 5.2, tint=TE, frame=OAK, fk="timber", light=True, t=.14); m.box(2.6, .2, 1.2, "stone", 0xb8a890, 0, 0, 5.9)
    m.surf(lambda u, v: ((u - .5) * 2.6, 3.3 - .5 * (1 - v), 5.15 + 1.2 * (1 - v)), 4, 2, "tile", GINGER, .14); [m.lantern(s * 1.25, 2.2, 5.45, .15) for s in (1, -1)]

@model(ao=2.0)
def herostatue(m):
    """Our own champion: a wrapped-sleeve fighter with a long braid, sash tails and a wind-blown cape, one fist to the sky."""
    ST, BR, LT, DK = 0xc8bea8, 0xc08a3c, 0xe0ae58, 0x7a5426
    for w, h, y in ((9, 1, 0), (7, 1, 1)): m.box(w, h, w, "stone", ST, 0, y, 0, b=.1)
    m.box(5, 3.7, 5, "stone", ST, 0, 2, 0, b=.12); m.box(5.4, .35, 5.4, "enamel", 0xddd4c0, 0, 5.65, 0, b=.1); m.box(5.4, .4, 5.4, "enamel", 0xddd4c0, 0, 2, 0, b=.1)
    m.plate([(-1.7, 3.8), (1.7, 3.8), (1.7, 5.0), (-1.7, 5.0)], .1, "gold", LT, z=2.6); [m.box(2.4 - .5 * i, .09, .05, "gold", DK, 0, 4.65 - .28 * i, 2.61) for i in range(3)]
    for r in (1, 2, 3):
        with m.at(ry=pi / 2 * r): m.plate(circle(.5, 6, 0, 4.4), .08, "gold", LT, z=2.55)
    with m.at(0, 6, 0, k=1.55):
        G, D = ("gold", BR), ("gold", DK)
        for s in (1, -1):
            m.tube([(s * .42, 3.0, 0), (s * .66, 2.2, .06), (s * .82, 1.35, .04), (s * .92, .75, 0)], lambda t: .52 + .10 * sin(pi * t) - .16 * t ** 3, *G, 12); m.hoop(.40, .07, *D, s * .92, .74, 0, 12, 6)
            m.tube([(s * .92, .8, 0), (s * .97, .3, 0), (s * .98, .1, .05)], lambda t: .30 - .02 * t, *D, 10); m.ball(.36, *D, s * 1.02, .16, .28, 12, (.85, .5, 1.5), lo=-.9)
        m.lathe([(.72, 2.75), (.86, 3.0), (.80, 3.3)], *G, 16); m.lathe([(.80, 3.12), (.93, 3.2), (.92, 3.5), (.78, 3.58)], *D, 16)   # sash
        for x, l, w in ((.38, 1.5, .1), (.62, 1.2, .22)): m.surf(lambda u, v: (x + (u - .5) * .34 + w * v, 3.3 - l * v, .84 + .12 * sin(v * 4)), 2, 5, *D, .06)
        m.ball(.17, *D, .48, 3.32, .9, 8)
        with m.at(0, 0, 0, k=(1, 1, .72)): m.lathe([(.80, 3.45), (.88, 3.9), (1.12, 4.6), (1.22, 5.15), (1.05, 5.55), (.55, 5.75), (.36, 5.9)], *G, 20, fine=1)
        for s in (1, -1): m.tube([(s * .5, 5.68, .42), (s * .36, 5.2, .80), (s * -.05, 4.5, .84), (s * -.3 if s > 0 else .1, 3.6, .72)], .09, "gold", LT, 6)   # crossed lapels
        m.tube([(0, 5.6, 0), (0, 5.95, .03)], .30, *G, 10)
        # head: square jaw, brow, swept hair, headband, braid
        m.ball(.46, *G, 0, 6.22, .04, 16, (.9, 1.08, .98)); m.ball(.33, *G, 0, 5.98, .16, 12, (.95, .7, .9)); m.tube([(-.3, 6.3, .42), (0, 6.26, .50), (.3, 6.3, .42)], .06, *D, 6); m.ball(.08, *G, 0, 6.14, .52, 8, (.8, 1.3, 1)); m.box(.24, .035, .04, *D, 0, 5.95, .43)
        for s in (1, -1): m.ball(.055, "gold", LT, s * .17, 6.2, .455, 8); m.ball(.12, *G, s * .43, 6.15, .02, 8, (.5, 1, .8))
        m.hoop(.47, .06, "gold", LT, 0, 6.42, .02, 18, 6)
        m.ball(.5, *D, 0, 6.46, -.08, 14, (.94, .78, .98), lo=-.1); m.hoop(.17, .05, "gold", LT, 0, 6.86, -.22, 10, 5)
        for a in (0, 1.3, 2.5, 3.8, 5.0): m.tube([(0, 6.82, -.22), (sin(a) * .2, 7.05, -.28 + cos(a) * .16), (sin(a) * .42, 7.12, -.42 + cos(a) * .3), (sin(a) * .55, 6.9, -.58 + cos(a) * .36)], lambda t: .15 * (1 - t) ** .6 + .02, *D, 6)
        for q in (1, -1): m.tube([(q * .12, 6.6, .36), (q * .34, 6.52, .4), (q * .46, 6.2, .3), (q * .44, 5.92, .26)], lambda t: .10 - .08 * t, *D, 5)
        m.tube([(0, 6.35, -.42), (.12, 5.8, -.75), (.35, 5.1, -1.02), (.3, 4.4, -1.3), (.5, 3.8, -1.35)], lambda t: .17 + .035 * sin(t * 34) - .07 * t, *D, 8)
        # arms: a fist to the sky, a fist on the hip
        m.ball(.46, *G, -1.12, 5.25, 0, 12); m.tube([(-1.1, 5.25, 0), (-1.28, 5.95, 0), (-1.42, 6.45, .02), (-1.55, 7.1, 0), (-1.62, 7.3, 0)], lambda t: .36 - .13 * t + .05 * sin(t * 6), *G, 10)
        m.ball(.46, *G, 1.12, 5.25, 0, 12); m.tube([(1.1, 5.25, 0), (1.5, 4.85, .02), (1.75, 4.45, .05), (1.45, 3.95, .15), (1.2, 3.65, .2)], lambda t: .36 - .13 * t, *G, 10)
        for q in range(3): m.hoop(.27, .045, *D, -1.52 - .02 * q, 6.85 + .12 * q, 0, 12, 5)
        for x, y, z in ((-1.66, 7.58, 0), (1.08, 3.62, .22)): m.ball(.34, *G, x, y, z, 12, (.95, 1, .9)); [m.ball(.10, *G, x - .21 + .14 * i, y + .2, z + .2, 7) for i in range(4)]
        # cape, held by two clasps
        m.surf(lambda u, v: ((u - .5) * (1.7 + 1.5 * v) + .35 * v * v, 5.55 - 4.4 * v + .12 * sin(u * 9), -.45 - .75 * v - .16 * sin(u * 14 + v * 2) * (.3 + v)), 12, 8, *D, .07); [m.ball(.15, "gold", LT, s * .72, 5.5, .42, 8, (1, 1, .6)) for s in (1, -1)]

@model(ao=4.0)
def rrtower(m):
    """A lighthouse-like crimson and cream command tower: rounded shaft, lit window bays, a vaulted copper crown."""
    PA, SH, RD, DK, CU = 0xe4dcc8, 0xb4ac9c, 0xb83a30, 0x343a44, 0x3f7a78
    m.box(26, 8.6, 18, "stone", SH, 0, 0, 0, b=.35); m.box(26.6, .7, 18.6, "enamel", PA, 0, 8.4, 0, b=.2); m.box(26.6, .8, 18.6, "concrete", 0x8a8478, 0, 0, 0, b=.15)
    for k in range(6):
        if k != 4: m.window(2.6, 2.4, -10 + k * 4, 4.4, 9.0, frame=PA, bars=(1, 1), glow=3)
    m.plate(m.arch(5, 5.4), .12, "plank", 0x6a3028, 6, 0, 9.06); m.frame([(x + 6, y) for x, y in m.arch(5, 5.4)], .28, .36, "enamel", RD, z=9.08); m.box(.14, 5.2, .1, "panel", DK, 6, 0, 9.1); m.box(6.6, .3, 1.6, "enamel", RD, 6, 5.7, 9.7, b=.1)
    m.box(14, 47, 11, "plaster", PA, -3, 9, 0, b=1.75)
    for y in (9.0, 17.2, 54.6): m.box(14.9, 1.7, 11.9, "enamel", RD, -3, y, 0, b=1.9 if y > 9 else .5)
    for z, r in ((5.5, 0), (-5.5, pi)):
        with m.at(-3, 0, z, ry=r):
            for x in (-4, 0, 4):   # window bays run the whole height between two fins
                m.plate([(x - 1.0, 20.2), (x + 1.0, 20.2), (x + 1.0, 53.4), (x - 1.0, 53.4)], .1, "glass", 0x7fb4dc, z=.04, b=.01, glow=2); [m.box(2.2, .9, .3, "enamel", PA, x, 23.9 + 6.2 * i, .02, b=.06) for i in range(5)]; [m.plate([(x + s * 1.2 - .16, 19.7), (x + s * 1.2 + .16, 19.7), (x + s * 1.2 + .16, 53.7), (x + s * 1.2 - .16, 53.7)], .3, "enamel", RD, z=.26, b=.05) for s in (1, -1)]
                m.window(1.7, 2.0, x, 12.6, .02, frame=PA, glow=3, bars=(1, 0))
    for s, x in ((1, 4), (-1, -10)):
        with m.at(x, 0, 0, ry=s * pi / 2): [m.window(1.6, 2.0, q, 12.6 + 9.2 * i, .02, frame=PA, glow=3, bars=(0, 0), sill=False) for i in (0, 2, 4) for q in ((-1.9, 1.9) if s < 0 else (0,)) if s < 0 or i == 4]
    # the vaulted crown (a barrel along x)
    n = 14; m.surf(lambda u, v: (-3 + (u - .5) * 14.4, 55 + 5.6 * sin(pi * v), 5.6 * cos(pi * v)), 6, n, "panel", CU)
    for x, r in ((4.15, pi / 2), (-10.15, -pi / 2)):
        with m.at(x, 55, 0, ry=r): m.plate([(5.5 * cos(pi * i / n), 5.5 * sin(pi * i / n)) for i in range(n + 1)], .3, "plaster", PA, z=.05); m.plate(circle(1.5, 20, 0, 2.4), .1, "light", 0xffd890, z=.12, glow=2); m.tube([(a, b, .12) for a, b in circle(1.6, 20, 0, 2.4)], .2, "enamel", RD, 6, closed=True)
    for x in (-10.2, -5.4, -.6, 4.2): m.tube([(x, 55 + 5.75 * sin(pi * i / n), 5.75 * cos(pi * i / n)) for i in range(n + 1)], .24, "enamel", RD, 6)
    # the twin shaft
    m.box(7, 36.2, 7, "stone", SH, 8.5, 9, -2, b=1.0); m.lathe([(3.9, 44.6), (4.1, 45), (3.9, 45.4), (3.5, 45.4)], "enamel", RD, 28, 8.5, 0, -2); m.dome(3.5, 3.5, "panel", CU, 28, 8.5, 45.2, -2); m.spike(.3, 2.6, 8.5, 48.5, -2)
    for i in range(7): m.window(1.8, 2.6, 8.5, 11.8 + 4.6 * i, 1.5, frame=PA, glow=3, bars=(1, 0))
    for x in (3.9, 5.0): m.tube([(x, 9, 4.6), (x, 38, 4.6), (x, 53, 4.6), (x - 1.2, 54.2, 4.4)], .36, "panel", 0x9aa0a8, 8); [m.hoop(.46, .1, "gold", GOLD, x, 14 + 9 * i, 4.6, 12, 5) for i in range(5)]
    m.tube([(1.5, 38, 4.9), (9.5, 38, 4.9), (9.5, 38, 1.2)], .42, "panel", 0x9aa0a8, 8)
    # roof gear
    m.box(4, 3.2, 4, "panel", 0x9aa0a8, -6, 59.6, 0, b=.2); m.tube([(0, 60, 0), (0, 67, 0)], .16, "panel", DK, 6); m.ball(.34, "light", 0xff5a3a, 0, 67, 0, 10, glow=3); [rod(m, (-.9, y, 0), (.9, y, 0), .07, "panel", DK) for y in (63.5, 65)]
    with m.at(-6, 64.4, 0, ry=.6, rx=.9): m.lathe([(0, -1.0), (1.1, -.85), (2.0, -.4), (2.6, .3), (2.5, .35), (1.9, -.25), (1.0, -.68), (0, -.8)], "enamel", PA, 24); rod(m, (0, -.8, 0), (0, .9, 0), .07); m.ball(.22, "gold", GOLD, 0, .9, 0, 8)
    m.tube([(-6, 62.6, 0), (-6, 64.0, 0)], .4, "panel", DK, 8)

@model(ao=4.0)
def rrhangar(m):
    """A sky-barn: brick walls, a slate-blue vault between cream hoops, a fan window over sliding doors."""
    BRK, SL, CR, RD, DK = 0xb0705a, 0x54708c, 0xeee4cc, 0xb83a30, 0x343a44; n = 20; vy = lambda q, k=1.0: 4 + 8.8 * k * sin(q); vx = lambda q, k=1.0: 16 * k * cos(q)
    m.box(32, 4, 22, "brick", BRK, 0, 0, 0, b=.12); m.box(32.5, .7, 22.5, "concrete", 0x9a948a, 0, 0, 0, b=.12); m.box(32.6, .4, 22.3, "enamel", CR, 0, 3.75, 0, b=.12)
    m.surf(lambda u, v: (vx(pi * v), vy(pi * v), 11 - 22 * u), 6, n, "tile", SL)
    for k in range(6): m.tube([(vx(pi * i / n, 1.012), vy(pi * i / n, 1.02), -10.75 + k * 4.3) for i in range(n + 1)], .3, "enamel", CR, 6)
    for z, r in ((11, 0), (-11, pi)):
        with m.at(0, 0, z, ry=r): m.plate([(vx(pi * i / n, .995), vy(pi * i / n, .99)) for i in range(n + 1)], .25, "plank", CR, z=.02, b=.02)
    m.box(2.6, .5, 20.6, "glass", 0x9ad0e8, 0, 12.55, 0, glow=2); [m.box(3.0, .7, .3, "enamel", CR, 0, 12.55, -10.3 + 2.95 * i) for i in range(8)]
    # the doors
    for i in range(4):
        x = -7.65 + i * 5.1; m.box(4.95, 9.8, .25, "panel", 0x8a949c, x, .05, 11.03, b=.06); [m.box(4.5, .3, .12, "enamel", RD, x, y, 11.2, b=.03) for y in (.7, 4.9, 9.0)]; m.tube([(x - 2.1, 1.1, 11.2), (x + 2.1, 4.8, 11.2)], .12, "enamel", RD, 5); m.window(2.4, 1.5, x, 6.4, 11.14, frame=CR, glow=3, sill=False, bars=(1, 0))
    m.box(23.2, .8, .7, "enamel", RD, 0, 10.0, 11.1, b=.1); [m.box(.9, 10.4, .7, "enamel", RD, s * 11.2, 0, 11.1, b=.1) for s in (1, -1)]
    m.plate([(0, 0)] + [(3.6 * cos(q), 1.25 * sin(q)) for q in (pi * i / 12 for i in range(13))], .1, "glass", 0xffd890, 0, 11.05, 11.08, b=.01, glow=3); m.tube([(3.7 * cos(pi * i / 12), 11.05 + 1.3 * sin(pi * i / 12), 11.1) for i in range(13)], .14, "enamel", RD, 6)
    for s in (1, -1): m.window(2.6, 1.5, s * 13.4, 1.6, 11.02, frame=CR, glow=3, bars=(1, 0))
    for s in (1, -1):
        with m.at(s * 16, 0, 0, ry=s * pi / 2): [m.window(2.2, 1.4, x, 1.7, .02, frame=CR, glow=3, bars=(1, 0)) for x in ((-8.5, -4.2, 0, 4.2, 8.5) if s < 0 else (-9,))]
    # annex
    m.box(6, 5.1, 12, "brick", BRK, 19, 0, -2, b=.1); m.box(6.7, .5, 12.7, "enamel", CR, 19, 5.05, -2, b=.14); m.box(5.4, .2, 11.4, "concrete", 0x9a948a, 19, 5.45, -2)
    with m.at(22, 2.5, -2, ry=pi / 2): [m.window(1.8, 1.3, x, 0, .02, frame=CR, glow=3, bars=(1, 0)) for x in (-4.5, -1.5, 1.5, 4.5)]
    m.door(1.4, 2.5, 19, .02, 4.02, arched=False, tint=0x3f6a78, frame=CR, fk="enamel", t=.14); m.lantern(20.2, 2.6, 4.25, .16); m.lathe([(.5, 0), (.5, 1.2), (.75, 1.3), (.7, 1.6), (0, 1.8)], "panel", 0x8a949c, 12, 17.6, 5.6, -5)

@model(ao=4.0)
def palace(m):
    """A lantern of pearl and jade: a fluted drum under a jade-tiled bell dome, four slim bell towers."""
    PE, JA, GO, RO = 0xf2ecdf, 0x3f9a80, 0xe0a838, 0xd8785a
    m.lathe([(10.5, 0), (10.5, .4), (10.1, .5), (10.1, .8), (9.9, .9)], "stone", 0xcfc6b4, 48); m.lathe([(9.95, .5), (9.0, 6)], "plaster", PE, 40)
    for i in range(16):
        a = TAU * i / 16; m.tube([(sin(a) * 9.95, .8, cos(a) * 9.95), (sin(a) * 9.15, 5.6, cos(a) * 9.15)], .28, "enamel", PE, 6)
        b = a + TAU / 32
        if .3 < b < TAU - .3:
            with m.at(sin(b) * 9.74, 1.9, cos(b) * 9.74, ry=b, rx=-.165): arch_pane(m, 1.35, 2.7, GO, 0x7fc4c4)
    m.lathe([(9.0, 5.5), (9.75, 5.75), (9.85, 6.2), (9.2, 6.45)], "gold", GO, 36)
    m.lathe([(9.1 * cos(q), 6.3 + 8.5 * sin(q)) for q in (lerp(0, 1.42, i / 8) for i in range(9))] + [(.7, 15.0)], "tile", JA, 36)
    for i in range(8): m.meridian(9.1, 8.5, TAU * (i + .5) / 8, .04, 1.4, lambda t: .24 - .12 * t, "gold", GO, 0, 6.3, 0, n=8, seg=5)
    for i in range(8): m.pane(9.1, 8.5, TAU * i / 8, .13, .34, .62, 0, 6.3, 0, frame=PE, glass=0xffd890, glow=3, t=.16, rnd=2, nu=5, nv=3)
    m.lathe([(1.2, 14.7), (1.3, 15.0), (.7, 15.2)], "enamel", RO, 20); m.ball(.9, "gold", GO, 0, 15.6, 0, 16); m.spike(.16, 1.5, 0, 16.3, 0)
    for i in range(4):
        a = pi / 4 + pi / 2 * i; X, Z = sin(a) * 12, cos(a) * 12
        m.lathe([(1.95, 0), (1.9, .5), (1.6, .7), (1.5, 7.2), (1.75, 7.4), (1.75, 7.7), (1.5, 7.8)], "plaster", PE, 16, X, 0, Z, fine=4)
        for k in range(4): b = TAU * k / 4; rod(m, (X + sin(b) * 1.4, 7.7, Z + cos(b) * 1.4), (X + sin(b) * 1.4, 9.9, Z + cos(b) * 1.4), .14, "enamel", PE, 4)
        m.lathe([(.35, 8.1), (.7, 8.15), (.55, 8.7), (.3, 9.2), (0, 9.4)], "gold", GO, 14, X, 0, Z); m.lathe([(1.4, 9.75), (2.05, 9.85), (2.0, 10.15), (1.3, 10.9), (.6, 12.0), (.25, 12.7), (0, 12.8)], "tile", JA, 16, X, 0, Z); m.spike(.1, .9, X, 12.6, Z)
    with m.at(0, 0, 9.75, rx=-.06): m.box(5.4, 5.2, 1.0, "plaster", PE, 0, 0, -.3, b=.12); m.door(4.0, 4.6, 0, .1, .22, tint=0x2f7f78, frame=GO, fk="gold", t=.22); m.box(5.9, .4, 1.4, "gold", GO, 0, 5.1, -.2, b=.1); m.ball(.45, "enamel", RO, 0, 5.8, 0, 12)
    m.box(5.6, .3, 1.6, "stone", 0xcfc6b4, 0, 0, 10.7)

@model(ao=3.0)
def baabapalace(m):
    """The fortune teller's rotunda: a lilac pumpkin dome with gold seams, a star lantern and a moon on top. Centre at 0, 0, 2."""
    PL, LI, GO, NI = 0xf0dcd4, 0x9a6cb4, 0xe0a838, 0x3a2c5c
    with m.at(0, 0, 2):
        m.lathe([(7.75, .5), (7.7, 1.0), (7.4, 1.1)], "stone", 0xcabfae, 40); m.lathe([(7.4, .9), (7.0, 4.6)], "plaster", PL, 40); m.lathe([(7.0, 4.2), (7.6, 4.4), (7.65, 4.75), (7.1, 4.95)], "gold", GO, 40)
        for i in range(14):   # pumpkin lobes, each with a painted star
            a = TAU * i / 14
            m.surf(lambda u, v: (lambda q, e: (sin(q) * 7.2 * cos(e) * (1 + .045 * sin(pi * u)), 4.7 + 5.5 * sin(e), cos(q) * 7.2 * cos(e) * (1 + .045 * sin(pi * u))))(a + TAU / 14 * u, 1.4 * v), 3, 6, "enamel", LI if i % 2 else 0xb48acb); m.meridian(7.2, 5.5, a, .03, 1.36, .13, "gold", GO, 0, 4.7, 0, n=6, seg=4)
            if i not in (0, 13, 6, 7):
                with m.at(sin(a + TAU / 28) * 7.28, 1.9, cos(a + TAU / 28) * 7.28, ry=a + TAU / 28): arch_pane(m, 1.1, 1.8, GO, 0xffc890, 4)
        m.box(2.9, 3.6, 1.4, "plaster", PL, 0, .3, 6.95, b=.1); m.gable(2.9, 1.5, 1.3, "tile", LI, 0, 3.9, 7.0, over=.3, thick=.16, wall=("plaster", PL), trim=GO, cap=GO, nu=3, nv=4); m.door(1.6, 2.6, 0, .6, 7.66, tint=NI, frame=GO, fk="gold", light=True, t=.13)
        m.lathe([(2.9, 9.6), (3.2, 10.2), (3.2, 10.5), (2.6, 10.6)], "gold", GO, 28); m.lathe([(2.5, 10.4), (2.5, 12.2)], "plaster", PL, 28)
        for i in range(8):
            with m.at(ry=TAU * i / 8): m.xf @= Matrix.Translation((0, 10.65, 2.5)); arch_pane(m, .75, 1.35, GO, 0xffc890, 4)
        m.lathe([(2.5, 12.0), (3.0, 12.15), (3.0, 12.4), (2.8, 12.45)] + [(2.8 * cos(q), 12.4 + 2.5 * sin(q)) for q in (.3, .6, .9, 1.2, 1.45)] + [(0, 14.95)], "enamel", NI, 28)
        rod(m, (0, 14.8, 0), (0, 15.6, 0), .12, "gold", GO); m.tube([(sin(q) * .75, 16.3 + cos(q) * .75, 0) for q in (lerp(.75, 5.5, i / 14) for i in range(15))], lambda t: .04 + .2 * sin(pi * t), "gold", GO, 8)

@model(ao=3.0)
def zenobox(m):
    """A lotus balcony on a long crystal stalk."""
    WH, GO, BL, VI = 0xf4f0f8, 0xe0a838, 0x4a5cc0, 0xb8a0f0
    m.lathe([(1.0, 23.4), (5.5, 23.7), (9.0, 24.5), (11.2, 26.2), (12.0, 27.4)], "enamel", WH, 48); m.lathe([(12, 27.4), (0, 27.5)], "paving", 0xe4dff0, 48)
    m.lathe([(11.7, 27.0), (12.6, 27.2), (12.7, 27.7), (12.2, 27.95), (11.7, 27.52)], "gold", GO, 48); m.lathe([(8.3, 27.46), (8.3, 27.56), (7.7, 27.56), (7.7, 27.46)], "gold", GO, 48)
    for i in range(12):
        with m.at(ry=TAU * i / 12):
            m.surf(lambda u, v: ((u - .5) * 6.0 * sin(pi * min(1, .22 + v * .78)) ** .8 * (.55 + .45 * v), 24.1 + 2.7 * v, 7.6 + 4.9 * v ** .75 - .5 * abs(2 * u - 1) ** 2), 6, 6, "enamel", BL if i % 2 else VI, .16)
            m.tube([(0, 24.1 + 2.7 * v, 7.75 + 4.9 * v ** .75) for v in (0, .3, .6, .95)], lambda t: .16 - .08 * t, "gold", GO, 5); m.ball(.3, "light", 0xe8dcff, 0, 27.95, 12.35, 10, glow=3)
    m.lathe([(0, 0), (.3, 5), (.7, 14), (1.2, 24)], "crystal", 0xcfc4f4, 8, flat=True, fine=6)
    for y, r in ((22.6, 1.9), (18, 1.35), (12, 1.0)): m.lathe([(r * .55, y - .35), (r, y - .1), (r, y + .15), (r * .6, y + .4)], "gold", GO, 20)

@model(ao=.8)
def pod(m):
    """A one-seat star seed, round as an acorn: ivory plates, a coral collar and a blue porthole hatch."""
    IV, CO, DK = 0xeee6d4, 0xe0583c, 0x4a525e
    with m.at(0, .5, 0):
        m.lathe([(1.1 * cos(a), 1.1 * sin(a)) for a in (lerp(-1.5707, 1.5707, i / 14) for i in range(15))], "panel", IV, 28, tiles=3)
        for a in (0, pi / 2, pi, 3 * pi / 2): m.meridian(1.1, 1.1, a + .9, -1.2, 1.3, .045, "panel", DK, n=10, seg=5)
        m.hoop(1.1, .07, "enamel", CO, 0, 0, 0, 28, 6)
        with m.at(0, 0, 0, ry=.2):
            with m.at(rz=-1.2): m.lathe([(.80, .70), (.88, .82), (.80, 1.02), (.66, 1.06)], "enamel", CO, 28); m.dome(.68, .28, "glass", 0x58b8c8, 24, 0, .98, 0, glow=1); [m.box(.13, .1, .13, "gold", GOLD, sin(q) * .83, .93, cos(q) * .83, b=.02) for q in (TAU * i / 6 for i in range(6))]
        for i in range(3):
            with m.at(ry=TAU * i / 3 + 2.6): m.surf(lambda u, v: (0, -.55 + .75 * v - .35 * u, -1.0 - .45 * u), 2, 3, "enamel", CO, .08)
        m.lathe([(.3, -1.18), (.42, -1.05), (.4, -.95)], "panel", DK, 14)

@model(ao=1.2)
def timemachine(m):
    """A brass-banded bathysphere on four crane legs, with a seat, a dial and a sand glass inside. The glass lid is the game's."""
    IV, CO, GO, DK = 0xf0e4c8, 0xd0583c, 0xd8a040, 0x4a525e
    m.lathe([(.5, .38), (.95, .5), (1.17, .9), (1.2, 1.6), (1.2, 2.4), (1.12, 2.68)], "enamel", IV, 32, fine=.6); m.lathe([(1.1, 2.56), (1.28, 2.62), (1.28, 2.74), (1.1, 2.8)], "gold", GO, 32)
    for y in (.95, 1.95): m.lathe([(1.15, y - .1), (1.25, y - .07), (1.25, y + .07), (1.15, y + .1)], "enamel", CO, 32)
    m.lathe([(1.1, 2.7), (.95, 2.62), (0, 2.6)], "plank", 0x7a4c2c, 24)
    for i in range(6): a = TAU * i / 6 + .52; m.pane(1.2, 1.2, a, .22, -.18, .18, 0, 1.45, 0, frame=GO, glass=0x58b8c8, glow=3, t=.05, rnd=2, out=1.03, nu=4, nv=3)
    m.box(.7, .3, .6, "cloth", CO, 0, 2.6, -.15, b=.08); m.box(.7, .75, .18, "cloth", CO, 0, 2.7, -.5, b=.07); m.box(.8, .35, .2, "panel", DK, 0, 2.6, .6); m.plate(circle(.13, 12, 0, 3.0), .05, "light", 0xffd890, z=.62, glow=3); rod(m, (.25, 2.8, .5), (.3, 3.15, .4), .025, "gold", GO); m.ball(.06, "enamel", CO, .3, 3.17, .4, 7)
    for i in range(4):
        a = pi / 2 * i; f = lambda r, y: (sin(a) * r, y, cos(a) * r); m.tube([f(1.0, .8), f(1.45, .95), f(1.5, .45), f(1.42, .1)], lambda t: .11 - .02 * t, "gold", GO, 7); m.lathe([(.24, 0), (.22, .08), (.08, .16)], "panel", DK, 12, *f(1.42, 0))
    for r in range(3): m.box(.55, .05, .12, "panel", DK, 0, .35 + r * .55, 1.45 - .04 * r); 
    for s in (1, -1): rod(m, (s * .27, .2, 1.5), (s * .27, 2.6, 1.3), .03, "panel", DK)
    m.tube([(-.9, 2.6, -.75), (-1.0, 3.4, -.85), (-.85, 4.0, -.8)], .03, "gold", GO, 5); m.ball(.1, "light", 0xff7a4a, -.85, 4.05, -.8, 8, glow=3)

@model(ao=.8)
def car(m):
    """A bean of a roadster: round wings, whitewall tyres, a bubble cab."""
    RD, CR, DK, CH = 0xc83a2c, 0xf4ead4, 0x26282e, 0xc8ccd4
    m.box(2.96, .5, 1.3, "enamel", RD, 0, .38, 0, b=.17); m.ball(.8, "enamel", RD, .85, .74, 0, 20, (.85, .5, .8)); m.ball(.8, "enamel", RD, -.9, .76, 0, 20, (.78, .52, .82)); m.box(1.5, .1, 1.56, "enamel", CR, 0, .36, 0, b=.04)
    for x in (-1, 1):
        for s in (1, -1):
            m.ball(.52, "enamel", RD, x, .58, s * .6, 14, (1.05, .85, .5)); 
            with m.at(x, .35, s * .8, rx=s * pi / 2): m.lathe([(0, -.12), (.33, -.12), (.35, -.06), (.35, .06), (.3, .13)], "dark", DK, 18); m.lathe([(.3, .13), (.2, .14)], "enamel", CR, 18); m.lathe([(.2, .13), (.17, .17), (0, .19)], "panel", CH, 14)
    m.ball(.72, "glass", 0x9ad0e8, -.2, 1.05, 0, 20, (1.06, .74, .9), lo=0, glow=1); m.tube([(-.2, 1.05 + .55 * sin(pi * i / 10), .67 * cos(pi * i / 10)) for i in range(11)], .05, "enamel", RD, 6); m.hoop(.73, .05, "enamel", CR, -.2, 1.05, 0, 24, 6, (1.06, .9)); m.ball(.4, "enamel", RD, -.2, 1.5, 0, 14, (1.2, .3, 1))
    for s in (1, -1): m.ball(.15, "light", 0xffe6a0, 1.38, .72, s * .45, 12, (.6, 1, 1), glow=3); m.tube([(1.4, .72 + b, s * .45 + a) for a, b in circle(.16, 12)], .035, "panel", CH, 5, closed=True); m.ball(.08, "light", 0xff4a3a, -1.45, .68, s * .48, 8, glow=2)
    for x in (1.5, -1.5): m.box(.12, .13, 1.5, "panel", CH, x, .36, 0, b=.04)
    m.box(.06, .2, .5, "panel", CH, 1.47, .55, 0, b=.02); m.tube([(-1.15, .85, 0), (-1.5, 1.05, 0)], .03, "panel", CH, 5)

@model(ao=2.5)
def htcdoor(m):
    """A gatehouse for time itself: white pillars, a night-blue hip roof, a sun-dial of brass over a tall double door."""
    WH, BL, GO, ST = 0xf4efe4, 0x34508c, 0xe0a838, 0xcfc6b4
    m.box(6.4, .4, 5.4, "stone", ST, 0, 0, 0); m.box(5.9, 5.5, 4.9, "plaster", WH, 0, .3, 0, b=.06)
    for x in (-2.85, 2.85):
        for z in (-2.35, 2.35): m.column(.32, 5.5, "enamel", WH, x, .3, z, cap=GO, seg=12)
    m.box(6.5, .35, 5.5, "gold", GO, 0, 5.65, 0, b=.1); m.hip(7.4, 6.5, 2.0, "tile", BL, 0, 6.0, 0, up=.4, thick=.22, cap=GO, ridge=1.0, nu=6, nv=6); m.ball(.35, "gold", GO, 0, 8.35, 0, 12)
    m.door(2.6, 3.75, 0, .35, 2.5, arched=True, tint=0x5a7ab0, frame=GO, fk="gold", t=.17)
    m.tube([(a, b, 2.62) for a, b in circle(.68, 22, 0, 4.9)], .09, "gold", GO, 6, closed=True); m.plate(circle(.66, 22, 0, 4.9), .1, "enamel", 0xfaf6ea, z=2.6); [m.box(.05, .13, .04, "gold", GO, sin(q) * .54, 4.835 + cos(q) * .54, 2.6, b=0.004) for q in (TAU * i / 12 for i in range(12))]; rod(m, (0, 4.9, 2.64), (0, 5.32, 2.64), .035, "panel", 0x2a3044); rod(m, (0, 4.9, 2.64), (.3, 4.75, 2.64), .035, "panel", 0x2a3044)
    for s in (1, -1):
        with m.at(s * 2.95, 1.6, 0, ry=s * pi / 2): m.window(1.0, 2.3, 0, 0, 0, arched=True, frame=GO, glow=3, bars=(1, 0))
        m.lantern(s * 1.9, 3.0, 2.72, .2)
    for i in range(2): m.box(3.4 - .5 * i, .16, .9 - .3 * i, "stone", ST, 0, .16 * i, 2.95)

@model(ao=2.0)
def labdoor(m):
    """A vault set in the cliff: riveted frame, two toothed leaves, a wheel lock and warning lamps."""
    ST, DK, YE, RD = 0x8a9098, 0x4a525e, 0xd8a83a, 0xb84030; Z = 2.5
    m.box(6.4, 5.6, 4.4, "concrete", 0x9a9890, 0, 0, .2, b=.2)
    for s in (1, -1): m.box(.75, 5.5, .6, "panel", ST, s * 2.95, 0, Z, b=.1); m.lathe([(.26, 0), (.26, .5), (0, .56)], "light", 0xff6a3a, 12, s * 2.95, 5.6, Z - .1, glow=3); m.lathe([(.34, -.05), (.34, .06)], "panel", DK, 12, s * 2.95, 5.6, Z - .1)
    m.box(6.6, .8, .7, "panel", ST, 0, 4.75, Z, b=.1); m.box(5.4, .25, .8, "panel", DK, 0, 0, Z + .1)
    for s in (1, -1):   # the leaves meet in teeth
        o = [(0, 0)] + [(q, y) for y0 in range(4) for q, y in ((0, y0 * 1.13 + .2), (.34, y0 * 1.13 + .45), (.34, y0 * 1.13 + .8), (0, y0 * 1.13 + 1.05))] + [(0, 4.6), (2.65, 4.6), (2.65, 0)]
        P = [(x if s > 0 or x < 1 else -2.65, y + .12) for x, y in o]; m.plate(P[::-1] if s > 0 else P, .28, "panel", ST if s > 0 else 0x747c86, z=Z + .22, b=.03)
        for y in (.6, 3.9): m.box(1.9, .35, .12, "enamel", YE, s * 1.6, y, Z + .2, b=.03); [m.box(.2, .36, .13, "enamel", 0x2a2c32, s * 1.6 - .7 + .46 * i, y, Z + .21, b=.02) for i in range(4)]
    with m.at(0, 2.4, Z + .22, rx=pi / 2): m.lathe([(.85, 0), (.85, .1), (.7, .16), (0, .18)], "enamel", RD, 24); m.hoop(.55, .07, "gold", GOLD, 0, .3, 0, 18, 6); [rod(m, (sin(q) * .55, .3, cos(q) * .55), (-sin(q) * .55, .3, -cos(q) * .55), .05, "gold", GOLD) for q in (0, pi / 3, 2 * pi / 3)]; m.ball(.15, "gold", GOLD, 0, .32, 0, 10)

@model(ao=2.0)
def bunker(m):
    """The resistance's burrow: a turtle-backed shelter of patched plate, sandbags, a stove pipe and a lit hatch."""
    CO, PL, SB, RU = 0x9a988c, 0x6f7f74, 0xc0a878, 0xa8603c
    m.lathe([(5.2, 0), (5.1, .5), (4.9, .6)], "concrete", CO, 36); m.lathe([(5.0 * cos(q), 2.5 * sin(q)) for q in (lerp(.1, 1.5707, i / 8) for i in range(9))], "panel", PL, 36, tiles=8)
    for i in range(8): m.meridian(5, 2.5, TAU * (i + .5) / 8, .08, 1.25, .11, "panel", RU, out=1.01, n=8, seg=6)
    m.lathe([(1.5, 2.3), (1.55, 2.5), (1.2, 2.72), (0, 2.8)], "panel", RU, 20)
    for i in (2, 3, 5, 6): m.pane(5, 2.5, TAU * i / 8, .2, .38, .62, frame=0x4a4a44, glass=0xffd070, glow=4, t=.09, rnd=5, fk="panel", nu=4, nv=2)
    m.box(2, 2, 2, "concrete", CO, 0, 0, 4.4, b=.1); m.box(2.4, .25, 2.5, "panel", RU, 0, 1.95, 4.5, b=.06); m.door(1.2, 1.7, 0, .04, 5.4, arched=False, tint=0x8a5a3a, frame=0x4a4a44, fk="panel", t=.1); m.lantern(.85, 1.55, 5.6, .11)
    for s in (1, -1):
        for r in range(3):
            for i in range(4 - r): q = .42 + .11 * r + .19 * i; m.ball(.42, "cloth", SB, s * sin(q) * 5.75, .2 + .3 * r, cos(q) * 5.75, 9, (1.15, .5, .7))
    m.tube([(-2.2, 1.6, -1.6), (-2.2, 3.4, -1.6), (-2.5, 3.6, -1.6)], .16, "panel", 0x4a4a44, 8); rod(m, (1.6, 2.0, -1.2), (1.6, 4.6, -1.2), .05); [rod(m, (1.1, y, -1.2), (2.1, y, -1.2), .035) for y in (3.7, 4.1, 4.5)]

@model(ao=2.0)
def radartower(m):
    ST, RD, CR = 0x7f8a94, 0xb83a30, 0xeee4cc
    m.lathe([(2.0, 0), (1.9, .5), (1.2, .8)], "concrete", 0xa8a294, 8, flat=True)
    P = lambda i, y: (sin(TAU * i / 4 + pi / 4) * lerp(1.15, .55, y / 23.5), y, cos(TAU * i / 4 + pi / 4) * lerp(1.15, .55, y / 23.5)); N = 8
    for i in range(4):
        rod(m, P(i, .5), P(i, 23.5), .13, "enamel", RD)
        for k in range(N): a, b = .6 + 22.9 * k / N, .6 + 22.9 * (k + 1) / N; rod(m, P(i, a), P(i + 1, b), .06, "enamel", CR, 5); rod(m, P(i, b), P(i + 1, b), .07, "enamel", CR if k % 2 else RD, 5)
    m.tube([(0, .5, 0), (0, 23.6, 0)], .3, "panel", ST, 8)
    for y in (8, 16.2, 23.3): m.lathe([(.3, y), (1.7, y), (1.75, y + .16), (.3, y + .18)], "panel", ST, 16); m.hoop(1.68, .04, "enamel", RD, 0, y + .95, 0, 20, 5); [rod(m, (sin(q) * 1.68, y + .1, cos(q) * 1.68), (sin(q) * 1.68, y + .95, cos(q) * 1.68), .035, "enamel", RD, 5) for q in (TAU * i / 8 for i in range(8))]
    with m.at(0, 25, 0, rx=2.4): m.lathe([(0, 2.9), (1.2, 2.72), (2.2, 2.0), (2.85, .9), (3.05, 0), (2.9, 0), (2.7, .85), (2.05, 1.85), (1.1, 2.5), (0, 2.65)][::-1], "enamel", CR, 28); m.hoop(3.0, .12, "enamel", RD, 0, 0, 0, 28, 6); [rod(m, (sin(q) * 2.7, .3, cos(q) * 2.7), (0, -1.6, 0), .06) for q in (.5, 2.6, 4.7)]; m.ball(.3, "light", 0xff6a3a, 0, -1.6, 0, 10, glow=3)
    m.tube([(0, 23.4, 0), (0, 24.6, 0)], .55, "panel", ST, 12); rod(m, (0, 25, 0), (0, 23.6, 0), .4, "panel", ST, 8)

@model(ao=1.0)
def zsword(m):
    """A broad old blade in a mossy boulder: leaf-shaped, fullered, with a winged brass guard."""
    ME, GO, LE = 0xdce4ec, 0xd8a040, 0x5a3424
    m.ball(2.4, "rock", 0x9a9484, 0, .4, 0, 18, (1.15, .58, .96), lump=.14, freq=1.3); m.rock(.7, 0x8a8678, 2.1, .2, 1.1); m.rock(.55, 0x8a8678, -1.9, .15, -1.5); m.bush(.4, -1.7, .5, 1.2, 0x5f9a44); m.bush(.35, 1.5, .8, -1.0, 0x5f9a44)
    W = [(1.0, .40), (2.2, .52), (3.6, .47), (5.0, .40), (5.7, .42)]; vs = [p for y, w in W for p in ((0, y, w), (.13, y, .12), (.13, y, -.12), (0, y, -w), (-.13, y, -.12), (-.13, y, .12))]
    fs = [[k * 6 + i, k * 6 + (i + 1) % 6, (k + 1) * 6 + (i + 1) % 6, (k + 1) * 6 + i] for k in range(len(W) - 1) for i in range(6)]; m.add(vs, fs, [[(vs[i][2] / 3, vs[i][1] / 3) for i in f] for f in fs], "enamel", ME)
    for s in (1, -1): m.box(.03, 3.9, .1, "gold", GO, s * .135, 1.7, 0, b=.008)
    m.ball(.32, "gold", GO, 0, 5.8, 0, 14, (1, .8, 1.5)); [m.tube([(0, 5.78, s * .3), (0, 5.72, s * .75), (0, 5.95, s * 1.1), (0, 6.2, s * 1.15)], lambda t: .17 - .11 * t, "gold", GO, 8) for s in (1, -1)]; [m.tube([(s * .15, 5.8, 0), (s * .6, 5.75, 0), (s * .9, 5.95, 0)], lambda t: .15 - .1 * t, "gold", GO, 8) for s in (1, -1)]; m.ball(.13, "crystal", 0x58c8c0, .28, 5.82, 0, 8); m.ball(.13, "crystal", 0x58c8c0, -.28, 5.82, 0, 8)
    m.lathe([(.15, 5.9), (.13, 6.5), (.15, 7.1)], "timber", LE, 10); [m.hoop(.15, .03, "gold", GO, 0, 6.15 + .22 * i, 0, 10, 5) for i in range(5)]; m.ball(.22, "gold", GO, 0, 7.25, 0, 12)

@model(ao=6.0)
def checkinroof(m):
    """Only the lid of the station: two sweeping eight-sided roofs with lifted corners, a lantern storey between."""
    RF, GR, WL, GO = 0xb83a26, 0x3f8a4e, 0xe6eaf6, 0xe0a838; A = lambda i: TAU * (i + .5) / 8
    def tier(R, R1, y, h, up, t):
        def pt(u, v, i):
            a0, a1 = A(i - 1), A(i); r = lerp(R, R1, v); q = u; e = abs(2 * u - 1) ** 3 * (1 - v) ** 2 * up; return (lerp(sin(a0), sin(a1), q) * r, y + h * (.55 * v + .45 * v * v) + e, lerp(cos(a0), cos(a1), q) * r)
        for i in range(8):
            m.surf(lambda u, v: pt(u, v, i), 6, 4, "tile", RF, .5, under=("plank", 0xf0c860)); m.tube([V(pt(1, k / 4, i)) + V((0, .3, 0)) for k in range(5)], lambda q: .62 - .2 * q, "enamel", GR, 5); m.tube([pt(k / 6, 0, i) for k in range(7)], .45, "enamel", GR, 5)
            p = V(pt(1, 0, i)); o = V((p.x, 0, p.z)).normalized(); m.tube([p + V((0, .3, 0)), p + o * t + V((0, t * .5, 0)), p + o * t * 1.2 + V((0, t * 1.4, 0))], lambda q: .7 - .6 * q, "gold", GO, 5)
    m.lathe([(46, 22.8), (47, 22.9), (47, 23.3), (46, 23.4)], "enamel", GR, 8, a0=pi / 8, flat=True); m.lathe([(0, 22.8), (46, 22.8)], "plank", 0xf0c860, 8, a0=pi / 8, flat=True, fine=8)
    tier(47, 16.5, 23.3, 7.2, 1.6, 2.2); m.lathe([(17, 29.0), (17, 33)], "plaster", WL, 8, a0=pi / 8, flat=True); m.lathe([(17.3, 32.3), (17.3, 32.9)], "enamel", GR, 8, a0=pi / 8, flat=True); tier(25, .8, 32.0, 8.0, 1.2, 1.4)
    for i in range(8):
        with m.at(0, 31, 0, ry=TAU * i / 8): m.plate(circle(1.2, 20), .1, "glass", 0xffd890, z=15.86, glow=3); m.tube([(a, b, 15.9) for a, b in circle(1.3, 20)], .2, "enamel", 0xd8442c, 6, closed=True)
        m.box(.9, 3.6, .9, "enamel", GR, sin(A(i)) * 16.9, 29.3, cos(A(i)) * 16.9)
    m.ball(1.6, "gold", GO, 0, 40.6, 0, 20); m.spike(.5, 3.4, 0, 41.6, 0)

def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for name in want or MODELS:
        f, k = MODELS[name]; m = Model(name, sum(map(ord, name))); f(m); m.export(os.path.join(OUT, name + ".glb"), **k)
main()
