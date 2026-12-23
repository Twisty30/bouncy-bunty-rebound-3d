extends Node3D
## The scenery behind the path: hills, dunes, peaks or crags with trees and landmarks, a river
## (or a lava lake) in the gorge below, and dressing in front. Built in 48-unit wide segments
## around the camera, so it can go on forever in Rush Mode.

const Look := preload("res://world3d/look.gd")
const Water := preload("res://world3d/water.gd")
const Nature := preload("res://props3d/nature.gd")

const SEG := 48.0
const ROWS := [-3.0, -5.0, -7.0, -9.0, -11.0, -13.5, -16.0, -19.0, -23.0, -28.0, -34.0, -42.0, -52.0, -64.0, -80.0, -100.0, -126.0, -160.0]
const BASE_Y := -5.2      # the river's surface

var theme := "grass"
var segments := {}        # index -> Node3D
var noise := FastNoiseLite.new()
var river := MeshInstance3D.new()
var material: ShaderMaterial
var detail := 1.0         # 0..1 how many trees (graphics setting)


func setup(th: String) -> void:
	theme = th
	noise.seed = hash(th) % 1000
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	for k in segments:
		segments[k].queue_free()
	segments.clear()
	material = _material()
	if river.get_parent() == null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(190, 74)
		plane.subdivide_width = 150
		plane.subdivide_depth = 58
		river.mesh = plane
		river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(river)
	river.material_override = Water.material(th, false, true)


func _material() -> ShaderMaterial:
	var look := Look.of(theme)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders3d/terrain.gdshader")
	for pair in [["top", "land_top"], ["side", "land_side"], ["deep", "land_side"]]:
		m.set_shader_parameter(pair[0] + "_a", Look.tex(look[pair[1]], "albedo"))
		m.set_shader_parameter(pair[0] + "_n", Look.tex(look[pair[1]], "normal"))
		m.set_shader_parameter(pair[0] + "_o", Look.tex(look[pair[1]], "orm"))
	m.set_shader_parameter("noise_tex", Look.noise())
	var tint: Color = look["land_tint"]
	m.set_shader_parameter("top_tint", Vector3(tint.r, tint.g, tint.b))
	var side: Color = look.get("side_tint", Color.WHITE)
	m.set_shader_parameter("side_tint", Vector3(side.r, side.g, side.b))
	m.set_shader_parameter("tex_scale", 0.16)
	m.set_shader_parameter("hills", true)
	m.set_shader_parameter("wet", look.get("wet", 0.0) * 0.6)
	m.set_shader_parameter("glow_low", 0.7 if theme == "castle" else 0.0)
	return m


## Height of the land at x, z (z is negative: further away).
func height(x: float, z: float) -> float:
	var d := -z
	var n := noise.get_noise_2d(x, z)
	var n2 := noise.get_noise_2d(x * 3.1 + 90.0, z * 3.1)
	# the river gorge right behind the path, then a bank
	var bank := smoothstep(5.5, 13.0, d + n2 * 3.0)
	var h := lerpf(-8.0, -3.6, bank)
	match theme:
		"sand":
			# long dunes with sharp crests
			var crest := 1.0 - absf(sin(x * 0.045 + z * 0.09 + n * 3.0))
			h += bank * (crest * crest * lerpf(1.5, 8.0, smoothstep(12.0, 70.0, d)) + n * 2.0 + smoothstep(20.0, 160.0, d) * 3.0)
		"snow":
			var peak := maxf(0.0, 1.0 - absf(noise.get_noise_2d(x * 0.55 + 300.0, z * 0.35) * 2.4))
			h += bank * (n * 4.0 + n2 * 1.2 + smoothstep(14.0, 55.0, d) * 2.0) + smoothstep(46.0, 130.0, d) * (peak * peak * 27.0 + 1.0)
		"storm":
			var crag := maxf(0.0, noise.get_noise_2d(x * 0.8, z * 0.8 + 70.0) + 0.1)
			h += bank * (n * 5.0 + n2 * 1.8 + smoothstep(14.0, 60.0, d) * 2.6) + smoothstep(34.0, 110.0, d) * crag * 34.0
		"castle":
			var crag := maxf(0.0, noise.get_noise_2d(x * 1.1 + 40.0, z * 1.1) + 0.05)
			h = lerpf(-8.0, -5.8, bank) + smoothstep(20.0, 34.0, d + n * 14.0) * (1.6 + crag * 20.0) + smoothstep(60.0, 140.0, d) * 3.0
		_:
			h += bank * (n * 4.5 + n2 * 1.1 + smoothstep(12.0, 60.0, d) * 2.8) + smoothstep(50.0, 150.0, d) * (5.0 + n * 15.0)
	return h


