"""Small modelling kit for the baddies: every shape is made from code.

Everything is written in GAME axes (x right, y up, z toward the camera / the face side) and in
game units (1 = one tile). The kit turns it into Blender axes when the objects are made, and the
glTF exporter turns it back.

A `M` is a loose bag of triangles/quads with a material name per face. A `Kind` is one baddie:
named rigid parts with a pivot each. Vertex colours carry what the shaders need:
    R = how sharp and exposed this edge is (paint wears off there)
    G = baked ambient occlusion (dirt gathers there)
    B = free mask, set with .mask()
"""
import math
import random

import bpy
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon


# ------------------------------------------------------------------ mesh bag

class M:
    def __init__(self, v, f, uv=None, mat="steel"):
        self.v = np.array(v, float).reshape(-1, 3)
        self.f = [tuple(int(i) for i in q) for q in f]
        self.uv = np.zeros((len(self.v), 2)) if uv is None else np.array(uv, float).reshape(-1, 2)
        self.b = np.zeros(len(self.v))
        self.m = [mat] * len(self.f)

    def copy(self):
        n = M(self.v.copy(), self.f, self.uv.copy())
        n.b = self.b.copy()
        n.m = list(self.m)
        return n

    def __add__(self, o):
        if o == 0:
            return self
        n = M(np.vstack([self.v, o.v]), self.f + [tuple(i + len(self.v) for i in q) for q in o.f],
              np.vstack([self.uv, o.uv]))
        n.b = np.concatenate([self.b, o.b])
        n.m = self.m + o.m
        return n

    __radd__ = __add__

    def mat(self, name):
        self.m = [name] * len(self.f)
        return self

    def mat_where(self, name, fn):
        """fn(centre xyz) -> bool"""
        for i, q in enumerate(self.f):
            if fn(self.v[list(q)].mean(axis=0)):
                self.m[i] = name
        return self

    def mask(self, value=1.0, fn=None):
        if fn is None:
            self.b[:] = value
        else:
            self.b = np.array([fn(p) for p in self.v], float)
        return self

    def move(self, x=0.0, y=0.0, z=0.0):
        self.v = self.v + np.array([x, y, z])
        return self

    def flip(self):
        self.f = [q[::-1] for q in self.f]
        return self

    def scale(self, x, y=None, z=None):
        if y is None:
            y = z = x
        self.v = self.v * np.array([x, y, z])
        if x * y * z < 0:
            self.flip()
        return self

    def _rot(self, a, b, deg):
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        va, vb = self.v[:, a].copy(), self.v[:, b].copy()
        self.v[:, a] = va * c - vb * s
        self.v[:, b] = va * s + vb * c
        return self

    def rx(self, d):
        return self._rot(1, 2, d)

    def ry(self, d):
        return self._rot(2, 0, d)

    def rz(self, d):
        return self._rot(0, 1, d)

    def mx(self):
        """A copy mirrored left to right."""
        return self.copy().scale(-1, 1, 1)

    def both(self):
        return self + self.mx()

    def warp(self, fn):
        """fn(x, y, z arrays) -> x, y, z arrays"""
        x, y, z = fn(self.v[:, 0].copy(), self.v[:, 1].copy(), self.v[:, 2].copy())
        self.v = np.stack([x, y, z], axis=1)
        return self

    def orient(self):
        """Make a closed shape face outward."""
        vol = 0.0
        for q in self.f:
            for i in range(1, len(q) - 1):
                vol += np.dot(self.v[q[0]], np.cross(self.v[q[i]], self.v[q[i + 1]]))
        return self.flip() if vol < 0 else self

    def face_to(self, d):
        """Make an open shape face roughly toward direction d."""
        s = 0.0
        for q in self.f:
            n = np.cross(self.v[q[1]] - self.v[q[0]], self.v[q[2]] - self.v[q[0]])
            s += np.dot(n, d)
        return self.flip() if s < 0 else self

    def stick(self, pos, normal, roll=0.0):
        """Aim the shape's +Z along `normal` and put its origin at `pos`."""
        if roll:
            self.rz(roll)
        n = np.array(normal, float)
        n /= np.linalg.norm(n)
        up = np.array([0, 1.0, 0]) if abs(n[1]) < 0.95 else np.array([0, 0, -1.0])
        x = np.cross(up, n)
        x /= np.linalg.norm(x)
        y = np.cross(n, x)
        self.v = self.v @ np.stack([x, y, n]) + np.array(pos, float)
        return self


