"""Draws the two small tileable maps the fur shader reads (plain python, no Blender):

  textures3d/fur_strands.png  r = height of the hair at this spot (1 at a hair's tip),
                              g = a random number per hair, b = soft blotches
  textures3d/fur_tufts.png    rg = which way the middle of the tuft is, b = random per tuft,
                              (hairs lean together toward it, like real clumps)

    python blender/make_fur_textures.py
"""
import os
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures3d")
S = 512
rng = np.random.default_rng(7)
yy, xx = np.mgrid[0:S, 0:S]
P = np.stack([xx, yy], -1).reshape(-1, 2) / S + 0.5 / S


def scatter(n, jitter):
    g = (np.stack(np.meshgrid(np.arange(n), np.arange(n)), -1).reshape(-1, 2) + 0.5) / n
    g[(np.arange(n * n) // n) % 2 == 1, 0] += 0.5 / n
    return (g + rng.uniform(-jitter, jitter, g.shape) / n) % 1.0


# hairs: little cones of random height, about 9 px apart
n = 56
c = scatter(n, 0.42)
length = 0.55 + 0.45 * rng.random(len(c)) ** 0.7
rid = rng.random(len(c))
d, i = cKDTree(c, boxsize=1.0).query(P, k=4)
r = 0.86 / n * (0.85 + 0.3 * rid[i])
h = length[i] * np.clip(1.0 - (d / r) ** 1.7, 0, 1)
best = h.argmax(1)
H = h[np.arange(len(P)), best].reshape(S, S)
R = rid[i[np.arange(len(P)), best]].reshape(S, S)
blot = gaussian_filter(rng.random((S, S)), 26, mode="wrap")
blot = (blot - blot.min()) / (blot.max() - blot.min())
Image.fromarray((np.stack([H, R, blot], -1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "fur_strands.png"))

# tufts
m = 11
S2 = 256
yy, xx = np.mgrid[0:S2, 0:S2]
P = np.stack([xx, yy], -1).reshape(-1, 2) / S2 + 0.5 / S2
c = scatter(m, 0.36)
rid = rng.random(len(c))
warp = np.stack([gaussian_filter(rng.standard_normal((S2, S2)), 7, mode="wrap") for _ in range(2)], -1)
warp = (warp / np.abs(warp).max() * 0.022).reshape(-1, 2)
d, i = cKDTree(c, boxsize=1.0).query((P + warp) % 1.0, k=1)
v = (c[i] - P + 0.5) % 1.0 - 0.5            # toward the middle of the tuft, in tiles
v = np.clip(v * m * 0.5 + 0.5, 0, 1)         # 1 tuft spacing = the whole range
img = np.stack([v[:, 0], v[:, 1], rid[i]], -1).reshape(S2, S2, 3)
Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "fur_tufts.png"))
print("H mean", H.mean())
