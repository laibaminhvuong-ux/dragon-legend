# Landmark surface textures (original, painted by this script; no photo input): 16 tiling gouache materials in a 4x4 sheet,
# imported as Texture2DArrays. World size of a tile: 3 m. Look: 90s anime background painting, flat tones, brushy edges.
#   lm_paint.png   colour factor x 0.625 (so 159/255 = "the builder's own tint"), sRGB-coded
#   lm_relief.png  r,g normal, b roughness offset (0.5 = none)
# Layer order = LandmarkKit.KINDS.
# Run: ~/.local/bin/blender -b --factory-startup -P tools/blender/lm_paint.py -- godot/assets/models/landmarks
import sys, os, struct, zlib
import numpy as np
OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1]); os.makedirs(OUT, exist_ok=True)
S = 512
Y, X = np.mgrid[0:S, 0:S].astype(float)

def noise(seed, beta=1.8, ax=1.0, ay=1.0, lo=0.0):
    """Periodic 1/f noise, 0..1. ax/ay > 1 = finer along that axis."""
    r = np.random.default_rng(seed)
    fy = np.fft.fftfreq(S)[:, None] * S / ay; fx = np.fft.rfftfreq(S)[None, :] * S / ax
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1e9
    n = np.fft.irfft2(np.fft.rfft2(r.standard_normal((S, S))) * f ** -beta * (f >= lo), s=(S, S))
    return np.clip((n - n.mean()) / (n.std() + 1e-9) * 0.2 + 0.5, 0, 1)
def blur(a, r):
    fy = np.fft.fftfreq(S)[:, None]; fx = np.fft.rfftfreq(S)[None, :]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (fx * fx + fy * fy)), s=(S, S))
def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def tones(t, n, soft=0.2):
    x = np.clip(t, 0, 0.9999) * n; f = x - np.floor(x); return (np.floor(x) + sm(0.5 - soft, 0.5 + soft, f)) / n
def tint(v, warm):   # value + a warm/cool drift (-1..1)
    return v[..., None] * (1 + warm[..., None] * np.array([0.10, 0.0, -0.13]))
def wrapd(a, n): return (a + n / 2) % n - n / 2

def cells(nx, ny, seed, stagger=0.5, jit=0.0, gap=5.0, wob=3.0, roundness=10.0):
    """Coursed blocks: distance to the joint (px), per-block random, local coords -1..1."""
    r = np.random.default_rng(seed)
    yy = Y + (noise(seed + 1, 2.0, 1, 1, 3) - 0.5) * wob * 4; xx = X + (noise(seed + 2, 2.0, 1, 1, 3) - 0.5) * wob * 4
    h = S / ny; row = np.floor(yy / h).astype(int) % ny
    w = S / nx; off = (np.arange(ny) % 2) * stagger * w + r.uniform(-1, 1, ny) * jit * w * 0.3
    xs = xx - off[row]; col = np.floor(xs / w).astype(int) % nx
    cut = r.uniform(-0.5, 0.5, (ny, nx)) * jit * w      # vertical joints wander per block
    fx = xs % w; lo = cut[row, col]; hi = cut[row, (col + 1) % nx]
    left = fx - lo; right = w + hi - fx
    shift = np.where(left < 0, -1, np.where(right < 0, 1, 0)); col = (col + shift) % nx
    dx = np.minimum(np.abs(left), np.abs(right)); fy = yy % h; dy = np.minimum(fy, h - fy)
    q = np.stack([np.maximum(roundness - dx, 0), np.maximum(roundness - dy, 0)]); d = roundness - np.hypot(*q)
    d = np.where((dx > roundness) & (dy > roundness), np.minimum(dx, dy), d)
    return d, r.uniform(0, 1, (ny, nx))[row, col], fy / h * 2 - 1, r.uniform(0, 1, (ny, nx))[row, col]

def strokes(seed, k=0.10):   # broad brush: three flat tones
    n = tones(noise(seed, 2.1, 1.0, 2.2, 1) * 0.6 + noise(seed + 5, 1.7, 2, 5, 4) * 0.4, 4, 0.25); return 1 + (n - 0.45) * k * 2

L = {}
def out(name, v, h, warm=None, rough=0.5, depth=5.0): L[name] = (tint(v, noise(len(L) * 7 + 900, 2.2) * 2 - 1 if warm is None else warm), h, np.broadcast_to(rough, (S, S)), depth)

