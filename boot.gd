extends Control
## The first thing you see: a loading bar (it really is loading the 3D models and effects), then the
## logo crashes in, and any button takes you to the menu.

const Ui := preload("res://ui.gd")
const DioramaScript := preload("res://world3d/diorama.gd")
const LogoScript := preload("res://world3d/logo3d.gd")
const PortraitScript := preload("res://world3d/portrait.gd")
const FoeScript := preload("res://actors3d/foe3d.gd")
const Props := preload("res://props3d/props.gd")
## The title and text draw above every effect (effects use z 4-5).
const UI_Z := 20
const Lite := preload("res://world3d/lite.gd")

## Everybody and everything that moves. They stand in front of the camera for a moment behind the
## dark loading screen, so the graphics card already knows them when they walk on.
const CAST := ["bot", "bigbot", "drill", "shooter", "bat", "ghost", "thwomp", "thwomp:snow", "thwomp:castle", "spark", "spark:storm",
	"icicle", "jet", "arc", "clank", "drill_boss", "block", "flap"]
const THINGS := ["coin", "gem", "heart", "star", "clock", "shard", "crystal", "bubble", "crate", "crate_bits", "crumble", "door", "lever",
	"spring", "lift", "spikes", "mush_cap", "mush_stem", "plank", "cloudplat", "fader", "faller", "portal", "torch"]

## Effects used all the time: loaded up front so the first hit in a level never stutters.
const CORE := ["res://models/bear.glb", "res://models/hats.glb", "res://models/foes.glb", "res://models/bosses.glb", "res://models/props.glb", "res://models/nature.glb",
	"res://level.tscn", "res://world3d/view.gd"]
const SHEETS := ["t_pixel", "t_diamond", "t_iris", "t_star", "t_slash", "rune", "levelup", "confetti", "firework",
	"banner_clear", "heart_lost", "impact_frame", "mana_burst", "crit", "xslash"]
const TIPS := ["TAP CLAW THREE TIMES FOR A COMBO FINISHER.", "GROUND POUNDS HIT HARDEST. JUMP, THEN DOWN!",
	"JUMP AT A WALL, THEN JUMP AGAIN TO KICK OFF IT.", "DASHING THROUGH A BADDIE HURTS IT, NOT YOU.",
	"EVERY LEVEL HIDES 3 GEMS.", "DRILLS HAVE SPIKY HATS. DO NOT STOMP THEM!", "A DIZZY BOSS TAKES EXTRA DAMAGE."]

