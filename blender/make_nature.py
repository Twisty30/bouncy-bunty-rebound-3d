"""Grows every plant, rock, landmark and castle piece of the 3D game and writes models/nature.glb.

blender --background --factory-startup --python blender/make_nature.py              everything
blender --background --factory-startup --python blender/make_nature.py -- oak birch  only matching names,
                                                                          into models/nature_test.glb
One object per thing, origin on the ground, 1 unit = the height of the little bear.
Materials are only names here; props3d/nature.gd gives them their looks.
"""
import math
import os
import sys
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from nature_kit import (CELL, TAU, UP, Part, ball, basis_to, bevel_box, bezier, blob_mesh, box, crown, decimate, ell,  # noqa: E402
                        export, frames, grid_faces, ico, lathe, lerp, limb, lin, make_object, nrm, outline, rock_shape,
                        rot_x, rot_y, rot_z, smooth_path, sstep, tube, wob)

V3 = lambda *a: np.array(a, float)
MODELS = {}


def model(*names):
    def deco(fn):
        for n in names:
            MODELS[n] = fn
        return fn
    return deco


# ------------------------------------------------------------------ trees

def trunk(part, path, r0, r1, sides, mat, rng, flare=1.0, lobes=5, reach=0.45, vscale=1.2, uscale=2.0, sway=0.25, power=0.8, roots=True):
    """A trunk whose foot spreads into root buttresses."""
    n = len(path)
    t = np.linspace(0, 1, n)
    rad = lerp(r0, r1, t ** power)
    ph = rng.random(3) * TAU
    H = path[-1][1]

    def mod(a, s):
        y = s * H
        k = math.exp(-max(y, 0) / reach)
        lob = 0.5 + 0.5 * math.cos(a * lobes + ph[0] + 0.5 * math.sin(a + ph[1]))
        return (1 + flare * k * (0.35 + 1.15 * lob ** 1.5)) * (1 + 0.05 * math.sin(3 * a + ph[1] + s * 5) + 0.035 * math.sin(5 * a + ph[2] - s * 7))
    tube(part, path, rad, sides, mat, uscale, vscale, sway=sway * t, mod=mod, a=0.0)
    if roots:
        for i in range(lobes):
            a = -(ph[0] + TAU * i) / lobes + rng.normal(0, 0.1)
            d = V3(math.cos(a), 0, math.sin(a))
            L = r0 * rng.uniform(2.6, 4.2)
            side = V3(-d[2], 0, d[0]) * rng.normal(0, 0.35) * L
            p = bezier([d * r0 * 0.9 + UP * r0 * 0.75, d * r0 * 1.8 + UP * r0 * 0.30, d * L * 0.8 + side * 0.4 + UP * 0.02, d * L * 1.15 + side - UP * r0 * 0.5], 5)
            tube(part, p + V3(path[0][0], 0, path[0][2]), np.linspace(r0 * 0.42, r0 * 0.10, 5), 5, mat, 1.0, vscale, a=0.0, cap=False)


def branch(part, p, r0, r1, n, sides, mat, sway0=0.25, sway1=0.6, vscale=1.2, uscale=1.0):
    path = bezier(p, n)
    tube(part, path, np.linspace(r0, r1, n), sides, mat, uscale, vscale, sway=np.linspace(sway0, sway1, n), a=0.0)
    return path


