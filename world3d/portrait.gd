extends Control
## A little window with a character in it, live and in 3D: dialogue faces, the VS screen, the
## coach and the Bear Shop. Has its own tiny world with studio lights.
##   var p := Portrait.new()
##   p.custom_minimum_size = Vector2(124, 124)
##   add_child(p)
##   p.show_who("KING BEAR", "face")

const Cast := preload("res://cast.gd")
const BearScript := preload("res://actors3d/bear3d.gd")
const FoeScript := preload("res://actors3d/foe3d.gd")

const Lite := preload("res://world3d/lite.gd")

var vp := SubViewport.new()
var pic := TextureRect.new()
var cam := Camera3D.new()
var pivot := Node3D.new()
var actor: Node3D
var key := DirectionalLight3D.new()
var rim := OmniLight3D.new()
var fill := OmniLight3D.new()
var is_bear := false
var turn := 0.0          # degrees per second (shop turntable)
var angle := 0.0
var base_yaw := 0.0
var talk := 0.0          # seconds of talking left
var tall := 1.1          # height of the character in units
var t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.76, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	we.environment = env
	vp.add_child(we)
	key.rotation_degrees = Vector3(-34, 34, 0)
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 2.0
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 14.0
	vp.add_child(key)
	rim.light_color = Color(0.5, 0.75, 1.0)
	rim.light_energy = 5.0
	rim.omni_range = 7.0
	rim.position = Vector3(-1.7, 1.9, -1.7)
	vp.add_child(rim)
	fill.light_color = Color(1.0, 0.6, 0.8)
	fill.light_energy = 1.2
	fill.omni_range = 7.0
	fill.position = Vector3(-2.4, 0.7, 2.2)
	vp.add_child(fill)
	for l: Light3D in [key, rim, fill]:
		Lite.lamp(l)
	pivot.position = Lite.studio
	vp.add_child(pivot)
	cam.fov = 26.0
	vp.add_child(cam)
	cam.current = true
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(pic)
	resized.connect(_fit)
	get_window().size_changed.connect(_fit)
	_fit()
	# the window is black until its first picture is ready
	pic.modulate.a = 0.0
	for i in 3:
		await RenderingServer.frame_post_draw
	pic.modulate.a = 1.0


func _fit() -> void:
	var k := clampf(get_window().size.y / 648.0, 1.0, 3.0) if is_inside_tree() else 1.5
	vp.size = Vector2i((size * k).max(Vector2(16, 16)))


## shot: "face" (head and shoulders), "full" (head to toe).
func show_who(who: String, shot: String = "face", dir: int = 1, skin: String = "", hat: String = "") -> void:
	if actor != null:
		actor.queue_free()
		actor = null
	var info: Dictionary = Cast.CAST.get(who, Cast.CAST[""])
	is_bear = info.get("bear", false)
	if is_bear:
		actor = BearScript.new()
		pivot.add_child(actor)
		if who == "BUNTY" and skin == "":
			skin = Game.equipped("skin")
			hat = Game.equipped("hat")
		actor.setup(who, skin, hat, 30)
		tall = 1.1
	elif info.has("foe"):
		actor = FoeScript.new()
		pivot.add_child(actor)
		actor.setup(info["foe"], "grass")
		tall = height_of(actor)
	else:
		return
	actor.facing = dir
	base_yaw = 0.0
	angle = 0.0
	aim(shot)


func aim(shot: String) -> void:
	var y := tall * 0.54
	var span := tall * 1.34
	if shot == "face":
		y = tall * (0.7 if is_bear else 0.55)
		span = tall * (0.86 if is_bear else 1.12)
	cam.position = Vector3(0, y + span * 0.16, span / 2.0 / tan(deg_to_rad(cam.fov / 2.0)) + 0.4)
	cam.look_at_from_position(cam.position + Lite.studio, Vector3(0, y, 0) + Lite.studio)


## The space a character takes up, from the ground to the top of its head.
static func height_of(n: Node3D) -> float:
	var top := 0.4
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var x := mi.transform
		var up := mi.get_parent()
		while up != n and up is Node3D:
			x = (up as Node3D).transform * x
			up = up.get_parent()
		top = maxf(top, (x * mi.get_aabb()).end.y)
	return top


func say(seconds: float) -> void:
	talk = seconds


func _process(delta: float) -> void:
	if actor == null:
		return
	t += delta
	talk = maxf(talk - delta, 0.0)
	actor.talking = talk > 0.0
	angle += turn * delta
	pivot.rotation_degrees.y = base_yaw + angle