# ------------------------------------------------------------------ 2D helpers

def fillet(pts, n=3, closed=False):
    """Round the corners of a polyline. A point is (x, y) or (x, y, radius)."""
    out = []
    k = len(pts)
    for i, p in enumerate(pts):
        r = p[2] if len(p) > 2 else 0.0
        if r <= 0 or (not closed and i in (0, k - 1)):
            out.append((p[0], p[1]))
            continue
        c = np.array(p[:2], float)
        a = np.array(pts[i - 1][:2], float) - c
        b = np.array(pts[(i + 1) % k][:2], float) - c
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        a, b = a / la, b / lb
        ang = math.acos(max(-1, min(1, float(np.dot(a, b)))))
        if ang > math.pi - 0.02:
            out.append((p[0], p[1]))
            continue
        t = min(r / math.tan(ang / 2), la * 0.499, lb * 0.499)
        r = t * math.tan(ang / 2)
        mid = (a + b) / np.linalg.norm(a + b)
        cen = c + mid * (r / math.sin(ang / 2))
        s, e = c + a * t - cen, c + b * t - cen
        a0 = math.atan2(s[1], s[0])
        d = math.atan2(e[1], e[0]) - a0
        while d > math.pi:
            d -= 2 * math.pi
        while d < -math.pi:
            d += 2 * math.pi
        for j in range(n + 1):
            q = a0 + d * j / n
            out.append((cen[0] + math.cos(q) * r, cen[1] + math.sin(q) * r))
    return out


def dome(r, y0, h, e=2.4, n=9, r1=0.0):
    """Profile points of a dome from (r, y0) to the top (r1, y0 + h). e = squareness."""
    out = []
    for i in range(n + 1):
        a = math.pi / 2 * i / n
        out.append((r1 + (r - r1) * max(math.cos(a), 0.0) ** (2 / e) if i < n else r1,
                    y0 + h * math.sin(a) ** (2 / e)))
    return out


def spline(pts, n=24, closed=False):
    """Smooth curve through the points (Catmull-Rom)."""
    p = np.array(pts, float)
    k = len(p)
    out = []
    segs = k if closed else k - 1
    for i in range(n + (0 if closed else 1)):
        t = i / n * segs
        j = min(int(t), segs - 1)
        t -= j
        if closed:
            a, b, c, d = p[(j - 1) % k], p[j % k], p[(j + 1) % k], p[(j + 2) % k]
        else:
            a, b, c, d = p[max(j - 1, 0)], p[j], p[j + 1], p[min(j + 2, k - 1)]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


# ------------------------------------------------------------------ shapes

def _se(theta, sx, sz, e):
    c, s = math.cos(theta), math.sin(theta)
    r = 1.0 / ((abs(c) / sx) ** e + (abs(s) / sz) ** e) ** (1 / e)
    return c * r, s * r


def turn(profile, seg=32, e=2.0, sx=1.0, sz=1.0, n=3, uv=False, phase=0.0, e_top=None):
    """Spin a (radius, y[, fillet]) profile round the y axis. e > 2 makes the round section
    squarish; e_top blends to another squareness at the top."""
    p = fillet(profile, n)
    y0, y1 = p[0][1], p[-1][1]
    v, f, t, rows = [], [], [], []
    cols = seg + 1 if uv else seg
    length = [0.0]
    for i in range(1, len(p)):
        length.append(length[-1] + math.hypot(p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1]))
    for i, (r, y) in enumerate(p):
        ee = e if e_top is None else e + (e_top - e) * max(0, min(1, (y - y0) / ((y1 - y0) or 1)))
        if abs(r) < 1e-5 and not uv:
            rows.append([len(v)])
            v.append((0, y, 0))
            t.append((0.5, length[i] / length[-1]))
            continue
        row = []
        for j in range(cols):
            x, z = _se(2 * math.pi * j / seg + phase, sx, sz, ee)
            row.append(len(v))
            v.append((x * r, y, z * r))
            t.append((j / seg, length[i] / length[-1]))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for j in range(seg):
            j2 = (j + 1) % cols if not uv else j + 1
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                f.append((a[0], b[j], b[j2]))
            elif len(b) == 1:
                f.append((a[j], b[0], a[j2]))
            else:
                f.append((a[j], b[j], b[j2], a[j2]))
    return M(v, f, t)