## Keep the segments around x alive.
func follow(x: float) -> void:
	river.position = Vector3(snappedf(x, 4.0), BASE_Y, -21.0 + 7.0)
	var here := floori(x / SEG)
	for i in range(here - 2, here + 3):
		if not segments.has(i):
			segments[i] = _segment(i)
	for i in segments.keys():
		if absi(i - here) > 3:
			segments[i].queue_free()
			segments.erase(i)


func _segment(i: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var x0 := i * SEG
	var n := 20
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for z: float in ROWS:
		for k in n + 1:
			var x := x0 + SEG * k / float(n)
			var y := height(x, z)
			verts.append(Vector3(x, y, z))
			var e := maxf(0.6, -z * 0.03)
			norms.append(Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized())
			cols.append(Color(0, 1, 0))
	for j in ROWS.size() - 1:
		for k in n:
			var p := j * (n + 1) + k
			var q := p + n + 1        # q is further back
			idx.append_array(PackedInt32Array([q, q + 1, p, q + 1, p + 1, p]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	root.add_child(mi)
	_dress(root, i, x0)
	return root


## Trees, rocks and landmarks. The same segment always gets the same ones.
func _dress(root: Node3D, i: int, x0: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([theme, i])
	var pal: Dictionary = Nature.palette(theme)
	var names: Array = []
	var xf: Array = []
	var bands := [["mid", 9.5, 17.0, 17, 0.75, 1.05], ["mid", 17.0, 34.0, 26, 0.85, 1.3], ["far", 26.0, 70.0, 34, 1.0, 1.6], ["far", 70.0, 135.0, 30, 1.5, 2.4]]
	for b in bands:
		var pool: Array = pal.get(b[0], []).filter(func(e): return _bare(e) not in SOLO)
		if pool.is_empty():
			continue
		for k in int(b[3] * lerpf(0.4, 1.0, detail)):
			var x := x0 + rng.randf() * SEG
			var z := -rng.randf_range(b[1], b[2])
			# leave glades: groves only where the noise says so
			if noise.get_noise_2d(x * 2.0, z * 2.0 + 500.0) < 0.02 and rng.randf() < 0.88:
				continue
			var y := height(x, z)
			if y < BASE_Y + 0.4:
				continue
			var s := rng.randf_range(b[4], b[5])
			names.append(_pick(pool, rng))
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.12), s)), Vector3(x, y - 0.12, z)))
	Nature.scatter(names, xf, root)
	_landmark(root, i, x0, rng)
	if theme == "castle":
		_hall(root, i, x0, rng)


## The plain name of a palette entry: ["oak_a:grass", 3] -> "oak_a".
static func _bare(e: Variant) -> String:
	return String(e[0] if e is Array else e).get_slice(":", 0)


