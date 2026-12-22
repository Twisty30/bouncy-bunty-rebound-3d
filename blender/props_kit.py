"""Small modelling kit used by make_props.py. Everything is authored in GODOT axes
(+X right, +Y up, +Z toward the camera) and turned into Blender's axes when an object is made.

A Part is a soup of faces with a uv and a normal for every face corner. Parts are joined into one
object by make(), which also bakes ambient occlusion into the vertex colours:
	R  random number per part (tint and grain variation)      G  ambient occlusion
	B  edge wear mask (1 on bevels)                           A  tone (what it means is up to the material)
The second uv set: x = 1 on end grain, y = height of the centre line (for the stretching coil).
"""
import math
import random
import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

rnd = random.Random(11)
STATS = {}


def rot(axis, deg):
	a = math.radians(deg); c, s = math.cos(a), math.sin(a)
	return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]],
		"z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis], float)


def unit(v):
	v = np.asarray(v, float)
	return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Part:
	def __init__(self, P, F, mat, UV=None, N=None, edge=None, tone=0.5, rand=None, angle=40.0, uvs=1.0, end=None, cy=None, smooth=None):
		self.P = np.asarray(P, float).reshape(-1, 3)
		self.F = [tuple(f) for f in F]
		self.mat = mat
		self.edge = np.zeros(len(self.P)) if edge is None else np.asarray(edge, float)
		self.tone = np.full(len(self.P), tone, float) if np.isscalar(tone) else np.asarray(tone, float)
		self.rand = rnd.random() if rand is None else rand
		self.cy = np.zeros(len(self.P)) if cy is None else np.asarray(cy, float)
		self.end = [0.0] * len(self.F) if end is None else list(end)
		self.N = auto_normals(self.P, self.F, angle) if N is None else N     # one per corner
		self.UV = boxmap(self.P, self.F, uvs) if UV is None else UV            # one per corner

	def copy(self):
		q = Part.__new__(Part)
		q.__dict__.update({k: (v.copy() if hasattr(v, "copy") else v) for k, v in self.__dict__.items()})
		return q

	def xf(self, t=(0, 0, 0), r=None, s=None):
		"""Scale, then turn (a 3x3 matrix), then move."""
		if s is not None:
			s = np.broadcast_to(np.asarray(s, float), (3,)).copy()
			self.P = self.P * s
			self.N = unit(self.N / s)
			if s.prod() < 0:
				self.flip()
		if r is not None:
			self.P = self.P @ r.T; self.N = self.N @ r.T
		self.P = self.P + np.asarray(t, float); self.cy = self.cy + t[1]
		return self

	def flip(self):
		"""Turns every face around (after mirroring)."""
		i = 0; UV = []; N = []; F = []
		for f in self.F:
			k = len(f); idx = list(range(i, i + k))[::-1]
			UV.append(self.UV[idx]); N.append(self.N[idx]); F.append(tuple(f[::-1])); i += k
		self.F = F; self.UV = np.concatenate(UV); self.N = np.concatenate(N)
		return self

	def bend(self, fn, angle=40.0):
		"""Moves the points with fn(P) -> P and works the normals out again."""
		self.P = np.asarray(fn(self.P), float); self.N = auto_normals(self.P, self.F, angle)
		return self

	def set(self, **kw):
		for k, v in kw.items():
			if k == "tone":
				v = np.full(len(self.P), v, float)
			setattr(self, k, v)
		return self


def face_normals(P, F):
	out = np.zeros((len(F), 3))
	for i, f in enumerate(F):
		q = P[list(f)]; c = q.mean(0); n = np.zeros(3)
		for j in range(len(f)):
			n += np.cross(q[j] - c, q[(j + 1) % len(f)] - c)
		out[i] = n            # length = 2 x area
	return out


def auto_normals(P, F, angle):
	"""Smooth corner normals, weighted by face area, that stay sharp across edges steeper than angle."""
	fn = face_normals(P, F); un = unit(fn); ca = math.cos(math.radians(angle))
	key = {}; ids = []
	for p in np.round(P, 5) + 0.0:
		ids.append(key.setdefault(tuple(p), len(key)))
	near = [[] for _ in key]
	for i, f in enumerate(F):
		for v in f:
			near[ids[v]].append(i)
	out = []
	for i, f in enumerate(F):
		for v in f:
			js = near[ids[v]]
			w = un[js] @ un[i] > ca
			n = (fn[js] * w[:, None]).sum(0)
			out.append(n if np.linalg.norm(n) > 1e-12 else un[i])
	return unit(np.array(out))


