extends RefCounted
## Every mesh the 3D effects use, built once in code and shared by all of them.
## Many are only "raw material": the shaders in shaders3d/fx_*.gdshader bend and move them.

static var _cache := {}


static func get_mesh(what: String) -> Mesh:
	if not _cache.has(what):
		_cache[what] = _make(what)
	return _cache[what]


static func _make(what: String) -> Mesh:
	match what:
		"swarm": return _swarm(96)
		"rocks": return _bits(_rock_shapes(4), 28)
		"shards": return _bits(_shard_shapes(3), 28)
		"drops": return _bits([_ball_shape()], 28)
		"papers": return _bits([_paper_shape()], 90)
		"quad": return _quad()
		"floor": return _plane()
		"wall": return _upright()
		"tube": return _tube(40, 8)
		"flames": return _flames(3)
		"flame_ring": return _flames(13)
		"claws": return _claws()
		"bolts": return _bolts(8, 40)
		"sphere": return _sphere(36, 18)
		"dome": return _sphere(48, 24)
		"crown": return _crown(72, 7)
		"stone_spikes": return _stone_spikes()
		"ice_spikes": return _ice_spikes()
		"thorns": return _thorns()
		"lance": return _lance()
		"saw": return _saw()
		"star": return _star()
		"mark": return _mark()
		"burst": return _comic_burst()
		"pow_text": return _letters("POW!", 0.52, 0.155)
		"level_text": return _letters("LEVEL UP!", 0.50, 0.15)
		"butterfly": return _butterfly()
		"bird": return _bird()
		"bat": return _bat()
	push_error("no such effect mesh: " + what)
	return QuadMesh.new()


static func names() -> Array:
	return ["swarm", "rocks", "shards", "drops", "papers", "quad", "floor", "wall", "tube", "flames",
		"flame_ring", "claws", "bolts", "sphere", "dome", "crown", "stone_spikes", "ice_spikes", "thorns", "lance",
		"saw", "star", "mark", "burst", "pow_text", "level_text", "butterfly", "bird", "bat"]


# ------------------------------------------------------------------ a tiny mesh writer

class Build:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var idx := PackedInt32Array()
	var use_uv2 := false
	var use_col := false
	var use_custom := false

	func add(p: Vector3, nor := Vector3.BACK, t := Vector2.ZERO, t2 := Vector2.ZERO, c := Color.WHITE,
			a0 := Vector4.ZERO, a1 := Vector4.ZERO) -> int:
		v.append(p)
		n.append(nor)
		uv.append(t)
		uv2.append(t2)
		col.append(c)
		c0.append_array([a0.x, a0.y, a0.z, a0.w])
		c1.append_array([a1.x, a1.y, a1.z, a1.w])
		return v.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		idx.append_array([a, b, c])

	func quad(a: int, b: int, c: int, d: int) -> void:
		idx.append_array([a, b, c, a, c, d])

	## Smooth normals from the triangles, for everything from vertex `start` on.
	func smooth(start := 0, facet := 0.0) -> void:
		var sum := PackedVector3Array()
		sum.resize(v.size())
		for i in range(0, idx.size(), 3):
			if idx[i] < start:
				continue
			var f := (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])
			for k in 3:
				sum[idx[i + k]] += f
		for i in range(start, v.size()):
			if sum[i].length_squared() > 1e-12:
				n[i] = sum[i].normalized()
		if facet > 0.0:
			_facet(start, facet)

	## Split the triangles so each face is partly flat: chunky, but with softened edges.
	func _facet(start: int, k: float) -> void:
		var old := idx.duplicate()
		idx.clear()
		for i in range(0, old.size(), 3):
			if old[i] < start:
				idx.append_array([old[i], old[i + 1], old[i + 2]])
				continue
			var a := v[old[i]]
			var f := (v[old[i + 2]] - a).cross(v[old[i + 1]] - a).normalized()
			for j in 3:
				var o := old[i + j]
				var c := Vector4(c0[o * 4], c0[o * 4 + 1], c0[o * 4 + 2], c0[o * 4 + 3])
				var d := Vector4(c1[o * 4], c1[o * 4 + 1], c1[o * 4 + 2], c1[o * 4 + 3])
				idx.append(add(v[o], n[o].lerp(f, k).normalized(), uv[o], uv2[o], col[o], c, d))

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		if use_uv2:
			a[Mesh.ARRAY_TEX_UV2] = uv2
		if use_col:
			a[Mesh.ARRAY_COLOR] = col
		var flags := 0
		if use_custom:
			a[Mesh.ARRAY_CUSTOM0] = c0
			a[Mesh.ARRAY_CUSTOM1] = c1
			flags = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
				| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
		return m


static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


