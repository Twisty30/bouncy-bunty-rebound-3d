"""Paints the ground of the five worlds: seamless PBR texture sets made only with numpy and scipy.

python blender/make_terrain_textures.py            all of them
python blender/make_terrain_textures.py rock sand  just these

Every set is <name>_albedo.png (sRGB), <name>_normal.png (OpenGL, +Y up, from a real height
field) and <name>_orm.png (R ambient occlusion, G roughness, B height for blending).
Everything is computed on a torus, so the edges always meet.
"""
import os
import sys
import time

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "textures3d", "terrain")
N = 1024
F = np.float32

_v, _u = np.meshgrid((np.arange(N) + 0.5) / N, (np.arange(N) + 0.5) / N, indexing="ij")
U = _u.astype(F)      # 0..1 to the right
V = _v.astype(F)      # 0..1 downwards


# ------------------------------------------------------------------ noise on a torus

def rng(seed):
    return np.random.default_rng(seed)


def norm01(a, lo=0.5, hi=99.5):
    """Stretch to 0..1, ignoring the odd extreme pixel."""
    p, q = np.percentile(a[::4, ::4], [lo, hi])
    return np.clip((a - p) / (q - p + 1e-9), 0, 1).astype(F)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return (t * t * (3 - 2 * t)).astype(F)


def lerp(a, b, t):
    return a + (b - a) * t


def fbm(seed, beta=1.6, lo=1.0, hi=512.0, stretch=(1.0, 1.0), n=N):
    """Fractal noise by shaping a random spectrum: 0..1. stretch > 1 makes streaks along x or y."""
    w = np.fft.rfft2(rng(seed).standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None] * n * stretch[1]
    fx = np.fft.rfftfreq(n)[None, :] * n * stretch[0]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    amp = f ** (-beta) * (1 - np.exp(-(f / lo) ** 4)) * np.exp(-(f / hi) ** 2)
    amp[0, 0] = 0.0
    a = np.fft.irfft2(w * amp, s=(n, n))
    a = a / a.std()
    return (0.5 + 0.5 * np.tanh(a * 0.62)).astype(F)


def ridged(seed, beta=1.4, lo=2.0, hi=200.0):
    return 1 - np.abs(fbm(seed, beta, lo, hi) * 2 - 1)


def sample(a, u, v):
    """Read a tile at any uv (wrapping)."""
    return map_coordinates(a, [(v * N - 0.5) % N, (u * N - 0.5) % N], order=1, mode="grid-wrap").astype(F)


def warp_uv(seed, amount, lo=1.0, hi=12.0, beta=1.8):
    return ((U + (fbm(seed, beta, lo, hi) - 0.5) * amount) % 1.0,
            (V + (fbm(seed + 1, beta, lo, hi) - 0.5) * amount) % 1.0)


def blur(a, s):
    return gaussian_filter(a, s, mode="wrap")


def cells(seed, nx, ny, uv=None, jitter=0.9, k=4):
    """Periodic Voronoi with nx * ny cells. Returns f1 (0 at the seed), distance to the
    border, cell number, and the vector from the cell seed, all in cell-size units."""
    r = rng(seed)
    gy, gx = np.meshgrid(np.arange(ny), np.arange(nx), indexing="ij")
    px = (gx + 0.5 + 0.5 * (gy % 2) + (r.random((ny, nx)) - 0.5) * jitter) / nx % 1.0
    py = (gy + 0.5 + (r.random((ny, nx)) - 0.5) * jitter) / ny % 1.0
    scale = np.array([nx, ny], float)
    pts = np.stack([px.ravel(), py.ravel()], 1) * scale % scale
    u, v = (U, V) if uv is None else uv
    q = np.stack([u.ravel(), v.ravel()], 1).astype(float) % 1.0 * scale
    d, i = cKDTree(pts, boxsize=scale).query(np.minimum(q, scale - 1e-6), k=k, workers=4)
    rel = pts[i] - q[:, None, :]
    rel -= np.round(rel / scale) * scale
    edge = np.full(len(q), 9.0)
    for j in range(1, k):
        mid = 0.5 * (rel[:, 0] + rel[:, j])
        dirn = rel[:, j] - rel[:, 0]
        dirn /= np.linalg.norm(dirn, axis=1, keepdims=True) + 1e-9
        edge = np.minimum(edge, (mid * dirn).sum(1))
    sh = (N, N)
    return (d[:, 0].reshape(sh).astype(F), edge.reshape(sh).astype(F), i[:, 0].reshape(sh),
            -rel[:, 0, 0].reshape(sh).astype(F), -rel[:, 0, 1].reshape(sh).astype(F))


def facets(seed, nx, ny, uv=None, tilt=1.0, k=4):
    """Broken-rock planes: every Voronoi cell is a flat face with its own tilt and level."""
    f1, edge, cid, dx, dy = cells(seed, nx, ny, uv, k=k)
    r = rng(seed + 77)
    g = r.normal(0, tilt, (nx * ny, 2)).astype(F)
    lev = r.random(nx * ny).astype(F)
    return lev[cid] + g[cid, 0] * dx + g[cid, 1] * dy, edge, cid


def curve(seed, beta=1.0, lo=1, hi=300, n=4096):
    """A 1D noise strip that repeats after 1."""
    w = np.fft.rfft(rng(seed).standard_normal(n))
    f = np.arange(len(w), dtype=float)
    f[0] = 1
    amp = f ** (-beta) * (f >= lo) * np.exp(-(f / hi) ** 2)
    amp[0] = 0
    a = np.fft.irfft(w * amp, n)
    a = 0.5 + 0.5 * np.tanh(a / a.std() * 0.62)
    return lambda t: np.interp((t % 1.0) * n, np.arange(n + 1), np.append(a, a[0])).astype(F)


# ------------------------------------------------------------------ colour and output

def ramp(t, *stops):
    """ramp(t, (0, (r, g, b)), (1, (r, g, b))) with 0-255 sRGB colours."""
    x = [s[0] for s in stops]
    return np.stack([np.interp(t, x, [s[1][c] / 255.0 for s in stops]) for c in range(3)], -1).astype(F)


def mix(a, b, t):
    return a + (np.asarray(b, F) - a) * t[..., None]


def rgb(r, g, b):
    return np.array([r, g, b], F) / 255.0


def occlusion(h, strength=1.0, scales=(3, 9, 27)):
    """Ambient occlusion from how deep a point sits below its surroundings."""
    ao = np.ones_like(h)
    for i, s in enumerate(scales):
        ao *= 1 - np.clip((blur(h, s) - h) * strength * (1.0 + i * 0.4), 0, 0.72)
    return ao