static func _pick(pool: Array, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for p in pool:
		total += p[1] if p is Array else 1.0
	var r := rng.randf() * total
	for p in pool:
		r -= p[1] if p is Array else 1.0
		if r <= 0.0:
			return p[0] if p is Array else p
	return pool[0][0] if pool[0] is Array else pool[0]


## Big single things; _landmark() places these by hand.
const SOLO := ["windmill", "cottage", "castle_far", "mesa", "pyramid", "arch_rock", "floating_island", "cliff_a", "cliff_b"]

const LANDMARKS := {
	"grass": [["windmill", -30.0, 1.5], ["cottage", -24.0, 1.2], ["windmill", -48.0, 1.8], ["arch_rock", -40.0, 1.2]],
	"sand": [["pyramid", -85.0, 2.6], ["mesa", -70.0, 2.0], ["arch_rock", -36.0, 1.4], ["mesa", -105.0, 3.0]],
	"snow": [["cottage", -25.0, 1.2], ["cliff_a", -46.0, 1.8], ["cliff_b", -58.0, 2.2]],
	"storm": [["floating_island", -34.0, 1.3], ["floating_island", -58.0, 2.0], ["cliff_a", -40.0, 1.6], ["arch_rock", -44.0, 1.6]],
	"castle": [["castle_far", -120.0, 1.5], ["cliff_b", -50.0, 1.6], ["cliff_a", -60.0, 2.0]],
}


func _landmark(root: Node3D, i: int, x0: float, rng: RandomNumberGenerator) -> void:
	var pool: Array = LANDMARKS[theme]
	var pick: Array = pool[posmod(i, pool.size())]
	var n: Node3D = Nature.make(pick[0])
	if n == null:
		return
	var x := x0 + rng.randf_range(0.25, 0.75) * SEG
	var z: float = pick[1]
	var y := height(x, z) - 0.3
	if pick[0] == "floating_island":
		y = rng.randf_range(7.0, 12.0)
	n.position = Vector3(x, y, z)
	n.scale = Vector3.ONE * pick[2]
	if pick[0] not in ["castle_far"]:
		n.rotation.y = rng.randf_range(-0.6, 0.6)
	root.add_child(n)


const HALL_Z := -13.5
const HALL_Y := -5.9          # the walls stand in the lava lake
const HALL_SIZE := 1.6
const HALL_PLANS := [          # w = wall, g = stained glass, . = open to the night
	"wg.w", "g..g", "w.gw", ".gw.", "gw.g",
]

## King's Castle: stretches of the great hall behind the path, with openings where the moon, the
## crags and the far towers show.
func _hall(root: Node3D, i: int, x0: float, rng: RandomNumberGenerator) -> void:
	var names: Array = []
	var xf: Array = []
	var plan: String = HALL_PLANS[posmod(i * 3 + 1, HALL_PLANS.size())]
	var before: String = HALL_PLANS[posmod((i - 1) * 3 + 1, HALL_PLANS.size())][3]
	var size := Basis().scaled(Vector3(12.0 / 8.0, HALL_SIZE, 1.5))
	for k in 4:
		var x := x0 + k * 12.0
		var here := plan[k]
		if here != ".":
			names.append("wall_window:castle" if here == "g" else "wall_panel:castle")
			xf.append(Transform3D(size, Vector3(x + 6.0, HALL_Y, HALL_Z)))
		if here != "." or before != ".":
			names.append("pillar:castle")
			xf.append(Transform3D(Basis().scaled(Vector3(1.25, HALL_SIZE * 1.05, 1.25)), Vector3(x, HALL_Y, HALL_Z + 1.2)))
			if here == "." or before == ".":           # a watcher where the wall ends
				names.append("gargoyle:castle")
				xf.append(Transform3D(Basis().scaled(Vector3.ONE * 1.3), Vector3(x, HALL_Y + 16.7, HALL_Z + 1.2)))
		if here == "w":
			var flag := Nature.make("banner:castle")
			flag.position = Vector3(x + 6.0, 0.9, HALL_Z + 1.35)
			flag.scale = Vector3.ONE * 1.25
			root.add_child(flag)
		elif here == "g":
			# coloured light falls out of the window
			var glow := OmniLight3D.new()
			glow.light_color = Color(1.0, 0.55, 0.3) if rng.randf() < 0.6 else Color(0.75, 0.45, 1.0)
			glow.light_energy = 3.0
			glow.visible = not preload("res://world3d/lite.gd").on
			glow.omni_range = 9.0
			glow.light_volumetric_fog_energy = 0.0
			glow.position = Vector3(x + 6.0, 3.0, HALL_Z + 3.0)
			glow.distance_fade_enabled = true
			glow.distance_fade_begin = 40.0
			root.add_child(glow)
		before = here
	Nature.scatter(names, xf, root, false)
