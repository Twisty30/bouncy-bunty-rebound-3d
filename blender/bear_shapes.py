"""Shapes shared by the bear, his hats and his costume (make_bear.py, make_hats.py,
make_doomsday.py).

Everything is modelled in GAME space (x right, y up, z toward the camera, feet at y = 0) as
soft blobs: small distance functions melted together. A round grid of quads is then shrunk
onto the blob, so every part has clean even quads, and flat fur coordinates measured in game
units. to_blender() turns the numbers into Blender's axes at the very end.
"""
import math
import numpy as np

# joints, in game space
NECK = np.array([0.0, 0.46, 0.0])
HIP = np.array([0.0, 0.20, 0.0])
SHOULDER = np.array([0.185, 0.425, 0.0])     # left arm (his left is +x)
LEG = np.array([0.105, 0.19, 0.0])
EAR = np.array([0.166, 0.915, -0.015])
TAIL = np.array([0.0, 0.215, -0.17])
JAW = np.array([0.0, 0.565, 0.20])
EYE = np.array([0.170, 0.682, 0.262])
HEAD_C = np.array([0.0, 0.70, 0.0])


# ------------------------------------------------------------------ distance functions
def ell(p, c, r):
    q = (p - np.asarray(c)) / np.asarray(r)
    k = np.linalg.norm(q, axis=-1)
    g = np.linalg.norm(q / np.asarray(r), axis=-1)
    return k * (k - 1.0) / np.maximum(g, 1e-9)


def sup(p, c, r, e):
    """Squarish ellipsoid: e = 2 is round, higher is boxier."""
    q = np.abs((p - np.asarray(c)) / np.asarray(r))
    k = (q ** e).sum(-1) ** (1.0 / e)
    return (k - 1.0) * min(r)


