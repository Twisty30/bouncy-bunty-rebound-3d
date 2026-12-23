extends "res://world3d/scene3d.gd"
## The 3D side of a level. The 2D simulation (level.gd, player.gd, enemy.gd, boss.gd) runs as
## it always did, but nothing of it is drawn; this node watches it and shows it in 3D.
## 36 simulation pixels = 1 unit, and the ground's top is y = 0.

const Powers := preload("res://powers.gd")

const T := 36.0
const U := Look.U
const GROUND_PX := 432.0
const LANES := [0.0, -0.6, 0.62]        # co-op bears run side by side in depth

var level: Node2D
var bears: Array = []        # [{"p", "bear", "swing", "shield", "tag", "blob"}]
var foes := {}               # enemy node -> {"foe", "gone"}
var boss3d: Node3D
var boss_swing := 0
var items := {}              # cell -> {"node", "item", "t"}
var tracks := {}             # node -> [previous px, current px]
var movers: Array = []
var faders: Array = []
var fallers: Array = []
var crates := {}
var crumbles: Array = []
var doors: Array = []
var levers := {}
var springs := {}
var mushrooms := {}
var extra := {}              # scenery tiles beyond the ends of the level
var held: Array = []         # terrain waiting for its right-hand neighbour (Rush Mode)
var goal: Node3D
var far_t := 0.0


func setup(lv: Node2D) -> void:
	level = lv
	used = lv.used
	bare_front = lv.arena()
	process_physics_priority = 100     # after everything has moved
	begin(lv)


# ---------------------------------------------------------------- smooth motion

## The simulation ticks 60 times a second; screens may be faster. Positions are blended
## between the last two ticks so everything glides.
func _physics_process(_delta: float) -> void:
	for n in tracks.keys():
		if not is_instance_valid(n):
			tracks.erase(n)
			continue
		var tr: Array = tracks[n]
		tr[0] = tr[1]
		tr[1] = n.position
		if tr[0].distance_squared_to(tr[1]) > 10000.0:
			tr[0] = tr[1]


func _pos(n: Node2D) -> Vector2:
	if not tracks.has(n):
		tracks[n] = [n.position, n.position]
	var tr: Array = tracks[n]
	return tr[0].lerp(tr[1], Engine.get_physics_interpolation_fraction())


# ---------------------------------------------------------------- the ground

## Land that carries on past the ends of a level, just for looks (call before ground()).
func apron(width: int, theme: String, arena: bool, endless: bool) -> void:
	var sides: Array = range(-22, 0)
	if not endless:
		sides += range(width, width + 22)
	for x: int in sides:
		var out := -x if x < 0 else x - width + 1
		var top := 12 - (0 if out < 3 else (1 if out < 7 else 2))
		if arena:
			top = -5          # boss arenas are carved into solid rock
		for y in range(top, 18):
			extra[Vector2i(x, y)] = theme
	if arena:
		for x in width:
			for y in range(-5, 0):
				extra[Vector2i(x, y)] = theme


## New solid tiles (level._commit_solids). In Rush Mode the newest piece waits until the next
## one is known, so its right-hand edge is shaped correctly.
func ground(fresh: Array, solid: Dictionary, wait: bool) -> void:
	var all := solid
	var cells := fresh.duplicate()
	if not extra.is_empty():
		all = solid.merged(extra)
		cells.append_array(extra.keys())
		if not wait:
			extra = {}
	if wait:
		var ready: Array = held
		held = fresh.duplicate()
		if ready.is_empty():
			cells = extra.keys()
			held = fresh.duplicate()
			build_ground(cells, all)
		else:
			build_ground(ready, all)
	else:
		build_ground(cells, all)


func pool(theme: String, x0: int, x1: int) -> void:
	add_child(Water.pool(theme, x0, x1))


# ---------------------------------------------------------------- things built into the level

