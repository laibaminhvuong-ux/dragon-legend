# Original combat-effect flipbooks, drawn as distance fields so the shaders can cut hard, crisp colour bands at any size.
#   fx_sprites.png 2048 (8x8 cells of 256): R shape field (0.5 = edge, +-0.25 cell units), G light tone, B ink lines
#     row 0,1 smoke puffs that billow and break into crescents (8 frames) · 2 impact stars (2 x 4 frames) · 3 flame wisp (8)
#     row 4 rocks (8 kinds) · 5 streaks (4 kinds) + lightning (4 kinds) · 6 brush shock ring (8) · 7 rolling ground dust (8)
#   fx_aura.png 1024x2048 (4x4 cells of 256x512 = 2.2 x 4.4 m, 16 frames looping): R flame field (+-0.2 m), G inner flame, B rising streaks
#   fx_aura_calm.png 1024 (4x2 cells, 8 frames looping): the same for calm forms
#   fx_crack.png 512 RGBA: ground crack decal
# Only numpy. Run: ~/.local/bin/blender -b --factory-startup -t 4 -P tools/blender/fx_sheets.py -- godot/assets/fx [sprites|aura|crack]
# (or plain python3 with numpy: python3 tools/blender/fx_sheets.py -- godot/assets/fx)
import numpy as np, zlib, struct, sys, os, math
args = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(args[0]); ONLY = args[1] if len(args) > 1 else ""
F = np.float32

