"""Builds models/doomsday.glb: the DOOMSDAY costume, worn over the bear. One object per joint
(doom_head on the head joint and so on), so it moves with him: a hooded green cloak, a riveted
iron mask with glowing eye slits, plated arms and boots, a green tunic with a belt and two
gold clasps.

    blender --background --factory-startup --python blender/make_doomsday.py
"""
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from bear_shapes import *          # noqa
from bear_blender import *         # noqa

reset()
GREEN = mat("cloth_doom", srgb("#37663D"), 0.85)
DEEP = mat("cloth_doomdark", srgb("#1E3A24"), 0.9)
IRON = mat("metal_iron", srgb("#96939A"), 0.42, 1.0)
DIRON = mat("metal_darkiron", srgb("#5A5860"), 0.5, 1.0)
GOLD = mat("metal_gold", srgb("#E2B234"), 0.3, 1.0)
LEATHER = mat("leather", srgb("#5C3218"), 0.6)
VOID = mat("void", (0.012, 0.018, 0.014), 0.7)
EYES = mat("doom_eye", srgb("#4DFF6B"), 0.3, 0.0, 4.0)
root = empty("doomsday", [0, 0, 0])


# ------------------------------------------------------------------ head: hood and mask
def skull(p):
    """The head without its muzzle, puffed out a little: what the hood lies on."""
    q = sym(p)
    d = sup(p, HEAD_C + [0, 0.005, -0.012], [0.335, 0.262, 0.285], 2.35)
    d = smin(d, ell(q, [0.150, 0.60, 0.05], [0.190, 0.160, 0.200]), 0.12)
    return d


def hood(p):
    q = sym(p)
    d = skull(p) - 0.050
    d = smin(d, ell(q, EAR + [-0.01, 0.0, -0.01], [0.13, 0.085, 0.10]), 0.08)       # lifted by the ears
    d = smin(d, ell(p, [0, 0.47, -0.03], [0.27, 0.10, 0.23]), 0.10)                  # gathers at the neck
    d = smin(d, sup(p, [0, 0.655, 0.095], [0.335, 0.272, 0.262], 2.3), 0.05)          # comes forward round the face
    d = smin(d, ell(p, [0, 0.890, 0.235], [0.17, 0.070, 0.135]), 0.08)               # a brow that hangs over the mask
    return d


def mask(p):
    q = sym(p)
    d = skull(p) - 0.004
    d = smin(d, ell(p, [0, 0.592, 0.245], [0.125, 0.105, 0.110]), 0.06)
    d = smin(d, cap(q, [0.02, 0.775, 0.268], [0.235, 0.795, 0.205], 0.030), 0.03)    # brow ridge
    d = smax(d, -ell(q, EYE + [0.0, 0.0, 0.050], [0.088, 0.066, 0.050]), 0.020)      # eye sockets
    return d


def polar(sdf, c, a0, a1, rows, cols, ease=1.0):
    """Points on a blob seen from c: a = angle away from straight ahead, from a0(theta) to a1(theta)."""
    P = np.zeros((rows, cols, 3))
    for j in range(cols):
        th = j / cols * math.tau
        for i in range(rows):
            t = (i / (rows - 1)) ** ease
            a = a0(th) * (1 - t) + a1(th) * t
            d = np.array([math.sin(a) * math.cos(th), math.sin(a) * math.sin(th), math.cos(a)])
            P[i, j] = surface(sdf, c, d)
    return P


HC = HEAD_C + [0, -0.045, 0.0]


def opening(th):
    """Edge of the hood: an egg, wide at the cheeks and a little pointed at the top."""
    s, c = math.sin(th), math.cos(th)
    return 0.90 - 0.13 * max(0.0, -s) ** 2 - 0.22 * max(0.0, s) ** 1.6 + 0.05 * max(0.0, s) ** 12


b = Build()
H = polar(hood, HC, opening, lambda th: math.pi - 0.0005, 18, 48, 0.9)
for i in range(18):                              # soft folds running back from the face
    for j in range(48):
        th = j / 48 * math.tau
        t = i / 17
        w = 0.0065 * math.sin(th * 9 + 1.2 * math.sin(t * 5)) * math.sin(math.pi * min(1, t * 1.5)) ** 0.7
        d = (H[i, j] - HC) / np.linalg.norm(H[i, j] - HC)
        H[i, j] = H[i, j] + d * w