func ledge(cell: Vector2i, k: int, theme: String) -> void:
	_put(Props.make("cloudplat" if theme == "storm" else "plank", {"k": k}), Vector3(cell.x, 12.0 - cell.y, 0.0))


func mushroom(cell: Vector2i, k: int, stem: int, body: Node) -> void:
	var cap := _put(Props.make("mush_cap", {"k": k}), Vector3(cell.x, 12.0 - cell.y, 0.0))
	mushrooms[body] = cap
	for i in stem:
		_put(Props.make("mush_stem"), Vector3(cell.x + k / 2 + 0.5, 12.0 - cell.y - 2.0 - i, -0.1))


func mover(m: Dictionary) -> void:
	movers.append([m, _put(Props.make("lift", {"k": 3}), Vector3.ZERO)])


func fader(f: Dictionary, k: int) -> void:
	faders.append([f, _put(Props.make("fader", {"k": k}), to3(f["body"].position + Vector2(-k * T / 2.0, -6.0)))])


func faller(f: Dictionary, k: int) -> void:
	fallers.append([f, _put(Props.make("faller", {"k": k}), Vector3.ZERO)])


func crate(cell: Vector2i) -> void:
	crates[cell] = _put(Props.make("crate"), _cell3(cell, -0.1))
	crates[cell].rotation.y = (hash(cell) % 100 - 50) * 0.0016


func crate_broken(cell: Vector2i, dir: int) -> void:
	if not crates.has(cell):
		return
	crates[cell].queue_free()
	crates.erase(cell)
	_debris(_cell3(cell, -0.1), dir)


## Broken planks tumbling away from a smashed crate.
func _debris(at: Vector3, dir: int) -> void:
	var bits: Node3D = Props.make("crate_bits")
	if bits == null:
		return
	_put(bits, at)
	for c in bits.get_children():
		if not c is Node3D:
			continue
		var from: Vector3 = c.position
		var v := Vector3(dir * randf_range(1.0, 5.0) + randf_range(-2.0, 2.0), randf_range(3.0, 8.0), randf_range(-1.5, 3.5))
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var base: Vector3 = c.rotation
		var tw: Tween = c.create_tween()
		tw.tween_method(func(k: float) -> void:
			c.position = from + v * k + Vector3(0, -11.0 * k * k, 0)
			c.rotation = base + spin * k
			c.scale = Vector3.ONE * clampf((0.95 - k) * 5.0, 0.01, 1.0), 0.0, 0.95, 0.95)
	get_tree().create_timer(1.0, false).timeout.connect(bits.queue_free)


func crumble(cell: Vector2i, body: Node, mark: Node2D) -> void:
	crumbles.append([body, mark, _put(Props.make("crumble"), _cell3(cell, -0.1)), _cell3(cell, -0.1)])


func door(body: Node2D, k: int) -> void:
	var root := Node3D.new()
	for i in k:
		var n := Props.make("door")
		n.position = Vector3(0, i - (k - 1) / 2.0, -0.1)
		root.add_child(n)
	_put(root, to3(body.position))
	doors.append([body, root])


func lever(cell: Vector2i) -> void:
	levers[cell] = _put(Props.make("lever"), Vector3(cell.x + 0.5, 11.0 - cell.y, -0.35))


func lever_pulled(cell: Vector2i) -> void:
	if levers.has(cell):
		levers[cell].set_on(true)


func spring(cell: Vector2i) -> void:
	springs[cell] = [_put(Props.make("spring"), Vector3(cell.x + 0.5, 11.0 - cell.y, 0.0)), 0.0, 0.0]


func spring_fired(cell: Vector2i) -> void:
	if springs.has(cell):
		springs[cell][2] = 16.0      # speed of the coil


func spikes(cell: Vector2i, dir: int) -> void:
	var n := _put(Props.make("spikes"), Vector3(cell.x + 0.5, 11.0 - cell.y if dir > 0 else 12.0 - cell.y, 0.0))
	if dir < 0:
		n.rotation.z = PI