def normals(h, px_height):
    """px_height: how many pixels tall the 0..1 height range is."""
    h = h * px_height
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def save(name, albedo, height, rough, px_height, ao=None, ao_strength=1.0, bake=0.35, keep_height=False):
    h = height if keep_height else norm01(height, 0.01, 99.99)
    ao = occlusion(h, ao_strength) if ao is None else ao
    albedo = np.clip(albedo * (1 - bake + bake * ao[..., None]), 0, 1)
    r = rng(5)
    def put(a, suffix):
        a = np.clip(a * 255 + r.random(a.shape[:2])[..., None] - 0.5, 0, 255)
        Image.fromarray(np.round(a).astype(np.uint8)).save(os.path.join(OUT, name + suffix), optimize=False)
    put(albedo, "_albedo.png")
    n = normals(h, px_height)
    put(n * 0.5 + 0.5, "_normal.png")
    put(np.stack([ao, np.broadcast_to(rough, h.shape), h], -1), "_orm.png")


# ------------------------------------------------------------------ things lying around

def scatter_points(seed, count, r_lo, r_hi, taken=None, gap=1.0, power=2.0):
    """Circles that do not overlap (in pixels). Big ones first."""
    r = rng(seed)
    radii = np.sort(r_lo + (r_hi - r_lo) * r.random(count) ** power)[::-1]
    out = [] if taken is None else list(taken)
    first = len(out)
    pos = np.array([o[:2] for o in out], float).reshape(-1, 2)
    rad = np.array([o[2] for o in out], float)
    pos = np.vstack([pos, np.zeros((count, 2))])
    rad = np.append(rad, np.zeros(count))
    n = first
    for q in radii:
        for _try in range(12):
            p = r.random(2) * N
            if n:
                d = np.abs(pos[:n] - p)
                d = np.minimum(d, N - d)
                if np.any((d * d).sum(1) < ((rad[:n] + q) * gap) ** 2):
                    continue
            pos[n] = p
            rad[n] = q
            n += 1
            break
    return [(pos[i, 0], pos[i, 1], rad[i]) for i in range(n)][first:]


def stones(seed, spots, height, bury=0.35, rise=1.0, flat=0.6, lumps=0.16):
    """Presses rounded stones into a height field (in pixels of height).
    Returns the new height, a 0..1 stone mask, a random value per stone and its local shading."""
    r = rng(seed)
    h = height.copy()
    mask = np.zeros((N, N), F)
    who = np.zeros((N, N), F)
    for (cx, cy, rad) in spots:
        ext = int(rad * 1.5) + 3
        ix = np.arange(int(cx) - ext, int(cx) + ext + 1)
        iy = np.arange(int(cy) - ext, int(cy) + ext + 1)
        x, y = np.meshgrid(ix - cx, iy - cy)
        a = r.random() * 6.283
        asp = r.uniform(0.68, 1.0)
        xx = (x * np.cos(a) + y * np.sin(a)) / rad
        yy = (-x * np.sin(a) + y * np.cos(a)) / (rad * asp)
        th = np.arctan2(yy, xx)
        wob = 1.0
        for k in range(2, 6):
            wob = wob + lumps / k * np.cos(k * th + r.random() * 6.283) * r.uniform(0.4, 1.4)
        d = np.sqrt(xx * xx + yy * yy) / wob
        dome = np.clip(1 - d ** 2.6, 0, 1) ** 0.5
        dome = np.minimum(dome, flat + (dome - flat) * 0.45)      # worn top
        dome += (xx * r.normal(0, 0.12) + yy * r.normal(0, 0.12)) * (dome > 0)
        g = np.ix_(iy % N, ix % N)
        base = float(np.median(height[g]))
        top = base + (dome - bury) * rad * rise
        cur = h[g]
        inside = (top > cur) & (dome > 0)
        cov = np.clip((top - cur) * 1.2, 0, 1) * (dome > 0)
        h[g] = np.where(inside, top, cur)
        mask[g] = np.maximum(mask[g] * (1 - cov), cov)
        who[g] = np.where(inside, r.random(), who[g])
    return h, mask, who


def strips(buf, seed_vals, p0, p1, p2, half, z0, z1, col0, col1, fold=0.35, rib=0.12, tipw=0.02, belly=0.35):
    """Paints many curved tapering blades (quadratic curves, painter's order) on a big canvas.
    buf: dict with rgb (M, M, 3), z (M, M), id (M, M). All positions in canvas pixels."""
    M = buf["z"].shape[0]
    length = np.linalg.norm(p1 - p0, axis=1) + np.linalg.norm(p2 - p1, axis=1)
    ns = int(np.max(length) * 1.25) + 2
    nt = int(np.max(half) * 2 * 1.5) + 3
    s = np.linspace(0, 1, ns, dtype=F)[None, :, None]
    t = np.linspace(-1, 1, nt, dtype=F)[None, None, :]
    for i in range(0, len(p0), 1500):
        j = slice(i, i + 1500)
        a, b, c = (q[j].astype(F)[:, None, :] for q in (p0, p1, p2))
        ss = s[..., 0][..., None]
        pos = (1 - ss) ** 2 * a + 2 * ss * (1 - ss) * b + ss * ss * c
        tan = 2 * (1 - ss) * (b - a) + 2 * ss * (c - b)
        tan /= np.linalg.norm(tan, axis=-1, keepdims=True) + 1e-6
        w = half[j].astype(F)[:, None, None] * (tipw + (1 - s) ** 0.8 * (1 - belly + belly * np.sin(np.pi * np.minimum(s * 1.6, 1.0))))
        x = pos[..., 0:1] - tan[..., 1:2] * t * w
        y = pos[..., 1:2] + tan[..., 0:1] * t * w
        idx = (np.floor(y).astype(np.int32) % M) * M + np.floor(x).astype(np.int32) % M
        z = z0[j].astype(F)[:, None, None] + (z1 - z0)[j].astype(F)[:, None, None] * s
        crease = 1 - np.abs(t)
        z = np.broadcast_to(z + fold * w * np.abs(t) * 0.6, x.shape)
        side = np.sign(t) * 0.05
        light = 0.86 + 0.14 * s + side + rib * np.exp(-(t * 5) ** 2) + 0.0 * crease
        cc = (col0[j].astype(F)[:, None, None, :] * (1 - s[..., None]) + col1[j].astype(F)[:, None, None, :] * s[..., None]) * light[..., None]
        flat = idx.ravel()
        buf["rgb"].reshape(-1, 3)[flat] = np.broadcast_to(cc, x.shape + (3,)).reshape(-1, 3)
        buf["z"].reshape(-1)[flat] = z.ravel()
        buf["id"].reshape(-1)[flat] = np.broadcast_to(seed_vals[j].astype(F)[:, None, None], x.shape).ravel()


# ------------------------------------------------------------------ the sets

