"""Builds models/props.glb: every gameplay object of the 3D game (coins, crates, platforms, ...).

    blender --background --factory-startup --python make_props.py -- <out.glb>

Every object is authored around its own origin (see props3d/props.gd, which puts the pieces together
and gives them their materials by name). Units: 1 = one tile. Needs props_kit.py next to it.
"""
import math
import os
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import props_kit as K
from props_kit import rbox, lathe, loft, tube, ball, extrude, pillow, dome2d, bar, make, rot, rnd, unit, Part

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "props.glb"
ZC = -0.1         # middle of the walkable corridor
DEPTH = 2.4


def circle(r, n, cx=0.0, cy=0.0, ry=None, a0=0.0):
	a = a0 + 2 * np.pi * np.arange(n) / n
	return np.column_stack([cx + np.cos(a) * r, cy + np.sin(a) * (ry or r)])


def nail(at, r=0.024, mat="iron", face="z", h=0.012, segs=7):
	"""A domed nail or rivet head. face: the way it looks, like "z" or "-x"."""
	loops = []
	for q, y in ((r, 0), (r * 0.62, h)):
		a = 2 * np.pi * np.arange(segs) / segs; loops.append(np.column_stack([np.sin(a) * q, np.full(segs, y), np.cos(a) * q]))
	return [loft(loops, mat, cap1=True, angle=75).xf(r=FACE[face]).xf(at)]


FACE = {"y": np.eye(3), "z": rot("x", 90), "-z": rot("x", -90), "x": rot("z", -90), "-x": rot("z", 90), "-y": rot("x", 180)}


# ================================================================ pickups

def paw(z, h, s, mat, rings=2):
	"""An embossed bear paw facing +Z: one big pad and four toes."""
	pad = []
	for i in range(14):
		a = 2 * math.pi * i / 14 + math.pi / 2
		r = 0.118 * (1 + 0.13 * math.cos(3 * (a - math.pi / 2)))
		pad.append((math.cos(a) * r * 1.16, -0.065 + math.sin(a) * r * 0.92))
	out = [dome2d(np.array(pad) * s, z, h, rings, mat)]
	for x, y, rx, ry, t in ((-0.155, 0.045, 0.042, 0.058, 24), (-0.057, 0.125, 0.045, 0.064, 7), (0.057, 0.125, 0.045, 0.064, -7), (0.155, 0.045, 0.042, 0.058, -24)):
		toe = circle(rx, 9, ry=ry) @ rot("z", t)[:2, :2].T + [x, y]
		out.append(dome2d(toe * s, z, h * 0.9, 1 if rings < 2 else rings, mat))
	return out


def coin():
	prof = [(0.262, -0.050), (0.287, -0.079), (0.342, -0.079), (0.375, -0.042), (0.375, 0.042), (0.342, 0.079), (0.287, 0.079), (0.262, 0.050)]
	n = 34
	loops = lathe(prof, n, "coin", angle=52, edge=[0, .8, 1, .5, .5, 1, .8, 0]).xf(r=FACE["z"])
	parts = [loops]
	for sg in (1, -1):
		disc = Part(np.column_stack([circle(0.262, n), np.zeros(n)]), [tuple(range(n))], "coin", angle=20, uvs=1)
		disc.xf(r=None if sg > 0 else rot("y", 180)).xf((0, 0, 0.050 * sg)); parts.append(disc)
		for p in paw(0.048, 0.030, 1.02, "coin", 1):
			p.edge[:] = 0.5
			parts.append(p if sg > 0 else p.xf(r=rot("y", 180)))
	for p in parts:
		p.rand = 0.5
	make("coin", parts, ao=0.12)


def polytope(planes, box=2.0):
	"""The solid inside all planes (normal, distance): crystals and cut stones."""
	bm = bmesh.new(); bmesh.ops.create_cube(bm, size=box * 2)
	for n, d in planes:
		n = Vector(n).normalized()
		g = bm.verts[:] + bm.edges[:] + bm.faces[:]
		r = bmesh.ops.bisect_plane(bm, geom=g, plane_co=n * d, plane_no=n, clear_outer=True, dist=1e-6)
		es = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
		if es:
			bmesh.ops.edgenet_fill(bm, edges=es)
	bmesh.ops.dissolve_limit(bm, angle_limit=0.002, verts=bm.verts[:], edges=bm.edges[:])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	me = bpy.data.meshes.new("poly"); bm.to_mesh(me); bm.free()
	return me


def gem():
	pl = [((0, 1, 0), 0.30)]
	for i in range(8):
		a = math.radians(45 * i); b = a + math.radians(22.5)
		pl.append(((math.cos(a), 0.95, math.sin(a)), 0.372))           # crown mains
		pl.append(((math.cos(b), 1.75, math.sin(b)), 0.345))           # star facets
		pl.append(((math.cos(b), 0.42, math.sin(b)), 0.402))           # upper girdle
		pl.append(((math.cos(b), -1.02, math.sin(b)), 0.300))          # pavilion mains
		pl.append(((math.cos(a), -0.70, math.sin(a)), 0.3265))         # lower girdle
	make("gem", [K.from_mesh(polytope(pl), "gem", angle=1)], ao=0)


def shard():
	pl = []
	for i, (a, d, t) in enumerate(((0, .33, .10), (58, .30, .16), (124, .34, .08), (178, .29, .14), (241, .33, .11), (300, .31, .17))):
		a = math.radians(a)
		pl.append(((math.cos(a), -t * 0.9, math.sin(a)), d))
	for a, s, d in ((25, .62, .69), (95, .80, .655), (165, .55, .70), (232, .74, .665), (290, .66, .70), (340, .9, .69)):
		a = math.radians(a); pl.append(((math.cos(a), s, math.sin(a)), d * 0.62 if s > .7 else d * 0.57))
	for a, s, d in ((10, .60, .5), (82, .50, .52), (150, .62, .5), (215, .52, .51), (285, .58, .5)):
		a = math.radians(a); pl.append(((math.cos(a), -s, math.sin(a)), d * 0.80))
	me = polytope(pl); ys = [v.co.y for v in me.vertices]; lo, hi = min(ys), max(ys)
	k = 1.6 / (hi - lo)
	for v in me.vertices:
		v.co.y = (v.co.y - (lo + hi) / 2) * k
	make("shard", [K.from_mesh(me, "crystal", angle=1)], ao=0)


def heart():
	loops = []; R, S = 15, 30
	for i in range(R + 1):
		t = math.pi * (1 - i / R); row = []
		for j in range(S):
			a = 2 * math.pi * j / S + math.pi / S * 0
			x = math.sin(a) * max(math.sin(t), 1e-3); z = math.cos(a) * max(math.sin(t), 1e-3); y = math.cos(t)
			ax = math.sqrt(x * x + 0.012)
			y2 = y * 0.90 + ax * math.sqrt(max(1.55 - ax * 0.55, 0)) * 0.72
			z2 = z * (0.60 + 0.16 * y2)
			row.append((x * 0.445, y2 * 0.43 - 0.125, z2 * 0.445))
		loops.append(np.array(row))
	make("heart", [loft(loops, "heart", angle=70)], ao=0.25)


def star_outline(R, q, n=5, round_tip=0.30, k=4, a0=90):
	pts = []; rr = []
	for i in range(n * 2):
		a = math.radians(a0 + 180 / n * i); r = R if i % 2 == 0 else q
		pts.append((math.cos(a) * r, math.sin(a) * r)); rr.append(R * round_tip if i % 2 == 0 else R * 0.16)
	return K.round_corners(pts, rr, k)


def star():
	o = star_outline(0.62, 0.315, round_tip=0.42, k=5)
	body = pillow(o, 0.215, 5, "star", power=1.75)
	parts = [body]
	for sg in (1, -1):
		eyes = []
		for x in (-0.092, 0.092):
			e = ball((0.043, 0.088, 0.03), 12, 8, "eye").xf((x, 0.035, 0.197)); eyes.append(e)
			eyes.append(ball((0.015, 0.022, 0.012), 8, 5, "eye_glint").xf((x + 0.012, 0.075, 0.222)))
		for e in eyes:
			parts.append(e if sg > 0 else e.xf(r=rot("y", 180)))
	make("star", parts, ao=0.2)


def clock():
	# brass rims front and back, a glowing face, hour marks, and hands as their own objects
	parts = [lathe([(0.285, -0.055), (0.30, -0.075), (0.335, -0.075), (0.352, -0.05), (0.352, 0.05), (0.335, 0.075), (0.30, 0.075), (0.285, 0.055), (0.285, -0.055)], 32, "brass", angle=50, edge=[0, 1, 1, 1, 1, 1, 1, 0, 0]).xf(r=FACE["z"])]
	for sg in (1, -1):
		side = [Part(np.column_stack([circle(0.29, 32), np.full(32, 0.035)]), [tuple(range(32))], "clock_face", angle=20)]
		for h in range(12):
			a = math.radians(30 * h); L = 0.055 if h % 3 == 0 else 0.03; d = np.array([math.sin(a), math.cos(a), 0])
			side.append(bar(d * (0.262 - L) + [0, 0, 0.034], d * 0.262 + [0, 0, 0.034], 0.022 if h % 3 == 0 else 0.013, 0.008, "clock_ink"))
		side.append(lathe([(0.03, 0), (0.03, 0.02), (0.012, 0.03)], 10, "brass").xf(r=FACE["z"]).xf((0, 0, 0.05)))
		parts += side if sg > 0 else [p.xf(r=rot("y", 180)) for p in side]
	# crown on top, so it reads as a stopwatch
	parts.append(lathe([(0.035, 0.34), (0.035, 0.40), (0.062, 0.405), (0.066, 0.42), (0.066, 0.455), (0.05, 0.47), (0.001, 0.472)], 12, "brass", angle=50))
	for sg in (1, -1):
		parts.append(tube([(0.235 * sg, 0.265, 0), (0.285 * sg, 0.325, 0)], 0.028, 8, "brass"))
	make("clock", parts, ao=0.15)
	for name, L, w in (("clock_hour", 0.145, 0.034), ("clock_minute", 0.215, 0.024)):
		o = [(-w * 0.45, -0.035), (w * 0.45, -0.035), (w * 0.5, L * 0.72), (w * 0.95, L * 0.72), (0, L), (-w * 0.95, L * 0.72), (-w * 0.5, L * 0.72)]
		make(name, [extrude(o, 0.012, 0.003, "clock_ink")], ao=0)