func portal(at: Vector2) -> void:
	goal = _put(Props.make("portal"), to3(at, -0.25))
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 0.45, 1.0)
	light.light_energy = 2.4
	Lite.lamp(light)
	light.omni_range = 6.0
	light.position = Vector3(0, 1.4, 1.1)
	goal.add_child(light)


func mushroom_bounced(body: Node) -> void:
	if mushrooms.has(body):
		mushrooms[body].bounce()


# ---------------------------------------------------------------- pickups

const PICKUP := {"coin": "coin", "gem": "gem", "heart": "heart", "star": "star", "clock": "clock", "shard": "shard"}


func pickup(cell: Vector2i, item: Dictionary) -> void:
	var node: Node3D
	if item["type"] == "power":
		node = Props.make("bubble", {"kind": item["kind"]})
	else:
		node = Props.make(PICKUP[item["type"]])
	items[cell] = {"node": _put(node, _cell3(cell, 0.0)), "item": item}
	if item["type"] in ["gem", "star", "heart", "shard"]:
		var glow := Fx3D.make(item["type"], {})
		if glow != null:
			glow.position = Vector3(0, -0.5, 0)
			node.add_child(glow)


func _update_items(cam_x: float) -> void:
	for cell: Vector2i in items.keys():
		var it: Dictionary = items[cell]
		var node: Node3D = it["node"]
		if not level.pickups.has(cell) or level.pickups[cell] != it["item"]:
			items.erase(cell)
			_picked_up(node, it["item"]["type"])
			continue
		var near := absf(cell.x - cam_x) < NEAR
		node.visible = near
		if not near:
			continue
		var type: String = it["item"]["type"]
		var mark: Node2D = it["item"]["node"]
		var phase := t * 3.0 + cell.x * 1.1
		if it["item"].get("pulled", false) and is_instance_valid(mark):
			node.position = to3(mark.position)
		else:
			node.position = _cell3(cell) + Vector3(0, sin(phase) * 0.08 + (0.5 if type == "shard" else 0.0), 0)
		match type:
			"coin":
				node.rotation.y = phase * 1.05
			"gem", "shard":
				node.rotation.y = t * 1.6 + cell.x
			"heart":
				node.rotation.y = sin(t * 1.8 + cell.x) * 0.7
				node.scale = Vector3.ONE * (1.0 + 0.09 * maxf(0.0, sin(t * 6.5)))
			"star":
				node.rotation = Vector3(0, sin(t * 2.0) * 0.6, sin(t * 3.1) * 0.12)


## Spins up and shrinks away.
func _picked_up(node: Node3D, type: String) -> void:
	node.visible = true
	var tw := node.create_tween().set_parallel()
	var up := 1.4 if type == "coin" else 0.7
	tw.tween_property(node, "position:y", node.position.y + up, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "rotation:y", node.rotation.y + 11.0, 0.32)
	tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.14).set_delay(0.2)
	tw.chain().tween_callback(node.queue_free)


## Coins that pop out of a crate.
func loose_coin(px: Vector2, dir: float) -> void:
	var node := _put(Props.make("coin"), to3(px))
	var tw := node.create_tween().set_parallel()
	tw.tween_property(node, "position", node.position + Vector3(dir * 0.75, 1.6, 0.5), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "rotation:y", 14.0, 0.5)
	tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.16).set_delay(0.34)
	tw.chain().tween_callback(node.queue_free)


func float_text(px: Vector2, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Game.FONT
	l.font_size = 64
	l.outline_size = 22
	l.pixel_size = 0.0085
	l.modulate = color
	l.outline_modulate = Color(0.1, 0.08, 0.2)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	l.outline_render_priority = 4
	_put(l, to3(px, 0.9) + Vector3(0, 0.5, 0))
	l.scale = Vector3.ONE * 0.2
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y + 1.4, 0.85).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.55)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.3).set_delay(0.55)
	tw.chain().tween_callback(l.queue_free)