## Even directions over a sphere, sorted far to near, so puffs in one mesh always overlap correctly
## (the camera looks along -Z), with shuffled ranks so any share of them is still an even cloud.
static func _directions(count: int, r: RandomNumberGenerator) -> Array:
	var ranks := range(count)
	for i in range(count - 1, 0, -1):
		var j := r.randi_range(0, i)
		var keep: int = ranks[i]
		ranks[i] = ranks[j]
		ranks[j] = keep
	var out := []
	for i in count:
		var z := -1.0 + 2.0 * (i + 0.5) / count
		var a := i * 2.399963 + r.randf_range(-0.3, 0.3)
		var w := sqrt(1.0 - z * z)
		out.append([Vector4(cos(a) * w, sin(a) * w, z, (ranks[i] + 0.5) / count),
			Vector4(r.randf(), r.randf(), r.randf(), r.randf())])
	return out


# ------------------------------------------------------------------ particles

static func _swarm(count: int) -> Mesh:
	var b := Build.new()
	b.use_custom = true
	for d in _directions(count, _rng(11)):
		var i := b.add(Vector3.ZERO, Vector3.BACK, Vector2(0, 0), Vector2.ZERO, Color.WHITE, d[0], d[1])
		b.add(Vector3.ZERO, Vector3.BACK, Vector2(1, 0), Vector2.ZERO, Color.WHITE, d[0], d[1])
		b.add(Vector3.ZERO, Vector3.BACK, Vector2(1, 1), Vector2.ZERO, Color.WHITE, d[0], d[1])
		b.add(Vector3.ZERO, Vector3.BACK, Vector2(0, 1), Vector2.ZERO, Color.WHITE, d[0], d[1])
		b.quad(i, i + 1, i + 2, i + 3)
	return b.mesh()


## Copies of a few small shapes, one per particle.
static func _bits(shapes: Array, count: int) -> Mesh:
	var b := Build.new()
	b.use_custom = true
	var k := 0
	for d in _directions(count, _rng(23)):
		var s: Build = shapes[k % shapes.size()]
		k += 1
		var at := b.v.size()
		for i in s.v.size():
			b.add(s.v[i], s.n[i], s.uv[i], Vector2.ZERO, Color.WHITE, d[0], d[1])
		for i in s.idx:
			b.idx.append(at + i)
	return b.mesh()


static func _rock_shapes(count: int) -> Array:
	var out := []
	var r := _rng(5)
	for k in count:
		var b := Build.new()
		var rows := 4
		var cols := 6
		var top := b.add(Vector3(0, r.randf_range(0.7, 0.95), 0))
		for y in rows - 1:
			var th := PI * (y + 1.0) / rows
			for x in cols:
				var a := TAU * (x + 0.5 * (y % 2)) / cols
				var q := r.randf_range(0.72, 1.12)
				b.add(Vector3(cos(a) * sin(th) * q * 1.1, cos(th) * q * 0.85, sin(a) * sin(th) * q * 0.9))
		var bottom := b.add(Vector3(0, r.randf_range(-0.9, -0.7), 0))
		for x in cols:
			var x2 := (x + 1) % cols
			b.tri(top, 1 + x2, 1 + x)
			b.tri(bottom, 1 + (rows - 2) * cols + x, 1 + (rows - 2) * cols + x2)
			for y in rows - 2:
				b.quad(1 + y * cols + x, 1 + y * cols + x2, 1 + (y + 1) * cols + x2, 1 + (y + 1) * cols + x)
		_outward(b)
		b.smooth(0, 0.65)
		out.append(b)
	return out


static func _shard_shapes(count: int) -> Array:
	var out := []
	var r := _rng(8)
	for k in count:
		var b := Build.new()
		var sides := 5
		var top := b.add(Vector3(r.randf_range(-0.2, 0.2), 1.25, 0))
		for x in sides:
			var a := TAU * x / sides + r.randf_range(-0.2, 0.2)
			var q := r.randf_range(0.3, 0.5)
			b.add(Vector3(cos(a) * q, r.randf_range(-0.25, 0.25), sin(a) * q * 0.7))
		var bottom := b.add(Vector3(0, r.randf_range(-1.0, -0.7), 0))
		for x in sides:
			b.tri(top, 1 + (x + 1) % sides, 1 + x)
			b.tri(bottom, 1 + x, 1 + (x + 1) % sides)
		_outward(b)
		b.smooth(0, 0.9)
		out.append(b)
	return out


static func _ball_shape() -> Build:
	var b := Build.new()
	var rows := 6
	var cols := 8
	for y in rows + 1:
		for x in cols:
			var th := PI * y / rows
			var a := TAU * x / cols
			var p := Vector3(cos(a) * sin(th), cos(th), sin(a) * sin(th))
			b.add(p * Vector3(0.8, 1.0, 0.8), p)
	for y in rows:
		for x in cols:
			var x2 := (x + 1) % cols
			b.quad(y * cols + x, y * cols + x2, (y + 1) * cols + x2, (y + 1) * cols + x)
	return b