# ================================================================ blocks

def crate_face(z, tones):
	"""One side of the crate facing +Z: boards behind, a brace across, nails."""
	ps = []; n = 4; w = 0.76 / n
	for i in range(n):
		ps.append(rbox((w - 0.010, 0.76, 0.05), 0.012, "wood", grain=1, div=(1, 2, 1), skip="-z -y +y", tone=tones[0] + rnd.uniform(-0.10, 0.10)).xf((-0.38 + w * (i + 0.5), 0, z - 0.080 + rnd.uniform(-0.004, 0.004))))
	b = rbox((1.02, 0.150, 0.05), 0.016, "wood", grain=0, div=(5, 1, 1), skip="-z -x +x", tone=tones[1])
	ps.append(b.xf((0, 0, z - 0.040), r=rot("z", -45)))
	for x, y in ((-0.265, 0.315), (-0.315, 0.265), (0.265, -0.315), (0.315, -0.265)):
		ps += nail((x * 0.93, y * 0.93, z - 0.016), 0.019)
	return ps


def crate():
	ps = []; t = 0.15
	turns = [np.eye(3), rot("y", 90), rot("y", 180), rot("y", 270), rot("x", -90), rot("x", 90)]
	for r in turns[:5]:
		for p in crate_face(0.5, (0.66, 0.46)):
			ps.append(p.xf(r=r))
	ps.append(rbox((0.80, 0.05, 0.80), 0.01, "wood", grain=0, skip="+y", tone=0.5).xf((0, -0.45, 0)))      # nobody sees the bottom
	for sx in (-1, 1):
		for sz in (-1, 1):
			ps.append(rbox((t, 1.0, t), 0.026, "wood", grain=1, div=(1, 4, 1), tone=0.24).xf((sx * (0.5 - t / 2), 0, sz * (0.5 - t / 2))))
	for sy in (-1, 1):
		for sz in (-1, 1):
			ps.append(rbox((1 - 2 * t + 0.03, t, t - 0.012), 0.024, "wood", grain=0, div=(4, 1, 1), skip="-x +x", tone=0.27).xf((0, sy * (0.5 - t / 2 - 0.001), sz * (0.5 - t / 2 - 0.006))))
			ps.append(rbox((t - 0.012, t, 1 - 2 * t + 0.03), 0.024, "wood", grain=2, div=(1, 1, 4), skip="-z +z", tone=0.27).xf((sz * (0.5 - t / 2 - 0.006), sy * (0.5 - t / 2 - 0.001), 0)))
	c = 0.5 - t / 2
	for r in turns[:4]:
		for sx in (-1, 1):
			for sy in (-1, 1):
				for k in (-0.028, 0.030):
					ps += [q.xf(r=r) for q in nail((sx * c + k * 0.6, sy * c + k, 0.499), 0.021)]
	for r in turns[4:5]:
		for sx in (-1, 1):
			for sy in (-1, 1):
				ps += [q.xf(r=r) for q in nail((sx * c, sy * c, 0.499), 0.022)]
	make("crate", ps, ao=0.30)


def crate_bits():
	"""Broken boards with splintered ends. props.gd places them where they sat in the crate."""
	for i in range(8):
		frame = i in (0, 3, 5)
		L = rnd.uniform(0.42, 0.62) if not frame else rnd.uniform(0.38, 0.55); w = 0.14 if frame else rnd.uniform(0.13, 0.19); d = 0.12 if frame else 0.05
		def jag(sg):
			out = []; m = 6
			for j in range(m + 1):
				y = -w / 2 + w * j / m
				x = L / 2 - (rnd.uniform(0.0, 0.03) if j % 2 == 0 else rnd.uniform(0.05, 0.14)) * (1 if j not in (0, m) else 0.7)
				out.append((sg * x, sg * y))
			return out
		one = i % 3 == 1        # some still have one clean sawn end
		o = jag(1) + (jag(-1) if not one else [(-L / 2, w / 2), (-L / 2, -w / 2)])
		b = extrude(o, d, 0.010, "wood", grain=0, tone=0.18 if frame else rnd.uniform(0.5, 0.75), angle=35)
		# the torn ends show pale raw wood
		b.tone = np.where(np.abs(b.P[:, 0]) > L * 0.30, np.minimum(b.tone + 0.28, 1), b.tone)
		ps = [b]
		if i % 2 == 0:
			ps += nail((-L * 0.25, 0.01, d / 2), 0.02)
		if frame:
			ps.append(tube([(-L * 0.12, -0.02, -d / 2 + 0.01), (-L * 0.12, -0.02, -d / 2 - 0.05), (-L * 0.12 + 0.02, -0.02, -d / 2 - 0.08)], [0.008, 0.007, 0.002], 5, "iron"))
		make("crate_bit_%d" % i, ps, ao=0.1)


def fracture(size, count, gap, bevel, seed, weights=(1, 1, 1)):
	"""Breaks a box into rounded chunks. Returns [(mesh around its own centre, centre)]."""
	import random
	r = random.Random(seed); h = np.asarray(size) / 2; pts = []
	while len(pts) < count:
		q = np.array([r.uniform(-1, 1) * h[k] * 0.92 for k in range(3)])
		if all(np.linalg.norm((q - o) * weights) > 0.62 * (size[0] * size[1] * size[2] / count) ** (1 / 3) for o in pts):
			pts.append(q)
	out = []
	for i, p in enumerate(pts):
		bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
		for v in bm.verts:
			v.co = Vector([v.co[k] * size[k] for k in range(3)])
		for j, o in enumerate(pts):
			if i == j: continue
			n = Vector((o - p) * np.asarray(weights) ** 2); n.normalize(); co = Vector((o + p) / 2) - n * gap / 2
			res = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=n, clear_outer=True, dist=1e-6)
			es = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
			if es: bmesh.ops.edgenet_fill(bm, edges=es)
		bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts[:], edges=bm.edges[:])
		bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.004)
		bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=bevel, offset_type="OFFSET", segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
		me = bpy.data.meshes.new("chunk"); bm.to_mesh(me); bm.free()
		if len(me.vertices) < 4: continue
		c = np.mean([v.co[:] for v in me.vertices], axis=0)
		for v in me.vertices:
			v.co = Vector(np.array(v.co[:]) - c)
		out.append((me, c))
	return out


def crumble():
	ps = []
	for i, (me, c) in enumerate(fracture((0.99, 0.99, 0.99), 17, 0.020, 0.020, 5)):
		tone = rnd.uniform(0.25, 0.8)
		q = K.from_mesh(me, "sandstone", angle=36, uvs=0.9, tone=tone)
		make("crumble_bit_%d" % i, [q.copy()], ao=0).location = (c[0], -c[2], c[1])
		out = unit(c) * 0.005
		wedge = rot("x", rnd.uniform(-1.6, 1.6)) @ rot("y", rnd.uniform(-1.6, 1.6)) @ rot("z", rnd.uniform(-1.6, 1.6))
		q2 = q.copy().xf(c + out, r=wedge); q2.UV = K.boxmap(q2.P, q2.F, 0.9, half=False, off=(0.13, 0.4)); ps.append(q2)
	ps.append(rbox((0.90, 0.90, 0.90), 0.02, "sandstone", tone=0.0, wood=False).set(rand=0.1))
	# four iron studs front and back, like the original block; one has worked itself loose
	for z in ("z", "-z"):
		sg = 1 if z == "z" else -1
		for x, y, o in ((-0.36, 0.36, 0), (0.36, 0.36, 0.0), (-0.36, -0.36, 0.0), (0.36, -0.36, 0.0)):
			ps += nail((x, y, sg * 0.494), 0.042, "iron", z, 0.022, 8)
	make("crumble", ps, ao=0.16)


def keyhole(s, n):
	"""Keyhole outline as n points around the origin."""
	out = []
	for i in range(n):
		a = 2 * math.pi * i / n; d = np.array([math.cos(a), math.sin(a)]); t = 0.0
		def inside(q):
			x, y = q
			if (x * x + (y - 0.055) ** 2) < 0.080 ** 2: return True
			return -0.155 < y < 0.055 and abs(x) < 0.030 + (0.055 - y) * 0.17
		while inside(d * t) and t < 1: t += 0.001
		out.append(d * t * s)
	return np.array(out)