# ---------------------------------------------------------------- effects

func after_image(p: Node2D, tint: Color) -> void:
	for b in bears:
		if b["p"] == p:
			_ghost(b["bear"], tint)
	if boss3d != null and p == level.boss:
		_ghost(boss3d, tint)


# ---------------------------------------------------------------- bears

func add_bear(p: Node2D, i: int) -> void:
	var bear: Node3D = BearScript.new()
	add_child(bear)
	bear.setup("BUNTY", Game.equipped("skin"), Game.equipped("hat"), [10, 16, 24, 30][Game.setting("gfx")])
	bear.tint = Game.TINTS[i]
	var tag: Label3D = null
	if level.multi():
		tag = Label3D.new()
		tag.text = "P%d" % (i + 1)
		tag.font = Game.FONT
		tag.font_size = 48
		tag.outline_size = 18
		tag.pixel_size = 0.007
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.modulate = Game.TINTS[i].clamp()
		tag.outline_modulate = Color(0.1, 0.08, 0.2)
		tag.alpha_cut = Label3D.ALPHA_CUT_DISCARD      # solid, so the depth blur leaves it alone
		add_child(tag)
	# a soft spot on the ground straight below, so jumps are easy to judge
	var blob := Decal.new()
	blob.texture_albedo = _blob_texture()
	blob.size = Vector3(1.05, 14.0, 1.05)
	blob.albedo_mix = 0.62
	blob.upper_fade = 0.0001
	blob.lower_fade = 0.4
	blob.normal_fade = 0.55
	blob.cull_mask = 1
	add_child(blob)
	# in the dark worlds each bear carries a little light, so the player never gets lost
	var look := Look.of(level.theme)
	if look.has("hero"):
		var lamp := OmniLight3D.new()
		lamp.light_color = look["hero_color"]
		lamp.light_energy = look["hero"]
		Lite.lamp(lamp)
		lamp.omni_range = 5.5
		lamp.omni_attenuation = 1.2
		lamp.light_specular = 0.2
		lamp.position = Vector3(0, 2.2, 2.4)
		var arm := Node3D.new()
		arm.top_level = false
		arm.add_child(lamp)
		blob.add_child(arm)
		arm.position = Vector3(0, 6.9, 0)
	bears.append({"p": p, "bear": bear, "swing": 0.0, "shield": null, "tag": tag, "blob": blob, "z": LANES[i] if level.multi() else 0.0})


func _update_bears() -> void:
	var fast := 0.0
	for i in bears.size():
		var b: Dictionary = bears[i]
		var p: CharacterBody2D = b["p"]
		var bear: Node3D = b["bear"]
		var px := _pos(p)
		bear.position = to3(px, b["z"])
		bear.visible = p.visible and p.sprite.visible
		bear.scale = Vector3.ONE * maxf(p.scale.x, 0.01)
		bear.rotation.z = -p.rotation
		bear.facing = p.facing
		bear.run = absf(p.velocity.x) / p.SPEED if not p.frozen else 0.0
		bear.grounded = p.is_on_floor() or p.frozen
		bear.vy = -p.velocity.y * U
		bear.crouch = p.crouch_amt
		bear.sliding = p.sliding
		bear.dashing = p.dash_time > 0.0
		bear.pounding = p.pounding
		bear.pound_spin = clampf((0.13 - p.pound_hang) / 0.13, 0.0, 1.0) if p.pounding else 0.0
		bear.stunned = p.stun > 0.0
		bear.squash = p.squash
		bear.lean = p.lean
		bear.flash = p.flash > 0.0
		bear.star = p.star > 0.0
		if p.swing_t > b["swing"] + 0.01:
			bear.attack(p.combo)
		b["swing"] = maxf(p.swing_t, 0.0)
		if p.dash_time > 0.0 or p.pounding:
			fast = 1.0
		elif p.speed_t > 0.0 and absf(p.velocity.x) > p.SPEED:
			fast = maxf(fast, 0.45)
		if b["tag"] != null:
			b["tag"].position = bear.position + Vector3(0, 1.6, 0)
			b["tag"].visible = bear.visible
		Lite.bear(i, bear.position if p.visible else Vector3(0, -999, 0))
		b["blob"].position = bear.position + Vector3(0, -6.9, 0)
		b["blob"].visible = p.visible
		if p.shield != (b["shield"] != null):
			if p.shield:
				b["shield"] = Props.make("shield_bubble")
				add_child(b["shield"])
			else:
				b["shield"].queue_free()
				b["shield"] = null
		if b["shield"] != null:
			b["shield"].position = bear.position + Vector3(0, 0.55, 0)
			b["shield"].visible = p.visible
	post.want_speed = fast
	_sway(bears.map(func(b: Dictionary) -> Vector3: return b["bear"].position))


