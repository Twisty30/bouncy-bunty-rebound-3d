extends RefCounted
## Trees, flowers, rocks, faraway landmarks and castle walls of the five worlds.
## Ask for a thing by name, "oak_a", or dressed for a world, "oak_a:storm" (themes of levels.gd).
##   mesh(name)     the mesh with its materials, ready for a MultiMesh
##   make(name)     a node; the windmill turns and the banner sways
##   scatter(...)   plants many things at once, cheaply
##   palette(theme) what grows where in a world
##   grass(transforms, parent, theme)   covers the ground with little tufts (grass_mesh)

const LIB := "res://models/nature.glb"
const TEX := "res://textures3d/nature/"
const GROUND := "res://textures3d/terrain/"
const Lite := preload("res://world3d/lite.gd")
const FOLIAGE := preload("res://shaders3d/foliage.gdshader")
const ICE := preload("res://shaders3d/ice_crystal.gdshader")
const BANNER := preload("res://shaders3d/banner.gdshader")
const EMBER := preload("res://shaders3d/ember.gdshader")
const BLADES := preload("res://shaders3d/grass_blades.gdshader")
const SOLID := preload("res://shaders3d/nature_solid.gdshader")

## The mood of each world: leaf colours, what stones are made of, what lies on top of them.
const LOOK := {
	"grass": {"leaf": [Color(1.0, 1.0, 1.0), Color(1.08, 1.0, 0.72)], "sat": 1.05, "bright": 1.0, "snow": 0.0,
		"stone": "rock", "stone_tint": Color(1, 0.98, 0.95), "top": "grass", "top_amount": 0.42, "wet": 0.0,
		"wind": Vector2(0.9, 0.25), "sway": 0.20, "speed": 1.0},
	"sand": {"leaf": [Color(1.05, 0.95, 0.72), Color(1.12, 0.9, 0.6)], "sat": 0.85, "bright": 1.0, "snow": 0.0,
		"stone": "sandstone", "stone_tint": Color(1, 1, 1), "top": "sand", "top_amount": 0.45, "wet": 0.0,
		"wind": Vector2(-0.95, 0.2), "sway": 0.26, "speed": 1.15},
	"snow": {"leaf": [Color(0.72, 0.84, 0.90), Color(0.88, 0.92, 0.90)], "sat": 0.5, "bright": 0.95, "snow": 0.55,
		"stone": "rock", "stone_tint": Color(0.80, 0.88, 1.0), "top": "snow", "top_amount": 0.78, "wet": 0.0,
		"wind": Vector2(-0.6, 0.2), "sway": 0.12, "speed": 0.8},
	"storm": {"leaf": [Color(0.52, 0.80, 0.80), Color(0.66, 0.86, 0.66)], "sat": 0.85, "bright": 0.85, "snow": 0.0,
		"stone": "mossrock", "stone_tint": Color(1, 1, 1), "top": "", "top_amount": 0.0, "wet": 0.75,
		"wind": Vector2(-1.3, 0.35), "sway": 0.42, "speed": 1.7},
	"castle": {"leaf": [Color(0.62, 0.52, 0.80), Color(0.82, 0.55, 0.66)], "sat": 0.55, "bright": 0.7, "snow": 0.0,
		"stone": "rock", "stone_tint": Color(0.62, 0.54, 0.74), "top": "", "top_amount": 0.0, "wet": 0.25,
		"wind": Vector2(0.6, 0.2), "sway": 0.12, "speed": 0.8},
}

## Things that belong to one world wear its look unless told otherwise.
const HOME := {
	"palm": "sand", "cactus_a": "sand", "cactus_b": "sand", "skull": "sand", "mesa": "sand", "pyramid": "sand", "arch_rock": "sand",
	"pine_snow_a": "snow", "pine_snow_b": "snow", "snowman": "snow", "ice_crystal_a": "snow", "ice_crystal_b": "snow",
	"dead_tree_a": "storm", "dead_tree_b": "castle", "floating_island": "storm",
	"castle_far": "castle", "wall_panel": "castle", "wall_window": "castle", "pillar": "castle", "banner": "castle",
	"chain": "castle", "brazier": "castle", "gargoyle": "castle",
}

