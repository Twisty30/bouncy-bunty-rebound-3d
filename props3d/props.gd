extends RefCounted
## The gameplay objects of the 3D game: coins, crates, platforms, the portal and so on.
## The shapes come from models/props.glb (built by blender/make_props.py), the materials are made
## here from shaders3d/prop_*.gdshader. Meshes and materials are made once and shared.
##
##     const Props := preload("res://props3d/props.gd")
##     add_child(Props.make("coin"))
##     add_child(Props.make("plank", {"k": 4}))
##     multimesh.mesh = Props.mesh("spikes")
##
## make(name, opts): opts "k" = width in tiles (mush_cap, plank, cloudplat, fader, faller),
## "kind" = power-up in a bubble (speed, jump, super, magnet, shield), "tint" = Color.
##
## Origins. Centre: coin gem heart star clock shard crystal bubble shield_bubble icon_* crate
## crumble door. Bottom centre: lever spring portal torch sign_post flag spikes mush_stem.
## Left end, top surface at y = 0, z centred on -0.1: mush_cap plank cloudplat fader faller lift.

const Lite := preload("res://world3d/lite.gd")

const GLB := "res://models/props.glb"
const TEX := "res://textures3d/props/"
const SHADERS := "res://shaders3d/prop_"
const LeverScript := preload("res://props3d/prop_lever.gd")
const SpringScript := preload("res://props3d/prop_spring.gd")
const FaderScript := preload("res://props3d/prop_fader.gd")
const FallerScript := preload("res://props3d/prop_faller.gd")
const MushScript := preload("res://props3d/prop_mush_cap.gd")
const LiftScript := preload("res://props3d/prop_lift.gd")
const ClockScript := preload("res://props3d/prop_clock.gd")
const PortalScript := preload("res://props3d/prop_portal.gd")
const BubbleScript := preload("res://props3d/prop_bubble.gd")
const ShieldScript := preload("res://props3d/prop_shield.gd")

const KINDS := ["speed", "jump", "super", "magnet", "shield"]
const BUBBLE_TINT := {"speed": Color(1.0, 0.72, 0.55), "jump": Color(0.86, 0.93, 1.0), "super": Color(0.66, 1.0, 0.74),
	"magnet": Color(1.0, 0.68, 0.76), "shield": Color(0.6, 0.84, 1.0)}
const WIDEST := {"mush_cap": 5, "plank": 8, "cloudplat": 8, "fader": 5, "faller": 5}

