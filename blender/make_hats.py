"""Builds models/hats.glb: every hat of the Bear Shop, Miss Bear's bow, King Bear's crown,
his ermine collar and his cape. Each is one named object with its origin at the bear's neck
(the cape and collar: at the hips), so it drops straight onto the head joint.

    blender --background --factory-startup --python blender/make_hats.py
"""
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from bear_shapes import *          # noqa
from bear_blender import *         # noqa

reset()
rng = np.random.default_rng(3)
# cloth_* and metal_* get their weave and scratches in Godot (bear_cloth / bear_metal shaders)
C = {
    "pink": mat("cloth_pink", srgb("#F0588F"), 0.8), "blue": mat("cloth_blue", srgb("#3F7FE0"), 0.8),
    "hot": mat("cloth_hotpink", srgb("#FF3F86"), 0.7), "white": mat("cloth_white", srgb("#F6F1E6"), 0.8),
    "yellow": mat("cloth_yellow", srgb("#FFD23C"), 0.8), "navy": mat("cloth_navy", srgb("#1F3E86"), 0.8),
    "black": mat("cloth_black", srgb("#2A2830"), 0.85), "red": mat("cloth_red", srgb("#B3202C"), 0.7),
    "green": mat("cloth_leaf", srgb("#4C9A3C"), 0.7), "petal": mat("cloth_petal", srgb("#FF86B4"), 0.75),
}
GOLD = mat("metal_gold", srgb("#FFB534"), 0.28, 1.0)
PLASTIC = mat("shade_frame", (0.02, 0.02, 0.025), 0.18)
LENS = mat("shade_lens", (0.03, 0.03, 0.05), 0.04)
HALO = mat("halo_glow", srgb("#FFE58A"), 0.4, 0.0, 3.0)
RUBY, SAPPH, EMER = mat("gem_red", srgb("#E0183C"), 0.05), mat("gem_blue", srgb("#2A5BEA"), 0.05), mat("gem_green", srgb("#1FB45A"), 0.05)
PEARL = mat("pearl", srgb("#F4EADC"), 0.2)
FUR = mat("fur", (0.95, 0.93, 0.88), 0.9)
root = empty("hats", [0, 0, 0])


def bow(b, c, s, m, knot, R):
    """A plump ribbon bow: two pillowy loops with a pinched middle, two tails."""
    c = np.asarray(c)
    for side in (-1, 1):
        n, k = 13, 14
        P = np.zeros((n, k, 3))
        for i in range(n):
            t = i / (n - 1)
            w = 0.16 + 0.84 * math.sin(min(1.0, t * 1.12) * math.pi * 0.56) ** 1.2      # half height
            if t > 0.86:
                w *= math.sqrt(max(0.0, 1 - ((t - 0.86) / 0.14) ** 2)) * 0.985 + 0.015
            d = 0.30 + 0.75 * math.sin(t * math.pi) ** 0.8                                # thickness
            for j in range(k):
                a = j / k * math.tau
                y = math.cos(a) * w * 0.62
                z = math.sin(a) * d * 0.40 * (1 - 0.35 * abs(math.cos(a)))
                pinch = 0.09 * math.cos(a * 3) * (1 - t) ** 2
                P[i, j] = [side * (0.10 + t * 0.98), y * (1 + 0.10 * t) + 0.06 * t, z + pinch - 0.05 * t]
        P = (P * s) @ R.T + c
        b.grid(P, m, close_u=True, flip=side < 0, cap1=True, cap0=True, uv_scale=(2, 2))
        # tails
        T = np.zeros((7, 5, 3))
        for i in range(7):
            t = i / 6
            for j in range(5):
                u = j / 4 - 0.5
                notch = 0.14 * abs(u) * 2 if i == 6 else 0
                T[i, j] = [side * (0.10 + 0.42 * t + u * (0.16 + 0.26 * t)), -0.08 - 0.85 * t - notch, -0.10 - 0.06 * math.sin(t * 5) + 0.05 * abs(u)]
        T = (T * s) @ R.T + c
        leaf_grid(b, T, (np.array([0, 0, -0.035]) * s) @ R.T, m, flip=side > 0)
    b.ball(c + np.array([0, 0, 0.06]) * s @ R.T, np.array([0.19, 0.25, 0.23]) * s, knot, 14, 10, R)