# 0 plaster: broad strokes, a few trowel edges and chips
n = noise(11, 2.0, 1, 1.6, 1); e = sm(0.018, 0.004, np.abs(noise(12, 2.0, 1, 1, 2) - 0.5)) * sm(0.52, 0.62, noise(13, 2.2))
out("plaster", strokes(14, 0.07) * (1 - 0.10 * e), 0.5 + 0.25 * n - 0.25 * e, rough=0.55, depth=3)
# 1 fitted stone blocks: a lit top edge, a shadow foot, a tone per block
d, t, fy, t2 = cells(4, 6, 21, 0.5, 0.45, 6, 2.5, 16)
n = noise(22, 1.8, 2, 2, 3); body = sm(3, 9, d)
v = 0.86 + 0.26 * tones(t, 4, 0.4) + 0.12 * (tones(n, 3) - 0.5); v *= 1 + 0.13 * sm(-0.45, -0.75, fy + (n - .5) * .6) - 0.14 * sm(0.4, 0.7, fy + (n - .5) * .6)
out("stone", v * body + 0.52 * (1 - body), sm(2, 16, d) * 0.85 + 0.12 * n, warm=(t2 * 2 - 1) * 0.55, rough=0.6, depth=8)
# 2 brick
d, t, fy, t2 = cells(8, 16, 31, 0.5, 0.06, 3, 0.8, 5); n = noise(32, 1.6, 3, 3, 4); body = sm(1.5, 4, d)
v = (0.84 + 0.30 * tones(t, 4, 0.4) + 0.10 * (n - 0.5)) * (1 + 0.10 * sm(-0.2, -0.7, fy) - 0.12 * sm(0.2, 0.7, fy))
out("brick", v * body + 1.12 * (1 - body), sm(1, 6, d) * 0.9 + 0.1 * n, warm=(t2 * 2 - 1) * 0.6 * body - 0.6 * (1 - body), rough=0.6, depth=5)
# 3 planks: 8 boards running along v (upright)
b = np.floor(X / 64).astype(int); r = np.random.default_rng(41); bt = r.uniform(0, 1, 8)[b]; fx = X % 64; dx = np.minimum(fx, 63 - fx)
jo = r.uniform(0, S, 8)[b]; dj = np.abs(wrapd(Y - jo, S)); d = np.minimum(dx, dj)
bt = np.where(((Y - jo) % S) < S * 0.52, bt, 1 - bt); dj = np.minimum(dj, np.abs(wrapd(Y - jo - S * 0.52, S))); d = np.minimum(dx, dj)
g = tones(noise(42, 1.7, 14, 1.0, 3), 5, 0.2); line = sm(0.03, 0.008, np.abs(noise(43, 1.8, 12, 1.2, 3) - 0.5)); body = sm(1.5, 4.5, d)
nail = np.zeros((S, S))
for k in (12, 52): nail = np.maximum(nail, sm(4, 2.4, np.hypot(fx - k, dj - 11)))
v = (0.84 + 0.24 * bt + 0.22 * (g - 0.5)) * (1 - 0.22 * line) * (1 + 0.12 * sm(8, 4, fx) - 0.12 * sm(54, 60, fx))
out("plank", (v * body + 0.42 * (1 - body)) * (1 - 0.5 * nail), sm(0, 7, d) * 0.7 + 0.2 * g - 0.15 * line, warm=(bt * 2 - 1) * 0.6, rough=0.58, depth=6)
# 4 timber: one carved beam's grain along v
g = tones(noise(51, 1.8, 9, 1.0, 2), 5, 0.22); line = sm(0.03, 0.006, np.abs(noise(52, 1.9, 8, 1.0, 2) - 0.5))
out("timber", (0.88 + 0.30 * (g - 0.35)) * (1 - 0.25 * line), 0.4 + 0.4 * g - 0.3 * line, rough=0.55, depth=4)
# 5 roof tiles: overlapping rounded tongues, 10 across, 9 rows; v grows down the roof
nx, ny = 10, 9; h = S / ny; w = S / nx; best = np.zeros((S, S)); hh = np.zeros((S, S)); vv = np.full((S, S), 0.5); rr = np.random.default_rng(61); tn = rr.uniform(0, 1, (ny, nx)); tw = np.zeros((S, S))
for row in range(-1, ny + 2):         # later (lower) rows are drawn first: the upper row's tongue lies over the next one
    pass
