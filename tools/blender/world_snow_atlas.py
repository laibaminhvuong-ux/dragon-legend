# Snow village textures (original, painted by this script; no photo input). Look: gouache background painting: flat
# tones with brushy edges, a few confident strokes, no photo noise.
#   snow_atlas_{albedo,normal,mask}.png 2048: trim sheet, strips tile along U (4 m), one row of 512 px cells
#     mask: R emission, G roughness, B snow
#   snow_cobble_{albedo,normal}.png 1024: tiling cobbles, height in the albedo's alpha (the road shader fills gaps with snow)
#   rock_paint.png 1024: painted rock planes and strata, tiles both ways (greyscale value in R, warm/cool in G, height in B)
# Run: ~/.local/bin/blender -b --factory-startup -P tools/blender/world_snow_atlas.py -- godot/assets/models/snow
import bpy, sys, os
import numpy as np
OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
N = 2048
rng = np.random.default_rng(12)

def noise(h, w, beta=1.6, ax=1.0, ay=1.0, lo=0.0, seed=None):
    """Periodic 1/f noise, 0..1. ax/ay > 1 = finer along that axis; lo = lowest frequency kept."""
    r = np.random.default_rng(seed) if seed is not None else rng
    fy = np.fft.fftfreq(h)[:, None] * h / ay; fx = np.fft.rfftfreq(w)[None, :] * w / ax
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1e9
    s = np.fft.rfft2(r.standard_normal((h, w))) * f ** -beta * (f >= lo)
    n = np.fft.irfft2(s, s=(h, w)); n = (n - n.mean()) / (n.std() + 1e-9)
    return np.clip(n * 0.2 + 0.5, 0, 1)

def blur(a, r):
    h, w = a.shape
    fy = np.fft.fftfreq(h)[:, None]; fx = np.fft.rfftfreq(w)[None, :]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (fx * fx + fy * fy)), s=(h, w))

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]
def ramp(t, stops):
    xs = [s[0] for s in stops]
    return np.stack([np.interp(t, xs, [s[1][c] for s in stops]) for c in range(3)], -1)
def hexc(v): return np.array([(v >> 16 & 255) / 255, (v >> 8 & 255) / 255, (v & 255) / 255])
def tones(t, levels, soft=0.22):
    """Flat paint tones with short brushy transitions."""
    x = np.clip(t, 0, 0.9999) * levels; f = x - np.floor(x)
    return (np.floor(x) + smooth(0.5 - soft, 0.5 + soft, f)) / levels

albedo = np.zeros((N, N, 3)); height = np.zeros((N, N)); depth = np.ones((N, N)) * 6.0
rough = np.ones((N, N)) * 0.85; emis = np.zeros((N, N)); snowm = np.zeros((N, N))

def put(y, x, col, h, r=0.85, d=6.0, e=None, s=None):
    hh, ww = h.shape
    sl = (slice(y, y + hh), slice(x, x + ww))
    albedo[sl] = np.clip(col, 0, 1); height[sl] = h; rough[sl] = r; depth[sl] = d
    if e is not None: emis[sl] = e
    if s is not None: snowm[sl] = s

def shade(col, h, cav=5, k=2.2, wear=0.9):
    """Darken cavities, lighten raised edges (painted AO and wear)."""
    d = h - blur(h, cav)
    col = col * (1 + np.clip(d, -1, 0) * k)[..., None]
    return col + (np.clip(d, 0, 1) * wear)[..., None] * np.array([1.0, 0.86, 0.66])

