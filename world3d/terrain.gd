extends RefCounted
## Turns solid tiles into 3D ground: a rounded, bevelled strip of land as deep as the walkway.
## The outline matches the 2D collision exactly; only the front edge is rounded off.
##
## Every front vertex asks "how far is the nearest open tile?" and curves back near open
## edges. Because that only depends on the map, neighbouring tiles always meet without cracks.

const Look := preload("res://world3d/look.gd")
const GROUND := 12
const DEEP := 17
const R := 0.26                                   # radius of the rounded edges
const CUTS := [0.0, 0.07, 0.26, 0.74, 0.93, 1.0]  # where a tile is sliced, denser at the edges
const TOP_Z := [0.0, 0.2, 0.42, 0.64, 0.84, 1.0]  # slices of a top face, back to front

static var materials := {}

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()
var solid := {}


static func material(theme: String) -> ShaderMaterial:
	if materials.has(theme):
		return materials[theme]
	var look := Look.of(theme)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders3d/terrain.gdshader")
	for layer in ["top", "side", "deep"]:
		m.set_shader_parameter(layer + "_a", Look.tex(look[layer], "albedo"))
		m.set_shader_parameter(layer + "_n", Look.tex(look[layer], "normal"))
		m.set_shader_parameter(layer + "_o", Look.tex(look[layer], "orm"))
	m.set_shader_parameter("noise_tex", Look.noise())
	var tint: Color = look["top_tint"]
	m.set_shader_parameter("top_tint", Vector3(tint.r, tint.g, tint.b))
	var side: Color = look.get("side_tint", Color.WHITE)
	m.set_shader_parameter("side_tint", Vector3(side.r, side.g, side.b))
	m.set_shader_parameter("side_soft", look.get("side_soft", 0.0))
	m.set_shader_parameter("cap", look["cap"])
	m.set_shader_parameter("wet", look.get("wet", 0.0))
	m.set_shader_parameter("sparkle", 0.9 if theme == "snow" else 0.0)
	m.set_shader_parameter("glow_low", 1.1 if theme == "castle" else 0.0)
	materials[theme] = m
	return m


## Build a mesh for these cells. `all` is the whole map (Vector2i -> theme), used to see which
## sides are open. Tiles with y down, like the simulation.
func build(cells: Array, all: Dictionary) -> ArrayMesh:
	solid = all
	var rows := {}      # merge plain inner tiles into long strips: y -> [x...]
	for c: Vector2i in cells:
		if _plain(c):
			rows.get_or_add(c.y, []).append(c.x)
		else:
			_front(c)
		_sides(c)
	for y: int in rows:
		var xs: Array = rows[y]
		xs.sort()
		var i := 0
		while i < xs.size():
			var j := i
			var d := _depth(Vector2i(xs[i], y))
			while j + 1 < xs.size() and xs[j + 1] == xs[j] + 1 and _depth(Vector2i(xs[j + 1], y)) == d and j - i < 11:
				j += 1
			var top := float(GROUND - y)
			_quad(Vector3(xs[i], top, Look.Z_FRONT), Vector3(xs[j] + 1, top, Look.Z_FRONT),
				Vector3(xs[j] + 1, top - 1.0, Look.Z_FRONT), Vector3(xs[i], top - 1.0, Look.Z_FRONT),
				Vector3.BACK, d, d + 1.0)
			i = j + 1
	if verts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _has(x: int, y: int) -> bool:
	return y > DEEP or solid.has(Vector2i(x, y))