def ball(r=1.0, seg=24, rings=12, e=2.0, ry=None, rz=None, ev=None):
    """Ball / rounded blob. e = squareness round the waist, ev = squareness from the side."""
    ry = r if ry is None else ry
    rz = r if rz is None else rz
    ev = e if ev is None else ev
    p = []
    for i in range(rings + 1):
        a = math.pi * i / rings
        s, c = math.sin(a), -math.cos(a)
        p.append((s ** (2 / ev) if 0 < i < rings else 0.0, math.copysign(abs(c) ** (2 / ev), c)))
    return turn(p, seg, e).scale(r, ry, rz)


def box(w, h, d, b=0.02, s=1, n=1):
    """Box with truly round edges of radius b. s = smoothness, n = extra cuts in the flats."""
    b = min(b, w * 0.499, h * 0.499, d * 0.499)
    half = np.array([w, h, d]) / 2

    def ticks(hh):
        t = [-hh + b - b * math.tan(math.pi / 4 * (1 - i / s)) for i in range(s)]
        flat = [-(hh - b) + 2 * (hh - b) * i / n for i in range(n + 1)]
        return t + flat + [-q for q in t[::-1]]

    v, f = [], []
    index = {}

    def vert(p):
        key = tuple(np.round(p, 7))
        if key not in index:
            inner = np.clip(p, -(half - b), half - b)
            dd = p - inner
            ln = np.linalg.norm(dd)
            index[key] = len(v)
            v.append(inner + dd / ln * b if ln > 1e-9 else p)
        return index[key]

    for ax in range(3):
        a1, a2 = (ax + 1) % 3, (ax + 2) % 3
        t1, t2 = ticks(half[a1]), ticks(half[a2])
        for side in (-1, 1):
            for i in range(len(t1) - 1):
                for j in range(len(t2) - 1):
                    q = []
                    for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        p = np.zeros(3)
                        p[ax] = side * half[ax]
                        p[a1], p[a2] = t1[i + di], t2[j + dj]
                        q.append(vert(p))
                    if side < 0:
                        q = q[::-1]
                    if len(set(q)) > 2:
                        f.append(q)
    return M(v, f)


def tube(path, r, seg=8, closed=False, cap=True, flat=1.0, up=None):
    """A pipe along a path. r is a number or one per point; flat squeezes the section."""
    p = np.array(path, float)
    k = len(p)
    rr = np.full(k, r, float) if np.isscalar(r) else np.array(r, float)
    tan = np.zeros_like(p)
    for i in range(k):
        a = p[(i - 1) % k] if closed or i > 0 else p[i]
        b = p[(i + 1) % k] if closed or i < k - 1 else p[i]
        tan[i] = (b - a) / (np.linalg.norm(b - a) + 1e-12)
    ref = np.array(up, float) if up is not None else (np.array([0, 0, 1.0]) if abs(tan[0][2]) < 0.9 else np.array([0, 1.0, 0]))
    v, f = [], []
    for i in range(k):
        x = np.cross(ref, tan[i])
        x /= np.linalg.norm(x) + 1e-12
        y = np.cross(tan[i], x)
        if up is None:
            ref = y
        for j in range(seg):
            a = 2 * math.pi * j / seg
            v.append(p[i] + x * math.cos(a) * rr[i] + y * math.sin(a) * rr[i] * flat)
    for i in range(k if closed else k - 1):
        i2 = (i + 1) % k
        for j in range(seg):
            j2 = (j + 1) % seg
            f.append((i * seg + j, i * seg + j2, i2 * seg + j2, i2 * seg + j))
    if cap and not closed:
        for i, sgn in ((0, -1), (k - 1, 1)):
            c = len(v)
            v.append(p[i] + tan[i] * sgn * rr[i] * 0.5)
            for j in range(seg):
                q = (i * seg + j, i * seg + (j + 1) % seg, c)
                f.append(q if sgn > 0 else q[::-1])
    m = M(v, f)
    return m.orient()


