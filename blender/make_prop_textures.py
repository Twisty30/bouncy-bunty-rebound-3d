"""Makes the tileable textures of the 3D props (textures3d/props). Plain Python with numpy.

    python make_prop_textures.py <folder to write to>

wood_col / wood_n / wood_orm    growth rings, knots, fibres and cracks. The grain runs along U.
stone_col / stone_n / stone_orm warm sandstone with layers, pits and hairline cracks
metal_n / metal_orm             scratches, dents, smudges (R = scratches, G = roughness, B = grime)
noise                           R soft cloud noise, G cell noise, B fine noise (for the shaders)
The orm files are packed: R = cavity (dark cracks), G = roughness, B = height.
"""
import sys, os
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
rng = np.random.default_rng(7)


def perlin(h, w, fy, fx, seed):
	"""Tileable gradient noise, fy x fx cells, about -1..1."""
	r = np.random.default_rng(seed)
	ang = r.uniform(0, 2 * np.pi, (fy, fx))
	gy, gx = np.sin(ang), np.cos(ang)
	y = np.arange(h) * fy / h
	x = np.arange(w) * fx / w
	yi, xi = np.floor(y).astype(int), np.floor(x).astype(int)
	yf, xf = (y - yi)[:, None], (x - xi)[None, :]
	sy = yf ** 3 * (yf * (yf * 6 - 15) + 10)
	sx = xf ** 3 * (xf * (xf * 6 - 15) + 10)

	def g(oy, ox):
		a = np.ix_((yi + oy) % fy, (xi + ox) % fx)
		return gy[a] * (yf - oy) + gx[a] * (xf - ox)
	n0 = g(0, 0) * (1 - sx) + g(0, 1) * sx
	n1 = g(1, 0) * (1 - sx) + g(1, 1) * sx
	return (n0 * (1 - sy) + n1 * sy) * 1.5


def fbm(h, w, fy, fx, octaves, seed, gain=0.5):
	out = np.zeros((h, w)); amp = 1.0; tot = 0.0
	for o in range(octaves):
		out += amp * perlin(h, w, fy * 2 ** o, fx * 2 ** o, seed + o * 17)
		tot += amp; amp *= gain
	return out / tot


def cells(h, w, n, seed):
	"""Tileable cell noise of n points: distance to the nearest point, and to the cell's border."""
	r = np.random.default_rng(seed)
	pts = r.uniform(0, 1, (n, 2))
	y, x = np.mgrid[0:h, 0:w]
	y = y / h; x = x / w
	d1 = np.full((h, w), 9.0); d2 = np.full((h, w), 9.0)
	v1 = np.zeros((h, w, 2)); v2 = np.zeros((h, w, 2))
	for py, px in pts:
		dy = (y - py + 0.5) % 1 - 0.5
		dx = (x - px + 0.5) % 1 - 0.5
		d = dx * dx + dy * dy
		v = np.stack([dx, dy], -1)
		near = d < d1; next_ = ~near & (d < d2)
		d2 = np.where(near, d1, np.where(next_, d, d2))
		v2 = np.where(near[..., None], v1, np.where(next_[..., None], v, v2))
		d1 = np.where(near, d, d1); v1 = np.where(near[..., None], v, v1)
	gap = np.linalg.norm(v1 - v2, axis=-1) + 1e-6
	return np.sqrt(d1), (d2 - d1) / (2 * gap)


def blur(a, s):
	"""Wrapping gaussian blur, through the frequency domain."""
	h, w = a.shape
	fy = np.fft.fftfreq(h)[:, None]; fx = np.fft.rfftfreq(w)[None, :]
	return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * s) ** 2 * (fx ** 2 + fy ** 2)), s=a.shape)


def norm01(a):
	lo, hi = np.percentile(a, 0.5), np.percentile(a, 99.5)
	return np.clip((a - lo) / (hi - lo), 0, 1)