def leaf_grid(b, P, back, m, flip=False):
    """Close a thin sheet and its shifted back into one solid with a real edge."""
    b.grid(np.concatenate([P, (P + back)[:, ::-1]], 1), m, close_u=True, flip=flip, cap0=True, cap1=True)


def ring_of(n, r, y, start=0.0):
    for i in range(n):
        a = start + i / n * math.tau
        yield i, a, np.array([math.sin(a) * r, y, math.cos(a) * r])


# ---------------------------------------------------------------- party hat
b = Build()
R = rot(6, 0, -7)
o = np.array([0.0, 0.962, 0.040])
H, r0 = 0.315, 0.138
seg = 28
stripes = 14
P = np.zeros((stripes + 1, seg + 1, 3))        # a paper cone in pink and blue spirals
for i in range(stripes + 1):
    t = i / stripes
    for j in range(seg + 1):
        a = j / seg * math.tau + t * 2.4
        r = r0 * (1 - t) + 0.006
        P[i, j] = [math.sin(a) * r, t * H, math.cos(a) * r]
P = P @ R.T + o
half = seg // 4
for k in range(4):
    b.grid(P[:, k * half:(k + 1) * half + 1], C["pink"] if k % 2 else C["blue"], uv_scale=(1, 2))
b.tube([(np.array([math.sin(a) * (r0 + 0.006), 0.004, math.cos(a) * (r0 + 0.006)]) @ R.T + o) for a in np.arange(28) / 28 * math.tau], 0.013, C["yellow"], seg=7, closed=True)
for i, a, p in ring_of(7, 1.0, 0):             # little gold dots
    t = 0.2 + 0.55 * ((i * 3) % 7) / 6
    rr = r0 * (1 - t) + 0.008
    b.ball(np.array([math.sin(a) * rr, t * H, math.cos(a) * rr]) @ R.T + o, [0.013] * 3, C["white"], 8, 6)
for i in range(46):                            # a scruffy pompom
    z = 1 - 2 * (i + 0.5) / 46
    a = i * 2.39996
    d = np.array([math.cos(a) * math.sqrt(1 - z * z), z, math.sin(a) * math.sqrt(1 - z * z)])
    b.ball(np.array([0, H + 0.012, 0]) @ R.T + o + d * 0.030, 0.0175, C["yellow"], 6, 4)
b.obj("party", NECK, root)

# ---------------------------------------------------------------- flower, tucked in by his ear
b = Build()
R = rot(-30, 14, -8)
FS = 1.45
o = np.array([0.150, 0.932, 0.222])
for i in range(5):
    a = i / 5 * math.tau + 0.3
    n, k = 9, 9
    P = np.zeros((n, k, 3))
    for x in range(n):
        t = x / (n - 1)
        w = 0.034 * math.sin(math.pi * min(1, 0.10 + t * 0.90) ** 0.75) ** 0.8 + 0.004
        for y in range(k):
            u = y / (k - 1) * 2 - 1
            rad = 0.018 + t * 0.074 - 0.010 * (abs(u) < 0.2) * (t > 0.9)
            zz = 0.012 + 0.016 * math.sin(t * math.pi) - 0.010 * u * u * (0.3 + t) + 0.004 * t
            q = np.array([u * w, rad, zz])
            c, s = math.cos(a), math.sin(a)
            P[x, y] = [q[0] * c - q[1] * s, q[0] * s + q[1] * c, q[2]]
    P = P * FS @ R.T + o
    leaf_grid(b, P, np.array([0, 0, -0.006]) @ R.T, C["petal"], flip=True)
b.ball(np.array([0, 0, 0.018]) * FS @ R.T + o, np.array([0.027, 0.027, 0.018]) * FS, C["yellow"], 14, 8, R)
for i in range(16):
    a, r = i * 2.4, 0.022 * math.sqrt(i / 16)
    b.ball(np.array([math.cos(a) * r, math.sin(a) * r, 0.036 - 6 * r * r]) * FS @ R.T + o, 0.0048 * FS, C["yellow"], 6, 4)