def door():
	ps = [rbox((0.90, 0.90, 0.90), 0.05, "goldpaint", div=(2, 2, 2), wood=False, uvs=1.0, tone=0.5)]
	t = 0.105
	for r in (np.eye(3), rot("y", 90), rot("y", 180), rot("y", 270)):
		fr = []
		# raised inner border of the gold panel
		n = 4
		o = K.round_corners([(-0.36, -0.36), (0.36, -0.36), (0.36, 0.36), (-0.36, 0.36)], 0.08, 4); q = K.inset(o, 0.055)
		L = lambda pts, z: np.column_stack([pts, np.full(len(pts), z)])
		fr.append(loft([L(o, 0.448), L(K.inset(o, 0.008), 0.468), L(K.inset(o, 0.018), 0.474), L(K.inset(q, -0.018), 0.474), L(K.inset(q, -0.008), 0.468), L(q, 0.448)], "goldpaint", angle=50, edge=[0, 1, 1, 1, 1, 0]))
		for x in (-1, 1):
			for y in (-1, 1):
				fr += nail((x * 0.258, y * 0.258, 0.450), 0.036, "steel", "z", 0.024, 9)
		ps += [p.xf(r=r) for p in fr]
	for r in (np.eye(3), rot("y", 180)):
		k = 32; outer = circle(0.185, k); L = lambda pts, z: np.column_stack([pts, np.full(len(pts), z)])
		key = keyhole(0.80, k)
		plate = loft([L(outer, 0.449), L(outer, 0.487), L(outer * 0.955, 0.497), L(outer * 0.86, 0.497), L(outer * 0.83, 0.490), L(key * 1.20, 0.490), L(key * 1.05, 0.484), L(key, 0.44)], "iron", angle=45, edge=[0, .4, 1, 1, .3, 0, 1, 0])
		hole = Part(L(key * 1.02, 0.452), [tuple(range(k))], "dark", angle=20)
		ps += [plate.xf(r=r), hole.xf(r=r)]
	for sx in (-1, 1):
		for sz in (-1, 1):
			ps.append(rbox((t, 1.0, t), 0.022, "iron", grain=1, div=(1, 2, 1), wood=False).xf((sx * (0.5 - t / 2), 0, sz * (0.5 - t / 2))))
	for sy in (-1, 1):
		for s in (-1, 1):
			ps.append(rbox((0.82, t * 0.92, t * 0.94), 0.02, "iron", wood=False, skip="-x +x").xf((0, sy * (0.5 - t * 0.46), s * (0.5 - t * 0.47 - 0.004))))
			ps.append(rbox((t * 0.94, t * 0.92, 0.82), 0.02, "iron", wood=False, skip="-z +z").xf((s * (0.5 - t * 0.47 - 0.004), sy * (0.5 - t * 0.46), 0)))
	c = 0.5 - t / 2
	for r in (np.eye(3), rot("y", 180)):
		for x in (-1, 1):
			for y in (-1, 1):
				ps += [q.xf(r=r) for q in nail((x * c, y * c, 0.499), 0.026, "steel", "z", 0.016, 8)]
	make("door", ps, ao=0.22)


# ================================================================ machines

def lever():
	ps = [rbox((0.86, 0.20, 0.62), 0.03, "wood", grain=0, div=(4, 1, 1), tone=0.45).xf((0, 0.11, 0)),
		rbox((0.94, 0.06, 0.70), 0.02, "iron", wood=False).xf((0, 0.03, 0))]
	for x in (-0.31, 0.31):
		ps.append(rbox((0.10, 0.218, 0.645), 0.018, "iron", wood=False).xf((x, 0.115, 0)))
		for z in ("z", "-z"):
			ps += nail((x, 0.13, (0.323 if z == "z" else -0.323)), 0.026, "steel", z, 0.018)
	for z in (-0.125, 0.125):       # two cheeks that hold the axle
		o = [(-0.17, 0.0), (0.17, 0.0), (0.15, 0.12), (0.085, 0.215), (-0.085, 0.215), (-0.15, 0.12)]
		ps.append(extrude(K.round_corners(o, [0.02, 0.02, 0.06, 0.08, 0.08, 0.06], 3), 0.05, 0.012, "iron").xf((0, 0.20, z)))
		s = 1 if z > 0 else -1
		ps.append(lathe([(0.062, 0), (0.062, 0.022), (0.048, 0.034), (0.0, 0.036)], 6, "brass", angle=20).xf(r=FACE["z" if s > 0 else "-z"]).xf((0, 0.31, z + s * 0.024)))
	make("lever", ps, ao=0.3, ground=0.0)
	# the arm turns around its own origin, the axle
	ps = [lathe([(0.0, -0.085), (0.075, -0.085), (0.085, -0.075), (0.085, 0.075), (0.075, 0.085), (0.0, 0.085)], 18, "steel", angle=40).xf(r=FACE["z"]),
		tube([(0, 0.04, 0), (0, 0.24, 0), (0, 0.44, 0)], [0.040, 0.034, 0.030], 10, "steel"),
		lathe([(0.034, 0.20), (0.050, 0.21), (0.052, 0.225), (0.046, 0.24), (0.050, 0.255), (0.046, 0.27), (0.050, 0.285), (0.046, 0.30), (0.050, 0.315), (0.046, 0.33), (0.050, 0.345), (0.052, 0.37), (0.034, 0.385)], 12, "rubber", angle=50),
		lathe([(0.03, 0.40), (0.058, 0.405), (0.066, 0.42), (0.066, 0.44), (0.05, 0.455)], 14, "brass", angle=45)]
	make("lever_arm", ps, ao=0.12)
	make("lever_knob", [ball(0.098, 18, 12, "knob").xf((0, 0.525, 0))], ao=0)


def spring():
	ps = [lathe([(0.0, 0.0), (0.44, 0.0), (0.455, 0.012), (0.455, 0.05), (0.44, 0.065), (0.36, 0.07), (0.33, 0.095), (0.30, 0.10), (0.0, 0.10)], 28, "iron", angle=40, edge=[0, .6, .3, .7, .4, 0, .4, 0, 0])]
	for i in range(6):
		a = math.radians(60 * i + 30); ps += nail((math.sin(a) * 0.405, 0.066, math.cos(a) * 0.405), 0.028, "steel", "y", 0.02)
	make("spring", ps, ao=0.2, ground=0.0)
	turns = 3.6; n = 58; path = []; y0, y1 = 0.115, 0.405
	for i in range(n + 1):
		t = i / n; a = 2 * math.pi * turns * t
		s = np.clip((t * turns - 0.45) / (turns - 0.9), 0, 1)       # flat first and last half turn
		r = 0.262 - 0.012 * math.sin(math.pi * t)
		path.append((math.cos(a) * r, y0 + (y1 - y0) * s, math.sin(a) * r))
	coil = tube(path, 0.036, 8, "spring_steel"); make("spring_coil", [coil], ao=0.12)
	# cap, origin where it sits on the coil: a red enamel cushion on a steel dish
	ps = [lathe([(0.0, 0.0), (0.30, 0.0), (0.40, 0.02), (0.435, 0.045)], 32, "steel", angle=40),
		lathe([(0.425, 0.030), (0.455, 0.030), (0.475, 0.050), (0.480, 0.078), (0.470, 0.108), (0.435, 0.132), (0.36, 0.146), (0.20, 0.155), (0.0, 0.157)], 32, "red_enamel", angle=60, edge=[0, .3, .55, .2, .1, 0, 0, 0, 0]),
		]
	ps.append(lathe([(0.300, 0.1495), (0.292, 0.1575), (0.215, 0.1605), (0.208, 0.1535)], 32, "white_enamel", angle=30))       # painted ring
	make("spring_cap", ps, ao=0.15)


def gear(r, teeth, depth, mat):
	pts = []
	for i in range(teeth):
		for a, q in ((-0.30, 0.80), (-0.17, 1.0), (0.17, 1.0), (0.30, 0.80)):
			t = 2 * math.pi * (i + a) / teeth; pts.append((math.cos(t) * r * q, math.sin(t) * r * q))
	ps = [extrude(pts, depth, 0.010, mat, angle=30)]
	ps.append(lathe([(r * 0.60, 0), (r * 0.58, 0.016), (r * 0.48, 0.016), (r * 0.46, 0)], 18, "steel", angle=40).xf(r=FACE["z"]).xf((0, 0, depth / 2)))
	ps.append(lathe([(r * 0.24, 0), (r * 0.24, 0.03), (r * 0.17, 0.045), (0, 0.045)], 6, "iron", angle=20).xf(r=FACE["z"]).xf((0, 0, depth / 2)))
	return ps


