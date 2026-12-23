extends RefCounted
## The 3D version of Fx.play: every effect of the game, rebuilt from lit smoke, sparks, rings, flames,
## lightning and solid pieces. Same names and options as the 2D ones.
##   var e := Fx3D.make("boom", {"scale": 1.4, "speed": 1.6})
##   add_child(e); e.position = where      (the origin is the feet / hit point; 36 px = 1 unit)
## One-shots free themselves, loops run until freed. See fx_node.gd for set_active, set_tint, stop...

const FxNode := preload("res://fx3d/fx_node.gd")
const Book := preload("res://fx3d/fx_book.gd")
const Trail := preload("res://fx3d/fx_trail.gd")
const Meshes := preload("res://fx3d/fx_meshes.gd")


static func has(fx: String) -> bool:
	return Book.RECIPES.has(fx)


static func names() -> Array:
	return Book.RECIPES.keys()


## opts: scale (1), flip (mirror in x), rot (2D angle, + = clockwise), speed (1), alpha, tint, loop.
static func make(fx: String, opts := {}) -> Node3D:
	var n: Node3D = FxNode.new()
	n.name = fx
	n.speed = opts.get("speed", 1.0)
	n.alpha = opts.get("alpha", 1.0)
	n.tint = opts.get("tint", Color.WHITE)
	if Book.RECIPES.has(fx):
		(Book as GDScript).call(Book.RECIPES[fx], n, opts)
	else:
		push_warning("no 3D effect called " + fx)
		n.life = 0.01
	var k: float = opts.get("scale", 1.0)
	n.scale = Vector3.ONE * k
	if opts.get("flip", false) and not fx in ["pow", "levelup"]:      # words stay readable
		n.body.scale.x = -1.0
	n.rotation.z = -float(opts.get("rot", 0.0))
	return n


## A puff of dust, sparks or debris. Units and units per second. The colour picks the kind: pale and
## grey = soft lit dust, brown = tumbling crumbs, strong bright colours = glowing sparks.
static func burst(amount: int, color: Color, speed: float, dir: Vector3, spread_deg: float, gravity: float,
		size: float, lifetime: float) -> Node3D:
	var n: Node3D = FxNode.new()
	n.name = "burst"
	Book.burst(n, amount, color, speed, dir, spread_deg, gravity, size, lifetime)
	return n


## Ground ring plus a ripple in the air.
static func shockwave(radius: float, color: Color, time := 0.45) -> Node3D:
	var n: Node3D = FxNode.new()
	n.name = "shockwave"
	Book.shockwave(n, radius, color, time)
	return n


## A ribbon that follows its parent. set_active(on), set_tint(color).
static func speed_trail(color: Color, width := 0.6) -> Node3D:
	var n: Node3D = Trail.new()
	n.color = color
	n.width = width
	return n


## Compile every effect shader and build every mesh once, so nothing stutters later. Call it while a
## loading screen is up, with a node of the 3D world. Nothing is visible.
static func warm_up(parent: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "fx_warm_up"
	parent.add_child(holder)
	for what in Meshes.names():
		Meshes.get_mesh(what)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		holder.queue_free()
		return                        # there the loading screen does it, see world3d/lite.gd
	for shader in FxNode.WANTS:
		var meshes: Array = Book.PAIRS.get(shader, ["quad"])
		for mesh in meshes:
			var m := MeshInstance3D.new()
			m.mesh = Meshes.get_mesh(mesh)
			m.material_override = FxNode.material(shader)
			# always "in view", but fully faded and too small to cover a pixel
			m.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
			m.scale = Vector3.ONE * 0.0001
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shader in ["spike", "critter", "solid", "saw"] \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.set_instance_shader_parameter(&"tint", Vector4(1, 1, 1, 0))
			holder.add_child(m)
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.001
	lamp.omni_range = 0.1
	holder.add_child(lamp)
	holder.get_tree().create_timer(0.35, true, false, true).timeout.connect(holder.queue_free)