def make_grass():
    """A thick lawn from above: tufts of blades in layers, with clover in between."""
    M = N * 2
    r = rng(11)
    soil = zoom(fbm(12, 1.2, 4, 300), 2, order=1, mode="grid-wrap", grid_mode=True)
    buf = {"rgb": ramp(soil, (0, (26, 34, 14)), (1, (54, 62, 26))), "z": soil * 6 - 10, "id": np.zeros((M, M), F)}
    flow = fbm(13, 2.0, 1, 5) * 12.566
    lush = fbm(14, 1.7, 1, 9)
    dry = fbm(15, 1.7, 2, 14)
    layers = 6
    for lay in range(layers):
        k = lay / (layers - 1)
        tufts = 620
        per = 9
        tc = r.random((tufts, 2)) * M
        root = np.repeat(tc, per, 0) + r.normal(0, 15, (tufts * per, 2))
        n = len(root)
        g = ((root[:, 1] / 2).astype(int) % N, (root[:, 0] / 2).astype(int) % N)
        ang = flow[g] + r.normal(0, 1.15, n) + np.repeat(r.normal(0, 0.8, tufts), per)
        ln = r.uniform(60, 118, n) * (0.8 + 0.35 * k)
        d = np.stack([np.cos(ang), np.sin(ang)], 1)
        side = np.stack([-d[:, 1], d[:, 0]], 1) * r.normal(0, 0.24, n)[:, None]
        p1 = root + d * ln[:, None] * 0.5 + side * ln[:, None] * 0.35
        p2 = root + d * ln[:, None] + side * ln[:, None] * 1.3
        half = r.uniform(3.4, 6.4, n)
        base = k * 26 + r.uniform(-6, 6, n)
        hue = np.clip(lush[g] * 0.55 + r.random(n) * 0.45, 0, 1)
        tip = ramp(hue, (0, (62, 128, 34)), (0.5, (92, 160, 40)), (1, (142, 190, 58)))
        rootc = ramp(hue, (0, (28, 72, 20)), (1, (52, 104, 28)))
        straw = (r.random(n) < 0.035 + 0.07 * smooth(0.6, 0.95, dry[g]))
        tip[straw] = rgb(188, 172, 96) * r.uniform(0.8, 1.05, (straw.sum(), 1))
        rootc[straw] = rgb(120, 118, 56)
        dim = 0.5 + 0.5 * k
        o = np.argsort(base)
        strips(buf, r.random(n)[o], root[o], p1[o], p2[o], half[o], base[o], (base + r.uniform(6, 20, n))[o],
               (rootc * dim)[o], (tip * dim)[o])
        if lay in (2, 3, 4):        # clover: three folded hearts with a pale chevron
            spots = np.argwhere(fbm(16, 1.5, 2, 10)[::8, ::8] > 0.62) * 16.0
            pick = spots[r.integers(0, len(spots), 75)] + r.uniform(-14, 14, (75, 2))
            for (cy, cx) in pick:
                rot = r.random() * 6.283
                size = r.uniform(17, 27)
                tone = r.uniform(0.85, 1.15) * (0.7 + 0.3 * k)
                for leaf in range(3):
                    a = rot + leaf * 2.0944
                    q = np.arange(-int(size * 1.3), int(size * 1.3) + 1)
                    x, y = np.meshgrid(q, q)
                    ox, oy = cx + np.cos(a) * size * 0.78, cy + np.sin(a) * size * 0.78
                    fx = (x * np.cos(a) + y * np.sin(a)) / size
                    fy = (-x * np.sin(a) + y * np.cos(a)) / size
                    notch = 0.24 * np.exp(-(fy * 4.2) ** 2) * (fx > 0)
                    dd = np.sqrt((fx * 1.12 + notch * 1.4) ** 2 + (fy * (1.08 - 0.22 * fx)) ** 2) / 0.8
                    m = dd < 1
                    chev = np.exp(-((fx + 0.12 - np.abs(fy) * 0.55) * 8) ** 2)
                    c = (rgb(66, 134, 48) * (0.92 + 0.12 * np.abs(fy))[..., None] * (1.08 - 0.28 * dd[..., None] ** 3)
                         + rgb(96, 104, 84) * (chev * 0.42)[..., None]) * tone
                    gg = ((np.int32(oy) + y[m]) % M, (np.int32(ox) + x[m]) % M)
                    buf["rgb"][gg] = c[m]
                    buf["z"][gg] = (k * 26 + 14 + 5 * np.abs(fy) * 1.6 - 5 * dd ** 4)[m]
                    buf["id"][gg] = r.random()
    down = lambda a: a.reshape(N, 2, N, 2, *a.shape[2:]).mean((1, 3))
    col, z = down(buf["rgb"]), down(buf["z"])
    h = norm01(z, 0.5, 99.8)
    ao = occlusion(h, 1.25, (2, 5, 12))
    tone = 0.86 + 0.28 * fbm(17, 1.6, 1, 7)
    col = col * tone[..., None]
    col = mix(col, col * rgb(300, 262, 150), smooth(0.55, 1.0, dry) * 0.35)
    save("grass", col * 1.06, h, 0.62 + 0.3 * (1 - h) + 0.06 * (down(buf["id"]) - 0.5), 13, ao, bake=0.55, keep_height=True)


def crumbs(seed, n, uv):
    f1, _e, cid, _x, _y = cells(seed, n, n, uv, k=2)
    size = rng(seed + 3).uniform(0.35, 0.8, n * n).astype(F)[cid]
    return np.sqrt(np.clip(1 - (f1 / size) ** 2, 0, 1)) * size


def roots(seed, count, height, thick=(3.0, 8.0)):
    """Wandering roots, half in the soil. Returns new height, mask, and position along them."""
    r = rng(seed)
    pts = []
    def grow(x, y, a, w, steps):
        turn = 0.0
        for i in range(steps):
            turn = turn * 0.9 + r.normal(0, 0.028)
            a += turn
            x += np.cos(a) * 1.5
            y += np.sin(a) * 1.5
            ww = w * (1 - i / steps) ** 0.7 + 0.8
            pts.append((x, y, ww, i / steps, len(pts)))
            if w > 2.5 and r.random() < 0.012:
                grow(x, y, a + r.choice([-1, 1]) * r.uniform(0.5, 1.0), ww * 0.6, int((steps - i) * 0.6))
    for _i in range(count):
        grow(r.random() * N, r.random() * N, r.random() * 6.283, r.uniform(*thick), r.integers(150, 330))
    p = np.array(pts)
    tree = cKDTree(np.mod(p[:, :2], N) % N, boxsize=N)
    q = np.stack([U.ravel() * N, V.ravel() * N], 1).astype(float)
    d, i = tree.query(q, k=1, distance_upper_bound=thick[1] * 1.6)
    ok = np.isfinite(d)
    prof = np.zeros(N * N)
    along = np.zeros(N * N)
    wid = p[i[ok], 2]
    prof[ok] = np.sqrt(np.clip(1 - (d[ok] / wid) ** 2, 0, 1)) * wid
    along[ok] = p[i[ok], 4]
    prof = prof.reshape(N, N).astype(F)
    along = along.reshape(N, N).astype(F)
    top = blur(height, 14) + prof * 1.35 - 2.2 + prof * 0.12 * np.sin(along * 0.45)
    cov = np.clip((top - height) * 0.7, 0, 1) * (prof > 0)
    return np.where(cov > 0, np.maximum(top, height), height), cov, along