rim = H[0]
to_c = HC + np.array([0, 0, 0.30]) - rim
to_c = to_c / np.linalg.norm(to_c, axis=1, keepdims=True)
# the edge rolls over softly and runs back into the dark
roll = [rim + to_c * 0.050 + [0, 0, -0.150], rim + to_c * 0.040 + [0, 0, -0.060], rim + to_c * 0.030 + [0, 0, -0.012], rim + to_c * 0.016 + [0, 0, 0.010], rim + to_c * 0.004 + [0, 0, 0.010]]
b.grid(np.concatenate([np.array(roll[2:]), H]), GREEN, close_u=True, flip=True, uv_scale=(4, 2))
b.grid(np.array(roll[:3]), DEEP, close_u=True, flip=True)
# the iron mask
MC = HEAD_C + [0, -0.03, 0.02]
b.grid(polar(mask, MC, lambda th: 0.0005, lambda th: 1.20, 20, 56)[::1], IRON, close_u=True, flip=True, uv_scale=(4, 2))


def on_mask(x, y, lift=0.0, sdf=mask):
    p = surface(sdf, [x * 0.55, y * 0.55 + 0.67 * 0.45, 0.02], [x * 0.45, (y - 0.67) * 0.45, 0.30 - 0.02])
    # aim again so that x and y come out right
    lo, hi = 0.0, 0.7
    for _ in range(26):
        m = (lo + hi) / 2
        if sdf(np.array([[x, y, m]]))[0] < 0:
            lo = m
        else:
            hi = m
    p = np.array([x, y, lo])
    n = normals(sdf, p[None])[0]
    return p + n * lift, n


def aim(n):
    """Rotation that turns +z to n."""
    y = np.array([0, 1.0, 0]) - n * n[1]
    y /= np.linalg.norm(y)
    return np.stack([np.cross(y, n), y, n], 1)


def rivet(x, y, r=0.0105):
    p, n = on_mask(x, y, 0.001)
    b.ball(p, [r, r, r * 0.7], DIRON, 8, 5, aim(n))


for m in (-1, 1):
    # sunken black sockets with a burning slit, lids of iron above
    p, n = on_mask(0.166 * m, 0.680, 0.004)
    A = aim(n) @ rot(0, 0, 7 * m)
    b.ball(p, [0.083, 0.055, 0.014], VOID, 20, 8, A)
    b.ball(p + n * 0.007, [0.064, 0.0225, 0.0125], EYES, 18, 8, A)
    lid = [on_mask(0.166 * m + x * m, 0.726 + 0.12 * x - 1.6 * x * x, 0.007)[0] for x in np.linspace(-0.105, 0.100, 9)]
    b.tube(lid, [0.010, 0.015, 0.018, 0.019, 0.019, 0.019, 0.018, 0.015, 0.010], IRON, seg=8)
    seam = [on_mask(0.166 * m + x * m, 0.632 - 0.05 * x, 0.001)[0] for x in np.linspace(-0.085, 0.115, 7)]
    b.tube(seam, 0.0050, DIRON, seg=5)
    for x, y in ((0.060, 0.830), (0.150, 0.838), (0.236, 0.800), (0.286, 0.735), (0.292, 0.655), (0.262, 0.575), (0.205, 0.525)):
        rivet(x * m, y)
    # breathing slots either side of the nose plate
    for i in range(3):
        q = [on_mask((0.098 + 0.027 * i) * m, y, 0.0015)[0] for y in np.linspace(0.602 - 0.006 * i, 0.528 + 0.010 * i, 5)]
        b.tube(q, 0.0068, VOID, seg=6)
seam = [on_mask(0, y, 0.001)[0] for y in np.linspace(0.90, 0.74, 7)]
b.tube(seam, 0.0055, DIRON, seg=5)
# nose plate: a riveted shield down the middle
W = [(0.735, 0.022), (0.700, 0.034), (0.655, 0.050), (0.610, 0.060), (0.560, 0.062), (0.520, 0.054), (0.498, 0.040)]
rows = []
for y, w in W:
    r = []
    for u in np.linspace(-1, 1, 7):
        lift = 0.016 if abs(u) < 0.9 else -0.004
        r.append(on_mask(u * w, y, lift)[0])
    rows.append(r)
b.grid(np.array(rows)[::-1], DIRON, uv_scale=(1, 2))
for y in (0.592, 0.566, 0.540):
    b.tube([on_mask(x, y, 0.019)[0] for x in np.linspace(-0.036, 0.036, 5)], 0.0058, VOID, seg=6)
for x, y in ((-0.046, 0.622), (0.046, 0.622), (-0.042, 0.516), (0.042, 0.516)):
    p, n = on_mask(x, y, 0.017)
    b.ball(p, [0.0085, 0.0085, 0.006], IRON, 8, 5, aim(n))