static func _paper_shape() -> Build:
	var b := Build.new()
	for i in 4:
		var x := i / 3.0 * 2.0 - 1.0
		var z := 0.35 * x * x
		var nor := Vector3(-0.7 * x, 0, 1).normalized()
		b.add(Vector3(x, -0.62, z), nor)
		b.add(Vector3(x, 0.62, z), nor)
	for i in 3:
		b.quad(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2)
	return b


## Turn any triangle of a round-ish shape the right way out.
static func _outward(b: Build) -> void:
	for i in range(0, b.idx.size(), 3):
		var p := b.v[b.idx[i]]
		var q := b.v[b.idx[i + 1]]
		var s := b.v[b.idx[i + 2]]
		if (s - p).cross(q - p).dot(p + q + s) < 0.0:
			var keep := b.idx[i + 1]
			b.idx[i + 1] = b.idx[i + 2]
			b.idx[i + 2] = keep


# ------------------------------------------------------------------ simple sheets and tubes

static func _quad() -> Mesh:
	var b := Build.new()
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		b.add(Vector3(c.x * 2.0 - 1.0, c.y * 2.0 - 1.0, 0), Vector3.BACK, c)
	b.quad(0, 1, 2, 3)
	return b.mesh()


static func _plane() -> Mesh:
	var m := PlaneMesh.new()
	m.size = Vector2(2, 2)
	return m


static func _upright() -> Mesh:
	var m := QuadMesh.new()
	m.size = Vector2(2, 2)
	return m


static func _tube(cols: int, rows: int) -> Mesh:
	var b := Build.new()
	for y in rows + 1:
		for x in cols + 1:
			var a := TAU * x / cols
			var v := y / float(rows)
			b.add(Vector3(cos(a), v, sin(a)), Vector3(cos(a), 0, sin(a)), Vector2(x / float(cols), 1.0 - v))
	for y in rows:
		for x in cols:
			var i := y * (cols + 1) + x
			b.quad(i, i + 1, i + cols + 2, i + cols + 1)
	return b.mesh()


static func _sphere(cols: int, rows: int) -> Mesh:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = cols
	m.rings = rows
	return m


static func _flames(count: int) -> Mesh:
	var b := Build.new()
	b.use_uv2 = true
	var rows := 10
	for k in count:
		var id := Vector2((k + 0.001) / maxf(count - 1, 1.0), 0)
		var at := b.v.size()
		for y in rows + 1:
			for x in 3:
				b.add(Vector3(x - 1.0, y / float(rows), 0), Vector3.BACK, Vector2(x / 2.0, 1.0 - y / float(rows)), id)
		for y in rows:
			for x in 2:
				var i := at + y * 3 + x
				b.quad(i, i + 1, i + 4, i + 3)
	return b.mesh()


static func _claws() -> Mesh:
	var b := Build.new()
	b.use_uv2 = true
	var cols := 28
	for glow in [1, 0]:
		for id in [-1, 0, 1]:
			var at := b.v.size()
			for x in cols + 1:
				for y in 3:
					b.add(Vector3(x, y, 0), Vector3.BACK, Vector2(x / float(cols), y / 2.0), Vector2(id, glow))
			for x in cols:
				for y in 2:
					var i := at + x * 3 + y
					b.quad(i, i + 3, i + 4, i + 1)
	return b.mesh()


static func _bolts(count: int, cols: int) -> Mesh:
	var b := Build.new()
	b.use_uv2 = true
	for id in count:
		var at := b.v.size()
		for x in cols + 1:
			for y in 2:
				b.add(Vector3(x, y, 0), Vector3.BACK, Vector2(x / float(cols), y), Vector2(id, 0))
		for x in cols:
			var i := at + x * 2
			b.quad(i, i + 2, i + 3, i + 1)
	return b.mesh()


static func _crown(cols: int, rows: int) -> Mesh:
	var b := Build.new()
	for y in rows + 1:
		for x in cols + 1:
			var a := TAU * x / cols
			b.add(Vector3(cos(a), y / float(rows), sin(a)), Vector3(cos(a), 0, sin(a)), Vector2(x / float(cols), y / float(rows)))
	for y in rows:
		for x in cols:
			var i := y * (cols + 1) + x
			b.quad(i, i + 1, i + cols + 2, i + cols + 1)
	return b.mesh()


# ------------------------------------------------------------------ spikes

