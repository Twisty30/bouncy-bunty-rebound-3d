"""Builds models/bear.glb: the little brown bear, as rigid parts with their origins at the
joints (actors3d/bear3d.gd animates them) plus the extra pieces of King Bear and Miss Bear.

Fur parts carry their colours in the vertex colours: rgb = fur colour as it looks on screen,
alpha = how long the fur is there (0.6 is normal). shaders3d/fur.gdshader grows the fur.

    blender --background --factory-startup --python blender/make_bear.py
"""
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from bear_shapes import *          # noqa
from bear_blender import *         # noqa

MAIN, LIGHT, MUZZLE = srgb("#A96644"), srgb("#DDA47B"), srgb("#EABB95")
DARK, PAW, INNER, BLUSH = srgb("#7E442B"), srgb("#653521"), srgb("#E3A189"), srgb("#D4795C")

reset()
FUR = mat("fur", (0.72, 0.45, 0.32), 0.9)
EYEM = mat("eye", (0.01, 0.01, 0.012), 0.05)
NOSE = mat("nose", (0.03, 0.02, 0.02), 0.18)
CLAW = mat("claw", (0.93, 0.87, 0.76), 0.35)
PAD = mat("pad", (0.36, 0.19, 0.15), 0.6)
MOUTH = mat("mouth", (0.32, 0.07, 0.07), 0.45)
TONGUE = mat("tongue", (0.90, 0.42, 0.42), 0.4)
LASH = mat("lash", (0.05, 0.03, 0.04), 0.5)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def paint(V, rgb, length):
    return np.concatenate([np.broadcast_to(rgb, (len(V), 3)), np.broadcast_to(np.asarray(length, float)[..., None], (len(V), 1))], 1)


def fur_part(name, sdf, center, ext, n, pivot, parent, painter, seed, mirrored=False):
    V, F, UV, N = wrap(sdf, center, ext, n, seed=seed)
    col = painter(V, N)
    if mirrored:
        V, F, UV, N = mirror(V, F, UV, N)
        pivot = np.asarray(pivot) * [-1, 1, 1]
    return mesh(name, V, F, pivot, parent, FUR, UV, N, col)


# ------------------------------------------------------------------ what colour, how long
def paint_head(V, N):
    q = sym(V)
    c = mix(MAIN, DARK, 0.45 * smooth(0.02, -0.24, V[:, 2]))                       # back of the head
    c = mix(c, DARK, 0.30 * smooth(0.86, 0.98, V[:, 1]))
    c = mix(c, LIGHT, 0.35 * smooth(0.16, 0.03, np.linalg.norm(q - [0.20, 0.585, 0.24], axis=1)))
    c = mix(c, BLUSH, 0.55 * smooth(0.105, 0.02, np.linalg.norm(q - [0.262, 0.60, 0.215], axis=1)))
    mz = np.linalg.norm((V - [0, 0.585, 0.33]) / [0.150, 0.100, 0.15], axis=1)
    c = mix(c, MUZZLE, smooth(1.18, 0.82, mz))
    c = mix(c, LIGHT, 0.55 * smooth(0.055, 0.02, np.linalg.norm(q - [0.150, 0.80, 0.268], axis=1)))   # brow spots
    ln = np.full(len(V), 0.62)
    ln += 0.34 * smooth(0.15, 0.03, np.linalg.norm(q - [0.335, 0.60, 0.05], axis=1))    # cheek tufts
    ln += 0.36 * smooth(0.13, 0.02, np.linalg.norm(V - [0, 0.955, 0.05], axis=1))       # a tuft on top
    face = smooth(0.16, 0.30, V[:, 2])
    ln = ln * (1 - 0.35 * face)
    ln = ln * (1 - 0.45 * smooth(1.3, 0.9, mz))
    eye = np.linalg.norm((q - EYE - [0.004, 0, 0.0]) / [0.078, 0.088, 0.09], axis=1)
    ln = ln * (0.12 + 0.88 * smooth(0.95, 1.75, eye))
    ln = ln * (0.18 + 0.82 * smooth(0.035, 0.080, np.linalg.norm((V - [0, 0.628, 0.395]) * [0.8, 1, 1], axis=1)))
    ln = ln * (0.45 + 0.55 * smooth(0.45, 0.52, V[:, 1]))
    return paint(V, c, ln)


def paint_body(V, N, big=1.0):
    e = np.linalg.norm((V - [0, 0.255, 0.20]) / [0.150 * big, 0.155 * big, 0.17], axis=1)
    c = mix(MAIN, DARK, 0.40 * smooth(0.0, -0.17, V[:, 2]))
    c = mix(c, LIGHT, smooth(1.12, 0.82, e))
    ln = 0.62 - 0.14 * smooth(1.2, 0.8, e) + 0.18 * smooth(0.40, 0.46, V[:, 1])
    return paint(V, c, ln)