def wood(h, w, seed, dark, mid, light, knots=7, cracks=1.0):
    r = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    warp = np.zeros((h, w)); kn = np.zeros((h, w))
    for _ in range(knots):
        cy, cx, rad = r.uniform(0.2, 0.8) * h, r.uniform(0, w), r.uniform(10, 20)
        dx = (xx - cx + w / 2) % w - w / 2; dy = yy - cy
        warp += np.sign(dy) * np.exp(-(dx * dx / (rad * 5) ** 2 + dy * dy / (rad * 1.8) ** 2)) * rad * 1.1
        kn = np.maximum(kn, np.exp(-(dx * dx / (rad * 1.4) ** 2 + dy * dy / rad ** 2) * 1.6))
    iy = np.clip(yy + warp, 0, h - 1).astype(int); ix = xx.astype(int)
    broad = noise(h, w, 2.1, 1.3, 7, 1, seed + 2)[iy, ix]; mid_n = noise(h, w, 1.9, 1.6, 14, 4, seed + 1)[iy, ix]
    t = tones(np.clip(0.62 * broad + 0.38 * mid_n - 0.08, 0, 1) * 1.05, 5, 0.18)
    c = noise(h, w, 1.7, 1.2, 9, 3, seed + 3)[iy, ix]   # long painted grain strokes
    crack = smooth(0.026, 0.008, np.abs(c - 0.5)) * smooth(0.5, 0.58, noise(h, w, 2.0, 3, 2, 1, seed + 4)) * cracks
    kring = smooth(0.2, 0.32, kn) * smooth(0.55, 0.42, kn)
    hgt = 0.4 + 0.45 * t - 0.45 * crack - 0.2 * smooth(0.6, 0.9, kn) + 0.1 * kring
    col = ramp(t, [(0.1, dark), (0.5, mid), (0.95, light)])
    warm = noise(h, w, 2.2, 1, 1, 1, seed + 5)          # gouache drift between redder and yellower wood
    col = col * mix(np.array([1.06, 0.94, 0.9]), np.array([0.97, 1.03, 1.0]), warm)
    col = mix(col, dark * 0.62, crack * 0.85); col = mix(col, dark * 0.8, smooth(0.6, 0.8, kn)); col = mix(col, dark, kring * 0.5)
    return shade(col, blur(hgt, 1.2), 4, 1.2, 0.25), blur(hgt, 1.2)

# --- strips ---------------------------------------------------------------------------------------------------
LOGC = [(hexc(0x5a2f1c), hexc(0xa0623a), hexc(0xd69a5e)), (hexc(0x4e2a1c), hexc(0x8c5433), hexc(0xc38650))]
for i, (d, m, l) in enumerate(LOGC):
    col, h = wood(256, N, 20 + i * 10, d, m, l, 6, 0.9)
    v = np.linspace(0, 1, 256)[:, None] + (noise(256, N, 2.0, 6, 1, 2, 28 + i) - 0.5) * 0.25
    # v = 0: the log's sunny top, 1: its underside (the mesh mirrors the strip). Two painted tones: light and shadow.
    col = mix(col, col * np.array([0.62, 0.55, 0.66]), smooth(0.66, 0.74, v)); col = mix(col, np.minimum(col * 1.18 + 0.04, 1), smooth(0.24, 0.16, v))
    put(256 * i, 0, col, h, 0.85, 4)
# planks: 4 boards of 80 px with nails and gaps (y 512..832)
col = np.zeros((320, N, 3)); h = np.zeros((320, N))
for b in range(4):
    c0, h0 = wood(80, N, 50 + b * 7, hexc(0x5c3520), hexc(0xa06c40), hexc(0xd2a066), 2, 0.7)
    tone = np.random.default_rng(80 + b)
    joints = sorted(int(tone.uniform(0, N)) for _ in range(3))
    for a in range(3):   # different boards along the strip
        s = np.zeros(N, bool); j0, j1 = joints[a - 1], joints[a]; x = np.arange(N)
        s[(x >= j0) & (x < j1) if j0 < j1 else (x >= j0) | (x < j1)] = True
        c0[:, s] *= tone.uniform(0.8, 1.14) * np.array([1, tone.uniform(0.95, 1.03), tone.uniform(0.9, 1.05)])
    y = np.arange(80)[:, None].astype(float)
    dj = np.min([np.abs((np.arange(N) - j + N / 2) % N - N / 2) for j in joints], 0)[None, :]
    e = np.minimum(np.minimum(y, 79 - y), dj)
    h0 = h0 * 0.4 + 0.6 * smooth(0, 8, e); c0 = mix(np.broadcast_to(hexc(0x331a18), c0.shape), c0, smooth(1.5, 4, e))
    c0 = c0 + (smooth(3, 5, e) * smooth(11, 7, e) * 0.10)[..., None]
    for j in joints:
        for s in (-16, 16):
            for ny in (20, 60):
                q = np.hypot((np.arange(N)[None, :] - j - s + N / 2) % N - N / 2, y - ny)
                c0 = mix(c0, hexc(0x2f2428), smooth(5, 3.4, q))
    col[b * 80:b * 80 + 80] = c0; h[b * 80:b * 80 + 80] = h0
put(512, 0, col, h, 0.8, 5)