## One spike: a tapered, slightly bent stone or crystal. `lean` moves its tip sideways.
static func _spike(b: Build, r: RandomNumberGenerator, foot: Vector3, tall: float, wide: float, lean: Vector3,
		order: float, sides: int, rough: float, flat_tip: float) -> void:
	var start := b.v.size()
	var rows := 5
	var a0 := Vector4(foot.x, foot.y, foot.z, 0)
	var a1 := Vector4(order, r.randf(), tall, r.randf())
	var twist := r.randf() * TAU
	var ridge := []
	for x in sides:
		ridge.append(r.randf_range(1.0 - rough, 1.0 + rough))
	for y in rows:
		var v := y / float(rows)
		var w := wide * (1.0 - pow(v, 1.25) * (1.0 - flat_tip)) * (1.12 if y == 0 else 1.0)
		for x in sides:
			var a := twist + TAU * x / sides + v * 0.35
			var q: float = w * ridge[x] * r.randf_range(1.0 - rough * 0.35, 1.0 + rough * 0.35)
			b.add(foot + Vector3(cos(a) * q, v * tall - (0.25 if y == 0 else 0.0), sin(a) * q * 0.9) + lean * v * v,
				Vector3.UP, Vector2(x, v), Vector2.ZERO, Color.WHITE, a0, a1)
	var tip := b.add(foot + Vector3(0, tall, 0) + lean, Vector3.UP, Vector2(0, 1), Vector2.ZERO, Color.WHITE, a0, a1)
	for y in rows - 1:
		for x in sides:
			var x2 := (x + 1) % sides
			b.quad(start + y * sides + x, start + (y + 1) * sides + x, start + (y + 1) * sides + x2, start + y * sides + x2)
	for x in sides:
		b.tri(start + (rows - 1) * sides + x, tip, start + (rows - 1) * sides + (x + 1) % sides)


static func _stone_spikes() -> Mesh:
	var b := Build.new()
	b.use_custom = true
	var r := _rng(31)
	_spike(b, r, Vector3(0, 0, 0), 1.95, 0.30, Vector3(0.05, 0, 0.05), 0.0, 7, 0.16, 0.06)
	var ring := [[-0.34, 0.12, 1.15, 0.20], [0.34, 0.08, 1.32, 0.21], [-0.14, 0.34, 0.95, 0.19], [0.20, 0.36, 0.72, 0.16],
		[-0.55, 0.05, 0.62, 0.15], [0.57, 0.02, 0.70, 0.15], [0.04, -0.36, 1.25, 0.20], [-0.33, -0.30, 0.85, 0.17], [0.36, -0.28, 0.9, 0.18]]
	for s in ring:
		var foot := Vector3(s[0], 0, s[1])
		_spike(b, r, foot, s[2], s[3], Vector3(s[0], 0, s[1]) * 0.42, 0.3 + r.randf() * 0.7, 6, 0.16, 0.08)
	b.smooth(0, 0.6)
	return b.mesh()


## A run of ice from the middle out to x = 6.6: waves of tall blades with small ones around them.
static func _ice_spikes() -> Mesh:
	var b := Build.new()
	b.use_custom = true
	var r := _rng(47)
	var count := 14
	for i in count:
		var k := (i + 0.5) / count
		var x := 0.15 + k * 6.35
		var tall := 0.62 + 0.62 * absf(sin(k * 9.4 + 0.5)) + 0.28 * k + r.randf_range(-0.08, 0.12)
		var z := r.randf_range(-0.16, 0.16)
		_spike(b, r, Vector3(x, 0, z), tall, 0.20 + tall * 0.11, Vector3(0.05 + tall * r.randf_range(0.02, 0.34), 0, r.randf_range(-0.1, 0.1)), k, 5, 0.12, 0.04)
		for side in [-1, 1]:
			if r.randf() < 0.75:
				var t2 := tall * r.randf_range(0.32, 0.6)
				_spike(b, r, Vector3(x + r.randf_range(-0.2, 0.2), 0, side * r.randf_range(0.26, 0.42)), t2, 0.09 + t2 * 0.06,
					Vector3(0.1 + t2 * 0.15, 0, side * t2 * 0.35), k, 5, 0.18, 0.05)
	b.smooth(0, 0.8)
	return b.mesh()


static func _thorns() -> Mesh:
	var b := Build.new()
	b.use_custom = true
	var r := _rng(53)
	for i in 9:
		var k := (i + 0.5) / 9.0
		var tall := 0.45 + 0.85 * k
		_spike(b, r, Vector3(0.1 + k * 3.4, 0, r.randf_range(-0.14, 0.14)), tall, 0.10 + 0.05 * k, Vector3(0.18 + 0.32 * k, 0, 0), k, 7, 0.08, 0.05)
		for j in 2:
			var t2 := tall * r.randf_range(0.25, 0.42)
			_spike(b, r, Vector3(0.1 + k * 3.4 + r.randf_range(-0.22, 0.22), 0, r.randf_range(-0.36, 0.36)), t2, 0.07, Vector3(-0.12, 0, 0.1), k, 6, 0.1, 0.1)
	b.smooth(0, 0.25)
	return b.mesh()


## A crystal spear along x with its tip at the origin, and small splinters around its tail.
static func _lance() -> Mesh:
	var b := Build.new()
	b.use_custom = true
	var r := _rng(61)
	_spike(b, r, Vector3.ZERO, 1.42, 0.155, Vector3.ZERO, 0.0, 6, 0.10, 0.03)
	for i in 6:
		var a := TAU * i / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		_spike(b, r, out * 0.07 + Vector3(0, 0.02, 0), 0.50 + 0.16 * (i % 2), 0.055, out * 0.24, 0.0, 5, 0.12, 0.05)
	# built standing up, then laid down: foot at -x, tip at 0
	for i in b.v.size():
		b.v[i] = Vector3(b.v[i].y - 1.42, b.v[i].x, b.v[i].z)
	b.smooth(0, 0.8)
	return b.mesh()