## Material name in the glb -> [shader, parameters].
const MATS := {
	"wood": ["wood", {}],
	"iron": ["metal", {"color": Color(0.30, 0.29, 0.32), "bare": Color(0.60, 0.59, 0.60), "metal": 0.95, "rough": 0.50, "wear": 0.55, "grime": 0.6}],
	"steel": ["metal", {"color": Color(0.86, 0.87, 0.89), "bare": Color(0.94, 0.94, 0.95), "rough": 0.26, "wear": 0.3, "grime": 0.3, "shine": 1.2}],
	"spring_steel": ["metal", {"color": Color(0.80, 0.82, 0.86), "rough": 0.20, "wear": 0.0, "grime": 0.45}],
	"spike": ["metal", {"color": Color(0.84, 0.86, 0.90), "bare": Color(0.95, 0.95, 0.96), "rough": 0.17, "wear": 0.3, "grime": 0.7, "shine": 2.0}],
	"brass": ["metal", {"color": Color(0.95, 0.62, 0.22), "bare": Color(1.0, 0.82, 0.45), "rough": 0.28, "wear": 0.5, "grime": 0.3, "shine": 1.2}],
	"blue_paint": ["metal", {"color": Color(0.08, 0.50, 0.86), "metal": 0.05, "rough": 0.34, "wear": 0.52, "grime": 0.45}],
	"hazard": ["metal", {"color": Color(1.0, 0.62, 0.05), "metal": 0.05, "rough": 0.45, "wear": 0.62, "grime": 0.6, "stripes": 1.0}],
	"coin": ["gold", {}],
	"gold": ["gold", {"glint": 0.25, "rough": 0.27}],
	"goldpaint": ["gold", {"glint": 0.5, "rough": 0.36, "bright": Color(1.0, 0.68, 0.12), "deep": Color(0.92, 0.42, 0.02)}],
	"star": ["gold", {"glint": 1.0, "rough": 0.20, "bright": Color(1.0, 0.77, 0.12), "deep": Color(1.0, 0.45, 0.02), "glow": 0.22, "metal": 0.7}],
	"heart": ["enamel", {"color": Color(0.86, 0.02, 0.05), "rim": Color(1.0, 0.10, 0.12), "glow": 0.20}],
	"red_enamel": ["enamel", {"color": Color(0.88, 0.09, 0.06), "rim": Color(1.0, 0.3, 0.15), "glow": 0.07, "wear": 0.5}],
	"blue_enamel": ["enamel", {"color": Color(0.07, 0.36, 0.92), "rim": Color(0.3, 0.7, 1.0), "glow": 0.10}],
	"green_enamel": ["enamel", {"color": Color(0.10, 0.74, 0.22), "rim": Color(0.5, 1.0, 0.4), "glow": 0.10}],
	"white_enamel": ["enamel", {"color": Color(0.93, 0.92, 0.89), "rim": Color(1.0, 0.95, 0.9), "glow": 0.03}],
	"sign_paint": ["enamel", {"color": Color(0.96, 0.90, 0.76), "rim": Color(1, 1, 1), "glow": 0.02, "rough": 0.6, "gloss": 0.0, "wear": 0.0}],
	"red_fabric": ["enamel", {"color": Color(0.90, 0.13, 0.08), "rim": Color(1.0, 0.4, 0.25), "glow": 0.08, "rough": 0.55, "gloss": 0.25}],
	"rubber": ["enamel", {"color": Color(0.85, 0.16, 0.08), "rim": Color(1.0, 0.4, 0.2), "glow": 0.03, "rough": 0.45, "gloss": 0.2}],
	"feather": ["enamel", {"color": Color(0.80, 0.84, 0.92), "rim": Color(0.75, 0.88, 1.0), "glow": 0.05, "rough": 0.5, "gloss": 0.3}],
	"eye": ["enamel", {"color": Color(0.04, 0.025, 0.02), "rim": Color(0.3, 0.2, 0.1), "glow": 0.0, "rough": 0.08}],
	"dark": ["enamel", {"color": Color(0.05, 0.035, 0.035), "rim": Color(0, 0, 0), "glow": 0.0, "rough": 0.8, "gloss": 0.0}],
	"clock_ink": ["enamel", {"color": Color(0.03, 0.16, 0.07), "rim": Color(0, 0, 0), "glow": 0.0, "rough": 0.35}],
	"clock_face": ["glow", {"color": Color(0.42, 1.0, 0.55), "energy": 0.72}],
	"eye_glint": ["glow", {"color": Color(1, 1, 1), "energy": 1.2}],
	"lamp": ["glow", {"color": Color(1.0, 0.72, 0.25), "energy": 2.6}],
	"knob": ["glow", {"color": Color(0.06, 1.0, 0.20), "color_off": Color(1.0, 0.05, 0.03), "energy": 1.05}],
	"rune": ["glow", {"color": Color(0.16, 0.58, 1.0), "energy": 1.7, "mode": 2}],
	"coal": ["glow", {"color": Color(1.0, 0.24, 0.03), "energy": 5.0, "mode": 1}],
	"gem": ["gem", {}],
	"crystal": ["gem", {"color": Color(0.78, 0.52, 1.0), "absorb": Vector3(0.75, 1.9, 0.12), "ior": 1.5, "fire": 0.06, "film": 0.55,
		"heart_color": Color(0.72, 0.30, 1.0), "heart_glow": 0.55, "heart_size": 0.24, "bright": 0.9}],
	"sandstone": ["stone", {}],
	"orange_stone": ["stone", {"low": Color(0.88, 0.42, 0.20), "high": Color(1.0, 0.68, 0.38), "edge_color": Color(1.0, 0.72, 0.45)}],
	"portal_stone": ["stone", {"low": Color(0.50, 0.50, 0.62), "high": Color(0.82, 0.80, 0.88), "edge_color": Color(0.88, 0.86, 0.92), "grey": 0.8}],
	"mush_red": ["mushroom", {"kind": 0}],
	"mush_spot": ["mushroom", {"kind": 1, "color": Color(1.0, 0.97, 0.91), "color2": Color(0.93, 0.83, 0.70), "glow_color": Color(1.0, 0.85, 0.7), "gloss": 0.25, "glow": 0.04}],
	"mush_gill": ["mushroom", {"kind": 2, "color": Color(1.0, 0.88, 0.68), "color2": Color(0.86, 0.62, 0.42), "glow_color": Color(1.0, 0.66, 0.42), "gloss": 0.0, "glow": 0.42}],
	"mush_stem": ["mushroom", {"kind": 3, "color": Color(1.0, 0.90, 0.72), "color2": Color(0.86, 0.66, 0.46), "glow_color": Color(1.0, 0.7, 0.45), "gloss": 0.1, "glow": 0.13}],
	"cloud": ["cloud", {}],
	"energy": ["energy", {}],
	"swirl": ["portal", {}],
	"bubble": ["bubble", {}],
	"orb": ["bubble", {"color": Color(0.35, 1.0, 0.48), "rim_power": 1.5, "film_amount": 0.18, "wobble": 0.004}],
	"shield": ["bubble", {"color": Color(0.35, 0.72, 1.0), "hex_amount": 1.0, "wobble": 0.010, "rim_power": 2.6, "film_amount": 0.25}],
	"rope": ["rope", {}],
	"cloth": ["cloth", {}],
}
## Textures every shader of that name wants.
const SHADER_TEX := {
	"wood": {"col_tex": "wood_col", "nor_tex": "wood_n", "orm_tex": "wood_orm"},
	"stone": {"col_tex": "stone_col", "nor_tex": "stone_n", "orm_tex": "stone_orm"},
	"metal": {"nor_tex": "metal_n", "orm_tex": "metal_orm"},
	"gold": {"nor_tex": "metal_n", "orm_tex": "metal_orm"},
	"enamel": {"orm_tex": "metal_orm"},
	"mushroom": {"noise_tex": "noise", "orm_tex": "metal_orm"},
	"bubble": {"noise_tex": "noise"}, "portal": {"noise_tex": "noise"}, "energy": {"noise_tex": "noise"},
	"cloud": {"noise_tex": "noise"}, "glow": {"noise_tex": "noise"}, "cloth": {"noise_tex": "noise"},
}
## Pieces that should not throw a shadow.
const NO_SHADOW := ["bubble", "shield_bubble", "portal_swirl", "lever_knob"]