def lift():
	"""Origin: left end, top surface at y = 0. Three wide."""
	W = 3.0; cx = 1.5; ps = []
	o = K.round_corners([(-W / 2, -DEPTH / 2), (W / 2, -DEPTH / 2), (W / 2, DEPTH / 2), (-W / 2, DEPTH / 2)], 0.30, 5)
	q = K.inset(o, 0.17); L = lambda pts, y: np.column_stack([pts[:, 0] + cx, np.full(len(pts), y), -pts[:, 1] + ZC])
	ps.append(loft([L(K.inset(o, 0.22), -0.30), L(K.inset(o, 0.05), -0.27), L(K.inset(o, 0.008), -0.225), L(o, -0.18), L(o, -0.045), L(K.inset(o, 0.012), -0.013), L(K.inset(o, 0.04), 0.0), L(K.inset(q, -0.035), 0.0), L(K.inset(q, -0.01), -0.010), L(q, -0.04)], "blue_paint", angle=38, edge=[0, .45, .2, 0, 0, .9, .5, .3, .8, 0]))
	ps.append(loft([L(K.inset(o, 0.6), -0.302), L(K.inset(o, 0.2), -0.298)], "iron", cap0=True))
	ps.append(loft([L(K.inset(o, -0.012), -0.150), L(K.inset(o, -0.022), -0.140), L(K.inset(o, -0.022), -0.100), L(K.inset(o, -0.012), -0.090)], "brass", angle=40, edge=[0, 1, 1, 0]))
	n = 8; w = (W - 0.34) / n
	for i in range(n):
		ps.append(rbox((w - 0.014, 0.07, DEPTH - 0.33), 0.012, "wood", grain=2, div=(1, 1, 3), skip="-y", tone=rnd.uniform(0.45, 0.7)).xf((0.17 + w * (i + 0.5), -0.041 + rnd.uniform(-0.004, 0.002), ZC)))
		for z in (-0.93, 0.93):
			ps += nail((0.17 + w * (i + 0.5), -0.0055, ZC + z), 0.022, "steel", "y", 0.008, 6)
	for x in (0.14, 0.62, 2.38, 2.86):
		ps += nail((x + (0.10 if x < 0.3 else (-0.10 if x > 2.7 else 0)), -0.205, ZC + DEPTH / 2 - (0.012 if 0.3 < x < 2.7 else 0.05)), 0.032, "steel", "z", 0.024, 8)
	# engine under the deck
	ps.append(lathe([(0.0, -0.66), (0.11, -0.66), (0.13, -0.63), (0.20, -0.60), (0.34, -0.55), (0.45, -0.46), (0.50, -0.36), (0.52, -0.28)], 24, "blue_paint", angle=50, edge=[0, 0, .5, .1, 0, 0, 0, 0]).xf((cx, 0, ZC)))
	ps.append(lathe([(0.515, -0.37), (0.545, -0.36), (0.545, -0.32), (0.525, -0.30)], 24, "brass", angle=40, edge=[0, 1, 1, 0]).xf((cx, 0, ZC)))
	ps.append(tube([(cx, -0.64, ZC), (cx, -0.80, ZC)], 0.05, 10, "steel"))
	for sx in (-1, 1):          # lamps on little arms
		x = cx + sx * 1.02
		ps.append(lathe([(0.0, -0.40), (0.10, -0.40), (0.125, -0.385), (0.13, -0.33), (0.10, -0.29)], 16, "brass", angle=40).xf((x, 0, ZC + 0.55)))
		ps.append(ball((0.088, 0.075, 0.088), 14, 8, "lamp").xf((x, -0.40, ZC + 0.55)))
	make("lift", ps, ao=0.4)
	# propeller, turning around Y at its own origin
	ps = [lathe([(0.0, -0.10), (0.05, -0.095), (0.085, -0.06), (0.095, -0.01), (0.085, 0.05), (0.0, 0.06)], 16, "brass", angle=50)]
	for i in range(3):
		loops = []
		for j, (r, c, tw, th) in enumerate(((0.06, 0.05, 40, 0.022), (0.16, 0.075, 34, 0.018), (0.34, 0.115, 26, 0.014), (0.55, 0.125, 19, 0.011), (0.72, 0.095, 15, 0.008), (0.79, 0.045, 14, 0.006))):
			pts = []
			for k in range(8):
				a = -2 * math.pi * k / 8; v = np.array([0, math.sin(a) * th, math.cos(a) * c])
				pts.append(rot("x", tw) @ v + [r, 0, 0])
			loops.append(np.array(pts))
		b = loft(loops, "steel", cap0=True, cap1=True, angle=60); ps.append(b.xf(r=rot("y", 120 * i)))
	make("lift_prop", ps, ao=0.12)
	make("lift_gear_a", gear(0.205, 12, 0.06, "brass"), ao=0.08)
	make("lift_gear_b", gear(0.145, 8, 0.06, "steel"), ao=0.08)


def spikes():
	ps = [rbox((0.985, 0.07, 2.42), 0.022, "iron", grain=2, div=(1, 1, 3), wood=False, skip="-y", tone=0.5).xf((0, 0.030, 0))]
	for sx in (-1, 1):
		ps.append(rbox((0.085, 0.05, 2.40), 0.016, "iron", grain=2, wood=False, skip="-y").xf((sx * 0.445, 0.075, 0)))
		for z in (-1.08, 0, 1.08):
			ps += nail((sx * 0.445, 0.099, z), 0.026, "steel", "y", 0.018, 6)
	def cone(x, z, h, r, lean=0.0, az=0.0):
		n = 11
		p = lathe([(r * 1.32, 0.055), (r * 1.22, 0.085), (r * 1.02, 0.098)], n, "iron", angle=50, edge=[0, 1, 0])
		q = lathe([(r, 0.080), (r * 0.80, 0.080 + (h - 0.08) * 0.24), (r * 0.40, 0.080 + (h - 0.08) * 0.66), (r * 0.085, h - 0.012), (0.0005, h)], n, "spike", angle=50)
		return [e.xf(r=rot("y", rnd.uniform(0, 40))).xf(r=rot("x", rnd.uniform(-2, 2)) @ rot("z", rnd.uniform(-2, 2))).xf((x, 0, z)) for e in (p, q)]
	for iz in range(5):
		z = -0.96 + 0.48 * iz
		if iz % 2 == 0:
			for x in (-0.30, 0.0, 0.30):
				ps += cone(x, z, 0.50 + rnd.uniform(-0.02, 0.01), 0.098)
		else:
			for x in (-0.155, 0.155):
				ps += cone(x, z, 0.46 + rnd.uniform(-0.03, 0.03), 0.094)
	make("spikes", ps, ao=0.3)


# ================================================================ mushrooms and platforms

class Cap:
	"""The dome of a toadstool k tiles wide, as a map from the unit disc to the surface."""
	def __init__(self, k):
		self.a = k / 2 + 0.03; self.b = min(1.28, 0.52 + 0.30 * k); self.H = 0.70
		self.e = 2.7; self.m = 3.0
		s = np.linspace(0, 1, 400); y = -self.H + self.H * (1 - np.clip(s, 0, 1) ** self.m) ** (1 / self.m)
		run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(s) * self.b, np.diff(y)))]); self.s = s; self.run = run / run[-1]

	def __call__(self, q):
		"""q = (x, z) in the unit disc. Distance from the middle runs evenly over the dome."""
		t = math.hypot(q[0], q[1]); c, s = (q[0] / t, q[1] / t) if t > 1e-6 else (1, 0)
		plan = (abs(c) ** self.e + abs(s) ** self.e) ** (-1 / self.e)
		if t > 1: # past the rim: hang straight down
			return np.array([c * plan * self.a, -self.H - (t - 1) * 1.2, s * plan * self.b])
		r = np.interp(t, self.run, self.s); y = -self.H + self.H * max(1 - r ** self.m, 0) ** (1 / self.m)
		return np.array([c * plan * self.a * r, y, s * plan * self.b * r])


def k_edge(cap, a, t):
	"""How far the spot at angle a, distance t is from the rim, along the skin."""
	pts = [cap((math.sin(a) * q, math.cos(a) * q)) for q in np.linspace(t, 1.0, 9)]
	return sum(np.linalg.norm(q - p) for p, q in zip(pts, pts[1:]))