def oak(seed, H, wide, blobs_n, cards, card, lean=0.0, cells=("oak", "oak", "oak2"), r0=None):
    r = np.random.default_rng(seed)
    part = Part()
    r0 = r0 or H * 0.052
    fork = H * r.uniform(0.33, 0.38)
    path = smooth_path([V3(0, -0.12, 0), V3(r.normal(0, 0.05) + lean * 0.2, fork * 0.35, r.normal(0, 0.05)), V3(r.normal(0, 0.1) + lean * 0.6, fork * 0.75, r.normal(0, 0.08)), V3(lean, fork * 1.18, 0)], 9)
    trunk(part, path, r0, r0 * 0.62, 11, "bark_oak", r)
    top = path[-1]
    # the crown: a ring of big puffs, a smaller ring above and a cap, with a few cheeky ones sticking out
    mid = V3(lean * 1.4, H * 0.66, 0)
    Rx, Ry = wide, H * 0.31
    blobs = []
    low = blobs_n // 2 + 1
    a0 = r.random() * TAU
    for i in range(low):
        a = a0 + TAU * i / low + r.normal(0, 0.16)
        q = r.uniform(0.60, 0.74)
        blobs.append((mid + V3(math.cos(a) * Rx * q, -Ry * r.uniform(0.18, 0.46), math.sin(a) * Rx * q * 0.92), r.uniform(0.40, 0.50) * Rx))
    up = max(3, blobs_n // 3)
    for i in range(up):
        a = a0 + 0.5 + TAU * i / up + r.normal(0, 0.2)
        q = r.uniform(0.32, 0.46)
        blobs.append((mid + V3(math.cos(a) * Rx * q, Ry * r.uniform(0.22, 0.42), math.sin(a) * Rx * q), r.uniform(0.42, 0.52) * Rx))
    blobs.append((mid + V3(r.normal(0, 0.1) * Rx, Ry * 0.62, 0), 0.42 * Rx))
    for _i in range(3):
        a, e = r.random() * TAU, r.uniform(-0.1, 0.7)
        blobs.append((mid + V3(math.cos(a) * Rx * 0.92, Ry * e, math.sin(a) * Rx * 0.9), r.uniform(0.20, 0.27) * Rx))
    bl = [(c, V3(q, q * r.uniform(0.74, 0.86), q)) for c, q in blobs]
    # boughs reach into the puffs
    for i, (c, q) in enumerate(blobs[:low + up]):
        f = r.uniform(0.62, 0.98) if i < low else r.uniform(0.85, 1.0)
        s = path[min(int(f * 8), 8)]
        k = nrm(c - s)
        e = c + V3(0, -q * 0.15, 0)
        rb = r0 * (0.40 if i < low else 0.34)
        bp = branch(part, [s, s + UP * 0.25 * H * 0.2 + k * 0.30 * np.linalg.norm(e - s), lerp(s, e, 0.7) - UP * 0.08 * H * 0.5, e], rb, rb * 0.30, 6, 6, "bark_oak")
        for _j in range(2):
            g = bp[r.integers(2, 5)]
            d = nrm(nrm(r.normal(size=3)) + nrm(e - g) + UP * 0.4)
            branch(part, [g, g + d * q * 0.5, g + d * q * 0.95 + UP * 0.1], rb * 0.40, rb * 0.12, 3, 4, "bark_oak", 0.5, 0.8)
    part.shade(24, 1.6)
    crown(part, bl, cards, card, cells, r, core=mid - UP * Ry * 0.35)
    part.under(bl, r, ("bark_oak",))
    return part


@model("oak_a")
def oak_a():
    return oak(11, 6.4, 2.45, 11, 560, 1.30)


@model("oak_b")
def oak_b():
    return oak(23, 7.6, 2.55, 12, 600, 1.38, lean=0.35)


@model("oak_c")
def oak_c():
    return oak(38, 5.2, 2.35, 9, 470, 1.22, lean=-0.25)


@model("birch")
def birch():
    r = np.random.default_rng(5)
    part = Part()
    blobs = []
    for k, (x, z, H, lean) in enumerate([(-0.10, 0, 7.2, -0.35), (0.22, -0.12, 5.9, 0.75)]):
        path = smooth_path([V3(x, -0.1, z), V3(x + lean * 0.15, H * 0.3, z), V3(x + lean * 0.55, H * 0.62, z - 0.05), V3(x + lean * 0.9, H * 0.93, z)], 11)
        trunk(part, path, 0.165 - 0.03 * k, 0.03, 9, "bark_birch", r, flare=0.7, lobes=4, reach=0.22, vscale=1.0, uscale=1.0, sway=0.6, roots=k == 0)
        n = 8 - k
        for i in range(n):
            f = 0.36 + 0.60 * i / (n - 1)
            s = path[min(10, int(f * 10))]
            a = i * 2.4 + k * 1.3 + r.normal(0, 0.2)
            L = 1.25 * (1 - f) ** 0.55 + 0.12
            e = s + V3(math.cos(a) * L, 0.35 + L * 0.35, math.sin(a) * L)
            bp = branch(part, [s, lerp(s, e, 0.45) + UP * 0.28, e], 0.05 * (1.2 - f), 0.012, 4, 4, "bark_birch")
            q = 0.40 + 0.50 * (1 - f) ** 0.8 + r.uniform(0, 0.12)
            blobs.append((bp[-1] - UP * 0.10, V3(q, q * 1.08, q)))
    part.shade(24, 1.2)
    crown(part, blobs, 430, 0.98, ("birch",), r, core=V3(0.1, 4.0, 0), inner=0.62, tilt=0.6, blend=0.55, dens=0.85, droop=0.10, cup=0.12)
    part.under(blobs, r, ("bark_birch",), 0.6)
    return part


def fir(seed, H, reach, whorls, col, slope, tiers=5, cell=0, r0=0.17, per=(13, 8), low=0.13):
    """A spruce: rings of boughs that hang like the tiles of a roof, in a gently stepped cone."""
    r = np.random.default_rng(seed)
    part = Part()
    path = smooth_path([V3(0, -0.12, 0), V3(r.normal(0, 0.04), H * 0.4, r.normal(0, 0.04)), V3(0, H * 0.96, 0)], 10)
    trunk(part, path, r0, 0.02, 9, "bark_pine", r, flare=0.8, reach=0.26, vscale=1.0, uscale=1.5, sway=0.7)
    V, N, UV, F, SW, AL, TI, AO = [], [], [], [], [], [], [], []
    at = 0
    u0 = 0.5 * cell
    for w in range(whorls):
        g = (w / (whorls - 1)) ** 0.90                    # 0 lowest ring .. 1 top
        cone = (1 - g) ** 0.86
        step = (g * tiers) % 1.0                          # 0 = the wide hem of a tier
        L = (reach * cone + 0.36) * (1.10 - 0.30 * step)
        n = int(round(lerp(per[0], per[1], g)))
        fall = lerp(slope, slope * 0.95, g) - 0.16 * step
        for i in range(n):
            a = w * 2.39996 + TAU * i / n + r.normal(0, 0.16)
            q = L * (r.uniform(0.92, 1.14) if i % 3 else r.uniform(0.66, 0.9)) * 1.08
            out = V3(math.cos(a), 0, math.sin(a))
            side = V3(-out[2], 0, out[0])
            y = H * lerp(low, 0.985, g) + 0.40 * fall * q + r.normal(0, 0.07)
            dip = fall + r.normal(0, 0.16)
            half = q * lerp(0.25, 0.36, g) * r.uniform(0.92, 1.12)
            roll = r.normal(0, 0.42)
            rows = 4 if w < whorls * 0.55 else 3
            p = UP * y
            for k in range(rows):
                t = k / (rows - 1)
                ang = -dip * (0.55 + 0.75 * t) + 0.55 * dip * max(0, t - 0.67) * 3       # tips lift again
                if k:
                    p = p + (out * math.cos(ang) + UP * math.sin(ang)) * q / (rows - 1)
                nn = nrm(UP * math.cos(ang) - out * math.sin(ang))
                sd = side * math.cos(roll) + nn * math.sin(roll)
                for s in (-1, 0, 1):
                    V.append(p + sd * s * half - nn * (0.34 * half * abs(s)))
                    N.append(nrm(out * 0.62 + nn * 0.5 + UP * 0.12 + side * s * 0.42))
                    UV.append((u0 + 0.25 + s * 0.243, 0.997 - 0.99 * t))
                    SW.append(0.20 + 0.45 * g + 0.35 * t)
                    AL.append(0.15 + 0.5 * t * (0.5 + 0.5 * abs(s)))
                    deep = sstep(0.05, 0.80, t)
                    AO.append((0.14 + 0.86 * deep) * lerp(1, 0.70 + 0.30 * (1 - step), 1 - t * 0.6))
                    c = 1 + 0.10 * math.sin(i * 7.7 + w * 3.1)
                    TI.append(np.array(col) * c * (lerp(V3(0.74, 0.80, 0.86), V3(1.06, 1.06, 1.04), deep) if cell else lerp(V3(0.50, 0.66, 0.70), V3(0.96, 1.04, 0.90), deep)))
                if k:
                    o = at + (k - 1) * 3
                    F.extend([[o, o + 1, o + 3], [o + 1, o + 4, o + 3], [o + 1, o + 2, o + 4], [o + 2, o + 5, o + 4]])
            at += rows * 3
    # the leader: a few upright sprays at the very top
    for i in range(3):
        a = i * TAU / 3
        side = V3(math.cos(a), 0, math.sin(a))
        for k in range(2):
            for s in (-1, 1):
                V.append(V3(0, H * (0.90 + 0.13 * k), 0) + side * s * 0.13)
                N.append(nrm(side * s + UP * 0.7))
                UV.append((u0 + 0.25 + s * 0.16, 0.45 - 0.44 * k))
                SW.append(1.0)
                AL.append(0.4)
                AO.append(1.0)
                TI.append(np.array(col) * 1.05)
        F.extend([[at, at + 1, at + 2], [at + 1, at + 3, at + 2]])
        at += 4
    part.shade(24, 1.4)
    part.add(np.array(V), np.array(F), "needle", np.array(N), np.array(UV), np.clip(np.array(TI) * 0.86, 0, 1), np.array(AL).reshape(-1, 1), np.clip(np.array(SW), 0, 1).reshape(-1, 1), np.array(AO).reshape(-1, 1))
    return part


@model("pine_a")
def pine_a():
    return fir(3, 7.2, 2.05, 22, (1, 1, 1), 0.78, tiers=5)


@model("pine_b")
def pine_b():
    return fir(8, 5.4, 1.80, 18, (0.94, 1.0, 0.92), 0.62, tiers=4, r0=0.15)


@model("pine_snow_a")
def pine_snow_a():
    return fir(13, 7.0, 1.95, 21, (1, 1, 1), 0.88, tiers=5, cell=1)


@model("pine_snow_b")
def pine_snow_b():
    return fir(17, 4.9, 1.65, 17, (1, 1, 1), 0.80, tiers=4, cell=1, r0=0.14)


def frond(part, base, a, L, rise, sag, width, r, col=(1, 1, 1), rows=8, cell=(0.0, 0.0, 1.0, 0.293), fold=0.35, sway=(0.45, 1.0), twist=0.0, mat="plant", ao0=0.45):
    """An arching feathered leaf with a fold along its rib."""
    out = V3(math.cos(a), 0, math.sin(a))
    side = V3(-out[2], 0, out[0])
    u0, v0, u1, v1 = cell
    vm = (v0 + v1) / 2
    V, N, UV, SW, AL, TI, AO, F = [], [], [], [], [], [], [], []
    for k in range(rows):
        t = k / (rows - 1)
        ang = rise - sag * t
        if k == 0:
            p = np.array(base, float)
        else:
            p = p + (out * math.cos(ang) + UP * math.sin(ang)) * L / (rows - 1)
        nn = nrm(UP * math.cos(ang) - out * math.sin(ang))
        tw = side * math.cos(twist * t) + nn * math.sin(twist * t)
        for s in (-1, 0, 1):
            V.append(p + tw * s * width * 0.5 - nn * abs(s) * width * 0.5 * fold)
            N.append(nrm(nn + tw * s * 0.55 + UP * 0.25))
            UV.append((lerp(u0, u1, t), vm + s * (v1 - v0) * 0.5))
            SW.append(lerp(sway[0], sway[1], t))
            AL.append(0.1 + 0.7 * t * abs(s))
            AO.append(lerp(ao0, 1.0, min(1, t * 2.2)))
            TI.append(col)
        if k:
            o = (k - 1) * 3
            F += [[o, o + 1, o + 3], [o + 1, o + 4, o + 3], [o + 1, o + 2, o + 4], [o + 2, o + 5, o + 4]]
    part.add(np.array(V), np.array(F), mat, np.array(N), np.array(UV), np.array(TI, float), np.array(AL).reshape(-1, 1), np.array(SW).reshape(-1, 1), np.array(AO).reshape(-1, 1))


@model("palm")
def palm():
    r = np.random.default_rng(4)
    part = Part()
    path = smooth_path([V3(-0.55, -0.1, 0), V3(-0.42, 1.3, 0.03), V3(0.05, 3.2, 0), V3(0.62, 4.9, 0)], 14)
    rings = lambda a, s: 1 + 0.06 * math.sin(s * 60) + 0.9 * math.exp(-s * 14) * (0.7 + 0.3 * math.sin(a * 5))
    tube(part, path, lerp(0.25, 0.155, np.linspace(0, 1, 14) ** 0.7), 10, "bark_palm", 2.0, 1.5, sway=np.linspace(0, 0.45, 14), mod=rings, a=0.0)
    top = path[-1] + V3(0.02, 0.08, 0)
    part.shade(20, 1.2)
    for i in range(6):                         # nuts
        a = i * TAU / 6 + 0.3
        ball(part, top + V3(math.cos(a) * 0.21, -0.16 - 0.04 * (i % 2), math.sin(a) * 0.21), (0.125, 0.145, 0.125), "bark_palm", 1, lin(150, 106, 74), sway=0.45, ao=0.55, a=0.0)
    for i in range(6):                         # dry old fronds hang against the trunk
        frond(part, top - UP * 0.05, i * TAU / 6 + 0.5 + r.normal(0, 0.2), r.uniform(1.5, 1.9), -0.35, 1.3, 0.62, r, lin(214, 168, 118), rows=6, fold=0.5, sway=(0.45, 0.8), ao0=0.3)
    for ring, (n, rise, sag, L) in enumerate([(9, 0.35, 1.45, 2.75), (7, 0.85, 1.55, 2.6), (4, 1.25, 1.3, 2.0)]):
        for i in range(n):
            a = TAU * i / n + ring * 0.37 + r.normal(0, 0.1)
            g = r.uniform(0.86, 1.04)
            frond(part, top, a, L * r.uniform(0.92, 1.08), rise + r.normal(0, 0.08), sag * r.uniform(0.9, 1.15), L * 0.33, r, (g, g, g * 0.95), rows=8, twist=r.normal(0, 0.35))
    return part


def twisted(seed, H, levels, spread, r0, mat="bark_dead", lean=0.4, thorny=True):
    """A bare storm-beaten tree."""
    r = np.random.default_rng(seed)
    part = Part()
    wind = nrm(V3(1.0, 0.25, 0.15))

    def grow(p, d, L, rad, lev, sw):
        n = 7 if lev == 0 else 6 if lev == 1 else 4
        pts = [p]
        q = d
        for i in range(n):
            q = nrm(q + r.normal(0, 0.26 if lev else 0.17, 3) + UP * 0.10 + wind * 0.09 * (lev + 1))
            pts.append(pts[-1] + q * L / n)
        path = smooth_path(pts, n + 3 if lev < 2 else n)
        k = len(path)
        rads = lerp(rad, rad * (0.36 if lev < levels else 0.12), np.linspace(0, 1, k))
        if lev == 0:
            trunk(part, path - V3(0, 0.12, 0), rad, rad * 0.42, 9, mat, r, flare=1.1, reach=0.38, vscale=1.4, uscale=2.0, sway=0.2)
        else:
            tube(part, path, rads, 6 if lev == 1 else 4 if lev == 2 else 3, mat, 1.0, 1.4, sway=np.linspace(sw, min(1, sw + 0.2), k), a=0.0)
        if lev < levels:
            kids = [5, 4, 3, 2][lev]
            for i in range(kids):
                f = lerp(0.45 if lev == 0 else 0.30, 0.98, (i + 0.5) / kids) + r.normal(0, 0.03)
                j = int(np.clip(f, 0, 1) * (k - 1))
                t = nrm(path[min(j + 1, k - 1)] - path[max(j - 1, 0)])
                a = r.random() * TAU if lev else i * 2.4 + r.normal(0, 0.3)
                side = nrm(np.cross(t, V3(math.cos(a), 0.2, math.sin(a))))
                grow(path[j], nrm(t * 0.55 + side * spread), L * r.uniform(0.52, 0.70), rads[j] * 0.66, lev + 1, sw + 0.2)
    grow(V3(0, 0, 0), nrm(V3(-lean * 0.5, 1, 0)), H * 0.62, r0, 0, 0.0)
    part.shade(20, 1.4)
    return part


@model("dead_tree_a")
def dead_tree_a():
    return twisted(6, 6.2, 3, 0.95, 0.30)


@model("dead_tree_b")
def dead_tree_b():
    return twisted(19, 4.6, 3, 1.1, 0.26, lean=-0.5)


def bush(seed, blobs, cards, size, cells=("bush",), flowers=None):
    r = np.random.default_rng(seed)
    part = Part()
    bl = [(V3(x, y, z), V3(q, q * 0.88, q)) for x, y, z, q in blobs]
    for c, q in bl:
        branch(part, [V3(c[0] * 0.3, -0.05, c[2] * 0.3), V3(c[0] * 0.5, c[1] * 0.6, c[2] * 0.5), c], 0.035, 0.012, 3, 4, "bark_oak", 0.0, 0.4)
    core = np.mean([b[0] for b in bl], 0) * V3(1, 0.4, 1)
    crown(part, bl, cards, size, cells, r, core=core, under=0.15, sway=(0.10, 0.75), cup=0.18, dens=1.4)
    if flowers:
        spots = 0
        while spots < flowers[1]:
            i = r.integers(len(bl))
            d = nrm(r.normal(size=3) + V3(0, 0.6, 0.35))
            p = bl[i][0] + d * bl[i][1] * 1.06
            q = min(np.linalg.norm((p - c) / s) for k, (c, s) in enumerate(bl) if k != i)
            if q < 1.0 or p[1] < 0.12:
                continue
            spots += 1
            flower(part, p, nrm(d + r.normal(0, 0.25, 3)), r.uniform(0.085, 0.12), 5, flowers[0][r.integers(len(flowers[0]))], r, sway=0.55, quads=1)
    return part


PETAL = (0.502, 0.502, 0.748, 0.748)
PLAIN = (0.80, 0.55, 0.95, 0.70)
BROAD = (0.0, 0.502, 0.499, 0.748)
BLADE = (0.0, 0.752, 1.0, 0.873)
STRAW = (0.0, 0.877, 1.0, 0.998)
FERN = (0.0, 0.295, 1.0, 0.498)


def petal(part, base, d, up, L, W, curl, col, sway, quads=2, cell=PETAL, tip=1.0, mat="plant", ao0=0.6):
    """One petal or leaf from base along d, curling towards `up`."""
    side = nrm(np.cross(d, up))
    u0, v0, u1, v1 = cell
    V, N, UV, TI, AO, F = [], [], [], [], [], []
    p = np.array(base, float)
    ang = 0.0
    for k in range(quads + 1):
        t = k / quads
        if k:
            ang += curl / quads
            p = p + (d * math.cos(ang) + up * math.sin(ang)) * L / quads
        nn = nrm(up * math.cos(ang) - d * math.sin(ang))
        for s in (-1, 1):
            V.append(p + side * s * W * 0.5)
            N.append(nrm(nn + side * s * 0.35))
            UV.append((lerp(u0, u1, t), v0 if s < 0 else v1))
            TI.append(np.asarray(col) * lerp(0.86, tip, t))
            AO.append(lerp(ao0, 1, t))
        if k:
            o = (k - 1) * 2
            F += [[o, o + 1, o + 2], [o + 1, o + 3, o + 2]]
    part.add(np.array(V), np.array(F), mat, np.array(N), np.array(UV), np.clip(np.array(TI), 0, 1), 0.3, sway, np.array(AO).reshape(-1, 1))


def plain_ball(part, c, rad, col, sway, sub=1, M=None, **kw):
    v, f = ico(sub)
    n = v if M is None else v @ M.T
    w = v * np.asarray(rad, float)
    if M is not None:
        w = w @ M.T
    uv = np.stack([lerp(PLAIN[0], PLAIN[2], v[:, 0] * 0.5 + 0.5), lerp(PLAIN[1], PLAIN[3], v[:, 1] * 0.5 + 0.5)], 1)
    part.add(w + c, f, "plant", nrm(n), uv, col, 0.2, sway, **kw)


def flower(part, c, up, rad, petals, col, r, sway=0.8, quads=2, heart=(250, 196, 40), curl=0.7, wide=0.95, open_=0.35):
    M = basis_to(up, r.random() * TAU)
    for i in range(petals):
        a = TAU * i / petals
        d = M @ V3(math.cos(a), 0, math.sin(a))
        dd = nrm(d + up * open_)
        petal(part, c + d * rad * 0.10, dd, nrm(up - dd * np.dot(up, dd)), rad, rad * wide * 5 / max(petals, 5), -curl, lin(*col) * r.uniform(0.9, 1.05), sway, quads, ao0=0.5)
    if heart:
        v = np.array([[math.cos(TAU * i / 6), 0, math.sin(TAU * i / 6)] for i in range(6)] + [[0, 0.65, 0]]) * rad * 0.30
        nn = nrm(v + V3(0, rad * 0.2, 0))
        part.add(v @ M.T + c + up * rad * 0.10, [[(i + 1) % 6, i, 6] for i in range(6)], "plant", nn @ M.T, np.full((7, 2), [0.87, 0.62]), lin(*heart), 0.2, sway)


@model("bush_a")
def bush_a():
    return bush(2, [(0, 0.55, 0, 0.62), (-0.62, 0.38, 0.12, 0.46), (0.60, 0.40, 0.08, 0.50), (0.12, 0.36, 0.42, 0.42), (-0.2, 0.5, -0.35, 0.5)], 170, 0.62)


@model("bush_b")
def bush_b():
    return bush(7, [(0, 0.42, 0, 0.50), (0.45, 0.30, 0.1, 0.36), (-0.42, 0.30, 0.05, 0.38), (0.05, 0.28, 0.32, 0.32)], 120, 0.54, ("bush", "oak"))


@model("bush_flower")
def bush_flower():
    return bush(12, [(0, 0.55, 0, 0.60), (-0.58, 0.38, 0.14, 0.44), (0.58, 0.42, 0.05, 0.48), (0.1, 0.34, 0.42, 0.40)], 135, 0.60, flowers=([(255, 120, 170), (255, 170, 205), (255, 90, 140)], 24))



# ------------------------------------------------------------------ ground dressing

GREEN0, GREEN1, GREEN2 = lin(34, 96, 48), lin(66, 158, 62), lin(150, 220, 92)


def plain_tube(part, path, rad, sides, cols, sway=0.5, mat="plant", **kw):
    """A tube in flat colours that change along the way."""
    p = Part()
    k = len(path)
    t = np.linspace(0, 1, k)
    cc = np.stack([np.interp(t, np.linspace(0, 1, len(cols)), [c[i] for c in cols]) for i in range(3)], 1)
    tube(p, path, rad, sides, mat, col=cc, sway=np.interp(t, [0, 1], [0, sway]), a=0.15, **kw)
    for i in range(len(p.uv)):
        q = p.uv[i]
        p.uv[i] = np.stack([lerp(PLAIN[0], PLAIN[2], np.abs((q[:, 0] * 2) % 2 - 1)), lerp(PLAIN[1], PLAIN[3], np.abs((q[:, 1] * 0.8) % 2 - 1))], 1)
    part.merge(p)


def fiddlehead(part, x, z, H, lean, turn, r, thick=1.0, turns=1.25):
    """A young fern that is still rolled up: the curly sprout of the old tiles."""
    d = V3(math.cos(turn), 0, math.sin(turn))
    R0 = 0.155 * thick * (0.7 + 0.45 * H)
    stem = bezier([V3(x, -0.03, z), V3(x, H * 0.45, z) - d * lean * 0.6, V3(x, H * 0.75, z) - d * lean * 0.4, V3(x, H, z)], 7)
    c = stem[-1] + d * R0
    a = np.linspace(math.pi, math.pi - TAU * turns, 14)[1:]
    rr = R0 * np.linspace(1, 0.30, 13)
    curl = np.array([c + d * math.cos(q) * k + UP * math.sin(q) * k for q, k in zip(a, rr)])
    path = np.vstack([stem, curl])
    n = len(path)
    t = np.linspace(0, 1, n)
    rad = thick * (0.062 - 0.012 * t + 0.035 * np.exp(-((t - 0.98) / 0.10) ** 2))
    plain_tube(part, path, rad, 7, [GREEN0, GREEN1, GREEN1, GREEN2, GREEN2], 0.6)
    plain_ball(part, path[-1], rad[-1] * 1.25, GREEN2, 0.6)
    # little leaflets that still hug the curl
    for i in range(5):
        k = 8 + i * 2
        q = path[min(k, n - 2)]
        o = nrm(q - c)
        for s in (-1, 1):
            petal(part, q, nrm(o * 0.9 + np.cross(d, UP) * s * 0.75 + nrm(path[k - 1] - q) * -0.5), o, 0.13 * thick, 0.055 * thick, 0.6, (1.0, 1.0, 0.8), 0.6, 1, BROAD)


def rosette(part, x, z, n, L, r, col=(1, 1, 1), cell=BROAD, wide=0.42, rise=0.7, curl=-0.8, sway=0.35, quads=2):
    a0 = r.random() * TAU
    for i in range(n):
        a = a0 + TAU * i / n + r.normal(0, 0.15)
        d = nrm(V3(math.cos(a), rise * r.uniform(0.6, 1.3), math.sin(a)))
        q = L * r.uniform(0.75, 1.15)
        petal(part, V3(x, 0.0, z), d, nrm(UP - d * d[1]), q, q * wide, curl, col, sway, quads, cell, 1.05, ao0=0.35)


@model("sprout_a")
def sprout_a():
    r = np.random.default_rng(31)
    part = Part()
    fiddlehead(part, -0.10, 0.02, 0.30, 0.10, math.pi * 0.93, r, 1.15, 1.05)
    fiddlehead(part, 0.13, -0.02, 0.46, 0.12, 0.25, r, 1.2, 1.15)
    rosette(part, 0, 0, 6, 0.26, r)
    return part


@model("sprout_b")
def sprout_b():
    r = np.random.default_rng(32)
    part = Part()
    fiddlehead(part, 0.05, 0, 0.92, 0.16, 0.2, r, 1.3, 1.25)
    fiddlehead(part, -0.12, 0.05, 0.60, 0.12, math.pi * 0.95, r, 1.15, 1.2)
    fiddlehead(part, 0.18, 0.08, 0.34, 0.08, -0.6, r, 0.95, 1.0)
    rosette(part, 0, 0, 7, 0.32, r)
    return part


def stem(part, x, z, H, r, lean=0.10, col=None):
    d = r.random() * TAU
    top = V3(x + math.cos(d) * lean, H, z + math.sin(d) * lean)
    path = bezier([V3(x, -0.02, z), V3(x, H * 0.6, z), top], 4)
    plain_tube(part, path, np.linspace(0.016, 0.010, 4), 4, col or [GREEN0, GREEN1], 0.8, cap=False)
    return path


@model("flower_a")
def flower_a():
    """Daisies."""
    r = np.random.default_rng(41)
    part = Part()
    for x, z, H, q in [(0, 0, 0.46, 0.15), (-0.17, 0.08, 0.33, 0.13), (0.16, 0.06, 0.29, 0.12), (0.05, -0.12, 0.38, 0.12)]:
        p = stem(part, x, z, H, r)
        flower(part, p[-1], nrm(V3(r.normal(0, 0.2), 0.75, 0.62)), q, 9, (255, 252, 246), r, quads=1, curl=0.35, wide=0.85, open_=0.22)
    rosette(part, 0, 0, 7, 0.24, r, wide=0.36)
    return part


@model("flower_b")
def flower_b():
    """Poppies with crumpled cups."""
    r = np.random.default_rng(42)
    part = Part()
    for x, z, H, q in [(0, 0, 0.52, 0.165), (0.18, 0.05, 0.36, 0.14), (-0.16, 0.06, 0.40, 0.145)]:
        p = stem(part, x, z, H, r)
        flower(part, p[-1], nrm(V3(r.normal(0, 0.25), 0.85, 0.5)), q, 5, (236, 44, 30), r, quads=2, curl=-0.55, wide=1.15, open_=0.45, heart=(40, 26, 40))
    rosette(part, 0, 0, 8, 0.27, r, cell=FERN, wide=0.34)
    return part


@model("flower_c")
def flower_c():
    """Bluebells nodding from an arched stalk."""
    r = np.random.default_rng(43)
    part = Part()
    for x, z, H, a in [(0, 0, 0.60, 0.2), (-0.12, 0.05, 0.46, 2.7), (0.10, 0.08, 0.40, -0.7)]:
        d = V3(math.cos(a), 0, math.sin(a))
        path = bezier([V3(x, -0.02, z), V3(x, H * 0.9, z), V3(x, H * 1.12, z) + d * 0.12, V3(x, H * 0.92, z) + d * 0.30], 8)
        plain_tube(part, path, np.linspace(0.016, 0.007, 8), 4, [GREEN0, GREEN1], 0.8, cap=False)
        for k in range(5):
            q = path[3 + k] if k < 4 else path[-1]
            s = 0.080 * (1 - 0.09 * k)
            side = np.cross(d, UP) * (0.03 if k % 2 else -0.03)
            c = q + side - UP * 0.015
            col = lin(96, 110, 232) if k < 3 else lin(130, 130, 246)
            prof = [(0.12 * s, 0), (0.55 * s, -0.25 * s), (0.62 * s, -0.8 * s), (0.92 * s, -1.25 * s)]
            th = np.linspace(0, TAU, 7)
            v = np.array([[c[0] + p * math.cos(t), c[1] + y, c[2] + p * math.sin(t)] for p, y in prof for t in th])
            uv = np.array([[lerp(PLAIN[0], PLAIN[2], t / TAU), lerp(PLAIN[1], PLAIN[3], j / 3)] for j in range(4) for t in th])
            part.add(v, grid_faces(4, 7), "plant", None, uv, np.repeat([col * 0.75, col, col, col * 1.25], 7, 0), 0.3, 0.8, angle=180)
    rosette(part, 0, 0, 8, 0.36, r, cell=BLADE, wide=0.16, rise=1.3, quads=3)
    return part


@model("fern")
def fern():
    r = np.random.default_rng(44)
    part = Part()
    for ring, (n, rise, sag, L) in enumerate([(9, 0.75, 1.35, 0.92), (7, 1.15, 1.35, 0.82), (4, 1.4, 0.9, 0.55)]):
        for i in range(n):
            g = r.uniform(0.82, 1.05)
            frond(part, V3(0, 0, 0), TAU * i / n + ring * 0.5 + r.normal(0, 0.12), L * r.uniform(0.88, 1.12), rise, sag, L * 0.36, r, (g, g, g), rows=6, cell=FERN, fold=0.25, sway=(0.0, 0.55), ao0=0.25)
    return part


@model("clump_grass")
def clump_grass():
    r = np.random.default_rng(45)
    part = Part()
    for i in range(46):
        a = r.random() * TAU
        rad = 0.17 * math.sqrt(r.random())
        d = nrm(V3(math.cos(a) * r.uniform(0.15, 0.6), 1, math.sin(a) * r.uniform(0.15, 0.6)))
        L = r.uniform(0.45, 0.85)
        up = nrm(V3(-math.cos(a), 0.0, -math.sin(a)))
        g = r.uniform(0.8, 1.1)
        petal(part, V3(math.cos(a) * rad, -0.02, math.sin(a) * rad), d, nrm(up - d * np.dot(up, d)), L, 0.052, -r.uniform(0.4, 1.5), (g, g, g * 0.9), 0.55, 3, STRAW if i % 9 == 0 else BLADE, 1.1, ao0=0.25)
    return part


@model("mushroom_small")
def mushroom_small():
    r = np.random.default_rng(46)
    part = Part()
    for x, z, H, R, red in [(0, 0, 0.36, 0.215, 1), (0.23, 0.08, 0.21, 0.14, 1), (-0.19, 0.10, 0.17, 0.12, 0)]:
        lean = V3(r.normal(0, 0.03), 0, 0.02)
        path = bezier([V3(x, -0.03, z), V3(x, H * 0.5, z) + lean, V3(x, H, z) + lean], 5)
        tube(part, path, R * np.array([0.40, 0.31, 0.27, 0.26, 0.26]), 9, "paint", 1, 0.4, lin(246, 230, 200), a=0.0, cap=False)
        c = path[-1]
        cap = lin(214, 38, 28) if red else lin(206, 128, 62)
        prof = [(R * 0.22, -0.02), (R * 0.75, -R * 0.02), (R * 0.99, -R * 0.12), (R * 1.03, 0.0), (R * 0.94, R * 0.30), (R * 0.70, R * 0.55), (R * 0.36, R * 0.70), (0.001, R * 0.74)]
        th = 14
        cols = np.repeat([lin(196, 160, 120), lin(232, 206, 170), lin(236, 214, 184), cap * 0.85, cap, cap * 1.1, cap * 1.15, cap * 1.2], th + 1, 0)
        lathe(part, prof, th, "gloss", np.clip(cols, 0, 1), c, 60, 1, 0.4, a=0.0)
        if red:
            for i in range(9):
                a, e = i * 2.4, [1.25, 0.85, 0.8, 0.45, 0.42, 0.5, 0.40, 0.45, 0.38][i]
                d = V3(math.cos(a) * math.cos(e), math.sin(e) * 0.74, math.sin(a) * math.cos(e))
                q = c + d * R * 0.985
                ball(part, q, (R * 0.13, R * 0.05, R * 0.13), "gloss", 1, lin(255, 246, 232), basis_to(nrm(d * [1, 1.7, 1])), a=0.0)
    part.shade(24, 0.5)
    return part


def ribbed(part, path, rad, ribs, r, spines=True, col0=(30, 92, 48), col1=(112, 176, 74)):
    """A cactus limb: fluted, darker in the grooves, with bunches of needles on the ribs."""
    path = np.asarray(path, float)
    k = len(path)
    p = Part()
    sides = ribs * 2
    tube(p, path, rad, sides, "cactus", 3, 1.0, mod=lambda a, t: 1.0 + 0.105 * math.cos(ribs * a), a=0.0, angle=180, cap=True)
    _t, A, B = frames(path)
    v = p.v[0]
    near = np.argmin(((v[:, None] - path[None]) ** 2).sum(-1), 1)
    q = np.linalg.norm(v - path[near], axis=1) / np.broadcast_to(rad, (k,))[near]
    p.c[0][:, :3] = lerp(lin(*col0), lin(*col1), sstep(0.90, 1.10, q)[:, None])
    p.uv2[0][:, 1] = 0.55 + 0.45 * sstep(0.88, 1.06, q)
    part.merge(p)
    if spines:
        V, F = [], []
        rr = np.broadcast_to(rad, (k,))
        for i in range(ribs):
            a = TAU * i / ribs
            for s in np.arange(0.8, k - 1.2, 0.8):
                j = int(s)
                c = lerp(path[j], path[j + 1], s % 1)
                o = A[j] * math.cos(a) + B[j] * math.sin(a)
                q = c + o * rr[j] * 1.09
                for _n in range(3):
                    d = nrm(o + r.normal(0, 0.55, 3))
                    w = nrm(np.cross(d, r.normal(size=3))) * 0.0075
                    F.append([len(V), len(V) + 1, len(V) + 2])
                    V += [q - w, q + w, q + d * rr[j] * 0.42]
        V = np.array(V)
        part.add(V, F, "plant", np.repeat(nrm(np.cross(V[1::3] - V[0::3], V[2::3] - V[0::3])), 3, 0), np.full((len(V), 2), [0.87, 0.62]), lin(250, 236, 196), 0.0)


@model("cactus_a")
def cactus_a():
    r = np.random.default_rng(47)
    part = Part()
    H = 2.05
    ribbed(part, [V3(0, -0.1, 0), V3(0, 0.3, 0), V3(0.01, 0.8, 0), V3(0, 1.3, 0), V3(-0.01, 1.7, 0), V3(0, 1.92, 0), V3(0, H, 0)], [0.24, 0.27, 0.285, 0.28, 0.25, 0.19, 0.09], 9, r)
    ribbed(part, smooth_path([V3(0.2, 0.72, 0), V3(0.45, 0.74, 0.02), V3(0.60, 0.92, 0.03), V3(0.62, 1.25, 0.02), V3(0.61, 1.45, 0.02), V3(0.61, 1.53, 0.02)], 9), [0.12, 0.145, 0.155, 0.16, 0.16, 0.16, 0.155, 0.12, 0.05], 7, r)
    ribbed(part, smooth_path([V3(-0.2, 0.98, 0), V3(-0.42, 1.0, 0.04), V3(-0.54, 1.14, 0.05), V3(-0.55, 1.42, 0.04), V3(-0.55, 1.62, 0.04), V3(-0.55, 1.69, 0.04)], 9), [0.10, 0.125, 0.135, 0.14, 0.14, 0.14, 0.135, 0.10, 0.04], 7, r)
    for c, q in [(V3(0, H + 0.02, 0.03), 0.13), (V3(0.61, 1.55, 0.04), 0.10)]:
        flower(part, c, nrm(V3(0.1, 1, 0.35)), q, 8, (255, 92, 150), r, sway=0.0, quads=2, curl=-0.4, open_=0.7, wide=0.8)
    part.shade(24, 0.9, mats=("cactus",))
    return part


@model("cactus_b")
def cactus_b():
    r = np.random.default_rng(48)
    part = Part()
    for x, z, R, H in [(0, 0, 0.36, 0.66), (0.44, 0.10, 0.24, 0.40), (-0.36, 0.16, 0.20, 0.32)]:
        n = 8
        t = np.linspace(0, 1, n)
        ribbed(part, [V3(x, -0.05 + (H + 0.05) * q, z) for q in t], R * np.sqrt(np.clip(1 - (np.abs(t * 1.08 - 0.42) / 0.68) ** 2.4, 0.02, 1)), 11 if R > 0.3 else 8, r)
        for i in range(4 if R > 0.3 else 2):
            a = i * TAU / 4 + 0.4
            d = V3(math.cos(a), 0, math.sin(a))
            flower(part, V3(x, H * 0.95, z) + d * R * 0.34, nrm(d * 0.6 + UP), R * 0.30, 7, (255, 176, 40) if i % 2 else (255, 110, 90), r, sway=0.0, quads=1, curl=-0.3, open_=0.6, wide=0.8)
    part.shade(24, 0.6, mats=("cactus",))
    return part


ROCKS = {"rock_a": (61, (0.62, 0.42, 0.50), 300), "rock_b": (62, (0.40, 0.34, 0.38), 220), "rock_c": (63, (0.80, 0.36, 0.52), 320), "rock_d": (64, (0.45, 0.62, 0.42), 300),
         "boulder_a": (65, (1.55, 1.15, 1.25), 900), "boulder_b": (66, (1.15, 1.45, 1.05), 900)}


@model(*ROCKS)
def rocks(name):
    seed, size, tris = ROCKS[name]
    part = Part()
    v, f = rock_shape(seed, size, 4 if tris < 500 else 5, 16, 0.05, tris)
    part.add(v, f, "stone", angle=50, uv=v[:, :2])
    if name in ("rock_a", "rock_c", "boulder_a", "boulder_b"):          # a few chips fell off
        r = np.random.default_rng(seed)
        for i in range(2):
            q = r.uniform(0.16, 0.26) * size[0] ** 0.7
            v, f = rock_shape(seed + 10 + i, (q, q * 0.7, q * 0.85), 3, 10, 0.05, 70)
            a = r.uniform(-0.6, 0.9) + (math.pi if i else 0)
            part.add(v + V3(math.cos(a) * size[0] * 1.02, 0, abs(math.sin(a)) * size[2] * 0.9 + 0.1), f, "stone", angle=50, uv=v[:, :2])
    part.shade(24, 0.9)
    return part


@model("snowman")
def snowman():
    r = np.random.default_rng(49)
    part = Part()
    v, f = blob_mesh([ell((0, 0.36, 0), (0.46, 0.43, 0.44)), ell((0, 0.95, 0.01), (0.33, 0.31, 0.32)), ell((0, 0.66, 0), 0.25), ell((0, 0.02, 0), (0.56, 0.09, 0.54))], 0.045, 640, 3)
    v = v + nrm(v - V3(0, 0.6, 0)) * (0.016 * wob(v, 3.0, 2)[:, None])
    v[:, 1] = np.maximum(v[:, 1], -0.03)
    part.add(v, f, "snow", angle=180, uv=v[:, :2])
    coal = lambda c, q: ball(part, c, q, "gloss", 2, lin(26, 24, 30), a=0.0, fn=lambda w: w * (1 + 0.12 * wob(w, 1.7, 5)[:, None]))
    for x in (-0.115, 0.115):
        coal(V3(x, 1.03, 0.296), 0.042)
    for i in range(5):
        a = lerp(-0.62, 0.62, i / 4)
        coal(V3(math.sin(a) * 0.185, 0.925 - 0.075 * math.cos(a), 0.318 - 0.03 * abs(a)), 0.026)
    for y, z in [(0.56, 0.408), (0.40, 0.438), (0.24, 0.425)]:
        coal(V3(0, y, z), 0.040)
    n = 8
    t = np.linspace(0, 1, n)
    carrot = bezier([V3(0, 0.965, 0.28), V3(0.01, 0.97, 0.48), V3(0.02, 0.945, 0.66)], n)
    tube(part, carrot, lerp(0.062, 0.008, t) * (1 + 0.07 * np.sin(t * 25)), 8, "gloss", 1, 0.3, lin(246, 124, 28), a=0.0)
    # scarf: a thick ring and two ends blown to one side
    ring = [V3(math.sin(a) * 0.275, 0.715 + 0.025 * math.sin(2 * a + 1), math.cos(a) * 0.27) for a in np.linspace(0, TAU, 17)]
    stripe = lambda k: lin(206, 36, 40) if k % 2 else lin(244, 236, 220)
    tube(part, ring, 0.075, 7, "cloth", 1, 0.35, np.array([lin(206, 36, 40)] * 17), a=0.0, cap=False)
    for x, L, sw in [(0.15, 0.42, 0.10), (0.23, 0.34, 0.20)]:
        for k in range(6):
            t0, t1 = k / 6, (k + 1) / 6
            pos = lambda q: V3(x + sw * q * q, 0.70 - L * q, 0.265 + 0.10 * math.sin(q * 2.6))
            c = (pos(t0) + pos(t1)) / 2
            box(part, c, (0.125, L / 6 * 1.10, 0.034), "cloth", 0.006, stripe(k), rot_z(-math.atan2((pos(t1) - pos(t0))[0], L / 6) * -1), uv_per=0.35, a=0.0)
        for j in range(4):
            q = V3(x + sw - 0.045 + j * 0.03, 0.70 - L - 0.03, 0.265 + 0.10 * math.sin(2.6))
            tube(part, [q + UP * 0.03, q - UP * 0.03], 0.009, 4, "cloth", 1, 1, lin(244, 236, 220), a=0.0)
    for s in (-1, 1):
        arm = smooth_path([V3(s * 0.26, 0.66, 0), V3(s * 0.52, 0.80, 0.03), V3(s * 0.80, 0.90 + 0.06 * s, 0.05)], 6)
        tube(part, arm, np.linspace(0.026, 0.014, 6), 5, "bark_oak", 1, 0.5, a=0.0)
        for a, L in [(0.9, 0.16), (-0.5, 0.14)]:
            q = arm[4]
            tube(part, [q, q + V3(s * math.cos(a) * L, math.sin(a) * L, 0.03)], [0.012, 0.006], 4, "bark_oak", 1, 0.5, a=0.0)
    part.shade(32, 0.6)
    return part


def cut_end(part, c, M, R, mat="rings"):
    """A sawn face with year rings; M turns +y to the way the face looks."""
    n = 14
    v = np.array([[math.cos(TAU * i / n), 0, math.sin(TAU * i / n)] for i in range(n)] + [[0, 0.02, 0]]) * [R, 1, R]
    uv = np.array([[0.5 + 0.48 * math.cos(TAU * i / n), 0.5 + 0.48 * math.sin(TAU * i / n)] for i in range(n)] + [[0.5, 0.5]])
    part.add(v @ np.asarray(M).T + c, [[(i + 1) % n, i, n] for i in range(n)], mat, np.repeat([np.asarray(M) @ UP], n + 1, 0), uv, a=0.0)


@model("log")
def log():
    r = np.random.default_rng(50)
    part = Part()
    path = smooth_path([V3(-1.15, 0.27, 0.05), V3(-0.3, 0.29, -0.02), V3(0.5, 0.27, 0.02), V3(1.15, 0.28, 0.0)], 9)
    tube(part, path, 0.29, 13, "bark_oak", 2, 1.2, mod=lambda a, t: 1 + 0.06 * math.sin(3 * a + 4 * t) + 0.04 * math.sin(7 * a), a=1.0, cap=False)
    cut_end(part, path[-1] + V3(0.0, 0, 0), basis_to(V3(1, 0, 0)), 0.285)
    cut_end(part, path[0], basis_to(V3(-1, 0, 0)), 0.285)
    st = bezier([V3(0.35, 0.48, 0.05), V3(0.42, 0.72, 0.10), V3(0.62, 0.86, 0.14)], 5)
    tube(part, st, np.linspace(0.10, 0.075, 5), 7, "bark_oak", 1, 1.2, a=0.0, cap=False)
    cut_end(part, st[-1], basis_to(st[-1] - st[-2]), 0.074)
    for x, z, q in [(-0.55, 0.26, 0.12), (-0.40, 0.29, 0.09), (-0.68, 0.29, 0.075)]:           # shelf mushrooms
        ball(part, V3(x, 0.30 + q * 0.4, z), (q, q * 0.34, q * 0.8), "gloss", 2, lin(224, 142, 78), a=0.0)
    part.shade(24, 0.7)
    rosette(part, -0.95, 0.30, 5, 0.26, r, cell=BLADE, wide=0.14, rise=1.5)
    return part


@model("fence")
def fence():
    r = np.random.default_rng(51)
    part = Part()
    for x in (-0.62, 0.62):
        t = r.normal(0, 0.03)
        M = rot_z(t) @ rot_y(r.normal(0, 0.1))
        box(part, V3(x, 0.42, 0), (0.18, 0.95, 0.16), "wood", 0.028, (1, 1, 1), M, 2, 1.6, jag=0.006, seed=int(x * 10) + 20, a=0.0)
        lathe(part, [(0.115, 0), (0.12, 0.05), (0.08, 0.10), (0.001, 0.13)], 4, "wood", (0.95, 0.9, 0.85), V3(x - t * 0.45, 0.87, 0), 30, 0.4, 1.2, turn=TAU / 8, a=0.0)
    for y, t in [(0.60, 0.03), (0.30, -0.035)]:
        box(part, V3(0, y, 0.105), (2.0, 0.14, 0.07), "wood", 0.022, (1, 0.96, 0.92), rot_z(t), 2, 1.6, uv_turn=True, jag=0.006, seed=int(y * 100), a=0.0)
        for x in (-0.62, 0.62):
            ball(part, V3(x, y + math.sin(t) * x, 0.145), (0.022, 0.022, 0.012), "iron", 1, a=0.0)
    part.shade(24, 0.5)
    return part


@model("reed")
def reed():
    r = np.random.default_rng(52)
    part = Part()
    for i in range(7):
        a = i * 2.4
        x, z = math.cos(a) * 0.05 * math.sqrt(i + 1), math.sin(a) * 0.05 * math.sqrt(i + 1)
        H = r.uniform(1.0, 1.55)
        p = stem(part, x, z, H, r, 0.16, [lin(70, 110, 46), lin(150, 160, 80)])
        if i < 5:
            d = nrm(p[-1] - p[-2])
            tube(part, [p[-1] - d * 0.30, p[-1] - d * 0.27, p[-1] - d * 0.08, p[-1] - d * 0.04], [0.012, 0.042, 0.042, 0.012], 7, "cloth", 1, 0.3, lin(112, 66, 36), sway=0.72, a=0.0)
    for i in range(16):
        a = r.random() * TAU
        d = nrm(V3(math.cos(a) * 0.28, 1, math.sin(a) * 0.28))
        up = nrm(V3(-math.cos(a), 0, -math.sin(a)))
        petal(part, V3(math.cos(a) * 0.07, -0.02, math.sin(a) * 0.07), d, nrm(up - d * np.dot(up, d)), r.uniform(0.8, 1.4), 0.085, -r.uniform(0.2, 0.8), (0.95, 1, 0.85), 0.8, 3, BLADE, 1.1, ao0=0.3)
    return part


@model("skull")
def skull():
    """The bleached head of a desert ox."""
    part = Part()
    sh = [ell((0, 0.40, -0.06), (0.25, 0.22, 0.24)), ell((0, 0.34, 0.12), (0.20, 0.17, 0.24)), ell((0, 0.22, 0.36), (0.135, 0.12, 0.24)), ell((0, 0.15, 0.55), (0.115, 0.095, 0.13)),
          ell((0.17, 0.36, 0.06), (0.09, 0.07, 0.13)), ell((-0.17, 0.36, 0.06), (0.09, 0.07, 0.13)), ell((0, 0.52, -0.10), (0.20, 0.09, 0.12)),
          ell((0.13, 0.22, 0.10), (0.05, 0.11, 0.12)), ell((-0.13, 0.22, 0.10), (0.05, 0.11, 0.12))]
    v, f = blob_mesh(sh, 0.026, 1500, 2)
    dark = np.ones(len(v))
    for c, q, dep in [((0.165, 0.335, 0.20), (0.080, 0.070, 0.13), 1), ((-0.165, 0.335, 0.20), (0.080, 0.070, 0.13), 1), ((0.045, 0.185, 0.66), (0.036, 0.055, 0.13), 1), ((-0.045, 0.185, 0.66), (0.036, 0.055, 0.13), 1)]:
        c, q = np.array(c), np.array(q)
        w = (v - c) / q
        d = np.linalg.norm(w, axis=1)
        m = d < 1
        inn = nrm(V3(-c[0], 0, -0.6) if abs(c[0]) > 0.1 else V3(0, 0, -1))
        v[m] += np.outer(np.sqrt(np.clip(1 - d[m] ** 2, 0, 1)), inn) * 0.11 * dep
        dark = np.minimum(dark, lerp(0.10, 1, sstep(0.65, 1.15, d)))
    col = lin(236, 222, 192) * lerp(np.array([0.45, 0.36, 0.28]), np.ones(3), dark[:, None])
    part.add(v, f, "bone", angle=60, uv=v[:, [0, 1]] + v[:, [2, 2]] * 0.5, col=col, a=0.0, ao=dark)
    for s in (-1, 1):
        horn = smooth_path([V3(s * 0.17, 0.53, -0.10), V3(s * 0.42, 0.56, -0.08), V3(s * 0.62, 0.68, 0.02), V3(s * 0.66, 0.90, 0.10)], 10)
        t = np.linspace(0, 1, 10)
        cc = np.stack([np.interp(t, [0, 0.6, 1], [q[i] for q in (lin(206, 186, 150), lin(150, 122, 90), lin(64, 50, 42))]) for i in range(3)], 1)
        tube(part, horn, lerp(0.075, 0.012, t ** 0.9) * (1 + 0.05 * np.sin(t * 60)), 9, "bone", 1, 0.5, cc, a=0.0)
    part.shade(32, 0.4)
    M = rot_y(0.38) @ rot_x(0.10)
    q = Part()
    q.merge(part, M, (0, -0.02, 0), 1.05)
    return q


def crystal(part, base, d, L, R, r, col=(1, 1, 1)):
    n = 6
    M = basis_to(d, r.random() * TAU)
    k = r.uniform(0.78, 1.15, n)
    ring = lambda y, s: np.array([[math.cos(TAU * i / n) * R * s * k[i], y, math.sin(TAU * i / n) * R * s * k[i]] for i in range(n)])
    slant = r.uniform(-0.10, 0.10, n) * L
    v = np.vstack([ring(-0.1, 0.80), ring(L * 0.70, 1.0) + np.outer(slant, UP), [[r.normal(0, 0.15) * R, L, r.normal(0, 0.15) * R]]])
    f = []
    for i in range(n):
        j = (i + 1) % n
        f += [[i, i + n, j], [j, i + n, j + n], [i + n, 2 * n, j + n]]
    c = np.vstack([np.repeat([np.array(col) * 0.75], n, 0), np.repeat([col], n + 1, 0)])
    part.add(v @ M.T + base, f, "ice", None, v[:, :2], c, a=0.0, angle=10)


def crystals(seed, H, n):
    r = np.random.default_rng(seed)
    part = Part()
    crystal(part, V3(0, 0, 0), nrm(V3(0.06, 1, 0.05)), H, H * 0.17, r)
    for i in range(n):
        a = i * 2.4 + r.normal(0, 0.2)
        e = lerp(0.35, 1.0, i / n)
        L = H * lerp(0.72, 0.28, i / n) * r.uniform(0.9, 1.1)
        d = nrm(V3(math.cos(a) * e, 1, math.sin(a) * e))
        crystal(part, V3(math.cos(a), 0, math.sin(a)) * H * 0.13 * (1 + e * 0.6), d, L, L * r.uniform(0.15, 0.20), r, (0.94, 0.98, 1))
    part.shade(24, H * 0.6)
    v, f = rock_shape(seed, (H * 0.42, H * 0.10, H * 0.38), 3, 8, 0.05, 90)
    part.add(v, f, "snow", angle=180, uv=v[:, :2], ao=0.9)
    return part


@model("ice_crystal_a")
def ice_crystal_a():
    return crystals(53, 1.45, 8)


@model("ice_crystal_b")
def ice_crystal_b():
    return crystals(54, 0.85, 6)



# ------------------------------------------------------------------ landmarks, seen from far away

def polar(part, rows, sides, fn, mat, cap=True, a=1.0, angle=45, col=None):
    """A closed shape from fn(angle, t) -> (radius, y); t runs 0..1 from the foot to the top."""
    th = np.linspace(0, TAU, sides + 1)
    v = []
    for t in np.linspace(0, 1, rows):
        for q in th:
            R, y = fn(q % TAU if q < TAU - 1e-9 else 0.0, t)
            v.append([math.sin(q) * R, y, math.cos(q) * R])
    v = np.array(v)
    f = grid_faces(rows, sides + 1, flip=True)
    if cap:
        top = v[-(sides + 1):]
        v = np.vstack([v, top[:-1].mean(0) + UP * 0.02])
        c = len(v) - 1
        b = (rows - 1) * (sides + 1)
        f = np.vstack([f, [[b + j, b + j + 1, c] for j in range(sides)]])
    part.add(v, f, mat, None, v[:, :2], (1, 1, 1) if col is None else col(v), a, angle=angle)


def steps(y, n, sharp=0.75, seed=0):
    """A staircase function 0..1 with uneven treads; returns (level, position in the step)."""
    r = np.random.default_rng(seed)
    e = np.concatenate([[0], np.cumsum(r.uniform(0.5, 1.5, n))])
    e /= e[-1]
    k = int(np.clip(np.searchsorted(e, y, side="right") - 1, 0, n - 1))
    return k / n, (y - e[k]) / (e[k + 1] - e[k])


def butte(part, c, R, H, sides, rows, seed, talus=0.34, squash=0.8):
    """A flat-topped desert mountain: scree below, fluted cliffs in steps above."""
    r = np.random.default_rng(seed)
    ph = r.random(8) * TAU

    def fn(a, t):
        out = 1 + 0.16 * math.sin(2 * a + ph[0]) + 0.10 * math.sin(3 * a + ph[1]) + 0.06 * math.sin(5 * a + ph[2])
        # round buttresses with clefts between them, uneven in width and depth, leaning a little on the way up
        lobes = max(sides // 12, 3)
        lobe = abs(math.sin(lobes * a + ph[3] + 0.8 * math.sin(2 * a + ph[4]) + 0.35 * math.sin(t * 5 + 3 * a)))
        flute = (0.055 + 0.035 * math.sin(3 * a + ph[5])) * (lobe ** 0.6 - 0.7) * 1.5 + 0.012 * math.sin(11 * a + t * 9)
        if t < 0.30:                                     # scree
            q = t / 0.30
            y = talus * H * q ** 1.25
            rad = lerp(1.62, 1.03, q ** 0.8) + flute * 1.6 * q * (1 - q) * 2 + 0.05 * math.sin(9 * a + ph[6]) * (1 - q)
        else:
            q = (t - 0.30) / 0.70
            y = lerp(talus * H, H, q) + H * 0.012 * math.sin(4 * a + ph[7]) * q
            lev, pos = steps(q, 5, seed=seed)
            rad = 1.0 - 0.30 * lev - 0.03 * pos + flute * (1.4 if pos < 0.75 else 0.8) + 0.022 * math.sin(q * 60)
        return R * out * rad, y
    p = Part()
    polar(p, rows, sides, fn, "sandstone_far", angle=52)
    p.warp(lambda v: (v * (1 + 0.035 * wob(v, 0.35, seed)[:, None] * [1, 0, 1])) * [1, 1, squash] + c)
    part.merge(p)


@model("mesa")
def mesa():
    part = Part()
    butte(part, V3(0, 0, 0), 8.6, 14.5, 84, 24, 71)
    butte(part, V3(-15.5, 0, 2.5), 3.4, 10.5, 40, 18, 74, 0.30)
    part.shade(20, 9)
    return part


@model("pyramid")
def pyramid():
    """Weathered steps, a few casing stones left at the tip, a dark doorway."""
    r = np.random.default_rng(72)
    part = Part()
    W, H, n, m = 22.0, 14.0, 17, 13
    V = []
    for k in range(n):
        s0 = 1 - k / (n + 0.6)
        y0, y1 = H * k / (n + 0.6), H * (k + 1) / (n + 0.6)
        for y in (y0, y1):
            for side in range(4):
                M = rot_y(side * TAU / 4)
                for j in range(m):
                    x = lerp(-1, 1, j / m)
                    jag = 0.0 if (j == 0) else r.uniform(-0.16, 0.05)
                    if r.random() < 0.08:
                        jag -= 0.35
                    q = V3(x * W / 2 * s0, y + (r.normal(0, 0.03)), W / 2 * s0 + jag)
                    if j == 0:
                        q[[0, 2]] *= 1 - r.uniform(0, 0.03)
                    V.append(M @ q)
    V = np.array(V)
    per = 4 * m
    V = V.reshape(2 * n, per, 3)
    V = np.concatenate([V, V[:, :1]], 1).reshape(-1, 3)
    f = grid_faces(2 * n, per + 1, flip=True)
    g = np.random.default_rng(5).uniform(0.86, 1.08, n)
    part.add(V, f, "sandstone_far", None, V[:, :2], np.repeat(np.clip(g, 0, 1), 2 * (per + 1))[:, None] * np.ones(3), 0.6, angle=30)
    tip = H * n / (n + 0.6)
    lathe(part, [(W * 0.225, H * 0.735), (W * 0.222, H * 0.745), (0.001, H * 1.06)], 4, "sandstone_far", lin(252, 236, 206), angle=20, turn=TAU / 8, a=0.0, fn=lambda v: v * (1 + 0.012 * wob(v, 0.9, 3)[:, None] * [1, 0, 1]))
    for x in (-1, 1):
        box(part, V3(x * 1.35, 1.5, W * 0.5 - 0.1), (0.9, 3.0, 2.2), "sandstone_far", 0.10, (0.95, 0.9, 0.85), a=0.3)
    box(part, V3(0, 3.35, W * 0.5), (4.2, 0.8, 2.5), "sandstone_far", 0.12, (0.95, 0.9, 0.85), a=0.3)
    box(part, V3(0, 1.5, W * 0.5 - 0.5), (1.9, 3.0, 1.6), "paint", 0.0, lin(38, 22, 18), a=0.0)
    part.shade(20, 4)
    return part


def cliff(seed, W, H, cols, rows, mat="stone_far"):
    """A free-standing wall of rock, bent back at both ends, with ledges and buttresses."""
    r = np.random.default_rng(seed)
    part = Part()
    ph = r.random(8) * TAU
    pts = []
    for i in range(rows):
        t = i / (rows - 1)
        for j in range(cols):
            u = lerp(-1, 1, j / (cols - 1))
            pts.append((u, t))
    P = np.array(pts)
    u, t = P[:, 0], P[:, 1]
    big = wob(np.stack([u * 2.2, t * 0.9, u * 0 + seed], 1), 1.0, seed, 3)
    fin = wob(np.stack([u * 7, t * 2.0, u * 0], 1), 1.0, seed + 3, 3)
    crest = 1 - 0.10 * (0.5 + 0.5 * np.sin(u * 4 + ph[0])) - 0.22 * np.abs(u) ** 2.5 + 0.05 * np.round(np.sin(u * 9 + ph[1]) * 1.5) / 1.5
    lev = np.array([sum(steps(q, 6, seed=seed)[k] * w for k, w in ((0, 1.0),)) for q in np.clip(t + 0.05 * big, 0, 0.999)])
    pos = np.array([steps(q, 6, seed=seed)[1] for q in np.clip(t + 0.05 * big, 0, 0.999)])
    z = 3.4 * big + 1.5 * fin * (0.5 + 0.5 * t) - 3.6 * lev - 0.45 * pos + 3.0 * (1 - t) ** 3 - 6.5 * np.abs(u) ** 3
    x = u * W / 2 * (1 - 0.10 * t) + 0.5 * wob(np.stack([u * 5, t * 5, u * 0 + 9], 1), 1.0, seed + 5, 2)
    y = t * H * crest
    v = np.stack([x, y, z], 1)
    back = v.reshape(rows, cols, 3)[-1] + [0, -0.3, -5.0]                  # the plateau on top
    v = np.vstack([v, back, back + [0, -H * 0.5, -1.0]])
    part.add(v, grid_faces(rows + 2, cols, flip=True), mat, None, v[:, :2], angle=42)
    # loose rocks at the foot
    for i in range(7):
        q = r.uniform(0.6, 1.7)
        a, f = rock_shape(seed + 20 + i, (q, q * 0.75, q * 0.9), 3, 12, 0.05, 90)
        xx = r.uniform(-0.9, 0.9) * W / 2
        zz = np.interp(xx / W * 2, u[:cols], z[:cols])
        part.add(a + V3(xx, -0.1, zz + r.uniform(0.0, 1.4)), f, mat, angle=50, uv=a[:, :2])
    part.shade(20, 6)
    return part


@model("cliff_a")
def cliff_a():
    return cliff(81, 18, 12, 46, 34)


@model("cliff_b")
def cliff_b():
    return cliff(86, 13, 16, 36, 40)


@model("arch_rock")
def arch_rock():
    """A natural bridge."""
    part = Part()
    path = smooth_path([V3(-6.6, -0.8, 0), V3(-6.1, 2.2, 0.2), V3(-5.0, 5.6, 0), V3(-1.8, 7.7, -0.3), V3(2.0, 7.5, 0), V3(4.6, 5.2, 0.3), V3(5.6, 2.0, 0), V3(6.6, -0.8, 0)], 40)
    t = np.linspace(0, 1, 40)
    rad = 1.35 + 1.5 * np.abs(t * 2 - 1) ** 3 + 0.25 * np.sin(t * 17)
    p = Part()
    tube(p, path, rad, 22, "sandstone_far", mod=lambda a, s: 1 + 0.13 * math.sin(3 * a + s * 6) + 0.05 * math.sin(7 * a - s * 11), cap=False, angle=50, squash=1.15)
    v = p.v[0]
    n = nrm(p.n[0])
    band = 0.20 * np.round(np.sin(v[:, 1] * 3.1 + 0.6 * np.sin(v[:, 0] * 0.5)) * 1.4) / 1.4
    p.v[0] = v + n * (band + 0.34 * wob(v, 0.42, 4, 4))[:, None] * [1, 0.5, 1]
    q = p.v[0]
    part.add(q, p.f[0], "sandstone_far", None, q[:, :2], angle=45)
    r = np.random.default_rng(83)
    for i in range(9):
        s = r.uniform(0.5, 1.4)
        a, f = rock_shape(90 + i, (s, s * 0.7, s * 0.9), 3, 12, 0.05, 90)
        part.add(a + V3(r.choice([-1, 1]) * r.uniform(4.2, 9.0), -0.1, r.uniform(-1.5, 3.0)), f, "sandstone_far", angle=50, uv=a[:, :2])
    part.shade(20, 5)
    return part


@model("floating_island")
def floating_island():
    """A torn-off piece of highland; its lowest tip is at y = 0, the meadow at about y = 6."""
    r = np.random.default_rng(84)
    part = Part()
    top = 6.0
    ph = r.random(6) * TAU
    rim = lambda a: 4.6 * (1 + 0.14 * math.sin(2 * a + ph[0]) + 0.08 * math.sin(3 * a + ph[1]) + 0.045 * math.sin(7 * a + ph[2]))

    def under(a, t):
        q = 1 - t                                         # 1 at the tip
        lump = 1 + 0.16 * math.sin(4 * a + ph[3] + q * 3) + 0.10 * math.sin(9 * a + ph[4] - q * 5)
        lev, pos = steps(t, 7, seed=5)
        R = rim(a) * (lerp(0.02, 1.0, (lev + pos * 0.10) ** 0.62) if t > 0 else 0.0) * lerp(lump, 1.0, t ** 3)
        spike = 1.1 * max(0, math.sin(5 * a + ph[5])) ** 2 * math.sin(math.pi * min(1, t * 1.2)) 
        return R, top * t ** 0.85 - spike * (1 - t) - 0.25 * t
    polar(part, 26, 44, under, "stone_far", cap=False, a=0.0, angle=48)
    # turf: a soft lip hanging over the edge, then the meadow
    th = np.linspace(0, TAU, 45)
    rows = [(1.015, -0.75), (1.06, -0.40), (1.055, -0.05), (0.98, 0.14), (0.80, 0.30), (0.50, 0.52), (0.22, 0.66), (0.0, 0.70)]
    v = []
    for k, (s, y) in enumerate(rows):
        for j, a in enumerate(th):
            a2 = a if j < 44 else 0.0
            hang = (0.28 * math.sin(11 * a2 + 1) + 0.22 * math.sin(17 * a2 + 2)) if k == 0 else 0
            R = rim(a2) * s
            v.append([math.sin(a) * R, top - 0.2 + y + hang + 0.12 * math.sin(a2 * 3 + k), math.cos(a) * R])
    v = np.array(v)
    part.add(v, grid_faces(len(rows), 45, flip=True), "turf", None, v[:, [0, 2]], angle=180)
    for i in range(9):                                     # roots dangling below
        a = r.random() * TAU
        R = rim(a) * r.uniform(0.86, 0.98)
        p0 = V3(math.sin(a) * R, top - 0.9, math.cos(a) * R)
        L = r.uniform(0.8, 2.0)
        tube(part, bezier([p0, p0 + V3(math.sin(a) * 0.35, -L * 0.3, math.cos(a) * 0.35), p0 + V3(r.normal(0, 0.3), -L, r.normal(0, 0.3))], 5), np.linspace(0.07, 0.015, 5), 4, "bark_oak", 1, 1, a=0.0)
    for x, z, s in [(-2.4, 0.6, 0.55), (2.7, -0.9, 0.45)]:
        v, f = rock_shape(int(95 + x), (s * 1.6, s * 1.5, s * 1.4), 3, 12, 0.05, 110)
        part.add(v + V3(x, top + 0.0, z), f, "stone_far", angle=50, uv=v[:, :2])
    part.shade(20, 3.5, floor=False, mats=("stone_far", "turf"))
    small = fir(98, 5.0, 1.5, 11, (0.9, 1, 1), 0.7, tiers=4, r0=0.14, per=(9, 6))
    part.merge(small, None, (0.7, top + 0.35, -0.3), 0.72)
    part.merge(MODELS["bush_b"](), rot_y(1.0), (-1.1, top + 0.32, 1.4), 0.85)
    return part


def window(part, c, M, w, h, frame="wood", round_=False, col=(0.42, 0.30, 0.22), glow="window"):
    """A lit window with a cross bar, looking along +z of M."""
    M = np.asarray(M)
    q = Part()
    v = np.array([[-w / 2, -h / 2, 0.02], [w / 2, -h / 2, 0.02], [w / 2, h / 2, 0.02], [-w / 2, h / 2, 0.02]])
    q.add(v, [[0, 1, 2], [0, 2, 3]], glow, np.repeat([[0, 0, 1]], 4, 0), [[0, 1], [1, 1], [1, 0], [0, 0]], a=0.0)
    b = min(w, h) * 0.13
    for x, y, sx, sy in [(-w / 2, 0, b, h + b), (w / 2, 0, b, h + b), (0, -h / 2, w + b * 2.4, b * 1.2), (0, h / 2, w + b, b), (0, 0, b * 0.55, h), (0, h * 0.05, w, b * 0.55)]:
        box(q, V3(x, y, 0.06), (sx, sy, 0.10 if sx * sy > 0 else 0.1), frame, 0.0, col, uv_per=1.0, a=0.0)
    part.merge(q, M, c)


HUB = V3(0.0, 7.35, 2.15)


@model("windmill")
def windmill():
    part = Part()
    # foot of field stones, whitewashed tower, wooden gallery, thatched cap that carries the sails
    lathe(part, [(2.05, -0.2), (2.02, 0.5), (1.92, 1.25), (1.86, 1.32)], 16, "stone", fn=lambda v: v * (1 + 0.012 * wob(v, 2.2, 1)[:, None] * [1, 0, 1]), a=0.0)
    lathe(part, [(1.80, 1.30), (1.62, 3.0), (1.45, 4.7), (1.33, 6.3), (1.30, 6.55)], 16, "plaster", lin(250, 238, 214), uscale=5, vscale=2, a=0.0)
    lathe(part, [(1.28, 6.45), (1.52, 6.45), (1.55, 6.62), (1.30, 6.66)], 16, "wood", (0.62, 0.5, 0.42), uscale=6, vscale=1, a=0.0)
    lathe(part, [(1.62, 6.55), (1.58, 6.85), (1.36, 7.45), (0.98, 8.02), (0.48, 8.42), (0.001, 8.58)], 16, "roof", lin(196, 82, 56), uscale=9, vscale=1.5, angle=60, a=0.0)
    ball(part, V3(0, 8.66, 0), (0.13, 0.17, 0.13), "gold", 1, a=0.0)
    lathe(part, [(1.35, 3.10), (2.25, 3.42), (2.32, 3.42), (2.32, 3.55), (1.4, 3.55)], 16, "wood", (0.75, 0.62, 0.52), uscale=10, vscale=1, angle=30, a=0.0)
    for i in range(16):
        a = TAU * (i + 0.5) / 16
        box(part, V3(math.sin(a) * 2.24, 3.86, math.cos(a) * 2.24), (0.07, 0.66, 0.07), "wood", 0.0, (0.8, 0.68, 0.58), rot_y(a), a=0.0)
        if i % 2 == 0:
            b = V3(math.sin(a), 0, math.cos(a))
            tube(part, [b * 1.60 + UP * 2.45, b * 2.15 + UP * 3.42], 0.055, 4, "wood", 1, 1, (0.65, 0.52, 0.44), a=0.0, cap=False)
    tube(part, [V3(math.sin(a) * 2.24, 4.18, math.cos(a) * 2.24) for a in np.linspace(0, TAU, 17)], 0.055, 5, "wood", 1, 1, (0.85, 0.7, 0.6), a=0.0, cap=False)
    # door, windows, shutters
    door = [(-0.52, 0), (0.52, 0), (0.52, 1.25)] + [(0.52 * math.cos(q), 1.25 + 0.5 * math.sin(q)) for q in np.linspace(0.3, math.pi - 0.3, 6)] + [(-0.52, 1.25)]
    outline(part, door, 0.35, "wood", 0, (0.55, 0.75, 0.80), uv_per=1.2, c=V3(0, 0, 2.10), a=0.0)
    fr = [V3(x * 1.12, y * 1.03, 2.10) for x, y in door[1:]] + [V3(-0.58, 0, 2.10)]
    tube(part, [V3(0.58, 0, 2.10)] + fr[1:], 0.12, 6, "stone", 1, 1, a=0.0, cap=False)
    ball(part, V3(0.32, 0.85, 2.14), 0.05, "gold", 1, a=0.0)
    for y, a, R in [(2.35, 0.75, 1.70), (4.85, 0.0, 1.46), (4.6, -1.0, 1.48), (5.6, 1.1, 1.40)]:
        M = rot_y(a) @ rot_x(-0.07)
        window(part, V3(math.sin(a) * R, y, math.cos(a) * R), M, 0.50, 0.72)
    # the wind shaft
    tube(part, [V3(0, 7.20, 0.6), V3(HUB[0], HUB[1], HUB[2] - 0.12)], 0.20, 8, "wood", 1, 1, (0.6, 0.48, 0.4), a=0.0)
    part.shade(24, 2.2)
    return part


@model("windmill_sails")
def windmill_sails():
    """Four lattice sails with cloth; turns around z, pivot at the hub."""
    part = Part()
    lathe(part, [(0.001, 0.32), (0.20, 0.24), (0.27, 0.05), (0.27, -0.20), (0.15, -0.26)][::-1], 10, "iron", M=rot_x(math.pi / 2), a=0.0)
    for k in range(4):
        q = Part()
        L = 4.1
        box(q, V3(0, L / 2, 0), (0.15, L, 0.12), "wood", 0.02, (0.72, 0.58, 0.48), uv_per=1.5, a=0.0)
        for x in (0.42, 0.78, 1.10):
            box(q, V3(x, 0.62 * L, 0.02), (0.05, L * 0.72, 0.05), "wood", 0.0, (0.85, 0.7, 0.58), a=0.0)
        for i in range(8):
            y = lerp(0.27, 0.975, i / 7) * L
            box(q, V3(0.52, y, 0.0), (1.18, 0.05, 0.05), "wood", 0.0, (0.85, 0.7, 0.58), a=0.0)
        rows, cols = 7, 4
        v, uv = [], []
        for i in range(rows):
            for j in range(cols):
                a, b = i / (rows - 1), j / (cols - 1)
                v.append([0.10 + b * 0.98, lerp(0.29, 0.95, a) * L, 0.07 + 0.16 * math.sin(math.pi * b) * (0.6 + 0.4 * math.sin(a * 9))])
                uv.append([b * 2, a * 5])
        v = np.array(v)
        f = grid_faces(rows, cols)
        n = np.array([[0.25 * math.cos(math.pi * (p[0] - 0.1)), 0, 1] for p in v])
        c = lin(246, 236, 214) if k % 2 else lin(214, 66, 52)
        vv = np.vstack([v, v - [0, 0, 0.012]])
        q.add(vv, np.vstack([f[:, ::-1], f + len(v)]), "cloth", np.vstack([nrm(n), -nrm(n)]), np.vstack([uv, uv]), c, a=0.0)
        part.merge(q, rot_z(k * TAU / 4 + 0.35))
    return part


@model("cottage")
def cottage():
    part = Part()
    W, D, H = 4.2, 3.0, 2.0
    box(part, V3(0, 0.12, 0), (W + 0.3, 0.5, D + 0.3), "stone", 0.07, a=0.0)
    box(part, V3(0, 0.3 + H / 2, 0), (W, H, D), "plaster", 0.04, lin(250, 236, 206), uv_per=2, a=0.0)
    beam = (0.52, 0.40, 0.33)
    for x in (-W / 2, -W * 0.18, W * 0.18, W / 2):
        box(part, V3(x, 0.3 + H / 2, D / 2), (0.17, H, 0.14), "wood", 0.02, beam, uv_per=1.5, a=0.0)
    for y in (0.40, 2.22):
        box(part, V3(0, y, D / 2), (W + 0.2, 0.17, 0.15), "wood", 0.02, beam, uv_per=1.5, uv_turn=True, a=0.0)
    for s in (-1, 1):
        tube(part, [V3(s * W * 0.20, 2.15, D / 2 + 0.02), V3(s * W * 0.47, 1.35, D / 2 + 0.02)], 0.075, 4, "wood", 1, 1, beam, a=0.0)
        # gables
        g = [(-D / 2, 0), (D / 2, 0), (0, 1.75)]
        outline(part, g, 0.12, "plaster", 0, lin(250, 236, 206), uv_per=2, c=V3(s * W / 2, 0.3 + H, 0), M=rot_y(s * TAU / 4), a=0.0)
    # a thick sagging roof with rounded eaves
    rows, cols = 11, 13
    v, uv = [], []
    for i in range(rows):
        a = i / (rows - 1) * 2 - 1                      # -1 back eave .. 1 front eave
        for j in range(cols):
            b = j / (cols - 1) * 2 - 1
            y = 0.3 + H + 1.92 * (1 - abs(a) ** 1.12) + 0.10 * b * b - 0.24 * (abs(a) > 0.99)
            v.append([b * (W / 2 + 0.42), y + 0.10, a * (D / 2 + 0.50) * (1 - 0.03 * (abs(a) > 0.99))])
            uv.append([b * 2.2, abs(a) * 2.0])
    v, uv = np.array(v), np.array(uv)
    f = grid_faces(rows, cols)
    under = v - [0, 0.24, 0]
    part.add(v, f, "roof", None, uv, lin(206, 92, 60), a=1.0, angle=70)
    part.add(under, f[:, ::-1], "wood", None, uv, (0.45, 0.36, 0.3), a=0.0, angle=70)
    for j in (0, cols - 1):
        idx = np.arange(rows) * cols + j
        s = 1 if j else -1
        p = [q + [s * 0.02, -0.11, 0] for q in v[idx]]
        tube(part, p, 0.15, 5, "wood", 1, 1, (0.6, 0.46, 0.38), a=0.0)
    for i in (0, rows - 1):
        tube(part, [q + [0, -0.10, 0] for q in v[i * cols:(i + 1) * cols]], 0.12, 5, "roof", 1, 1, lin(180, 78, 52), a=0.0)
    tube(part, [V3(x, 0.3 + H + 2.05 + 0.10 * (x / 2.5) ** 2, 0) for x in np.linspace(-2.5, 2.5, 7)], 0.13, 6, "roof", 1, 1, lin(170, 70, 46), a=0.0)
    box(part, V3(1.25, 3.95, -0.5), (0.62, 2.2, 0.62), "stone", 0.05, a=0.0)
    box(part, V3(1.25, 5.05, -0.5), (0.80, 0.18, 0.80), "stone", 0.04, a=0.6)
    door = [(-0.42, 0), (0.42, 0), (0.42, 1.05)] + [(0.42 * math.cos(q), 1.05 + 0.42 * math.sin(q)) for q in np.linspace(0.3, math.pi - 0.3, 6)] + [(-0.42, 1.05)]
    outline(part, door, 0.2, "wood", 0, (0.55, 0.80, 0.62), uv_per=1.0, c=V3(0, 0.35, D / 2 + 0.10), a=0.0)
    tube(part, [V3(0.48, 0.3, D / 2 + 0.06)] + [V3(x * 1.13, 0.35 + y * 1.05, D / 2 + 0.06) for x, y in door[2:-1]] + [V3(-0.48, 1.4, D / 2 + 0.06), V3(-0.48, 0.3, D / 2 + 0.06)], 0.09, 5, "wood", 1, 1, beam, a=0.0, cap=False)
    ball(part, V3(0.26, 0.98, D / 2 + 0.13), 0.045, "gold", 1, a=0.0)
    box(part, V3(0, 0.12, D / 2 + 0.38), (1.1, 0.24, 0.55), "stone", 0.05, a=0.0)
    r = np.random.default_rng(3)
    for s in (-1, 1):
        c = V3(s * 1.42, 1.32, D / 2 + 0.03)
        window(part, c, np.eye(3), 0.66, 0.70)
        box(part, c + V3(0, -0.52, 0.16), (0.95, 0.20, 0.24), "wood", 0.02, (0.62, 0.48, 0.4), uv_per=1, uv_turn=True, a=0.0)
        for i in range(6):
            q = c + V3(lerp(-0.38, 0.38, i / 5), -0.36 + r.uniform(-0.02, 0.06), 0.18 + r.uniform(-0.03, 0.05))
            flower(part, q, nrm(V3(r.normal(0, 0.3), 0.8, 0.8)), 0.115, 5, [(255, 90, 110), (255, 214, 90), (255, 240, 246)][i % 3], r, sway=0.05, quads=1)
    part.shade(28, 1.8, mats=("stone", "plaster", "wood", "roof", "gold"))
    return part


def tower(part, c, R, H, sides, r, roof=(92, 58, 132), roof_h=2.6, wins=2, crown_=True, flag=False):
    """A round castle tower with a jutting battlement and a pointed roof."""
    c = np.asarray(c, float)
    lathe(part, [(R * 1.14, c[1]), (R * 1.05, c[1] + 0.8), (R, c[1] + 1.6), (R * 0.96, H - 1.5), (R * 1.20, H - 0.75), (R * 1.22, H)], sides, "brick_far", c=V3(c[0], 0, c[2]), a=0.0)
    n = max(6, int(R * 5))
    for i in range(n):
        a = TAU * i / n
        box(part, V3(c[0] + math.sin(a) * R * 1.13, H + 0.20, c[2] + math.cos(a) * R * 1.13), (R * 0.42, 0.55, R * 0.20), "brick_far", 0.0, M=rot_y(a), a=0.0)
    lathe(part, [(R * 0.98, H - 0.1), (R * 1.02, H + 0.55), (R * 1.12, H + 0.62), (R * 0.62, H + 0.6 + roof_h * 0.42), (R * 0.26, H + 0.6 + roof_h * 0.78), (0.001, H + 0.6 + roof_h)], sides, "roof", lin(*roof), c=V3(c[0], 0, c[2]), uscale=round(R * 5), vscale=1.6, angle=50, a=0.0)
    top = V3(c[0], H + 0.6 + roof_h, c[2])
    ball(part, top, (0.13, 0.20, 0.13), "gold", 1, a=0.0)
    if flag:
        tube(part, [top, top + UP * 1.5], 0.045, 4, "iron", a=0.0)
        v = np.array([[0, 1.45, 0], [0, 0.75, 0], [0.7, 1.30, 0.12], [0.7, 0.75, 0.12], [1.35, 1.05, -0.05]]) + top
        fl = np.array([[0, 1, 2], [2, 1, 3], [2, 3, 4]])
        part.add(np.vstack([v, v]), np.vstack([fl, fl[:, ::-1] + 5]), "cloth", np.repeat([[0, 0, 1.0], [0, 0, -1.0]], 5, 0), np.vstack([v[:, :2]] * 2), lin(206, 34, 40), a=0.0, sway=0.25)
    for i in range(wins):
        a = [0.0, 0.55, -0.6, 0.2][i % 4]
        y = lerp(c[1] + 2.6, H - 2.2, (i + 0.5) / wins)
        lit_window(part, V3(c[0], y, c[2]) + V3(math.sin(a), 0, math.cos(a)) * (R * 1.0 + 0.10), rot_y(a), 0.42 + R * 0.10, 0.95 + R * 0.22)


def lit_window(part, c, M, w, h):
    """A pointed window full of candle light."""
    pts = [(-w / 2, 0), (w / 2, 0), (w / 2, h * 0.62), (w * 0.28, h * 0.86), (0, h), (-w * 0.28, h * 0.86), (-w / 2, h * 0.62)]
    v = np.array([[x, y, 0.05] for x, y in pts])
    part.add(v @ np.asarray(M).T + c, [[0, i, i + 1] for i in range(1, 6)], "window", np.repeat([np.asarray(M) @ V3(0, 0, 1)], 7, 0), np.array([[0.5 + x / w * 0.5, 1 - y / h] for x, y in pts]), a=0.0)
    bars = [(-w * 0.05, 0, w * 0.05, h * 0.96)] + [(-w / 2, h * k - w * 0.035, w / 2, h * k + w * 0.035) for k in (0.30, 0.58)]
    for x0, y0, x1, y1 in bars:
        q = np.array([[x0, y0, 0.07], [x1, y0, 0.07], [x1, y1, 0.07], [x0, y1, 0.07]])
        part.add(q @ np.asarray(M).T + c, [[0, 1, 2], [0, 2, 3]], "iron", np.repeat([np.asarray(M) @ V3(0, 0, 1)], 4, 0), q[:, :2], a=0.0)
    rim = np.array([[x * 1.12, y * 1.03, 0.06] for x, y in pts[1:]] + [[-w * 0.56, 0, 0.06]]) @ np.asarray(M).T + c
    tube(part, rim, 0.07 + w * 0.05, 4, "carved", a=0.0, cap=False)


@model("castle_far")
def castle_far():
    """The King's castle on its hill, about 30 wide and 27 tall, windows lit."""
    r = np.random.default_rng(91)
    part = Part()

    def hill(a, t):
        out = 15.5 * (1 + 0.08 * math.sin(3 * a) + 0.06 * math.sin(5 * a + 1))
        lev, pos = steps(t, 4, seed=3)
        return out * (1 - 0.30 * lev - 0.06 * pos) * (1 + 0.03 * math.sin(17 * a) + 0.025 * math.sin(29 * a)), 5.2 * t
    p = Part()
    polar(p, 14, 48, hill, "stone_far", angle=40)
    p.warp(lambda v: v * [1, 1, 0.62])
    part.merge(p)
    purple, wine = (98, 62, 142), (128, 40, 66)
    # curtain wall
    for x, w, z in [(-6.3, 6.6, 4.2), (6.3, 6.6, 4.2)]:
        box(part, V3(x, 7.4, z), (w, 5.6, 1.2), "brick_far", 0.05, a=0.0)
        for i in range(6):
            box(part, V3(x + lerp(-w / 2 + 0.5, w / 2 - 0.5, i / 5), 10.45, z + 0.40), (0.62, 0.62, 0.40), "brick_far", 0.0, a=0.0)
    # gatehouse
    box(part, V3(0, 8.2, 4.4), (6.2, 7.6, 2.4), "brick_far", 0.06, a=0.0)
    for i in range(6):
        box(part, V3(lerp(-2.7, 2.7, i / 5), 12.35, 5.35), (0.66, 0.75, 0.5), "brick_far", 0.0, a=0.0)
    gate = [(-1.25, 0), (1.25, 0), (1.25, 2.3), (1.0, 3.1), (0.55, 3.7), (0, 4.1), (-0.55, 3.7), (-1.0, 3.1), (-1.25, 2.3)]
    outline(part, gate, 0.1, "wood", 0, (0.35, 0.24, 0.24), uv_per=1.6, c=V3(0, 4.6, 5.66), a=0.0)
    tube(part, [V3(x * 1.10, 4.6 + y * 1.04, 5.65) for x, y in gate[1:]] + [V3(-1.37, 4.6, 5.65)], 0.22, 5, "carved", a=0.0, cap=False)
    lit_window(part, V3(0, 9.3, 5.62), np.eye(3), 1.3, 2.3)
    for s in (-1, 1):
        lit_window(part, V3(s * 2.05, 8.6, 5.62), np.eye(3), 0.55, 1.4)
        lit_window(part, V3(s * 5.4, 6.7, 4.82), np.eye(3), 0.55, 1.4)
        lit_window(part, V3(s * 7.3, 6.7, 4.82), np.eye(3), 0.55, 1.4)
    # the keep with a crown of gold on its roof
    box(part, V3(0, 11.0, -0.6), (8.2, 13.0, 6.2), "brick_far", 0.08, a=0.0)
    for i in range(8):
        box(part, V3(lerp(-3.8, 3.8, i / 7), 17.9, 2.3), (0.66, 0.8, 0.5), "brick_far", 0.0, a=0.0)
    lathe(part, [(5.6, 17.4), (5.7, 17.6), (3.2, 20.4), (1.7, 22.6)], 4, "roof", lin(*purple), c=V3(0, 0, -0.6), uscale=16, vscale=1.8, turn=TAU / 8, a=0.0, angle=30, fn=lambda v: v * [1, 1, 0.78])
    lathe(part, [(1.7, 22.4), (1.95, 22.4), (1.95, 23.0), (1.6, 23.05)], 12, "gold", c=V3(0, 0, -0.6), a=0.0)
    for i in range(8):
        a = TAU * i / 8
        d = V3(math.sin(a), 0, math.cos(a))
        q = V3(0, 0, -0.6) + d * 1.85
        w = np.cross(UP, d) * 0.55
        v = np.array([q + w + UP * 22.9, q - w + UP * 22.9, q * 1 + d * 0.35 + UP * 24.5, q + w * 0.9 + UP * 22.9 - d * 0.15, q - w * 0.9 + UP * 22.9 - d * 0.15])
        part.add(v, [[1, 0, 2], [3, 4, 2]], "gold", None, v[:, :2], a=0.0)
        ball(part, q + d * 0.35 + UP * 24.6, 0.17, "gold", 1, a=0.0)
    for x in (-2.5, 0, 2.5):
        lit_window(part, V3(x, 13.4, 2.52), np.eye(3), 0.95, 2.6)
    tower(part, (-10.2, 4.0, 3.2), 1.75, 13.6, 14, r, purple, 4.4, 3, flag=True)
    tower(part, (10.2, 4.0, 3.2), 1.75, 12.8, 14, r, purple, 4.2, 3, flag=True)
    tower(part, (-4.9, 4.5, 1.4), 1.45, 19.2, 12, r, wine, 4.6, 3)
    tower(part, (5.1, 4.5, 0.6), 1.55, 21.0, 12, r, wine, 5.0, 4, flag=True)
    tower(part, (-3.0, 9.0, -3.4), 1.1, 23.4, 10, r, purple, 3.8, 1)
    part.shade(20, 4)
    return part


# ------------------------------------------------------------------ castle kit

def gothic(w, spring, n=9):
    """The line of a pointed arch, half width w, from the right springer over the tip to the left."""
    a = np.linspace(0, math.pi / 3, n)
    right = [(-w + 2 * w * math.cos(q), spring + 2 * w * math.sin(q)) for q in a]
    return right + [(-x, y) for x, y in right[-2::-1]]


def moulding(part, w, foot, spring, z, thick, mat="carved", cx=0.0, n=9, legs=True, a=0.0):
    p = gothic(w, spring, n)
    if legs:
        p = [(w, foot)] + p + [(-w, foot)]
    tube(part, [V3(cx + x, y, z) for x, y in p], thick, 6, mat, 1, 1, a=a, cap=False, angle=40)


def frame_wall(part):
    """What both wall sections share: plinth, buttress strips at the seams, cornice with corbels."""
    for k, (y, h, d) in enumerate([(0.28, 0.60, 0.62), (0.68, 0.22, 0.46), (0.86, 0.16, 0.32)]):
        n = 5 - k                                         # courses of separate blocks
        for i in range(n):
            g = 0.92 + 0.08 * math.sin(i * 5.1 + k * 2)
            box(part, V3(lerp(-4, 4, (i + 0.5) / n), y, -0.25 + d / 2), (8.0 / n, h, 0.5 + d), "carved", 0.045, (g, g, g), a=0.0)
    for s in (-1, 1):
        x = s * 3.72
        box(part, V3(x, 3.4, 0.10), (0.56, 5.2, 0.80), "carved", 0.06, a=0.0)
        box(part, V3(x, 6.10, 0.06), (0.62, 0.22, 0.86), "carved", 0.05, a=0.0)
        box(part, V3(x, 7.3, 0.0), (0.50, 2.4, 0.60), "carved", 0.05, a=0.0)
        v = [(-0.25, 0), (0.25, 0), (0.25, 0.10), (0, 0.62), (-0.25, 0.10)]
        outline(part, v, 0.50, "carved", 0, bevel=0.03, c=V3(x, 6.18, 0.42), a=0.0)
    for k, (y, h, z, d) in enumerate([(8.95, 0.30, 0.05, 0.86), (9.42, 0.66, 0.12, 1.05), (9.86, 0.28, 0.05, 0.80)]):
        n = 4 + k % 2
        for i in range(n):
            g = 0.92 + 0.08 * math.sin(i * 4.3 + k * 1.7)
            box(part, V3(lerp(-4, 4, (i + 0.5) / n), y, z), (8.0 / n, h, d), "carved", 0.06, (g, g, g), a=0.0)
    for i in range(10):
        x = lerp(-3.6, 3.6, i / 9)
        box(part, V3(x, 8.62, 0.18), (0.34, 0.44, 0.52), "carved", 0.06, a=0.0)


@model("wall_panel")
def wall_panel():
    """8 wide, 10 tall, front at z = 0: two blind arches between buttresses."""
    part = Part()
    v = np.array([[-4, 0, 0], [4, 0, 0], [4, 10, 0], [-4, 10, 0]], float) + [0, 0, -0.30]
    part.add(v, [[0, 1, 2], [0, 2, 3]], "brick", np.repeat([[0, 0, 1.0]], 4, 0), v[:, :2], a=0.0)
    frame_wall(part)
    # the wall in front of the niches, cut around two pointed arches
    w, spring = 1.22, 5.2
    for cx in (-1.72, 1.72):
        arch = gothic(w, spring, 8)
        left = [(-1.74, 0.9), (-w, 0.9)] + [(x, y) for x, y in arch[::-1] if x <= 1e-6] + [(0, 8.8), (-1.74, 8.8)]
        for m in (-1, 1):
            pts = [(x * (1 if m < 0 else -1), y) for x, y in left]
            outline(part, pts, 0.30, "brick", 0, c=V3(cx, 0, 0), a=0.0)
        moulding(part, w + 0.02, 0.9, spring, 0.03, 0.13, cx=cx)
        moulding(part, w - 0.20, 0.9, spring - 0.05, -0.20, 0.07, cx=cx)
        ball(part, V3(cx, spring + w * 1.62, 0.12), (0.20, 0.20, 0.11), "carved", 1, a=0.0)
        # a stone paw in each arch head
        for ox, oy, q in [(0, 0, 0.26), (-0.27, 0.27, 0.12), (-0.10, 0.40, 0.12), (0.10, 0.40, 0.12), (0.27, 0.27, 0.12)]:
            ball(part, V3(cx + ox, spring + 0.42 + oy, -0.24), (q, q * (0.8 if q > 0.2 else 1.15), 0.10), "carved", 2, a=0.0)
    lathe(part, [(0.15, 0.9), (0.12, 1.1), (0.12, 4.9), (0.19, 5.15), (0.22, 5.32)], 10, "carved", c=V3(0, 0, 0.08), a=0.0)
    part.shade(28, 1.5)
    return part


@model("wall_window")
def wall_window():
    """Same size as wall_panel, with one tall window of coloured glass."""
    part = Part()
    frame_wall(part)
    w, foot, spring = 1.75, 1.9, 5.35
    arch = gothic(w, spring, 10)
    left = [(-3.5, 0.9), (0, 0.9), (0, foot), (-w, foot)] + [(x, y) for x, y in arch[::-1] if x <= 1e-6] + [(0, 8.8), (-3.5, 8.8)]
    for m in (-1, 1):
        outline(part, [(x * (1 if m < 0 else -1), y) for x, y in left], 0.45, "brick", 0, a=0.0)
    moulding(part, w + 0.05, foot, spring, 0.05, 0.19, n=11)
    moulding(part, w - 0.13, foot, spring - 0.03, -0.12, 0.10, n=11)
    box(part, V3(0, foot - 0.10, 0.10), (4.3, 0.26, 0.75), "carved", 0.06, a=0.0)
    box(part, V3(0, foot - 0.34, 0.04), (3.7, 0.24, 0.45), "carved", 0.05, a=0.0)
    # glass: one sheet, cut to the arch
    top = spring + w * math.sqrt(3)
    pts = [(-w, foot), (w, foot)] + arch
    uv = lambda x, y: [0.5 + x / (2 * w) * 0.98, 1 - (y - foot) / (top - foot) * 0.99 - 0.005]
    v = np.array([[x, y, -0.34] for x, y in pts] + [[0, spring - 0.5, -0.34]])
    n = len(pts)
    part.add(v, [[i, (i + 1) % n, n] for i in range(n)], "glass", np.repeat([[0, 0, 1.0]], n + 1, 0), [uv(p[0], p[1]) for p in v], a=0.0)
    # tracery: thin mullions that stop at the rose
    for x in (-1.30, 1.30):
        box(part, V3(x, (foot + 4.88) / 2, -0.24), (0.10, 4.88 - foot, 0.16), "carved", 0.02, a=0.0)
    box(part, V3(0, 4.88, -0.24), (2 * w, 0.12, 0.18), "carved", 0.02, a=0.0)
    q = Part()
    ring = [V3(math.sin(a) * 1.41, 6.36 + math.cos(a) * 1.33, -0.24) for a in np.linspace(0, TAU, 23)]
    tube(q, ring, 0.085, 5, "carved", a=0.0, cap=False)
    part.merge(q)
    for s in (-1, 1):
        lathe(part, [(0.20, 0.9), (0.15, 1.15), (0.14, 4.9), (0.21, 5.2), (0.24, 5.35)], 10, "carved", c=V3(s * 2.12, 0, 0.12), a=0.0)
    part.shade(28, 1.5, mats=("carved", "brick"))
    return part


@model("pillar")
def pillar():
    """A bundle of columns, 10 tall, about 1.9 wide at the foot."""
    part = Part()
    for y, h, R in [(0.20, 0.44, 1.02), (0.55, 0.30, 0.88)]:
        lathe(part, [(R, y - h / 2), (R, y + h / 2 - 0.07), (R - 0.07, y + h / 2), (0.3, y + h / 2)], 8, "carved", turn=TAU / 16, angle=25, a=0.0)
    lathe(part, [(0.52, 0.6), (0.50, 1.0), (0.48, 8.4), (0.55, 8.7)], 16, "carved", a=0.0)
    for i in range(8):
        a = TAU * i / 8
        R = 0.50 if i % 2 == 0 else 0.46
        q = 0.175 if i % 2 == 0 else 0.11
        c = V3(math.sin(a) * R, 0, math.cos(a) * R)
        lathe(part, [(q * 1.7, 0.68), (q * 1.7, 0.82), (q * 1.15, 0.95), (q, 1.05), (q, 4.72), (q * 1.45, 4.80), (q * 1.45, 4.95), (q, 5.03), (q, 8.25), (q * 1.4, 8.36), (q * 1.1, 8.50)], 8, "carved", c=c, a=0.0, angle=50)
    # capital: a flaring bell with curled leaves
    lathe(part, [(0.62, 8.40), (0.66, 8.60), (0.80, 9.00), (1.06, 9.36)], 16, "carved", a=0.0)
    for ring, (y, R, n, s) in enumerate([(8.55, 0.70, 8, 1.0), (8.90, 0.80, 8, 1.1)]):
        for i in range(n):
            a = TAU * (i + 0.5 * ring) / n
            M = rot_y(a)
            p = [M @ V3(0, y, R - 0.06), M @ V3(0, y + 0.28 * s, R + 0.06), M @ V3(0, y + 0.44 * s, R + 0.22), M @ V3(0, y + 0.36 * s, R + 0.34)]
            tube(part, smooth_path(p, 6), np.array([0.15, 0.17, 0.15, 0.12, 0.10, 0.09]) * s, 5, "carved", a=0.0)
    for y, h, R in [(9.48, 0.24, 1.16), (9.80, 0.40, 1.04)]:
        lathe(part, [(R - 0.08, y - h / 2), (R, y - h / 2 + 0.08), (R, y + h / 2 - 0.05), (R - 0.05, y + h / 2), (0.001, y + h / 2)], 8, "carved", turn=TAU / 16, angle=25, a=0.0)
    part.shade(24, 1.0)
    return part


@model("banner")
def banner():
    """Hangs from a pole; origin at the lower end of the cloth, top at y = 4.6, cloth 2.1 wide."""
    part = Part()
    rows, cols = 17, 9
    v, uv, sw = [], [], []
    for i in range(rows):
        t = i / (rows - 1)
        for j in range(cols):
            u = j / (cols - 1)
            v.append([(u - 0.5) * 2.1 * (1 - 0.03 * math.sin(t * 3)), 4.35 - 4.2 * t, 0.07 * math.sin(u * 13 + 1) * (0.3 + 0.7 * t)])
            uv.append([u, t])
            sw.append(t)
    v = np.array(v)
    f = grid_faces(rows, cols)
    dz = 0.07 * 13 / 2.1 * np.cos(np.array(uv)[:, 0] * 13 + 1) * (0.3 + 0.7 * np.array(uv)[:, 1])
    part.add(v, f, "banner", nrm(np.stack([-dz, dz * 0, dz * 0 + 1], 1)), uv, a=1.0, sway=np.array(sw).reshape(-1, 1), ao=0.75 + 0.25 * np.sin(np.array(uv)[:, 0] * 13 + 1).reshape(-1, 1))
    tube(part, [V3(-1.35, 4.42, 0), V3(1.35, 4.42, 0)], 0.075, 8, "wood", 1, 1, (0.5, 0.36, 0.3), a=0.0, cap=False)
    for s in (-1, 1):
        lathe(part, [(0.075, 0), (0.13, 0.04), (0.10, 0.10), (0.15, 0.20), (0.10, 0.33), (0.001, 0.42)], 8, "gold", c=V3(s * 1.33, 4.42, 0), M=rot_z(-s * math.pi / 2), a=0.0)
        tube(part, [V3(s * 0.95, 4.46, 0), V3(s * 0.5, 4.98, -0.03), V3(0, 5.25, -0.05)], 0.028, 5, "gold", a=0.0, cap=False)
    for i in range(6):
        x = lerp(-0.92, 0.92, i / 5)
        tube(part, [V3(x + 0.0, 4.42 + math.cos(a) * 0.115, math.sin(a) * 0.115) for a in np.linspace(0, TAU, 8)], 0.045, 4, "cloth", 1, 1, lin(196, 30, 34), a=0.0, cap=False)
    ball(part, V3(0, 5.27, -0.05), 0.07, "iron", 1, a=0.0)
    return part


@model("chain")
def chain():
    """Sixteen links; the lowest is at the origin, the top at y = 4."""
    part = Part()
    for i in range(16):
        c = V3(0, 0.15 + i * 0.247, 0)
        M = rot_y((i % 2) * TAU / 4 + 0.2)
        p = [M @ V3(math.sin(a) * 0.085, math.cos(a) * 0.105 + 0.062 * np.sign(math.cos(a)), 0) + c for a in np.linspace(0.0001, TAU + 0.0001, 11)]
        tube(part, p, 0.032, 5, "iron", 1, 1, a=0.0, cap=False)
    part.shade(12, 0.2)
    return part


@model("brazier")
def brazier():
    """An iron fire bowl on three claw feet, coals glowing at y = 1.25."""
    r = np.random.default_rng(92)
    part = Part()
    lathe(part, [(0.10, 0.80), (0.26, 0.84), (0.44, 0.98), (0.53, 1.18), (0.56, 1.30), (0.61, 1.31), (0.61, 1.38), (0.52, 1.38), (0.47, 1.18), (0.001, 1.10)], 16, "iron", a=0.0, angle=40)
    for i in range(12):
        a = TAU * i / 12
        ball(part, V3(math.sin(a) * 0.61, 1.345, math.cos(a) * 0.61), 0.036, "gold", 1, a=0.0)
    for i in range(3):
        a = TAU * i / 3 + 0.3
        d = V3(math.sin(a), 0, math.cos(a))
        leg = smooth_path([d * 0.30 + UP * 0.92, d * 0.46 + UP * 0.72, d * 0.24 + UP * 0.38, d * 0.42 + UP * 0.08, d * 0.60 + UP * 0.05], 10)
        tube(part, leg, np.array([0.045, 0.05, 0.05, 0.045, 0.04, 0.04, 0.045, 0.055, 0.06, 0.045]), 7, "iron", 1, 1, a=0.0)
        for s in (-1, 0, 1):
            e = d * 0.60 + np.cross(UP, d) * s * 0.06
            ball(part, e + UP * 0.045, (0.04, 0.045, 0.04), "iron", 1, a=0.0)
    tube(part, [V3(math.sin(a) * 0.27, 0.40, math.cos(a) * 0.27) for a in np.linspace(0, TAU, 13)], 0.028, 5, "iron", a=0.0, cap=False)
    # coals
    v = [[0, 1.52, 0]]
    for k in range(1, 4):
        for j in range(12):
            a = TAU * j / 12
            v.append([math.sin(a) * 0.17 * k, 1.50 - 0.021 * k * k + r.uniform(-0.04, 0.05), math.cos(a) * 0.17 * k])
    f = [[0, 1 + j, 1 + (j + 1) % 12] for j in range(12)]
    for k in range(2):
        for j in range(12):
            a, b = 1 + k * 12 + j, 1 + k * 12 + (j + 1) % 12
            f += [[a, a + 12, b], [b, a + 12, b + 12]]
    v = np.array(v)
    part.add(v, f, "ember", None, v[:, [0, 2]], a=0.0, angle=30)
    part.shade(24, 0.6, mats=("iron", "gold"))
    return part


@model("gargoyle")
def gargoyle():
    """A stone bear with bat wings crouching on its block, 1.9 tall."""
    part = Part()
    sh = [ell((0, 0.92, -0.10), (0.36, 0.42, 0.36)), ell((0, 0.70, -0.06), (0.40, 0.30, 0.38)), ell((0, 1.38, 0.14), (0.31, 0.27, 0.28)), ell((0, 1.30, 0.40), (0.155, 0.125, 0.15)),
          ell((0, 1.36, 0.53), (0.055, 0.045, 0.04)), ell((-0.23, 1.63, 0.06), (0.10, 0.12, 0.06)), ell((0.23, 1.63, 0.06), (0.10, 0.12, 0.06)),
          ell((0.13, 1.47, 0.36), (0.10, 0.035, 0.05), rot_z(-0.45)), ell((-0.13, 1.47, 0.36), (0.10, 0.035, 0.05), rot_z(0.45))]
    for s in (-1, 1):
        sh += limb((s * 0.33, 1.05, 0.02), (s * 0.40, 0.80, 0.28), 0.15, 0.12) + limb((s * 0.40, 0.80, 0.28), (s * 0.20, 0.52, 0.42), 0.12, 0.10)
        sh += [ell((s * 0.20, 0.50, 0.46), (0.12, 0.08, 0.13)), ell((s * 0.36, 0.60, 0.05), (0.18, 0.21, 0.30)), ell((s * 0.38, 0.46, 0.34), (0.13, 0.08, 0.17))]
        sh += [ell((s * (0.15 + 0.05 * k), 0.47, 0.57), (0.022, 0.03, 0.05), sub=2) for k in range(3)]
    v, f = blob_mesh(sh, 0.032, 1500, 2)
    part.add(v, f, "carved", angle=70, uv=v[:, :2], a=0.0)
    for s in (-1, 1):                                       # wings: three fingers and a skin between them
        root = V3(s * 0.22, 1.10, -0.32)
        wr = V3(s * 0.62, 1.72, -0.46)
        tube(part, bezier([root, V3(s * 0.40, 1.60, -0.55), wr], 5), [0.075, 0.07, 0.06, 0.055, 0.05], 6, "carved", a=0.0)
        tips = [V3(s * 1.22, 1.62, -0.50), V3(s * 1.12, 1.10, -0.52), V3(s * 0.78, 0.78, -0.50), V3(s * 0.30, 0.72, -0.38)]
        for q in tips[:3]:
            tube(part, bezier([wr, lerp(wr, q, 0.5) + V3(s * 0.06, 0.06, 0.05), q], 5), [0.045, 0.04, 0.034, 0.028, 0.014], 5, "carved", a=0.0)
        prev = tips[0]
        for q in tips[1:]:
            m = lerp(prev, q, 0.5) * 0.80 + wr * 0.20
            tri = np.array([wr, prev, lerp(prev, m, 0.6), m, lerp(m, q, 0.4), q])
            fan = np.array([[0, i, i + 1] for i in range(1, 5)])
            part.add(np.vstack([tri, tri - [0, 0, 0.03]]), np.vstack([fan, fan[:, ::-1] + 6]) if s < 0 else np.vstack([fan[:, ::-1], fan + 6]), "carved", None, np.vstack([tri[:, :2]] * 2), a=0.0)
            prev = q
        tri = np.array([wr, tips[3], root])
        part.add(np.vstack([tri, tri - [0, 0, 0.03]]), [[0, 1, 2], [5, 4, 3], [2, 1, 0], [3, 4, 5]], "carved", None, np.vstack([tri[:, :2]] * 2), a=0.0, angle=5)
        ball(part, V3(s * 0.115, 1.405, 0.385), (0.034, 0.026, 0.02), "ember", 1, a=0.0)
    box(part, V3(0, 0.33, 0.06), (1.10, 0.18, 1.20), "carved", 0.04, a=0.0)
    box(part, V3(0, 0.13, 0.06), (0.94, 0.28, 1.04), "carved", 0.05, a=0.0)
    part.shade(32, 0.7, mats=("carved",))
    return part


# ------------------------------------------------------------------ building everything

def build(name):
    fn = MODELS[name]
    return fn(name) if fn.__code__.co_argcount else fn()


def main():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    pick = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = [n for n in MODELS if not pick or any(n.startswith(q) for q in pick)]
    total = 0
    for n in names:
        t0 = time.time()
        part = build(n)
        ob = make_object(n, part)
        if n == "windmill_sails":
            ob.location = (HUB[0], -HUB[2], HUB[1])
        total += part.tris()
        v = part.data()[0]
        print("%-18s %5d tris  %.1f x %.1f x %.1f  %.1f s" % (n, part.tris(), *np.ptp(v, 0), time.time() - t0), flush=True)
    out = os.path.join(HERE, "..", "models", "nature_test.glb" if pick else "nature.glb")
    export(os.path.abspath(out))
    print("wrote", os.path.basename(out), total, "triangles")


if __name__ == "__main__":
    main()