b.tube([np.array(p) * FS @ R.T + o for p in ([0, 0, 0.0], [0.004, -0.05, -0.012], [-0.004, -0.105, -0.045])], 0.0085, C["green"], seg=7)
for side in (-1, 1):
    L = np.zeros((7, 5, 3))
    for x in range(7):
        t = x / 6
        for y in range(5):
            u = y / 4 * 2 - 1
            w = 0.022 * math.sin(math.pi * t) ** 0.8
            L[x, y] = [side * (0.01 + t * 0.085), -0.055 + u * w + t * 0.02, -0.006 + 0.008 * abs(u) - 0.02 * t * t]
    L = L * FS @ R.T + o
    leaf_grid(b, L, np.array([0, 0, -0.008]) @ R.T, C["green"], flip=side < 0)
b.obj("flower", NECK, root)

# ---------------------------------------------------------------- bows
b = Build()
bow(b, [0.0, 1.015, 0.085], 0.215, C["pink"], C["hot"], rot(-14, 0, 0))
b.obj("bow", NECK, root)
b = Build()
bow(b, [0.185, 0.985, 0.115], 0.165, C["hot"], C["pink"], rot(-12, 22, -16))
b.obj("miss_bow", NECK, root)

# ---------------------------------------------------------------- ball cap
b = Build()
capc = np.array([0.0, 0.850, 0.020])
CR = np.array([0.300, 0.190, 0.285])
R = rot(-7, 0, 0)
n, k = 9, 36
P = np.zeros((n, k, 3))
for i in range(n):
    t = i / (n - 1) * math.pi / 2
    for j in range(k):
        a = j / k * math.tau
        seam = 1 - 0.012 * (abs(math.sin(a * 3)) < 0.18)
        P[i, j] = [math.sin(a) * math.cos(t) * CR[0] * seam, math.sin(t) ** 0.92 * CR[1], math.cos(a) * math.cos(t) * CR[2] * seam]
P = P @ R.T + capc
b.grid(P, C["blue"], close_u=True, uv_scale=(6, 2))
b.tube([p for p in P[0]], 0.012, C["navy"], seg=7, closed=True)
b.ball(P[-1, 0] + [0, 0.004, 0], [0.022, 0.014, 0.022], C["navy"], 12, 6)
for j in range(6):                             # stitched seams
    a = (j / 6 + 1 / 12) * math.tau
    b.tube([(np.array([math.sin(a) * math.cos(t) * CR[0], math.sin(t) ** 0.92 * CR[1], math.cos(a) * math.cos(t) * CR[2]]) * 1.002) @ R.T + capc for t in np.linspace(0.05, 1.5, 8)], 0.0038, C["navy"], seg=5, caps=False)
nb, kb = 7, 17                                 # the peak
top = np.zeros((nb, kb, 3))
for i in range(nb):
    t = i / (nb - 1)
    for j in range(kb):
        a = (j / (kb - 1) - 0.5) * math.radians(124)
        r = 1.0 + t * 0.62 * math.cos(a * 1.25) ** 0.7
        top[i, j] = [math.sin(a) * CR[0] * (1 + t * 0.10), 0.010 - 0.060 * t * t - 0.045 * math.sin(a) ** 2 * (0.4 + t), math.cos(a) * CR[2] * r]
under = top - [0, 0.017, 0]
b.grid(top @ R.T + capc, C["navy"], uv_scale=(6, 2))
b.grid(under @ R.T + capc, C["navy"], flip=True, uv_scale=(6, 2))
b.tube(((top[-1] + under[-1]) / 2) @ R.T + capc, 0.0095, C["navy"], seg=6)
bp = np.array([0, 0.088, CR[2] * 0.90]) @ R.T + capc         # badge: a white paw print
RB = rot(-32, 0, 0)
b.ball(bp, [0.060, 0.055, 0.012], C["white"], 20, 8, RB)
b.ball(bp + np.array([0, -0.012, 0.011]) @ RB.T, [0.024, 0.019, 0.006], C["blue"], 12, 6, RB)
for x, y in ((-0.028, 0.012), (-0.010, 0.026), (0.010, 0.026), (0.028, 0.012)):
    b.ball(bp + np.array([x, y, 0.009]) @ RB.T, [0.0085, 0.0105, 0.005], C["blue"], 8, 5, RB)