def mush_cap(k):
	cap = Cap(k); S = 26 + 12 * min(k, 4); off = np.array([k / 2, 0, ZC])
	ts = [0.0, 0.12, 0.26, 0.40, 0.52, 0.63, 0.73, 0.82, 0.90, 0.96, 1.0]
	ang = [2 * math.pi * j / S for j in range(S)]
	ring = lambda t: np.array([cap((math.sin(a) * max(t, 1e-3), math.cos(a) * max(t, 1e-3))) for a in ang])
	rim = ring(1.0); c = np.array([0, 0, 0])
	def tuck(f, y):      # rings under the rim: f = share of the rim's radius
		return np.column_stack([rim[:, 0] * f, np.full(S, y), rim[:, 2] * f])
	loops = [tuck(0.93, -cap.H - 0.052), tuck(0.972, -cap.H - 0.058), tuck(0.996, -cap.H - 0.036)] + [ring(t) for t in ts[::-1]]
	dome = loft(loops, "mush_red", angle=80, tone=[1, 1, 1] + ts[::-1], cap1=False); dome.UV = K.boxmap(dome.P, dome.F, 1.0, half=False)
	ps = [dome]
	# gills: a pleated skirt from under the rim up to the stem
	G = int(S * 2.2) // 2 * 2; gr = []; stem = 0.30 if k > 1 else 0.24
	for f, y, amp in ((0.955, -cap.H - 0.050, 0.0), (0.90, -cap.H - 0.075, 0.030), (0.62, -cap.H - 0.165, 0.042), (0.36, -cap.H - 0.245, 0.034), (0.0, -1.0, 0.0)):
		row = []
		for j in range(G):
			a = 2 * math.pi * j / G; p = cap((math.sin(a), math.cos(a))); s = np.array([math.sin(a) * stem, 0, math.cos(a) * stem])
			q = s + (np.array([p[0], 0, p[2]]) - s) * f
			row.append((q[0], y + (amp if j % 2 else -amp * 0.5), q[2]))
		gr.append(np.array(row))
	ps.append(loft(gr[::-1], "mush_gill", angle=30, tone=[0, 0.3, 0.6, 0.9, 1.0]))
	# a frilly ring where the stem meets the cap
	# white spots: discs laid over the dome, swelling up in the middle
	import random
	r = random.Random(40 + k); spots = [(0.0, 0.18, 0.21 if k > 1 else 0.13)]; tries = 0
	while len(spots) < 6 + 5 * k and tries < 4000:
		tries += 1; a = r.uniform(0, 2 * math.pi); t = math.sqrt(r.uniform(0.02, 0.93)); rad = r.choice([0.09, 0.12, 0.15, 0.20 if k > 1 else 0.12, 0.23 if k > 1 else 0.1])
		p = cap((math.sin(a) * t, math.cos(a) * t))
		if k_edge(cap, a, t) < rad * 0.95:
			continue
		if all(np.linalg.norm(p - cap((s[0], s[1]))) > (rad + s[2]) * 1.0 + 0.11 for s in spots) and p[1] > -cap.H + rad * 0.62:
			spots.append((math.sin(a) * t, math.cos(a) * t, rad))
	for x, z, rad in spots:
		h = 1e-3; p0 = cap((x, z)); du = (cap((x + h, z)) - p0) / h; dv = (cap((x, z + h)) - p0) / h
		n = unit(np.cross(dv, du)); t1 = unit(du); t2 = np.cross(n, t1); J = np.array([[du @ t1, dv @ t1], [du @ t2, dv @ t2]]); Ji = np.linalg.inv(J)
		seg = 18; ph = r.uniform(0, 6); rows = []; sq = r.uniform(0.82, 1.0)
		for f, up in ((1.0, -0.014), (0.95, 0.018), (0.78, 0.036), (0.40, 0.046)):
			row = []
			for j in range(seg):
				a = 2 * math.pi * j / seg; rr = rad * f * (1 + 0.07 * math.sin(3 * a + ph) + 0.03 * math.sin(4 * a + 2 * ph))
				d = Ji @ np.array([math.cos(a) * rr, math.sin(a) * rr * sq]); q = cap((x + d[0], z + d[1])); row.append(q + n * up * (0.7 + rad * 1.6))
			rows.append(np.array(row))
		ps.append(loft(rows, "mush_spot", angle=75, cap1=True, edge=[0, 1, .3, 0]))
	for p in ps:
		p.xf(off)
	make("mush_cap_%d" % k, ps, ao=0.35)


def mush_stem():
	loops = []; n = 22; R = 9
	for i in range(R):
		y = i / (R - 1); row = []
		for j in range(n):
			a = 2 * math.pi * j / n; r = 0.285 + 0.020 * math.sin(math.pi * y) ** 2 + 0.006 * math.sin(7 * a) + 0.012 * math.sin(3 * a + 1.3) * math.sin(2 * math.pi * y)
			row.append((math.sin(a) * r, y, math.cos(a) * r))
		loops.append(np.array(row))
	body = loft(loops, "mush_stem", angle=80); body.UV = np.concatenate([[(j / n * 2, i / (R - 1)), ((j + 1) / n * 2, i / (R - 1)), ((j + 1) / n * 2, (i + 1) / (R - 1)), (j / n * 2, (i + 1) / (R - 1))] for i in range(R - 1) for j in range(n)])
	ps = [body]
	for a, y, w in ((0.4, 0.22, 0.10), (-0.9, 0.55, 0.12), (1.5, 0.72, 0.09), (2.6, 0.35, 0.11), (3.9, 0.62, 0.10), (-0.2, 0.86, 0.08)):
		o = K.round_corners([(-w, 0.02), (-w * 0.2, -0.045), (w, 0.0), (w * 0.6, 0.05), (-w * 0.5, 0.055)], 0.03, 2)
		f = extrude(o, 0.022, 0.009, "mush_stem", tone=0.9, back=False)
		f.bend(lambda P: np.column_stack([np.sin(P[:, 0] / 0.3) * (0.305 + P[:, 2] + (P[:, 1] < 0) * 0.012), P[:, 1], np.cos(P[:, 0] / 0.3) * (0.305 + P[:, 2] + (P[:, 1] < 0) * 0.012)]))
		ps.append(f.xf((0, y, 0), r=rot("y", math.degrees(a))))
	make("mush_stem", ps, ao=0.15)


def rope_loop(x, y, z, hy, hz, r=0.024):
	"""One turn of rope around a beam that runs along X."""
	o = K.round_corners([(-hz, -hy), (hz, -hy), (hz, hy), (-hz, hy)], 0.05, 1)
	return tube([(x + 0.010 * math.sin(i * 1.3), y + q[1], z + q[0]) for i, q in enumerate(o)], r, 6, "rope", closed=True, up=(1, 0, 0))


def plank(k):
	ps = []; per = 3; w = 1.0 / per
	for i in range(k * per):
		L = DEPTH + rnd.uniform(-0.07, 0.05); th = 0.115
		b = rbox((w - 0.016, th, L), 0.018, "wood", grain=2, div=(1, 1, 3), skip="-y", tone=rnd.uniform(0.48, 0.80))
		ps.append(b.xf((w * (i + 0.5) + rnd.uniform(-0.003, 0.003), -th / 2 + rnd.uniform(-0.007, 0.004), ZC + rnd.uniform(-0.02, 0.03)), r=rot("y", rnd.uniform(-0.6, 0.6)) @ rot("z", rnd.uniform(-0.8, 0.8))))
		for z in (0.98, -1.02):
			ps += nail((w * (i + 0.5) + rnd.uniform(-0.03, 0.03), -0.002, ZC + z), 0.021, "iron", "y", 0.010, 6)
	for z in (ZC + 0.99, ZC - 1.03):
		front = z > 0
		ps.append(rbox((k - 0.05, 0.215, 0.17), 0.028, "wood", grain=0, div=(2 * k, 1, 1), tone=0.22).xf((k / 2, -0.222, z)))
		for x in (0.13, k - 0.13):      # iron straps on the ends
			ps.append(rbox((0.095, 0.232, 0.192), 0.012, "iron", wood=False).xf((x, -0.222, z)))
			if front:
				for y in (-0.165, -0.28):
					ps += nail((x, y, z + 0.096), 0.020, "steel", "z", 0.014, 6)
		if front:
			for x in range(1, k):
				for d in (-0.047, 0.0, 0.047):
					ps.append(rope_loop(x + d, -0.225, z, 0.128, 0.105))
	make("plank_%d" % k, ps, ao=0.3)


def blob(spheres, voxel, faces, smooth=6):
	"""Melts spheres (centre, radii) into one lump of about `faces` triangles."""
	bm = bmesh.new()
	for c, r in spheres:
		res = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
		for v in res["verts"]:
			v.co = Vector((v.co.x * r[0] + c[0], v.co.y * r[1] + c[1], v.co.z * r[2] + c[2]))
	me = bpy.data.meshes.new("blob"); bm.to_mesh(me); bm.free()
	ob = bpy.data.objects.new("blob", me); bpy.context.scene.collection.objects.link(ob)
	m = ob.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel
	m = ob.modifiers.new("s", "SMOOTH"); m.factor = 0.5; m.iterations = smooth
	dg = bpy.context.evaluated_depsgraph_get(); n = len(ob.evaluated_get(dg).data.polygons) * 2
	m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, faces / n)
	dg.update(); out = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); bpy.data.objects.remove(ob)
	return out


def cloudplat(k):
	import random
	r = random.Random(70 + k); sp = []
	n = max(2, round(k * 2.0))
	for i in range(n + 1):
		x = 0.30 + (k - 0.60) * i / n; mid = 1 - abs(2 * i / n - 1) ** 2.2
		for z in (-0.72, 0.0, 0.70):
			q = r.uniform(0.30, 0.44) + (0.10 if z == 0 else 0)
			sp.append(((x + r.uniform(-0.1, 0.1), -0.29 - 0.10 * mid - r.uniform(0, 0.08), z + r.uniform(-0.08, 0.08)), (q * 1.05, 0.27 + 0.13 * mid * r.uniform(0.6, 1.2), q)))
	for i in range(int(k * 2.4)):       # bellies hanging below, biggest in the middle
		x = r.uniform(0.55, k - 0.55) if k > 1 else 0.5; m = 1 - abs(2 * x / k - 1) ** 2; q = r.uniform(0.20, 0.32) * (0.75 + 0.35 * m)
		sp.append(((x, -0.42 - 0.20 * m, r.uniform(-0.65, 0.72)), (q * 1.15, q * 0.95, q * 1.1)))
	for i in range(int(k * 3)):         # puffs along the front edge
		sp.append(((0.25 + (k - 0.5) * (i + 0.5) / int(k * 3), -0.20 - r.uniform(0, 0.12), 0.92 + r.uniform(-0.05, 0.05)), (r.uniform(0.18, 0.27),) * 3))
	sp.append(((k / 2, -0.30, 0), (k / 2 - 0.12, 0.25, 0.95)))
	me = blob(sp, 0.055, 700 + 520 * k, 4)
	for v in me.vertices:       # the walkable top is nearly flat
		y = v.co.y; v.co.z += ZC
		v.co.y = y if y < -0.10 else -0.10 + 0.13 * (1 - math.exp(-(y + 0.10) / 0.10))
		v.co.y -= 0.018
	p = K.from_mesh(me, "cloud", angle=180); make("cloudplat_%d" % k, [p], ao=0.7)


