"""Makes every texture of the 3D effects with numpy (no downloads). Run from the project root:
    python fx3d/bake_textures.py [noise] [puff] [rune] [cracks] [flake]
puff_a / puff_b are a 6 x 6 flipbook of one billowing cloud, ray-marched from a real 3D density
field and lit from six sides, so the shader can light it from any direction:
    puff_a = light from right, top, behind + opacity;  puff_b = light from left, below, front + heat."""
import sys, time
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates, distance_transform_edt, gaussian_filter

OUT = "textures3d/fx/"
rng = np.random.default_rng(7)


def save(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT + name + ".png", optimize=True)
    print(name, a.shape)


# ------------------------------------------------------------------ tileable noise

def perlin(n, cells, dims, r):
    """Tileable gradient noise in 2D or 3D, roughly -1..1."""
    axes = [np.arange(n) * cells / n] * dims
    g = np.stack(np.meshgrid(*axes, indexing="ij"), -1)
    i = np.floor(g).astype(int)
    f = g - i
    u = f * f * f * (f * (f * 6 - 15) + 10)
    grad = r.normal(size=(cells,) * dims + (dims,))
    grad /= np.linalg.norm(grad, axis=-1, keepdims=True)
    out = 0.0
    for c in range(2 ** dims):
        o = np.array([(c >> k) & 1 for k in range(dims)])
        idx = tuple(((i + o) % cells)[..., k] for k in range(dims))
        w = np.prod(np.where(o == 1, u, 1 - u), axis=-1)
        out = out + w * np.sum(grad[idx] * (f - o), axis=-1)
    return out * 1.5


def fbm(n, cells, dims, r, octaves=4, gain=0.5):
    out, a, norm = 0.0, 1.0, 0.0
    for k in range(octaves):
        if cells * 2 ** k > n // 2:
            break
        out = out + a * perlin(n, cells * 2 ** k, dims, r)
        norm += a
        a *= gain
    return out / norm


def worley(n, cells, dims, r, k=1):
    """Tileable distance to the k-th nearest scattered point, 0..~1."""
    base = np.stack(np.meshgrid(*[np.arange(cells)] * dims, indexing="ij"), -1).reshape(-1, dims)
    pts = (base + r.random(base.shape)) / cells
    shifts = np.stack(np.meshgrid(*[[-1, 0, 1]] * dims, indexing="ij"), -1).reshape(-1, dims)
    allp = (pts[None] + shifts[:, None]).reshape(-1, dims)
    allp = allp[np.all((allp > -0.3) & (allp < 1.3), axis=1)]
    q = np.stack(np.meshgrid(*[np.arange(n) / n] * dims, indexing="ij"), -1).reshape(-1, dims)
    d, _ = cKDTree(allp).query(q, k=k, workers=4)
    d = d if k == 1 else d[:, k - 1] - d[:, 0]
    return (d * cells).reshape((n,) * dims)


def norm01(a, lo=1, hi=99):
    p, q = np.percentile(a, [lo, hi])
    return np.clip((a - p) / (q - p), 0, 1)


def noise():
    n = 256
    soft = norm01(fbm(n, 4, 2, rng, 5))
    cells = norm01(1 - worley(n, 7, 2, rng) * 0.75 - worley(n, 15, 2, rng) * 0.25)
    veins = np.abs(fbm(n, 5, 2, rng, 4))
    veins = norm01(1 - np.sqrt(veins))
    fine = norm01(fbm(n, 12, 2, rng, 4))
    save("noise", np.stack([soft, cells, veins, fine], -1))


# ------------------------------------------------------------------ the cloud flipbook