for row in range(ny + 1, -3, -1):
    y0 = row * h; ly = (Y - y0) / h; ox = (row % 2) * 0.5 * w; lx = (((X - ox) % w) / w - 0.5) * 2; c = np.floor((X - ox) / w).astype(int) % nx
    edge = 1.45 - 0.42 * np.abs(lx) ** 2.4                 # tongue tip
    m = (ly >= 0) & (ly < edge); t = tn[row % ny][c]
    dd = np.minimum((edge - ly) * h, (1 - np.abs(lx)) * w * 0.5)
    val = (0.84 + 0.26 * tones(t, 4, 0.4)) * (1 + 0.16 * sm(0.55, 0.2, np.abs(lx + 0.25)) - 0.14 * sm(0.45, 0.95, lx)) * (0.55 + 0.45 * sm(0.0, 5.0, dd))
    val = val * (0.62 + 0.38 * sm(0.42, 0.62, ly))         # under the tile above: shadow
    vv = np.where(m, val, vv); hh = np.where(m, 0.25 + 0.55 * ly / 1.45 + 0.2 * (1 - lx * lx), hh); tw = np.where(m, t, tw)
out("tile", vv, hh, warm=(tw * 2 - 1) * 0.5, rough=0.42, depth=9)
# 6 thatch: straw bundles along v in overlapping courses
n = noise(71, 1.5, 22, 2.2, 6); c = (Y / S * 5 + (noise(72, 2.0, 3, 1, 2) - .5) * 0.5) % 1.0
v = (0.80 + 0.5 * (tones(n, 4, 0.3) - 0.35)) * (1.12 - 0.42 * sm(0.80, 1.0, c) - 0.25 * sm(0.14, 0.0, c))
out("thatch", v, 0.5 * n + 0.5 * c, rough=0.7, depth=8)
# 7 metal panels: 3 m x 1.5 m plates, seams, rivets, soft streaks
px = np.minimum(X % 256, 255 - X % 256); y2 = (Y + 0) % 256; py = np.minimum(y2, 255 - y2); d = np.minimum(px, py); r = np.random.default_rng(81)
t = r.uniform(0, 1, (2, 2))[(Y // 256).astype(int), (X // 256).astype(int)]; riv = np.zeros((S, S))
g64 = lambda a: np.abs((a + 21.33) % 42.667 - 21.33)
riv = np.maximum(sm(4.5, 3, np.hypot(px - 13, g64(Y - 21))), sm(4.5, 3, np.hypot(py - 13, g64(X - 21))))
st = noise(82, 1.9, 6, 1, 2); v = (0.93 + 0.10 * t + 0.10 * (tones(st, 3) - 0.5)) * (1 - 0.42 * sm(3.2, 1.2, d)) * (1 + 0.10 * sm(4, 6, d) * sm(12, 8, d)); v = v * (1 + 0.2 * riv)
out("panel", v, 0.5 * sm(1, 5, d) + 0.4 * riv + 0.03 * st, warm=(st - 0.5) * 0.7, rough=0.42, depth=6)
# 8 enamel: smooth painted shell with a faint brush sheen
out("enamel", 1 + (tones(noise(91, 2.2, 1, 3, 1), 4, 0.35) - 0.45) * 0.09, noise(92, 2.4) * 0.2, rough=0.40, depth=1.5)
# 9 gold: smooth and warm, long soft brush bands (small mottles read as animal skin on a big dome)
n = noise(101, 2.3, 1, 2.0, 1); out("gold", 0.97 + 0.12 * (tones(n, 3, 0.4) - 0.4), n * 0.3, warm=(n - 0.5) * 0.5, rough=0.40, depth=1.5)
# 10 rough rock: painted planes and cracks
a = noise(111, 2.0, 1, 1.5, 1); b = noise(112, 1.7, 1, 2.4, 3); cr = sm(0.02, 0.004, np.abs(noise(113, 1.9, 1, 1, 2) - 0.5)) * sm(0.45, 0.6, noise(114, 2.0))
v = 0.70 + 0.55 * tones(a * 0.6 + b * 0.4, 5, 0.16); out("rock", v * (1 - 0.35 * cr), 0.7 * a + 0.4 * b - 0.4 * cr, warm=(a - .5) * 1.6, rough=0.68, depth=12)
# 11 leaves: clumps of dabs, light on top
r = np.random.default_rng(121); v = np.full((S, S), 0.62); hh = np.zeros((S, S))
for i in range(620):
    cx, cy, s, a = r.uniform(0, S), r.uniform(0, S), r.uniform(11, 23), r.uniform(-0.9, 0.9); k = i / 620
    if True:
        dx = wrapd(X - cx, S); dy = wrapd(Y - cy, S); u = (dx * np.cos(a) + dy * np.sin(a)) / s; w2 = (-dx * np.sin(a) + dy * np.cos(a)) / (s * 0.62)
        q = u * u + w2 * w2; m = q < 1; v = np.where(m, (0.66 + 0.5 * k + r.uniform(-.08, .08)) * (1 + 0.16 * sm(0.1, -0.5, w2)), v); hh = np.where(m, k + 0.4 * (1 - q), hh)
out("leaf", v, hh * 0.6, warm=(noise(122, 2.0) - .5) * 1.6, rough=0.62, depth=7)
# 12 paving: 1.5 m square slabs with worn corners
d, t, fy, t2 = cells(2, 2, 131, 0.0, 0.0, 4, 0.7, 10); n = noise(132, 1.9, 1, 1, 2); body = sm(2, 5, d); cr = sm(0.012, 0.003, np.abs(noise(133, 2.0, 1, 1, 1) - 0.5)) * sm(0.6, 0.7, noise(134, 2.0))
v = (0.93 + 0.14 * t + 0.10 * (tones(n, 4) - 0.5)) * (1 + 0.08 * sm(5, 8, d) * sm(16, 11, d)) * (1 - 0.2 * cr)
out("paving", v * body + 0.60 * (1 - body), sm(1, 9, d) * 0.7 + 0.1 * n - 0.1 * cr, warm=(t2 * 2 - 1) * 0.3, rough=0.55, depth=5)
# 13 ice / crystal: facets
r = np.random.default_rng(141); p = r.uniform(0, S, (26, 2)); ds = np.stack([np.hypot(wrapd(X - a, S), wrapd(Y - b, S) * 0.6) for a, b in p]); o = np.sort(ds, 0); i = ds.argmin(0); d = o[1] - o[0]
v = 0.84 + 0.30 * r.uniform(0, 1, 26)[i] + 0.35 * sm(5, 1, d); out("crystal", v, sm(0, 30, d) * 0.6, warm=-0.4 * np.ones((S, S)), rough=0.25, depth=6)
# 14 shell: alien plaster, long soft ribs along v and pores
rib = np.abs(np.sin(X / S * np.pi * 6)); n = noise(151, 1.7, 1, 1, 6); po = sm(0.70, 0.80, noise(152, 1.2, 1, 1, 14))
out("shell", (0.93 + 0.10 * sm(0.1, 0.6, rib) + 0.05 * (tones(n, 3) - .5)) * (1 - 0.16 * po), 0.55 * rib ** 0.5 + 0.05 * n - 0.15 * po, rough=0.45, depth=5)
# 15 concrete: form boards, faint stains (a crack would repeat every 3 m)
fm = np.minimum(Y % 128, 127 - Y % 128); st = noise(161, 1.8, 7, 1, 2); n = noise(164, 2.2, 1, 1, 1)
v = (0.95 + 0.12 * (tones(n, 4, 0.3) - 0.5) - 0.05 * sm(0.55, 0.8, st)) * (1 - 0.16 * sm(3, 1, fm)); out("concrete", v, 0.5 + 0.15 * n - 0.15 * sm(3, 1, fm), rough=0.66, depth=5)

col = np.zeros((4 * S, 4 * S, 3)); rel = np.zeros((4 * S, 4 * S, 3))
for i, (name, (c, h, ro, depth)) in enumerate(L.items()):
    h = blur(np.asarray(h, float), 0.8); c = c / c.reshape(-1, 3).mean(0) if name != "leaf" else c / c.mean()      # mean = the tint
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * depth; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * depth
    nn = np.stack([-gx, gy, np.ones_like(gx)], -1); nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
    r0, c0 = divmod(i, 4); s = (slice(r0 * S, r0 * S + S), slice(c0 * S, c0 * S + S))
    col[s] = np.clip(c * 0.625, 0, 1); rel[s] = np.stack([nn[..., 0] * .5 + .5, nn[..., 1] * .5 + .5, ro], -1)
print("KINDS", list(L))

def save(name, a, levels):
    """8-bit RGB PNG. levels: fewer steps pack far smaller, and the game's block compression keeps no more."""
    p = np.round(np.round(a * levels) / levels * 255).astype(np.uint8); left = p.copy(); left[:, 1:] -= p[:, :-1]; up = p.copy(); up[1:] -= p[:-1]
    row = lambda k, q: np.hstack([np.full((len(q), 1), k, np.uint8), q.reshape(len(q), -1)])
    z = min((zlib.compress(row(k, q).tobytes(), 9) for k, q in ((0, p), (1, left), (2, up))), key=len)
    chunk = lambda n, d: struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    with open(os.path.join(OUT, name + ".png"), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", p.shape[1], p.shape[0], 8, 2, 0, 0, 0)) + chunk(b"IDAT", z) + chunk(b"IEND", b""))
save("lm_paint", col, 63); save("lm_relief", rel, 42)