# ---------------------------------------------------------------- baddies

const FOE_KIND := {"saw_h": "", "saw_v": ""}      # these are pure effects


func _update_foes(cam_x: float) -> void:
	for e in level.enemies:
		if is_instance_valid(e) and not foes.has(e):
			var kind: String = FOE_KIND.get(e.kind, e.kind)
			var foe: Node3D = null
			if kind != "":
				foe = FoeScript.new()
				add_child(foe)
				foe.setup(kind, level.theme_at(e.position))
			foes[e] = {"foe": foe, "gone": false}
	for e in foes.keys():
		var f: Dictionary = foes[e]
		var foe: Node3D = f["foe"]
		if not is_instance_valid(e) or e.dead:
			if not f["gone"]:
				f["gone"] = true
				if foe != null and foe.visible and is_instance_valid(e):
					foe.die()
					get_tree().create_timer(0.7, false).timeout.connect(foe.queue_free)
				elif foe != null:
					foe.queue_free()
			foes.erase(e)
			continue
		if foe == null:
			continue
		var near := absf(e.position.x * U - cam_x) < NEAR
		foe.visible = near and e.visible
		foe.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		if not near:
			continue
		var px := _pos(e)
		if e.kind == "spark":
			px.y -= e.size.y / 2.0
			foe.anchor = to3(e.home)
		foe.position = to3(px)
		foe.facing = e.dir
		foe.moving = 1.0 if e.kind in ["bot", "drill", "bat"] or (e.kind == "bigbot" and e.state in ["idle", "charge"]) else 0.0
		foe.state = e.state
		foe.state_t = e.state_t
		foe.squash = e.squash
		foe.flash = e.flash > 0.0
		if foe.flash and not f.get("lit", false) and e.kind != "shooter":
			foe.hit()
		f["lit"] = foe.flash
		foe.on = e.active
		match e.kind:
			"jet":
				foe.power = clampf((fmod(e.t, 3.0) - 1.3) / 0.5, 0.0, 1.0)
			"arc":
				foe.power = 1.0 if e.active else clampf((fmod(e.t, 2.8) - 2.2) / 0.6, 0.0, 1.0)
			"shooter":
				foe.power = clampf(e.state_t / 0.45, 0.0, 1.0) if e.state == "warn" else 0.0
				var p: Node2D = e._nearest()
				foe.aim = to3(p.center()) if p != null else Vector3.ZERO
			"icicle":
				foe.scale = Vector3.ONE * maxf(e.modulate.a, 0.01)


# ---------------------------------------------------------------- the boss

const BOSS_KIND := {"clank": "clank", "drill": "drill_boss", "block": "block", "flap": "flap"}