b.obj("cap", NECK, root)

# ---------------------------------------------------------------- cool shades
b = Build()
for m in (-1, 1):
    M = np.array([m, 1, 1.0])
    c = np.array([0.166, 0.688, 0.340])
    R = rot(-3, 20, 0)
    k = 28
    out, inn, lens = [], [], []
    for j in range(k):
        a = j / k * math.tau
        ca, sa = math.cos(a), math.sin(a)
        e = (abs(ca) ** 3.2 + abs(sa) ** 3.2) ** (-1 / 3.2)
        x, y = ca * e * 0.097, sa * e * 0.073
        x *= 1 + 0.12 * (y / 0.073)            # wider at the top
        y += 0.010 * (x / 0.097) * (y > 0)
        out.append([x, y, -0.35 * (x * x) * 1.6])
    out = np.array(out)
    pts = (out @ R.T + c) * M
    b.tube(pts if m > 0 else pts[::-1], 0.0135, PLASTIC, seg=8, closed=True, up=(np.array([0, 0, 1.0]) @ R.T) * M)
    rows = []
    for s in (1.0, 0.8, 0.6, 0.4, 0.2, 0.04):      # squarish at the frame, round in the middle
        w = s ** 1.5
        rows.append([[(q[0] * w + 0.085 * math.cos(j / k * math.tau) * (1 - w)) * s, (q[1] * w + 0.064 * math.sin(j / k * math.tau) * (1 - w)) * s,
                      0.012 * (1 - s * s) - 0.56 * (q[0] * s) ** 2] for j, q in enumerate(out)])
    rows = np.array(rows)
    b.grid((rows @ R.T + c) * M, LENS, close_u=True, flip=m < 0, cap1=True)
    b.grid((rows @ R.T + c - np.array([0, 0, 0.006]) @ R.T) * M, LENS, close_u=True, flip=m > 0)
    hinge = (np.array([0.103, 0.045, -0.006]) @ R.T + c)
    arm_ = [hinge, hinge + [0.022, 0.001, -0.014]]
    for z, y in ((0.20, 0.722), (0.12, 0.726), (0.03, 0.728), (-0.05, 0.712)):      # hugs his cheek fur
        arm_.append(surface(head, [0, y, z], [1, 0, 0]) + [0.047, 0, 0])
    b.tube(np.array(arm_) * M, [0.0135, 0.0135, 0.0125, 0.0115, 0.0105, 0.009], PLASTIC, seg=7)
    b.ball((hinge + [0.012, 0, 0.010]) * M, [0.010, 0.006, 0.004], GOLD, 8, 5)
b.tube([[-0.074, 0.712, 0.372], [-0.035, 0.726, 0.386], [0, 0.729, 0.390], [0.035, 0.726, 0.386], [0.074, 0.712, 0.372]], 0.0115, PLASTIC, seg=8)
b.obj("shades", NECK, root)

# ---------------------------------------------------------------- top hat
b = Build()
R = rot(-5, 0, -9)
o = np.array([0.0, 0.930, 0.040])
def curl(P, a):
    r = np.linalg.norm(P[..., [0, 2]], axis=-1)
    P[..., 1] += 0.030 * smooth(0.17, 0.26, r) * np.abs(np.sin(a))[None] ** 1.5
    return P
b.lathe([(0.10, -0.010), (0.200, -0.008), (0.243, 0.000), (0.252, 0.008), (0.248, 0.017), (0.238, 0.019), (0.190, 0.012), (0.158, 0.014),
         (0.150, 0.030), (0.146, 0.090), (0.150, 0.190), (0.164, 0.268), (0.168, 0.284), (0.163, 0.295), (0.150, 0.299), (0.075, 0.293), (0.0005, 0.290)],
        C["black"], o, 40, R, wobble=curl, uv_scale=(5, 4))