# ------------------------------------------------------------------ solid shapes

static func _saw() -> Mesh:
	var b := Build.new()
	var teeth := 8
	var sub := 6
	var cols := teeth * sub
	var rings := [0.0, 0.16, 0.24, 0.42, 0.62, 1.0]
	var thick := [0.16, 0.16, 0.09, 0.09, 0.06, 0.0]
	for face in [1.0, -1.0]:
		var at := b.v.size()
		for i in rings.size():
			for x in cols:
				var k := (x % sub) / float(sub)
				var a := TAU * x / cols
				var q: float = rings[i]
				if i == rings.size() - 1:
					# a tooth: slow climb, then a sharp drop
					q = lerpf(0.68, 1.0, pow(k, 1.6))
				a += q * q * 0.55
				b.add(Vector3(cos(a) * q, sin(a) * q, thick[i] * face), Vector3(0, 0, face), Vector2(x / float(cols), q))
		for i in rings.size() - 1:
			for x in cols:
				var x2 := (x + 1) % cols
				var p := at + i * cols
				if face > 0.0:
					b.quad(p + x, p + cols + x, p + cols + x2, p + x2)
				else:
					b.quad(p + x, p + x2, p + cols + x2, p + cols + x)
	b.smooth()
	for i in b.n.size():
		if b.n[i].z * b.v[i].z < 0.0:
			b.n[i] = -b.n[i]
	return b.mesh()


static func _ring_points(count: int, radius: Callable) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in count:
		var a := TAU * i / count + PI / 2.0
		out.append(Vector2(cos(a), sin(a)) * float(radius.call(i)))
	return out


## A pillowy plate from an outline: raised middle, bevelled edge, back side, plus a dark rim behind it.
static func _pillow(b: Build, pts: PackedVector2Array, rows: Array, back: float, rim: float) -> void:
	b.use_col = true
	var count := pts.size()
	for face in [1.0, -1.0]:
		var start := b.v.size()
		for row in rows:
			for p in pts:
				b.add(Vector3(p.x * row[0], p.y * row[0], row[1] if face > 0.0 else -row[1] * back), Vector3(0, 0, face))
		for i in rows.size() - 1:
			for x in count:
				var x2 := (x + 1) % count
				var p := start + i * count
				if face > 0.0:
					b.quad(p + x, p + x2, p + count + x2, p + count + x)
				else:
					b.quad(p + x, p + count + x, p + count + x2, p + x2)
		b.smooth(start, 0.0)
	for i in b.n.size():
		if b.n[i].z * b.v[i].z < 0.0:
			b.n[i] = -b.n[i]
	if rim > 0.0:
		var start := b.v.size()
		var c := b.add(Vector3(0, 0, -0.10), Vector3.BACK, Vector2.ZERO, Vector2.ZERO, Color.BLACK)
		for i in count:
			var p := pts[i]
			var e := (pts[(i + 1) % count] - pts[(i + count - 1) % count]).normalized()
			var out := (p + p.normalized() * rim * 0.55 + Vector2(e.y, -e.x) * rim * 0.55)
			b.add(Vector3(out.x, out.y, -0.10), Vector3.BACK, Vector2.ZERO, Vector2.ZERO, Color.BLACK)
		for i in count:
			b.tri(c, start + 1 + (i + 1) % count, start + 1 + i)


static func _star() -> Mesh:
	var b := Build.new()
	# rounded points: a few samples around every tip
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0 + PI / 2.0
		if i % 2 == 0:
			for s in [-0.09, 0.0, 0.09]:
				pts.append(Vector2(cos(a + s), sin(a + s)) * (0.97 if s != 0.0 else 1.0))
		else:
			pts.append(Vector2(cos(a), sin(a)) * 0.52)
	_pillow(b, pts, [[0.0, 0.36], [0.45, 0.32], [0.80, 0.20], [1.0, 0.03]], 1.0, 0.16)
	return b.mesh()