def boxmap(P, F, s=1.0, grain=None, off=None, half=True):
	"""Flat uv projection from the side each face looks at. grain = axis the texture's U runs along."""
	off = (rnd.random() * 7, rnd.random() * 7) if off is None else off
	fn = np.abs(face_normals(P, F)); uv = []
	for i, f in enumerate(F):
		a = int(np.argmax(fn[i])); o = [k for k in range(3) if k != a]
		if grain is not None and grain in o:
			u, v = grain, [k for k in o if k != grain][0]
		else:
			u, v = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[a]
		for k in f:
			uv.append((P[k][u] * s * (0.5 if half else 1.0) + off[0], P[k][v] * s + off[1]))
	return np.array(uv)


# ------------------------------------------------------------------ shapes

def rbox(size, r, mat, grain=None, div=(1, 1, 1), skip="", tone=0.5, wood=True, uvs=1.0, rand=None):
	"""A box with rounded edges, centred. grain: 0 / 1 / 2, default the longest side.
	skip: faces to leave out, like "-y -z"."""
	h = np.asarray(size, float) / 2; r = min(r, h.min() * 0.95)
	if grain is None:
		grain = int(np.argmax(h))
	P = []; N = []; F = []; UV = []; E = []; END = []
	ou, ov = rnd.random() * 7, rnd.random() * 7
	names = "xyz"; skip = skip.split()
	for a in range(3):
		for sg in (1, -1):
			if ("+" if sg > 0 else "-") + names[a] in skip:
				continue
			b, c = [(1, 2), (2, 0), (0, 1)][a]
			def line(ax):
				hh = h[ax] - r
				return [(-hh, -1)] + [(-hh + 2 * hh * i / div[ax], 0) for i in range(div[ax] + 1)] + [(hh, 1)]
			lb, lc = line(b), line(c); base = len(P)
			end = a == grain and wood
			for vb, eb in lb:
				for vc, ec in lc:
					q = np.zeros(3); d = np.zeros(3)
					q[a] = sg * (h[a] - r); q[b] = vb; q[c] = vc
					d[a] = sg; d[b] = eb; d[c] = ec
					d = unit(d); p = q + d * r
					P.append(p); N.append(d); E.append(1.0 if (eb or ec) else 0.0)
					if end:
						UV.append((p[b] * uvs, p[c] * uvs))
					else:
						o = b if c == grain else c
						g = grain if a != grain else b
						UV.append((p[g] * 0.5 * uvs + ou, (p[o] + (0.37 * a + 0.71 * sg)) * uvs + ov))
			nb, nc = len(lb), len(lc)
			for i in range(nb - 1):
				for j in range(nc - 1):
					k = base + i * nc + j
					f = (k, k + nc, k + nc + 1, k + 1)
					F.append(f if sg > 0 else f[::-1]); END.append(1.0 if end else 0.0)
	N = np.array(N); UV = np.array(UV); idx = [v for f in F for v in f]
	return Part(P, F, mat, UV=UV[idx], N=N[idx], edge=E, tone=tone, end=END, rand=rand)


def loft(loops, mat, closed=True, cap0=False, cap1=False, angle=40.0, tone=0.5, edge=None, uvs=1.0, ring_uv=True, cy=None):
	"""Skin over a list of loops with the same number of points. Seen from outside, loops go
	counter-clockwise around their direction of travel. edge: wear per loop."""
	n = len(loops[0]); m = len(loops)
	P = np.concatenate([np.asarray(l, float).reshape(-1, 3) for l in loops]); F = []; UV = []
	per = max(sum(np.linalg.norm(np.asarray(l)[i] - np.asarray(l)[i - 1]) for i in range(n)) for l in loops)
	per = max(1, round(per * uvs)) if closed else per * uvs
	run = np.zeros(m)
	for i in range(1, m):
		run[i] = run[i - 1] + np.linalg.norm(np.asarray(loops[i]) - np.asarray(loops[i - 1]), axis=1).mean() * uvs
	for i in range(m - 1):
		for j in range(n if closed else n - 1):
			k = (j + 1) % n
			F.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
			u0, u1 = j / n * per, (j + 1) / n * per
			UV += [(u0, run[i]), (u1, run[i]), (u1, run[i + 1]), (u0, run[i + 1])]
	for cap, i, sgn in ((cap0, 0, -1), (cap1, m - 1, 1)):
		if cap:
			f = tuple(range(i * n, i * n + n)); f = f if sgn > 0 else f[::-1]
			F.append(f); L = P[list(f)]; c = L.mean(0)
			ax = int(np.argmax(np.abs(face_normals(P, [f])[0]))); o = [k for k in range(3) if k != ax]
			UV += [((q[o[0]] - c[o[0]]) * uvs, (q[o[1]] - c[o[1]]) * uvs) for q in L]
	E = None if edge is None else np.repeat(np.asarray(edge, float), n)
	T = tone if np.isscalar(tone) else np.repeat(np.asarray(tone, float), n)
	return Part(P, F, mat, UV=np.array(UV), edge=E, tone=T, angle=angle, cy=cy)