static var _lib := {}        # mesh name -> Mesh from the glb, with materials on its surfaces
static var _merged := {}     # result of mesh()
static var _mats := {}
static var _texs := {}
static var _centres := {}    # crumble_bit_* -> where the chunk sits in the block
static var _gain := 0.35


# ---------------------------------------------------------------- public

static func make(name: String, opts := {}) -> Node3D:
	var node := _build(name, opts)
	if node == null:
		push_error("props: there is no prop called " + name)
		return Node3D.new()
	node.name = name
	if opts.has("tint"):
		set_tint(node, opts["tint"])
	return node


## One mesh with its materials on its surfaces, for a MultiMesh. Wide things: "plank:4".
static func mesh(name: String) -> Mesh:
	if _merged.has(name):
		return _merged[name]
	var bits := name.split(":")
	var opts := {"k": int(bits[1])} if bits.size() > 1 else {}
	var node := make(bits[0], opts)
	var parts: Array = []
	_collect(node, Transform3D.IDENTITY, parts)
	var out: Mesh = null
	if parts.size() == 1 and parts[0][1] == Transform3D.IDENTITY:
		out = parts[0][0]
	else:
		out = _merge(parts)
	node.free()
	_merged[name] = out
	return out


## Colours a whole prop. Cheap: no materials are copied.
static func set_tint(node: Node, color: Color) -> void:
	_each(node, func(g: GeometryInstance3D) -> void: Lite.give(g, "prop_tint", color))


