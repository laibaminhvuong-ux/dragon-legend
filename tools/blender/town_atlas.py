# Town textures (original, painted by this script; no photo input): town_{albedo,normal,mask}.png, 2048 trim sheet shared by every
# town building and prop (and free for landmarks). Gouache look: flat tones, brushy edges, painted light on every edge.
# Strips tile along U (metres per tile and metres high in town_lib.STRIP); below them 512 px cells (window, round window, door, 16 swatches).
#   mask: R window glow, G roughness, B metal, A 1 = tintable, 0.5 = glass (kept apart from R so dim and lit windows blur alike in mipmaps). Strips marked "tint" are painted near white: the shader colours them per building.
# Run: ~/.local/bin/blender -b --factory-startup -P tools/blender/town_atlas.py -- godot/assets/models/town
import bpy, sys, os
import numpy as np
OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1]); N = 2048

def noise(h, w, beta=1.6, ax=1.0, ay=1.0, lo=0.0, seed=0):
    r = np.random.default_rng(seed); fy = np.fft.fftfreq(h)[:, None] * h / ay; fx = np.fft.rfftfreq(w)[None, :] * w / ax
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1e9
    n = np.fft.irfft2(np.fft.rfft2(r.standard_normal((h, w))) * f ** -beta * (f >= lo), s=(h, w))
    return np.clip((n - n.mean()) / (n.std() + 1e-9) * 0.2 + 0.5, 0, 1)
def blur(a, r):
    h, w = a.shape; fy = np.fft.fftfreq(h)[:, None]; fx = np.fft.rfftfreq(w)[None, :]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (fx * fx + fy * fy)), s=(h, w))
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): t = np.asarray(t, float); return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]
def hexc(v): return np.array([(v >> 16 & 255) / 255, (v >> 8 & 255) / 255, (v & 255) / 255])
def tones(t, levels, soft=0.22):
    x = np.clip(t, 0, 0.9999) * levels; f = x - np.floor(x); return (np.floor(x) + smooth(0.5 - soft, 0.5 + soft, f)) / levels
def grid(h, w): return np.mgrid[0:h, 0:w].astype(float)

albedo = np.zeros((N, N, 3)); height = np.zeros((N, N)); depth = np.ones((N, N)) * 4.0
rough = np.ones((N, N)) * 0.85; glow = np.zeros((N, N)); metal = np.zeros((N, N))
def put(y, x, col, h, r=0.85, d=4.0, e=0.0, m=0.0):
    hh, ww = h.shape; sl = (slice(y, y + hh), slice(x, x + ww))
    albedo[sl] = np.clip(col, 0, 1); height[sl] = h; rough[sl] = r; depth[sl] = d; glow[sl] = e; metal[sl] = m
SHADE = np.array([0.74, 0.72, 0.86]); WARM = np.array([1.05, 1.0, 0.93])

# 0 plaster (tint) 192 px: broad brush patches, a few hairline cracks
n = tones(noise(192, N, 2.1, 2.2, 1, 1, 1), 4, .3); f = noise(192, N, 1.5, 10, 4, 4, 2)
c = mix(np.array([.87, .86, .89]), np.array([1, .99, .96]), n) * (0.95 + .08 * tones(f, 3))[..., None]
cr = smooth(.012, .004, np.abs(noise(192, N, 2.0, 4, 2, 2, 3) - .5)) * smooth(.62, .7, noise(192, N, 2.2, 3, 1, 1, 4))
put(0, 0, mix(c, c * .72, cr), .5 + .25 * f - .3 * cr, .9, 2.0)

