extends Node3D
## The title in solid 3D letters: BOUNCY BUNTY in glossy cream enamel, REBOUND in gold.
## Sits in front of the camera (add it as a child of the Camera3D and call place()).

const LETTER := 0.62             # height of the top line in units
const DEPTH := 0.26

const Lite := preload("res://world3d/lite.gd")

var top: Array = []              # letters of the first line [node, home, order]
var bottom: Array = []
var badge: Node3D
var cream := StandardMaterial3D.new()
var gold := StandardMaterial3D.new()
var ink := StandardMaterial3D.new()
var pink := StandardMaterial3D.new()
var lamp := OmniLight3D.new()
var t := 0.0
var shine := -1.0
var root := Node3D.new()
var wide := 4.0                  # how wide the two lines turned out
var wide_bottom := 3.0


func _ready() -> void:
	cream.albedo_color = Color(0.82, 0.74, 0.58)
	cream.roughness = 0.28
	cream.clearcoat_enabled = true
	cream.clearcoat = 0.7
	gold.albedo_color = Color(1.0, 0.62, 0.1)
	gold.metallic = 0.6
	gold.roughness = 0.3
	gold.emission_enabled = true
	gold.emission = Color(0.3, 0.15, 0.02)
	pink.albedo_color = Color(0.9, 0.14, 0.32)
	pink.roughness = 0.25
	pink.clearcoat_enabled = true
	ink.albedo_color = Color(0.1, 0.07, 0.19)
	ink.roughness = 0.55
	for m: StandardMaterial3D in [cream, gold, pink, ink]:
		m.disable_fog = true
	add_child(root)
	wide = _line("BOUNCY BUNTY", LETTER, cream, Vector3(0, 0.36, 0), top)
	wide_bottom = _line("REBOUND", LETTER * 0.86, gold, Vector3(0, -0.36, 0.12), bottom)
	badge = _word("3D", LETTER * 0.72, pink)
	badge.position = Vector3(wide_bottom / 2.0 + 0.42, -0.4, 0.3)
	badge.rotation = Vector3(0, -0.25, 0.16)
	root.add_child(badge)
	lamp.light_color = Color(1.0, 0.95, 0.85)
	lamp.light_energy = 0.9
	Lite.lamp(lamp)
	lamp.omni_range = 6.0
	lamp.position = Vector3(-1.6, 1.3, 2.2)
	lamp.light_cull_mask = 2
	add_child(lamp)


## One letter: the coloured face and a dark, fatter copy behind it as an outline.
func _letter(ch: String, size: float, mat: Material) -> Node3D:
	var n := Node3D.new()
	for back in [false, true]:
		var tm := TextMesh.new()
		tm.font = Game.FONT
		tm.text = ch
		tm.font_size = 64
		tm.pixel_size = size / 64.0
		tm.depth = DEPTH if not back else DEPTH * 0.8
		tm.curve_step = 1.0
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = Lite.solid(ink if back else mat)
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if back:
			# eight nudged copies make an even border in the style of the pixel font
			for k in 8:
				var c: MeshInstance3D = mi.duplicate()
				c.position = Vector3(cos(k * TAU / 8.0), sin(k * TAU / 8.0), 0) * size * 0.065 + Vector3(0, 0, -DEPTH * 0.34)
				n.add_child(c)
			mi.queue_free()
		else:
			n.add_child(mi)
	return n


func _word(text: String, size: float, mat: Material) -> Node3D:
	var n := Node3D.new()
	var list: Array = []
	_line(text, size, mat, Vector3.ZERO, list, n)
	return n


func _line(text: String, size: float, mat: Material, at: Vector3, list: Array, into: Node3D = root) -> float:
	var font: Font = Game.FONT
	var k := size / 64.0
	var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * k
	var x := -total / 2.0
	for i in text.length():
		var w := font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * k
		if text[i] != " ":
			var n := _letter(text[i], size, mat)
			var home := at + Vector3(x + w / 2.0, 0, 0)
			n.position = home
			into.add_child(n)
			list.append([n, home, i])
		x += w
	return total


## Put the logo `depth` units in front of the camera, `up` (0 .. 1) of the way up the picture.
func place(cam: Camera3D, up: float, width: float = 0.52, depth: float = 5.0) -> void:
	var half_h := depth * tan(deg_to_rad(cam.fov / 2.0))
	var view := cam.get_viewport().get_visible_rect().size
	var half_w := half_h * view.x / view.y
	position = Vector3(0, (up * 2.0 - 1.0) * half_h, -depth)
	scale = Vector3.ONE * (half_w * 2.0 * width / wide)


## Letters fly in from the sky; REBOUND slams in after `gap` seconds.
func fly_in(gap: float = 0.0) -> void:
	for e in bottom:
		e[0].visible = false
	badge.visible = false
	for e in top:
		var n: Node3D = e[0]
		n.position = e[1] + Vector3(0, 3.0, 1.5)
		n.rotation = Vector3(-1.4, 0.6, 0.4)
		var tw := n.create_tween()
		tw.tween_interval(e[2] * 0.07)
		tw.tween_property(n, "position", e[1], 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(n, "rotation", Vector3.ZERO, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if gap > 0.0:
		get_tree().create_timer(gap).timeout.connect(slam)


func slam() -> void:
	for e in bottom:
		var n: Node3D = e[0]
		n.visible = true
		n.position = e[1] + Vector3(0, 0, 3.4)
		n.scale = Vector3.ONE * 1.6
		var tw := n.create_tween().set_parallel()
		tw.tween_property(n, "position", e[1], 0.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		tw.tween_property(n, "scale", Vector3.ONE, 0.2)
	badge.visible = true
	badge.scale = Vector3.ONE * 0.01
	var b := badge.create_tween()
	b.tween_interval(0.35)
	b.tween_property(badge, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	t += delta
	root.rotation = Vector3(sin(t * 0.9) * 0.05, sin(t * 0.6) * 0.09, 0)
	root.position.y = sin(t * 1.7) * 0.03
	badge.rotation.z = 0.16 + sin(t * 2.4) * 0.05
	lamp.position.x = sin(t * 0.7) * 2.4
	# a ripple runs through the letters every few seconds
	var wave := fmod(t, 5.0) * 9.0
	for e in top:
		var k := clampf(1.0 - absf(wave - e[2]) * 0.6, 0.0, 1.0)
		e[0].scale = Vector3.ONE * (1.0 + k * 0.14)
