"""Makes textures3d/noise.png: 512 x 512, tileable, used by the sky, water, lava and terrain.
R = soft fBm clouds, G = cell noise (Worley), B = ridged noise, A = fine detail."""
import sys
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(7)

def fbm(beta, lo=1):
    f = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(f, f))
    r[0, 0] = 1
    amp = r ** (-beta / 2)
    amp[r < lo] = 0
    amp[0, 0] = 0
    x = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp).real
    return norm(x)

def norm(x):
    lo, hi = np.percentile(x, [0.5, 99.5])
    return np.clip((x - lo) / (hi - lo), 0, 1)

def worley(n):
    pts = rng.random((n, 2)) * N
    y, x = np.mgrid[0:N, 0:N]
    best = np.full((N, N), 1e9)
    for px, py in pts:
        dx = np.abs(x - px); dx = np.minimum(dx, N - dx)
        dy = np.abs(y - py); dy = np.minimum(dy, N - dy)
        best = np.minimum(best, np.hypot(dx, dy))
    return norm(best)

ridged = 1 - np.abs(fbm(3.0, 3) * 2 - 1)
img = np.dstack([fbm(3.2), worley(90), norm(ridged), fbm(1.6, 6)])
Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(sys.argv[1])