b.lathe([(0.147, 0.022), (0.1575, 0.024), (0.1555, 0.055), (0.1535, 0.082), (0.146, 0.084)], C["red"], o, 40, R, uv_scale=(5, 1))
e = np.array([[math.sin(a) * 0.250, 0.010 + 0.030 * abs(math.sin(a)) ** 1.5, math.cos(a) * 0.250] for a in np.arange(40) / 40 * math.tau])
b.tube(e @ R.T + o, 0.0062, C["white"], seg=6, closed=True)        # silk piping, like the sprite's outline
e = np.array([[math.sin(a) * 0.167, 0.290, math.cos(a) * 0.167] for a in np.arange(36) / 36 * math.tau])
b.tube(e @ R.T + o, 0.0050, C["white"], seg=6, closed=True)
b.box(np.array([0, 0.053, 0.156]) @ R.T + o, [0.026, 0.022, 0.007], GOLD, 0.005, 2, R)      # a small gold buckle
b.obj("tophat", NECK, root)

# ---------------------------------------------------------------- halo
b = Build()
R = rot(8, 0, 0)
b.tube([np.array([math.sin(a) * 0.175, 0, math.cos(a) * 0.175]) @ R.T + [0, 1.235, 0.0] for a in np.arange(40) / 40 * math.tau], 0.0215, HALO, seg=12, closed=True)
b.obj("halo", [0, 1.235, 0], root)