static var _raw := {}          # name -> mesh as it came from Blender
static var _spots := {}        # name -> where Blender put it (only the windmill sails are not at zero)
static var _meshes := {}       # "name:theme" -> dressed mesh
static var _materials := {}    # "material:theme" -> material


## The mesh of a thing, with final materials on every surface.
static func mesh(name: String) -> Mesh:
	var id := name if ":" in name else name + ":" + String(HOME.get(name, "grass"))
	if _meshes.has(id):
		return _meshes[id]
	var bits := id.split(":")
	var raw := _library()
	if not raw.has(bits[0]):
		push_error("nature.gd knows no '%s'" % bits[0])
		return null
	var src: Mesh = raw[bits[0]]
	var out: Mesh = src.duplicate()
	for i in out.get_surface_count():
		out.surface_set_material(i, material(src.surface_get_material(i).resource_name, bits[1]))
	_meshes[id] = out
	return out


static func names() -> Array:
	return _library().keys()


static func _library() -> Dictionary:
	if _raw.is_empty():
		var root: Node = (load(LIB) as PackedScene).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			_raw[String(n.name)] = (n as MeshInstance3D).mesh
			_spots[String(n.name)] = (n as MeshInstance3D).position
		root.free()
	return _raw


static func _tex(path: String) -> Texture2D:
	return load(path + ".png")


## A material by the name it has in Blender, in the look of a world.
static func material(kind: String, theme := "grass") -> Material:
	var id := kind + ":" + theme
	if not _materials.has(id):
		_materials[id] = _make_material(kind, LOOK[theme])
	return _materials[id]


static func _make_material(kind: String, look: Dictionary) -> Material:
	match kind:
		"leaf", "needle", "plant":
			return _foliage(kind, look)
		"banner":
			var cloth := ShaderMaterial.new()
			cloth.shader = BANNER
			cloth.set_shader_parameter("albedo_tex", _tex(TEX + "banner"))
			cloth.set_shader_parameter("normal_tex", _tex(TEX + "banner_n"))
			return cloth
		"ember":
			var coal := ShaderMaterial.new()
			coal.shader = EMBER
			coal.set_shader_parameter("noise_tex", _tex(GROUND + "noise_rgba"))
			return coal
		"window", "glass":
			var lit := StandardMaterial3D.new()
			lit.roughness = 0.2
			lit.emission_enabled = true
			if kind == "glass":
				lit.albedo_texture = _tex(TEX + "glass")
				lit.emission_texture = lit.albedo_texture
				lit.emission_energy_multiplier = 1.5
				lit.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				lit.emission = Color(1, 1, 1)
				lit.normal_enabled = true
				lit.normal_texture = _tex(TEX + "glass_n")
				lit.normal_scale = 0.6
			else:
				lit.albedo_color = Color(0.5, 0.3, 0.12)
				lit.emission = Color(1.0, 0.62, 0.24)
				lit.emission_energy_multiplier = 2.2
			return Lite.solid(lit)
		"ice":
			var ice := ShaderMaterial.new()
			ice.shader = ICE
			ice.set_shader_parameter("noise_tex", _tex(GROUND + "noise_rgba"))
			ice.set_shader_parameter("normal_tex", _tex(GROUND + "ice_normal"))
			return ice
	return _solid(kind, look)