def fader(k):
	"""A slab of blue energy crystal, chiselled at the edges, with points hanging below."""
	import random
	r = random.Random(90 + k); ps = []
	W, D = k, DEPTH; pts = []
	for x0, z0, x1, z1, n in ((0, 1, 1, 1, 3 * k), (1, 1, 1, 0, 5), (1, 0, 0, 0, 3 * k), (0, 0, 0, 1, 5)):
		for i in range(n):
			t = i / n; x = (x0 + (x1 - x0) * t) * W; z = (z0 + (z1 - z0) * t - 0.5) * D; j = r.uniform(0.0, 0.05) if i else 0.10
			x += (0.5 - (x / W)) * 2 * j * (1 if x0 == x1 or i == 0 else 0); z -= np.sign(z) * (j if (z0 == z1 or i == 0) else 0)
			pts.append((x, z))
	pts = np.array(pts); c = np.array([W / 2, 0])
	def L(d, y, jit=0.0):
		q = pts.copy(); s = np.sign(pts - c); q -= s * d * np.minimum(np.abs(pts - c) * 4, 1)
		return np.column_stack([q[:, 0], [y + r.uniform(-jit, jit) for _ in pts], q[:, 1] + ZC])
	ps.append(loft([L(0.30, -0.33, 0.03), L(0.10, -0.24, 0.03), L(0.0, -0.11, 0.02), L(0.012, -0.035), L(0.05, 0.0)], "energy", cap0=True, cap1=True, angle=12, edge=[0, .5, 1, 1, 0]))
	for i in range(int(1.7 * k)):
		x = 0.25 + (W - 0.5) * (i + 0.5) / int(1.7 * k) + r.uniform(-0.1, 0.1); z = ZC + r.choice([0.55, 0.2, -0.5, 0.75]) + r.uniform(-0.1, 0.1)
		h = r.uniform(0.16, 0.30) * (0.7 + 0.6 * (1 - abs(2 * x / W - 1))); q = r.uniform(0.13, 0.19)
		p = lathe([(0.004, -0.28 - h), (q * 0.88, -0.28 - h * 0.50), (q, -0.27)], 6, "energy", angle=10, edge=[1, .5, 0]); ps.append(p.xf(r=rot("y", r.uniform(0, 60))).xf((x, 0, z)))
	make("fader_%d" % k, ps, ao=0.2)


def faller(k):
	import random
	r = random.Random(120 + k); ps = []
	for i in range(k):
		for me, c in fracture((0.975, 0.20, 2.26), 5, 0.014, 0.016, 200 + i + 10 * k, (1, 0.15, 0.62)):
			q = K.from_mesh(me, "orange_stone", angle=36, tone=r.uniform(0.3, 0.8)); w = rot("x", r.uniform(-0.8, 0.8)) @ rot("z", r.uniform(-0.8, 0.8))
			q.xf(c + [i + 0.5, -0.104 - r.uniform(0, 0.010), ZC], r=w); q.UV = K.boxmap(q.P, q.F, 0.9, half=False, off=(0.2, 0.7)); ps.append(q)
	ps.append(rbox((k - 0.12, 0.10, 2.1), 0.02, "orange_stone", wood=False, tone=0.0, skip="+y").xf((k / 2, -0.17, ZC)))
	# striped steel rails, one plate per tile, a bit bent out of line
	for z, sg in ((ZC + 1.155, 1), (ZC - 1.155, -1)):
		for i in range(k):
			tilt = r.uniform(-1.5, 1.5) if i != k - 1 else -4.5 * sg; dy = -0.012 * (i == k - 1)
			a = rbox((0.985, 0.215, 0.05), 0.012, "hazard", grain=0, wood=False, div=(4, 1, 1)); a.UV = K.boxmap(a.P + [i, 0, 0], a.F, 1.0, half=False, off=(0, 0)); a.rand = r.random()
			ps.append(a.xf((i + 0.5, -0.165 + dy, z), r=rot("z", tilt)))
			for x in (0.10, 0.90):
				if i == k - 1 and x > 0.5:
					ps += nail((i + x, -0.21, z + sg * 0.045), 0.040, "steel", "z" if sg > 0 else "-z", 0.03, 6)       # half out
					ps.append(tube([(i + x, -0.21, z - sg * 0.02), (i + x, -0.21, z + sg * 0.046)], 0.016, 6, "steel"))
				else:
					ps += nail((i + x, -0.165, z + sg * 0.024), 0.040, "steel", "z" if sg > 0 else "-z", 0.028, 6)
	for x in [0.5] + [j + 0.5 for j in range(1, k)]:       # iron ribs under the slabs
		ps.append(rbox((0.13, 0.09, 2.2), 0.018, "iron", wood=False, grain=2).xf((x, -0.255, ZC)))
	make("faller_%d" % k, ps, ao=0.28)


# ================================================================ scenery with a job

GLYPHS = [
	[(-1, -1.6, -1, 1.6), (-1, 1.6, 0.9, 0.6), (0.9, 0.6, -1, -0.3)],
	[(-1, -1.6, 0, 1.6), (0, 1.6, 1, -1.6), (-0.55, -0.3, 0.55, -0.3)],
	[(0, -1.6, 0, 1.6), (0, 0.5, -1, 1.5), (0, 0.5, 1, 1.5), (-0.8, -1.0, 0.8, -1.0)],
	[(-1, 0, 0, 1.5), (0, 1.5, 1, 0), (1, 0, 0, -1.5), (0, -1.5, -1, 0), (0, -0.3, 0, 0.3)],
	[(-0.9, 1.5, 0.9, 0.5), (0.9, 0.5, -0.9, -0.5), (-0.9, -0.5, 0.9, -1.5)],
	[(-0.8, -1.5, -0.8, 1.5), (0.8, -1.5, 0.8, 1.5), (-0.8, 0.8, 0.8, -0.8)],
	[(0, -1.6, 0, 0.2), (0, 0.2, -1, 1.6), (0, 0.2, 1, 1.6)],
]


def glyph(i, s, z, w=0.026, h=0.012):
	return [bar((a * s, b * s, z), (c * s, d * s, z), w, h, "rune") for a, b, c, d in GLYPHS[i % len(GLYPHS)]]