func _update_boss() -> void:
	var b: Node2D = level.boss
	if b == null or not is_instance_valid(b):
		return
	var king: bool = b.kind == "king"
	if boss3d == null:
		if king:
			boss3d = BearScript.new()
			add_child(boss3d)
			boss3d.setup("KING BEAR", "", "", 24)
		else:
			boss3d = FoeScript.new()
			add_child(boss3d)
			boss3d.setup(BOSS_KIND[b.kind], level.theme)
	boss3d.visible = b.visible and b.actor.visible
	var px: Vector2 = _pos(b) + b.actor.position
	boss3d.position = to3(px)
	boss3d.facing = b.dir
	boss3d.squash = b.squash
	boss3d.flash = b.flash > 0.0
	var talk: bool = level.dialog.open and level.dialog.name_label.text == b.info["who"]
	boss3d.talking = talk
	if king:
		if b.phase == 2 and not boss3d.has_meta("rebound"):
			boss3d.set_meta("rebound", true)
			boss3d.setup("REBOUND KING", "", "", 24)
		boss3d.scale = Vector3.ONE * 2.0
		boss3d.grounded = b.on_floor
		boss3d.vy = -b.vel.y * U
		boss3d.run = {"idle": 0.55, "dash": 1.5, "dash_warn": 0.3}.get(b.state, 0.0) if b.active else 0.0
		boss3d.dashing = b.state == "dash"
		boss3d.lean = b.actor.rotation if b.state == "dying" else 0.0
		boss3d.stunned = b.state == "dying"
		boss3d.crouch = 0.6 if b.state in ["jump_warn", "claw_warn"] else 0.0
		if b.state == "claw" and boss_swing != b.attack_n * 10 + 1:
			boss_swing = b.attack_n * 10 + 1
			boss3d.attack(3)
		elif b.state != "claw":
			boss_swing = 0
		if b.state in ["meteors", "transform"] and fmod(b.state_t, 0.9) < 0.02:
			boss3d.cheer()
	else:
		boss3d.state = b.state if b.active or b.state == "dying" else "idle"
		boss3d.state_t = b.state_t
		boss3d.moving = 1.0 if b.state in ["idle", "charge"] and b.active else 0.0
		boss3d.furious = b.phase == 2
		boss3d.spin = -b.actor.rotation if b.state in ["spin", "spin_warn", "dying"] else 0.0
		var p: Node2D = b._target()
		boss3d.aim = to3(p.center()) if p != null else Vector3.ZERO
	if boss3d.flash and not boss3d.get_meta("lit", false) and boss3d.has_method("hit"):
		boss3d.hit()
	boss3d.set_meta("lit", boss3d.flash)


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if not level.done_building:
		return
	t += delta
	_update_bears()
	_update_boss()

	# camera
	var center := Vector2.ZERO
	var vel := Vector2.ZERO
	var lo := INF
	var hi := -INF
	for b in bears:
		var px := _pos(b["p"])
		center += px
		vel += b["p"].velocity
		lo = minf(lo, px.x)
		hi = maxf(hi, px.x)
	center /= bears.size()
	vel /= bears.size()
	rig.shake = level.shake_amt * U * 0.75
	var spread := (hi - lo) * U
	if level.arena():
		_arena_shot(lo * U, hi * U)
	rig.update(delta, to3(center), Vector3(vel.x, -vel.y, 0) * U, spread)
	env.follow(rig.at)
	var cam_x: float = rig.at.x
	level.cam.position = Vector2(cam_x / U, GROUND_PX - rig.at.y / U)

	_update_foes(cam_x)
	_update_items(cam_x)
	_update_twins(cam_x)
	for m in movers:
		m[1].position = to3(_pos(m[0]["body"]))
	for f in faders:
		var c := fposmod(level.time / level.FADE_PERIOD + f[0]["phase"], 1.0)
		var a := 1.0
		if c >= level.FADE_BLINK:
			a = 0.0
		elif c >= level.FADE_ON:
			a = 0.35 if int(c * 70.0) % 2 == 0 else 0.9
		f[1].set_fade(a)
	for f in fallers:
		var body: Node2D = f[0]["body"]
		var n: Node3D = f[1]
		n.position = to3(_pos(body))
		n.set_shake(sin(f[0]["t"] * 90.0) if f[0]["state"] == 1 else 0.0)
		n.visible = f[0]["state"] != 3
		n.rotation.z = -minf((body.position.y - f[0]["origin"].y) * 0.0012, 0.3) if f[0]["state"] == 2 else 0.0
	for c in crumbles:
		var mark: Node2D = c[1]
		c[2].position = c[3] + Vector3(mark.position.x, -mark.position.y, 0) * U
		c[2].visible = mark.modulate.a > 0.02
		c[2].scale = Vector3.ONE * maxf(mark.modulate.a, 0.01)
	for i in range(doors.size() - 1, -1, -1):
		var d: Array = doors[i]
		if not is_instance_valid(d[0]) or d[0].modulate.a <= 0.02:
			d[1].queue_free()
			doors.remove_at(i)
			continue
		d[1].position = to3(d[0].position)
		d[1].scale = Vector3.ONE * d[0].modulate.a
	for cell in springs:
		var s: Array = springs[cell]
		s[2] += (-s[1] * 420.0 - s[2] * 13.0) * minf(delta, 0.02)     # a real damped spring
		s[1] += s[2] * minf(delta, 0.02)
		s[0].set_stretch(clampf(s[1], -0.25, 1.0))