def stones(hh, ww, cx, cy, seed, jitter=0.62):
    """Fitted stones, periodic: gap distance, a tone per stone, and a painted light/shadow plane per stone."""
    r = np.random.default_rng(seed)
    gx, gy = np.meshgrid(np.arange(cx), np.arange(cy))
    px = (gx + 0.5 + (gy % 2) * 0.5 + r.uniform(-.5, .5, gx.shape) * jitter) / cx * ww
    py = (gy + 0.5 + r.uniform(-.5, .5, gx.shape) * jitter) / cy * hh
    tone = r.uniform(0, 1, gx.shape); tilt = r.uniform(-0.5, 0.5, gx.shape); yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32)
    d1 = np.full((hh, ww), 1e9, np.float32); d2 = d1.copy(); idx = np.zeros((hh, ww)); pl = np.zeros((hh, ww))
    asp = (ww / cx) / (hh / cy); size = hh / cy
    wob = (noise(hh, ww, 2.2, 1, 1, 3, seed + 9) - 0.5) * size * 0.5
    for x, y, t, a in zip(px.ravel(), py.ravel(), tone.ravel(), tilt.ravel()):
        dx = ((xx + wob - x + ww / 2) % ww - ww / 2) / asp; dy = (yy + wob - y + hh / 2) % hh - hh / 2
        d = (np.abs(dx) ** 2.6 + np.abs(dy) ** 2.6) ** (1 / 2.6)
        n = d < d1
        d2 = np.where(n, d1, np.minimum(d2, d)); idx = np.where(n, t, idx); pl = np.where(n, (dy + dx * a) / size, pl); d1 = np.where(n, d, d1)
    return d2 - d1, idx, pl

def paint_stone(gap, tone, pl, n, stops, mortar, edge):
    col = ramp(tone, stops)
    lit = smooth(-0.02, -0.12, pl + (n - 0.5) * 0.5); shd = smooth(0.12, 0.2, pl + (n - 0.5) * 0.5)
    col = mix(col, np.minimum(col * np.array([1.24, 1.22, 1.16]), 1), lit); col = mix(col, col * np.array([0.68, 0.68, 0.82]), shd)
    return mix(np.broadcast_to(mortar, col.shape), col, smooth(edge * 0.35, edge, gap))
STONE = [(0, hexc(0x6c6a7c)), (0.35, hexc(0x8d8a92)), (0.7, hexc(0xaea398)), (1, hexc(0x857a7c))]
gap, tone, pl = stones(384, N, 26, 4, 5)
n = noise(384, N, 2.0, 3, 2, 3, 6)
put(832, 0, paint_stone(gap, tone, pl, n, STONE, hexc(0x3b3444), 9), smooth(2, 22, gap) * 0.85 + 0.1 * n, 0.9, 8)
# snow (y 1216..1408): warm white with soft blue strokes
n = tones(noise(192, N, 2.3, 3, 1, 2, 7), 4, 0.3)
put(1216, 0, mix(hexc(0xdce8f8), hexc(0xfdfdfd), n), n * 0.5, 0.75, 2.0, s=np.ones((192, N)))
# squared beam (y 1408..1536): dark stained, worn edges
col, h = wood(128, N, 91, hexc(0x38201a), hexc(0x6b4029), hexc(0x96613e), 2, 1.0)
e = np.minimum(np.arange(128), 127 - np.arange(128))[:, None].astype(float)
wn = noise(128, N, 1.7, 5, 1, 3, 92)
col = mix(col, hexc(0xd09a62), np.broadcast_to(smooth(12, 7, e), (128, N)) * smooth(0.42, 0.5, wn))
put(1408, 0, col, h * 0.7 + 0.3 * smooth(0, 8, e), 0.8, 5)

# --- 512 cells (y 1536..2048) -----------------------------------------------------------------------------------
yy, xx = np.mgrid[0:512, 0:512].astype(float); cx = xx - 255.5; cy = yy - 255.5
# 0: log end
nz = noise(512, 512, 2.1, 1, 1, 2, 31); rr = np.hypot(cx - 14, cy + 9) + (nz - 0.5) * 60; ang = np.arctan2(cy, cx)
ring = np.abs((rr / 31.0) % 1.0 - 0.5) * 2
col = mix(hexc(0xc98d55), hexc(0xefc78d), smooth(0.2, 0.45, ring)); col = mix(col, hexc(0xb87a44), smooth(50, 34, rr))
h = 0.6 + 0.15 * smooth(0.0, 0.6, ring)
for a, ln in ((0.4, 200), (2.3, 150), (-1.7, 230)):   # radial splits
    q = np.abs((ang - a + np.pi) % (2 * np.pi) - np.pi) * np.maximum(rr, 1) - (nz - 0.5) * 16
    k = smooth(7, 4, np.abs(q)) * smooth(ln, ln - 60, rr); col = mix(col, hexc(0x5a3120), k); h = h - 0.4 * k