def torus(R, r, seg=24, rs=8, sy=1.0):
    """Ring lying in the XY plane (hole along z)."""
    path = [(math.cos(2 * math.pi * i / seg) * R, math.sin(2 * math.pi * i / seg) * R * sy, 0) for i in range(seg)]
    return tube(path, r, rs, closed=True, up=(0, 0, 1))


def rod(a, b, r, seg=10, bevel=0.3, r2=None):
    """Cylinder from a to b with softened ends."""
    a, b = np.array(a, float), np.array(b, float)
    ln = np.linalg.norm(b - a)
    r2 = r if r2 is None else r2
    c = min(r, r2) * bevel
    m = turn([(0, 0), (r, 0, c), (r2, ln, c), (0, ln)], seg, n=2 if r > .1 else 1)
    m.rx(90)   # y -> z
    return m.stick(a, b - a)


def prism(outline, depth, bevel=0.01, s=2, inner=1.8):
    """Extrude an outline (list of x, y) along z, with rounded edges. Centred on z = 0."""
    o = np.array(outline, float)[:, :2]
    k = len(o)
    area = 0.5 * sum(o[i][0] * o[(i + 1) % k][1] - o[(i + 1) % k][0] * o[i][1] for i in range(k))
    if area < 0:
        o = o[::-1]
    nrm = np.zeros_like(o)
    for i in range(k):
        a = o[i] - o[i - 1]
        b = o[(i + 1) % k] - o[i]
        a = a / (np.linalg.norm(a) + 1e-12)
        b = b / (np.linalg.norm(b) + 1e-12)
        na, nb = np.array([a[1], -a[0]]), np.array([b[1], -b[0]])
        q = na + nb
        ln = np.linalg.norm(q)
        q = q / (ln + 1e-12)
        nrm[i] = q / max(0.45, float(np.dot(q, na)))
    bevel = min(bevel, depth * 0.499)
    loops = []
    for i in range(s + 1):
        a = math.pi / 2 * i / s
        loops.append((bevel * (1 - math.sin(a)), depth / 2 - bevel * (1 - math.cos(a))))
    if inner:       # one more ring on the flat, so edge wear does not bleed over the whole face
        loops.insert(0, (bevel * (1 + inner), depth / 2))
    loops = loops + [(ins, -z) for ins, z in loops[::-1]]
    v, f = [], []
    for ins, z in loops:
        for i in range(k):
            q = o[i] - nrm[i] * ins
            v.append((q[0], q[1], z))
    for a in range(len(loops) - 1):
        for i in range(k):
            j = (i + 1) % k
            f.append((a * k + i, (a + 1) * k + i, (a + 1) * k + j, a * k + j))
    tri = tessellate_polygon([[Vector((v[i][0], v[i][1], 0)) for i in range(k)]])
    last = (len(loops) - 1) * k
    for t in tri:
        n = np.cross(np.array(v[t[1]]) - np.array(v[t[0]]), np.array(v[t[2]]) - np.array(v[t[0]]))
        t = tuple(t) if n[2] > 0 else tuple(t)[::-1]
        f.append(t)
        f.append(tuple(last + i for i in t[::-1]))
    return M(v, f).orient()


def rivet(r=0.02, h=0.6, seg=8):
    """Round bolt head pointing +z."""
    m = turn([(r * 1.0, -r * 0.3), (r, r * h * 0.35), (r * 0.62, r * h * 0.9), (0, r * h)], seg)
    return m.rx(90).orient()