def portal():
	cy = 1.44; ps = []; n = 13; R = 0.925; span = 292.0       # the ring is open below, where the base is
	for i in range(n):
		a = -span / 2 + span * (i + 0.5) / n; L = math.radians(span / n) * R; key = i == n // 2
		th = 0.30 if not key else 0.36; d = 0.50 if not key else 0.60
		b = rbox((L - 0.018 + (0.03 if key else 0), th + rnd.uniform(-0.012, 0.012), d + rnd.uniform(-0.03, 0.03)), 0.030, "portal_stone", grain=0, div=(3, 1, 1), wood=False, tone=rnd.uniform(0.35, 0.65), uvs=1.0)
		K.wobble(b, 0.010, 4.0, i * 3.1)
		b.UV = K.boxmap(b.P, b.F, 1.0, half=False)
		g = [] if key else [p.xf((0, 0, 0)) for p in glyph(i + (i > n // 2) * 0, 0.052, d / 2 + 0.004)]
		def curl(P):
			t = P[:, 0] / R; q = R + P[:, 1] + (0.02 if key else 0)
			return np.column_stack([np.sin(t) * q, np.cos(t) * q, P[:, 2]])
		b.bend(curl)
		for q in [b] + ([p.bend(curl, 20) for p in g]):
			ps.append(q.xf(r=rot("z", -a)).xf((0, cy, 0)))
		if key:       # a gold plate with a paw on the key stone
			f = [extrude(K.round_corners([(-0.14, -0.13), (0.14, -0.13), (0.165, 0.13), (-0.165, 0.13)], 0.04, 3), 0.05, 0.014, "gold").xf((0, cy + R + 0.02, 0.31))]
			f += [p.xf((0, cy + R + 0.015, 0.325)) for p in paw(0.0, 0.03, 0.62, "gold", 2)]
			ps += f
	# gold ring on the inside
	ps.append(lathe([(0.770, -0.215), (0.792, -0.20), (0.792, 0.20), (0.770, 0.215), (0.735, 0.20), (0.720, 0.15), (0.735, 0.06), (0.735, -0.06), (0.720, -0.15), (0.735, -0.20), (0.770, -0.215)], 56, "gold", angle=50, edge=[0, 1, .3, 0, 0, 0, 0, .3, 1, 0, 0]).xf(r=FACE["z"]).xf((0, cy, 0)))
	# stepped base
	for w, h, y, d in ((2.16, 0.17, 0.0, 1.12), (1.80, 0.17, 0.165, 0.92)):
		m = 3
		for i in range(m):
			b = rbox((w / m - 0.012, h, d), 0.028, "portal_stone", grain=0, div=(2, 1, 2), wood=False, tone=rnd.uniform(0.3, 0.6)); b.UV = K.boxmap(b.P, b.F, 1.0, half=False)
			K.wobble(b, 0.008, 3.0, i + y * 9); ps.append(b.xf((-w / 2 + w / m * (i + 0.5), y + h / 2, 0)))
	b = rbox((1.30, 0.05, 0.86), 0.016, "portal_stone", wood=False, div=(3, 1, 2), tone=0.9); b.UV = K.boxmap(b.P, b.F, 1.0, half=False); ps.append(b.xf((0, 0.345, 0)))
	for z in (-0.445, 0.445):
		ps.append(rbox((1.34, 0.052, 0.035), 0.012, "gold", wood=False).xf((0, 0.347, z)))
	for sx in (-1, 1):       # shoulders that hold the ring
		b = rbox((0.36, 0.34, 0.66), 0.035, "portal_stone", wood=False, div=(1, 1, 1), tone=0.5); b.UV = K.boxmap(b.P, b.F, 1.0, half=False); K.wobble(b, 0.012, 3.0, sx * 5)
		ps.append(b.xf((sx * 0.70, 0.49, 0), r=rot("z", sx * -12)))
	make("portal", ps, ao=0.4, ground=0.0)
	# the surface of the gate: a disc, uv = -1..1
	m = 48; rows = [np.column_stack([circle(0.76 * t, m), np.zeros(m)]) for t in (1.0, 0.66, 0.33)]
	d = loft(rows, "swirl", cap1=True, angle=180); q = [d.P[v] for f in d.F for v in f]; d.UV = np.array([(p[0] / 0.76, p[1] / 0.76) for p in q]); make("portal_swirl", [d], ao=0)
	for i in range(3):
		s = rbox((0.20, 0.27, 0.10), 0.026, "portal_stone", wood=False, div=(2, 2, 1), tone=0.6); K.wobble(s, 0.022, 7.0, 20 + i * 7); s.UV = K.boxmap(s.P, s.F, 1.2, half=False)
		f = [s]
		for sg in (0, 180):
			f += [p.xf(r=rot("y", sg)) for p in glyph(i * 2 + (sg > 0), 0.048, 0.054, 0.024, 0.012)]
		make("rune_stone_%d" % i, f, ao=0)


def torch():
	ps = [lathe([(0.0, 0.0), (0.20, 0.0), (0.215, 0.015), (0.21, 0.04), (0.14, 0.075), (0.07, 0.11), (0.045, 0.16)], 18, "iron", angle=40, edge=[0, 1, 1, .3, 0, 0, 0])]
	for i in range(3):       # three feet
		r = rot("y", 120 * i + 60)
		ps.append(tube([(0, 0.10, 0), (0, 0.13, 0.12), (0, 0.10, 0.22), (0, 0.03, 0.27), (0, 0.025, 0.315)], [0.024, 0.026, 0.024, 0.022, 0.027], 7, "iron").xf(r=r))
	n = 16; sq = K.round_corners([(-0.036, -0.036), (0.036, -0.036), (0.036, 0.036), (-0.036, 0.036)], 0.012, 1); loops = []
	for i in range(n + 1):        # a twisted square bar
		t = i / n; a = math.radians(np.clip((t - 0.25) / 0.5, 0, 1) * 540); c, s = math.cos(a), math.sin(a); q = sq @ np.array([[c, s], [-s, c]])
		loops.append(np.column_stack([q[:, 0], np.full(len(q), 0.12 + 1.08 * t), -q[:, 1]]))
	ps.append(loft(loops, "iron", angle=45))
	for y, q in ((0.30, 0.062), (1.02, 0.060)):
		ps.append(lathe([(0.03, y - 0.035), (q, y - 0.022), (q * 1.12, y), (q, y + 0.022), (0.03, y + 0.035)], 14, "brass", angle=50))
	ps.append(lathe([(0.03, 1.12), (0.075, 1.16), (0.14, 1.20), (0.175, 1.255), (0.19, 1.32), (0.205, 1.325), (0.207, 1.35), (0.185, 1.352), (0.165, 1.30), (0.0, 1.27)], 18, "iron", angle=45, edge=[0, .2, .2, .2, .6, 1, 1, 1, 0, 0]))
	for i in range(6):           # the basket
		ps.append(tube([(0, 1.33, 0.196), (0, 1.42, 0.232), (0, 1.52, 0.222), (0, 1.60, 0.255)], [0.015, 0.015, 0.014, 0.004], 5, "iron", up=(1, 0, 0)).xf(r=rot("y", 60 * i)))
	ps.append(tube([(math.sin(a) * 0.232, 1.445, math.cos(a) * 0.232) for a in np.linspace(0, 2 * math.pi, 18, endpoint=False)], 0.013, 5, "iron", closed=True))
	for i in range(5):           # glowing coals and two burnt logs
		a = i * 1.257; c = ball((0.07, 0.05, 0.065), 7, 5, "coal").xf((math.sin(a) * 0.085, 1.325 + 0.012 * (i % 2), math.cos(a) * 0.085)); ps.append(c)
	ps.append(ball((0.08, 0.055, 0.08), 7, 5, "coal").xf((0, 1.35, 0)))
	for a, l in ((35, 28), (150, -24)):
		ps.append(rbox((0.055, 0.26, 0.055), 0.016, "coal", wood=False).xf((0, 1.40, 0), r=rot("y", a) @ rot("z", l)))
	make("torch", ps, ao=0.25, ground=0.0)


def sign_post():
	loops = []; n = 10
	for i in range(8):
		y = i / 7 * 1.10 - 0.02; r = 0.072 - 0.012 * i / 7
		loops.append(np.array([(math.sin(2 * math.pi * j / n) * r * (1 + 0.08 * noise.noise((j * 1.7, i * 0.9, 3))) + 0.02 * math.sin(y * 3), y, math.cos(2 * math.pi * j / n) * r) for j in range(n)]))
	post = loft(loops, "wood", cap1=True, angle=50, tone=0.25); post.UV = np.array([(p[1] * 0.5, math.atan2(p[0], p[2]) * 0.11) for p in (post.P[v] for f in post.F for v in f)])
	ps = [post]
	top = [(-0.56, 0.0), (0.38, 0.0), (0.66, 0.215)]
	a = [(-0.52, 0.006), (0.60, 0.006), (0.40, 0.245), (-0.56, 0.235)]; b = [(-0.55, -0.236), (0.41, -0.246), (0.60, -0.006), (-0.50, -0.006)]
	for o, t in ((a, 0.62), (b, 0.52)):
		ps.append(extrude(K.round_corners(o, 0.02, 2), 0.075, 0.014, "wood", grain=0, tone=t).xf((0.02, 0.84, 0.095)))
	for x in (-0.38, 0.30):
		ps.append(rbox((0.10, 0.44, 0.03), 0.01, "wood", grain=1, tone=0.2).xf((x, 0.84, 0.045)))
	ar = K.round_corners([(-0.30, -0.035), (0.10, -0.035), (0.10, -0.105), (0.30, 0.0), (0.10, 0.105), (0.10, 0.035), (-0.30, 0.035)], 0.014, 2)
	ps.append(extrude(ar, 0.022, 0.006, "sign_paint", back=False).xf((0.02, 0.84, 0.140)))
	for x, y in ((-0.45, 0.13), (-0.45, -0.13), (0.0, 0.17), (0.0, -0.17)):
		ps += nail((x, 0.84 + y, 0.133), 0.022, "iron")
	ps.append(lathe([(0.0, -0.01), (0.17, -0.01), (0.15, 0.035), (0.09, 0.06), (0.05, 0.065)], 9, "sandstone", angle=30, tone=0.4))
	make("sign_post", ps, ao=0.25, ground=0.0)


def flag():
	ps = [lathe([(0.0, 0.0), (0.17, 0.0), (0.18, 0.012), (0.175, 0.05), (0.10, 0.08), (0.06, 0.13), (0.05, 0.14)], 18, "iron", angle=40, edge=[0, 1, 1, .5, 0, 0, 0]),
		lathe([(0.036, 0.10), (0.034, 1.0), (0.028, 1.98), (0.03, 2.0)], 12, "steel", angle=50),
		ball(0.062, 14, 10, "gold").xf((0, 2.05, 0))]
	for y in (1.93, 1.36):
		ps.append(lathe([(0.034, y - 0.025), (0.046, y - 0.02), (0.046, y + 0.02), (0.034, y + 0.025)], 12, "brass", angle=40))
	make("flag", ps, ao=0.2, ground=0.0)
	nx, ny = 16, 8; P = []; F = []; UV = []
	for i in range(nx + 1):
		for j in range(ny + 1):
			u, v = i / nx, j / ny; h = 0.31 - 0.05 * u; P.append((0.035 + u * 1.0, 1.645 + (v * 2 - 1) * h, 0))
	for i in range(nx):
		for j in range(ny):
			f = (i * (ny + 1) + j, (i + 1) * (ny + 1) + j, (i + 1) * (ny + 1) + j + 1, i * (ny + 1) + j + 1); F.append(f); UV += [(v // (ny + 1) / nx, v % (ny + 1) / ny) for v in f]
	make("flag_cloth", [Part(P, F, "cloth", UV=np.array(UV))], ao=0)


# ================================================================ power-up icons (about 0.55 across)

def feather(L, w, th, mat, tone=0.5, rings=2):
	"""A broad, slightly curved feather along +X from the origin, with a rounded point."""
	o = [(0, -w * 0.22), (L * 0.35, -w * 0.46), (L * 0.75, -w * 0.46), (L * 0.95, -w * 0.20), (L, w * 0.10), (L * 0.86, w * 0.36), (L * 0.45, w * 0.50), (0, w * 0.24)]
	p = pillow(K.round_corners(o, w * 0.25, 1), th, rings, mat, power=1.7, tone=tone)
	return p.bend(lambda P: P + np.column_stack([np.zeros(len(P)), 0.30 * P[:, 0] ** 2, -0.35 * P[:, 0] ** 2]), 75)


def wing(s, mat="feather", rows=2):
	"""A wing spread to the upper right, root at the origin."""
	ps = []
	for i, (L, a) in enumerate(((0.46, 62), (0.50, 47), (0.50, 32), (0.46, 17), (0.39, 2), (0.30, -13))):
		ps.append(feather(L, 0.165, 0.020, mat, 0.35).xf((0.015 - 0.008 * i, 0.02 - 0.030 * i, -0.012 * i), r=rot("z", a - 6)))
	if rows > 1:
		for i, (L, a) in enumerate(((0.31, 60), (0.33, 42), (0.31, 24), (0.25, 6))):
			ps.append(feather(L, 0.150, 0.022, mat, 0.6).xf((0.005, 0.005 - 0.030 * i, 0.034 - 0.008 * i), r=rot("z", a - 6)))
	for i, (L, a) in enumerate(((0.18, 56), (0.18, 26), (0.15, -2))):
		ps.append(feather(L, 0.125, 0.026, mat, 0.9).xf((0.0, 0.0 - 0.028 * i, 0.058 - 0.006 * i), r=rot("z", a)))
	ps.append(ball((0.060, 0.072, 0.045), 12, 7, "gold").xf((0.0, -0.025, 0.062)))
	return [p.xf(s=s) for p in ps]


def shoe():
	ps = []
	sole = [(-0.235, 0.0), (-0.225, 0.055), (-0.16, 0.075), (-0.04, 0.060), (0.08, 0.085), (0.18, 0.082), (0.245, 0.045), (0.258, 0.0)]
	o = np.array(sole + [(x, -y) for x, y in sole[::-1][1:-1]]); o = K.round_corners(o, 0.05, 2)
	p = extrude(o, 0.062, 0.018, "white_enamel"); p.xf(r=rot("x", -90))
	p.bend(lambda P: P + np.column_stack([np.zeros(len(P)), 0.035 * np.clip((P[:, 0] - 0.10) / 0.16, 0, 1) ** 2, np.zeros(len(P))])); ps.append(p.xf((0, -0.155, 0)))
	st = [(-0.222, 0.03, 0.15, 0.020), (-0.215, 0.045, 0.235, 0.045), (-0.17, 0.062, 0.275, 0.05), (-0.10, 0.064, 0.255, 0.05), (-0.03, 0.060, 0.205, 0.045), (0.04, 0.066, 0.160, 0.04), (0.11, 0.074, 0.128, 0.035), (0.175, 0.072, 0.112, 0.03), (0.225, 0.052, 0.088, 0.02), (0.246, 0.022, 0.055, 0.01)]
	loops = []
	for x, w, h, _ in st:
		row = []
		for j in range(14):
			a = -2 * math.pi * j / 14; c, s = math.cos(a), math.sin(a); e = 0.72
			row.append((x, -0.135 + (h if s > 0 else 0.02) * math.copysign(abs(s) ** e, s), w * math.copysign(abs(c) ** e, c)))
		loops.append(np.array(row))
	up = loft(loops, "red_fabric", cap0=True, cap1=True, angle=70); up.UV = K.boxmap(up.P, up.F, 6.0, half=False); ps.append(up)
	# collar, toe cap, laces, stripe
	ps.append(tube([(-0.145 + 0.062 * math.cos(a), 0.128 + 0.018 * math.cos(a) * -1, 0.046 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)], 0.017, 7, "white_enamel", closed=True))
	ps.append(ball((0.058, 0.012, 0.042), 12, 4, "dark").xf((-0.145, 0.134, 0)))
	for i, x in enumerate((-0.050, -0.012, 0.026, 0.062)):
		h = np.interp(x, [s[0] for s in st], [s[2] for s in st]) - 0.128
		ps.append(tube([(x - 0.008, h - 0.030, 0.050), (x, h - 0.002, 0.030), (x + 0.003, h + 0.008, 0), (x, h - 0.002, -0.030), (x - 0.008, h - 0.030, -0.050)], 0.0095, 6, "white_enamel"))
	for sg in (1, -1):
		w = [q.xf(s=(-1, 1, 1)) for q in wing(0.52, rows=1)]
		for q in w:
			ps.append(q.xf(r=rot("z", 14)).xf((-0.135, -0.005, 0.066)) if sg > 0 else q.xf(r=rot("z", 14)).xf((-0.135, -0.005, 0.066)).xf(s=(1, 1, -1)))
	return ps


def icons():
	make("icon_speed", [p.xf((0.03, -0.01, 0), s=1.12) for p in shoe()], ao=0.1)
	make("icon_jump", [p.xf((-0.17, -0.12, -0.02), s=1.0) for p in wing(1.0)], ao=0.22)
	o = [(-0.075, -0.10), (0.075, -0.10), (0.075, 0.055), (0.185, 0.055), (0.0, 0.27), (-0.185, 0.055), (-0.075, 0.055)]
	ps = [extrude(K.round_corners(o, [0.02, 0.02, 0.01, 0.035, 0.05, 0.035, 0.01], 3), 0.12, 0.028, "green_enamel")]
	path = []
	for i in range(31):
		t = i / 30; a = t * 2 * math.pi * 2.5; path.append((math.cos(a) * 0.105, -0.245 + 0.125 * t, math.sin(a) * 0.105))
	ps += [tube(path, 0.017, 6, "steel"), lathe([(0.0, -0.29), (0.145, -0.29), (0.155, -0.28), (0.155, -0.262), (0.14, -0.25), (0.0, -0.25)], 20, "steel", angle=40, edge=[0, 1, 1, 1, 1, 0]), lathe([(0.0, -0.13), (0.125, -0.13), (0.13, -0.12), (0.125, -0.10), (0.0, -0.10)], 18, "steel", angle=40)]
	make("icon_super", ps, ao=0.1)
	def shoe_u(a0, a1, y1, mat, n, tone=0.5):
		R, q = 0.215, 0.098; out = [(math.cos(a) * R, math.sin(a) * R - 0.03) for a in np.linspace(a0, a1, n)]; inn = [(math.cos(a) * q, math.sin(a) * q - 0.03) for a in np.linspace(a1, a0, n)]
		return out, inn
	out, inn = shoe_u(math.pi, 2 * math.pi, 0, "", 13)
	u = [(-0.215, 0.115)] + out + [(0.215, 0.115), (0.098, 0.115)] + inn + [(-0.098, 0.115)]
	ps = [extrude(u, 0.125, 0.022, "red_enamel", angle=35)]
	for sg in (-1, 1):
		ps.append(extrude([(sg * 0.1565 - 0.0585, 0.118), (sg * 0.1565 + 0.0585, 0.118), (sg * 0.1565 + 0.0585, 0.225), (sg * 0.1565 - 0.0585, 0.225)], 0.125, 0.018, "steel"))
	make("icon_magnet", [p.xf((0, 0.0, 0)) for p in ps], ao=0.1)
	half = [(0.0, -0.275), (0.12, -0.185), (0.20, -0.06), (0.222, 0.08), (0.215, 0.205), (0.11, 0.215)]
	o = np.array(half + [(0.0, 0.245)] + [(-x, y) for x, y in half[::-1][:-1]]); o = K.round_corners(o, 0.03, 2)
	ps = [extrude(o, 0.085, 0.02, "steel"), pillow(K.inset(K.ccw(o), 0.034), 0.080, 4, "blue_enamel", power=2.6)]
	for sg in (0, 180):
		ps.append(extrude(star_outline(0.105, 0.048, round_tip=0.14, k=2), 0.03, 0.008, "gold").xf((0, 0.01, 0.080)).xf(r=rot("y", sg)))
	make("icon_shield", ps, ao=0.1)


def bubble():
	make("bubble", [ball(0.475, 32, 18, "bubble")], ao=0)
	make("shield_bubble", [ball(0.85, 48, 28, "shield")], ao=0)


# ================================================================ go

ALL = {"coin": coin, "gem": gem, "shard": shard, "heart": heart, "star": star, "clock": clock, "crate": crate, "crate_bits": crate_bits, "crumble": crumble,
	"door": door, "lever": lever, "spring": spring, "lift": lift, "spikes": spikes, "mush_stem": mush_stem, "portal": portal, "torch": torch,
	"sign_post": sign_post, "flag": flag, "icons": icons, "bubble": bubble,
	"mush_cap": lambda: [mush_cap(k) for k in range(1, 6)], "plank": lambda: [plank(k) for k in range(1, 9)],
	"cloudplat": lambda: [cloudplat(k) for k in range(1, 9)], "fader": lambda: [fader(k) for k in range(1, 6)], "faller": lambda: [faller(k) for k in range(1, 6)]}


def main():
	import time
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name, fn in ALL.items():
		t = time.time(); rnd.seed(name); fn(); print("  %-12s %.1f s" % (name, time.time() - t))
	want = dict(filepath=OUT, export_format="GLB", export_yup=True, export_apply=False, export_materials="EXPORT", export_image_format="NONE", export_animations=False,
		export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_active_vertex_color_when_no_material=True, export_texcoords=True, export_normals=True, export_tangents=False, export_cameras=False, export_lights=False)
	known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
	bpy.ops.export_scene.gltf(**{k: v for k, v in want.items() if k in known})
	for n in sorted(K.STATS):
		print("TRIS %-18s %d" % (n, K.STATS[n]))


main()