bark = smooth(216, 224, np.hypot(cx, cy) + (nz - 0.5) * 18)
col = mix(col, hexc(0x5a3120), bark); h = h + 0.3 * bark
col = mix(col, col * np.array([0.7, 0.62, 0.72]), smooth(50, 80, cy + cx * 0.4 + (nz - 0.5) * 120))
put(1536, 0, shade(col, h, 5, 1.2, 0.3), h, 0.88, 5)
# 1: window: 2 x 3 panes, warm light, curtains, frost in the corners
u = (xx / 256.0) % 1.0; v = (yy / 170.67) % 1.0
pane = np.minimum(np.minimum(u, 1 - u) * 256, np.minimum(v, 1 - v) * 170.67)
glow = np.exp(-((cx / 250) ** 2 + ((cy - 60) / 230) ** 2)); nz = noise(512, 512, 2.2, 1, 1, 1, 33)
col = ramp(tones(np.clip(glow * 0.9 + 0.3 * (nz - 0.5), 0, 0.99), 4, 0.25), [(0, hexc(0xc7601d)), (0.5, hexc(0xf9a838)), (1, hexc(0xffe9a0))])
frost = smooth(0.62, 0.68, noise(512, 512, 1.8, 1, 1, 3, 34) + 0.42 * smooth(60, 8, pane) * smooth(0.35, 0.9, v))
col = mix(col, hexc(0xfff3dc), frost * 0.6)
cur = smooth(205, 213, np.abs(cx) + 16 * np.sin(yy / 46))
col = mix(col, hexc(0xb23a2a), cur * 0.85)
bar = smooth(13, 10, pane); col = mix(col, hexc(0x5a3120), bar)
put(1536, 512, col, 0.4 + 0.5 * bar, 0.35 + 0.4 * bar, 6, e=(1 - bar) * (0.62 + 0.38 * glow) * (1 - 0.6 * cur))
# 2: 4 x 4 colour swatches of 128 px
SW = [0x3a3d4a, 0xd6a03c, 0xd22a2f, 0x98182a, 0x35894c, 0x205a3a, 0x2f69cc, 0xf5ecda, 0xf4801f, 0x24202c, 0xf8cf4c, 0x8244ac, 0x7a4a2e, 0xffd98c, 0xff7f1e, 0xa6cff2]
for i, c in enumerate(SW):
    y, x = 1536 + (i // 4) * 128, 1024 + (i % 4) * 128
    n1 = tones(noise(128, 128, 2.2, 1, 1, 1, 300 + i), 3, 0.25)
    put(y, x, hexc(c) * (0.86 + 0.26 * n1)[..., None], 0.5 + 0 * n1, {0: 0.5, 1: 0.35, 10: 0.35, 15: 0.15}.get(i, 0.7), 2, e=np.full((128, 128), {13: 1.0, 14: 1.0}.get(i, 0.0)))
# 3: cloth, 256 px each: red knit, plaid quilt, rug, burlap
def knit(c0, c1, stripes, soft=0.25):
    y, x = np.mgrid[0:256, 0:256].astype(float)
    s = np.abs(((x / 32) % 1) - 0.5) * 2; st = np.abs(((y / 32 + s * 0.55) % 1) - 0.5) * 2
    h = smooth(0.0, 0.5, st) * smooth(1.0, 0.8, s)
    k = stripes(x, y)[..., None]; return (np.asarray(c0) * (1 - k) + np.asarray(c1) * k) * (1 - soft + soft * h)[..., None], h
c, h = knit(hexc(0xd2282d), hexc(0xf7ecdd), lambda x, y: (((y // 32) % 4) == 3).astype(float)); put(1536, 1536, c, h, 0.95, 4)
c, h = knit(hexc(0x2f66a4), hexc(0xf5e0b0), lambda x, y: np.clip(((x // 32) % 4 == 1) * 0.5 + ((y // 32) % 4 == 1) * 0.5, 0, 1), 0.1); put(1536, 1792, c, h, 0.95, 2)
c, h = knit(hexc(0xa8322c), hexc(0xeec060), lambda x, y: ((np.abs(x - 128) + np.abs(y - 128)) // 24 % 3 == 0).astype(float), 0.1); put(1792, 1536, c, h, 0.95, 2)
c, h = knit(hexc(0xb58f5c), hexc(0xcfa972), lambda x, y: ((x // 32 + y // 32) % 2), 0.2); put(1792, 1792, c, h, 0.95, 4)

def normal(h, d):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * d * 0.5; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * d * 0.5
    n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)   # OpenGL (+Y up)
    return n * 0.5 + 0.5

def save(name, rgb, a=None):
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=a is not None)
    px = np.ones((h, w, 4), np.float32); px[..., :3] = np.clip(rgb, 0, 1)
    if a is not None: px[..., 3] = np.clip(a, 0, 1)
    im.alpha_mode = "CHANNEL_PACKED" if a is not None else "NONE"
    im.pixels.foreach_set(px[::-1].ravel()); im.filepath_raw = os.path.join(OUT, name + ".png"); im.file_format = "PNG"; im.save()

save("snow_atlas_albedo", albedo)
save("snow_atlas_normal", normal(height, depth))
save("snow_atlas_mask", np.stack([emis, rough, snowm], -1))

# --- cobbles (1024, tiles both ways, 2.5 m) -------------------------------------------------------------------
M = 1024
gap, tone, pl = stones(M, M, 9, 9, 71, 0.55)
n = noise(M, M, 2.0, 1, 1, 3, 72)
h = smooth(1, 26, gap) ** 0.7 * (0.72 + 0.28 * tone) * (0.88 + 0.12 * n)
save("snow_cobble_albedo", paint_stone(gap, tone, pl * 0.8, n, STONE, hexc(0x423b4c), 12), h)
save("snow_cobble_normal", normal(h, 10))

# --- painted rock (1024, tiles both ways): big buttresses, each with a lit and a shaded face, stepped by strata --------
yy, xx = np.mgrid[0:M, 0:M].astype(float); r = np.random.default_rng(83)
wob = noise(M, M, 2.2, 1, 1, 1, 81) - 0.5; brush = noise(M, M, 1.7, 1, 1, 6, 82) - 0.5
d1 = np.full((M, M), 1e9); val = np.zeros((M, M)); face = np.zeros((M, M))
for b in range(4):
    for a in range(3):
        x0 = (a + 0.5 * (b % 2) + r.uniform(0.15, 0.85)) / 3 * M; y0 = (b + r.uniform(0.2, 0.8)) / 4 * M
        lean = r.uniform(-0.25, 0.45); wide = r.uniform(0.8, 1.25)
        dx = (xx + wob * 230 + brush * 26 - x0 + M / 2) % M - M / 2; dy = (yy + wob * 170 - y0 + M / 2) % M - M / 2
        u = (dx + dy * lean) / wide; d = np.maximum(np.abs(u), np.abs(dy) * 0.95 + np.abs(u) * 0.3); m = d < d1
        d1 = np.where(m, d, d1); val = np.where(m, r.uniform(-0.5, 0.5), val); face = np.where(m, smooth(-7, 7, u + r.uniform(-40, 40)), face)
edges = np.array([0, 0.17, 0.42, 0.55, 0.83, 1.0]); y = ((yy + wob * 200 + brush * 18) / M + face * 0.035) % 1.0   # uneven beds, stepping at each arris
k = np.clip(np.searchsorted(edges, y, "right") - 1, 0, 4); t = (y - edges[k]) * M; up = (edges[k + 1] - y) * M
bed = np.array([0.35, -0.30, 0.5, -0.05, -0.5])[k]
v = 0.66 - 0.30 * face + 0.13 * val + 0.09 * bed
v -= 0.17 * smooth(46, 34, t + brush * 40)          # the bed above throws a broad shadow
v += 0.15 * smooth(30, 22, up + brush * 34)         # its own lip catches the light
v += 0.05 * (tones(noise(M, M, 1.9, 2, 5, 3, 86), 3, 0.15) - 0.5)
hh = 0.45 + 0.25 * val - 0.2 * face + 0.35 * smooth(60, 10, up) - 0.25 * smooth(50, 20, t)
save("rock_paint", np.stack([blur(np.clip(v, 0, 1), 0.8), tones(noise(M, M, 2.3, 1, 1, 1, 87), 3, 0.3), blur(hh, 3)], -1))
print("atlas done")