## Boss fights: the picture always holds the bears, the boss and some room around them, and
## leans in on whoever is talking.
func _arena_shot(lo: float, hi: float) -> void:
	var wide := 27.5
	var half := tan(deg_to_rad(CameraScript.FOV / 2.0)) * 1.78
	if boss3d == null or not is_instance_valid(level.boss):
		rig.fixed = {"at": Vector3(17, 5.7, 0), "dist": wide, "yaw": 0.0, "pitch": -7.0}
		return
	if level.dialog.open:
		var who: Node3D = boss3d if level.dialog.name_label.text == level.boss.info["who"] else bears[0]["bear"]
		var tall := 2.4 if who == boss3d else 1.0
		rig.fixed = {"at": Vector3(clampf(who.position.x, 5.0, 29.0), who.position.y + tall * 0.5 + 1.7, 0), "dist": 8.5 + tall * 1.6,
			"yaw": 13.0 if who == boss3d else -13.0, "pitch": -4.0, "pace": 2.4}
		return
	var a := minf(lo, boss3d.position.x) - 6.0
	var b := maxf(hi, boss3d.position.x) + 6.0
	var dist := clampf((b - a) / 2.0 / half, 20.5, wide)
	var room := dist * half - 1.6      # how far the picture reaches, with a bit of wall in it
	var x := clampf((a + b) / 2.0, minf(room, 17.0), maxf(34.0 - room, 17.0))
	var y := remap(dist, 20.5, wide, 4.3, 5.7)
	var top := 0.0
	for one in bears:
		top = maxf(top, one["bear"].position.y)
	if boss3d.visible:
		top = maxf(top, boss3d.position.y + 0.8)
	y = maxf(y, minf(top, 13.0) + 3.4 - dist * tan(deg_to_rad(CameraScript.FOV / 2.0)))     # wall climbers stay in view
	rig.fixed = {"at": Vector3(x, y, 0), "dist": dist, "yaw": (17.0 - x) * -0.5, "pitch": -6.5, "pace": 2.0}


## C, or pressing the right stick: the next camera. Returns its name.
func next_camera() -> String:
	Game.set_setting("cam", (int(Game.setting("cam")) + 1) % CameraScript.MODES.size())
	return CameraScript.MODES[Game.setting("cam")]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera") and not level.cinematic:
		Game.sfx("menu_move", 1.2)
		level.show_message(next_camera(), 0.8)


func goal_reached() -> void:
	rig.punch(6.0)
	for b in bears:
		b["bear"].cheer()