def make_dirt():
    """Warm soil with crumbs, roots and stones of all sizes, like the ground tiles."""
    uv = warp_uv(21, 0.05, 2, 40, 1.4)
    big = fbm(23, 1.7, 2, 30)
    fine = fbm(24, 0.75, 12, 420)
    lay = curve(25, 0.9, 3, 26)(V + (fbm(26, 2.0, 1, 5) - 0.5) * 0.12)
    h = big * 26 + crumbs(27, 26, uv) * 13 + crumbs(28, 60, uv) * 7 + crumbs(29, 120, uv) * 3.4 + fine * 5 + lay * 5
    soil_h = norm01(h)
    h, rmask, along = roots(30, 13, h)
    spots = scatter_points(31, 11, 30, 56, gap=1.15)
    spots2 = scatter_points(32, 90, 11, 24, spots, gap=1.02)
    spots3 = scatter_points(33, 620, 3.5, 9, spots + spots2, gap=1.0)
    spots4 = scatter_points(34, 1500, 1.6, 3.2, spots + spots2, gap=0.9)
    h, m4, w4 = stones(37, spots4, h, 0.1, 1.1)
    h, m3, w3 = stones(36, spots3, h, 0.25, 1.0)
    h, m2, w2 = stones(35, spots2, h, 0.35, 0.95)
    h, m1, w1 = stones(34, spots, h, 0.4, 0.8)
    mask = np.maximum.reduce([m1, m2, m3, m4])
    who = np.where(m1 > 0.5, 0.3 + w1 * 0.25, np.where(m2 > 0.5, w2, np.where(m3 > 0.5, w3, w4)))
    t = np.clip(soil_h * 0.62 + fine * 0.28 + (lay - 0.5) * 0.28 + 0.03, 0, 1)
    col = ramp(t, (0, (58, 32, 20)), (0.35, (104, 62, 38)), (0.62, (142, 88, 54)), (1, (188, 130, 84)))
    col = mix(col, col * rgb(282, 236, 206), smooth(0.45, 0.8, fbm(38, 1.6, 1, 8)) * 0.6)
    bark = ramp(np.clip(0.5 + 0.35 * np.sin(along * 0.9) + (fine - 0.5), 0, 1), (0, (92, 58, 36)), (1, (176, 126, 82)))
    col = mix(col, bark, rmask)
    speck = fbm(39, 0.5, 40, 500)
    st = ramp(who, (0, (150, 116, 88)), (0.25, (196, 160, 122)), (0.5, (128, 104, 90)), (0.72, (198, 138, 92)), (1, (168, 150, 134)))
    st = st * (0.72 + 0.36 * fbm(40, 1.1, 5, 200) + 0.2 * (speck - 0.5))[..., None]
    col = mix(col, st, mask)
    dust = mask * smooth(0.55, 0.8, fbm(41, 1.2, 4, 120)) * 0.45      # soil still sticking to the stones
    col = mix(col, rgb(134, 84, 52), dust)
    h = h + (speck - 0.5) * 1.5 * mask
    rough = 0.93 - 0.3 * mask * (1 - dust) - 0.12 * rmask + 0.05 * (fine - 0.5)
    save("dirt", col, h, rough, 60, ao_strength=2.2, bake=0.5)


def bedding(seed, rows, uv, seg=(3, 7), var=0.4):
    """Rows of blocks on a torus. Returns distances to the sides (px), block number and local xy."""
    r = rng(seed)
    hs = r.uniform(1 - var, 1 + var, rows)
    y = np.concatenate([[0], np.cumsum(hs) / hs.sum()])
    y[-1] = 1.0
    u, v = uv
    row = np.clip(np.searchsorted(y, v.ravel(), side="right") - 1, 0, rows - 1).reshape(N, N)
    top = (v - y[row]) * N
    bot = (y[row + 1] - v) * N
    left = np.zeros((N, N), F)
    right = np.zeros((N, N), F)
    bid = np.zeros((N, N), np.int32)
    n = 0
    prev = r.random()
    for k in range(rows):
        c = r.integers(seg[0], seg[1] + 1)
        ws = r.uniform(0.6, 1.5, c)
        edges = np.concatenate([[0], np.cumsum(ws) / ws.sum()])
        off = prev + r.uniform(0.35, 0.65) / c
        prev = off
        m = row == k
        q = (u[m] - off) % 1.0
        j = np.clip(np.searchsorted(edges, q, side="right") - 1, 0, c - 1)
        left[m] = (q - edges[j]) * N
        right[m] = (edges[j + 1] - q) * N
        bid[m] = n + j
        n += c
    return left.astype(F), right.astype(F), top.astype(F), bot.astype(F), bid, row


def rock_height(seed):
    """Cliff rock: uneven ledges, broken into tilted cleavage faces at three sizes. Height in pixels."""
    uv = warp_uv(seed, 0.10, 1, 14, 1.9)
    uv = ((uv[0] + (fbm(seed + 2, 1.5, 12, 160) - 0.5) * 0.018) % 1, (uv[1] + (fbm(seed + 3, 1.5, 12, 160) - 0.5) * 0.016) % 1)
    r = rng(seed + 5)
    rows = 8
    y = np.concatenate([[0], np.cumsum(r.uniform(0.35, 1.7, rows))])
    y /= y[-1]
    f1, e1, c1 = facets(seed + 6, 4, 8, uv, 0.55)
    f2, e2, _c = facets(seed + 7, 9, 20, uv, 0.6)
    f3, e3, _c = facets(seed + 8, 22, 52, uv, 0.6)
    # the ledges step up and down from one big face to the next
    v = (uv[1] + (r.random(32).astype(F)[c1] - 0.5) * 0.05 + (f2 - 0.5) * 0.012) % 1.0
    row = np.clip(np.searchsorted(y, v.ravel(), side="right") - 1, 0, rows - 1).reshape(N, N)
    pos = ((v - y[row]) / (y[row + 1] - y[row])).astype(F)                 # 0 at the top of a ledge, 1 below
    out = r.uniform(0.35, 1.0, rows).astype(F)[row]
    ledge = out * smooth(0, 0.16, pos) * (1 - 0.45 * pos) * (1 - smooth(0.93, 1.0, pos) * 0.75)
    gate2 = smooth(0.35, 0.65, fbm(seed + 9, 1.7, 1, 9))
    h = ledge * 58 + f1 * 40 + f2 * 17 * (0.5 + gate2 * 0.7) + f3 * 7 * (0.35 + 0.9 * (1 - gate2))
    lam = curve(seed + 10, 0.7, 14, 110)((v + (f3 - 0.5) * 0.004) % 1.0)
    h += lam * 8 * smooth(0.4, 0.7, fbm(seed + 11, 1.6, 2, 10)) + fbm(seed + 12, 1.7, 5, 300) * 16
    h = blur(h, 0.9)
    wide = smooth(0.52, 0.72, fbm(seed + 13, 1.6, 2, 12))
    crack = np.exp(-(e1 / 0.013)) * wide + 0.55 * np.exp(-(e2 / 0.022)) * smooth(0.56, 0.75, fbm(seed + 14, 1.6, 2, 16))
    crack = np.clip(crack, 0, 1)
    h = h - crack * 24
    return h.astype(F), {"crack": crack, "lam": lam, "uv": uv, "face": c1, "shelf": (1 - smooth(0.05, 0.3, pos)) * out, "f2": f2}


