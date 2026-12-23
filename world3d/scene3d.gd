extends Node3D
## What every 3D scene of the game shares: sky and scenery, camera, screen finish, ground made
## from tiles, grass, and the 3D twins of Fx effects. Used by view.gd (levels), stage.gd (story
## scenes) and diorama.gd (menus).
##
## The game itself still runs in 2D pixels on the host node. `u` says how big a pixel is here
## and `origin` which pixel is the point (0, 0, 0).

const Look := preload("res://world3d/look.gd")
const Terrain := preload("res://world3d/terrain.gd")
const Water := preload("res://world3d/water.gd")
const EnvScript := preload("res://world3d/env.gd")
const CameraScript := preload("res://world3d/camera.gd")
const Lite := preload("res://world3d/lite.gd")
const PostScript := preload("res://world3d/post.gd")
const Nature := preload("res://props3d/nature.gd")
const Props := preload("res://props3d/props.gd")
const Fx3D := preload("res://fx3d/fx3d.gd")
const BearScript := preload("res://actors3d/bear3d.gd")
const FoeScript := preload("res://actors3d/foe3d.gd")

const NEAR := 26.0           # things further from the camera than this are switched off
## Effects that already have a 3D model made elsewhere.
const MODELLED := ["gem", "heart", "star", "orb", "shard", "ghost", "portal"]

var host: Node2D
var u := Look.U
var origin := Vector2(0, 432)
var env: Node3D
var rig: Node3D
var post: CanvasLayer
var twins: Array = []        # [2D effect sprite, 3D node, loops]
var torches: Array = []
var blades: Array = []       # grass materials that bend away from the bears
var used := {}               # tiles with something on them: no plants there
var bare_front := false      # keep the front edge free of plants
var t := 0.0


func begin(on: Node2D) -> void:
	host = on
	env = EnvScript.new()
	add_child(env)
	rig = CameraScript.new()
	add_child(rig)
	post = PostScript.new()
	add_child(post)
	Fx3D.warm_up(self)


func set_theme(th: String) -> void:
	env.set_theme(th)
	post.set_theme(th)
	Props.set_light({"storm": 0.5, "castle": 0.45}.get(th, 1.0))


## After changing the graphics setting.
## Get every material ready before anybody sees it (browsers and phones only).
func warm(extra: Array = []) -> void:
	Lite.warm(self, rig.cam, extra)


func apply_quality() -> void:
	env.apply_quality()
	rig.apply_quality()


func to3(px: Vector2, z: float = 0.0) -> Vector3:
	return Vector3((px.x - origin.x) * u, (origin.y - px.y) * u, z)


func _cell3(cell: Vector2i, z: float = 0.0) -> Vector3:
	return Vector3(cell.x + 0.5, 11.5 - cell.y, z)     # middle of a tile


# ---------------------------------------------------------------- the ground

## Build the 3D ground for these tiles and plant it. `solid` is the whole map.
func build_ground(cells: Array, solid: Dictionary, parent: Node3D = self) -> void:
	var groups := {}     # [theme, 16-tile block] -> cells, so off-screen blocks can be skipped
	for c: Vector2i in cells:
		groups.get_or_add([solid[c], floori(c.x / 16.0)], []).append(c)
	for g: Array in groups:
		var mesh: ArrayMesh = Terrain.new().build(groups[g], solid)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Terrain.material(g[0])
		parent.add_child(mi)
		_dress(groups[g], solid, g[0], parent)


## Grass, flowers, stones and torches on top of the ground.
func _dress(cells: Array, solid: Dictionary, theme: String, parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	var pal: Dictionary = Nature.palette(theme)
	var names: Array = []
	var xf: Array = []
	var tufts: Array = []
	var dense: float = Look.of(theme)["blades"]
	for c: Vector2i in cells:
		var above := c + Vector2i.UP
		if solid.has(above):
			continue
		rng.seed = hash(c * 7 + Vector2i(13, 5))
		var y := 12.0 - c.y
		var free: bool = not used.has(above)
		for i in int(30 * dense):
			var z := rng.randf_range(Look.Z_BACK + 0.05, Look.Z_FRONT - 0.12)
			var s := rng.randf_range(0.6, 1.0)
			if z < -0.9 or z > 0.95:
				s *= 1.35        # longer where nobody walks
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), Vector3(c.x + rng.randf(), y - 0.02, z)))
		if not free or c.y > 12:
			continue
		if theme == "castle":
			if posmod(c.x, 11) == 5 and c.y == 12 and not solid.has(above + Vector2i.UP):
				_torch(Vector3(c.x + 0.5, y, -1.45), parent)
			continue
		var near: Array = pal.get("near", [])
		var front: Array = pal.get("front", [])
		if rng.randf() < 0.34 and not near.is_empty():
			var s := rng.randf_range(0.75, 1.15)
			names.append(env.land._pick(near, rng))
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(c.x + rng.randf_range(0.2, 0.8), y - 0.03, rng.randf_range(-1.6, -1.0))))
		if rng.randf() < 0.24 and not front.is_empty() and not bare_front:
			var s := rng.randf_range(0.55, 0.85)
			names.append(env.land._pick(front, rng))
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(c.x + rng.randf_range(0.2, 0.8), y - 0.04, rng.randf_range(0.95, 1.15))))
	if not names.is_empty():
		Nature.scatter(names, xf, parent)
	if not tufts.is_empty():
		_grass(tufts, theme, parent)


