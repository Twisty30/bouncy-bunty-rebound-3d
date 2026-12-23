extends Node3D
## One playing 3D effect: a handful of layers (smoke, sparks, rings, flames...) on a shared clock.
## Everything a layer does follows from its age, so slow motion, speed changes and rewinding all work.
## The recipes are in fx_book.gd, the looks in shaders3d/fx_*.gdshader, the shapes in fx_meshes.gd.

const Lite := preload("res://world3d/lite.gd")

signal finished

const Meshes := preload("res://fx3d/fx_meshes.gd")
const TEX := "res://textures3d/fx/"
const MAX_LIGHTS := 6

## Which textures each shader wants (shader parameter: file).
const WANTS := {
	"puffs": {"puff_a": "puff_a", "puff_b": "puff_b"},
	"bits": {"flake_tex": "flake"},
	"chunks": {"noise_tex": "noise"},
	"flare": {"noise_tex": "noise"},
	"ring": {"noise_tex": "noise"},
	"beam": {"noise_tex": "noise"},
	"flame": {"noise_tex": "noise"},
	"slash": {"noise_tex": "noise"},
	"rune": {"rune_tex": "rune", "noise_tex": "noise"},
	"crack": {"round_tex": "crack_round", "long_tex": "crack_long", "noise_tex": "noise"},
	"spike": {"noise_tex": "noise"},
	"bolt": {},
	"orb": {"noise_tex": "noise"},
	"solid": {},
	"saw": {"noise_tex": "noise"},
	"critter": {"noise_tex": "noise"},
	"wisp": {"noise_tex": "noise"},
	"splash": {"noise_tex": "noise"},
	"ripple": {},
	"trail": {"noise_tex": "noise"},
}

static var _materials := {}
static var lights_alive := 0

var t := 0.0
var speed := 1.0
var life := 0.0          # 0 = loops until freed
var alpha := 1.0
var tint := Color.WHITE
var gain := 1.0          # 0..1, how far a loop is switched on
var layers: Array = []   # [node, first moment, life (0 = loops)]
var cycles := {}         # looping swarms: node -> seconds one piece lives
var ticks: Array[Callable] = []   # extra movement: func(node, t, delta)
var body := Node3D.new() # holds the layers; mirrored by flip, so the root's own rotation stays honest
var lamp: OmniLight3D = null
var lamp_plan := []      # [energy, first moment, life]
var _want_gain := 1.0
var _fade := 1.0
var _fade_speed := 0.0
var _dirty := true


static func material(shader: String) -> ShaderMaterial:
	if not _materials.has(shader):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders3d/fx_%s.gdshader" % shader)
		var wants: Dictionary = WANTS[shader]
		for key in wants:
			m.set_shader_parameter(key, load(TEX + wants[key] + ".png"))
		# the picture-bending ripple goes under everything else that is see-through
		m.render_priority = -8 if shader == "ripple" else -2 if shader in ["crack", "rune"] else 0
		_materials[shader] = m
	return _materials[shader]


func _init() -> void:
	add_child(body)


func _ready() -> void:
	advance(0.0)


func _process(delta: float) -> void:
	advance(delta * speed)


func advance(delta: float) -> void:
	t += delta
	if gain != _want_gain:
		gain = move_toward(gain, _want_gain, delta / 0.14)
		_dirty = true
	if _fade_speed > 0.0:
		_fade -= delta / maxf(speed, 0.01) * _fade_speed
		_dirty = true
		if _fade <= 0.0:
			queue_free()
			return
	if life > 0.0 and t >= life:
		finished.emit()
		queue_free()
		return
	for tick in ticks:
		tick.call(self, t, delta)
	for entry in layers:
		var node: GeometryInstance3D = entry[0]
		var age: float = t - entry[1]
		var last: float = entry[2]
		var seen := age >= 0.0 and (last <= 0.0 or age < last) and (last > 0.0 or gain > 0.001)
		if node.visible != seen:
			node.visible = seen
		if seen:
			Lite.give(node, &"clock", Vector4(age, cycles.get(node, last),
				gain if last <= 0.0 else 1.0, entry[3]))
	if _dirty:
		_dirty = false
		var c := Vector4(tint.r, tint.g, tint.b, alpha * _fade)
		for entry in layers:
			Lite.give(entry[0], &"tint", c)
	if lamp != null:
		var k: float = (t - lamp_plan[1]) / lamp_plan[2]
		if k >= 1.0:
			_drop_lamp()
		else:
			lamp.light_energy = lamp_plan[0] * alpha * _fade * (0.0 if k < 0.0 else pow(1.0 - k, 2.2))