def make_rock():
    """Layered cliff rock, warm grey, with ledges, joints and a little lichen."""
    h, i = rock_height(50)
    hn = norm01(h)
    fine = fbm(64, 0.6, 20, 500)
    tone = rng(65).random(32).astype(F)[i["face"]] * 0.5 + np.clip(i["f2"], 0, 1) * 0.5
    t = np.clip(0.1 + 0.36 * hn + 0.16 * i["lam"] + 0.24 * tone + 0.34 * (fbm(66, 1.5, 3, 200) - 0.35) + 0.12 * (fine - 0.5), 0, 1)
    col = ramp(t, (0, (58, 52, 50)), (0.35, (104, 96, 90)), (0.65, (146, 137, 126)), (1, (196, 187, 172)))
    rust = smooth(0.56, 0.85, fbm(67, 1.5, 2, 40)) * (0.4 + 0.6 * i["lam"])
    col = mix(col, col * rgb(304, 240, 190), rust * 0.7)
    col = mix(col, rgb(44, 38, 36), np.clip(i["crack"], 0, 1) * 0.6)
    lich = smooth(0.66, 0.74, fbm(68, 1.0, 6, 90)) * smooth(0.45, 0.6, fbm(69, 1.6, 2, 9)) * smooth(0.35, 0.6, hn)
    col = mix(col, ramp(fine, (0, (122, 126, 84)), (1, (176, 178, 128))), lich * 0.6)
    save("rock", col, h, 0.82 - 0.12 * hn + 0.1 * lich + 0.08 * (fine - 0.5), 105, ao_strength=2.6, bake=0.5)


def make_mossrock():
    """Dark wet rock of the storm world with cushions of moss on every ledge."""
    h, i = rock_height(80)
    fine = fbm(94, 0.6, 20, 500)
    hn = norm01(h)
    up = norm01(blur(np.roll(h, -5, 0) - np.roll(h, 5, 0), 3) * 1.0)       # faces that look up (image top = up)
    grow = 0.5 * fbm(95, 1.5, 2, 50) + 0.36 * up + 0.34 * i["shelf"]
    lo, hi = np.percentile(grow, [54, 70])
    moss = smooth(lo, hi, grow + (fbm(96, 0.9, 14, 200) - 0.5) * 0.12)
    uv = warp_uv(97, 0.03, 4, 60, 1.2)
    cush = crumbs(98, 34, uv) * 13 + crumbs(99, 90, uv) * 6
    fuzz = fbm(100, 0.35, 60, 512)
    h2 = h + moss * (9 + cush + fuzz * 6)
    t = np.clip(0.1 + 0.4 * hn + 0.2 * i["lam"] + 0.3 * (fbm(101, 1.3, 3, 200) - 0.35) + 0.16 * (fine - 0.5), 0, 1)
    col = ramp(t, (0, (26, 28, 36)), (0.4, (56, 61, 72)), (0.7, (86, 93, 104)), (1, (132, 140, 148)))
    col = mix(col, col * rgb(226, 246, 270), smooth(0.4, 0.8, fbm(102, 1.7, 1, 8)) * 0.6)
    col = mix(col, rgb(16, 17, 22), np.clip(i["crack"], 0, 1) * 0.6)
    mt = np.clip(0.12 + norm01(cush) * 0.5 + fuzz * 0.34 + 0.35 * (fbm(103, 1.6, 2, 14) - 0.5), 0, 1)
    mc = ramp(mt, (0, (22, 38, 18)), (0.4, (54, 86, 34)), (0.75, (96, 128, 48)), (1, (150, 168, 76)))
    col = mix(col, mc, moss)
    wet = smooth(0.4, 0.75, fbm(104, 1.6, 2, 20, (1.0, 2.6)))
    rough = lerp(0.56 - 0.32 * wet + 0.1 * (fine - 0.5), 0.94, moss)
    save("mossrock", col, h2, rough, 105, ao_strength=2.6, bake=0.5)


def make_sand():
    """Wind ripples: a band of slanted waves (they split and join on their own), steep on one side."""
    w = np.fft.rfft2(rng(110).standard_normal((N, N)))
    fy = np.fft.fftfreq(N)[:, None] * N
    fx = np.fft.rfftfreq(N)[None, :] * N
    f = np.hypot(fx, fy) + 1e-6
    ang = np.arctan2(fy, fx)
    def waves(freq, bw, a0, aw):
        d = np.angle(np.exp(2j * (ang - a0))) / 2
        a = np.fft.irfft2(w * np.exp(-((f - freq) / bw) ** 2 - (d / aw) ** 2), s=(N, N))
        return (a / a.std()).astype(F)
    a0 = 1.32
    rip = np.tanh(waves(16, 3.0, a0, 0.24) * 1.15)
    rip = sample(rip, U, V + (rip * 0.0085))         # lean over: sharp lee side
    rip2 = np.tanh(waves(41, 6, a0 + 0.12, 0.25))
    big = fbm(113, 2.0, 1, 6)
    amp = 0.55 + 0.75 * fbm(114, 1.8, 1, 7)
    grain = fbm(115, 0.0, 150, 700)
    grain2 = fbm(116, 0.2, 60, 400)
    h = big * 30 + rip * 9 * amp + rip2 * 1.6 + grain * 1.7 + grain2 * 1.2
    spots = scatter_points(117, 70, 1.6, 6.5, gap=1.4, power=3)
    h, m, who = stones(118, spots, h.astype(F), 0.3, 0.9)
    crest = np.clip(rip * 0.5 * amp + 0.5, 0, 1)
    t = np.clip(0.3 + 0.36 * crest + 0.18 * (big - 0.5) + 0.42 * (grain - 0.5) + 0.12 * (grain2 - 0.5) + 0.12 * (fbm(119, 1.6, 2, 30) - 0.5), 0, 1)
    col = ramp(t, (0, (168, 112, 66)), (0.35, (208, 158, 100)), (0.65, (230, 186, 126)), (1, (250, 220, 168)))
    r = rng(120).random((N, N)).astype(F)
    col = mix(col, rgb(112, 74, 50), (r > 0.986).astype(F) * 0.55 * (1.2 - crest))
    col = mix(col, rgb(255, 240, 210), (r < 0.009).astype(F) * 0.7)
    col = mix(col, ramp(who, (0, (150, 104, 76)), (0.5, (236, 214, 184)), (1, (190, 150, 120))), m)
    save("sand", col, h, 0.9 - 0.12 * (r < 0.012) - 0.2 * m, 52, ao_strength=1.6, bake=0.35)