## The "!" of a surprised bot: a fat tapered bar over a ball, on a dark backing.
static func _mark() -> Mesh:
	var b := Build.new()
	b.use_col = true
	var cols := 20
	var bar := [[0.02, 0.0], [0.09, 0.012], [0.115, 0.06], [0.175, 0.42], [0.185, 0.50], [0.16, 0.56], [0.09, 0.595], [0.0, 0.60]]
	var dot := []
	for i in 9:
		var th := PI * i / 8.0
		dot.append([sin(th) * 0.13, -0.22 - cos(th) * 0.13])
	for prof: Array in [bar, dot]:
		var start := b.v.size()
		for p in prof:
			for x in cols:
				var a := TAU * x / cols
				b.add(Vector3(cos(a) * p[0], p[1], sin(a) * p[0]), Vector3(cos(a), 0, sin(a)))
		for i in prof.size() - 1:
			for x in cols:
				var x2 := (x + 1) % cols
				var q := start + i * cols
				b.quad(q + x, q + cols + x, q + cols + x2, q + x2)
		b.smooth(start)
		# backing silhouette: the outline of the profile, pushed outward
		var side := PackedVector2Array()
		for p in prof:
			side.append(Vector2(p[0], p[1]))
		for i in range(prof.size() - 1, -1, -1):
			side.append(Vector2(-float(prof[i][0]), prof[i][1]))
		for shape in Geometry2D.offset_polygon(side, 0.055, Geometry2D.JOIN_ROUND):
			var back := b.v.size()
			for q in shape:
				b.add(Vector3(q.x, q.y, -0.10), Vector3.BACK, Vector2.ZERO, Vector2.ZERO, Color.BLACK)
			var tris := Geometry2D.triangulate_polygon(shape)
			for i in range(0, tris.size(), 3):
				b.tri(back + tris[i], back + tris[i + 1], back + tris[i + 2])
	return b.mesh()


## Comic explosion plate: a jagged star with a bevel, for POW.
static func _comic_burst() -> Mesh:
	var r := _rng(3)
	var b := Build.new()
	var tips := 13
	var pts := _ring_points(tips * 2, func(i: int) -> float:
		return r.randf_range(0.86, 1.08) if i % 2 == 0 else r.randf_range(0.56, 0.64))
	for i in pts.size():
		pts[i] = Vector2(pts[i].x * 1.12, pts[i].y * 0.92)
	_pillow(b, pts, [[0.0, 0.16], [0.55, 0.15], [0.90, 0.09], [1.0, 0.0]], 0.4, 0.09)
	return b.mesh()


# Letters as pen strokes: [width, [polyline], [polyline]...] in a box one unit tall.
const GLYPHS := {
	"P": [0.60, [Vector2(0, 0), Vector2(0, 1), Vector2(0.34, 1), Vector2(0.54, 0.92), Vector2(0.60, 0.74), Vector2(0.54, 0.56), Vector2(0.34, 0.47), Vector2(0, 0.47)]],
	"O": [0.76, [Vector2(0.38, 1), Vector2(0.62, 0.92), Vector2(0.74, 0.70), Vector2(0.76, 0.5), Vector2(0.74, 0.30), Vector2(0.62, 0.08), Vector2(0.38, 0), Vector2(0.14, 0.08), Vector2(0.02, 0.30), Vector2(0, 0.5), Vector2(0.02, 0.70), Vector2(0.14, 0.92), Vector2(0.38, 1)]],
	"W": [1.04, [Vector2(0, 1), Vector2(0.23, 0), Vector2(0.52, 0.74), Vector2(0.81, 0), Vector2(1.04, 1)]],
	"L": [0.48, [Vector2(0, 1), Vector2(0, 0), Vector2(0.48, 0)]],
	"E": [0.48, [Vector2(0.48, 1), Vector2(0, 1), Vector2(0, 0), Vector2(0.48, 0)], [Vector2(0, 0.5), Vector2(0.40, 0.5)]],
	"V": [0.74, [Vector2(0, 1), Vector2(0.37, 0), Vector2(0.74, 1)]],
	"U": [0.66, [Vector2(0, 1), Vector2(0, 0.34), Vector2(0.09, 0.09), Vector2(0.33, 0), Vector2(0.57, 0.09), Vector2(0.66, 0.34), Vector2(0.66, 1)]],
	"!": [0.0, [Vector2(0, 1), Vector2(0, 0.44)], [Vector2(0, 0), Vector2(0, 0.01)]],
	" ": [0.16],
}


## Fat inflated letters: the outline is grown around pen strokes and the middle bulges like a balloon.
static func _letters(words: String, tall: float, pen: float) -> Mesh:
	var b := Build.new()
	b.use_col = true
	var gap := pen * 2.0 + 0.13
	var total := -gap
	for ch in words:
		total += float(GLYPHS[ch][0]) + gap
	var x := -total / 2.0
	for ch in words:
		var g: Array = GLYPHS[ch]
		if g.size() > 1:
			_balloon(b, g, Vector2(x, -0.5), tall, pen + 0.075, Color.BLACK, -0.12)
			_balloon(b, g, Vector2(x, -0.5), tall, pen, Color.WHITE, 0.0)
		x += float(g[0]) + gap
	return b.mesh()


static func _stroke_distance(p: Vector2, g: Array) -> float:
	var d := 99.0
	for i in range(1, g.size()):
		var line: Array = g[i]
		for j in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[j], line[j + 1])
			d = minf(d, p.distance_to(q))
	return d