b.obj("doom_head", NECK, root, sharp=50)

for s, m in (("l", 1), ("r", -1)):
    M = np.array([m, 1, 1.0])
    b = Build()
    c = EAR + [0.010, 0.050, -0.004]

    def doom_ear(p):
        d = ell(p, c, [0.138, 0.128, 0.078])
        return smin(d, ell(p, EAR + [-0.004, -0.03, 0.0], [0.142, 0.095, 0.095]), 0.05)

    V, F, UV, N = wrap(doom_ear, c - [0, 0.02, 0], [0.14, 0.13, 0.08], 7)
    if m < 0:
        V, F, UV, N = mirror(V, F, UV, N)
    b.faces(V, F, GREEN, uvs=UV)
    b.obj("doom_ear_" + s, EAR * M, root, weighted=False)

    # arm: pauldron, two bands, gauntlet and iron claws
    b = Build()
    S = SHOULDER
    ax = np.array([0.060, -0.135, 0.012])
    ax = ax / np.linalg.norm(ax)
    X = np.cross(ax, [0, 0, 1.0]); X /= np.linalg.norm(X)
    Rm = np.stack([X, -ax, np.cross(X, -ax)], 1)
    if np.linalg.det(Rm) < 0:
        Rm[:, 0] *= -1
    D = np.diag(M)
    Rs = D @ Rm @ (D if m < 0 else np.eye(3))

    def seg_(prof, mt):
        b.lathe(prof[::-1], mt, S * M, 20, Rs, uv_scale=(3, 1))      # listed from the shoulder down

    seg_([(0.0005, 0.122), (0.050, 0.113), (0.085, 0.080), (0.103, 0.032), (0.106, 0.004), (0.099, -0.004), (0.085, 0.000)], IRON)
    seg_([(0.0005, 0.112), (0.045, 0.104), (0.078, 0.070), (0.090, 0.020), (0.088, -0.030), (0.086, -0.075), (0.074, -0.095)], GREEN)
    seg_([(0.076, -0.066), (0.095, -0.070), (0.100, -0.082), (0.097, -0.112), (0.100, -0.128), (0.094, -0.140), (0.080, -0.140)], IRON)
    seg_([(0.080, -0.132), (0.090, -0.136), (0.091, -0.150), (0.080, -0.156)], DIRON)
    hand = S + [0.072, -0.170, 0.022]
    b.ball(hand * M, [0.081, 0.069, 0.087], IRON, 18, 12)
    for i in (-1, 0, 1):
        k = hand + [0.036 * i, 0.014, 0.076 - 0.012 * abs(i)]
        b.ball(k * M, [0.020, 0.020, 0.018], DIRON, 10, 6)
        base = S + [0.074 + 0.036 * i, -0.206, 0.084 - 0.012 * abs(i)]
        tip = base + [0.005 * i, -0.030, 0.020]
        b.tube([base * M, (base + tip) / 2 * M + [0, 0.003, 0.006], tip * M], [0.0165, 0.013, 0.005], DIRON, seg=7)
    for a in (-0.7, 0.0, 0.7):
        p = (Rm @ np.array([math.sin(a + 0.5) * 0.100, 0.045, math.cos(a + 0.5) * 0.100]) * 0.93 + S)
        b.ball(p * M, 0.0095, DIRON, 8, 5)
    b.obj("doom_arm_" + s, S * M, root)

    # leg: plated boot
    b = Build()

    def boot(p):
        l = LEG
        d = cap(p, l + [0, 0.02, 0], l + [0.004, -0.10, 0.0], 0.100, 0.094)
        d = smin(d, ell(p, l + [0.010, -0.126, 0.050], [0.100, 0.070, 0.140]), 0.04)
        return smax(d, -(p[..., 1] - 0.004), 0.02)

    V, F, UV, N = wrap(boot, LEG + [0.004, -0.07, 0.015], [0.09, 0.12, 0.11], 9)
    if m < 0:
        V, F, UV, N = mirror(V, F, UV, N)
    b.faces(V, F, IRON, uvs=UV)
    for y, r in ((0.160, 0.112), (0.105, 0.113)):
        b.tube([np.array([LEG[0] + 0.002 + math.sin(a) * r, y + 0.012 * math.cos(a), math.cos(a) * r + (0.004 if y > 0.12 else 0.014)]) * M for a in np.arange(20) / 20 * math.tau], 0.0125, DIRON, seg=7, closed=True)
    toe = [surface(boot, LEG + [0.010, -0.150, 0.085], [math.sin(a), 0.62 * math.cos(a) ** 2 + 0.05, math.cos(a)]) for a in np.linspace(-1.35, 1.35, 11)]
    b.tube([t * M for t in toe], 0.0085, DIRON, seg=6)
    for i in (-1, 0, 1):
        p = surface(boot, LEG + [0.010, -0.145, 0.085], [0.55 * i, 0.10, 1.0])
        b.ball(p * M, [0.0095] * 3, DIRON, 8, 5)
    b.obj("doom_leg_" + s, LEG * M, root)