## 0 = normal, 1 = white hot.
static func set_flash(node: Node, amount: float) -> void:
	_each(node, func(g: GeometryInstance3D) -> void: Lite.give(g, "prop_flash", amount))


## Makes a prop see-through: 1 = solid, 0 = gone. (Faders have their own set_fade.)
static func set_alpha(node: Node, a: float) -> void:
	_each(node, func(g: GeometryInstance3D) -> void: g.transparency = 1.0 - clampf(a, 0.0, 1.0))


## How bright the made-up reflections on metal, gems and enamel are: 1 = daylight, about 0.45 for
## a dark castle or a storm. Call it when the theme changes.
static func set_light(level: float) -> void:
	_gain = 0.35 * level
	if Lite.on:
		Lite._give("gain", _gain)
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("studio_gain", _gain)


## A material by its name in the glb ("gold", "wood", "steel"...), to reuse on other things.
static func material(name: String) -> ShaderMaterial:
	if not _mats.has(name):
		var info: Array = MATS.get(name, ["enamel", {"color": Color(1, 0, 1)}])
		var m := ShaderMaterial.new()
		m.shader = load(SHADERS + info[0] + ".gdshader")
		m.resource_name = name
		var texs: Dictionary = SHADER_TEX.get(info[0], {})
		for k: String in texs:
			m.set_shader_parameter(k, _tex(texs[k]))
		for k: String in info[1]:
			m.set_shader_parameter(k, info[1][k])
		m.set_shader_parameter("studio_gain", _gain)
		_mats[name] = m
	return _mats[name]


# ---------------------------------------------------------------- putting them together

