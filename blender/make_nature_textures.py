"""Paints leaves, needles, bark, wood and cloth for the plants and buildings (numpy only).

python blender/make_nature_textures.py [names...]

Cut-out pictures (leaves, needles, plants) are <name>.png with alpha plus <name>_n.png.
Tiling ones (bark_*, wood, roof, cloth, skin, carved) are <name>.png plus <name>_n.png, normals are OpenGL; the
alpha of the albedo holds roughness for those.
"""
import os
import sys
import time

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

import make_terrain_textures as T
from make_terrain_textures import lerp, ramp, rgb, rng, smooth

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "textures3d", "nature")
F = np.float32


# ------------------------------------------------------------------ cut-out painting

class Canvas:
    """Painted at double size: colour, coverage and height."""
    def __init__(self, w, h):
        self.w, self.h = w * 2, h * 2
        self.rgb = np.zeros((self.h, self.w, 3), F)
        self.a = np.zeros((self.h, self.w), F)
        self.z = np.zeros((self.h, self.w), F)

    def window(self, cx, cy, ext):
        x0, x1 = max(0, int(cx - ext)), min(self.w, int(cx + ext) + 1)
        y0, y1 = max(0, int(cy - ext)), min(self.h, int(cy + ext) + 1)
        if x1 <= x0 or y1 <= y0:
            return None
        x, y = np.meshgrid(np.arange(x0, x1) + 0.5 - cx, np.arange(y0, y1) + 0.5 - cy)
        return (slice(y0, y1), slice(x0, x1)), x.astype(F), y.astype(F)

    def put(self, sl, mask, col, z, shadow=0.0, spread=7.0):
        """Lay a painted patch on top; it casts a soft shadow on what is already there."""
        if shadow > 0:
            s = gaussian_filter(mask.astype(F), spread) * shadow
            self.rgb[sl] *= (1 - np.clip(s, 0, 0.8))[..., None]
        m = mask[..., None]
        self.rgb[sl] = np.where(m, col, self.rgb[sl])
        self.z[sl] = np.where(mask, z, self.z[sl])
        self.a[sl] = np.maximum(self.a[sl], mask)

    def leaf(self, bx, by, ang, length, shape, cols, r, z=0.0, bend=0.0, shadow=0.45, veins=7, cup=1.0, squeeze=1.0, gloss=0.0):
        """One leaf from its stalk at (bx, by) towards ang. shape(s) = half width for s 0..1."""
        cx, cy = bx + np.cos(ang) * length * 0.5, by + np.sin(ang) * length * 0.5
        got = self.window(cx, cy, length * 0.75 + 4)
        if got is None:
            return
        sl, x, y = got
        x, y = x + cx - bx, y + cy - by
        s = (x * np.cos(ang) + y * np.sin(ang)) / length
        t = (-x * np.sin(ang) + y * np.cos(ang)) / length / squeeze
        t = t - bend * s * s
        sc = np.clip(s, 0, 1)
        w = shape(sc)
        mask = (np.abs(t) < w) & (s > 0) & (s < 1)
        if not mask.any():
            return
        q = np.clip(np.abs(t) / np.maximum(w, 1e-4), 0, 1.5)
        root, mid, tip = cols
        c = np.where((sc < 0.5)[..., None], root + (mid - root) * (sc * 2)[..., None], mid + (tip - mid) * (sc * 2 - 1)[..., None])
        rib = np.exp(-(t * length / (1.6 + 2.2 * (1 - sc))) ** 2)
        # side veins run forward from the midrib
        ph = (sc - np.abs(t) * 1.15) * veins
        vein = np.exp(-((ph - np.round(ph)) / 0.085) ** 2) * (1 - q ** 3) * (q > 0.05)
        half = np.sign(t) * r.choice([-1, 1]) * 0.07
        c = c * (0.94 + half + 0.10 * np.cos(ph * 6.283) * (1 - q) - 0.20 * q ** 4)[..., None]
        c = c + (np.minimum(c * 0.55, 0.3) + 0.03) * (0.62 * rib + 0.34 * vein)[..., None]
        c = c * (1 + gloss * np.exp(-((q - 0.45) / 0.2) ** 2) * (sc > 0.12))[..., None]
        zz = z + cup * length * (0.10 * q + 0.05 * np.sin(sc * 3.14)) - 1.2 * vein - 1.6 * rib + 0.7 * np.cos(ph * 6.283) * (1 - q)
        self.put(sl, mask, np.clip(c, 0, 1), zz.astype(F), shadow)

    def twig(self, pts, w0, w1, col, z=0.0, shadow=0.2):
        """A round stick along a list of points."""
        pts = np.asarray(pts, float)
        n = len(pts)
        for i in range(n - 1):
            a, b = pts[i], pts[i + 1]
            wa, wb = lerp(w0, w1, i / (n - 1)), lerp(w0, w1, (i + 1) / (n - 1))
            c = (a + b) / 2
            L = np.linalg.norm(b - a)
            got = self.window(c[0], c[1], L / 2 + wa + 3)
            if got is None:
                continue
            sl, x, y = got
            d = (b - a) / (L + 1e-6)
            px, py = x + c[0] - a[0], y + c[1] - a[1]
            s = np.clip((px * d[0] + py * d[1]) / (L + 1e-6), 0, 1)
            ex, ey = px - d[0] * s * L, py - d[1] * s * L
            w = wa + (wb - wa) * s
            q = np.hypot(ex, ey) / w
            side = (ex * -d[1] + ey * d[0]) / w
            m = q < 1
            self.put(sl, m, np.clip(col * (0.95 - 0.3 * side - 0.15 * q ** 2)[..., None], 0, 1), z + w * np.sqrt(np.clip(1 - q * q, 0, 1)), shadow, 3.0)

    def needles(self, p0, p1, half, col0, col1, z0, z1, seed):
        """Thousands of thin blades at once."""
        n = len(p0)
        big = max(self.w, self.h)
        buf = {"rgb": np.zeros((big, big, 3), F), "z": np.full((big, big), -1e9, F), "id": np.zeros((big, big), F)}
        mid = (p0 + p1) / 2 + rng(seed).normal(0, 2.0, (n, 2))
        T.strips(buf, np.zeros(n), p0, mid, p1, half, z0, z1, col0, col1, fold=0.3, rib=0.25, tipw=0.12, belly=0.1)
        m = buf["z"][:self.h, :self.w] > -1e8
        self.put((slice(0, self.h), slice(0, self.w)), m, buf["rgb"][:self.h, :self.w], buf["z"][:self.h, :self.w], 0.0)

    def finish(self, name, n_strength=1.0, tone=None):
        d = lambda a: a.reshape(self.h // 2, 2, self.w // 2, 2, *a.shape[2:]).mean((1, 3))
        cov = d(self.a)
        col = d(self.rgb * self.a[..., None]) / np.maximum(cov, 1e-3)[..., None]
        if tone is not None:
            col = np.clip(col * tone, 0, 1)
        z = d(np.where(self.a > 0, self.z, 0)) / np.maximum(cov, 1e-3)
        # bleed colour and height far past the edges so that small mip levels stay leafy
        solid = cov > 0.35
        _d, (iy, ix) = distance_transform_edt(~solid, return_indices=True)
        col = np.where(solid[..., None], col, col[iy, ix])
        far = np.clip(_d / 24.0, 0, 1)[..., None]
        mean = np.stack([gaussian_filter(np.where(solid, col[..., c], 0), 40) for c in range(3)], -1) / (gaussian_filter(solid.astype(F), 40)[..., None] + 1e-3)
        col = np.where(solid[..., None], col, lerp(col, np.clip(mean, 0, 1), far))
        z = np.where(solid, z, z[iy, ix])
        z = gaussian_filter(z, 0.7)
        gx = np.gradient(z, axis=1) * n_strength
        gy = np.gradient(z, axis=0) * n_strength
        lim = 1.4
        gx, gy = lim * np.tanh(gx / lim), lim * np.tanh(gy / lim)
        n = np.stack([-gx, gy, np.ones_like(gx)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        n = np.where((cov > 0.02)[..., None], n, [0, 0, 1])
        img = np.concatenate([col, cov[..., None]], -1)
        Image.fromarray(np.round(np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))
        Image.fromarray(np.round((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_n.png"))


# leaf outlines: half width along the leaf
def oak_shape(s):
    env = 0.27 * np.sin(np.pi * np.clip(s, 0, 1) ** 1.35) ** 0.8 * (0.5 + 0.62 * s)
    lobes = 0.74 + 0.26 * np.cos((s * 4.3 - 0.35) * 6.283)
    return np.where(s < 0.10, 0.016, env * lobes * 1.18 + 0.012) * (s < 0.995)


def birch_shape(s):
    k = np.clip((s - 0.14) / 0.86, 0, 1)
    w = 0.34 * np.sin(np.pi * k ** 0.62) ** 0.9 * (1 - 0.25 * k)
    teeth = 1 - 0.10 * np.abs(((s * 15) % 1) - 0.2)
    return np.where(s < 0.14, 0.013, w * teeth)


def round_shape(s):
    k = np.clip((s - 0.07) / 0.93, 0, 1)
    return np.where(s < 0.07, 0.016, 0.27 * np.sqrt(np.clip(np.sin(np.pi * k ** 0.85), 0, 1)))


def broad_shape(s):
    k = np.clip((s - 0.05) / 0.95, 0, 1)
    return np.where(s < 0.05, 0.02, 0.23 * np.sin(np.pi * k ** 0.75) ** 0.8)


def leaf_colours(r, base, spread):
    h, v = r.normal(0, spread), np.clip(r.normal(1.0, 0.11), 0.72, 1.28)
    c = base * v + np.array([0.11, 0.045, -0.035]) * h
    c = np.clip(c, 0.02, 1).astype(F)
    return c * 0.72, c, np.clip(c * 1.16 + np.array([0.05, 0.03, 0.0], F), 0, 1).astype(F)


def puff(cv, cx, cy, radius, shape, r, base, count, size, spread=1.0, squeeze=1.0, veins=7, gloss=0.0, wood=None, holes=0.16):
    """A round spray of leaves seen from outside the crown: outer leaves first, inner on top."""
    twigs = []
    for _k in range(9):
        a = r.random() * 6.283
        R = radius * r.uniform(0.55, 0.85)
        m = (cx + np.cos(a + 0.3) * R * 0.5, cy + np.sin(a + 0.3) * R * 0.5)
        twigs.append([(cx, cy), m, (cx + np.cos(a) * R, cy + np.sin(a) * R)])
    if wood is not None:
        for t in twigs:
            cv.twig(t, 6, 2.5, wood)
    lay = []
    for i in range(count):
        q = 1 - (i / count)                       # 1 = rim
        rr = radius * (0.10 + 0.72 * q ** 0.72) * r.uniform(0.86, 1.08)
        a = i * 2.39996 + r.normal(0, 0.35)
        lay.append((rr, a))
    for i, (rr, a) in enumerate(lay):
        lump = 1 + 0.12 * np.sin(a * 3 + 1.3) + 0.07 * np.sin(a * 7 + 4)
        if r.random() < holes and rr > radius * 0.35:
            continue
        x, y = cx + np.cos(a) * rr * lump, cy + np.sin(a) * rr * lump
        aim = a + r.normal(0, 0.55)
        L = size * r.uniform(0.78, 1.18)
        # keep the whole leaf inside the round patch
        reach = np.hypot(x + np.cos(aim) * L - cx, y + np.sin(aim) * L - cy)
        if reach > radius * 1.12:
            k = (reach - radius * 1.12)
            x, y = x - np.cos(a) * k, y - np.sin(a) * k
        depth = i / len(lay)
        c = leaf_colours(r, base * (0.70 + 0.36 * depth), spread)
        cv.leaf(x - np.cos(aim) * L * 0.25, y - np.sin(aim) * L * 0.25, aim, L, shape, c, r, z=depth * 34,
                bend=r.normal(0, 0.16), veins=veins, squeeze=squeeze * r.uniform(0.72, 1.0), gloss=gloss)


def make_leaves():
    """2 x 2: oak, a second oak spray / birch, bush."""
    cv = Canvas(1024, 1024)
    r = rng(1)
    puff(cv, 512, 512, 455, oak_shape, r, rgb(88, 134, 46), 125, 196, 0.36, veins=5, wood=rgb(86, 64, 44))
    puff(cv, 1536, 512, 450, oak_shape, r, rgb(98, 142, 48), 105, 205, 0.42, veins=5, wood=rgb(86, 64, 44), holes=0.24)
    puff(cv, 512, 1536, 450, birch_shape, r, rgb(116, 166, 62), 135, 160, 0.30, veins=7, wood=rgb(100, 72, 60), holes=0.24)
    puff(cv, 1536, 1536, 455, round_shape, r, rgb(74, 124, 50), 150, 160, 0.34, veins=6, gloss=0.12, wood=rgb(80, 66, 44), holes=0.1)
    cv.finish("leaves", 0.55)


def bough(cv, x0, r, seed, green0, green1, length=1900, snow=False):
    """A fir bough, stem at the bottom, tip at the top, twigs with needles to both sides."""
    cx = x0 + 512
    top = 2048 - 60 - length
    stem = [(cx + np.sin(i / 14 * 2.2) * 14, 2040 - i / 14 * (2040 - top)) for i in range(15)]
    P0, P1, H, Z, C = [], [], [], [], []
    sticks = [(stem, 11, 3)]
    n_tw = 14
    for i in range(n_tw):
        k = (i + 0.6) / n_tw
        for sd in (-1, 1):
            s = min(max(k + r.normal(0, 0.012) + (0.02 if sd > 0 else 0), 0.02), 0.97)
            j = s * 14
            a = np.array(stem[int(j)]) + (np.array(stem[min(int(j) + 1, 14)]) - stem[int(j)]) * (j % 1)
            env = (0.42 + 0.58 * min(1, s / 0.22)) * (1 - s) ** 0.62 + 0.05
            L = 500 * env * r.uniform(0.70, 1.08)
            ang = -np.pi / 2 + sd * (1.0 - 0.32 * s + r.normal(0, 0.09))
            pts = []
            for q in range(6):
                f = q / 5
                an = ang + sd * 0.22 * f * -1
                pts.append((a[0] + np.cos(an) * L * f, a[1] + np.sin(an) * L * f - 18 * f * f))
            sticks.append((pts, 6, 2))
    r2 = rng(seed)
    for pts, _w0, _w1 in sticks:
        pts = np.array(pts)
        seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
        tot = seg.sum()
        cnt = int(tot / 2.0)
        d = np.sort(r2.random(cnt)) * tot
        cum = np.concatenate([[0], np.cumsum(seg)])
        px = np.interp(d, cum, pts[:, 0])
        py = np.interp(d, cum, pts[:, 1])
        dirs = np.stack([np.interp(d + 1, cum, pts[:, 0]) - np.interp(d - 1, cum, pts[:, 0]), np.interp(d + 1, cum, pts[:, 1]) - np.interp(d - 1, cum, pts[:, 1])], 1)
        ang = np.arctan2(dirs[:, 1], dirs[:, 0])
        sd = r2.choice([-1, 1], cnt)
        spread = r2.uniform(0.35, 1.05, cnt)
        an = ang + sd * spread
        end = np.clip((tot - d) / 70, 0.55, 1)
        ln = r2.uniform(36, 62, cnt) * end
        P0.append(np.stack([px, py], 1))
        P1.append(np.stack([px + np.cos(an) * ln, py + np.sin(an) * ln], 1))
        H.append(r2.uniform(2.6, 4.2, cnt))
        young = np.clip(1 - (tot - d) / 90, 0, 1)          # fresh light tips
        C.append(np.stack([young, r2.random(cnt), 1 - spread], 1))
        Z.append(r2.uniform(0, 14, cnt) + (1 - spread) * 10)
    for pts, w0, w1 in sticks:
        cv.twig(pts, w0, w1, rgb(98, 70, 48), 0.0, 0.0)
    P0, P1, H, Z, C = (np.concatenate(q) for q in (P0, P1, H, Z, C))
    o = np.argsort(Z)
    P0, P1, H, Z, C = P0[o], P1[o], H[o], Z[o], C[o]
    P1[:, 0] = np.clip(P1[:, 0], x0 + 6, x0 + 1018)
    P1[:, 1] = np.clip(P1[:, 1], 6, 2042)
    lite = np.clip(0.15 + 0.4 * C[:, 0] + 0.55 * C[:, 1] * (0.4 + 0.6 * Z / 24), 0, 1)
    tip = ramp(lite, (0, green0), (0.55, green1), (1, (150, 190, 96)))
    cv.needles(P0, P1, H, tip * 0.55, tip, Z, Z + 4, seed + 5)
    if snow:                                  # snow lies along the twigs in soft, broken ribbons
        yy, xx = np.mgrid[0:2048:2, 0:1024:2].astype(F)
        field = np.zeros((1024, 512), F)
        for pts, w0, _w1 in sticks:
            pts = np.array(pts)
            for q in range(len(pts) - 1):
                a, b = pts[q] - [x0, 0], pts[q + 1] - [x0, 0]
                d = b - a
                L2 = (d * d).sum() + 1e-6
                f = np.clip(((xx - a[0]) * d[0] + (yy - a[1]) * d[1]) / L2, 0, 1)
                dist = np.hypot(xx - a[0] - d[0] * f, yy - a[1] - d[1] * f)
                along = (q + f) / (len(pts) - 1)
                wide = 42 if w0 > 8 else 36
                field = np.maximum(field, 1 - dist / (wide * (1.0 - 0.35 * along)))
        nz = T.fbm(seed + 40, 1.5, 5, 60)[:, :512]
        lump = T.fbm(seed + 41, 1.6, 10, 60)[:, :512]
        fld = np.where(field > 0, np.clip(np.minimum(field + (nz - 0.70) * 1.6, field * 3), -1, 1), -1)
        up = lambda q: np.repeat(np.repeat(q, 2, 0), 2, 1)
        fld = gaussian_filter(up(fld), 2.0)
        dome = np.sqrt(np.clip(fld / 0.7, 0, 1))
        lit = np.clip(0.2 + 0.62 * dome + 0.4 * (up(lump) - 0.5), 0, 1)
        col = ramp(lit, (0, (170, 194, 226)), (0.55, (222, 233, 246)), (1, (250, 252, 255)))
        cv.put((slice(0, 2048), slice(x0, x0 + 1024)), fld > 0.06, col, 24 + dome * 22 + up(lump) * 6, 0.35, 6.0)


def make_needles():
    """Two tall halves: a green fir bough and one loaded with snow."""
    cv = Canvas(1024, 1024)
    r = rng(5)
    bough(cv, 0, r, 6, (30, 76, 42), (72, 130, 62))
    bough(cv, 1024, r, 7, (34, 74, 56), (84, 128, 92), snow=True)
    cv.finish("needles", 0.4)


def make_plants():
    """Rows: palm frond, fern frond, broad leaf | petal | plain white | meadow blade."""
    cv = Canvas(1024, 1024)
    r = rng(9)
    # palm frond, stalk on the left, 1024 x 300
    n = 64
    for lay in range(2):
        for i in range(n):
            k = (i + 0.5) / n
            for sd in (-1, 1):
                x = 60 + k * 1900 + r.normal(0, 4)
                y = 300 + np.sin(k * 3) * 6
                L = 300 * (0.55 + 0.45 * np.sin(np.pi * min(k * 1.25 + 0.12, 1))) * (1 - 0.35 * k ** 3) * r.uniform(0.9, 1.05)
                a = sd * (1.18 - 0.62 * k + r.normal(0, 0.05))
                if x + np.cos(a) * L > 2030:
                    L = (2030 - x) / max(np.cos(a), 0.1)
                base = rgb(96, 148, 56) if lay else rgb(70, 116, 46)
                c = leaf_colours(r, base, 0.3)
                if r.random() < 0.06:
                    c = tuple(q * rgb(330, 262, 200) for q in c)
                cv.leaf(x, y, a, max(L, 30), lambda s: 0.052 * np.sin(np.pi * np.clip(s, 0, 1) ** 0.55) ** 0.7 + 0.006, c, r, z=lay * 8 + 3 * sd, bend=sd * 0.10, shadow=0.28, veins=0.5, cup=0.5)
    cv.twig([(0, 300), (700, 306), (1400, 303), (1990, 300)], 13, 3, rgb(150, 160, 80), 24, 0.25)
    # fern frond, 1024 x 212 (rows 300..512)
    yb = 812
    n = 25
    for i in range(n):
        k = (i + 0.5) / n
        for sd in (-1, 1):
            x = 110 + k * 1850 + sd * 6
            L = 200 * (0.40 + 0.60 * min(1, k / 0.18)) * (1 - k) ** 0.62 + 18
            wide = lambda s: 0.150 * np.sin(np.pi * np.clip(s, 0, 1) ** 0.5) ** 0.6 * (0.80 + 0.20 * np.cos(s * 6.283 * 7))
            cv.leaf(x, yb, sd * (1.28 - 0.30 * k), L, wide, leaf_colours(r, rgb(86, 146, 50) * r.uniform(0.9, 1.08), 0.25), r, z=2, bend=sd * -0.10, shadow=0.1, veins=7, cup=0.6, squeeze=min(1.0, 0.62 + 40 / L))
    cv.twig([(0, yb), (1960, yb)], 8, 2, rgb(126, 138, 70), 10, 0.2)
    # broad leaf (rows 512..768, left half)
    cv.leaf(6, 1280, 0.0, 1010, broad_shape, (rgb(60, 112, 40), rgb(92, 150, 54), rgb(128, 178, 70)), r, veins=9, cup=0.35)
    # petal: pale with fine streaks, tinted by the flower (rows 512..768, x 512..768)
    sl, x, y = cv.window(1280, 1280, 255)
    s = (x + 250) / 500
    t = y / 250
    w = 0.92 * np.sin(np.pi * np.clip(s, 0.001, 0.999) ** 0.62) ** 0.62
    m = (np.abs(t) < w) & (s > 0) & (s < 1)
    fan = np.arctan2(t, s + 0.25)
    streak = 0.5 + 0.5 * np.sin(fan * 46 + 2 * np.sin(fan * 9))
    c = ramp(np.clip(0.25 + 0.75 * s, 0, 1), (0, (206, 200, 170)), (0.4, (240, 238, 232)), (1, (255, 255, 255))) * (0.90 + 0.10 * streak)[..., None]
    cv.put(sl, m, c, 20 * (1 - (t / np.maximum(w, 0.01)) ** 2) + 2 * streak)
    # plain, slightly mottled white for things coloured by their vertices (x 768..1024)
    mott = T.fbm(77, 1.2, 4, 90, n=512)
    cv.put((slice(1024, 1536), slice(1536, 2048)), np.ones((512, 512), bool), np.repeat((0.86 + 0.14 * mott)[..., None], 3, 2), mott * 10)
    # long meadow blade (rows 768..896) and a dry one (896..1024)
    for q, (yy, cc) in enumerate([(1664, rgb(104, 158, 58)), (1920, rgb(196, 172, 104))]):
        cv.leaf(4, yy, 0.0, 2036, lambda s: 0.052 * (1 - np.clip(s, 0, 1) ** 2.2) ** 0.8 * (0.55 + 0.45 * np.minimum(s * 4, 1)), (cc * 0.62, cc, cc * 1.18), r, veins=0.5, cup=0.12)
    cv.finish("plants", 0.5)


# ------------------------------------------------------------------ tiling materials

def save_tile(name, col, h, rough, px, ao=1.6):
    """512 px: colour with roughness in alpha, and a normal map."""
    h = T.norm01(h, 0.01, 99.99)
    col = np.clip(col * (0.45 + 0.55 * T.occlusion(h, ao))[..., None], 0, 1)
    n = T.normals(h, px)
    half = lambda a: a.reshape(512, 2, 512, 2, *a.shape[2:]).mean((1, 3))
    img = np.concatenate([half(col), half(np.broadcast_to(rough, h.shape))[..., None]], -1)
    Image.fromarray(np.round(np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))
    n = half(n)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(np.round((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_n.png"))


def make_bark_oak():
    """Deep furrows between long corky ridges."""
    uv = T.warp_uv(400, 0.05, 2, 40, 1.5)
    _f, e, cid, _x, _y = T.cells(402, 11, 4, uv, k=4)
    _f2, e2, _c2, _x2, _y2 = T.cells(403, 26, 12, uv, k=4)
    ridge = smooth(0.0, 0.26, e) * (0.75 + 0.25 * smooth(0, 0.2, e2))
    fib = T.fbm(404, 1.1, 6, 400, (0.16, 1.0))
    h = ridge * 40 + fib * 16 + rng(405).random(44).astype(F)[cid] * 9
    t = np.clip(0.1 + 0.45 * ridge + 0.4 * (fib - 0.3) + 0.12 * (T.fbm(406, 1.5, 2, 30) - 0.5), 0, 1)
    col = ramp(t, (0, (44, 30, 22)), (0.4, (92, 67, 48)), (0.75, (136, 105, 78)), (1, (178, 148, 114)))
    moss = smooth(0.56, 0.8, T.fbm(407, 1.5, 2, 24)) * ridge
    col = T.mix(col, rgb(92, 108, 54), moss * 0.4)
    save_tile("bark_oak", col, h, 0.9, 52)


def make_bark_birch():
    """White paper with dark dashes and a few black scars."""
    fib = T.fbm(410, 1.2, 3, 300, (1.0, 0.25))
    dash = smooth(0.70, 0.78, T.fbm(411, 0.9, 12, 110, (1.6, 0.22))) * smooth(0.35, 0.6, T.fbm(412, 1.5, 2, 12))
    f1, _e, cid, dx, dy = T.cells(413, 4, 4, T.warp_uv(414, 0.03, 4, 60, 1.4), k=2)
    size = rng(415).uniform(-0.12, 0.34, 16).astype(F)[cid]
    d = np.sqrt((dx * 0.75) ** 2 + (dy * 1.35 + np.abs(dx) * 0.5) ** 2) / np.maximum(size, 0.01)
    scar = smooth(1.0, 0.7, d) * (size > 0.12)
    peel = smooth(0.62, 0.68, T.fbm(416, 1.4, 3, 60, (1.4, 0.4)))
    h = fib * 8 - dash * 10 - scar * 14 + peel * 6
    col = ramp(np.clip(fib * 0.9 + 0.1, 0, 1), (0, (186, 178, 166)), (0.5, (222, 216, 206)), (1, (246, 243, 236)))
    col = T.mix(col, rgb(214, 178, 148), peel * 0.35)
    col = T.mix(col, rgb(52, 44, 42), np.clip(dash * 0.88 + scar * 0.92, 0, 1))
    save_tile("bark_birch", col, h, 0.68 + 0.2 * dash, 20)


def make_bark_pine():
    """Reddish plates like jigsaw pieces."""
    uv = T.warp_uv(420, 0.06, 2, 50, 1.4)
    _f, e, cid, _x, _y = T.cells(422, 9, 5, uv, k=4)
    plate = smooth(0.0, 0.13, e)
    flake = T.fbm(423, 1.3, 5, 300)
    h = plate * 30 + np.floor(flake * 6 + rng(424).random(45).astype(F)[cid]) * 5 + flake * 6
    t = np.clip(0.12 + 0.5 * plate * flake + 0.32 * rng(425).random(45).astype(F)[cid] + 0.2 * (T.fbm(426, 0.9, 8, 300) - 0.3), 0, 1)
    col = ramp(t, (0, (48, 30, 24)), (0.4, (108, 68, 48)), (0.75, (156, 104, 74)), (1, (192, 146, 112)))
    save_tile("bark_pine", col * (0.5 + 0.5 * plate)[..., None], h, 0.88, 46)


def make_bark_palm():
    """Rings of old leaf bases with fibres hanging down."""
    v = (T.V + (T.fbm(430, 1.6, 2, 30) - 0.5) * 0.02) % 1
    p = (v * 6) % 1
    k = np.floor(v * 6)
    u = (T.U * 7 + (k % 2) * 0.5) % 1
    tri = np.abs(u - 0.5) * 2
    cut = 0.32 + 0.4 * tri
    lip = np.where(p < cut, p / cut, (p - cut) / (1 - cut))
    fib = T.fbm(431, 1.1, 6, 400, (0.12, 1.0))
    h = lip * 34 + fib * 14
    t = np.clip(0.15 + 0.5 * lip + 0.4 * (fib - 0.3), 0, 1)
    col = ramp(t, (0, (66, 46, 32)), (0.45, (132, 100, 70)), (0.8, (176, 142, 102)), (1, (208, 180, 138)))
    save_tile("bark_palm", col, h, 0.9, 46)


def make_bark_dead():
    """Bleached bare wood, twisted grain, long splits."""
    uv = T.warp_uv(440, 0.05, 1, 14, 1.8)
    g = T.sample(T.fbm(442, 0.9, 4, 330, (0.09, 1.0)), *uv)
    split = smooth(0.74, 0.86, T.sample(T.fbm(443, 1.2, 6, 60, (0.10, 1.0)), *uv))
    h = g * 26 - split * 24
    t = np.clip(0.1 + 0.8 * g - 0.4 * split + 0.2 * (T.fbm(444, 1.5, 2, 20) - 0.5), 0, 1)
    col = ramp(t, (0, (42, 34, 36)), (0.45, (98, 84, 80)), (0.8, (146, 130, 120)), (1, (184, 170, 156)))
    save_tile("bark_dead", col, h, 0.82, 34)


def make_wood():
    """Four weathered planks side by side, grain along V, with knots."""
    k = np.floor(T.U * 4).astype(int)
    r = rng(450)
    off = r.random(4).astype(F)[k]
    x = (T.U * 4) % 1
    wob = T.fbm(451, 1.8, 1, 10, (0.4, 1.4)) - 0.5
    f1, _e, cid, dx, dy = T.cells(452, 4, 3, k=2)
    kn = np.exp(-((dx * 1.0) ** 2 + (dy * 1.6) ** 2) / 0.006)
    ring = x * 5 + wob * 3.5 + off * 5 + kn * 4.5
    grain = 0.5 + 0.5 * np.sin(ring * 6.283)
    fib = T.fbm(453, 0.8, 8, 460, (0.05, 1.0))
    gap = smooth(0.0, 0.035, np.minimum(x, 1 - x))
    crack = smooth(0.78, 0.9, T.fbm(454, 1.1, 8, 90, (0.05, 1.0)))
    h = gap * 34 + grain * 6 + fib * 9 - crack * 10 + off * 6
    t = np.clip(0.2 + 0.28 * grain + 0.4 * (fib - 0.3) + 0.25 * (off - 0.5) - kn * 0.4 - crack * 0.3, 0, 1)
    col = ramp(t, (0, (66, 42, 28)), (0.4, (126, 84, 54)), (0.75, (172, 122, 80)), (1, (206, 162, 116)))
    save_tile("wood", col * (0.25 + 0.75 * gap)[..., None], h, 0.8 + 0.1 * (1 - fib), 34)


def make_roof():
    """Overlapping wooden shingles; colour comes from the material."""
    rows, cols = 6, 6
    v = T.V * rows
    k = np.floor(v).astype(int)
    p = v - k
    u = (T.U * cols + (k % 2) * 0.5) % cols
    c = np.floor(u).astype(int)
    x = u - c
    r = rng(460)
    lev, drop, tone = (r.random((rows, cols)).astype(F)[k, c] for _q in range(3))
    end = 0.86 + 0.12 * drop - 0.10 * (2 * np.abs(x - 0.5)) ** 3
    below = p > end                                        # the next row starts under the round end
    q = np.where(below, p - end, p + (1 - end))
    side = smooth(0.0, 0.06, np.minimum(x, 1 - x))
    fib = T.fbm(461, 0.9, 8, 420, (0.10, 1.0))
    h = np.where(below, 4 + q * 10, (12 + p * 30) * (0.4 + 0.6 * side) + lev * 8) + fib * 8
    t = np.clip(0.35 + 0.35 * tone + 0.35 * (fib - 0.5) + 0.15 * p, 0, 1)
    col = ramp(t, (0, (120, 112, 106)), (0.5, (186, 178, 170)), (1, (238, 232, 224))) * np.where(below, 0.35, 0.45 + 0.55 * side)[..., None]
    save_tile("roof", col, h, 0.8, 44)


def make_cloth():
    """Coarse woven wool, white; tinted by its owner."""
    a = np.sin(T.U * 6.283 * 48) * np.cos(T.V * 6.283 * 24)
    h = np.abs(a) * 10 + T.fbm(470, 0.8, 20, 400) * 6
    col = ramp(np.clip(0.4 + 0.5 * np.abs(a) + 0.3 * (T.fbm(471, 1.0, 4, 300) - 0.5), 0, 1), (0, (150, 150, 150)), (1, (255, 255, 255)))
    save_tile("cloth", col, h, 0.95, 14)


def make_skin():
    """Neutral, faintly mottled surface for things coloured by their vertices."""
    a = T.fbm(475, 1.5, 3, 200)
    f1, _e, _c, _x, _y = T.cells(476, 60, 60, T.warp_uv(477, 0.02, 6, 60, 1.4), k=2)
    pores = smooth(0.3, 0.05, f1) * smooth(0.45, 0.7, T.fbm(478, 1.5, 2, 20))
    h = a * 14 - pores * 5 + T.fbm(479, 0.8, 30, 400) * 2
    col = ramp(np.clip(a * 0.8 + 0.2 - pores * 0.3, 0, 1), (0, (188, 188, 188)), (1, (255, 255, 255)))
    save_tile("skin", col, h, 0.62 + 0.1 * a, 16)


def make_carved():
    """Dressed castle stone without joints: fine tool marks, pock holes, rain stains, a little lichen."""
    grain = T.fbm(560, 0.7, 30, 420)
    soft = T.fbm(561, 1.7, 2, 60)
    tool = T.fbm(562, 1.0, 10, 200, (0.35, 1.0))
    f1, _e, cid, _x, _y = T.cells(563, 38, 38, T.warp_uv(564, 0.02, 6, 80, 1.4), k=2)
    size = rng(565).uniform(-0.6, 0.45, 1444).astype(F)[cid]
    pit = np.clip(1 - (f1 / np.maximum(size, 1e-3)) ** 2, 0, 1) * (size > 0.05)
    _f, ce, _c, _dx, _dy = T.cells(566, 4, 4, T.warp_uv(567, 0.08, 2, 60, 1.6), k=4)
    crack = np.exp(-ce / 0.008) * smooth(0.55, 0.75, T.fbm(568, 1.6, 1, 8))
    h = soft * 12 + tool * 6 + grain * 3 - pit * 8 - crack * 10
    t = np.clip(0.18 + 0.5 * soft + 0.22 * tool + 0.16 * (grain - 0.5) - 0.2 * pit, 0, 1)
    col = ramp(t, (0, (92, 84, 108)), (0.45, (140, 130, 156)), (0.8, (176, 166, 188)), (1, (208, 198, 214)))
    stain = smooth(0.52, 0.85, T.fbm(569, 1.5, 2, 50, (0.25, 1.0)))
    col = T.mix(col, col * rgb(150, 142, 160), stain * 0.65)
    lich = smooth(0.68, 0.78, T.fbm(570, 1.1, 5, 80)) * smooth(0.45, 0.65, T.fbm(571, 1.6, 1, 8))
    col = T.mix(col, rgb(120, 132, 92), lich * 0.55)
    col = T.mix(col, rgb(46, 38, 54), crack * 0.7)
    save_tile("carved", col, h, 0.78 + 0.12 * (grain - 0.5) + 0.1 * pit, 30)


def make_rings():
    """The sawn end of a log, one picture, not tiling."""
    x, y = T.U - 0.5, T.V - 0.5
    w = (T.fbm(485, 1.8, 1, 8) - 0.5) * 0.06
    d = np.hypot(x - 0.03, y + 0.02) + w
    ring = 0.5 + 0.5 * np.sin(d * 6.283 * 26 + (T.fbm(486, 1.6, 2, 20) - 0.5) * 3)
    a = np.arctan2(y, x) / 6.283
    rad = np.interp(a * 4096 % 4096, np.arange(4096), rng(487).random(4096)).astype(F)
    split = np.exp(-((np.abs((a * 5 + 0.3 + w * 2) % 1 - 0.5) * d) / 0.006) ** 2) * smooth(0.02, 0.2, d) * (rad > -1)
    rim = smooth(0.445, 0.47, d)
    t = np.clip(0.55 + 0.25 * ring - d * 0.5 + 0.3 * (T.fbm(488, 0.8, 8, 300) - 0.5), 0, 1)
    col = ramp(t, (0, (134, 90, 56)), (0.5, (196, 148, 98)), (1, (236, 200, 146)))
    col = T.mix(col, rgb(70, 48, 34), np.clip(split * 0.7 + rim, 0, 1))
    save_tile("rings", col, ring * 6 - split * 16 + rim * 10, 0.85, 26)


# ------------------------------------------------------------------ castle pictures

def grid(w, h):
    x, y = np.meshgrid((np.arange(w) + 0.5) / w, (np.arange(h) + 0.5) / h)
    return x.astype(F), y.astype(F)


def poly(x, y, pts):
    """Even-odd inside test."""
    pts = np.asarray(pts, float)
    ins = np.zeros(x.shape, bool)
    n = len(pts)
    for i in range(n):
        (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % n]
        if y0 == y1:
            continue
        cr = ((y0 > y) != (y1 > y)) & (x < (x1 - x0) * (y - y0) / (y1 - y0) + x0)
        ins ^= cr
    return ins


def crown_pts(cx, cy, w, h):
    return [(cx - w, cy + h), (cx - w * 1.08, cy - h * 0.55), (cx - w * 0.52, cy + h * 0.15), (cx, cy - h), (cx + w * 0.52, cy + h * 0.15), (cx + w * 1.08, cy - h * 0.55), (cx + w, cy + h)]


def paw(x, y, cx, cy, s):
    e = lambda ox, oy, a, b: ((x - cx - ox * s) / (a * s)) ** 2 + ((y - cy - oy * s) / (b * s)) ** 2 < 1
    m = e(0, 0.30, 0.52, 0.42) | e(-0.62, -0.18, 0.20, 0.27) | e(-0.24, -0.50, 0.20, 0.29) | e(0.24, -0.50, 0.20, 0.29) | e(0.62, -0.18, 0.20, 0.27)
    return m


def edge_of(mask, px):
    d = distance_transform_edt(mask) + distance_transform_edt(~mask)
    return np.exp(-(d / px) ** 2).astype(F)


def make_banner():
    """Royal red cloth with a gold bear paw under a crown, gold hem, swallow-tail end. 512 x 1024."""
    W, H = 1024, 2048
    x, y = grid(W, H)
    X, Y = x, y * 2                                   # square units, X 0..1, Y 0..2
    tail = 1.97 - 0.27 * (1 - np.abs(X - 0.5) * 2)
    alpha = Y < tail
    r = rng(480)
    weave = 0.5 + 0.25 * np.sin(X * 700) + 0.25 * np.sin(Y * 700)
    soft = np.tile(T.fbm(481, 1.6, 2, 60), (2, 1))
    folds = 0.5 + 0.5 * np.sin(X * 19 + 1.5 * np.sin(Y * 2.0))
    red = ramp(np.clip(0.25 + 0.4 * soft + 0.2 * weave + 0.18 * folds, 0, 1), (0, (92, 8, 16)), (0.6, (168, 22, 28)), (1, (206, 46, 42)))
    dam = np.sin((X + Y) * 28) * np.sin((X - Y) * 28)          # damask lozenges, tone in tone
    red = red * (1 + 0.10 * np.sign(dam) * smooth(0.1, 0.2, np.abs(dam)))[..., None]
    gold = ramp(np.clip(0.2 + 0.5 * soft + 0.3 * weave, 0, 1), (0, (136, 82, 18)), (0.5, (214, 154, 44)), (1, (255, 218, 112)))
    side = np.minimum(X, 1 - X)
    hem = (side < 0.055) | (Y > tail - 0.075) | (Y < 0.05)
    line = (np.abs(side - 0.085) < 0.008) | (np.abs(Y - (tail - 0.115)) < 0.010)
    em = paw(X, Y, 0.5, 1.02, 0.30) | poly(X, Y, crown_pts(0.5, 0.50, 0.24, 0.13)) | ((np.abs(X - 0.5) < 0.24) & (np.abs(Y - 0.675) < 0.022))
    for (px, py) in [(0.5, 0.345), (0.24, 0.405), (0.76, 0.405)]:
        em |= np.hypot(X - px, Y - py) < 0.033
    jewel = np.hypot(X - 0.5, Y - 0.56) < 0.035
    soft_edge = lambda m, q=1.8: gaussian_filter(m.astype(F), q)[..., None]
    g = hem | line | em
    col = lerp(red, gold, soft_edge(g))
    col = lerp(col, rgb(40, 90, 190), soft_edge(jewel & em))
    out = edge_of(em, 5)
    col = col * (1 - 0.5 * gaussian_filter(out * ~em, 1.5))[..., None]
    h = gaussian_filter(g.astype(F), 2.5) * 10.0 + weave * 1.2 + gaussian_filter(em.astype(F), 7) * 12
    down = lambda a: a.reshape(H // 2, 2, W // 2, 2, *a.shape[2:]).mean((1, 3))
    n = T.normals(gaussian_filter(h, 1.6).astype(F), 1.0)
    img = np.concatenate([down(col), down(gaussian_filter(alpha.astype(F), 1.5))[..., None]], -1)
    Image.fromarray(np.round(np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "banner.png"))
    Image.fromarray(np.round((down(n) * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "banner_n.png"))


def make_glass():
    """Stained glass for the tall castle window, 512 x 1024: a sun rose over lozenges, a crowned bear below."""
    W, H = 1024, 2048
    x, y = grid(W, H)
    X, Y = x, y * 2
    r = rng(490)
    # lozenge field
    a, b = (X * 6 + Y * 4.2), (X * 6 - Y * 4.2)
    cid = (np.floor(a) * 57 + np.floor(b) * 131).astype(int)
    tint = rng(491).random(4096).astype(F)[np.abs(cid) % 4096]
    col = ramp(tint, (0, (58, 26, 122)), (0.3, (104, 34, 150)), (0.55, (150, 32, 96)), (0.8, (40, 62, 168)), (1, (190, 60, 120)))
    lead = np.minimum(np.abs(a - np.round(a)), np.abs(b - np.round(b))) < 0.035
    # rose at the top
    cx, cy = 0.5, 0.62
    d, th = np.hypot(X - cx, Y - cy), np.arctan2(Y - cy, X - cx)
    pet = (th / 6.2832 * 12) % 1
    pid = np.floor(th / 6.2832 * 12).astype(int) % 12
    m = d < 0.40
    c2 = np.where((pid % 2 == 0)[..., None], rgb(236, 92, 26), rgb(248, 176, 40))
    c2 = np.where((d < 0.24)[..., None], np.where((pid % 2 == 0)[..., None], rgb(255, 214, 92), rgb(214, 44, 40)), c2)
    c2 = np.where((d < 0.115)[..., None], rgb(255, 240, 176), c2)
    col = np.where(m[..., None], c2, col)
    l2 = (np.abs(d - 0.40) < 0.013) | (np.abs(d - 0.24) < 0.008) | (np.abs(d - 0.115) < 0.008) | ((np.minimum(pet, 1 - pet) * d < 0.0075) & (d > 0.115) & m)
    lead = np.where(m, l2, lead) | (np.abs(d - 0.40) < 0.013)
    # the bear king
    e = lambda ox, oy, a_, b_: ((X - 0.5 - ox) / a_) ** 2 + ((Y - 1.50 - oy) / b_) ** 2 < 1
    panel = (np.abs(X - 0.5) < 0.36) & (Y > 1.10) & (Y < 1.90)
    col = np.where(panel[..., None], ramp(np.clip((Y - 1.1) / 0.8, 0, 1), (0, (36, 128, 176)), (1, (22, 60, 132))), col)
    ray = (np.arctan2(Y - 1.5, X - 0.5) / 6.2832 * 16) % 1
    lead = np.where(panel, np.minimum(ray, 1 - ray) * np.hypot(X - 0.5, Y - 1.5) < 0.006, lead)
    ears = e(-0.17, -0.15, 0.075, 0.08) | e(0.17, -0.15, 0.075, 0.08)
    head = e(0, 0.02, 0.225, 0.20)
    body = e(0, 0.36, 0.26, 0.20) & (Y < 1.90)
    snout = e(0, 0.09, 0.10, 0.075)
    eyes = e(-0.085, -0.02, 0.022, 0.03) | e(0.085, -0.02, 0.022, 0.03) | e(0, 0.055, 0.034, 0.024)
    kron = poly(X, Y, crown_pts(0.5, 1.265, 0.15, 0.075))
    for mm, cc in [(ears, (150, 84, 44)), (body, (196, 36, 40)), (head, (186, 110, 58)), (snout, (244, 204, 150)), (kron, (255, 206, 64))]:
        col = np.where(mm[..., None], rgb(*cc), col)
        lead = np.where(mm, False, lead)
        q = edge_of(mm, 9) > 0.55
        lead = lead | q
    lead = lead | eyes
    frame = (np.abs(np.abs(X - 0.5) - 0.36) < 0.012) & (Y > 1.09) & (Y < 1.91) | ((np.abs(Y - 1.10) < 0.012) | (np.abs(Y - 1.90) < 0.012)) & (np.abs(X - 0.5) < 0.37)
    lead = lead | frame | (np.minimum(X, 1 - X) < 0.02) | (Y > 1.965)
    flow = np.tile(T.fbm(492, 1.3, 3, 200), (2, 1))
    col = col * (0.62 + 0.7 * flow)[..., None]
    lead_f = gaussian_filter(lead.astype(F), 1.5)
    col = lerp(col, rgb(18, 15, 20), np.clip(lead_f * 1.1, 0, 1)[..., None])
    down = lambda q: q.reshape(H // 2, 2, W // 2, 2, *q.shape[2:]).mean((1, 3))
    n = T.normals((flow * 16 + gaussian_filter(lead.astype(F), 3) * 9).astype(F), 1.0)
    img = np.concatenate([down(col), 1 - down(lead_f)[..., None]], -1)          # alpha: 1 = glass, 0 = lead
    Image.fromarray(np.round(np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "glass.png"))
    Image.fromarray(np.round((down(n) * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "glass_n.png"))


SETS = {k[5:]: v for k, v in list(globals().items()) if k.startswith("make_") and k != "make_terrain_textures"}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in (sys.argv[1:] or SETS):
        t0 = time.time()
        SETS[name]()
        print("%-10s %.1f s" % (name, time.time() - t0), flush=True)