def drill(r, h, flutes=3, turns=1.6, seg=24, rings=18, depth=0.24, tip=0.0):
    """Drill bit standing on y = 0. The mesh lines follow the flutes, so the edges stay sharp."""
    v, f = [], []
    for i in range(rings + 1):
        k = i / rings
        rad = r * (1 - k) ** 0.86 * (1 - tip) + r * tip * (1 - k)
        for j in range(seg):
            a = 2 * math.pi * j / seg
            saw = (j * flutes / seg) % 1.0
            cut = depth * (saw ** 1.5)
            rr = rad * (1 - cut)
            v.append((math.cos(a + k * turns * 2 * math.pi) * rr, k * h, math.sin(a + k * turns * 2 * math.pi) * rr))
    for i in range(rings):
        for j in range(seg):
            j2 = (j + 1) % seg
            f.append((i * seg + j, (i + 1) * seg + j, (i + 1) * seg + j2, i * seg + j2))
    m = M(v, f)
    m.b = np.array([((j * flutes / seg) % 1.0) for i in range(rings + 1) for j in range(seg)])
    c = len(m.v)
    base = M([(0, 0, 0)], [])
    m = m + base
    m.f += [(j, (j + 1) % seg, c) for j in range(seg)]
    m.m += [m.m[0]] * seg
    return m.orient()


def belt(length, height, width, seg=60, edge=0.02):
    """Tank tread: a stadium loop in the YZ plane, `width` along x, standing on y = 0.
    uv.x runs once round the loop (the shader scrolls lugs along it), uv.y runs across."""
    r = height / 2
    st = length - height
    per = 2 * st + 2 * math.pi * r
    prof = [(-0.5, 0.45), (-0.5, 0.8), (-0.44, 1.0), (0.44, 1.0), (0.5, 0.8), (0.5, 0.45)]
    v, uv, f = [], [], []
    for i in range(seg + 1):
        d = per * i / seg
        if d < st:
            c, n = np.array([0, 0, -st / 2 + d]), np.array([0, -1.0, 0])
        elif d < st + math.pi * r:
            a = (d - st) / r
            c, n = np.array([0, r, st / 2]), np.array([0, -math.cos(a), math.sin(a)])
            c = c + n * r
        elif d < 2 * st + math.pi * r:
            c, n = np.array([0, 2 * r, st / 2 - (d - st - math.pi * r)]), np.array([0, 1.0, 0])
        else:
            a = (d - 2 * st - math.pi * r) / r
            c, n = np.array([0, r, -st / 2]), np.array([0, math.cos(a), -math.sin(a)])
            c = c + n * r
        for q, k in prof:
            v.append(c + n * (k - 1.0) * edge * 3.0 + np.array([q * width, 0, 0]))
            uv.append((i / seg, q + 0.5))
    w = len(prof)
    for i in range(seg):
        for j in range(w - 1):
            f.append((i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j))
    m = M(v, f, uv).orient()
    return m


# ------------------------------------------------------------------ surfaces to stick things on

class Surf:
    """The front side of a turned shape, to lay visors, faces and bolts on."""

    def __init__(self, profile, e=2.0, sx=1.0, sz=1.0, n=3, e_top=None, dz=0.0):
        self.p = fillet(profile, n)
        self.e, self.sx, self.sz, self.e_top, self.dz = e, sx, sz, e_top, dz

    def r(self, y):
        best = 0.0
        for a, b in zip(self.p, self.p[1:]):
            lo, hi = min(a[1], b[1]), max(a[1], b[1])
            if lo <= y <= hi:
                t = 0.0 if hi - lo < 1e-9 else (y - a[1]) / (b[1] - a[1])
                best = max(best, a[0] + (b[0] - a[0]) * t)
        return best

    def z(self, x, y):
        r = self.r(y)
        e = self.e
        if self.e_top is not None:
            y0, y1 = self.p[0][1], self.p[-1][1]
            e = self.e + (self.e_top - self.e) * max(0, min(1, (y - y0) / (y1 - y0)))
        k = 1 - (abs(x) / max(r * self.sx, 1e-6)) ** e
        return (max(k, 0.0) ** (1 / e)) * r * self.sz + self.dz

    def n(self, x, y, h=0.004):
        dx = (self.z(x + h, y) - self.z(x - h, y)) / (2 * h)
        dy = (self.z(x, y + h) - self.z(x, y - h)) / (2 * h)
        q = np.array([-dx, -dy, 1.0])
        return q / np.linalg.norm(q)

    def at(self, x, y, off=0.0):
        return np.array([x, y, self.z(x, y)]) + self.n(x, y) * off

    def side(self, theta, y, off=0.0):
        """Point and normal anywhere round the shape. theta in degrees, 0 = front, 90 = right."""
        a = math.radians(90 - theta)
        r = self.r(y)
        x, z = _se(a, self.sx, self.sz, self.e)
        n = np.array([math.copysign(abs(x / self.sx) ** (self.e - 1) / self.sx, x), 0,
                      math.copysign(abs(z / self.sz) ** (self.e - 1) / self.sz, z)])
        n /= np.linalg.norm(n)
        return np.array([x * r, y, z * r + self.dz]) + n * off, n