func _grass(tufts: Array, theme: String, parent: Node3D) -> void:
	var q: int = Game.setting("gfx")
	var keep := int(tufts.size() * [0.25, 0.55, 1.0, 1.0][q])
	if keep <= 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Nature.grass_mesh(theme)
	mm.instance_count = keep
	for i in keep:
		mm.set_instance_transform(i, tufts[i * tufts.size() / keep])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Nature.grass_material(theme)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mi.material_override not in blades:
		blades.append(mi.material_override)
	parent.add_child(mi)


func _torch(at: Vector3, parent: Node3D) -> void:
	var n := Props.make("torch")
	n.position = at
	parent.add_child(n)
	var mark: Node3D = n.get_node_or_null("flame")
	var top := mark.position if mark != null else Vector3(0, 1.6, 0)
	var fire := Fx3D.make("torch", {})
	fire.position = top
	n.add_child(fire)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.light_energy = 3.2
	Lite.lamp(light)
	light.omni_range = 7.5
	light.omni_attenuation = 1.3
	light.position = top + Vector3(0, 0.35, 0.5)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26.0
	light.distance_fade_length = 10.0
	n.add_child(light)
	torches.append([light, randf() * 10.0])


# ---------------------------------------------------------------- helpers

func _put(node: Node3D, at: Vector3) -> Node3D:
	node.position = at
	add_child(node)
	return node


## Push the grass aside round these points and keep the torches flickering.
func _sway(points: Array) -> void:
	for l in torches:
		if is_instance_valid(l[0]):
			l[0].light_energy = 3.0 + sin(t * 11.0 + l[1]) * 0.35 + sin(t * 23.0 + l[1] * 2.0) * 0.3
	var push := PackedVector4Array()
	for at: Vector3 in points:
		push.append(Vector4(at.x, at.y, at.z, 0.75))
	while push.size() < 4:
		push.append(Vector4(0, -999, 0, 0.1))
	for m: ShaderMaterial in blades:
		m.set_shader_parameter("pushers", push)


# ---------------------------------------------------------------- effects

## Fx.play() inside a level lands here: `s` is the unseen 2D effect that keeps the timing.
func twin(s: Sprite2D, fx: String, opts: Dictionary) -> void:
	if fx in MODELLED or not Fx3D.has(fx):
		return
	var o := opts
	if u != Look.U:
		o = opts.duplicate()      # a stage where a pixel is smaller than in a level
		o["scale"] = float(opts.get("scale", 1.0)) * u / Look.U
	var n := Fx3D.make(fx, o)
	if n == null:
		return
	add_child(n)
	var entry := [s, n, s.loop]
	_place_twin(entry)
	if s.loop or s.follow != null:
		twins.append(entry)


func burst(px: Vector2, amount: int, color: Color, speed: float, dir: Vector2, spread: float, gravity: float, size: float, lifetime: float) -> void:
	if absf((px.x - origin.x) * u - rig.at.x) > NEAR:
		return
	var n := Fx3D.burst(amount, color, speed * u, Vector3(dir.x, -dir.y, 0.25).normalized(), spread, gravity * u, size * u * 1.15, lifetime)
	if n != null:
		_put(n, to3(px, 0.15))


func _place_twin(e: Array) -> void:
	var s: Sprite2D = e[0]
	var n: Node3D = e[1]
	var z := 0.35 if s.z_index >= 6 else (-0.3 if s.z_index < 2 else 0.1)
	n.position = to3(host.to_local(s.global_position), z)
	if e[2]:
		n.rotation.z = -s.global_rotation


func _update_twins(cam_x: float) -> void:
	for i in range(twins.size() - 1, -1, -1):
		var e: Array = twins[i]
		if not is_instance_valid(e[1]):
			twins.remove_at(i)
			continue
		if not is_instance_valid(e[0]) or e[0].is_queued_for_deletion():
			if e[2]:
				e[1].stop(0.2)
			twins.remove_at(i)
			continue
		var s: Sprite2D = e[0]
		_place_twin(e)
		if e[2]:
			# hidden loops (a fire jet that is off) switch themselves off instead of vanishing
			e[1].set_active(s.visible and s.speed > 0.0)
			e[1].visible = absf(e[1].position.x - cam_x) < NEAR


func _ghost(bear: Node3D, tint: Color) -> void:
	if not bear.has_method("snapshot"):
		return
	var g: Node3D = bear.snapshot(tint, 0.55)
	if g == null:
		return
	if g.get_parent() == null:
		add_child(g)
	g.global_transform = bear.global_transform
	var tw := g.create_tween()
	tw.tween_method(g.set_alpha, 0.5, 0.0, 0.24)
	tw.tween_callback(g.queue_free)


static var _blob: Texture2D


static func _blob_texture() -> Texture2D:
	if _blob == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0.02, 0.85))
		g.set_color(1, Color(0, 0, 0.02, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_blob = gt
	return _blob