## No open tile anywhere around it, so its front is flat.
func _plain(c: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if not _has(c.x + dx, c.y + dy):
				return false
	return true


## Solid tiles above this one, up to 4: how far below the surface its top edge is.
func _depth(c: Vector2i) -> float:
	var n := 0
	while n < 4 and solid.has(Vector2i(c.x, c.y - n - 1)):
		n += 1
	return float(n)


func _col(depth: float, shade: float = 1.0) -> Color:
	return Color(minf(depth / 4.0, 1.0), shade, 0.0)


func _front(c: Vector2i) -> void:
	var up := not _has(c.x, c.y - 1)
	var down := not _has(c.x, c.y + 1)
	var left := not _has(c.x - 1, c.y)
	var right := not _has(c.x + 1, c.y)
	var ul := not up and not left and not _has(c.x - 1, c.y - 1)
	var ur := not up and not right and not _has(c.x + 1, c.y - 1)
	var dl := not down and not left and not _has(c.x - 1, c.y + 1)
	var dr := not down and not right and not _has(c.x + 1, c.y + 1)
	var depth := _depth(c)
	var base := verts.size()
	var y0 := float(GROUND - c.y)
	for v: float in CUTS:
		for u: float in CUTS:
			# push away from every open side; the sum bends smoothly round corners
			var a := Vector2.ZERO
			if up:
				a.y += maxf(0.0, R - v)
			if down:
				a.y -= maxf(0.0, R - (1.0 - v))
			if left:
				a.x -= maxf(0.0, R - u)
			if right:
				a.x += maxf(0.0, R - (1.0 - u))
			if ul:
				a += _corner(Vector2(u, v), Vector2(-1, 1))
			if ur:
				a += _corner(Vector2(1.0 - u, v), Vector2(1, 1))
			if dl:
				a += _corner(Vector2(u, 1.0 - v), Vector2(-1, -1))
			if dr:
				a += _corner(Vector2(1.0 - u, 1.0 - v), Vector2(1, -1))
			var t := minf(a.length() / R, 1.0)
			var flat := sqrt(1.0 - t * t)
			var dir := a.normalized() * t
			verts.append(Vector3(c.x + u, y0 - v, Look.Z_FRONT - R * (1.0 - flat)))
			norms.append(Vector3(dir.x, dir.y, maxf(flat, 0.001)).normalized())
			cols.append(_col(depth + v))
	var n := CUTS.size()
	for j in n - 1:
		for i in n - 1:
			var p := base + j * n + i
			idx.append_array(PackedInt32Array([p, p + 1, p + n, p + 1, p + n + 1, p + n]))


## Inner corner: only the diagonal neighbour is open. d = distance along x and y to it.
func _corner(d: Vector2, sgn: Vector2) -> Vector2:
	var len := d.length()
	if len >= R:
		return Vector2.ZERO
	var dir := d / len if len > 0.0001 else Vector2(0.7071, 0.7071)
	return dir * sgn * (R - len)


## Top, bottom and side walls, running back from the rounded front edge.
func _sides(c: Vector2i) -> void:
	var y0 := float(GROUND - c.y)
	var zf := Look.Z_FRONT - R
	var zb := Look.Z_BACK
	var depth := _depth(c)
	if not _has(c.x, c.y - 1):
		# darker where a wall rises right next to it
		var sl := 0.62 if _has(c.x - 1, c.y - 1) else 1.0
		var sr := 0.62 if _has(c.x + 1, c.y - 1) else 1.0
		var base := verts.size()
		for k: float in TOP_Z:
			for u: float in [0.0, 0.3, 0.7, 1.0]:
				var shade := 1.0
				if u == 0.0:
					shade = sl
				elif u == 1.0:
					shade = sr
				verts.append(Vector3(c.x + u, y0, lerpf(zb, zf, k)))
				norms.append(Vector3.UP)
				cols.append(_col(0.0, shade))
		for j in TOP_Z.size() - 1:
			for i in 3:
				var p := base + j * 4 + i
				idx.append_array(PackedInt32Array([p, p + 1, p + 4, p + 1, p + 5, p + 4]))
	if not _has(c.x, c.y + 1):
		_quad(Vector3(c.x, y0 - 1.0, zf), Vector3(c.x + 1, y0 - 1.0, zf), Vector3(c.x + 1, y0 - 1.0, zb), Vector3(c.x, y0 - 1.0, zb),
			Vector3.DOWN, depth + 1.0, depth + 1.0, 0.6)
	if not _has(c.x - 1, c.y):
		_quad(Vector3(c.x, y0, zb), Vector3(c.x, y0, zf), Vector3(c.x, y0 - 1.0, zf), Vector3(c.x, y0 - 1.0, zb), Vector3.LEFT, depth, depth + 1.0)
	if not _has(c.x + 1, c.y):
		_quad(Vector3(c.x + 1, y0, zf), Vector3(c.x + 1, y0, zb), Vector3(c.x + 1, y0 - 1.0, zb), Vector3(c.x + 1, y0 - 1.0, zf), Vector3.RIGHT, depth, depth + 1.0)


## Corners clockwise as seen from outside, first two = upper edge.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, d0: float, d1: float, shade: float = 1.0) -> void:
	var base := verts.size()
	verts.append_array(PackedVector3Array([a, b, c, d]))
	norms.append_array(PackedVector3Array([n, n, n, n]))
	var c0 := _col(d0, shade)
	var c1 := _col(d1, shade)
	cols.append_array(PackedColorArray([c0, c0, c1, c1]))
	idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