static func _balloon(b: Build, g: Array, at: Vector2, tall: float, pen: float, c: Color, back: float) -> void:
	var step := 0.05 if back == 0.0 else 0.09
	var cols := ceili((float(g[0]) + pen * 2.0) / step) + 2
	var rows := ceili((1.0 + pen * 2.0) / step) + 2
	var start := b.v.size()
	var dist := PackedFloat32Array()
	for y in rows + 1:
		for x in cols + 1:
			var p := Vector2(-pen - step + x * step, -pen - step + y * step)
			var d := _stroke_distance(p, g) - pen
			dist.append(d)
			if d > 0.0 and d < step * 1.6:
				# pull border points onto the outline
				var e := 0.01
				var grad := Vector2(_stroke_distance(p + Vector2(e, 0), g) - _stroke_distance(p - Vector2(e, 0), g),
					_stroke_distance(p + Vector2(0, e), g) - _stroke_distance(p - Vector2(0, e), g)).normalized()
				p -= grad * d
				d = 0.0
			var k := clampf(-d / pen, 0.0, 1.0)
			var z := back if back != 0.0 else 0.20 * sqrt(1.0 - (1.0 - k) * (1.0 - k))
			b.add(Vector3(p.x + at.x, p.y + at.y, z) * tall, Vector3.BACK, Vector2.ZERO, Vector2.ZERO, c)
	for y in rows:
		for x in cols:
			var i := y * (cols + 1) + x
			var near := 0
			for k: int in [i, i + 1, i + cols + 1, i + cols + 2]:
				if dist[k] < step * 0.75:
					near += 1
			if near == 4 and minf(minf(dist[i], dist[i + 1]), minf(dist[i + cols + 1], dist[i + cols + 2])) < 0.0:
				b.quad(start + i, start + i + cols + 1, start + i + cols + 2, start + i + 1)
	if back == 0.0:
		b.smooth(start)
		for i in range(start, b.n.size()):
			if b.n[i].z < 0.0:
				b.n[i] = -b.n[i]


# ------------------------------------------------------------------ critters (they fly toward +Z)

## A wing as a fan around its root. reach(k) gives the length at k = 0..1 across the angle.
static func _wing(b: Build, side: float, root: Vector3, from: float, to: float, reach: Callable, lower: float,
		cols: int, rows: int, dome: float) -> void:
	var start := b.v.size()
	for x in cols + 1:
		var k := x / float(cols)
		var a := lerpf(from, to, k)
		var far: float = reach.call(k)
		for y in rows + 1:
			var v := y / float(rows)
			var q := far * v
			var p := root + Vector3(cos(a) * q, sin(v * PI) * dome, sin(a) * q)
			b.add(Vector3(p.x * side, p.y, p.z), Vector3.UP, Vector2(v, k), Vector2.ZERO,
				Color(1, lower, side * 0.5 + 0.5, clampf(cos(a) * q * 2.0, 0.002, 1.0)))
	for x in cols:
		for y in rows:
			var i := start + x * (rows + 1) + y
			if side > 0.0:
				b.quad(i, i + 1, i + rows + 2, i + rows + 1)
			else:
				b.quad(i, i + rows + 1, i + rows + 2, i + 1)


## A body from rings along z: each ring is [z, radius x, radius y, height, colour].
static func _body(b: Build, rings: Array, cols: int) -> void:
	var start := b.v.size()
	for ring in rings:
		for x in cols:
			var a := TAU * x / cols
			b.add(Vector3(cos(a) * ring[1], sin(a) * ring[2] + ring[3], ring[0]), Vector3(cos(a), sin(a), 0),
				Vector2(ring[0], x / float(cols)), Vector2.ZERO, ring[4])
	for i in rings.size() - 1:
		for x in cols:
			var x2 := (x + 1) % cols
			var p := start + i * cols
			b.quad(p + x, p + x2, p + cols + x2, p + cols + x)
	b.smooth(start)
	# whatever way the faces came out, point the normals away from the spine
	for i in range(start, b.v.size()):
		var ring: Array = rings[floori(float(i - start) / cols)]
		var out := b.v[i] - Vector3(0, ring[3], b.v[i].z)
		if b.n[i].dot(out) < 0.0:
			b.n[i] = -b.n[i]


static func _ball(b: Build, at: Vector3, radius: float, c: Color) -> void:
	var start := b.v.size()
	for y in 5:
		for x in 6:
			var th := PI * y / 4.0
			var a := TAU * x / 6
			var p := Vector3(cos(a) * sin(th), cos(th), sin(a) * sin(th))
			b.add(at + p * radius, p, Vector2.ZERO, Vector2.ZERO, c)
	for y in 4:
		for x in 6:
			var x2 := (x + 1) % 6
			b.quad(start + y * 6 + x, start + y * 6 + x2, start + (y + 1) * 6 + x2, start + (y + 1) * 6 + x)