def paint_ear(V, N):
    c = np.broadcast_to(mix(MAIN, DARK, np.array(0.30)), (len(V), 3))
    d = np.linalg.norm((V - EAR - [0.012, 0.056, 0.03]) / [0.080, 0.076, 0.05], axis=1)
    inn = smooth(1.10, 0.75, d) * smooth(0.1, 0.5, N[:, 2])
    c = mix(c, INNER, inn)
    return paint(V, c, 0.50 - 0.20 * inn + 0.14 * smooth(0.98, 1.08, V[:, 1]))


def paint_arm(V, N):
    t = smooth(-0.075, -0.150, V[:, 1] - SHOULDER[1])
    c = mix(mix(MAIN, DARK, 0.12), PAW, t)
    return paint(V, c, 0.58 - 0.16 * t)


def paint_leg(V, N):
    t = smooth(-0.045, -0.105, V[:, 1] - LEG[1])
    c = mix(mix(MAIN, DARK, 0.18), PAW, t)
    sole = smooth(-0.4, -0.9, N[:, 1]) * smooth(0.05, 0.02, V[:, 1])
    return paint(V, c, (0.58 - 0.18 * t) * (1 - 0.88 * sole))


def paint_tail(V, N):
    return paint(V, mix(MAIN, LIGHT, 0.35 * smooth(-0.20, -0.27, V[:, 2])), np.full(len(V), 0.95))


def paint_jaw(V, N):
    return paint(V, np.broadcast_to(MUZZLE, (len(V), 3)), 0.34 * (0.35 + 0.65 * smooth(0.56, 0.52, V[:, 1])))


def claw(b, base, tip, r):
    """A short blunt claw: more toy than knife."""
    bend = (base + tip) / 2 + [0, 0.004, 0.006]
    b.tube([base, bend, tip], [r, r * 0.82, r * 0.42], CLAW, seg=6, caps=False)
    b.ball(tip, r * 0.44, CLAW, 6, 4)


# ------------------------------------------------------------------ the parts
root = empty("bear", [0, 0, 0])
bod = fur_part("body", body, [0, 0.29, 0.02], [0.2, 0.2, 0.19], 8, HIP, root, paint_body, 1)
hd = fur_part("head", head, HEAD_C + [0, 0, 0.03], [0.34, 0.27, 0.34], 13, NECK, bod, paint_head, 2)
for s, k in (("l", False), ("r", True)):
    fur_part("ear_" + s, ear, EAR + [0.008, 0.035, -0.02], [0.13, 0.12, 0.06], 6, EAR, hd, paint_ear, 3, k)
    a = fur_part("arm_" + s, arm, SHOULDER + [0.032, -0.08, 0.008], [0.08, 0.15, 0.08], 6, SHOULDER, bod, paint_arm, 4, k)
    l = fur_part("leg_" + s, leg, LEG + [0.004, -0.07, 0.015], [0.09, 0.12, 0.11], 7, LEG, root, paint_leg, 5, k)
    m = -1.0 if k else 1.0
    M = np.array([m, 1, 1])

    # claws and pads (hard details of a part ride on it as a child)
    b = Build()
    for i in (-1, 0, 1):
        base = SHOULDER + [0.072 + 0.036 * i, -0.208, 0.066 - 0.012 * abs(i)]
        tip = base + [0.005 * i, -0.024, 0.014]
        claw(b, base * M, tip * M, 0.0165)
    b.ball((SHOULDER + [0.058, -0.196, -0.036]) * M, [0.030, 0.028, 0.020], PAD, 10, 6)
    b.obj("arm_%s_hard" % s, SHOULDER * M, a)
    b = Build()
    for i in (-1, 0, 1):
        base = LEG + [0.010 + 0.043 * i, -0.146, 0.160 - 0.015 * abs(i)]
        tip = base + [0.004 * i, -0.012, 0.026]
        claw(b, base * M, tip * M, 0.0175)
    b.ball((LEG + [0.010, -0.180, 0.020]) * M, [0.050, 0.012, 0.050], PAD, 12, 6)
    for i in (-1, 0, 1):
        b.ball((LEG + [0.010 + 0.040 * i, -0.180, 0.108 - 0.012 * abs(i)]) * M, [0.018, 0.010, 0.020], PAD, 8, 6)
    b.obj("leg_%s_hard" % s, LEG * M, l)

    # eye: a glossy button; the shader paints the glints and closes the lids
    b = Build()
    b.ball([0, 0, 0], [0.063, 0.075, 0.040], EYEM, 16, 10)
    e = b.obj("eye_" + s, [0, 0, 0], None, weighted=False)
    G = to_blender(np.eye(3)).T
    e.rotation_mode = "QUATERNION"
    e.rotation_quaternion = Matrix((G @ rot(-4, 24 * m, 0) @ np.linalg.inv(G)).tolist()).to_quaternion()
    place(e, (EYE + [0.0, 0.0, 0.004]) * M, hd)
    # lashes (Miss Bear) and heavy furry brows (King Bear)
    b = Build()
    for i, an in enumerate((28, 52, 76)):
        a0 = math.radians(an)
        base = np.array([math.cos(a0) * 0.059, math.sin(a0) * 0.071, 0.012])
        d = np.array([math.cos(a0 - 0.15), math.sin(a0 - 0.15) * 0.9, 0.35])
        pts = [base, base + d * 0.018 + [0, 0.002, 0], base + d * 0.036 + [0.003, 0.012, 0]]
        pts = [(rot(-4, 24, 0) @ np.array(p) + EYE) * M for p in pts]
        b.tube(pts, [0.0075, 0.0060, 0.0025], LASH, seg=5, caps=False)
    b.obj("lash_" + s, (EYE + [0.0, 0.0, 0.004]) * M, hd)
    bc = EYE + [-0.008, 0.108, 0.040]

    def brow(p, bc=bc):
        return cap(p, bc + [-0.075, -0.030, 0.012], bc + [0.075, 0.022, -0.028], 0.030, 0.022)

    fur_part("brow_" + s, brow, bc, [0.10, 0.03, 0.03], 3, bc, hd,
             lambda V, N: paint(V, np.broadcast_to(srgb("#5E3220"), (len(V), 3)), np.full(len(V), 0.42)), 8, k)