def cap(p, a, b, r0, r1=None):
    r1 = r0 if r1 is None else r1
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(p - (a + t[..., None] * d), axis=-1) - (r0 + (r1 - r0) * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def sym(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    return q


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ the bear's blobs
def head(p):
    q = sym(p)
    d = sup(p, HEAD_C + [0, 0.005, -0.01], [0.335, 0.262, 0.285], 2.45)
    d = smin(d, ell(q, [0.175, 0.60, 0.07], [0.185, 0.155, 0.195]), 0.10)      # chubby cheeks
    d = smin(d, ell(q, [0.0, 0.592, 0.265], [0.135, 0.092, 0.115]), 0.07)      # muzzle
    d = smin(d, ell(q, [0.052, 0.585, 0.325], [0.066, 0.058, 0.055]), 0.035)   # its two lips
    d = smax(d, -ell(q, EYE + [0.006, 0.0, 0.055], [0.075, 0.085, 0.055]), 0.05)  # eye sockets
    return d


def body(p):
    d = ell(p, [0, 0.285, 0.0], [0.205, 0.205, 0.180])
    d = smin(d, ell(p, [0, 0.245, 0.055], [0.165, 0.155, 0.155]), 0.08)        # round tummy
    d = smin(d, ell(p, [0, 0.41, -0.01], [0.165, 0.11, 0.135]), 0.08)
    return d


def king_body(p):
    d = ell(p, [0, 0.29, 0.0], [0.265, 0.225, 0.215])
    d = smin(d, ell(p, [0, 0.245, 0.075], [0.215, 0.180, 0.19]), 0.08)
    d = smin(d, ell(sym(p), [0.135, 0.43, -0.01], [0.135, 0.105, 0.15]), 0.09)  # big shoulders
    return d


def ear(p):
    """Left ear: a thick round dish, hollowed at the front."""
    c = EAR + [0.012, 0.055, 0.0]
    d = ell(p, c, [0.132, 0.124, 0.066])
    d = smin(d, ell(p, EAR + [-0.004, -0.02, 0.0], [0.122, 0.085, 0.068]), 0.05)
    return smax(d, -ell(p, c + [0.0, 0.004, 0.075], [0.084, 0.080, 0.052]), 0.035)


def arm(p):
    s = SHOULDER
    d = cap(p, s + [0.0, 0.0, 0.0], s + [0.060, -0.135, 0.012], 0.068, 0.066)
    d = smin(d, ell(p, s + [0.070, -0.165, 0.020], [0.074, 0.070, 0.080]), 0.05)
    return d


def leg(p):
    l = LEG
    d = cap(p, l + [0, 0.02, 0], l + [0.004, -0.10, 0.0], 0.092, 0.084)
    d = smin(d, ell(p, l + [0.010, -0.128, 0.046], [0.088, 0.062, 0.128]), 0.045)
    return smax(d, -(p[..., 1] - 0.012), 0.03)          # flat soles


def tail(p):
    return ell(p, TAIL + [0, 0.02, -0.045], [0.066, 0.066, 0.062])


def jaw(p):
    return ell(p, [0, 0.536, 0.255], [0.098, 0.046, 0.090])


# ------------------------------------------------------------------ quads shrunk onto a blob
FACES = [((0, 0, 1), (1, 0, 0), (0, 1, 0)), ((0, 0, -1), (-1, 0, 0), (0, 1, 0)),
         ((1, 0, 0), (0, 0, -1), (0, 1, 0)), ((-1, 0, 0), (0, 0, 1), (0, 1, 0)),
         ((0, 1, 0), (1, 0, 0), (0, 0, -1)), ((0, -1, 0), (1, 0, 0), (0, 0, 1))]


def wrap(sdf, center, ext, n, reach=1.0, seed=0):
    """Quad sphere of n x n quads per side, shrunk onto sdf along rays from center.
    Returns verts, quads, uvs (per corner, in game units) and smooth normals."""
    center, ext = np.asarray(center, float), np.asarray(ext, float)
    rng = np.random.default_rng(seed)
    t = np.tan(np.linspace(-1, 1, n + 1) * math.pi / 4)
    verts, quads, uvs, index = [], [], [], {}
    for f, (nn, uu, vv) in enumerate(FACES):
        nn, uu, vv = map(np.array, (nn, uu, vv))
        g = nn + t[:, None, None] * uu + t[None, :, None] * vv      # [i, j, 3]
        g = g / np.linalg.norm(g, axis=-1, keepdims=True)
        d = g * ext
        d = d / np.linalg.norm(d, axis=-1, keepdims=True)
        lo = np.zeros(d.shape[:2])
        hi = np.full(d.shape[:2], reach)
        for _ in range(30):
            mid = (lo + hi) / 2
            inside = sdf(center + d * mid[..., None]) < 0
            lo = np.where(inside, mid, lo)
            hi = np.where(inside, hi, mid)
        P = center + d * lo[..., None]
        u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])
        v = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=-1).mean(0))])
        off = rng.random(2)
        ids = np.zeros((n + 1, n + 1), int)
        for i in range(n + 1):
            for j in range(n + 1):
                key = tuple(np.round(g[i, j], 5) + 0.0)
                if key not in index:
                    index[key] = len(verts)
                    verts.append(P[i, j])
                ids[i, j] = index[key]
        for i in range(n):
            for j in range(n):
                c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                quads.append([ids[a] for a in c])
                uvs += [(u[a] + off[0], v[b] + off[1]) for a, b in c]
    V = np.array(verts)
    return V, quads, np.array(uvs), normals(sdf, V)


def normals(sdf, V, e=0.004):
    N = np.stack([sdf(V + np.eye(3)[a] * e) - sdf(V - np.eye(3)[a] * e) for a in range(3)], -1)
    return N / np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-9)


def surface(sdf, origin, direction, reach=1.0):
    """Where a ray from inside the blob comes out."""
    o, d = np.asarray(origin, float), np.asarray(direction, float)
    d = d / np.linalg.norm(d)
    lo, hi = 0.0, reach
    for _ in range(30):
        m = (lo + hi) / 2
        if sdf((o + d * m)[None])[0] < 0:
            lo = m
        else:
            hi = m
    return o + d * lo


def mirror(V, quads, uvs, N):
    V, N = V * [-1, 1, 1], N * [-1, 1, 1]
    q2 = [q[::-1] for q in quads]
    uv2 = np.asarray(uvs).reshape(-1, 4, 2)[:, ::-1].reshape(-1, 2) + 0.37
    return V, q2, uv2, N


# ------------------------------------------------------------------ Blender
def to_blender(v):
    v = np.asarray(v, float)
    return np.stack([v[..., 0], -v[..., 2], v[..., 1]], -1)


def srgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