static func _butterfly() -> Mesh:
	var b := Build.new()
	b.use_col = true
	var body := Color(1, 0, 0, 0)
	_body(b, [[-0.20, 0.004, 0.004, 0.0, body], [-0.12, 0.020, 0.020, 0.0, body], [0.0, 0.026, 0.026, 0.0, body],
		[0.07, 0.030, 0.030, 0.0, body], [0.11, 0.018, 0.018, 0.0, body], [0.15, 0.026, 0.026, 0.0, body], [0.18, 0.004, 0.004, 0.0, body]], 8)
	for side in [1.0, -1.0]:
		_wing(b, side, Vector3(0.015, 0, 0.05), deg_to_rad(-12), deg_to_rad(66),
			func(k: float) -> float: return 0.50 * (0.72 + 0.34 * sin(clampf(k * 1.25, 0, 1) * PI * 0.72)) * (1.0 - 0.10 * pow(1.0 - k, 4.0)), 0.0, 14, 5, 0.02)
		_wing(b, side, Vector3(0.012, -0.004, 0.01), deg_to_rad(-78), deg_to_rad(4),
			func(k: float) -> float: return 0.36 * (0.80 + 0.22 * sin(k * PI)) * (1.0 + 0.05 * sin(k * 18.0)), 1.0, 14, 5, 0.015)
	return b.mesh()


static func _bird() -> Mesh:
	var b := Build.new()
	b.use_col = true
	var c := Color(1, 0, 0, 0)
	var beak := Color(1, 1, 0, 0)
	_body(b, [[-0.22, 0.012, 0.010, 0.02, c], [-0.15, 0.05, 0.045, 0.015, c], [-0.05, 0.085, 0.085, 0.0, c], [0.05, 0.095, 0.095, 0.0, c],
		[0.12, 0.080, 0.085, 0.025, c], [0.18, 0.078, 0.082, 0.05, c], [0.24, 0.058, 0.060, 0.055, c], [0.275, 0.028, 0.026, 0.05, c]], 10)
	_body(b, [[0.262, 0.026, 0.020, 0.045, beak], [0.30, 0.016, 0.012, 0.040, beak], [0.35, 0.001, 0.001, 0.030, beak]], 6)
	for side in [1.0, -1.0]:
		_ball(b, Vector3(0.062 * side, 0.075, 0.205), 0.016, Color(0, 0, 0, 0))
		_wing(b, side, Vector3(0.06, 0.03, 0.03), deg_to_rad(-34), deg_to_rad(22),
			func(k: float) -> float: return lerpf(0.30, 0.46, smoothstep(0.0, 0.75, k)) * (1.0 + 0.05 * sin(k * 26.0) * (1.0 - k)), 0.0, 12, 5, 0.03)
	# the tail: a little flat fan
	var start := b.v.size()
	var tail := Color(1, 0.6, 0, 0)
	for x in 5:
		var a := lerpf(-0.42, 0.42, x / 4.0)
		b.add(Vector3(sin(a) * 0.03, 0.02, -0.18), Vector3.UP, Vector2(0.2, 0.2), Vector2.ZERO, tail)
		b.add(Vector3(sin(a) * 0.20, 0.03, -0.18 - cos(a) * (0.17 + 0.02 * (x % 2))), Vector3.UP, Vector2(0.9, x * 0.2), Vector2.ZERO, tail)
	for x in 4:
		b.quad(start + x * 2, start + x * 2 + 1, start + x * 2 + 3, start + x * 2 + 2)
	return b.mesh()


static func _bat() -> Mesh:
	var b := Build.new()
	b.use_col = true
	var c := Color(1, 0, 0, 0)
	_body(b, [[-0.13, 0.008, 0.008, 0.0, c], [-0.08, 0.05, 0.05, 0.0, c], [0.0, 0.075, 0.08, 0.0, c], [0.06, 0.07, 0.075, 0.02, c],
		[0.12, 0.068, 0.07, 0.04, c], [0.17, 0.045, 0.045, 0.035, c], [0.19, 0.01, 0.01, 0.03, c]], 9)
	for side in [1.0, -1.0]:
		_ball(b, Vector3(0.032 * side, 0.060, 0.170), 0.014, Color(0, 0, 0, 0))
		# ears
		var e := b.v.size()
		b.add(Vector3(0.018 * side, 0.09, 0.10), Vector3.BACK, Vector2.ZERO, Vector2.ZERO, c)
		b.add(Vector3(0.066 * side, 0.075, 0.10), Vector3.BACK, Vector2.ZERO, Vector2.ZERO, c)
		b.add(Vector3(0.062 * side, 0.18, 0.085), Vector3.BACK, Vector2.ZERO, Vector2.ZERO, c)
		b.tri(e, e + 1, e + 2)
		# webbed wing: scallops along the back edge
		_wing(b, side, Vector3(0.045, 0.01, 0.04), deg_to_rad(-58), deg_to_rad(20),
			func(k: float) -> float: return lerpf(0.26, 0.50, smoothstep(0.1, 1.0, k)) * (0.80 + 0.20 * absf(cos(k * PI * 3.0))), 0.0, 18, 5, 0.03)
	return b.mesh()