def smooth(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


def save(name, rgb):
	a = np.clip(np.asarray(rgb) * 255 + 0.5, 0, 255).astype(np.uint8)
	Image.fromarray(a).save(os.path.join(OUT, name + ".png"), optimize=True)
	print(name, a.shape)


def normal_map(height, strength):
	"""Height (in texels) to an OpenGL style (Y up) normal map."""
	dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * strength
	dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * strength
	n = np.stack([-dx, dy, np.ones_like(dx)], -1)
	return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def mix(a, b, t):
	return np.asarray(a)[None, None] * (1 - t[..., None]) + np.asarray(b)[None, None] * t[..., None]


def lines(h, w, count, seed, len_lo, len_hi, slope=0.0, width=1.0, wander=0.0):
	"""Thin wrapping strokes, mostly along x. Returns 0..1."""
	r = np.random.default_rng(seed)
	out = np.zeros((h, w))
	for _ in range(count):
		L = int(r.uniform(len_lo, len_hi) * w)
		x0, y0 = r.uniform(0, w), r.uniform(0, h)
		sl = r.normal(0, slope) if slope < 5 else np.tan(r.uniform(-1.5, 1.5))
		t = np.arange(L)
		run = 1.0 / np.sqrt(1 + sl * sl)
		xs = x0 + t * run
		ys = y0 + t * run * sl + wander * np.sin(t / max(L, 1) * r.uniform(2, 9) + r.uniform(0, 6)) * h
		a = np.sin(np.pi * (t + 0.5) / L) ** 0.5 * r.uniform(0.35, 1.0)
		xi = xs.astype(int) % w
		for oy in range(-2, 4):
			yy = np.floor(ys).astype(int) + oy
			d = np.abs(yy + 0.5 - ys) / width
			np.maximum.at(out, (yy % h, xi), a * np.clip(1.2 - d, 0, 1))
	return out


def wood(S=1024):
	y, x = np.mgrid[0:S, 0:S] / S          # x along the grain, y across
	warp = 0.95 * perlin(S, S, 3, 2, 1) + 0.38 * perlin(S, S, 7, 3, 2) + 0.12 * perlin(S, S, 20, 6, 3)
	f = y * 23 + warp * 1.75
	knots = [(0.20, 0.24, 1.0), (0.71, 0.63, 1.25), (0.47, 0.86, 0.62), (0.93, 0.10, 0.6)]
	core = np.zeros((S, S)); halo = np.zeros((S, S))
	for kx, ky, k in knots:
		dx = (x - kx + 0.5) % 1 - 0.5; dy = (y - ky + 0.5) % 1 - 0.5
		dx = dx + 0.006 * perlin(S, S, 9, 9, int(kx * 99))
		d2 = (dx / (0.060 * k)) ** 2 + (dy / (0.030 * k)) ** 2
		f += 4.2 * k * np.exp(-d2 * 0.42)
		core = np.maximum(core, 1 - smooth(0.05, 0.34, d2))
		halo = np.maximum(halo, np.exp(-d2 * 0.55))
	p = f - np.floor(f)
	ringno = np.floor(f)
	late = p ** 2.4 * (1 - smooth(0.93, 1.0, p))          # early wood slowly darkens, then snaps back
	vary = 0.55 + 0.45 * np.sin(ringno * 2.399 + 1.0)      # some rings are stronger than others
	late *= 0.55 + 0.6 * vary
	fibre = 0.6 * perlin(S, S, 256, 10, 11) + 0.6 * perlin(S, S, 128, 5, 12) + 0.35 * perlin(S, S, 340, 28, 13)
	pores = lines(S, S, 2600, 21, 0.008, 0.045, 0.01, 0.75)
	cracks = lines(S, S, 13, 22, 0.16, 0.5, 0.012, 1.5, 0.004)
	broad = fbm(S, S, 3, 2, 3, 31)
	dark = np.clip(0.60 * late + 0.13 * fibre + 0.34 * pores * (0.4 + 0.6 * late) + 0.14 * broad + 0.10, 0, 1)
	light = (0.93, 0.76, 0.56); mid = (0.70, 0.46, 0.27); deep = (0.33, 0.175, 0.095)
	col = np.where((dark < 0.5)[..., None], mix(light, mid, np.clip(dark * 2, 0, 1)), mix(mid, deep, np.clip(dark * 2 - 1, 0, 1)))
	col = col * (1 + 0.05 * np.sin(ringno * 1.7)[..., None] * np.array([1.0, 0.8, 0.5]))
	col *= 1 - (0.45 * halo ** 1.5)[..., None] * np.array([0.7, 0.95, 1.1])
	col = col * (1 - core[..., None] * 0.62)
	col *= 1 - cracks[..., None] * 0.8
	height = -1.1 * late + 0.55 * fibre - 1.3 * pores - 5.0 * blur(cracks, 0.7) - 1.2 * core + 1.4 * halo
	height = height + 3.0 * broad
	rough = np.clip(0.66 + 0.16 * dark + 0.10 * pores + 0.05 * fibre - 0.10 * core, 0, 1)
	cav = np.clip(1 - 0.75 * blur(cracks, 1.2) * 1.6 - 0.30 * pores - 0.25 * core, 0, 1)
	save("wood_col", col)
	save("wood_n", normal_map(height, 0.85))
	save("wood_orm", np.stack([cav, rough, norm01(height)], -1))


def stone(S=1024):
	y, x = np.mgrid[0:S, 0:S] / S
	w1 = fbm(S, S, 4, 4, 5, 41); w2 = fbm(S, S, 5, 5, 5, 43)
	layers = 0.5 + 0.5 * np.sin(2 * np.pi * (y * 7 + 0.55 * perlin(S, S, 3, 2, 45) + 0.12 * w1))
	grain = perlin(S, S, 200, 200, 47) * 0.6 + perlin(S, S, 340, 340, 48) * 0.6
	_, border = cells(S, S, 16, 49)
	# cell borders, bent by a warp of the picture itself so the cracks wander
	wy = (np.arange(S)[:, None] + 26 * fbm(S, S, 7, 7, 5, 52)).astype(int) % S
	wx = (np.arange(S)[None, :] + 26 * fbm(S, S, 7, 7, 5, 54)).astype(int) % S
	edge = blur(border[wy, wx], 0.7)
	hair = (1 - smooth(0.0008, 0.0034, edge)) * smooth(-0.2, 0.3, w2 + 0.04)
	speck = blur(np.random.default_rng(51).normal(0, 1, (S, S)), 3.2)
	speck = speck / speck.std() + 0.9 * fbm(S, S, 6, 6, 3, 53)
	pits = smooth(2.05, 2.7, speck)
	lumps = fbm(S, S, 8, 8, 5, 55)
	t = np.clip(0.45 + 0.28 * (layers - 0.5) + 0.55 * w1 + 0.10 * grain, 0, 1)
	col = mix((0.70, 0.50, 0.34), (0.95, 0.80, 0.60), t)
	col *= (1 + 0.22 * w2[..., None] * np.array([1.0, 0.7, 0.4]))
	col *= 1 - 0.72 * hair[..., None]
	col *= 1 - 0.42 * pits[..., None]
	height = 7.0 * lumps + 1.4 * layers + 0.9 * grain - 6.0 * blur(hair, 0.8) - 5.0 * blur(pits, 1.0)
	cav = np.clip(1 - 0.85 * blur(hair, 1.4) * 1.5 - 0.6 * blur(pits, 1.5), 0, 1)
	rough = np.clip(0.84 + 0.10 * grain - 0.08 * layers, 0, 1)
	save("stone_col", col)
	save("stone_n", normal_map(height, 0.8))
	save("stone_orm", np.stack([cav, rough, norm01(height)], -1))


def metal(S=512):
	fine = lines(S, S, 420, 61, 0.03, 0.22, 9.0, 0.55)
	deep = lines(S, S, 26, 62, 0.08, 0.35, 9.0, 0.9)
	smudge = fbm(S, S, 3, 3, 5, 63)
	grime = norm01(fbm(S, S, 5, 5, 6, 64) + 0.35 * perlin(S, S, 60, 60, 65))
	d1, _ = cells(S, S, 60, 66)
	dents = 1 - smooth(0.0, 0.05, d1)
	height = 2.2 * fbm(S, S, 6, 6, 4, 67) - 1.5 * dents - 0.7 * fine - 2.0 * deep
	rough = np.clip(0.5 + 0.55 * smudge + 0.25 * fine + 0.1 * perlin(S, S, 120, 120, 68), 0, 1)
	save("metal_n", normal_map(height, 0.7))
	save("metal_orm", np.stack([np.clip(fine * 0.6 + deep, 0, 1), rough, grime], -1))


def noise(S=256):
	f1, _ = cells(S, S, 40, 71)
	save("noise", np.stack([norm01(fbm(S, S, 4, 4, 5, 72)), norm01(f1), norm01(fbm(S, S, 16, 16, 4, 73))], -1))


if __name__ == "__main__":
	os.makedirs(OUT, exist_ok=True)
	wood(); stone(); metal(); noise()