def make_sandstone():
    """Desert cliff: banded beds, slanted lamination, wind-carved hollows."""
    wob = fbm(130, 1.9, 1, 7) - 0.5
    wy = (V + wob * 0.07 + (fbm(131, 1.3, 8, 120) - 0.5) * 0.008) % 1.0
    r = rng(132)
    rows = 11
    hs = r.uniform(0.45, 1.6, rows)
    y = np.concatenate([[0], np.cumsum(hs) / hs.sum()])
    y[-1] = 1
    row = np.clip(np.searchsorted(y, wy.ravel(), side="right") - 1, 0, rows - 1).reshape(N, N)
    top, bot = (wy - y[row]) * N, (y[row + 1] - wy) * N
    hard = r.uniform(0, 1, rows).astype(F)
    slope = r.choice([0, 0, 1, -1, 2], rows)
    fineu = U + (fbm(133, 1.5, 3, 60) - 0.5) * 0.02
    lam = np.zeros((N, N), F)
    g = curve(134, 0.5, 2, 30)
    straight = curve(135, 0.5, 20, 170)(wy)
    for k in range(rows):
        m = row == k
        lam[m] = straight[m] if slope[k] == 0 else g(9 * wy[m] + slope[k] * fineu[m] + k * 0.37)
    lip = 1 - np.exp(-np.minimum(top / 11.0, bot / 7.0))
    h = hard[row] * 46 * lip + 14 * lip + lam * 9 * (0.5 + hard[row] * 0.5)
    # hollows the wind scooped out of the softer beds
    uv = ((U + (fbm(136, 1.6, 2, 30) - 0.5) * 0.05) % 1, (wy + (fbm(137, 1.6, 3, 30) - 0.5) * 0.02) % 1)
    f1, _e, cid, _x, _y = cells(138, 13, 30, uv, k=2)
    size = rng(139).uniform(-0.15, 0.62, 390).astype(F)[cid] * smooth(0.45, 0.7, fbm(140, 1.6, 2, 8))
    pit = np.sqrt(np.clip(1 - (f1 / np.maximum(size, 1e-3)) ** 2, 0, 1)) * np.maximum(size, 0)
    h -= pit * 40
    cu = (U + (fbm(141, 1.5, 4, 80) - 0.5) * 0.05) % 1
    _f, ce, _c, _dx, _dy = cells(142, 5, 4, (cu, (wy + (fbm(143, 1.4, 4, 80) - 0.5) * 0.04) % 1), k=4)
    crack = np.exp(-ce / 0.012) * smooth(0.45, 0.65, fbm(144, 1.6, 2, 10))
    h -= crack * 26
    grain = fbm(145, 0.1, 80, 600)
    h += fbm(146, 1.1, 5, 400) * 10 + grain * 1.6
    band = curve(147, 0.75, 4, 60)(wy)
    bed = rng(148).random(rows).astype(F)[row]
    t = np.clip(0.55 * band + 0.3 * bed + 0.3 * (lam - 0.5) + 0.08 + 0.24 * (grain - 0.5) + 0.2 * (fbm(149, 1.4, 3, 100) - 0.5), 0, 1)
    col = ramp(t, (0, (134, 68, 42)), (0.28, (176, 98, 58)), (0.52, (206, 132, 78)), (0.75, (226, 168, 110)), (1, (244, 210, 158)))
    streak = smooth(0.55, 0.9, fbm(150, 1.4, 3, 60, (0.18, 1.0)))      # dark desert varnish running down
    col = mix(col, col * rgb(168, 140, 132), streak * 0.5)
    col = mix(col, rgb(92, 46, 32), np.clip(crack + pit * 0.5, 0, 1) * 0.5)
    save("sandstone", col, h, 0.9 + 0.08 * (grain - 0.5) - 0.06 * hard[row], 95, ao_strength=2.4, bake=0.45)


def make_snow():
    """Soft wind-packed snow with shallow dents and a crust that sparkles."""
    soft = fbm(160, 2.6, 1, 14)
    mid = fbm(161, 2.0, 3, 40, (1.0, 1.25))
    dents = np.zeros((N, N), F)
    r = rng(162)
    for _i in range(26):
        x, y, s = r.random() * N, r.random() * N, r.uniform(26, 60)
        dx = np.abs(U * N - x)
        dy = np.abs(V * N - y)
        d2 = np.minimum(dx, N - dx) ** 2 + (np.minimum(dy, N - dy) * r.uniform(0.9, 1.4)) ** 2
        g = np.exp(-d2 / (2 * s * s))
        dents = np.maximum(dents, g * r.uniform(0.3, 0.8))
    grain = fbm(163, 0.25, 90, 700)
    h = soft * 40 + mid * 15 - dents * 14 + fbm(164, 1.5, 16, 220) * 2.2 + grain * 1.2
    hn = norm01(h, 0, 100)
    hollow = norm01(blur(h, 20) - h + dents * 6)
    col = ramp(np.clip(1.05 - hollow * 0.95 + 0.12 * (grain - 0.5), 0, 1), (0, (178, 202, 234)), (0.45, (214, 228, 246)), (1, (244, 248, 253)))
    glint = (rng(167).random((N, N)) > 0.9935).astype(F)
    glint = np.maximum(glint, 0.55 * np.maximum(np.roll(glint, 1, 0), np.roll(glint, 1, 1)))
    rough = np.clip(0.72 + 0.12 * (grain - 0.5) - glint * 0.6, 0.06, 1)
    h2 = hn * 58 + (rng(168).random((N, N)).astype(F) - 0.5) * glint * 3.0
    save("snow", col + glint[..., None] * 0.03, h2, rough, 58, occlusion(hn, 0.7, (6, 18, 40)), bake=0.25)