def lathe(profile, segs, mat, angle=40.0, edge=None, tone=0.5, uvs=1.0, sweep=360.0, squash=1.0):
	"""Turns (radius, y) points around Y. Points go from the bottom to the top on the outside."""
	loops = []; closed = sweep >= 360.0; n = segs if closed else segs + 1
	for r, y in profile:
		a = np.radians(sweep) * np.arange(n) / segs
		loops.append(np.stack([np.sin(a) * max(r, 1e-4), np.full(n, y), np.cos(a) * max(r, 1e-4) * squash], 1))
	return loft(loops, mat, closed=closed, angle=angle, edge=edge, tone=tone, uvs=uvs)


def tube(path, radius, segs, mat, closed=False, caps=True, uvs=1.0, tone=0.5, flat=1.0, up=(0, 1, 0), angle=60.0):
	"""A round bar along a path. radius: number or one per point. flat < 1 squashes it along `up`."""
	path = np.asarray(path, float); n = len(path); R = np.full(n, radius, float) if np.isscalar(radius) else np.asarray(radius, float)
	T = unit(np.roll(path, -1, 0) - np.roll(path, 1, 0)) if closed else unit(np.gradient(path, axis=0))
	loops = []; prev = None; run = 0.0; runs = []
	for i in range(n):
		ref = np.asarray(up, float) if prev is None else prev
		b = ref - T[i] * (ref @ T[i])
		if np.linalg.norm(b) < 1e-4:
			b = np.cross(T[i], [1, 0.1, 0])
		b = unit(b); prev = b; s = np.cross(b, T[i])
		a = 2 * np.pi * np.arange(segs) / segs
		loops.append(path[i] + R[i] * (np.outer(np.cos(a), s) + np.outer(np.sin(a), b) * flat))
	if closed:
		loops.append(loops[0])
	m = len(loops); P = np.concatenate(loops); F = []; UV = []
	for i in range(m):
		if i: run += np.linalg.norm(path[i % n] - path[(i - 1) % n])
		runs.append(run * uvs)
	for i in range(m - 1):
		for j in range(segs):
			k = (j + 1) % segs
			F.append((i * segs + j, i * segs + k, (i + 1) * segs + k, (i + 1) * segs + j))
			UV += [(runs[i], j / segs), (runs[i], (j + 1) / segs), (runs[i + 1], (j + 1) / segs), (runs[i + 1], j / segs)]
	if caps and not closed:
		for i, rev in ((0, True), (m - 1, False)):
			f = tuple(range(i * segs, i * segs + segs)); f = f[::-1] if rev else f
			F.append(f); UV += [(runs[i], 0.5)] * segs
	cy = np.repeat([path[i % n][1] for i in range(m)], segs)
	return Part(P, F, mat, UV=np.array(UV), tone=tone, cy=cy, angle=angle)


def ball(r, segs, rings, mat, tone=0.5, top=1.0, edge=None):
	"""Ellipsoid (r = number or 3 radii). top < 1 keeps only the upper part, as a dome."""
	r = np.broadcast_to(np.asarray(r, float), (3,)); loops = []
	for i in range(rings + 1):
		t = np.pi * (1 - i / rings * top) if top < 1 else np.pi * (1 - i / rings)
		if top < 1:
			t = np.pi * top * (1 - i / rings)
		a = 2 * np.pi * np.arange(segs) / segs; s = max(math.sin(t), 1e-4)
		loops.append(np.stack([np.sin(a) * s * r[0], np.full(segs, math.cos(t)) * r[1], np.cos(a) * s * r[2]], 1))
	return loft(loops, mat, tone=tone, angle=80)


