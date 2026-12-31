# Nature textures shared by every planet (original, painted by this script; no photo input). Tone maps only: the shaders
# colour them per world, so one set serves green Earth, blue Nameck and the rest.
#   ground_paint.png 1024 RGBA, tiles: R grass strokes, G earth and pebbles, B sand ripples, A forest litter
#   leaves.png 1024 RGBA, 2 x 2 cells: broadleaf spray, palm frond / bush spray, conifer bough (R tone, G variation, A cut-out)
# Run: ~/.local/bin/blender -b --factory-startup -P tools/blender/world_nature_tex.py -- godot/assets/models/nature
import os, sys, math
_out = sys.argv[sys.argv.index("--") + 1]
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "world_snow_atlas.py")).read()
exec(src[:src.index("albedo = np.zeros")])          # its noise / tones / smooth helpers
exec(src[src.index("def save("):src.index("save(\"snow_atlas_albedo\"")])
M = 1024
r = np.random.default_rng(5)

def dab(img, cx, cy, ln, wd, ang, tone, bend=0.0, cover=0.9, tile=True, tip=1.0):
    """One brush dab: a tapered, slightly bent stroke laid over what is there."""
    R = int(ln * 0.62 + wd + 3); y, x = np.mgrid[-R:R + 1, -R:R + 1].astype(float)
    c, s = math.cos(ang), math.sin(ang); u = (x * c + y * s) / (ln * 0.5); v = (-x * s + y * c) / (wd * 0.5) - bend * (u * u - 0.4)
    prof = np.clip(1 - np.abs(u) ** (2.2 * tip), 0, 1) ** 0.6
    a = smooth(0.0, 0.22, prof - np.abs(v)) * cover
    iy = (np.arange(-R, R + 1) + int(cy)); ix = (np.arange(-R, R + 1) + int(cx))
    iy, ix = iy % M, ix % M
    g = np.ix_(iy, ix); img[g] = img[g] * (1 - a) + tone * a

# grass: broad soft patches, then short strokes leaning one way, light over dark
g = 0.42 + 0.16 * (tones(noise(M, M, 2.2, 1, 1, 2, 11), 3, 0.25) - 0.5)
for i in range(2600):
    k = i / 2600; dab(g, *r.uniform(0, M, 2), r.uniform(26, 58), r.uniform(5, 10), -1.2 + r.normal(0, 0.45), 0.30 + 0.42 * k + r.uniform(-0.14, 0.14), r.uniform(-0.8, 0.8), 0.7)
# earth: flat patches, wide sweeps, some pebbles (dark side, light top)
e = 0.5 + 0.30 * (tones(noise(M, M, 2.0, 1, 1.4, 2, 12), 4, 0.2) - 0.5)
for i in range(420): dab(e, *r.uniform(0, M, 2), r.uniform(70, 170), r.uniform(9, 22), r.normal(0, 0.25), 0.5 + r.uniform(-0.13, 0.13), r.uniform(-0.6, 0.6), 0.5)
for i in range(130):
    x, y = r.uniform(0, M, 2); w = r.uniform(9, 26)
    dab(e, x + w * .12, y + w * .22, w * 1.25, w * .95, 0, 0.24, 0, 0.8, tip=1.4); dab(e, x, y, w, w * .72, r.normal(0, .3), 0.62, 0, 1, tip=1.5); dab(e, x - w * .1, y - w * .12, w * .6, w * .34, 0, 0.84, 0, 0.9, tip=1.4)
# sand: long wind ripples broken by the brush
yy, xx = np.mgrid[0:M, 0:M] / M; w = noise(M, M, 2.3, 1, 1, 1, 13)
rip = np.sin(2 * np.pi * (yy * 11 + w * 5.0)); gate = smooth(0.42, 0.6, noise(M, M, 1.9, 1, 2, 2, 14))
s = 0.56 + 0.12 * (tones(w, 3, 0.25) - 0.5) + gate * (0.13 * smooth(0.45, 0.75, rip) - 0.15 * smooth(-0.55, -0.85, rip))
# forest floor: dark ground under loose leaves
f = 0.26 + 0.18 * (tones(noise(M, M, 2.0, 1, 1, 2, 15), 3, 0.2) - 0.5)
for i in range(1700): dab(f, *r.uniform(0, M, 2), r.uniform(18, 36), r.uniform(8, 15), r.uniform(0, math.tau), 0.2 + 0.6 * (i / 1700) ** 1.4 + r.uniform(-.12, .12), r.uniform(-.7, .7), 0.85)
save("ground_paint", np.stack([np.clip(q, 0, 1) for q in (g, e, s)], -1), np.clip(f, 0.02, 1))

# --- leaf sprays: painted dark to light, lit from above -----------------------------------------------------------
val = np.full((M, M), 0.35); var = np.full((M, M), 0.5); al = np.zeros((M, M))
def leaf(x, y, ln, wd, ang, tone, v):
    dab(val, x, y, ln, wd, ang, tone * 0.62, 0.2, 1); dab(val, x - wd * .10, y - wd * .16, ln * .9, wd * .66, ang, tone, 0.2, 1); dab(var, x, y, ln * 1.1, wd * 1.1, ang, v, 0.2, 1); dab(al, x, y, ln, wd, ang, 1, 0.2, 1)
C = 512
def spray(ox, oy, n, R, ln, wd):
    for i in range(n):
        k = i / n; d = R * math.sqrt(r.uniform(0, 1)) * (1.0 - 0.18 * k); a = r.uniform(0, math.tau)
        x, y = math.cos(a) * d, math.sin(a) * d * 0.86
        l = ln * r.uniform(0.8, 1.2); lit = 0.34 + 0.40 * k + 0.24 * (-y / R)
        leaf(ox + C / 2 + x, oy + C / 2 + y, l, wd * r.uniform(.85, 1.15), a + r.normal(0, .45), np.clip(lit, .12, 1), r.uniform(.2, .8))
spray(0, 0, 230, 196, 74, 34)                 # broadleaf: fat pointed leaves
spray(0, C, 260, 190, 92, 17)                 # bush / tuft: narrow leaves
def frond(ox, oy, n, half, droop, wd, k0):     # leaflets on a midrib running along +x (root at the left)
    for side in (1, -1):
        for i in range(n):
            t = (i + .5) / n; x = 14 + t * 470; L = half * (math.sin(math.pi * min(t * .92 + .10, 1)) ** .55) * r.uniform(.88, 1.06); a = side * (1.12 - .55 * t) + r.normal(0, .05)
            leaf(ox + x + math.cos(a) * L * .5, oy + C / 2 + math.sin(a) * L * .5, L * 1.05, wd, a, (.72 if side < 0 else .46) + r.uniform(-.1, .1) + .12 * t, k0 + r.uniform(-.2, .2))
    dab(val, ox + 250, oy + C / 2, 500, 13, 0, .85, 0, 1); dab(al, ox + 250, oy + C / 2, 500, 13, 0, 1, 0, 1)
frond(C, 0, 24, 205, 0, 25, .5)
frond(C, C, 30, 170, 0, 21, .5)
import numpy as _n
for _ in range(1):                              # colour bleeds past the cut-out so mipmaps keep clean edges
    b = blur(al, 6) + 1e-3; val = _n.where(al > .5, val, blur(val * al, 6) / b); var = _n.where(al > .5, var, blur(var * al, 6) / b)
save("leaves", np.stack([np.clip(val, 0, 1), np.clip(var, 0, 1), np.clip(val, 0, 1)], -1), np.clip(al, 0, 1))
print("nature tex done")