def make_ice():
    """Thick blue ice: fracture planes inside, trapped bubbles, frosty patches on top."""
    deep = fbm(170, 1.6, 2, 34)
    col = ramp(np.clip(deep * 0.8 + 0.25 * (fbm(171, 1.3, 4, 120) - 0.5) + 0.1, 0, 1),
               (0, (28, 92, 158)), (0.4, (70, 150, 208)), (0.75, (132, 198, 234)), (1, (188, 228, 246)))
    h = fbm(172, 2.4, 1, 12) * 14 + fbm(173, 1.4, 6, 60) * 2.5
    glow = np.zeros((N, N), F)
    lines = np.zeros((N, N), F)
    for k, (nx, w, warp, amt) in enumerate([(3, 0.0042, 0.07, 1.0), (5, 0.005, 0.05, 0.75), (11, 0.008, 0.025, 0.4)]):
        uv = warp_uv(174 + k * 5, warp, 1, 40 + 30 * k, 1.7)
        _f, e, cid, _x, _y = cells(175 + k * 5, nx, nx, uv, k=5)
        gate = smooth(0.38, 0.6, fbm(176 + k * 5, 1.6, 2, 9))
        ln = np.exp(-e / w) * gate
        lines = np.maximum(lines, ln * amt)
        tone = rng(177 + k).random(nx * nx).astype(F)[cid]
        glow = np.maximum(glow, np.exp(-e / (0.05 + 0.09 * tone)) * gate * amt * (0.25 + 0.75 * tone))
        col = col * (1 + (tone - 0.5) * (0.2 - 0.05 * k))[..., None]
    veil = fbm(190, 0.8, 8, 300)
    col = mix(col, rgb(206, 236, 250), np.clip(glow * (0.35 + 0.65 * veil), 0, 1) * 0.55)
    bub = np.zeros((N, N), F)
    r = rng(191)
    clusters = r.random((9, 2)) * N
    for _i in range(620):
        c = clusters[r.integers(0, 9)] + r.normal(0, 70, 2)
        s = 1.5 + 8.5 * r.random() ** 4
        e = int(s) + 3
        ix, iy = np.arange(int(c[0]) - e, int(c[0]) + e + 1), np.arange(int(c[1]) - e, int(c[1]) + e + 1)
        x, y = np.meshgrid(ix - c[0], iy - c[1])
        d = np.hypot(x, y) / s
        ring = np.exp(-((d - 0.82) / 0.2) ** 2) * 0.8 + np.exp(-(((x / s + 0.35) ** 2 + (y / s + 0.4) ** 2) / 0.05)) + 0.22 * (d < 0.9)
        g = np.ix_(iy % N, ix % N)
        bub[g] = np.maximum(bub[g], ring * r.uniform(0.3, 0.9))
    col = mix(col, rgb(232, 247, 255), np.clip(bub, 0, 1) * 0.6)
    col = mix(col, rgb(244, 252, 255), np.clip(lines, 0, 1) * 0.85)
    frost = smooth(0.52, 0.95, fbm(192, 1.6, 2, 90)) * (0.35 + 0.65 * fbm(193, 0.7, 20, 400))
    col = mix(col, rgb(232, 243, 252), frost * 0.62)
    scr = np.zeros((N, N), F)
    for k in range(3):
        a = fbm(194 + k, 0.2, 60, 500, (1.0, 0.012) if k else (0.012, 1.0))
        su, sv = (U + V) % 1 if k == 2 else U, V
        scr = np.maximum(scr, smooth(0.8, 0.95, sample(a, su, sv)))
    h -= np.clip(lines, 0, 1) * 4.5 + scr * 0.7
    h += frost * 2.2
    rough = np.clip(0.07 + 0.5 * frost + 0.12 * scr + 0.3 * np.clip(lines, 0, 1) + 0.05 * veil, 0, 1)
    save("ice", col, h, rough, 24, np.clip(1 - lines * 0.25, 0, 1), bake=0.2)


def stone_face(seed, cid, dist, chip=1.0):
    """The dressed face of a cut stone: soft bevel, chipped rim, pick marks, a tilt of its own."""
    r = rng(seed)
    n = cid.max() + 1
    rim = fbm(seed + 1, 1.5, 8, 160)
    d = dist - (rim - 0.35) * 9 * chip - smooth(0.66, 0.84, fbm(seed + 2, 1.5, 6, 60)) * 20 * chip * np.exp(-dist / 14.0)
    bevel = np.clip(d / 11.0, 0, 1)
    bevel = np.sqrt(np.clip(1 - (1 - bevel) ** 2, 0, 1))
    f1, _e, hole, _x, _y = cells(seed + 3, 60, 60, warp_uv(seed + 6, 0.02, 8, 90, 1.4), k=2)      # little round pock marks
    size = r.uniform(-0.5, 0.5, 3600).astype(F)[hole]
    pits = np.clip(1 - (f1 / np.maximum(size, 1e-3)) ** 2, 0, 1) * (size > 0.05) * smooth(0.45, 0.7, fbm(seed + 5, 1.6, 2, 14))
    face = r.uniform(0, 1, n).astype(F)[cid] * 9 + fbm(seed + 4, 1.9, 3, 260) * 15 - pits * 5
    return bevel, face, pits, d


def make_brick():
    """Castle wall: big hewn blocks in courses, purple-grey, with mossy mortar."""
    uv = warp_uv(200, 0.012, 2, 24, 1.6)
    l, r_, t, b, bid, _row = bedding(203, 8, uv, (4, 6), 0.2)
    k = 10.0
    dist = -k * np.logaddexp(np.logaddexp(-l / k, -r_ / k), np.logaddexp(-t / k, -b / k))    # rounded corners
    dist = dist - 3.0
    bevel, face, pits, _d = stone_face(204, bid, dist)
    r = rng(209)
    n = bid.max() + 1
    tilt = r.normal(0, 0.045, (n, 2)).astype(F)
    face += (l - r_) * 0.5 * tilt[bid, 0] * 0.6 + (t - b) * 0.5 * tilt[bid, 1]
    # hairline cracks through a few of the blocks
    _f, ce, _c, _x, _y = cells(210, 6, 7, warp_uv(211, 0.05, 3, 60, 1.6), k=4)
    crack = np.exp(-ce / 0.013) * (r.random(n).astype(F)[bid] > 0.62) * bevel
    grit = fbm(212, 0.6, 50, 420)
    mortar = fbm(213, 1.0, 8, 200) * 9 + grit * 4
    h = np.where(bevel > 0.01, np.maximum(mortar, bevel * (40 + face + grit * 1.6) + (1 - bevel) * mortar), mortar) - crack * 12
    stone = smooth(0.05, 0.45, bevel)
    tone = r.random(n).astype(F)[bid]
    hue = r.random(n).astype(F)[bid]
    tt = np.clip(0.14 + 0.42 * tone + 0.4 * (fbm(214, 1.6, 3, 260) - 0.3) + 0.09 * (grit - 0.5) - 0.12 * pits, 0, 1)
    col = ramp(tt, (0, (62, 54, 76)), (0.45, (102, 91, 118)), (0.8, (136, 124, 148)), (1, (174, 163, 180)))
    col = mix(col, col * rgb(292, 246, 222), smooth(0.7, 0.95, hue) * 0.55)
    col = mix(col, col * rgb(222, 246, 272), smooth(0.3, 0.05, hue) * 0.5)
    col = col * (1 + 0.16 * np.exp(-((bevel - 0.8) / 0.18) ** 2) * stone)[..., None]     # worn, lighter rims
    mcol = ramp(np.clip(0.6 * fbm(215, 1.0, 6, 200) + 0.4 * grit, 0, 1), (0, (44, 38, 48)), (1, (106, 96, 104)))
    col = mix(mcol, col, stone)
    col = mix(col, rgb(36, 28, 44), crack * 0.7)
    grow = smooth(0.5, 0.66, fbm(216, 1.6, 2, 20) + 0.16 * (1 - stone) - 0.14 * stone)
    moss = np.clip(grow * (1 - stone * 0.72) * smooth(0.25, 0.6, fbm(217, 0.7, 20, 300)), 0, 1)
    col = mix(col, ramp(grit, (0, (40, 58, 34)), (1, (104, 122, 60))), moss)
    h = h + moss * (6 + 8 * grit)
    rough = lerp(0.95, 0.74 - 0.1 * tone + 0.14 * (grit - 0.5) + 0.1 * pits, stone)
    save("brick", col, h, lerp(rough, 0.97, moss), 62, ao_strength=1.7, bake=0.55)