def patch(s, cx, cy, w, h, off=0.0, nu=12, nv=6, k=5.0, skirt=0.03):
    """Rounded panel lying on a surface, with planar uv 0..1 (v up)."""
    v, uv, f = [], [], []

    def pt(a, b):
        m = max(abs(a), abs(b))
        q = 0.0 if m < 1e-9 else m / (abs(a) ** k + abs(b) ** k) ** (1 / k)
        return cx + a * q * w / 2, cy + b * q * h / 2

    for j in range(nv + 1):
        for i in range(nu + 1):
            x, y = pt(i / nu * 2 - 1, j / nv * 2 - 1)
            v.append(s.at(x, y, off))
            uv.append(((x - cx) / w + 0.5, (y - cy) / h + 0.5))
    for j in range(nv):
        for i in range(nu):
            a = j * (nu + 1) + i
            f.append((a, a + 1, a + nu + 2, a + nu + 1))
    ring = patch_ring(nu, nv)
    if skirt:
        base = len(v)
        for i in ring:
            q = v[i]
            v.append(q - s.n(q[0], q[1]) * skirt)
            uv.append(uv[i])
        for a in range(len(ring)):
            b = (a + 1) % len(ring)
            f.append((ring[a], base + a, base + b, ring[b]))
    m = M(v, f, uv)
    m.f = m.f
    return m


def patch_ring(nu, nv):
    w = nu + 1
    return [i for i in range(nu)] + [j * w + nu for j in range(nv)] + \
        [nv * w + i for i in range(nu, 0, -1)] + [j * w for j in range(nv, 0, -1)]


def frame(s, cx, cy, w, h, r=0.015, off=0.0, k=5.0, n=40, seg=6, flat=1.0):
    """Round bezel that follows the edge of a patch."""
    path = []
    for i in range(n):
        a = 2 * math.pi * i / n
        c, q = math.cos(a), math.sin(a)
        # walk the superellipse evenly enough
        rr = 1.0 / (abs(c) ** k + abs(q) ** k) ** (1 / k)
        path.append(s.at(cx + c * rr * w / 2, cy + q * rr * h / 2, off))
    return tube(path, r, seg, closed=True, up=(0, 0, 1), flat=flat)