def inset(poly, d):
	"""Moves the points of a counter-clockwise 2D outline inward by d."""
	poly = np.asarray(poly, float); a = np.roll(poly, 1, 0); b = np.roll(poly, -1, 0)
	e0 = unit(poly - a); e1 = unit(b - poly)
	n0 = np.stack([-e0[:, 1], e0[:, 0]], 1); n1 = np.stack([-e1[:, 1], e1[:, 0]], 1)
	m = unit(n0 + n1); c = np.maximum((m * n0).sum(1), 0.35)
	return poly + m * (d / c)[:, None]


def round_corners(poly, r, k=3):
	"""Rounds the corners of a 2D outline. r: one radius, or one for every corner."""
	poly = np.asarray(poly, float); n = len(poly); out = []
	R = [r] * n if np.isscalar(r) else r
	for i in range(n):
		p, a, b = poly[i], poly[i - 1], poly[(i + 1) % n]
		da, db = np.linalg.norm(a - p), np.linalg.norm(b - p); q = min(R[i], da * 0.48, db * 0.48)
		if q < 1e-4:
			out.append(p); continue
		s, e = p + (a - p) / da * q, p + (b - p) / db * q
		for j in range(k + 1):
			t = j / k
			out.append((1 - t) ** 2 * s + 2 * t * (1 - t) * p + t * t * e)
	return np.array(out)


def ccw(poly):
	poly = np.asarray(poly, float); x, y = poly[:, 0], poly[:, 1]
	return poly if (x * np.roll(y, -1) - np.roll(x, -1) * y).sum() > 0 else poly[::-1]


def extrude(poly, depth, bevel, mat, back=True, tone=0.5, uvs=1.0, grain=None, angle=40.0):
	"""2D outline in XY, pushed out along Z (centred), with rounded edges."""
	poly = ccw(poly); h = depth / 2; b = min(bevel, h * 0.95)
	mid = 0.293 * b
	rows = [(b, -h, 0), (mid, -h + mid, 1), (0, -h + b, 0), (0, h - b, 0), (mid, h - mid, 1), (b, h, 0)]
	if not back:
		rows = [(0, -h, 0)] + rows[3:]
	loops = []; E = []
	for d, z, e in rows:
		q = inset(poly, d) if d else poly
		loops.append(np.column_stack([q, np.full(len(q), z)])); E.append(e)
	p = loft(loops, mat, cap0=back, cap1=True, edge=E, tone=tone, angle=angle)
	p.UV = boxmap(p.P, p.F, uvs, grain, half=grain is not None)
	if grain is not None:
		fn = unit(face_normals(p.P, p.F)); p.end = [1.0 if abs(n[grain]) > 0.75 else 0.0 for n in fn]
	return p


def pillow(outline, height, rings, mat, back=1.0, power=2.2, tone=0.5, sharp=1.0):
	"""A puffy shape: the outline swells up to `height` in the middle, front and back."""
	outline = ccw(outline); n = len(outline); c = outline.mean(0)
	ts = [math.sin(math.pi / 2 * i / rings) for i in range(rings, -1, -1)]     # 1 (rim) .. 0 (middle)
	def side(z):
		return [np.column_stack([c + (outline - c) * max(t, 1e-4), np.full(n, z * (1 - t ** power) ** (1 / power * sharp))]) for t in ts]
	front = side(height); rear = side(-height * back)[::-1]
	return loft(rear[:-1] + front, mat, tone=tone, angle=75)


def dome2d(outline, z0, height, rings, mat, power=2.4, tone=0.5):
	"""A flat 2D outline that bulges toward +Z, with no back: for embossed shapes."""
	outline = ccw(outline); c = outline.mean(0); loops = []; n = len(outline)
	for i in range(rings + 1):
		t = math.cos(math.pi / 2 * i / (rings + 0.7))
		loops.append(np.column_stack([c + (outline - c) * t, np.full(n, z0 + height * (1 - t ** power) ** (1 / power))]))
	return loft(loops, mat, cap1=True, tone=tone, angle=75)