var black := ColorRect.new()
var fx_layer := Node2D.new()
var bar_fill := ColorRect.new()
var runner := PortraitScript.new()
var load_box := Control.new()
var diorama: Node3D
var logo: Node3D
var t := 0.0
var ready_for_input := false
static var keep: Array = []      # loaded things stay in memory for the levels
var leaving := false
var press_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	diorama = DioramaScript.new()
	add_child(diorama)
	diorama.setup()
	diorama.set_theme("grass")
	diorama.dist = 8.2
	diorama.low = 1.9
	logo = LogoScript.new()
	diorama.rig.cam.add_child(logo)
	logo.visible = false
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0.07, 0.05, 0.13)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	add_child(fx_layer)

	load_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_box.z_index = UI_Z
	add_child(load_box)
	var v := get_viewport_rect().size
	resized.connect(func() -> void: load_box.position = (size - v) / 2.0)     # stays in the middle of the window
	var title := Ui.label("LOADING", 22, Ui.CREAM, 8)
	title.size = Vector2(v.x, 30)
	title.position = Vector2(0, v.y / 2.0 - 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load_box.add_child(title)
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", Ui.box(Color(0.12, 0.1, 0.22), Ui.CREAM, 4, 4))
	back.position = Vector2(v.x / 2.0 - 250, v.y / 2.0 + 40)
	back.size = Vector2(500, 30)
	load_box.add_child(back)
	bar_fill.color = Ui.GOLD
	bar_fill.position = back.position + Vector2(6, 6)
	bar_fill.size = Vector2(0, 18)
	load_box.add_child(bar_fill)
	runner.size = Vector2(120, 120)
	load_box.add_child(runner)
	runner.show_who("BUNTY", "full")
	runner.base_yaw = 8.0
	runner.actor.run = 1.0
	runner.position = back.position + Vector2(-60, -112)
	var tip := Ui.label(TIPS.pick_random(), 12, Color(0.8, 0.8, 0.95), 4)
	tip.size = Vector2(v.x, 20)
	tip.position = Vector2(0, v.y / 2.0 + 96)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load_box.add_child(tip)
	_run()


func _process(delta: float) -> void:
	t += delta
	logo.place(diorama.rig.cam, 0.66, 0.74)
	if press_label != null:
		press_label.modulate.a = 0.55 + 0.45 * sin(t * 5.0)


func _input(event: InputEvent) -> void:
	if not ready_for_input or leaving:
		return
	var go := false
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventScreenTouch:
		go = event.is_pressed()
	if go:
		leaving = true
		Game.sfx("menu_select")
		Game.go("res://menu.tscn", "t_star")


func _rehearse(what: String, alive: bool) -> void:
	var n: Node3D
	if alive:
		n = FoeScript.new()
		diorama.add_child(n)
		n.setup(what.get_slice(":", 0), what.get_slice(":", 1) if ":" in what else "grass")
	else:
		n = Props.make(what)
		diorama.add_child(n)
	var cam: Camera3D = diorama.rig.cam
	n.global_position = cam.global_position - cam.global_basis.z * 9.0
	get_tree().create_timer(0.12).timeout.connect(n.queue_free)


func _run() -> void:
	var v := get_viewport_rect().size
	# 1. load the models and effect sheets, with a real progress bar
	var started := Time.get_ticks_msec()
	# on browsers and phones the levels prepare their own cast (Lite.warm), here only the effects
	var shaders: Array = Lite.EFFECTS if Lite.on else []
	var cast: Array = CAST if not Lite.on else []
	var things: Array = THINGS if not Lite.on else []
	var all: Array = CORE + cast + things + SHEETS + shaders
	for i in all.size():
		if i < CORE.size():
			if ResourceLoader.exists(all[i]):
				keep.append(load(all[i]))
		elif i < CORE.size() + cast.size() + things.size():
			_rehearse(all[i], i < CORE.size() + cast.size())
		elif i >= all.size() - shaders.size():
			Lite.show_ball(load("res://shaders3d/%s.gdshader" % all[i]), false, diorama.rig.cam)
		else:
			Fx.tex(all[i])
		var k := (i + 1) / float(all.size())
		bar_fill.size.x = 488.0 * k
		runner.position.x = bar_fill.position.x + 488.0 * k - 60.0
		if i % 2 == 0 or i < CORE.size() or Lite.on:
			await get_tree().process_frame
		if not is_inside_tree():
			return
	while Time.get_ticks_msec() - started < 900:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	Game.sfx("checkpoint", 1.2, 0.6)
	Fx.play(fx_layer, "collect", runner.position + Vector2(60, 60), {"scale": 2.0})
	await get_tree().create_timer(0.35).timeout
	load_box.visible = false

	# 2. the dark screen shatters into pixels and the hills appear
	Fx.play(fx_layer, "mana_burst", v / 2.0 + Vector2(0, 60), {"scale": 4.0})
	Game.sfx("whoosh", 0.8)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 0.0, 0.5)
	await get_tree().create_timer(0.45).timeout
	Game.music("title")

	# 3. BOUNCY BUNTY drops in letter by letter, in 3D
	logo.visible = true
	logo.fly_in()
	for i in 12:
		if i != 6:
			Game.sfx("bounce", 0.9 + i * 0.04, 0.6)
		await get_tree().create_timer(0.07).timeout
	await get_tree().create_timer(0.55).timeout

	# 4. REBOUND slams in
	logo.slam()
	await get_tree().create_timer(0.2).timeout
	diorama.rig.punch(5.0)
	diorama.post.hit = 1.0
	diorama.env.lightning(0.7)
	Game.sfx("slash", 0.7)
	Game.sfx("boss_hit", 0.8)
	await get_tree().create_timer(0.5).timeout
	Fx.side_confetti(fx_layer, Vector2(20, v.y + 10), -1)
	Fx.side_confetti(fx_layer, Vector2(v.x - 20, v.y + 10), 1)
	# fireworks on the left and right only, clear of the title in the middle
	for i in 2:
		Fx.play(fx_layer, "firework", Vector2(v.x * (0.12 if i == 0 else 0.88), 170 + i * 50), {"scale": 2.2, "flip": i == 1})
		Game.sfx("explosion", 1.4 + i * 0.15, 0.35)
		await get_tree().create_timer(0.25).timeout

	press_label = Ui.label("TAP TO START" if Game.touch_on() else "PRESS ANY BUTTON", 24, Ui.CREAM, 8)
	press_label.anchor_right = 1.0
	press_label.anchor_top = 1.0
	press_label.anchor_bottom = 1.0
	press_label.offset_top = -150
	press_label.offset_bottom = -110
	press_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	press_label.z_index = UI_Z
	add_child(press_label)
	Game.booted = true
	ready_for_input = true