def make_slab():
    """Castle floor: flagstones of mixed sizes, worn smooth in the middle, some of them cracked."""
    G = 8
    r = rng(230)
    owner = -np.ones((G, G), int)
    rects = []
    for (w, d) in [(3, 2), (2, 3), (2, 2), (3, 2), (2, 2), (2, 3), (2, 2), (1, 2), (2, 1), (2, 2), (2, 1), (1, 2), (2, 2), (2, 1), (1, 2), (1, 1)] * 2:
        for _try in range(60):
            x, y = r.integers(0, G, 2)
            c = [((y + j) % G, (x + i) % G) for j in range(d) for i in range(w)]
            if all(owner[q] < 0 for q in c):
                for q in c:
                    owner[q] = len(rects)
                rects.append((x, y, w, d))
                break
    for y in range(G):
        for x in range(G):
            if owner[y, x] < 0:
                owner[y, x] = len(rects)
                rects.append((x, y, 1, 1))
    R = np.array(rects, float)
    u, v = warp_uv(231, 0.014, 2, 20, 1.6)
    bid = owner[np.clip((v * G).astype(int), 0, G - 1), np.clip((u * G).astype(int), 0, G - 1)]
    lx, ly = (u * G - R[bid, 0]) % G, (v * G - R[bid, 1]) % G
    s = N / G
    skew = r.normal(0, 0.018, (len(rects), 2))[bid]            # every slab lies a little crooked
    dx, dy = (lx - R[bid, 2] / 2) * s, (ly - R[bid, 3] / 2) * s
    dx, dy = dx + dy * skew[..., 0], dy + dx * skew[..., 1]
    shr = r.uniform(0, 5, (len(rects), 2))[bid]
    hw, hd = R[bid, 2] * s / 2 - shr[..., 0], R[bid, 3] * s / 2 - shr[..., 1]
    l, r_, t, b = hw + dx, hw - dx, hd + dy, hd - dy
    k = 9.0
    dist = (-k * np.logaddexp(np.logaddexp(-l / k, -r_ / k), np.logaddexp(-t / k, -b / k))).astype(F) - 2.5
    bevel, face, pits, _d = stone_face(232, bid, dist, 0.8)
    n = len(rects)
    tilt = r.normal(0, 0.03, (n, 2)).astype(F)
    lev = r.uniform(0, 9, n).astype(F)[bid]
    _f, ce, cc, _x, _y = cells(233, 5, 5, warp_uv(234, 0.06, 3, 70, 1.6), k=4)
    broken = (r.random(n).astype(F)[bid] > 0.55)
    crack = np.exp(-ce / 0.011) * broken * bevel
    lev = lev + rng(235).uniform(-4, 4, 25).astype(F)[cc] * broken
    grit = fbm(236, 0.6, 50, 420)
    worn = smooth(10, 60, dist) * smooth(0.35, 0.7, fbm(237, 1.7, 1, 9))
    joint = fbm(238, 1.0, 8, 200) * 8 + grit * 5
    f = 30 + lev + face * lerp(0.75, 0.3, worn) + (l - r_) * 0.5 * tilt[bid, 0] + (t - b) * 0.5 * tilt[bid, 1]
    h = np.maximum(joint, bevel * (f + grit * 1.4) + (1 - bevel) * joint) - crack * 11
    stone = smooth(0.05, 0.4, bevel)
    tone, hue = r.random(n).astype(F)[bid], r.random(n).astype(F)[bid]
    tt = np.clip(0.2 + 0.36 * tone + 0.4 * (fbm(239, 1.7, 2, 260) - 0.3) + 0.08 * (grit - 0.5) + 0.12 * worn - 0.1 * pits, 0, 1)
    col = ramp(tt, (0, (72, 67, 90)), (0.45, (114, 107, 135)), (0.8, (150, 143, 168)), (1, (188, 181, 200)))
    col = mix(col, col * rgb(288, 250, 226), smooth(0.62, 0.95, hue) * 0.6)
    vein = np.exp(-np.abs(fbm(240, 1.5, 2, 60) - 0.5) / 0.012) * smooth(0.5, 0.8, fbm(241, 1.6, 2, 10))
    col = mix(col, rgb(206, 198, 220), vein * stone * 0.3)
    jc = ramp(np.clip(0.55 * fbm(242, 1.0, 6, 200) + 0.45 * grit, 0, 1), (0, (38, 32, 44)), (1, (98, 88, 96)))
    col = mix(jc, col * (1 + 0.12 * np.exp(-((bevel - 0.8) / 0.18) ** 2))[..., None], stone)
    col = mix(col, rgb(34, 28, 42), crack * 0.75)
    rough = lerp(0.95, 0.66 - 0.3 * worn + 0.16 * (grit - 0.5) + 0.12 * pits, stone)
    save("slab", col, h, rough, 46, ao_strength=1.7, bake=0.5)


def make_noise():
    """One small picture with four useful noises: R clouds, G cells, B ridges, A even white-ish dots."""
    a = fbm(300, 1.5, 2, 200, n=512)
    global N, U, V
    full = (N, U, V)
    N = 512
    c = (np.arange(N) + 0.5) / N
    V, U = (q.astype(F) for q in np.meshgrid(c, c, indexing="ij"))
    f1 = cells(301, 12, 12, k=2)[0]
    b = 1 - np.abs(fbm(302, 1.4, 3, 160, n=512) * 2 - 1)
    N, U, V = full
    w = rng(303).random((512, 512)).astype(F)
    for _i in range(12):                       # push neighbours apart until no clumps are left
        w = w - blur(w, 1.5)
        w = (np.argsort(np.argsort(w.ravel(), kind="stable"), kind="stable") / w.size).reshape(w.shape).astype(F)
    img = np.stack([norm01(a), norm01(f1), norm01(b, 1, 100), w], -1)
    Image.fromarray(np.round(img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "noise_rgba.png"))


SETS = {k[5:]: v for k, v in list(globals().items()) if k.startswith("make_")}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in (sys.argv[1:] or SETS):
        t0 = time.time()
        SETS[name]()
        print("%-10s %.1f s" % (name, time.time() - t0), flush=True)