def bar(a, b, w, h, mat, tone=0.5):
	"""A thin raised stroke from a to b (3D points, on a plane facing +Z), 10 triangles."""
	a = np.asarray(a, float); b = np.asarray(b, float); d = unit(b - a); s = np.array([-d[1], d[0], 0]) * w / 2
	a = a - d * w * 0.4; b = b + d * w * 0.4; up = np.array([0, 0, h])
	lo = [a - s, b - s, b + s, a + s]; hi = [q * 1 + up for q in lo]
	F = [(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
	return Part(lo + hi, F, mat, angle=20, tone=tone)


def from_mesh(me, mat, angle=40.0, uvs=1.0, tone=0.5, rand=None, half=False):
	"""A Part out of a Blender mesh that was already modelled in Godot axes."""
	P = np.array([v.co[:] for v in me.vertices]); F = [tuple(p.vertices) for p in me.polygons]
	p = Part(P, F, mat, angle=angle, tone=tone, rand=rand)
	p.UV = boxmap(P, F, uvs, half=half)
	return p


# ------------------------------------------------------------------ finishing

_dirs = None


def hemisphere(n=36):
	global _dirs
	if _dirs is None:
		out = []
		for i in range(n):
			z = math.sqrt((i + 0.5) / n); a = i * 2.399963; s = math.sqrt(1 - z * z)     # cosine weighted
			out.append((s * math.cos(a), s * math.sin(a), z))
		_dirs = np.array(out)
	return _dirs


def bake_ao(P, F, corner_v, N, reach, ground):
	tree = BVHTree.FromPolygons([tuple(p) for p in P], F)
	H = hemisphere(); cache = {}; out = np.ones(len(corner_v))
	for i, v in enumerate(corner_v):
		n = N[i]; key = (v, round(n[0], 1), round(n[1], 1), round(n[2], 1))
		if key not in cache:
			t = unit(np.cross(n, [0.31, 0.9, 0.2] if abs(n[1]) < 0.9 else [1, 0, 0])); b = np.cross(n, t)
			o = P[v] + n * 0.006; D = H[:, :1] * t + H[:, 1:2] * b + H[:, 2:] * n; hit = 0.0; org = Vector(o)
			for d in D:
				q = tree.ray_cast(org, Vector(d), reach)
				if q[0] is not None:
					hit += 1.0 - 0.6 * q[3] / reach
				elif ground is not None and d[1] < 0 and (o[1] - ground) / -d[1] < reach:
					hit += 1.0 - 0.6 * ((o[1] - ground) / -d[1]) / reach
			cache[key] = 1.0 - hit / len(D)
		out[i] = cache[key]
	return out


def godot_to_blender(a):
	return np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)


def make(name, parts, ao=0.35, ground=None):
	"""Joins the parts into one Blender object with its vertex colours, uvs and normals."""
	P = []; F = []; UV = []; N = []; C = []; UV2 = []; M = []; mats = []; base = 0; CV = []
	for p in parts:
		if p.mat not in mats:
			mats.append(p.mat)
		P.append(p.P); mi = mats.index(p.mat)
		for f, e in zip(p.F, p.end):
			F.append(tuple(v + base for v in f)); M.append(mi)
			for v in f:
				C.append((p.rand, 1.0, p.edge[v], p.tone[v])); UV2.append((e, 1.0 - p.cy[v])); CV.append(v + base)   # 1 - y: the exporter flips V
		UV.append(p.UV); N.append(p.N); base += len(p.P)
	P = np.concatenate(P); UV = np.concatenate(UV); N = np.concatenate(N); C = np.array(C)
	if ao:
		C[:, 1] = bake_ao(P, F, CV, N, ao, ground)
	me = bpy.data.meshes.new(name)
	me.from_pydata([tuple(q) for q in godot_to_blender(P)], [], F)
	for m in mats:
		me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
	me.polygons.foreach_set("material_index", M)
	me.polygons.foreach_set("use_smooth", [True] * len(F))
	l = me.uv_layers.new(name="UVMap"); l.data.foreach_set("uv", (UV * [1, 1]).astype(np.float32).ravel())
	l = me.uv_layers.new(name="UV2"); l.data.foreach_set("uv", np.array(UV2, np.float32).ravel())
	col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); col.data.foreach_set("color", C.astype(np.float32).ravel())
	me.color_attributes.active_color = col
	me.uv_layers.active_index = 0
	me.normals_split_custom_set([tuple(q) for q in godot_to_blender(N)])
	ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
	STATS[name] = sum(len(f) - 2 for f in F)
	return ob


def wobble(p, amount, scale=1.0, seed=0.0):
	"""A little hand-made unevenness."""
	def fn(P):
		return np.array([q + amount * np.array(noise.noise_vector(Vector(q * scale + seed))) for q in P])
	return p.bend(fn)