fur_part("tail", tail, TAIL + [0, 0.02, -0.045], [1, 1, 1], 5, TAIL, bod, paint_tail, 6)
fur_part("jaw", jaw, [0, 0.536, 0.255], [0.098, 0.046, 0.09], 5, JAW, hd, paint_jaw, 7)

# nose: a soft rounded triangle with two nostrils
def nose(p):
    q = sym(p)
    c = np.array([0, 0.640, 0.392])
    d = ell(p, c + [0, 0.010, -0.004], [0.050, 0.026, 0.030])
    d = smin(d, ell(p, c + [0, -0.014, -0.002], [0.020, 0.022, 0.024]), 0.03)
    return smax(d, -ell(q, c + [0.021, -0.012, 0.020], [0.009, 0.007, 0.012]), 0.008)

V, F, UV, N = wrap(nose, [0, 0.643, 0.388], [0.05, 0.032, 0.03], 6)
mesh("nose", V, F, [0, 0.640, 0.380], hd, NOSE, UV, N)

# mouth: the smile line
b = Build()
smile = [[x, 0.566 + 9.0 * (abs(x) - 0.046) ** 2 * (1 if abs(x) > 0.046 else 0.9), 0.0] for x in np.linspace(-0.108, 0.108, 17)]
for p in smile:
    p[2] = surface(head, [p[0] * 0.5, p[1], 0.15], [p[0] * 0.5, 0, 0.28])[2] + 0.012
b.tube(smile, [0.0035 + 0.0025 * (1 - (abs(p[0]) / 0.108) ** 2) for p in smile], MOUTH, seg=5)
b.tube([[0, 0.622, 0.398], [0, 0.600, 0.394], [0, 0.584, surface(head, [0, 0.584, 0.1], [0, 0, 1])[2] + 0.006]], 0.0045, MOUTH, seg=5, caps=False)
b.obj("mouth", [0, 0.56, 0.26], hd)

# the open mouth: a dark D under the smile line with a tongue in it. Its origin is on the
# smile, so code opens it by simply scaling it from nothing.
def muzzle(p):
    return smin(head(p), jaw(p), 0.03)


def smile_y(x):
    return 0.566 + 9.0 * (abs(x) - 0.046) ** 2 * (1 if abs(x) > 0.046 else 0.9)


def maw_at(x, y, lift):
    o = np.array([x * 0.6, 0.585, 0.20])
    p = surface(muzzle, o, np.array([x, y - 0.010, 0.355]) - o)
    return p + normals(muzzle, p[None])[0] * lift


def maw_patch(width, y_of, depth, rows, cols, lift, puff=0.0):
    P = np.zeros((rows, cols, 3))
    for j in range(cols):
        u = j / (cols - 1) * 2 - 1
        x = u * width
        for i in range(rows):
            v = i / (rows - 1)
            P[i, j] = maw_at(x * (1 - 0.12 * v), y_of(x) - v * depth * math.sqrt(max(0.0, 1 - u * u)) ** 0.8, lift + puff * math.sin(v * math.pi) * (1 - u * u))
    return P


b = Build()
b.grid(maw_patch(0.076, smile_y, 0.088, 9, 17, 0.017), MOUTH, flip=True)
b.grid(maw_patch(0.047, lambda x: 0.520 + 0.010 * (1 - (x / 0.05) ** 2), 0.034, 6, 11, 0.0195, 0.007), TONGUE, flip=True)
b.obj("maw", maw_at(0, 0.578, 0.006), hd, weighted=False)

# King Bear's bigger body
fur_part("king_body", king_body, [0, 0.29, 0.02], [0.25, 0.22, 0.21], 9, HIP, root, lambda V, N: paint_body(V, N, 1.35), 11)

export(os.path.join(HERE, "..", "models", "bear.glb"))