static func _build(name: String, opts: Dictionary) -> Node3D:
	_open()
	if WIDEST.has(name):
		return _wide(name, maxi(int(opts.get("k", 3)), 1))
	match name:
		"clock":
			var n := _with(ClockScript, ["clock"])
			n.hour = _part(n, "clock_hour", Vector3(0, 0, 0.056))
			n.minute = _part(n, "clock_minute", Vector3(0, 0, 0.070))
			var glass := _part(n, "bubble", Vector3.ZERO)
			glass.scale = Vector3.ONE * 0.86
			glass.material_override = material("orb")
			return n
		"crystal":
			return _crystal()
		"crate_bits":
			var n := Node3D.new()
			var spots := [Vector3(-0.42, 0.1, 0.42), Vector3(-0.2, 0.2, 0.42), Vector3(0.1, 0.3, 0.40), Vector3(0.05, 0.43, 0.40),
				Vector3(0.22, -0.12, 0.42), Vector3(0.42, -0.1, 0.40), Vector3(-0.05, -0.2, 0.40), Vector3(-0.1, -0.38, 0.1)]
			var turn := [90.0, 90.0, 80.0, 0.0, 95.0, 90.0, -45.0, 10.0]
			for i in 8:
				var p := _part(n, "crate_bit_%d" % i, spots[i])
				p.rotation_degrees.z = turn[i]
			return n
		"crumble_bits":
			var n := Node3D.new()
			for key: String in _lib:
				if key.begins_with("crumble_bit_"):
					_part(n, key, _centres.get(key, Vector3.ZERO))
			return n
		"lever":
			var n := _with(LeverScript, ["lever"])
			var arm := Node3D.new()
			arm.name = "arm"
			arm.position = Vector3(0, 0.31, 0)
			n.add_child(arm)
			_part(arm, "lever_arm", Vector3.ZERO)
			n.arm = arm
			n.knob = _part(arm, "lever_knob", Vector3.ZERO)
			n.snap(false)
			return n
		"spring":
			var n := _with(SpringScript, ["spring"])
			n.coil = _part(n, "spring_coil", Vector3.ZERO)
			n.coil.material_override = _coil_material()
			n.coil.custom_aabb = AABB(Vector3(-0.35, 0, -0.35), Vector3(0.7, 1.2, 0.7))
			n.cap = _part(n, "spring_cap", Vector3.ZERO)
			n.cap.name = "cap"
			n.set_stretch(0.0)
			return n
		"lift":
			var n := _with(LiftScript, ["lift"])
			n.prop = _part(n, "lift_prop", Vector3(1.5, -0.80, -0.1))
			n.gear_a = _part(n, "lift_gear_a", Vector3(1.33, -0.44, 0.44))
			n.gear_b = _part(n, "lift_gear_b", Vector3(1.655, -0.41, 0.44))
			return n
		"portal":
			var n := _with(PortalScript, ["portal"])
			n.swirl = _part(n, "portal_swirl", Vector3(0, 1.44, 0))
			for i in 6:
				n.stones.append(_part(n, "rune_stone_%d" % (i % 3), Vector3.ZERO))
			n.arrange(0.0)
			return n
		"torch":
			var n := _with(null, ["torch"])
			var flame := Marker3D.new()
			flame.name = "flame"
			flame.position = Vector3(0, 1.40, 0)
			n.add_child(flame)
			return n
		"flag":
			var n := _with(null, ["flag"])
			var cloth := _part(n, "flag_cloth", Vector3.ZERO)
			cloth.custom_aabb = AABB(Vector3(-0.1, 1.2, -0.4), Vector3(1.4, 0.9, 0.8))
			return n
		"bubble":
			var kind: String = opts.get("kind", "speed")
			var n := _with(BubbleScript, [])
			n.icon = _part(n, "icon_" + kind, Vector3.ZERO)
			n.skin = _part(n, "bubble", Vector3.ZERO)
			Lite.give(n.skin, "prop_tint", BUBBLE_TINT.get(kind, Color.WHITE))
			return n
		"shield_bubble":
			var n := _with(ShieldScript, [])
			n.skin = _part(n, "shield_bubble", Vector3.ZERO)
			return n
	if not _lib.has(name):
		return null
	return _with(null, [name])


## A platform or cap, any number of tiles wide.
static func _wide(name: String, k: int) -> Node3D:
	var have := mini(k, WIDEST[name])
	var node: Node3D
	match name:
		"fader": node = _with(FaderScript, [])
		"faller": node = _with(FallerScript, [])
		"mush_cap": node = _with(MushScript, [])
		_: node = _with(null, [])
	var art := _part(node, "%s_%d" % [name, have], Vector3.ZERO)
	if k > have:
		art.scale.x = float(k) / have        # wider than any level uses: just stretch it
	match name:
		"fader", "faller":
			node.art = art
		"mush_cap":
			node.setup(art, float(k))
	return node


## The whole Rebound Crystal: five shards that grow out of one point, with splinters around them.
static func _crystal() -> Node3D:
	var n := Node3D.new()
	var base := Vector3(0, -0.92, 0)
	var list := [[0.0, 0.0, 1.32, 1.0, 0.0], [-25.0, 0.06, 1.06, 0.96, 70.0], [25.0, 0.02, 1.08, 0.96, 200.0],
		[-52.0, 0.12, 0.78, 0.95, 130.0], [52.0, 0.10, 0.80, 0.95, 310.0],
		[-12.0, 0.30, 0.52, 0.9, 20.0], [15.0, 0.34, 0.60, 0.9, 260.0], [38.0, 0.30, 0.42, 0.9, 90.0], [-38.0, 0.28, 0.46, 0.9, 170.0]]
	for s: Array in list:
		var part := _part(n, "shard", Vector3.ZERO)
		var b := Basis(Vector3.FORWARD, deg_to_rad(s[0])) * Basis(Vector3.RIGHT, s[1] * 1.1)
		part.basis = b * Basis(Vector3.UP, deg_to_rad(s[4])).scaled(Vector3(s[3], 1.0, s[3]) * s[2])
		part.position = base + b * Vector3(0, 0.76 * s[2] - 0.10, 0) + Vector3(0, 0, s[1])
	return n