def png(name, img):
    h, w, c = img.shape
    raw = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    up = raw.copy(); up[1:] = raw[1:] - raw[:-1]   # "up" filter: smooth fields pack well
    rows = np.concatenate([np.full((h, 1), 2, np.uint8), up.reshape(h, -1)], axis=1).tobytes()
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(os.path.join(OUT, name), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
    print("wrote", name, img.shape)

def grid(w, h, x0, x1, y0, y1):
    x = x0 + (np.arange(w) + .5) / w * (x1 - x0); y = y1 - (np.arange(h) + .5) / h * (y1 - y0)
    return np.meshgrid(x.astype(F), y.astype(F))

def circles(X, Y, cs):
    """Union of circles (x, y, r): signed distance, positive inside."""
    out = np.full(X.shape, -9, F)
    for x, y, r in cs:
        if r > 0.002: np.maximum(out, r - np.hypot(X - x, Y - y), out=out)
    return out

def poly(X, Y, pts):
    """Signed distance to a closed polygon, positive inside."""
    pts = np.asarray(pts, F); d = np.full(X.shape, 9, F); inside = np.zeros(X.shape, bool)
    for (ax, ay), (bx, by) in zip(pts, np.roll(pts, -1, 0)):
        ex, ey = bx - ax, by - ay; t = np.clip(((X - ax) * ex + (Y - ay) * ey) / (ex * ex + ey * ey + 1e-9), 0, 1)
        np.minimum(d, np.hypot(X - ax - ex * t, Y - ay - ey * t), out=d)
        cond = (ay > Y) != (by > Y)
        inside ^= cond & (X < (bx - ax) * (Y - ay) / (by - ay + 1e-12) + ax)
    return np.where(inside, d, -d)

def tongue(b, c, t, w, n=30, sharp=1.25, belly=.3):
    """A flame tongue: quadratic curve b -> c -> t, widest near `belly`, needle tip."""
    out = []
    for i in range(n):
        u = i / (n - 1); q = (1 - u) ** 2 * np.array(b) + 2 * u * (1 - u) * np.array(c) + u * u * np.array(t)
        k = (min(1, u / belly) ** .6 if u < belly else (1 - (u - belly) / (1 - belly)) ** sharp)
        out.append((q[0], q[1], w * k))
    return out

field = lambda sd, rng: np.clip(.5 + sd / (2 * rng), 0, 1)
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

# ------------------------------------------------------------------------------------------------------- sprites
def billow(X, Y, balls, eat):
    """Overlapping cel-shaded balls (x, y, r, z). `eat` 0..1 hollows each ball from below-right into a crescent."""
    best = np.full(X.shape, -9, F); second = best.copy(); sd = best.copy(); soft = np.zeros(X.shape, F); K = 13.0
    for i, (x, y, r, z) in enumerate(balls):
        d = np.hypot(X - x, Y - y); s = r - d
        hgt = np.where(d < r, np.sqrt(np.maximum(r * r - d * d, 0)), -2.5 * (d - r))   # falls away outside: smooth folds between balls
        soft += np.exp(K * np.clip(z + hgt, -2, 2))
        if eat > 0:
            e = min(1.0, eat * (0.8 + .45 * ((i * 7) % 5) / 4))
            a = math.atan2(y - .1, x + .001) + .5 * math.sin(i * 2.3)
            hx, hy = x - math.cos(a) * r * (1.25 - 1.05 * e), y - math.sin(a) * r * (1.25 - 1.05 * e)
            s = np.minimum(s, np.hypot(X - hx, Y - hy) - r * (.35 + .75 * e))
        np.maximum(sd, s, out=sd)
        h = np.where(s > 0, z + hgt, -9); second = np.where(h > best, best, np.maximum(second, h)); best = np.maximum(best, h)
    h = np.log(soft) / K; gy, gx = np.gradient(h, 2 / X.shape[0]); gy = -gy; ln = np.sqrt(gx * gx + gy * gy + 1)
    tone = (-gx * -.42 + -gy * .74 + .52) / ln
    ink = np.where((second > -5) & (best > -5), 1 - smooth(0, .035, best - second), 0)
    return field(sd, .25), np.clip(tone * .5 + .5, 0, 1), ink

def sprites():
    C = 256; img = np.zeros((C * 8, C * 8, 3), F); X, Y = grid(C, C, -1, 1, -1, 1)
    def put(r, c, a, g=None, b=None):
        cell = img[r * C:(r + 1) * C, c * C:(c + 1) * C]
        edge = np.minimum(np.minimum(X + 1, 1 - X), np.minimum(Y + 1, 1 - Y))   # nothing bleeds into the next cell
        cell[..., 0] = np.minimum(a, field(edge - .03, .25)); cell[..., 1] = .75 if g is None else g; cell[..., 2] = 0 if b is None else b
    for v in (0, 1):
        rs = np.random.RandomState(11 + v * 9); n = 9
        base = [(0, -.02, .42, .3)]
        for i in range(n):
            a = i / n * math.tau + rs.uniform(-.2, .2); q = rs.uniform(.38, .52); base.append((math.cos(a) * q, math.sin(a) * q * .92, rs.uniform(.2, .34), rs.uniform(-.1, .28)))
        for k in range(8):
            g = [.5, .78, .93, 1, 1.03, 1.06, 1.08, 1.1][k]; e = [0, 0, 0, .15, .38, .6, .8, .95][k]
            put(v, k, *billow(X, Y, [(x * g, y * g + .02 * k - .06, r * (g if k < 4 else 1 - .06 * (k - 4)), z) for x, y, r, z in base], e))
    for v in (0, 1):
        rs = np.random.RandomState(5 + v); n = 9 + v * 3
        ang = (np.arange(n) + rs.uniform(-.28, .28, n)) / n * math.tau; ln = rs.uniform(.5, .95, n); ln[rs.permutation(n)[:3]] = .95
        mid = rs.uniform(.17, .27, n)
        def star(k_len, k_mid):
            p = []
            for i in range(n):
                a2 = (ang[i] + ang[(i + 1) % n] + (math.tau if i == n - 1 else 0)) / 2
                p += [(math.cos(ang[i]) * ln[i] * k_len, math.sin(ang[i]) * ln[i] * k_len), (math.cos(a2) * mid[i] * k_mid, math.sin(a2) * mid[i] * k_mid)]
            return poly(X, Y, p)
        full = star(1, 1)
        put(2, v * 4 + 0, field(np.maximum(star(.62, 1.7), .36 - np.hypot(X, Y)), .25))
        put(2, v * 4 + 1, field(star(1, 1.35), .25))
        put(2, v * 4 + 2, field(np.minimum(full, np.hypot(X, Y) - .20), .25))
        put(2, v * 4 + 3, field(np.minimum(full + .015, np.hypot(X, Y) - .46), .25))
    for k in range(8):
        ph = k / 8 * math.tau; b = .22 * math.sin(ph); w = [.2, .3, .36, .36, .32, .26, .19, .12][k]
        cs = tongue((0, -.62), (.32 * math.cos(ph), .1), (b, .92), w, 40, 1.5, .25)
        cs += tongue((.05, -.5), (.42 * math.sin(ph + 1), -.1), (.34 * math.sin(ph + .8), .42), w * .62, 24, 1.3)
        if k > 3: cs += tongue((b * .5, .25), (b, .5), (b * 1.6 + .1, .95), w * .4, 20)
        sd = circles(X, Y, cs)
        if k > 4: sd = np.minimum(sd, np.hypot(X + .1, Y + .1 - .12 * k + .45) - .1 * (k - 3))
        put(3, k, field(sd, .25))
    for k in range(8):
        rs = np.random.RandomState(40 + k); n = rs.randint(6, 9); a = np.sort((np.arange(n) + rs.uniform(-.3, .3, n)) / n * math.tau)
        r = rs.uniform(.6, .92, n); sq = rs.uniform(.65, 1)
        sd = poly(X, Y, [(math.cos(t) * q, math.sin(t) * q * sq) for t, q in zip(a, r)])
        s = rs.uniform(-.5, .5, (4, 2)); s[0] = (-.35, .45); s[1] = (.4, -.4); tones = [.95, .22, .62, .45]
        d = np.stack([np.hypot(X - x, Y - y) for x, y in s]); o = np.sort(d, 0); tone = np.asarray(tones, F)[d.argmin(0)]
        put(4, k, field(sd, .25), tone, np.maximum(1 - smooth(.0, .07, o[1] - o[0]), 1 - smooth(.03, .10, sd)))
    for k in range(4):
        rs = np.random.RandomState(60 + k); sd = np.full(X.shape, -9, F)
        parts = [[(-.95, .95, .5)], [(-.95, .35, .42), (.45, .95, .22)], [(-.9, .9, .34), (-.4, .6, .2)], [(-.95, -.1, .3), (-.2, .95, .46)]][k]
        for j, (x0, x1, w) in enumerate(parts):
            t = np.clip((X - x0) / (x1 - x0), 0, 1); wid = w * (np.minimum(t / .72, 1) ** .9) * (np.minimum((1 - t) / .28, 1) ** .55)
            yc = (.42 * (j if k == 2 else 0)) * (1 if j % 2 else -1)
            np.maximum(sd, np.where((X > x0) & (X < x1), wid - np.abs(Y - yc), -.2), out=sd)
        put(5, k, field(sd, .5))
        m = 9; px = np.linspace(-.95, .95, m); py = rs.uniform(-.55, .55, m) * np.where(np.arange(m) % 2 == 0, 1, -1) * .9; py[0] = py[-1] = 0
        sd = np.full(X.shape, -9, F)
        def seg(ax, ay, bx, by, w0, w1):
            ex, ey = bx - ax, by - ay; t = np.clip(((X - ax) * ex + (Y - ay) * ey) / (ex * ex + ey * ey), 0, 1)
            np.maximum(sd, w0 + (w1 - w0) * t - np.hypot(X - ax - ex * t, Y - ay - ey * t), out=sd)
        W = lambda i: .085 * math.sin(math.pi * min(.97, (i + .35) / m)) + .012
        for i in range(m - 1): seg(px[i], py[i], px[i + 1], py[i + 1], W(i), W(i + 1))
        for i in (2, 5): seg(px[i], py[i], px[i] + .22, py[i] * 1.0 + (.42 if py[i] > 0 else -.42), .045, .004)
        put(5, 4 + k, field(sd, .25))
    TH = np.arctan2(Y, X); RR = np.hypot(X, Y)
    wob = sum(np.sin(TH * q + p) * a for q, p, a in ((3, .4, .4), (5, 1.7, .3), (9, 2.9, .3), (17, .8, .22), (31, 2.2, .14)))
    for k in range(8):
        th = [.17, .15, .125, .1, .075, .055, .035, .018][k] * (1 + .55 * wob) - [0, 0, .005, .012, .02, .024, .026, .022][k] * (1 + np.sin(TH * 6 + k * .2) + np.sin(TH * 11 + 2))
        put(6, k, field(th - np.abs(RR - .76 - .015 * wob), .25))
    rs = np.random.RandomState(77)
    roll = [(-.78 + i * .13 + rs.uniform(-.04, .04), -.66 + .5 * math.sin((i + .5) / 13 * math.pi) * rs.uniform(.35, 1), rs.uniform(.15, .27), rs.uniform(-.05, .2)) for i in range(13)]
    roll += [(-.35, -.62, .3, 0), (0, -.55, .36, .02), (.35, -.62, .3, 0)]
    for k in range(8):
        g = [.55, .8, .95, 1, 1.02, 1.04, 1.05, 1.06][k]; e = [0, 0, 0, .15, .35, .58, .78, .95][k]
        put(7, k, *billow(X, Y, [(x * g, (y + .75) * g * (1 + .04 * k) - .75, r * (g if k < 4 else 1 - .05 * (k - 4)), z) for x, y, r, z in roll], e))
    png("fx_sprites.png", img)

# ---------------------------------------------------------------------------------------------------------- aura
def width_at(y, calm):   # half width of the flame body round a 1.8 m fighter (m)
    ys = [0, .25, .7, 1.25, 1.7, 2.05, 2.3]; ws = [.36, .46, .5, .53, .46, .30, .1]
    return float(np.interp(y, ys, ws)) * (1.04 if calm else 1)

def aura(calm):
    n, cols, rows = (8, 4, 2) if calm else (16, 4, 4); CW, CH = 256, 512
    img = np.zeros((CH * rows, CW * cols, 3), F); X, Y = grid(CW, CH, -1.1, 1.1, -.2, 4.2)
    rs = np.random.RandomState(3 if not calm else 8); life = 8; gens = n // life
    # side tongues: (side, height on the body, phase) x generations of random size; crown tongues above the head
    side = [(s, y0, rs.randint(0, 8)) for s in (-1, 1) for y0 in np.linspace(.02, 1.65, 6 if not calm else 4)]
    crown = [(x0, rs.randint(0, 8)) for x0 in ((-.3, -.17, -.05, .06, .18, .3) if not calm else (-.2, 0, .2))]
    rnd = {}
    def R(key, lo, hi):
        if key not in rnd: rnd[key] = rs.uniform(0, 1)
        return lo + (hi - lo) * rnd[key]
    for f in range(n):
        body = []; hot = []; lines = np.full(X.shape, -9, F)
        for y in np.linspace(.0, 2.25, 40):
            w = width_at(y, calm) * (1 + .035 * math.sin(y * 5 - f / 8 * math.tau)); x = .03 * math.sin(y * 3.1 - f / 8 * math.tau)
            body.append((x, y, w)); hot.append((x, y, w - .075))
        for i, (s, y0, ph) in enumerate(side):
            u = ((f + ph) % life) / life; g = ((f + ph) // life) % gens; K = (i, g)
            env = math.sin(math.pi * min(1, u + .08)) ** .7; amp = .45 if calm else 1
            y = y0 + u * .62; w = width_at(min(y, 2.0), calm)
            L = (.75 + R(K + (1,), 0, .75)) * (.6 + .6 * u) * (.75 if calm else 1); outw = (.10 + R(K + (2,), 0, .17)) * amp
            b = (s * (w - .13), y - .1); c = (s * (w + outw), y + L * .32); t = (s * (max(.05, w * (1 - .16 * L)) + outw * .75 - .14 * max(0, y - 1.2)), y + L)
            W = (.13 + R(K + (3,), 0, .08)) * env
            body += tongue(b, c, t, W); hot += tongue((b[0], b[1]), (c[0] - s * .07, c[1] - .02), (t[0] - s * .06, t[1] - L * .3), W * .55)
            if u > .55 and not calm and i % 2 == 0:   # a tip breaks off and rises
                q = (u - .55) / .45; r = .045 * (1 - q) + .012
                body += tongue((t[0], t[1] + .1 + q * .25), (t[0] + s * .04, t[1] + .2 + q * .25), (t[0] - s * .03, t[1] + .36 + q * .3), r, 12)
        for i, (x0, ph) in enumerate(crown):
            u = ((f + ph) % life) / life; g = ((f + ph) // life) % gens; K = (100 + i, g)
            env = math.sin(math.pi * min(1, u + .1)) ** .6; L = (.95 + R(K + (1,), 0, .85)) * (.6 + .5 * u) * (.55 if calm else 1) * (1 - abs(x0) * .9)
            y = 1.72 + u * .4; sw = R(K + (2,), -.2, .2); W = (.15 + R(K + (3,), 0, .07)) * env
            body += tongue((x0, y), (x0 + sw, y + L * .45), (x0 * .55 - sw * .5, y + L), W, 36)
            hot += tongue((x0, y - .1), (x0 + sw * .9, y + L * .3), (x0 * .6 - sw * .2, y + L * .62), W * .55, 30)
        for i in range(9 if not calm else 6):   # thin streaks running up inside
            u = ((f * (1 if i % 2 else 2) + i * 3) % life) / life; x = -.38 + .76 * ((i * 5) % 9) / 8; y = .1 + u * 1.7 + .1 * (i % 3)
            np.maximum(lines, circles(X, Y, tongue((x, y), (x * 1.05, y + .2), (x * .93, y + .5), .02 * math.sin(math.pi * (u * .9 + .1)), 26, 1, .5)), out=lines)
        cell = img[(f // cols) * CH:(f // cols + 1) * CH, (f % cols) * CW:(f % cols + 1) * CW]
        a = circles(X, Y, body); edge = np.minimum(np.minimum(X + 1.1, 1.1 - X), 4.2 - Y); foot = Y + .10 + .03 * np.sin(X * 23 + f * math.tau / 8)
        a = np.minimum(np.minimum(a, edge - .02), foot)
        cell[..., 0] = field(a, .2); cell[..., 1] = field(np.minimum(circles(X, Y, hot), foot - .03), .2); cell[..., 2] = field(lines, .05)
    png("fx_aura_calm.png" if calm else "fx_aura.png", img)

# --------------------------------------------------------------------------------------------------------- crack
def crack():
    X, Y = grid(512, 512, -1, 1, -1, 1); rs = np.random.RandomState(21); sd = np.full(X.shape, -9, F)
    def seg(a, b, w0, w1):
        ex, ey = b[0] - a[0], b[1] - a[1]; t = np.clip(((X - a[0]) * ex + (Y - a[1]) * ey) / (ex * ex + ey * ey), 0, 1)
        np.maximum(sd, w0 + (w1 - w0) * t - np.hypot(X - a[0] - ex * t, Y - a[1] - ey * t), out=sd)
    def walk(p, a, w, length, depth):
        n = max(2, int(length / .11))
        for i in range(n):
            a2 = a + rs.uniform(-.55, .55); q = (p[0] + math.cos(a2) * length / n, p[1] + math.sin(a2) * length / n); w2 = w * (1 - (i + 1) / n) ** .8 if i == n - 1 else w * .84
            seg(p, q, w, max(.0015, w2))
            if depth and rs.rand() < .5: walk(q, a2 + rs.choice([-1, 1]) * rs.uniform(.5, 1.0), w2 * .65, length * .34, depth - 1)
            p, w = q, w2
    m = 11; rad = []
    for i in range(m):
        a = (i + rs.uniform(-.3, .3)) / m * math.tau; walk((math.cos(a) * .06, math.sin(a) * .06), a, .03, rs.uniform(.6, .88), 2); rad.append(a)
    for r0 in (.2, .42):   # broken plates round the point of impact
        for i in range(m):
            if rs.rand() < .8:
                a, b = rad[i], rad[(i + 1) % m] + (math.tau if i == m - 1 else 0); q = r0 * rs.uniform(.85, 1.2)
                c = ((a + b) / 2); pts = [(math.cos(t) * q * k, math.sin(t) * q * k) for t, k in ((a, 1), (c, 1.13), (b, 1))]; seg(pts[0], pts[1], .012, .014); seg(pts[1], pts[2], .014, .009)
    fade = 1 - smooth(.8, .98, np.hypot(X, Y)); aa = 1 / 256
    line = smooth(-aa, aa, sd) * fade; lit = np.roll(np.roll(line, 3, 0), 3, 1) * (1 - line)
    TH = np.arctan2(Y, X); RR = np.hypot(X, Y); pit = smooth(-.012, .012, .19 * (1 + .25 * np.sin(TH * 5 + 1) + .2 * np.sin(TH * 11)) - RR)
    img = np.zeros((512, 512, 4), F); dark, pale = np.array([.10, .07, .07]), np.array([.93, .86, .74])
    al = np.maximum(np.maximum(line * .92, lit * .5), pit * .55)
    img[..., :3] = np.where((lit > line)[..., None] & (pit < .5)[..., None], pale, dark); img[..., 3] = al
    png("fx_crack.png", img)

if ONLY in ("", "sprites"): sprites()
if ONLY in ("", "aura"): aura(False); aura(True)
if ONLY in ("", "crack"): crack()