static func _foliage(kind: String, look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE
	var file: String = {"leaf": "leaves", "needle": "needles", "plant": "plants"}[kind]
	var leaf: Array = look["leaf"]
	m.set_shader_parameter("albedo_tex", _tex(TEX + file))
	m.set_shader_parameter("normal_tex", _tex(TEX + file + "_n"))
	m.set_shader_parameter("tint", leaf[0])
	m.set_shader_parameter("tint_b", leaf[1])
	m.set_shader_parameter("saturation", look["sat"])
	m.set_shader_parameter("brightness", 1.18 * float(look["bright"]))
	m.set_shader_parameter("snow", look["snow"])
	m.set_shader_parameter("wind", look["wind"])
	m.set_shader_parameter("sway", look["sway"])
	m.set_shader_parameter("speed", look["speed"])
	match kind:
		"needle":
			m.set_shader_parameter("edge_fade", 0.6)
			m.set_shader_parameter("translucency", 0.3)
			m.set_shader_parameter("snow", minf(float(look["snow"]), 0.35))
			m.set_shader_parameter("flutter", 0.02)
		"plant":
			m.set_shader_parameter("edge_fade", 0.0)
			m.set_shader_parameter("flutter", 0.02)
			m.set_shader_parameter("snow", 0.0)
	return m


static func _solid(kind: String, look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOLID
	m.set_shader_parameter("wind", look["wind"])
	m.set_shader_parameter("sway", look["sway"])
	m.set_shader_parameter("speed", look["speed"])
	m.set_shader_parameter("wetness", look["wet"])
	var top := ""
	match kind:
		"stone":
			_maps(m, GROUND + String(look["stone"]), true)
			m.set_shader_parameter("tint", look["stone_tint"])
			top = look["top"]
		"stone_far":                                          # landmarks: the same rock, drawn bigger
			_maps(m, GROUND + String(look["stone"]), true, 7.0)
			m.set_shader_parameter("tint", look["stone_tint"])
			m.set_shader_parameter("top_tile", 5.0)
			top = look["top"]
		"sandstone_far":
			_maps(m, GROUND + "sandstone", true, 9.0)
			m.set_shader_parameter("top_tile", 6.0)
			top = "sand"
		"snow", "brick", "slab":
			_maps(m, GROUND + kind, true, {"snow": 1.6, "brick": 4.0, "slab": 3.2}[kind])
		"brick_far":
			_maps(m, GROUND + "brick", true, 5.0)
		"carved":
			_maps(m, TEX + "carved", false, 2.6)
			m.set_shader_parameter("from_world", true)
		"turf":
			_maps(m, GROUND + "grass", true, 3.5)
			m.set_shader_parameter("tint", (look["leaf"] as Array)[0])
			m.set_shader_parameter("wetness", 0.25 * float(look["wet"]))
		"plaster":
			_maps(m, GROUND + "snow", true, 2.4)
			m.set_shader_parameter("tint", Color(0.98, 0.93, 0.84))
			m.set_shader_parameter("rough_mul", 1.25)
		"gold":
			_maps(m, TEX + "skin", false)
			m.set_shader_parameter("tint", Color(1.0, 0.74, 0.28))
			m.set_shader_parameter("metal", 0.65)
			m.set_shader_parameter("rough_mul", 0.5)
		"paint", "gloss", "cactus", "bone":
			_maps(m, TEX + "skin", false)
			m.set_shader_parameter("rough_mul", {"paint": 1.0, "gloss": 0.5, "cactus": 0.85, "bone": 1.15}[kind])
		"iron":
			_maps(m, TEX + "skin", false, 2.0)
			m.set_shader_parameter("tint", Color(0.20, 0.19, 0.22))
			m.set_shader_parameter("metal", 0.85)
			m.set_shader_parameter("rough_mul", 0.75)
			m.set_shader_parameter("normal_depth", 1.8)
		_:                                                    # bark, wood, cloth, roof, rings
			_maps(m, TEX + kind, false)
			if kind == "bark_oak":
				top = look["top"]
	if top != "":
		m.set_shader_parameter("top_albedo", _tex(GROUND + top + "_albedo"))
		m.set_shader_parameter("top_normal", _tex(GROUND + top + "_normal"))
		m.set_shader_parameter("top_amount", maxf(float(look["top_amount"]), 0.4))
	return m


static func _maps(m: ShaderMaterial, path: String, terrain: bool, tile := 0.0) -> void:
	m.set_shader_parameter("albedo_tex", _tex(path + ("_albedo" if terrain else "")))
	m.set_shader_parameter("normal_tex", _tex(path + ("_normal" if terrain else "_n")))
	m.set_shader_parameter("from_world", terrain)
	m.set_shader_parameter("has_orm", terrain)
	if terrain:
		m.set_shader_parameter("orm_tex", _tex(path + "_orm"))
	m.set_shader_parameter("tile", tile if tile > 0.0 else (3.0 if terrain else 1.0))


## One thing as a node. The windmill gets its sails and turns, everything else is a single mesh.
static func make(name: String) -> Node3D:
	var n := MeshInstance3D.new()
	n.name = name.replace(":", "_")
	n.mesh = mesh(name)
	if name.get_slice(":", 0) == "windmill":
		var sails := MeshInstance3D.new()
		sails.name = "Sails"
		sails.mesh = mesh(name.replace("windmill", "windmill_sails"))
		sails.position = _spots["windmill_sails"]
		n.add_child(sails)
		n.tree_entered.connect(func() -> void:
			var turn := sails.create_tween().set_loops()
			turn.tween_property(sails, "rotation:z", -TAU, 14.0).from(0.0))
	return n


# ------------------------------------------------------------------ planting

const SLICE := 24.0            # things are drawn in slices of the level, so whatever is off screen costs nothing

## Plants many things: transforms[i] is where kinds[i] stands. Shadows are the dear part, so
## whatever is lost in the distance (or small and well behind the path) throws none.
static func scatter(kinds: Array, transforms: Array, parent: Node3D, cast_shadow := true) -> void:
	var groups := {}
	for i in kinds.size():
		var t: Transform3D = transforms[i]
		var key := "%s|%d|%d" % [kinds[i], floori(t.origin.x / SLICE), floori(t.origin.z / SLICE)]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(t)
	for key: String in groups:
		var name := key.get_slice("|", 0)
		var m := mesh(name)
		if m == null:
			continue
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var n := MultiMeshInstance3D.new()
		n.name = name.replace(":", "_")
		n.multimesh = mm
		var size := m.get_aabb().size.length()
		n.extra_cull_margin = 0.6
		n.visibility_range_end = 70.0 if size < 1.6 else 120.0 if size < 4.0 else 0.0
		n.visibility_range_end_margin = 4.0 if size < 4.0 else 0.0
		var back := int(key.get_slice("|", 2)) * SLICE + SLICE          # front edge of this slice
		var shade := cast_shadow and back > (-20.0 if size < 1.6 else -44.0)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(n)


## What grows where. Every list holds [name, weight] pairs:
##   near  on the path itself, like THEMES.decor      mid   bushes and trees 4 to 15 behind it
##   far   trees and landmarks                        front small things in front of the path
static func palette(theme: String) -> Dictionary:
	var out := {}
	for band: String in PALETTE[theme]:
		var list := []
		for entry: Array in PALETTE[theme][band]:
			list.append([entry[0] + ":" + theme, entry[1]])
		out[band] = list
	return out


## A random name from one of the palette lists, respecting the weights.
static func pick(list: Array, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for e: Array in list:
		total += float(e[1])
	var roll := rng.randf() * total
	for e: Array in list:
		roll -= float(e[1])
		if roll <= 0.0:
			return e[0]
	return list[-1][0] if not list.is_empty() else ""


const PALETTE := {
	"grass": {
		"near": [["sprout_a", 4], ["sprout_b", 4], ["flower_a", 4], ["flower_b", 3], ["flower_c", 3], ["mushroom_small", 2], ["fern", 2], ["clump_grass", 3], ["rock_b", 1.5]],
		"mid": [["oak_c", 3], ["oak_a", 3], ["birch", 2.5], ["bush_a", 4], ["bush_b", 4], ["bush_flower", 3], ["fern", 3], ["boulder_a", 1], ["fence", 0.7], ["log", 0.8]],
		"far": [["oak_a", 5], ["oak_b", 5], ["oak_c", 3], ["birch", 3], ["pine_a", 1.5], ["bush_a", 3], ["windmill", 0.15], ["cottage", 0.2], ["cliff_a", 0.2]],
		"front": [["clump_grass", 4], ["flower_a", 3], ["flower_b", 2], ["flower_c", 2], ["fern", 2], ["rock_a", 1]]},
	"sand": {
		"near": [["cactus_b", 4], ["cactus_a", 3], ["clump_grass", 3], ["rock_b", 2], ["rock_a", 1.5], ["skull", 0.7]],
		"mid": [["cactus_a", 5], ["cactus_b", 3], ["palm", 2.5], ["boulder_a", 2], ["boulder_b", 2], ["rock_c", 3], ["dead_tree_b", 0.6], ["skull", 0.6]],
		"far": [["palm", 3], ["cactus_a", 3], ["boulder_b", 3], ["arch_rock", 0.6], ["mesa", 0.6], ["pyramid", 0.4]],
		"front": [["clump_grass", 3], ["rock_b", 3], ["cactus_b", 2]]},
	"snow": {
		"near": [["snowman", 2], ["pine_snow_b", 1.5], ["ice_crystal_b", 2.5], ["rock_b", 2], ["rock_a", 1.5], ["clump_grass", 1]],
		"mid": [["pine_snow_a", 5], ["pine_snow_b", 5], ["ice_crystal_a", 1.5], ["boulder_a", 2], ["boulder_b", 1.5], ["log", 0.7], ["birch", 0.8], ["bush_b", 1]],
		"far": [["pine_snow_a", 8], ["pine_snow_b", 5], ["boulder_b", 1], ["cliff_a", 0.5], ["cliff_b", 0.5], ["cottage", 0.12]],
		"front": [["rock_b", 3], ["ice_crystal_b", 2], ["rock_c", 1.5]]},
	"storm": {
		"near": [["sprout_b", 3], ["sprout_a", 2], ["fern", 3], ["mushroom_small", 2], ["clump_grass", 4], ["reed", 2], ["rock_b", 2]],
		"mid": [["pine_a", 3], ["pine_b", 4], ["dead_tree_a", 3], ["dead_tree_b", 2], ["fern", 3], ["bush_b", 2], ["boulder_a", 2.5], ["boulder_b", 2.5], ["reed", 2]],
		"far": [["pine_a", 7], ["pine_b", 5], ["dead_tree_a", 2], ["cliff_a", 0.6], ["cliff_b", 0.6], ["floating_island", 0.25]],
		"front": [["clump_grass", 4], ["reed", 2], ["fern", 2], ["rock_a", 2]]},
	"castle": {
		"near": [["rock_b", 2], ["rock_a", 1], ["clump_grass", 0.8]],
		"mid": [["dead_tree_b", 4], ["dead_tree_a", 3], ["boulder_b", 2], ["rock_d", 2], ["bush_b", 1]],
		"far": [["dead_tree_a", 4], ["dead_tree_b", 4], ["pine_a", 2], ["cliff_b", 0.6], ["castle_far", 0.2]],
		"front": [["rock_a", 2], ["rock_c", 2]]},
}

# ------------------------------------------------------------------ grass

## Blade colours: root, tip, other tip, dry blades, share of dry ones, height.
const MEADOW := {
	"grass": [Color(0.07, 0.24, 0.05), Color(0.34, 0.66, 0.16), Color(0.55, 0.78, 0.22), Color(0.66, 0.72, 0.28), 0.03, 1.0],
	"sand": [Color(0.42, 0.28, 0.14), Color(0.80, 0.64, 0.34), Color(0.88, 0.76, 0.46), Color(0.62, 0.62, 0.30), 0.15, 0.9],
	"snow": [Color(0.22, 0.34, 0.34), Color(0.78, 0.88, 0.94), Color(0.92, 0.96, 1.0), Color(0.62, 0.66, 0.50), 0.12, 0.75],
	"storm": [Color(0.03, 0.12, 0.10), Color(0.16, 0.42, 0.32), Color(0.28, 0.50, 0.30), Color(0.44, 0.46, 0.30), 0.06, 1.2],
	"castle": [Color(0.10, 0.07, 0.13), Color(0.34, 0.27, 0.38), Color(0.42, 0.30, 0.34), Color(0.50, 0.42, 0.40), 0.2, 0.8],
}

static var _tufts := {}        # theme -> tuft mesh with its material


## One tuft: six curved blades, 0.25 to 0.4 tall, about 30 triangles. Wears the colours of a theme.
static func grass_mesh(theme := "grass") -> Mesh:
	if _tufts.has(theme):
		return _tufts[theme]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for b in 6:
		var a := TAU * b / 6.0 + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))
		var foot := out * rng.randf_range(0.01, 0.07)
		var tall := rng.randf_range(0.25, 0.40)
		var lean := rng.randf_range(0.06, 0.20)
		var wide := rng.randf_range(0.016, 0.024)
		var id := rng.randf()
		var first := count
		for k in 4:
			var t := k / 3.0
			var p := foot + out * lean * t * t + Vector3.UP * tall * t * (1.0 - 0.14 * t)
			var slope := (out * 2.0 * lean * t + Vector3.UP * tall).normalized()
			var face := side.cross(slope).normalized()
			if face.y < 0.0:
				face = -face
			var w := wide * (1.0 - t * t * 0.55) * (0.8 if k == 0 else 1.0)
			for s: float in ([-1.0, 1.0] if k < 3 else [0.0]):
				st.set_normal((face + side * s * 0.4).normalized())
				st.set_uv(Vector2(id, t))
				st.set_color(Color.WHITE)
				st.add_vertex(p + side * s * w)
				count += 1
		for k in 2:
			var i := first + k * 2
			for q: int in [i, i + 1, i + 2, i + 1, i + 3, i + 2]:
				st.add_index(q)
		for q: int in [first + 4, first + 5, first + 6]:
			st.add_index(q)
	var m := st.commit()
	m.surface_set_material(0, grass_material(theme))
	m.custom_aabb = AABB(Vector3(-0.7, -0.1, -0.7), Vector3(1.4, 0.9, 1.4))
	_tufts[theme] = m
	return m


static func grass_material(theme := "grass") -> ShaderMaterial:
	var id := "blades:" + theme
	if not _materials.has(id):
		var c: Array = MEADOW[theme]
		var look: Dictionary = LOOK[theme]
		var m := ShaderMaterial.new()
		m.shader = BLADES
		m.set_shader_parameter("root", c[0])
		m.set_shader_parameter("tip", c[1])
		m.set_shader_parameter("tip_b", c[2])
		m.set_shader_parameter("dry", c[3])
		m.set_shader_parameter("dry_share", c[4])
		m.set_shader_parameter("height", c[5])
		m.set_shader_parameter("wind", look["wind"])
		m.set_shader_parameter("sway", 0.75 * float(look["sway"]))
		m.set_shader_parameter("speed", look["speed"])
		_materials[id] = m
	return _materials[id]


## Plants tufts at all these places, in slices. colors may tint single tufts (or stay empty).
static func grass(transforms: Array, parent: Node3D, theme := "grass", colors := PackedColorArray()) -> void:
	var groups := {}
	for i in transforms.size():
		var o: Vector3 = (transforms[i] as Transform3D).origin
		var key := Vector2i(floori(o.x / SLICE), floori(o.z / SLICE))
		if not groups.has(key):
			groups[key] = PackedInt32Array()
		groups[key].append(i)
	for key: Vector2i in groups:
		var list: PackedInt32Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not colors.is_empty()
		mm.mesh = grass_mesh(theme)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, transforms[list[i]])
			if not colors.is_empty():
				mm.set_instance_color(i, colors[list[i]])
		var n := MultiMeshInstance3D.new()
		n.name = "Grass"
		n.multimesh = mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(n)


## Up to four spots (xyz, w = radius) where bears press the grass aside. Call it every frame.
static func push_grass(theme: String, spots: Array) -> void:
	var four := []
	for i in 4:
		four.append(spots[i] if i < spots.size() else Vector4.ZERO)
	grass_material(theme).set_shader_parameter("pushers", four)