static func _with(code: Script, meshes: Array) -> Node3D:
	var node: Node3D
	if code == null and meshes.size() == 1:
		node = _part(null, meshes[0], Vector3.ZERO)
		return node
	node = Node3D.new()
	if code != null:
		node.set_script(code)
	for m: String in meshes:
		_part(node, m, Vector3.ZERO)
	return node


static func _part(parent: Node3D, mesh_name: String, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = _lib.get(mesh_name)
	mi.position = at
	if mesh_name in NO_SHADOW:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- meshes, materials, textures

static func _open() -> void:
	if not _lib.is_empty():
		return
	var root: Node = load(GLB).instantiate()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = n.mesh
		for i in m.get_surface_count():
			var old := m.surface_get_material(i)
			m.surface_set_material(i, material(old.resource_name if old != null else ""))
		_lib[String(n.name)] = m
		if String(n.name).begins_with("crumble_bit_"):
			_centres[String(n.name)] = n.position
	root.free()
	for pair: Array in [["gem", "gem"], ["shard", "crystal"]]:
		_give_planes(_lib[pair[0]], material(pair[1]))


## Tells the gem shader the facets of the stone it is drawn on.
static func _give_planes(m: Mesh, mat: ShaderMaterial) -> void:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out: Array[Vector4] = []
	for i in range(0, idx.size(), 3):
		var p := v[idx[i]]
		var n := (v[idx[i + 2]] - p).cross(v[idx[i + 1]] - p)
		if n.length() < 1e-6:
			continue
		n = n.normalized()
		var fresh := true
		for q in out:
			if n.dot(Vector3(q.x, q.y, q.z)) > 0.9995:
				fresh = false
				break
		if fresh:
			out.append(Vector4(n.x, n.y, n.z, n.dot(p)))
	mat.set_shader_parameter("plane_count", mini(out.size(), 44))
	out.resize(44)
	mat.set_shader_parameter("planes", out)


## The coil is stretched in its own shader, so the wire keeps its thickness.
static func _coil_material() -> ShaderMaterial:
	if not _mats.has("spring_coil"):
		var m: ShaderMaterial = material("spring_steel").duplicate()
		m.shader = load(SHADERS + "coil.gdshader")
		_mats["spring_coil"] = m
	return _mats["spring_coil"]


## Loads a texture and makes sure it has mipmaps, however it was imported.
static func _tex(name: String) -> Texture2D:
	if not _texs.has(name):
		var t: Texture2D = load(TEX + name + ".png")
		var img := t.get_image()
		if img != null and not img.has_mipmaps() and not img.is_compressed():
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
		_texs[name] = t
	return _texs[name]


static func _each(node: Node, fn: Callable) -> void:
	if node is GeometryInstance3D:
		fn.call(node)
	for c in node.get_children():
		_each(c, fn)


static func _collect(node: Node, xf: Transform3D, out: Array) -> void:
	var here := xf
	if node is Node3D:
		here = xf * node.transform
	if node is MeshInstance3D and node.mesh != null:
		out.append([node.mesh, here])
	for c in node.get_children():
		_collect(c, here, out)


static func _merge(parts: Array) -> ArrayMesh:
	var by_mat := {}
	for p: Array in parts:
		var m: Mesh = p[0]
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			if not by_mat.has(mat):
				var fresh := SurfaceTool.new()
				fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[mat] = fresh
			by_mat[mat].append_from(m, i, p[1])
	var out := ArrayMesh.new()
	for mat: Material in by_mat:
		var st: SurfaceTool = by_mat[mat]
		st.set_material(mat)
		st.commit(out)
	return out
