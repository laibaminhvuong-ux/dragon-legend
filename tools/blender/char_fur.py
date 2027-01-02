"""The fur of a player's Super Saiyar 4 (characters/pelt.gd): a coat of pointed locks that grows out of the body itself, over the
shoulders, chest, upper back and arms, thinning out to bare skin at the breastbone, the elbows and the wrists.
  1. godot --headless --path godot -s res://tools_bake_outfits.gd -- --dump=<work>
  2. blender -b --factory-startup -t 6 -P tools/blender/char_fur.py -- <work>
  3. godot --headless --path godot -s res://tools_bake_outfits.gd -- --fur=<work>      (writes godot/assets/characters/pelt)
Body space: metres, +Y up, +Z front, T-pose, +X the wearer's left. Vertex colour: R along a lock, G its tone, B occlusion.
"""
import sys, json
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

WORK = sys.argv[sys.argv.index("--") + 1]
A = lambda *x: np.array(x, float)
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def cover(p, n, female):
    """Above 0 = furred; about metres from the edge."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    low = np.where(z > .02, 1.165 + .10 * np.clip(.05 - x, 0, 1), 1.135)                              # the hem: under the chest, a little lower behind
    top = np.where(z > -.01, 1.505 - .10 * np.clip(.14 - x, 0, 1), 1.53)
    v = np.where((z > .0) & (n[:, 2] > .15), x - (np.clip(y - (1.34 if female else 1.25), 0, 1) * (.30 if female else .36) + np.where(y > (1.34 if female else 1.25), .006, -1)), 1)   # breastbone and throat stay bare
    trunk = np.where(x < .22, np.minimum.reduce([y - low, top - y, v, np.where(z > -.01, (x - .055) * 3 + (1.49 - y) * 2, 1)]), -1)
    outer = n[:, 1] * .8 - n[:, 2] * .6                                                                # the side of the arm that shows when it hangs
    upper = np.where((x >= .19) & (y > 1.2), np.minimum(.425 + .09 * np.clip(outer, -.6, 1) - x, .2), -1)
    fore = np.where(x > .44, np.minimum.reduce([x - .500 + .03 * outer, .590 - x, (outer + .55) * .1]), -1)
    return np.maximum.reduce([trunk, upper, fore])

COMB, PHASE = A((31, 23, 11), (17, 37, 29), (13, 19, 41)), A(0, 2, 4)      # neighbouring locks lean the same way: tufts, not scales
def flow(p, n, r):
    """Direction, length, half width, lift of the lock at p."""
    s = np.sign(p[0]) or 1.0; x = abs(p[0])
    if x > .46: k = ss(.50, .59, x); return A(s, -.10, -.35), .090 + .015 * k, .0165, .28 + .40 * k         # forearm: a flaring cuff
    if x > .20: k = ss(.20, .30, x); return A(s, -.22, -.30), .155 - .030 * k, .0205, .36 - .08 * k          # shoulder cap and upper arm
    if p[2] < 0: return A(s * .35, -1, -.30), .165, .0215, .30                                               # back
    k = ss(1.30, 1.46, p[1]); return A(s * (.45 + .75 * k), -1 + .35 * k, .15), .140 + .02 * k, .0195, .28       # chest

def build(kind):
    d = json.load(open(f"{WORK}/{kind}.json")); v = A(d["v"]).reshape(-1, 3); rest = A(d["rest"]).reshape(-1, 4)[:, :3]; t = np.array(d["tri"]).reshape(-1, 3)
    n = unit(A(d["n"]).reshape(-1, 3)); names = list(dict.fromkeys(d["binds"])); col = np.array([names.index(b) for b in d["binds"]]); bo = np.array(d["bones"]).reshape(-1, 4); wt = A(d["weights"]).reshape(-1, 4)
    W = np.zeros((len(v), len(names)))
    for k in range(4): np.add.at(W, (np.arange(len(W)), col[bo[:, k]]), wt[:, k])
    W /= W.sum(1, keepdims=True); rng = np.random.default_rng(4); female = "female" in kind
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); wind = -1 if (f * n[t].mean(1)).sum() < 0 else 1    # the game's triangles turn clockwise
    C = cover(v, n, female); V, N, R, CO, WT, T = [], [], [], [], [], []; count = 0
    def add(pv, pn, pr, pc, pw, pt):
        nonlocal count
        V.append(pv); N.append(pn); R.append(pr); CO.append(pc); WT.append(pw); T.append(np.array(pt) + count); count += len(pv)
    keep = t[(C[t] > -.004).all(1)]; u, inv = np.unique(keep, return_inverse=True)                       # the undercoat: the skin itself, a little proud
    add(v[u] + n[u] * .0045, n[u], rest[u], np.column_stack([np.full(len(u), .10), np.full(len(u), .3), np.ones(len(u))]), W[u], inv.reshape(-1, 3))
    area = np.linalg.norm(f, axis=1) * (C[t] > -.012).any(1); pick = rng.choice(len(t), 60000, p=area / area.sum()); b = rng.dirichlet((1, 1, 1), 60000)
    mix = lambda a: (a[t[pick]] * b[..., None]).sum(1); P, NN, RR, WW = mix(v), unit(mix(n)), mix(rest), mix(W); CC = cover(P, NN, female); kept = np.zeros((0, 3)); rings = 4
    for i in range(len(P)):
        if CC[i] < .002: continue
        fl, L, w, lift = flow(P[i], NN[i], rng); hem = (1 - ss(1.14, 1.25, P[i][1])) * (abs(P[i][0]) < .2); lift += .34 * hem; L *= 1 - .30 * hem; gap = w * 1.12
        if len(kept) and (np.linalg.norm(kept - P[i], axis=1) < gap).any(): continue
        kept = np.vstack([kept, P[i]]); m = NN[i]; k = rng.uniform(.82, 1.22); L *= k; w *= rng.uniform(.9, 1.12); edge = ss(.0, .03, CC[i]); L *= .72 + .28 * edge; lift *= .7 + .5 * rng.random()
        fl = unit(fl) + .34 * np.sin(P[i] @ COMB + PHASE) + rng.normal(0, .08, 3); dr = unit(unit(fl - m * (fl @ m)) + m * lift); q = P[i] - m * w * .25 - dr * L * .10; h = L * 1.1 / (rings - 1); o = m; rows = []
        for j in range(rings):
            s = j / (rings - 1); side = unit(np.cross(dr, o)); up = np.cross(side, dr); a = w * (.74 + .42 * ss(0, .4, s)) * (1 - s ** 1.8) + .0004
            rows.append([q - side * a, q + up * a * .62 + side * a * .15, q + side * a]); dr = unit(dr - m * .42 * lift * 1.6 / (rings - 1)); q = q + dr * h
        G = np.array(rows); tone = rng.random(); pv, pn, pt, al = [], [], [], []
        for e in (0, 1):                                                                                 # two planes meeting in a ridge: one lit, one in shade
            g = G[:, [e, e + 1]]; fn = unit(np.cross(g[1:, 0] - g[:-1, 0], g[:-1, 1] - g[:-1, 0])); fn = np.vstack([fn, fn[-1:]]); fn = np.where((fn @ m)[:, None] < 0, -fn, fn); base = len(pv) * rings * 2
            pv.append(g.reshape(-1, 3)); pn.append(np.repeat(unit(fn * .8 + m * .2), 2, 0)); al.append(np.repeat(np.linspace(0, 1, rings), 2))
            for j in range(rings - 1): z = base + j * 2; pt += [[z, z + 1, z + 2], [z + 1, z + 3, z + 2]]
        pv, pn, al = np.vstack(pv), np.vstack(pn), np.concatenate(al); pt = np.array(pt); cr = np.cross(pv[pt[:, 1]] - pv[pt[:, 0]], pv[pt[:, 2]] - pv[pt[:, 0]]); bad = (cr * pn[pt[:, 0]]).sum(1) * wind < 0; pt[bad] = pt[bad][:, ::-1]
        add(pv, pn, pv + (RR[i] - P[i]), np.column_stack([al, np.full(len(al), tone), np.ones(len(al))]), np.repeat(WW[i][None], len(pv), 0), pt)
    V, N, R, CO, WT, T = map(np.vstack, (V, N, R, CO, WT, T)); bvh = BVHTree.FromPolygons([Vector(p) for p in V], T.tolist()); rays = unit(np.random.default_rng(1).normal(size=(28, 3)))
    for i in range(len(V)):
        ds = unit(rays * np.where(rays @ N[i] < 0, -1, 1)[:, None] + N[i] * .3); CO[i, 2] = 1 - sum(bvh.ray_cast(Vector(V[i] + N[i] * .003), Vector(x), .05)[0] is not None for x in ds) / 28
    order = np.argsort(-WT, 1)[:, :4]; w4 = np.take_along_axis(WT, order, 1); w4 /= w4.sum(1, keepdims=True); flat = lambda a, k=4: np.round(a, k).ravel().tolist()
    print(kind, "locks", len(kept), "tris", len(T), "verts", len(V), flush=True)
    return {"names": names, "v": flat(V, 5), "n": flat(N), "rest": flat(R, 5), "c": flat(CO, 3), "bones": order.ravel().tolist(), "weights": flat(w4), "tri": T.ravel().tolist()}

json.dump({k: build(k) for k in ("hero_male", "hero_female")}, open(f"{WORK}/fur.json", "w"))