def strip(s, x0, x1, top, bot, off=0.0, nx=12, ny=3, skirt=0.02):
    """Panel between two curves top(x) and bot(x) on a surface (mouths, slits)."""
    v, uv, f = [], [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            x = x0 + (x1 - x0) * i / nx
            y = bot(x) + (top(x) - bot(x)) * j / ny
            v.append(s.at(x, y, off))
            uv.append((i / nx, j / ny))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            f.append((a, a + 1, a + nx + 2, a + nx + 1))
    ring = patch_ring(nx, ny)
    base = len(v)
    for i in ring:
        q = v[i]
        v.append(q - s.n(q[0], q[1]) * skirt)
        uv.append(uv[i])
    for a in range(len(ring)):
        b = (a + 1) % len(ring)
        f.append((ring[a], base + a, base + b, ring[b]))
    return M(v, f, uv)


def disc(r, bulge=0.0, seg=20, rings=3):
    """Lens facing +z with planar uv."""
    v, uv, f = [(0, 0, bulge)], [(0.5, 0.5)], []
    for i in range(1, rings + 1):
        k = i / rings
        for j in range(seg):
            a = 2 * math.pi * j / seg
            v.append((math.cos(a) * r * k, math.sin(a) * r * k, bulge * math.sqrt(max(0, 1 - k * k))))
            uv.append((0.5 + math.cos(a) * k / 2, 0.5 + math.sin(a) * k / 2))
    for j in range(seg):
        f.append((0, 1 + j, 1 + (j + 1) % seg))
    for i in range(rings - 1):
        for j in range(seg):
            a, b = 1 + i * seg + j, 1 + i * seg + (j + 1) % seg
            f.append((a, a + seg, b + seg, b))
    return M(v, f, uv)


def dents(m, spots, amount=0.03, radius=0.2):
    """Push shallow dents into a shell. spots = list of points near the surface."""
    c = m.v.mean(axis=0)
    for i, p in enumerate(spots):
        p = np.array(p, float)
        d = np.linalg.norm(m.v - p, axis=1)
        k = np.exp(-(d / radius) ** 2 * 2.5)
        n = (p - c) / np.linalg.norm(p - c)
        m.v -= n[None, :] * (k * amount)[:, None]
    return m


def rough(m, amount, freq=3.0, seed=1):
    """Lumpy noise, for stone and snow."""
    rng = np.random.default_rng(seed)
    dirs = rng.normal(size=(10, 3)) * freq
    ph = rng.uniform(0, 6.28, (10, 3))
    d = np.zeros_like(m.v)
    for i in range(10):
        q = m.v @ dirs[i]
        for ax in range(3):
            d[:, ax] += np.sin(q + ph[i, ax])
    m.v = m.v + d * amount / 3.2
    return m


# ------------------------------------------------------------------ one baddie

class Kind:
    all = []

    def __init__(self, name, wear=(12.0, 45.0), ao=0.45, smooth=38.0):
        self.name, self.wear, self.ao, self.smooth = name, wear, ao, smooth
        self.parts = []
        Kind.all.append(self)

    def part(self, name, pivot, mesh, parent=None, ao=True, casts=True):
        """mesh is in the baddie's own space; pivot is the joint in that same space."""
        self.parts.append(dict(name=name, pivot=np.array(pivot, float), mesh=mesh, parent=parent, ao=ao, casts=casts))
        return self

    def tris(self):
        return sum(sum(len(q) - 2 for q in p["mesh"].f) for p in self.parts if p["mesh"] is not None)

    def build(self):
        root = bpy.data.objects.new(self.name, None)
        bpy.context.collection.objects.link(root)
        vs, fs = [], []
        for p in self.parts:
            if p["mesh"] is not None and p["casts"]:
                b = sum(len(q) for q in vs)
                vs.append(p["mesh"].v)
                fs += [tuple(i + b for i in q) for q in p["mesh"].f]
        tree = BVHTree.FromPolygons([tuple(q) for q in np.vstack(vs)], fs) if vs else None
        objs = {}
        for p in self.parts:
            objs[p["name"]] = self._object(p, tree)
        for p in self.parts:
            o = objs[p["name"]]
            par = p["parent"]
            o.parent = objs[par] if par else root
            base = next(q["pivot"] for q in self.parts if q["name"] == par) if par else np.zeros(3)
            d = p["pivot"] - base
            o.location = (d[0], -d[2], d[1])

    def _object(self, p, tree):
        name = "%s_%s" % (self.name, p["name"])
        m = p["mesh"]
        if m is None:
            o = bpy.data.objects.new(name, None)
            bpy.context.collection.objects.link(o)
            return o
        loc = m.v - p["pivot"]
        me = bpy.data.meshes.new(name)
        me.from_pydata([(q[0], -q[2], q[1]) for q in loc], [], [list(q) for q in m.f])
        names = sorted(set(m.m))
        for n in names:
            me.materials.append(material(n))
        me.polygons.foreach_set("material_index", [names.index(q) for q in m.m])
        uvl = me.uv_layers.new(name="UVMap")
        li = np.zeros(len(me.loops), int)
        me.loops.foreach_get("vertex_index", li)
        uvl.data.foreach_set("uv", (m.uv[li] * np.array([1, -1]) + np.array([0, 1])).ravel())   # the exporter flips v
        wear = self._wear(me)
        occ = self._occlusion(m, me, tree) if p["ao"] and tree else np.ones(len(m.v))
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        rgba = np.stack([wear, occ, m.b, np.ones(len(m.v))], axis=1)
        col.data.foreach_set("color", rgba.ravel())
        me.color_attributes.active_color = col
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(self.smooth))
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        mod = o.modifiers.new("wn", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        mod.weight = 60
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="wn")
        return o

    def _wear(self, me):
        bm = bmesh.new()
        bm.from_mesh(me)
        k = np.zeros(len(bm.verts))
        area = {f.index: f.calc_area() for f in bm.faces}
        for e in bm.edges:
            if len(e.link_faces) != 2:
                continue
            a = e.calc_face_angle_signed(0.0)
            if a <= 0.02:
                continue
            ln = e.calc_length() + 1e-6
            w = 0.5 * (area[e.link_faces[0].index] + area[e.link_faces[1].index]) / ln
            q = a / (w + 1e-4)
            for v in e.verts:
                k[v.index] = max(k[v.index], q)
        bm.free()
        t = np.clip((k - self.wear[0]) / (self.wear[1] - self.wear[0]), 0, 1)
        return t * t * (3 - 2 * t)

    def _occlusion(self, m, me, tree):
        rnd = random.Random(3)
        rays = []
        n = 26
        for i in range(n):
            z = 1 - (i + 0.5) / n
            a = i * 2.399963
            r = math.sqrt(1 - z * z)
            rays.append((math.cos(a) * r, math.sin(a) * r, z))
        nrm = np.zeros((len(me.vertices), 3))
        for q in m.f:
            a = np.cross(m.v[q[1]] - m.v[q[0]], m.v[q[2]] - m.v[q[0]])
            if len(q) > 3:
                a = a + np.cross(m.v[q[2]] - m.v[q[0]], m.v[q[3]] - m.v[q[0]])
            for i in q:
                nrm[i] += a
        ln = np.linalg.norm(nrm, axis=1)
        nrm = nrm / np.maximum(ln, 1e-12)[:, None]
        out = np.ones(len(m.v))
        for i in range(len(m.v)):
            nn = nrm[i]
            if ln[i] < 1e-12:
                continue
            up = np.array([0, 0, 1.0]) if abs(nn[2]) < 0.9 else np.array([1.0, 0, 0])
            x = np.cross(up, nn)
            x /= np.linalg.norm(x)
            y = np.cross(nn, x)
            o = Vector(m.v[i] + nn * 0.006)
            hit, tot = 0.0, 0.0
            for rx, ry, rz in rays:
                d = Vector(x * rx + y * ry + nn * rz)
                w = rz + 0.15
                tot += w
                loc, _, _, dist = tree.ray_cast(o, d, self.ao)
                if loc is not None:
                    hit += w * (1 - dist / self.ao * 0.7)
            out[i] = max(0.0, 1 - hit / tot)
        return out


MAT_COLORS = {}


def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_backface_culling = True
        c = MAT_COLORS.get(name, (0.6, 0.6, 0.65))
        m.diffuse_color = (*c, 1)
        m.use_nodes = True
        for nd in m.node_tree.nodes:
            if nd.type == "BSDF_PRINCIPLED":
                nd.inputs["Base Color"].default_value = (*c, 1)
    return m


def export(path):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    total = {}
    for k in Kind.all:
        k.build()
        total[k.name] = k.tris()
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_animations=False, export_skins=False, export_morph=False,
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    for k in Kind.all:
        per = " ".join("%s:%d" % (p["name"], sum(len(q) - 2 for q in p["mesh"].f)) for p in k.parts if p["mesh"] is not None)
        print("TRIS %-14s %6d   %s" % (k.name, total[k.name], per))
    return total
