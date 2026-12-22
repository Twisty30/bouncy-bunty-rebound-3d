"""Tileable wear and tear for the baddies' shaders. Plain python: python make_foe_textures.py
foe_grunge.png  R scratches, G cloudy grime, B paint chips (blotches with ragged edges), A cracks (a net of thin lines)
foe_bump.png    normal map: soft hammering, dings and hairline scratches"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures3d", "foes")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)


def fbm(beta, lo=1, hi=200, seed=0):
    """Periodic noise made in frequency space."""
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(N) * N
    k = np.hypot(*np.meshgrid(f, f))
    amp = np.where((k >= lo) & (k <= hi), 1.0 / np.maximum(k, 1) ** beta, 0)
    s = np.real(np.fft.ifft2(amp * np.exp(2j * np.pi * r.random((N, N)))))
    s = (s - s.mean()) / s.std()
    return s


def norm(a, lo=2, hi=98):
    p, q = np.percentile(a, [lo, hi])
    return np.clip((a - p) / (q - p), 0, 1)


def lines(count, lmin, lmax, wmax, seed, curve=0.15):
    r = np.random.default_rng(seed)
    S = 2
    im = Image.new("L", (N * S, N * S), 0)
    d = ImageDraw.Draw(im)
    for _ in range(count):
        x, y = r.random(2) * N * S
        a = r.normal(0.6, 0.5) if r.random() < 0.7 else r.random() * 6.28
        ln = r.uniform(lmin, lmax) * S
        c = r.normal(0, curve)
        v = int(r.uniform(70, 255))
        w = int(max(1, r.uniform(0.6, wmax) * S))
        pts, n = [], 10
        for i in range(n + 1):
            aa = a + c * i / n
            pts.append((x, y))
            x += np.cos(aa) * ln / n
            y += np.sin(aa) * ln / n
        for ox in (-N * S, 0, N * S):
            for oy in (-N * S, 0, N * S):
                d.line([(p[0] + ox, p[1] + oy) for p in pts], fill=v, width=w)
    return np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255


scr = np.clip(lines(230, 20, 130, 1.1, 1) + lines(60, 60, 300, 1.0, 2, 0.3) * 0.8 + lines(260, 4, 18, 1.8, 3) * 0.7, 0, 1)
scr *= 0.45 + 0.55 * norm(fbm(1.2, 1, 12, 4))
grime = norm(fbm(1.55, 1, 160, 5) + 0.35 * fbm(1.0, 6, 200, 6))
chips = norm(fbm(1.25, 3, 180, 8) + 0.5 * np.abs(fbm(1.1, 5, 120, 9)))


def cracks(points, seed, warp, width):
    """Edges between random cells, bent a little and broken up, as a crack network."""
    r = np.random.default_rng(seed)
    pts = r.random((points, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    xx = xx + fbm(1.8, 2, 40, seed + 1) * warp
    yy = yy + fbm(1.8, 2, 40, seed + 2) * warp
    d1 = np.full((N, N), 1e9)
    d2 = np.full((N, N), 1e9)
    for px, py in pts:
        dx = (xx - px + N / 2) % N - N / 2
        dy = (yy - py + N / 2) % N - N / 2
        d = np.hypot(dx, dy)
        d2 = np.where(d < d1, d1, np.minimum(d2, d))
        d1 = np.minimum(d1, d)
    return np.clip(1 - (d2 - d1) / width, 0, 1) ** 1.5


net = cracks(16, 21, 9, 7.0)
net = np.maximum(net * (0.35 + 0.65 * norm(fbm(1.4, 1, 8, 22))), cracks(60, 31, 6, 3.5) * 0.7 * (norm(fbm(1.4, 1, 6, 23)) > 0.5))
a = np.stack([scr, grime, chips, net], -1)
Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "foe_grunge.png"))

# height -> normal
h = fbm(2.0, 3, 24, 11) * 0.55 + fbm(1.0, 60, 250, 12) * 0.035
yy, xx = np.mgrid[0:N, 0:N]
for _ in range(34):
    x, y = rng.random(2) * N
    r = rng.uniform(6, 26)
    dx = (xx - x + N / 2) % N - N / 2
    dy = (yy - y + N / 2) % N - N / 2
    h -= rng.uniform(0.2, 0.7) * np.exp(-(dx * dx + dy * dy) / (r * r) * 1.6)
h -= scr * 0.22
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 2.2
gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 2.2
n = np.stack([-gx, gy, np.ones_like(h)], -1)
n /= np.linalg.norm(n, axis=-1, keepdims=True)
Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "foe_bump.png"))