# 192 roof tiles (tint) 320 px: 4 courses of 22 round-nosed tiles, each its own tone, light on the nose, shadow under the course above
hh = 80; T = 22; yy, xx = grid(320, N); r = np.random.default_rng(7)
row = (yy // hh).astype(int); y = yy % hh; tw = N / T; xs = (xx / tw + .5 * (row % 2)) % T; ti = xs.astype(int); fx = (xs - ti - .5) * 2
tone = r.uniform(0, 1, (4, T))[row, ti]; nose = 62 + 17 * np.sqrt(np.clip(1 - fx ** 2, 0, 1)); d = nose - y   # > 0 on the tile, < 0 the tile below shows
n = noise(320, N, 1.7, 8, 8, 3, 8)
c = mix(np.array([.80, .78, .84]), np.array([1, .98, .94]), tones(tone * .7 + n * .4, 4, .2))
c = mix(c, np.minimum(c * 1.18 + .05, 1), smooth(13, 6, d) * smooth(0, 2, d)); c = mix(c, c * SHADE * .9, smooth(.45, .8, fx + (n - .5) * .5))
c = mix(c, c * .52, smooth(0, -3, d)); c = mix(c, c * .62, smooth(16, 5, y + (n - .5) * 14)); c = mix(c, c * .6, smooth(.90, .97, np.abs(fx)))
put(192, 0, c, .35 + .5 * np.sqrt(np.clip(1 - fx ** 2, 0, 1)) * smooth(-3, 2, d) + .1 * n, .72, 5)

def wood(h, w, seed, dark, mid, light):
    t = tones(np.clip(.6 * noise(h, w, 2.1, 1.3, 7, 1, seed) + .4 * noise(h, w, 1.8, 2, 16, 4, seed + 1) - .05, 0, 1), 5, .18)
    c = np.stack([np.interp(t, [.1, .5, .95], [dark[k], mid[k], light[k]]) for k in range(3)], -1)
    g = smooth(.024, .008, np.abs(noise(h, w, 1.7, 1.4, 10, 3, seed + 2) - .5)) * smooth(.48, .58, noise(h, w, 2, 3, 2, 1, seed + 3))
    return mix(c, np.asarray(dark) * .75, g * .8), .4 + .4 * t - .4 * g
# 512 planks (tint: painted boards) 256 px: 4 boards, brush wear to bare wood at the edges
c = np.zeros((256, N, 3)); h = np.zeros((256, N)); r = np.random.default_rng(12)
for b in range(4):
    c0, h0 = wood(64, N, 40 + 9 * b, [.70, .68, .72], [.90, .89, .89], [1, .99, .96]); s = np.zeros(N); at = 0
    js = sorted(r.integers(0, N, 4)); y = np.arange(64)[:, None].astype(float); xr = np.arange(N)
    seg = np.searchsorted(js, xr) % 4; c0 = c0 * r.uniform(.86, 1.06, 4)[seg][None, :, None]
    dj = np.min([np.abs((xr - j + N / 2) % N - N / 2) for j in js], 0)[None, :]; e = np.minimum(np.minimum(y, 63 - y), dj)
    c0 = mix(c0, np.minimum(c0 * 1.14, 1), smooth(9, 5, y) * smooth(2, 4, y)); c0 = mix(c0, c0 * .72, smooth(52, 59, y + 0 * c0[..., 0])); c0 = mix(c0 * 0 + np.array([.30, .24, .27]), c0, smooth(1, 3.5, e))
    c[b * 64:b * 64 + 64] = c0; h[b * 64:b * 64 + 64] = h0 * .4 + .6 * smooth(0, 7, e)
put(512, 0, c, h, .8, 5)
# 768 thatch 192 px: long straw strokes in clumps
n = noise(192, N, 1.35, 60, 2.0, 8, 60); m = noise(192, N, 2.0, 12, 1.5, 3, 61); y = np.arange(192)[:, None] / 191
t = tones(np.clip(.65 * n + .45 * m - .05, 0, 1), 5, .2)
c = np.stack([np.interp(t, [0, .35, .7, 1], v) for v in ([.42, .69, .87, .98], [.27, .49, .68, .84], [.20, .27, .38, .54])], -1)
c = mix(c, c * np.array([.62, .55, .66]), smooth(.80, .97, y + (m - .5) * .25)); c = mix(c, np.minimum(c * 1.15, 1), smooth(.16, .04, y + (m - .5) * .2))
put(768, 0, c, .2 + .7 * n, .95, 6)
# 960 beam 96 px: dark stained timber, worn arrises
c, h = wood(96, N, 90, hexc(0x38201a), hexc(0x744630), hexc(0xa56d45)); e = np.minimum(np.arange(96), 95 - np.arange(96))[:, None].astype(float)
c = mix(c, hexc(0xd9a066), np.broadcast_to(smooth(10, 6, e), (96, N)) * smooth(.4, .5, noise(96, N, 1.7, 5, 1, 3, 94))); put(960, 0, c, h * .7 + .3 * smooth(0, 7, e), .8, 5)
# 1056 fitted stone 224 px, 3 courses
r = np.random.default_rng(5); yy, xx = grid(224, N); wob = (noise(224, N, 2.2, 6, 1, 3, 70) - .5) * 26; g = np.full((224, N), 1e9); tn = np.zeros((224, N)); pl = np.zeros((224, N))
for k in range(3):
    ed = np.cumsum(r.uniform(.7, 1.35, 22)); ed = ed / ed[-1] * N; y0, y1 = k * 74.6, (k + 1) * 74.6; inr = (yy + wob * .4 >= y0) & (yy + wob * .4 < y1)
    x2 = (xx + wob * .5) % N; j = np.clip(np.searchsorted(ed, x2, "right"), 0, 21); lo = np.where(j > 0, ed[j - 1], 0); hi = ed[j]
    dd = np.minimum(np.minimum(x2 - lo, hi - x2), np.minimum(yy + wob * .4 - y0, y1 - yy - wob * .4)); g = np.where(inr, dd, g); tn = np.where(inr, r.uniform(0, 1, 22)[j], tn); pl = np.where(inr, (yy - y0) / 74.6, pl)
n = noise(224, N, 1.9, 9, 2, 3, 71); c = np.stack([np.interp(tn, [0, .35, .7, 1], v) for v in ([.55, .67, .77, .62], [.53, .64, .72, .58], [.60, .66, .67, .59])], -1)
c = mix(c, np.minimum(c * np.array([1.2, 1.19, 1.13]), 1), smooth(.36, .26, pl + (n - .5) * .5)); c = mix(c, c * SHADE * .95, smooth(.66, .76, pl + (n - .5) * .5))
put(1056, 0, mix(np.broadcast_to(hexc(0x3f3847), c.shape), c, smooth(2, 6, g)), smooth(1, 16, g) * .85 + .1 * n, .9, 7)
# 1280 painted metal trim (tint) 64 px: panel joints and rivets
yy, xx = grid(64, N); q = np.abs((xx % 256) - 128); n = tones(noise(64, N, 2, 12, 1, 2, 80), 3); c = mix(np.array([.84, .85, .90]), np.array([1, 1, 1]), n)
c = mix(c, np.minimum(c * 1.1, 1), smooth(18, 8, yy)); c = mix(c, c * SHADE, smooth(44, 54, yy)); c = mix(c, c * .45, smooth(126, 127.5, q)); rv = smooth(5, 3.5, np.hypot(q - 112, np.abs(yy - 32) - 18)); c = mix(c, c * .6, rv)
put(1280, 0, c, .5 + .3 * rv - .4 * smooth(125, 127.5, q), .42, 4, m=.25)
# 1344 window ribbon 192 px, 8 bays (tint: the frame): tall panes, painted sky reflection, blinds and curtains, some rooms lit
B = 256; yy, xx = grid(192, N); b = (xx // B).astype(int); x = xx % B; r = np.random.default_rng(31)
fr = np.minimum(np.minimum(x, B - 1 - x) - 14, np.minimum(yy, 191 - yy) - 14); fr = np.minimum(fr, np.abs(x - 128) - 5); glass = smooth(0, 2.5, fr)
v = yy / 191; n = noise(192, N, 2.0, 4, 1, 1, 32); sky = np.stack([np.interp(tones(v + (n - .5) * .5, 4, .16), [0, .5, 1], a) for a in ([.24, .36, .66], [.50, .68, .90], [.78, .90, .97])], -1)
st = smooth(9, 6, np.abs(((x + yy * .8 + r.uniform(0, 200, 8)[b]) % 300) - 60) - 20); sky = mix(sky, np.array([.93, .98, 1]), st * .55)
bl = r.uniform(-.2, .7, 8)[b]; down = smooth(.01, -.01, v - bl) * (fr > 0); sky = mix(sky, mix(np.array([.95, .90, .78]), np.array([.78, .70, .62]), smooth(3, 5, yy % 13)), down * .92)
sky = mix(sky, sky * .5, smooth(26, 14, yy - 14.0) * .7); frame = mix(np.array([.84, .84, .89]), np.array([1, 1, .98]), tones(n, 3))
frame = mix(frame, frame * .6, smooth(-4, 0, fr)); lit = r.permutation([1, .8, .35, .25, .1, .1, .55, .15])[b]
put(1344, 0, mix(frame, sky, glass), .2 + .6 * (1 - glass), .25 + .5 * (1 - glass), 6, e=glass * lit)

# --- 512 cells -----------------------------------------------------------------------------------------------------------------------
yy, xx = grid(512, 512); cx = xx - 255.5; cy = yy - 255.5; n = noise(512, 512, 2.0, 1, 1, 1, 100)
def pane(col_seed, v):
    g = np.stack([np.interp(tones(v + (n - .5) * .4, 4, .16), [0, .5, 1], a) for a in ([.20, .33, .64], [.44, .63, .87], [.70, .86, .96])], -1)
    return mix(g, np.array([.93, .98, 1]), smooth(12, 7, np.abs((xx + yy * .8 + col_seed) % 420 - 120) - 34) * .55)
# 0 cottage window: 2 x 2 panes with a heavy bar, warm curtains
fr = np.minimum(np.minimum(xx, 511 - xx), np.minimum(yy, 511 - yy)) - 30; bar = np.minimum(np.abs(cx), np.abs(cy + 40)) - 13; gl = smooth(0, 4, np.minimum(fr, bar))
g = pane(0, yy / 511); cu = smooth(150, 160, np.abs(cx) + 14 * np.sin(yy / 40) + smooth(330, 480, yy) * 40); g = mix(g, mix(hexc(0xf6e6c4), hexc(0xd9b98c), smooth(.2, .5, np.sin(xx / 9.0))), cu * .95)
g = mix(g, g * .45, smooth(34, 10, fr) * smooth(140, 60, yy)); w = mix(hexc(0xf2ead8), hexc(0xfffaf0), tones(n, 3)); w = mix(w, w * .55, smooth(-6, 0, np.minimum(fr, bar)))
put(1536, 0, mix(w, g, gl), .2 + .6 * (1 - gl), .3 + .5 * (1 - gl), 6, e=gl * .45)
# 1 round window: ring frame, cross bar
rr = np.hypot(cx, cy); gl = smooth(196, 192, rr) * smooth(8, 12, np.abs(cx)) * smooth(8, 12, np.abs(cy)); g = pane(90, yy / 511); g = mix(g, g * .5, smooth(150, 192, np.hypot(cx, cy - 36)))
w = mix(np.array([.84, .84, .9]), np.array([1, 1, .98]), tones(n, 3)); w = mix(w, w * .62, smooth(214, 197, rr) * (rr > 190)); w = mix(w, w * .75, smooth(238, 250, rr))
put(1536, 512, mix(w, g, gl), .2 + .6 * (1 - gl), .3 + .4 * (1 - gl), 6, e=gl * .5)
# 2 door (tint = the accent colour): boards, two panels, small light, brass handle
c, h = wood(512, 512, 120, [.62, .60, .64], [.86, .85, .85], [1, .98, .95]); c = np.swapaxes(c, 0, 1); h = h.T
pn = np.maximum(np.abs(cx) - 165, np.abs(np.abs(cy + 6) - 122) - 88); c = mix(c, c * .55, smooth(9, 4, np.abs(pn))); c = mix(c, np.minimum(c * 1.14, 1), smooth(7, 3, np.abs(pn + 15)) * (cy < 250))
gl = smooth(62, 59, np.hypot(cx, cy + 128)); c = mix(c, pane(30, yy / 300), gl); c = mix(c, np.array([.35, .3, .33]), smooth(8, 4, np.abs(np.hypot(cx, cy + 128) - 66)))
k = smooth(17, 14, np.hypot(cx - 205, cy - 10)); c = mix(c, hexc(0xf0c050), k); c = mix(c, c * .5, smooth(14, 4, np.minimum(np.minimum(xx, 511 - xx), yy)))
put(1536, 1024, c, h * .4 + .4 * smooth(6, -6, pn) + .4 * k, .65, 5, e=gl * .6)
# 3 swatches, 128 px: names in town_lib.SW, same order. White is the tintable one.
SW = [0x3a3f4e, 0xe0ac48, 0xffffff, 0x272431, 0xd23a34, 0x4f9a4a, 0x8cc552, 0x3f7fd0, 0xf7eedb, 0xf08a35, 0x8a5a38, 0xffdf9a, 0x9be8ff, 0x7fc0ea, 0xc8683f, 0xb9b4b6]
for i, v in enumerate(SW):
    t = tones(noise(128, 128, 2.1, 1, 1, 1, 200 + i), 3, .25); ro = {0: .45, 1: .35, 13: .15}.get(i, .75)
    put(1536 + i // 4 * 128, 1536 + i % 4 * 128, hexc(v) * (.86 + .16 * t)[..., None], .5 + 0 * t, ro, 1, e={11: 1., 12: 1.}.get(i, 0.), m={0: .5, 1: .7}.get(i, 0.))

def save(name, rgb):
    # Relief is a broad painted accent; 1K and five-bit steps avoid shipping megabytes of subpixel noise.
    if name == "town_normal":
        rgb = rgb.reshape(1024, 2, 1024, 2, 3).mean(axis=(1, 3))
        v = rgb * 2.0 - 1.0
        v /= np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)
        rgb = v * .5 + .5
    if name != "town_mask":
        levels = 15.0 if name == "town_albedo" else 31.0
        rgb = np.round(np.clip(rgb, 0, 1) * levels) / levels
    h, w = rgb.shape[:2]; im = bpy.data.images.new(name, w, h, alpha=rgb.shape[2] == 4); px = np.ones((h, w, 4), np.float32); px[..., :rgb.shape[2]] = np.clip(rgb, 0, 1)
    im.pixels.foreach_set(px[::-1].ravel()); im.filepath_raw = os.path.join(OUT, name + ".png"); im.file_format = "PNG"; im.save()
gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * depth * .5; gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * depth * .5
nm = np.stack([-gx, gy, np.ones_like(height)], -1); nm /= np.linalg.norm(nm, axis=-1, keepdims=True)
save("town_albedo", albedo); save("town_normal", nm * .5 + .5); save("town_mask", np.stack([glow, rough, metal, 1 - .5 * (glow > .03)], -1)); print("atlas done")