# ------------------------------------------------------------------ what the game calls

## Loops: switch on or off smoothly (flame jets, electric arcs, saws).
func set_active(on: bool) -> void:
	_want_gain = 1.0 if on else 0.0


func is_active() -> bool:
	return _want_gain > 0.5


func set_tint(c: Color) -> void:
	tint = c
	_dirty = true


func set_alpha(a: float) -> void:
	alpha = a
	_dirty = true


func set_speed(s: float) -> void:
	speed = s


## Fade out, then free.
func stop(time := 0.25) -> void:
	if time <= 0.0:
		queue_free()
	elif _fade_speed <= 0.0:
		_fade_speed = 1.0 / time


# ------------------------------------------------------------------ building layers

## Add a mesh drawn with one of the effect shaders. o: at (Vector3), turn (Vector3, radians), size
## (float or Vector3), from (seconds), life (seconds, 0 = loop), order (drawn later when higher),
## reach (how far from its middle it may draw), seed. Everything else in p goes to the shader.
func layer(shader: String, mesh: String, o: Dictionary, p: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Meshes.get_mesh(mesh)
	m.material_override = material(shader)
	m.position = o.get("at", Vector3.ZERO)
	m.rotation = o.get("turn", Vector3.ZERO)
	var s: Variant = o.get("size", 1.0)
	m.scale = s if s is Vector3 else Vector3.ONE * float(s)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if o.get("shadow", false) \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.sorting_offset = o.get("order", 0.0)
	m.sorting_use_aabb_center = false
	var reach: float = o.get("reach", 4.0)
	m.custom_aabb = AABB(-Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
	m.visible = false
	for key in p:
		Lite.give(m, key, _raw(p[key]))
	body.add_child(m)
	var last: float = o.get("life", 0.0)
	layers.append([m, o.get("from", 0.0), last, o.get("seed", randf())])
	if last > 0.0:
		life = maxf(life, o.get("from", 0.0) + last)
	_dirty = true
	return m


## Colours are written the way people read them (sRGB); the shaders want plain light values.
static func _raw(value: Variant) -> Variant:
	if value is Color:
		var c: Color = value.srgb_to_linear()
		return Vector4(c.r, c.g, c.b, value.a)
	return value


## Lit smoke, dust or fire balls.
func puffs(o: Dictionary, p: Dictionary) -> MeshInstance3D:
	return layer("puffs", "swarm", o, p)


## Glowing sparks, twinkles, motes, snowflakes.
func bits(o: Dictionary, p: Dictionary) -> MeshInstance3D:
	return layer("bits", "swarm", o, p)


## Solid tumbling pieces. what: rocks, shards, drops, papers.
func chunks(what: String, o: Dictionary, p: Dictionary) -> MeshInstance3D:
	return layer("chunks", what, o, p)


## A glowing picture facing the camera (flash, star, halo, rays, glint).
func flare(o: Dictionary, p: Dictionary) -> MeshInstance3D:
	return layer("flare", "quad", o, p)


## A shock ring lying on the floor (or standing up with flat = false).
func ring(o: Dictionary, p: Dictionary, flat := true) -> MeshInstance3D:
	return layer("ring", "floor" if flat else "wall", o, p)


## Bend the picture behind the effect in an expanding ring.
func ripple(at: Vector3, radius: float, strength: float, from: float, time: float) -> MeshInstance3D:
	return layer("ripple", "quad", {"at": at, "from": from, "life": time, "order": -3.0, "reach": radius},
		{"wave": Vector4(radius, strength, 0.24, 0)})


## A short flash of real light. At most MAX_LIGHTS exist at any time in the whole game.
func light(color: Color, energy: float, radius: float, at := Vector3(0, 0.6, 1.0), from := 0.0, time := 0.3) -> void:
	if lights_alive >= MAX_LIGHTS or lamp != null:
		return
	lights_alive += 1
	lamp = OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = 0.0
	lamp.visible = not preload("res://world3d/lite.gd").on
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.2
	lamp.shadow_enabled = false
	lamp.light_specular = 0.4
	lamp.position = at
	lamp_plan = [energy, from, time]
	body.add_child(lamp)


func _drop_lamp() -> void:
	if lamp != null:
		lamp.queue_free()
		lamp = null
		lights_alive -= 1


func _exit_tree() -> void:
	_drop_lamp()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and lamp != null:
		lights_alive -= 1      # freed without ever being in the tree
		lamp = null