def puff():
    GRID, FRAMES, SIZE = 6, 36, 1024
    P = 170                     # pixels per frame while rendering
    Z = 72
    N = 96
    r = np.random.default_rng(21)
    big = 1 - worley(N, 3, 3, r)          # round billows, three sizes
    mid = 1 - worley(N, 7, 3, r)
    small = 1 - worley(N, 14, 3, r)
    low = fbm(N, 3, 3, r, 3)
    hot_noise = fbm(N, 5, 3, r, 3)
    ax = (np.arange(P) + 0.5) / P * 2 - 1
    az = (np.arange(Z) + 0.5) / Z * 2 - 1
    X, Y, D = np.meshgrid(ax, -ax, az, indexing="xy")     # row = down the picture, D = toward the viewer
    rad = np.sqrt(X * X + Y * Y + D * D)

    def samp(vol, sx, sy, sz, f):
        c = np.stack([((sx * f + 0.37) % 1.0) * N, ((sy * f + 0.11) % 1.0) * N, ((sz * f + 0.73) % 1.0) * N])
        return map_coordinates(vol, c, order=1, mode="grid-wrap")

    A = np.zeros((GRID * P, GRID * P, 4), np.float32)
    B = np.zeros_like(A)
    t0 = time.time()
    for f in range(FRAMES):
        t = f / (FRAMES - 1)
        grow = 1.0 + 0.55 * t                 # billows swell with age
        # the cloud rolls: its skin turns over from the middle outward, like a smoke ring
        ring = np.sqrt(X * X + D * D) + 1e-4
        roll = 0.55 * t * np.exp(-rad * 0.6)
        cs, sn = np.cos(roll), np.sin(roll)
        r2, y2 = ring * cs + Y * sn, -ring * sn + Y * cs
        sx, sy, sz = X / ring * r2 / grow, y2 / grow - 0.12 * t, D / ring * r2 / grow
        warp = samp(low, sx, sy, sz, 0.5) * 0.12
        b1 = samp(big, sx + warp, sy + warp, sz - warp, 0.5)
        b2 = samp(mid, sx + warp, sy - warp, sz + warp, 0.5)
        b3 = samp(small, sx - warp, sy + warp, sz, 0.5)
        bump = b1 * 0.62 + b2 * 0.28 + b3 * 0.13
        wisp = samp(low, sx + 0.2 * t, sy - 0.3 * t, sz, 1.5)
        body = 0.64 - rad * 1.0 + (bump - 0.46) * (0.74 + 0.15 * t)
        # old age: holes open and spread until only wisps are left
        ero = max(0.0, (t - 0.30) / 0.70)
        body = body - ero * (0.10 + 0.95 * np.clip(wisp * 1.5 + 0.40, 0, 1.3)) + ero * 0.06
        soft = 0.055 + 0.20 * t
        dens = np.clip(body / soft, 0, 1) * (1.0 - 0.72 * ero)
        dens *= np.clip((0.97 - np.sqrt(X * X + Y * Y)) / 0.10, 0, 1)
        k = 17.0 * (1 - 0.45 * t)
        dz, dx = 2.0 / Z, 2.0 / P
        a = 1 - np.exp(-dens * k * dz)
        # how much smoke lies in front of each point, seen from the camera (+D) and from six lights
        front = np.cumsum(dens[:, :, ::-1], 2)[:, :, ::-1] * dz
        back = np.cumsum(dens, 2) * dz
        right = np.cumsum(dens[:, ::-1], 1)[:, ::-1] * dx
        left = np.cumsum(dens, 1) * dx
        top = np.cumsum(dens, 0) * dx
        bottom = np.cumsum(dens[::-1], 0)[::-1] * dx
        T = np.exp(-(front - dens * dz) * k)
        w = T * a
        tot = w.sum(2) + 1e-5
        alpha = 1 - np.exp(-dens.sum(2) * dz * k)

        def lit(depth):
            d = depth * 7.5
            l = 0.62 * np.exp(-d) + 0.38 * np.exp(-d * 0.22)
            return (w * l).sum(2) / tot
        # heat glows from between the billows and from deep inside
        crust = np.clip((bump - 0.33) * 2.9, 0, 1)
        deep = np.clip(body / 0.42, 0, 1)
        heat = np.clip((1 - crust) * 0.85 + deep * 0.22 + samp(hot_noise, sx, sy, sz, 0.7) * 0.75 - 0.02, 0, 1)
        heat = (w * heat).sum(2) / tot
        y0, x0 = (f // GRID) * P, (f % GRID) * P
        A[y0:y0 + P, x0:x0 + P] = np.stack([lit(right), lit(top), lit(back), alpha], -1)
        B[y0:y0 + P, x0:x0 + P] = np.stack([lit(left), lit(bottom), lit(front), heat], -1)
    print("rendered in %.0f s" % (time.time() - t0))
    A = np.stack([np.asarray(Image.fromarray(A[..., c]).resize((SIZE, SIZE), Image.BICUBIC)) for c in range(4)], -1)
    B = np.stack([np.asarray(Image.fromarray(B[..., c]).resize((SIZE, SIZE), Image.BICUBIC)) for c in range(4)], -1)
    save("puff_a", A)
    save("puff_b", B)


# ------------------------------------------------------------------ magic circle

def rune():
    S, K = 512, 4
    n = S * K
    c = n / 2

    def layer(draw):
        im = Image.new("L", (n, n), 0)
        draw(ImageDraw.Draw(im))
        return np.asarray(im.resize((S, S), Image.LANCZOS), np.float32) / 255

    def ring(d, r, w):
        r *= c
        w *= c
        d.ellipse((c - r, c - r, c + r, c + r), outline=255, width=int(w))

    def pt(r, a):
        return (c + np.cos(a) * r * c, c + np.sin(a) * r * c)

    glyphs = [[(-1, 1, -1, -1), (-1, -1, 1, 0), (1, 0, -1, 1)], [(0, 1, 0, -1), (0, -1, 1, 0), (0, -1, -1, 0)],
              [(-1, 1, 1, -1), (-1, -1, 1, 1), (0, 1, 0, -1)], [(-1, 1, -1, -1), (1, 1, 1, -1), (-1, 0, 1, 0)],
              [(-1, -1, 1, -1), (0, -1, 0, 1), (-1, 1, 0, 0)], [(-1, 1, 0, -1), (0, -1, 1, 1), (-0.5, 0.3, 0.5, 0.3)],
              [(-1, 0, 0, -1), (0, -1, 1, 0), (1, 0, 0, 1), (0, 1, -1, 0)], [(-1, -1, 1, 1), (1, 1, 1, -1), (-1, 1, -1, 0)]]

    def outer(d):
        ring(d, 0.93, 0.022)
        ring(d, 0.74, 0.012)
        for i in range(12):
            a = i / 12 * 2 * np.pi
            if i % 3 == 0:
                x, y = pt(0.835, a)
                q = 0.075 * c
                d.polygon([(x - q, y), (x, y - q), (x + q, y), (x, y + q)], outline=255, width=int(0.016 * c))
                d.ellipse((x - q * 0.3, y - q * 0.3, x + q * 0.3, y + q * 0.3), fill=255)
                continue
            u, v = np.array([np.cos(a), np.sin(a)]), np.array([-np.sin(a), np.cos(a)])
            o = np.array(pt(0.835, a))
            for g in glyphs[(i * 5) % len(glyphs)]:
                p = o + (v * g[0] * 0.040 - u * g[1] * 0.052) * c
                q = o + (v * g[2] * 0.040 - u * g[3] * 0.052) * c
                d.line([tuple(p), tuple(q)], fill=255, width=int(0.017 * c))
        for i in range(48):
            a = (i + 0.5) / 48 * 2 * np.pi
            d.line([pt(0.955, a), pt(0.985, a)], fill=255, width=int(0.010 * c))

    def inner(d):
        for k in range(2):
            tri = [pt(0.66, a + k * np.pi / 3 - np.pi / 2) for a in np.arange(3) * 2 * np.pi / 3]
            d.line(tri + tri[:2], fill=255, width=int(0.018 * c), joint="curve")
        ring(d, 0.66, 0.012)
        ring(d, 0.33, 0.016)
        ring(d, 0.26, 0.008)
        for a in np.arange(8) * np.pi / 4:
            d.polygon([pt(0.05, a - 0.9), pt(0.22, a), pt(0.05, a + 0.9)], fill=255)

    o, i = layer(outer), layer(inner)
    save("rune", np.stack([o, i, np.clip(gaussian_filter(o, 9) * 2.4, 0, 1), np.clip(gaussian_filter(i, 9) * 2.4, 0, 1)], -1))


# ------------------------------------------------------------------ cracks

def cracks():
    """r = closeness to a crack, g = broken plates (random grey per plate), b = loose rubble grain."""
    r = np.random.default_rng(5)

    def walk(d, x, y, a, length, width, K, depth=0):
        step = 9 * K / 2
        n = int(length / step)
        for i in range(n):
            a += r.normal() * 0.20
            nx, ny = x + np.cos(a) * step, y + np.sin(a) * step
            w = max(1.5, width * (1 - i / n) ** 0.8)
            d.line([(x, y), (nx, ny)], fill=255, width=int(w))
            d.ellipse((nx - w / 2, ny - w / 2, nx + w / 2, ny + w / 2), fill=255)
            x, y = nx, ny
            if depth < 2 and r.random() < 0.055:
                walk(d, x, y, a + r.choice([-1, 1]) * r.uniform(0.5, 1.1), length * (1 - i / n) * 0.55, w * 0.7, K, depth + 1)

    def finish(im, size, name, fall):
        m = np.asarray(im.resize(size, Image.LANCZOS), np.float32) / 255
        dist = distance_transform_edt(m < 0.4)
        near = np.where(m >= 0.4, 0.6 + 0.4 * m, 0.6 * np.exp(-dist / fall))
        cells = worley(512, 14, 2, r, 2)
        plates = norm01(worley(512, 14, 2, r))
        plates = np.resize(plates, (size[1], size[0]))
        save(name, np.stack([near, plates, np.resize(norm01(cells), (size[1], size[0]))], -1))

    K = 2
    n = 512 * K
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    arms = 9
    for i in range(arms):
        a = (i + r.uniform(-0.3, 0.3)) / arms * 2 * np.pi
        walk(d, n / 2, n / 2, a, n * r.uniform(0.36, 0.50), 11 * K, K)
    finish(im, (512, 512), "crack_round", 7.0)
    im = Image.new("L", (1024 * K, 256 * K), 0)
    d = ImageDraw.Draw(im)
    for s in (-1, 1):
        x, y, a = 512 * K, 128 * K, 0.0 if s > 0 else np.pi
        base = a
        n = 100
        for i in range(n):
            a = base + (a - base) * 0.8 + r.normal() * 0.42 - np.clip((y / K - 128) / 128, -1, 1) * 0.35 * s
            nx, ny = x + np.cos(a) * 5 * K, y + np.sin(a) * 5 * K
            w = 10 * K * (1 - i / n) ** 0.6 + 2
            d.line([(x, y), (nx, ny)], fill=255, width=int(w))
            d.ellipse((nx - w / 2, ny - w / 2, nx + w / 2, ny + w / 2), fill=255)
            x, y = nx, ny
            if r.random() < 0.17:
                walk(d, x, y, a + r.choice([-1, 1]) * r.uniform(0.6, 1.3), 90 * K * r.uniform(0.5, 1.2), w * 0.6, K, 1)
    finish(im, (1024, 256), "crack_long", 6.0)


# ------------------------------------------------------------------ snowflakes

def flake():
    S, K = 128, 4
    r = np.random.default_rng(3)
    out = np.zeros((S * 2, S * 2), np.float32)
    for v in range(4):
        n = S * K
        c = n / 2
        im = Image.new("L", (n, n), 0)
        d = ImageDraw.Draw(im)
        w = int(0.075 * c)
        subs = [(r.uniform(0.25, 0.4), r.uniform(0.2, 0.32)), (r.uniform(0.5, 0.6), r.uniform(0.22, 0.34)), (r.uniform(0.72, 0.8), r.uniform(0.1, 0.18))]
        for arm in range(6):
            a = arm * np.pi / 3
            u = np.array([np.cos(a), np.sin(a)])
            tip = c + u * 0.9 * c
            d.line([(c, c), tuple(tip)], fill=255, width=w)
            for at, ln in subs:
                p = c + u * at * c
                for s in (-1, 1):
                    b = a + s * np.pi / 3
                    q = p + np.array([np.cos(b), np.sin(b)]) * ln * c
                    d.line([tuple(p), tuple(q)], fill=255, width=int(w * 0.8))
        if v % 2:
            q = 0.24 * c
            d.regular_polygon((c, c, q), 6, fill=255)
        a = np.asarray(im.filter(ImageFilter.GaussianBlur(K)).resize((S, S), Image.LANCZOS), np.float32) / 255
        y, x = (v // 2) * S, (v % 2) * S
        out[y:y + S, x:x + S] = a
    save("flake", out)


if __name__ == "__main__":
    want = sys.argv[1:] or ["noise", "puff", "rune", "cracks", "flake"]
    for w in want:
        globals()[w]()