# ---------------------------------------------------------------- crowns
def crown(b, o, R, r, h, n, balls, gems, flare=1.18, gy=0.20, gs=1.0):
    seg = n * 8
    a = np.arange(seg) / seg * math.tau
    pt = np.abs(((a / math.tau * n) % 1.0) - 0.5) * 2            # 1 at the points, 0 in the dips
    rows_o, rows_i = [], []
    thick = 0.013
    for f in (0.0, 0.34, 0.62, 1.0):
        top = h * (0.50 + 0.50 * pt ** 1.25)
        y = f * top
        rr = r * (1 + (flare - 1) * (y / h) ** 1.3)
        rows_o.append(np.stack([np.sin(a) * rr, y, np.cos(a) * rr], -1))
        rows_i.append(np.stack([np.sin(a) * (rr - thick), y, np.cos(a) * (rr - thick)], -1))
    P = np.array(rows_o + rows_i[::-1]) @ R.T + o
    b.grid(P, GOLD, close_u=True, uv_scale=(6, 2))
    edge = (rows_o[-1] + rows_i[-1]) / 2
    b.tube(edge @ R.T + o, 0.0095, GOLD, seg=6, closed=True)      # a rolled, rounded edge
    for y, w in ((0.012, 0.015), (h * (gy + 0.17), 0.0085)):
        rr = r * (1 + (flare - 1) * (y / h) ** 1.3) + 0.002
        b.tube(np.stack([np.sin(a[::2]) * rr, np.full(seg // 2, y), np.cos(a[::2]) * rr], -1) @ R.T + o, w, GOLD, seg=7, closed=True)
    for i in range(n):
        t = (i + 0.0) / n * math.tau
        rr = r * flare
        b.ball(np.array([math.sin(t) * rr, h + balls * 0.7, math.cos(t) * rr]) @ R.T + o, balls, GOLD if balls < 0.02 else PEARL, 12, 8)
        g = (i + 0.5) / n * math.tau
        for ang, y, s, mm in ((t, h * gy, 1.15 * gs, gems[i % len(gems)]), (g, h * gy, 0.8 * gs, gems[(i + 1) % len(gems)])):
            rr = r * (1 + (flare - 1) * (y / h) ** 1.3)
            G = R @ rot(0, math.degrees(ang), 0)
            p = np.array([math.sin(ang) * (rr + 0.002), y, math.cos(ang) * (rr + 0.002)]) @ R.T + o
            b.ball(p, np.array([0.0205, 0.0205, 0.009]) * s, GOLD, 12, 6, G)
            b.ball(p, np.array([0.0150, 0.0150, 0.0165]) * s, mm, 8, 5, G)


b = Build()
crown(b, np.array([0, 0.938, 0.035]), rot(-3, 0, -5), 0.150, 0.150, 6, 0.0165, [RUBY, SAPPH])
b.obj("crown", NECK, root)

b = Build()
o, R = np.array([0, 0.945, 0.020]), rot(-3, 0, 0)
crown(b, o, R, 0.205, 0.225, 7, 0.024, [RUBY, EMER, SAPPH], 1.22, 0.40, 1.35)
b.lathe([(0.195, 0.03), (0.205, 0.09), (0.190, 0.150), (0.130, 0.190), (0.06, 0.196), (0.0005, 0.190)], C["red"], o, 36, R, uv_scale=(5, 3))   # velvet cap
for i in range(4):                                                                     # gold arches and the orb
    a = i / 4 * math.tau + math.pi / 4
    b.tube([np.array([math.sin(a) * rr, y, math.cos(a) * rr]) @ R.T + o for rr, y in ((0.212, 0.10), (0.215, 0.17), (0.172, 0.236), (0.095, 0.262), (0.0, 0.255))], 0.0115, GOLD, seg=7)
b.ball(np.array([0, 0.282, 0]) @ R.T + o, 0.031, GOLD, 16, 10)
b.ball(np.array([0, 0.320, 0]) @ R.T + o, [0.013, 0.018, 0.013], RUBY, 10, 6)
b.obj("king_crown", NECK, root)


# the fluffy ermine band under the crown and his collar are real fur (see fur.gdshader)
def ermine(V, dots, r):
    d = np.min(np.linalg.norm(V[:, None] - np.asarray(dots)[None], axis=-1), axis=1)
    w = smooth(r, r * 0.55, d)[:, None]
    col = srgb("#F7F1E6") * (1 - w) + srgb("#2A211E") * w
    return np.concatenate([col, np.full((len(V), 1), 0.48)], 1)


def fur_ring(name, center, rx, rz, tube_r, pivot, tilt, dots, rows=9, cols=40, drop=0.0, a0=0.0, a1=math.tau, parent=None):
    closed = abs(a1 - a0 - math.tau) < 1e-6
    A = np.linspace(a0, a1, cols + 1)
    V, N, UV, F = [], [], [], []
    T = rot(tilt, 0, 0)
    for i, a in enumerate(A):
        c = np.array([math.sin(a) * rx, -drop * math.cos(a) * 1.0, math.cos(a) * rz])
        out = np.array([math.sin(a), 0, math.cos(a)])
        end = 1.0 if closed else math.sin(math.pi * min(1.0, (0.06 + i / cols * 0.88))) ** 0.35
        for j in range(rows + 1):
            t = j / rows * math.tau
            n = out * math.cos(t) + np.array([0, 1, 0]) * math.sin(t)
            V.append(T @ (c + n * tube_r * end) + center)
            N.append(T @ n)
            UV.append((a * (rx + rz) / 2, j / rows * math.tau * tube_r))
    V, N = np.array(V), np.array(N)
    w = rows + 1
    uvs = []
    for i in range(cols):
        for j in range(rows):
            q = [i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1, i * w + j + 1]
            F.append(q)
            uvs += [UV[k] for k in q]
    P = [T @ np.array([math.sin(a) * (rx + tube_r * 0.9 * math.cos(e)), -drop * math.cos(a) + tube_r * 0.9 * math.sin(e), math.cos(a) * (rz + tube_r * 0.9 * math.cos(e))]) + center for a, e in dots]
    mesh(name, V, F, pivot, parent or root, FUR, uvs, N, ermine(V, P, 0.032))


dots = [(i / 11 * math.tau, 0.5 * (-1) ** i) for i in range(11)]
fur_ring("king_ermine", np.array([0, 0.936, 0.020]), 0.205, 0.205, 0.032, NECK, -3, dots)
dots = [(i / 13 * math.tau, 0.75 + 0.45 * (-1) ** i) for i in range(13)]
fur_ring("king_collar", np.array([0, 0.452, -0.005]), 0.232, 0.200, 0.062, HIP, 6, dots, 10, 40, 0.035)


cape("king_cape", root, HIP, C["red"], mat("cloth_ermine", srgb("#F7F1E6"), 0.9), 0.455, 0.045, 0.262, 0.400, 112, 6,
     trim_r=0.024, lining=mat("cloth_lining", srgb("#7A1220"), 0.7))

export(os.path.join(HERE, "..", "models", "hats.glb"))