# ------------------------------------------------------------------ body: tunic, belt, clasps
def tunic(p):
    d = body(p) - 0.024
    d = smin(d, cap(sym(p), [0.0, 0.17, 0.0], [0.105, 0.150, 0.01], 0.125), 0.05)
    return d


b = Build()
V, F, UV, N = wrap(tunic, [0, 0.29, 0.02], [0.2, 0.2, 0.19], 10)
b.faces(V, F, GREEN, uvs=UV)


def round_body(y, k, lift, sdf=tunic):
    return np.array([surface(sdf, [0, y, 0.0], [math.sin(a), 0, math.cos(a)]) + np.array([math.sin(a), 0, math.cos(a)]) * lift for a in np.arange(k) / k * math.tau])


B0 = [round_body(y, 40, l) for y, l in ((0.196, 0.0), (0.198, 0.010), (0.222, 0.013), (0.246, 0.010), (0.248, 0.0))]
b.grid(np.array(B0), LEATHER, close_u=True, uv_scale=(8, 1))
front = surface(tunic, [0, 0.222, 0], [0, 0, 1])
b.box(front + [0, 0, 0.012], [0.050, 0.038, 0.010], GOLD, 0.008, 2)
b.box(front + [0, 0, 0.021], [0.031, 0.020, 0.006], LEATHER, 0.003, 2)
b.box(front + [0, 0, 0.026], [0.006, 0.027, 0.005], GOLD, 0.003, 2)
# breastplate edge and skirt flap under the belt
for m in (-1, 1):
    c = surface(tunic, [0, 0.372, 0], [0.62 * m, 0, 1.0]) + [0.004 * m, 0, 0.018]
    R = rot(-14, 30 * m, 0)
    b.lathe([(0.0, 0.0), (0.050, 0.0), (0.054, 0.006), (0.050, 0.015), (0.040, 0.017), (0.036, 0.012), (0.026, 0.013), (0.016, 0.022), (0.0004, 0.025)],
            GOLD, c, 24, R @ rot(90, 0, 0))
    for i in range(8):
        a = i / 8 * math.tau
        b.ball(c + R @ np.array([math.cos(a) * 0.031, math.sin(a) * 0.031, 0.013]), 0.0055, GOLD, 6, 4)
P = [surface(tunic, [0, 0.36 - 0.022 * (1 - (x / 0.1) ** 2), 0], [x, 0, 0.2]) + [0, 0, 0.016] for x in np.linspace(-0.085, 0.085, 11)]
for i, p in enumerate(P):                          # chain between the clasps
    b.ball(p, [0.0125, 0.0085, 0.0075] if i % 2 else [0.0095, 0.0110, 0.0075], GOLD, 8, 5)
# mantle: the hood's cloth over the shoulders, open in front
n, k = 7, 41
P = np.zeros((n, k, 3))
for i in range(n):
    t = i / (n - 1)
    for j in range(k):
        u = j / (k - 1) * 2 - 1
        a = math.pi + u * math.radians(158 - 22 * t)
        w = 0.006 * math.cos(u * 15) * t
        P[i, j] = [math.sin(a) * (0.190 + 0.132 * t ** 0.7 + w), 0.482 - 0.030 * t - 0.085 * t * t, math.cos(a) * (0.175 + 0.112 * t ** 0.7 + w)]
b.grid(P, GREEN, flip=True, uv_scale=(4, 1))
b.grid(P - [0, 0.012, 0], DEEP, uv_scale=(4, 1))
b.tube(np.concatenate([P[:, 0], P[-1, 1:-1], P[::-1, -1]]) - [0, 0.006, 0], 0.0105, GREEN, seg=6)
b.obj("doom_body", HIP, root, sharp=50)

cape("doom_cloak", root, HIP, GREEN, None, 0.440, 0.030, 0.262, 0.400, 112, 7, ragged=0.030, lining=DEEP)
export(os.path.join(HERE, "..", "models", "doomsday.glb"))
