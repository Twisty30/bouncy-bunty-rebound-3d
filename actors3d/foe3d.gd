extends Node3D
## A baddie, hazard or boss in 3D. The game places this node and writes what is going on
## (state, squash, facing...); everything that moves inside it is animated here from code:
## legs, wings, treads, eyes, brows, jaws, hats and moustaches.
## The origin is the bottom-centre, except for "spark" (its centre) and "icicle" (its tip).
##
## All the parts are rigid pieces from models/foes.glb and models/bosses.glb. Springs do the
## secondary motion, so a hit or a hard landing shakes whatever is loosely attached.

const Lite := preload("res://world3d/lite.gd")

const Mats := preload("res://actors3d/foe_mats.gd")

## Half the height (for rolling round the middle) and how far each one turns to the side.
const SHAPE := {
	"bot": [0.36, 38.0], "bigbot": [0.68, 38.0], "drill": [0.38, 35.0], "shooter": [0.5, 27.0],
	"bat": [0.33, 24.0], "ghost": [0.55, 34.0], "thwomp": [0.89, 0.0], "spark": [0.0, 0.0],
	"icicle": [0.42, 0.0], "jet": [0.17, 0.0], "arc": [1.2, 0.0], "chain_link": [0.0, 0.0],
	"chain_post": [0.0, 0.0],
	"clank": [1.15, 40.0], "drill_boss": [1.15, 36.0], "block": [1.44, 14.0], "flap": [0.86, 22.0],
}
const HIT_TIME := 0.28

# written by the game every frame
var facing := -1
var moving := 0.0
var state := "idle"
var state_t := 0.0
var squash := Vector2.ONE
var flash := false
var on := true
var power := 0.0
var furious := false
var spin := 0.0                 # counter-clockwise on screen
var talking := false
var aim := Vector3.ZERO         # what to look at, in world space (ZERO = nothing)
var anchor := Vector3.INF       # spark only: where its post is; set it and the chain is drawn too

var kind := "bot"
var theme := "grass"
var t := 0.0

var rig := Node3D.new()         # squash, roll, recoil
var body := Node3D.new()        # turning and nodding
var parts := {}                 # name -> Node3D
var rest := {}                  # name -> where it sits
var meshes: Array[MeshInstance3D] = []

# this frame's pose, filled in by the per-kind functions
var yaw := 0.0                  # extra turn, radians
var pitch := 0.0                # nod, + = forward
var lean := 0.0                 # tilt over the feet, + = towards screen left
var roll := 0.0                 # tilt round the middle
var shift := Vector3.ZERO
var puff := Vector3.ONE         # extra squash of my own
var glow := 0.0                 # what the lamps get
var turn_deg := 40.0

var _springs := {}              # name -> Vector2(value, speed)
var _was := Vector3.INF
var _vel := Vector3.ZERO
var _phase := 0.0
var _miles := 0.0
var _last_state := ""
var _hit_t := 9.0
var _flash := 0.0
var _heat := 0.0
var _sent := {}
var _blink := 1.5
var _look := Vector2.ZERO
var _faces := {}
var _poses := {}                # name -> [Vector3 value, Vector3 speed]
var _steam: Array = []          # GPUParticles3D, or CPUParticles3D on browsers and phones
var _dead := -1.0
var _bits := []
var _chain: Array[MeshInstance3D] = []
var _seed := 0.0
var _fresh := true


func setup(what: String, world := "grass") -> void:
	kind = what
	theme = world
	turn_deg = SHAPE.get(kind, [0.5, 40.0])[1]
	_seed = fmod(float(get_instance_id() % 1000) * 0.37, 7.0)
	t = _seed
	_blink = 0.6 + _seed * 0.4
	add_child(rig)
	rig.add_child(body)
	var swap: Dictionary = Mats.THEMES.get(kind + ":" + theme, {})
	for p in Mats.kit(kind):
		var node: Node3D
		if p["mesh"] != null:
			var m := MeshInstance3D.new()
			m.mesh = p["mesh"]
			for i in p["mats"].size():
				if swap.has(p["mats"][i]):
					m.set_surface_override_material(i, Mats.mat(swap[p["mats"][i]]))
				if p["mats"][i] in ["glass", "glass_tip"] or kind == "ghost":
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			meshes.append(m)
			node = m
		else:
			node = Node3D.new()
		node.name = p["name"]
		node.position = p["pos"]
		parts[p["name"]] = node
		rest[p["name"]] = p["pos"]
		(parts[p["parent"]] if parts.has(p["parent"]) else body).add_child(node)
	yaw = deg_to_rad(turn_deg) * facing
	_springs["yaw"] = Vector2(deg_to_rad(turn_deg) * facing, 0.0)
	match kind:
		"thwomp":
			parts["winter"].visible = theme == "snow"
			parts["grit"].visible = false
		"clank":
			_pipe("stack_l", Vector3(-0.10, 0.98, -0.12), Color(0.80, 0.82, 0.88), Color(0.28, 0.29, 0.36), 1.5)
			_pipe("stack_r", Vector3(0.10, 0.98, -0.12), Color(0.80, 0.82, 0.88), Color(0.28, 0.29, 0.36), 1.5)
		"drill_boss":
			_pipe("body", Vector3(-0.46, 0.98, -0.82), Color(0.72, 0.66, 0.60), Color(0.26, 0.21, 0.20), 1.4)
			_pipe("body", Vector3(0.46, 0.98, -0.82), Color(0.72, 0.66, 0.60), Color(0.26, 0.21, 0.20), 1.4)
		"block":
			parts["roar"].visible = false
			_pipe("body", Vector3(-0.8, 0.35, 0.7), Color(0.88, 0.96, 1.0), Color(0.60, 0.80, 0.96), -0.35)
			_pipe("body", Vector3(0.8, 0.35, 0.7), Color(0.88, 0.96, 1.0), Color(0.60, 0.80, 0.96), -0.35)
	_process(0.0)


## Load everything early (the first foe of a session costs about a tenth of a second).
static func warm_up(bosses := false) -> void:
	Mats.kit("bot")
	if bosses:
		Mats.kit("clank")


## One piece of a kit as a plain mesh, for a MultiMesh: mesh_of("chain_link").
static func mesh_of(what: String) -> Mesh:
	for p in Mats.kit(what):
		if p["mesh"] != null:
			return p["mesh"]
	return null


## Something hit it: a jolt through every loose part.
func hit() -> void:
	_hit_t = 0.0
	_kick("nod", -5.0)
	_kick("lean", -facing * 3.0)
	_kick("loose", 9.0)
	_kick("jaw", 8.0)


## Burst into pieces. The caller frees the node about 0.6 s later.
func die() -> void:
	if _dead >= 0.0:
		return
	_dead = 0.0
	_puffing(0.0)
	for m in meshes:
		if not m.is_visible_in_tree() or m.mesh == null:
			continue
		var at := m.global_transform
		var mid := at * m.mesh.get_aabb().get_center()
		m.top_level = true
		m.global_transform = at
		var out := mid - (global_position + Vector3(0, SHAPE[kind][0], 0))
		var big: float = clampf(SHAPE[kind][0], 0.35, 1.3)
		var go := (out / big * 2.6 + Vector3(randf_range(-1, 1), randf_range(1.6, 3.4), randf_range(0.2, 1.6))) * (1.2 + big * 1.6)
		_bits.append({"node": m, "from": at, "pivot": at.affine_inverse() * mid, "mid": mid, "vel": go,
			"axis": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), "turn": randf_range(6.0, 15.0)})


## A smoking pipe (or falling cold mist, when `up` is negative) for a boss.
func _pipe(part: String, at: Vector3, light: Color, shade: Color, up: float) -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_pipe_lite(part, at, light, shade, up)
		return
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, signf(up), 0)
	m.spread = 14.0 if up > 0.0 else 70.0
	m.initial_velocity_min = absf(up) * 0.7
	m.initial_velocity_max = absf(up) * 1.3
	m.gravity = Vector3(0, 0.5 * signf(up), 0)
	m.damping_min = 0.4
	m.damping_max = 0.8
	m.scale_min = 0.75
	m.scale_max = 1.25
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.30))
	grow.add_point(Vector2(1, 1.0))
	var tex := CurveTexture.new()
	tex.curve = grow
	m.scale_curve = tex
	p.process_material = m
	var quad := QuadMesh.new()
	quad.material = Mats.steam(light, shade)
	p.draw_pass_1 = quad
	p.amount = 18
	p.lifetime = 1.1
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -3, -3), Vector3(8, 8, 6))
	p.position = at
	parts[part].add_child(p)
	_steam.append(p)


## The same smoke without a particle shader, for browsers and phones.
func _pipe_lite(part: String, at: Vector3, light: Color, shade: Color, up: float) -> void:
	var p := CPUParticles3D.new()
	p.direction = Vector3(0, signf(up), 0)
	p.spread = 14.0 if up > 0.0 else 70.0
	p.initial_velocity_min = absf(up) * 0.7
	p.initial_velocity_max = absf(up) * 1.3
	p.gravity = Vector3(0, 0.5 * signf(up), 0)
	p.damping_min = 0.4
	p.damping_max = 0.8
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.9
	var quad := QuadMesh.new()
	quad.material = Mats.steam(light, shade)
	p.mesh = quad
	p.amount = 14
	p.lifetime = 1.1
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	parts[part].add_child(p)
	_steam.append(p)


## How hard the pipes are puffing, 0..1.
func _puffing(k: float) -> void:
	for p in _steam:
		p.emitting = k > 0.01
		if p is GPUParticles3D:
			p.amount_ratio = clampf(k, 0.05, 1.0)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if _dead >= 0.0:
		_fall_apart(delta)
		return
	t += delta
	_hit_t += delta
	if _fresh and delta > 0.0:      # appear already looking the right way
		_fresh = false
		_springs["yaw"] = Vector2(deg_to_rad(turn_deg) * facing, 0.0)
	if state != _last_state:
		_changed(_last_state)
		_last_state = state
	_measure(delta)
	yaw = 0.0
	pitch = 0.0
	lean = 0.0
	roll = 0.0
	shift = Vector3.ZERO
	puff = Vector3.ONE
	glow = power
	match kind:
		"bot": _bot(delta)
		"bigbot": _bigbot(delta)
		"drill": _drill(delta)
		"shooter": _shooter(delta)
		"bat": _bat(delta)
		"ghost": _ghost(delta)
		"thwomp": _thwomp(delta)
		"spark": _spark(delta)
		"icicle": _icicle(delta)
		"jet", "arc": _burner(delta)
		"clank": _clank(delta)
		"drill_boss": _sergeant(delta)
		"block": _block(delta)
		"flap": _baron(delta)
	_place(delta)
	_shine(delta)


## How fast the game is really moving us, for legs, treads and trailing tails.
func _measure(delta: float) -> void:
	if not is_inside_tree():
		return
	var at := global_position
	if _was == Vector3.INF or delta <= 0.0 or at.distance_to(_was) > 3.0:
		_was = at
		return
	var v := (at - _was) / delta
	_was = at
	_vel = _vel.lerp(v, 1.0 - exp(-14.0 * delta))


func _place(delta: float) -> void:
	var to := deg_to_rad(turn_deg) * facing + yaw
	var y := _spring("yaw", to, 150.0, 17.0, delta)
	var nod := _spring("nod", 0.0, 190.0, 13.0, delta)
	var lean2 := _spring("lean", 0.0, 170.0, 12.0, delta)
	body.basis = Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, pitch + nod)
	var s := Vector3(squash.x * puff.x, squash.y * puff.y, puff.z / maxf(0.35, sqrt(squash.x * squash.y) * squash.y))
	s.z = lerpf(1.0, s.z, 0.6) if puff.z == 1.0 else s.z
	var mid := Vector3(0, SHAPE[kind][0] * s.y, 0)
	var low := Transform3D(Basis(Vector3.BACK, lean + lean2), Vector3.ZERO) * Transform3D(Basis.from_scale(s), Vector3.ZERO)
	rig.transform = Transform3D(Basis(Vector3.BACK, roll + spin), mid + shift) * Transform3D(Basis.IDENTITY, -mid) * low


## Hit flash, red-hot lines and lamp power go to every piece, but only when they change.
func _shine(delta: float) -> void:
	_flash = 1.0 if flash else move_toward(_flash, 0.0, delta * 12.0)
	_heat = move_toward(_heat, 1.0 if furious else 0.0, delta * 1.6)
	_send("flash", _flash)
	_send("heat", _heat)
	_send("power", glow)


func _send(what: String, v: float) -> void:
	if absf(_sent.get(what, 0.0) - v) < 0.004:
		return
	_sent[what] = v
	for m in meshes:
		Lite.give(m, what, v)


func _fall_apart(delta: float) -> void:
	_dead += delta
	var k := clampf(1.0 - (_dead - 0.12) / 0.28, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var lit := clampf(1.0 - _dead / 0.10, 0.0, 1.0)
	for b in _bits:
		var m: MeshInstance3D = b["node"]
		b["vel"].y -= 17.0 * delta
		b["mid"] += b["vel"] * delta
		var turned := Basis(b["axis"], b["turn"] * _dead) * (b["from"] as Transform3D).basis
		turned = turned.scaled(Vector3.ONE * maxf(k, 0.001))
		m.global_transform = Transform3D(turned, b["mid"] - turned * b["pivot"])
		Lite.give(m, "flash", lit)
		m.visible = k > 0.002


# ------------------------------------------------------------------ small tools

## A damped spring by name: call it every frame with where it wants to be.
func _spring(key: String, target: float, stiff: float, damp: float, delta: float) -> float:
	var s: Vector2 = _springs.get(key, Vector2(target, 0.0))
	var n := int(ceilf(delta / 0.009))
	for i in n:
		var h := delta / n
		s.y += ((target - s.x) * stiff - s.y * damp) * h
		s.x += s.y * h
	_springs[key] = s
	return s.x


## The same for a whole joint: springs a part's rotation toward `to` (radians round x, y, z).
func _joint(part: String, to: Vector3, stiff: float, damp: float, delta: float) -> void:
	var s: Array = _poses.get(part, [to, Vector3.ZERO])
	var n := int(ceilf(delta / 0.009))
	for i in n:
		var h := delta / n
		s[1] += ((to - s[0]) * stiff - s[1] * damp) * h
		s[0] += s[1] * h
	_poses[part] = s
	parts[part].rotation = s[0]


## Left and right joints as mirror images.
func _pair(part: String, right: Vector3, left: Vector3, stiff: float, damp: float, delta: float) -> void:
	_joint(part + "_r", right, stiff, damp, delta)
	_joint(part + "_l", Vector3(left.x, -left.y, -left.z), stiff, damp, delta)


func _kick(key: String, speed: float) -> void:
	var s: Vector2 = _springs.get(key, Vector2.ZERO)
	s.y += speed
	_springs[key] = s


func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## 0 most of the time, with a quick close now and then.
func _blinking(delta: float) -> float:
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.6, 4.2) if randf() > 0.2 else 0.22
	return 1.0 - clampf(absf(_blink - 0.07) / 0.07, 0.0, 1.0)


## Direction to the target as seen by the face: x to its left/right, y up/down, about -1..1.
func _looking(from: String, delta: float, idle := Vector2.ZERO) -> Vector2:
	var want := idle
	if aim != Vector3.ZERO and is_inside_tree():
		var n: Node3D = parts.get(from, body)
		var d := (body.global_transform.basis.orthonormalized().inverse() * (aim - n.global_position)).normalized()
		want = Vector2(clampf(d.x * 1.1, -1, 1), clampf(d.y * 1.2, -1, 1)) if d.z > -0.5 else Vector2(signf(d.x), d.y)
	_look = _look.lerp(want, 1.0 - exp(-9.0 * delta))
	return _look


## Draw the eyes on every visor panel in `names`.
func _eyes(names: Array, open: float, angry: float, look: Vector2, mode := 0, color := Color(0.35, 0.9, 1.0), bright := 1.0, shake := 0.0, delta := 0.016) -> void:
	var was: Vector2 = _faces.get(names[0], Vector2(1.0, 0.0))
	var now_open := lerpf(was.x, open, 1.0 - exp(-30.0 * delta))
	var now_angry := lerpf(was.y, angry, 1.0 - exp(-14.0 * delta))
	_faces[names[0]] = Vector2(now_open, now_angry)
	for i in names.size():
		var m: MeshInstance3D = parts[names[i]]
		var side := 1.0
		if str(names[i]).ends_with("_l"):
			side = -1.0
		Lite.give(m, "face_a", Vector4(now_open, now_angry * side, look.x, look.y))
		Lite.give(m, "face_b", Vector4(mode, bright, shake, 0.0))
		Lite.give(m, "tint", color)


## Two stubby legs under a waddling body. Returns the step phase.
func _march(delta: float, stride: float, swing: float, up: float, tilt := 0.05) -> float:
	var speed := maxf(absf(_vel.x), moving * stride * 3.0)
	var amount := clampf(speed / (stride * 2.0), 0.0, 1.0)
	_phase += speed / stride * PI * 0.5 * delta
	for i in 2:
		var leg: Node3D = parts[["leg_l", "leg_r"][i]]
		var q := _phase + i * PI
		var home: Vector3 = rest[["leg_l", "leg_r"][i]]
		leg.rotation.x = -sin(q) * swing * amount
		leg.position = home + Vector3(0, maxf(cos(q), 0.0) * up * amount, sin(q) * stride * 0.32 * amount)
	lean += sin(_phase) * tilt * amount
	shift.y += absf(cos(_phase)) * up * 0.35 * amount
	return amount


func _changed(from: String) -> void:
	match kind:
		"clank":
			if from == "jump":
				_kick("nod", 5.0)
				_kick("jaw", 14.0)
				_kick("loose", 14.0)
				_kick("hat", 2.4)
			elif state == "stunned":
				_kick("nod", -8.0)
				_kick("loose", 16.0)
				_kick("hat", 3.0)
		"drill_boss":
			if from == "erupt" or state == "stunned":
				_kick("nod", 4.0)
				_kick("loose", 14.0)
		"block":
			if from == "slam":
				_kick("loose", 12.0)
		"flap":
			if from == "swoop":
				_kick("loose", 8.0)
		"bigbot":
			if state == "charge":
				_kick("nod", 3.0)
			elif state == "rest":
				_kick("nod", -7.0)
				_kick("loose", 12.0)
		"shooter":
			if from == "warn" and state == "idle":
				_kick("gun", -7.0)
				_kick("nod", -4.0)
				_kick("loose", 6.0)
		"thwomp":
			if state == "rest":
				_kick("loose", 6.0)
		"icicle":
			if state == "idle" and from == "gone":
				_springs["grow"] = Vector2(0.0, 0.0)


# ------------------------------------------------------------------ the small ones

const BOT_EYES := Color(0.35, 0.92, 1.0)


func _bot(delta: float) -> void:
	var amt := _march(delta, 0.30, 0.75, 0.05, 0.075)
	pitch = 0.07 * amt + sin(t * 2.2) * 0.012
	puff.y = 1.0 + sin(t * 4.4) * 0.012 * (1.0 - amt) + absf(cos(_phase)) * 0.03 * amt
	parts["key"].rotation.z += delta * (2.2 + 5.5 * amt)
	# the antenna lags behind whatever the body does
	var sway := _spring("sway", -_vel.x * facing * 0.10 + sin(_phase * 2.0) * 0.10 * amt, 130.0, 6.0, delta)
	var loose := _spring("loose", 0.0, 260.0, 7.0, delta)
	parts["antenna"].rotation = Vector3(-sway + loose * 0.12, 0, sin(t * 3.0) * 0.04 + sin(_phase) * 0.12 * amt)
	glow = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 5.0))
	var look := _looking("face", delta, Vector2(sin(t * 0.7 + _seed) * 0.5 * (1.0 - amt), 0.05))
	var hurt := _hit_t < HIT_TIME
	_eyes(["face"], 1.0 - _blinking(delta), 0.12, look, 4 if hurt else 0, BOT_EYES, 1.0, 1.0 if hurt else 0.0, delta)


func _bigbot(delta: float) -> void:
	var amt := 0.0
	var red := 0.0
	var brow := 0.0
	var jaw := 0.03 + sin(t * 1.9) * 0.015
	var open := 1.0 - _blinking(delta)
	var mode := 0
	match state:
		"warn":
			# paws the ground like a bull: head down, eyes go red, everything rattles
			var k := _ease(state_t / 0.22)
			pitch = 0.20 * k
			shift = Vector3(-facing * 0.10 * k + sin(state_t * 62.0) * 0.022, 0, 0)
			puff = Vector3(1.0 + 0.05 * k, 1.0 - 0.08 * k, 1.0)
			red = k
			brow = k
			jaw = 0.10 * k
			var paw := fposmod(state_t * 4.4, 1.0)
			parts["leg_r"].rotation.x = 0.55 * sin(paw * TAU)
			parts["leg_r"].position = rest["leg_r"] + Vector3(0, maxf(0.0, cos(paw * TAU)) * 0.10, -0.12 * sin(paw * TAU))
			parts["leg_l"].rotation.x = 0.0
			parts["leg_l"].position = rest["leg_l"]
			_kick("loose", sin(state_t * 70.0) * 90.0 * delta)
		"charge":
			amt = _march(delta, 0.85, 0.85, 0.13, 0.05)
			pitch = 0.27 + sin(_phase * 2.0) * 0.04
			shift.y += 0.02
			red = 1.0
			brow = 1.0
			jaw = 0.22 + sin(state_t * 40.0) * 0.03
			puff = Vector3(1.0, 0.96, 1.05)
		"rest":
			# out of breath
			var k := 1.0 - _ease(state_t / 0.9)
			var pant := sin(state_t * 15.0)
			pitch = 0.05 - 0.10 * k
			jaw = 0.24 * k + 0.10 * pant * k
			puff = Vector3(1.0 - pant * 0.018, 1.0 + pant * 0.03, 1.0)
			brow = -0.8 * k
			red = 0.0
			open = 0.55 + 0.25 * (1.0 - k)
			_rest_legs(delta)
		"hurt":
			_rest_legs(delta)
			brow = -1.0
			mode = 1
			jaw = 0.25
		_:
			amt = _march(delta, 0.52, 0.55, 0.085, 0.055)
			pitch = 0.03 * amt
			puff.y = 1.0 + sin(t * 3.4) * 0.010
	if _hit_t < HIT_TIME:
		mode = 1
	var jw := _spring("jaw", jaw, 260.0, 15.0, delta)
	parts["jaw"].rotation.x = jw
	var br := _spring("brow", brow, 220.0, 18.0, delta)
	parts["brow"].position = rest["brow"] + Vector3(0, -0.035 * br, 0.01 * br)
	parts["brow"].rotation.x = 0.12 * br
	var loose := _spring("loose", 0.0, 420.0, 9.0, delta)
	var shake := (sin(t * 47.0) * 0.02 + sin(_phase * 2.0) * 0.05) * (0.25 + amt + red)
	parts["pipe_l"].rotation = Vector3(loose * 0.05 + shake * 0.5, 0, loose * 0.04 + shake)
	parts["pipe_r"].rotation = Vector3(loose * 0.05 - shake * 0.4, 0, -loose * 0.04 + shake)
	var look := _looking("eye_r", delta, Vector2(0.0, 0.0)) * 0.6
	var c := Color(0.75, 0.96, 1.0).lerp(Color(1.0, 0.10, 0.05), _spring("red", red, 160.0, 24.0, delta))
	_eyes(["eye_l", "eye_r"], open * (1.0 - 0.25 * maxf(br, 0.0)), 0.75 * maxf(br, 0.0) - 0.6 * maxf(-br, 0.0), look, mode, c, 0.9 + red * 0.8, 0.0, delta)


func _rest_legs(delta: float) -> void:
	for n in ["leg_l", "leg_r"]:
		parts[n].rotation.x = lerpf(parts[n].rotation.x, 0.0, 1.0 - exp(-12.0 * delta))
		parts[n].position = parts[n].position.lerp(rest[n], 1.0 - exp(-12.0 * delta))


func _drill(delta: float) -> void:
	var speed := maxf(absf(_vel.x), moving * 1.1)
	_miles += speed * delta
	for n in ["track_l", "track_r"]:
		Lite.give((parts[n] as MeshInstance3D), "flow", Vector4(_miles / 1.5 * 14.0, 0, 0, 0))
	parts["bit"].rotation.y -= delta * (13.0 + 4.0 * sin(t * 1.3))
	var hum := sin(t * 61.0) * 0.006
	parts["body"].position = rest["body"] + Vector3(hum, absf(sin(t * 9.0)) * 0.008, 0)
	var rock := _spring("rock", clampf(-_vel.x * facing * 0.05, -0.12, 0.12), 90.0, 6.0, delta)
	parts["body"].rotation = Vector3(-rock + sin(t * 2.6) * 0.015, 0, sin(t * 8.5) * 0.02)
	pitch = 0.05
	var loose := _spring("loose", 0.0, 260.0, 9.0, delta)
	parts["bit"].rotation.x = loose * 0.05
	var hurt := _hit_t < HIT_TIME
	var look := _looking("face", delta, Vector2(sin(t * 0.8 + _seed) * 0.3, 0.0))
	_eyes(["face"], 1.0 - _blinking(delta), 0.75, look, 4 if hurt else 0, Color(1.0, 0.72, 0.16), 1.0, 1.0 if hurt else 0.0, delta)


func _shooter(delta: float) -> void:
	var warn := state == "warn"
	var k := _ease(state_t / 0.40) if warn else 0.0
	var fire := maxf(k, clampf(power, 0.0, 1.0))
	glow = _spring("fire", fire * 1.3, 240.0, 26.0, delta)
	var breathe := sin(t * 2.6)
	puff = Vector3(1.0 - breathe * 0.012, 1.0 + breathe * 0.018, 1.0)
	if warn:
		puff = Vector3(1.0 + 0.10 * k, 1.0 - 0.10 * k, 1.0)
		shift.x = sin(state_t * 66.0) * 0.012 * k
		pitch = -0.10 * k
	var gun := _spring("gun", -0.10 * k, 300.0, 15.0, delta)
	parts["gun"].position = rest["gun"] + Vector3(0, 0.012 * breathe, gun)
	parts["gun"].rotation.x = gun * 0.9
	var loose := _spring("loose", 0.0, 240.0, 6.0, delta)
	parts["head"].position = rest["head"] + Vector3(0, 0.012 * breathe + 0.01 * loose * 0.3, 0)
	parts["head"].rotation = Vector3(loose * 0.03, 0, sin(t * 1.3) * 0.04)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		parts[["feeler_l", "feeler_r"][i]].rotation = Vector3(loose * 0.09 + sin(t * 3.1 + i) * 0.10, 0, s * (-0.05 + sin(t * 2.3 + i * 2.0) * 0.10 - 0.35 * k))
	# the eye really turns to look at its target
	var look := _looking("eyeball", delta, Vector2(sin(t * 0.9) * 0.4, 0.05 * sin(t * 1.7)))
	parts["eyeball"].rotation = Vector3(-look.y * 0.55, look.x * 0.62, 0)
	var hurt := _hit_t < HIT_TIME
	var shut := 1.0 if hurt else _blinking(delta)
	var lid := _spring("lid", lerpf(lerpf(46.0, 62.0, k), -2.0, shut), 900.0, 48.0, delta)
	parts["lid_top"].rotation = Vector3(deg_to_rad(-lid - look.y * 14.0), 0, 0)
	parts["lid_low"].rotation = Vector3(deg_to_rad(lid * 1.15 - look.y * 10.0), 0, 0)
	var shout := maxf(k, 1.0 if hurt else 0.0)
	parts["mouth"].scale = parts["mouth"].scale.lerp(Vector3(lerpf(1.0, 0.8, shout), lerpf(0.75, 1.9, shout), 1.0), 1.0 - exp(-20.0 * delta))
	for i in 2:
		parts[["leg_l", "leg_r"][i]].rotation.x = 0.0


func _bat(delta: float) -> void:
	_phase += delta * 19.0
	# quick down-stroke, slower lift
	var q := _phase + 0.45 * sin(_phase)
	var flap := sin(q)
	var late := sin(q - 1.0)
	shift.y = -late * 0.055 - flap * 0.02
	var speed := clampf(_vel.x, -3.0, 3.0)
	lean = _spring("bank", -speed * 0.09, 60.0, 9.0, delta)
	pitch = 0.10 + 0.04 * flap
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var n: String = ["l", "r"][i]
		parts["wing_" + n].rotation = Vector3(-0.18 * cos(q), s * -0.12 * late, s * (0.10 + 0.72 * flap))
		parts["tip_" + n].rotation = Vector3(0, s * -0.20 * late, s * (-0.12 + 0.62 * late))
		parts["ear_" + n].rotation.z = s * (sin(t * 5.0 + i) * 0.05 + late * 0.10)
		parts["foot_" + n].rotation = Vector3(0.35 - speed * facing * 0.10 + late * 0.18, 0, 0)
	parts["body"].scale = Vector3(1.0 - 0.02 * late, 1.0 + 0.035 * late, 1.0)
	var hurt := _hit_t < HIT_TIME
	var look := _looking("face", delta, Vector2(sin(t * 0.8) * 0.3, -0.05))
	_eyes(["face"], 1.0 - _blinking(delta), 0.35, look, 4 if hurt else 0, Color(1.0, 0.93, 0.72), 0.95, 1.0 if hurt else 0.0, delta)


func _ghost(delta: float) -> void:
	var hurt := state == "hurt" or _hit_t < HIT_TIME
	shift.y = sin(t * 2.4) * 0.045
	lean = _spring("bank", clampf(-_vel.x * 0.10, -0.35, 0.35), 40.0, 7.0, delta)
	var puffed := sin(t * 2.4 + 1.2) * 0.03
	puff = Vector3(1.0 - puffed, 1.0 + puffed, 1.0)
	# the tail drags behind, in the body's own axes
	var back := body.basis.inverse() * Vector3(-_vel.x * 0.24, -_vel.y * 0.10, -0.05)
	var fx := _spring("tail_x", clampf(back.x, -0.6, 0.6), 38.0, 6.5, delta)
	var fz := _spring("tail_z", clampf(back.z, -0.6, 0.6), 38.0, 6.5, delta)
	var fy := _spring("tail_y", clampf(back.y, -0.2, 0.3), 50.0, 8.0, delta)
	Lite.give((parts["body"] as MeshInstance3D), "flow", Vector4(fx, fy, fz, _seed))
	var shut := 0.85 if hurt else _blinking(delta)
	var look := _looking("mouth", delta, Vector2(0.0, sin(t) * 0.2))
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var n: String = ["l", "r"][i]
		parts["eye_" + n].scale = Vector3(1.0 + 0.3 * shut, 1.0 - 0.8 * shut, 1.0)
		parts["pupil_" + n].scale = Vector3.ONE * (1.0 - shut)
		parts["pupil_" + n].position = rest["pupil_" + n] + Vector3(look.x * 0.022, look.y * 0.030, 0.0)
		var reach := 0.35 if aim != Vector3.ZERO else 0.0
		parts["arm_" + n].rotation = Vector3(-0.35 * reach + sin(t * 2.7 + i * 1.3) * 0.18, 0, s * (0.30 * reach + sin(t * 2.1 + i) * 0.22 + (0.8 if hurt else 0.0)))
	var wide := 1.7 if hurt else 1.0 + 0.18 * sin(t * 1.9)
	parts["mouth"].scale = parts["mouth"].scale.lerp(Vector3(1.0, wide, 1.0), 1.0 - exp(-14.0 * delta))


func _thwomp(delta: float) -> void:
	# a lump of metal does not squash as much as a bear does
	var soft := Vector2.ONE.lerp(squash, 0.45)
	puff = Vector3(soft.x / squash.x, soft.y / squash.y, 1.0)
	var mad := 0.0
	var teeth := false
	var fire := 0.0
	var open := 1.0 - 0.9 * _blinking(delta)
	var look := _looking("calm", delta, Vector2(sin(t * 0.6 + _seed) * 0.6, -0.3))
	match state:
		"warn":
			var k := _ease(state_t / 0.12)
			shift = Vector3(sin(state_t * 70.0) * 0.075, 0.10 * _ease(state_t / 0.32), 0)
			mad = k
			teeth = true
			fire = 1.2 * k
			open = 1.15
		"fall":
			mad = 1.0
			teeth = true
			fire = 1.2
			puff.y *= 1.07
			puff.x *= 0.97
			look = Vector2(0, -1)
		"rest":
			mad = 1.0
			teeth = true
			fire = 0.6 * (1.0 - _ease(state_t / 0.6))
		"rise":
			# hauling itself back up
			mad = -0.6
			lean = sin(state_t * 5.0) * 0.022
			shift.x = sin(state_t * 31.0) * 0.006
			look = Vector2(0, 0.8)
		_:
			shift.y = sin(t * 1.7) * 0.02
			lean = sin(t * 1.1 + _seed) * 0.012
	glow = fire
	yaw = _spring("peek", clampf(look.x, -1, 1) * 0.10, 30.0, 8.0, delta)
	parts["grit"].visible = teeth
	parts["calm"].visible = not teeth
	var m := _spring("brow", mad, 300.0, 19.0, delta)
	var loose := _spring("loose", 0.0, 300.0, 10.0, delta)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var n: String = ["l", "r"][i]
		parts["brow_" + n].rotation.z = s * (0.10 + 0.30 * m)
		parts["brow_" + n].position = rest["brow_" + n] + Vector3(-s * 0.03 * maxf(m, 0.0), -0.055 * m + 0.01 * loose + sin(t * 0.9 + i) * 0.008, 0.02 * maxf(m, 0.0))
		parts["eye_" + n].position = rest["eye_" + n] + Vector3(look.x * 0.055, look.y * 0.04, 0)
		parts["eye_" + n].scale = Vector3(1.0, clampf(open, 0.08, 1.2) * (1.0 - 0.12 * maxf(m, 0.0)), 1.0)
	if teeth:
		parts["grit"].scale = Vector3(1.0 + 0.03 * sin(t * 50.0) * fire, 1.0 + loose * 0.02, 1.0)


func _spark(delta: float) -> void:
	parts["spikes"].rotation.z -= delta * 5.0
	parts["ball"].rotation = Vector3(sin(t * 3.0) * 0.16, sin(t * 2.3) * 0.30, sin(t * 4.1) * 0.12)
	var beat := 0.5 + 0.5 * sin(t * 6.0)
	glow = maxf(power, 0.25 + 0.4 * beat)
	if anchor != Vector3.INF:
		_hang()


## The chain between the ball and its post, link by link (world space).
func _hang() -> void:
	if _chain.is_empty():
		var link := mesh_of("chain_link")
		for i in 7:
			var m := MeshInstance3D.new()
			m.mesh = link
			m.top_level = true
			add_child(m)
			_chain.append(m)
		for p in Mats.kit("chain_post"):
			var hub := MeshInstance3D.new()
			hub.mesh = p["mesh"]
			hub.top_level = true
			add_child(hub)
			_chain.append(hub)
	var d := global_position - anchor
	var far := maxf(d.length(), 0.01)
	var x := d / far
	var hub2: MeshInstance3D = _chain[-1]
	hub2.global_transform = Transform3D(Basis.IDENTITY, anchor)
	var count := _chain.size() - 1
	for i in count:
		var at := anchor + d * ((i + 0.75) / (count + 1.0))
		var b := Basis(x, Vector3.BACK.cross(x), Vector3.BACK)
		b = b * Basis(Vector3.RIGHT, PI * 0.5 * (i % 2) + 0.35)
		_chain[i].global_transform = Transform3D(b.scaled_local(Vector3(far / 1.9, 1, 1)), at)


func _icicle(delta: float) -> void:
	parts["ice"].visible = state != "gone"
	var grow := _spring("grow", 1.0, 60.0, 11.0, delta)
	puff = Vector3.ONE * clampf(grow, 0.02, 1.2)
	match state:
		"warn":
			var k := _ease(state_t / 0.3)
			shift = Vector3(sin(state_t * 60.0) * 0.05, -0.03 * k, 0)
			roll = sin(state_t * 47.0) * 0.07 * k
			glow = k
		"fall":
			var k := _ease(state_t / 0.18)
			puff = Vector3(1.0 - 0.14 * k, 1.0 + 0.16 * k, 1.0 - 0.14 * k)
			glow = 0.6
		_:
			roll = sin(t * 1.3 + _seed) * 0.012


## Fire jets and tesla posts: they only heat up and hum.
func _burner(delta: float) -> void:
	var want := 1.4 if on else clampf(power, 0.0, 1.0) * 0.85
	if not on and power > 0.0 and kind == "arc":
		want *= 0.35 + 0.65 * float(fmod(t, 0.1) < 0.05)
	glow = _spring("lit", want, 120.0 if want > glow else 30.0, 20.0, delta)
	var hum := sin(t * 83.0) * 0.004 * glow
	if kind == "jet":
		parts["base"].rotation.z = hum * 1.5
		parts["ring"].position = rest["ring"] + Vector3(hum, 0, 0)
	else:
		parts["post_l"].rotation.z = hum * 0.5
		parts["post_r"].rotation.z = -hum * 0.5


# ------------------------------------------------------------------ the bosses

const RED_EYE := Color(1.0, 0.10, 0.04)


## A jaw that chatters while a boss is speaking.
func _chatter() -> float:
	if not talking:
		return 0.0
	return clampf(0.35 + 0.65 * sin(t * 17.0) * sin(t * 6.3 + 1.0) + 0.25 * sin(t * 29.0), 0.0, 1.0)


## Captain Clank: a steamboat with fists. Marches, charges like a locomotive, belly-flops.
func _clank(delta: float) -> void:
	var amt := 0.0
	var red := 0.35 if furious else 0.0
	var brow := 0.35 + (0.35 if furious else 0.0)
	var jaw := 0.02 + 0.015 * sin(t * 1.7)
	var open := 1.0 if state in ["charge_warn", "charge", "jump_warn", "jump"] else 1.0 - _blinking(delta)
	var mode := 0
	var steam := 0.25 + (0.5 if furious else 0.0)
	var hat := 0.0
	var arm_r := Vector3(0.05, 0, 0.08)
	var arm_l := arm_r
	var fore_r := Vector3(-0.15, 0, 0)
	var fore_l := fore_r
	var stiff := 90.0
	var breathe := sin(t * 2.1)
	match state:
		"charge_warn":
			# winds up like a bull: rocks back, one boot scrapes, the eye goes red
			var k := _ease(state_t / 0.35)
			pitch = -0.16 * k
			shift = Vector3(sin(state_t * 58.0) * 0.035 * k, 0, 0)
			puff = Vector3(1.0 + 0.04 * k, 1.0 - 0.06 * k, 1.0)
			red = maxf(red, k)
			brow = 1.0
			jaw = 0.10 * k
			steam = 1.0
			arm_r = Vector3(0.85 * k, 0, 0.35 * k)
			arm_l = arm_r
			fore_r = Vector3(-1.25 * k, 0, 0)
			fore_l = fore_r
			var paw := state_t * 4.0 * TAU
			parts["leg_r"].rotation.x = 0.40 * sin(paw) * k
			parts["leg_r"].position = rest["leg_r"] + Vector3(0, maxf(0.0, cos(paw)) * 0.16, -0.22 * sin(paw)) * k
			_kick("loose", sin(state_t * 66.0) * 130.0 * delta)
		"charge":
			# head down, boots drumming, the arms go round like coupling rods
			amt = _march(delta, 1.7, 0.80, 0.22, 0.03)
			pitch = 0.30 + sin(_phase * 2.0) * 0.03
			red = 1.0
			brow = 1.0
			jaw = 0.20 + 0.05 * sin(state_t * 45.0)
			steam = 1.0
			hat = -0.22
			var a := state_t * 26.0
			arm_r = Vector3(-0.75 + 0.55 * sin(a), 0, 0.18)
			arm_l = Vector3(-0.75 - 0.55 * sin(a), 0, 0.18)
			fore_r = Vector3(-0.35 + 0.45 * cos(a), 0, 0)
			fore_l = Vector3(-0.35 - 0.45 * cos(a), 0, 0)
			stiff = 420.0
		"jump_warn":
			var k := _ease(state_t / 0.25)
			pitch = 0.18 * k
			brow = 0.9
			arm_r = Vector3(1.0 * k, 0, 0.45 * k)
			arm_l = arm_r
			fore_r = Vector3(-0.7 * k, 0, 0)
			fore_l = fore_r
			hat = 0.05
			_rest_legs(delta)
		"jump":
			# arms thrown up on the way up, fists together on the way down
			var up := 1.0 - _ease((state_t - 0.35) / 0.3)
			pitch = lerpf(0.28, -0.14, up)
			puff = Vector3(0.94, 1.08, 0.96).lerp(Vector3.ONE, 1.0 - up)
			arm_r = Vector3(-2.5, 0, 0.35).lerp(Vector3(-2.75, 0, -0.18), 1.0 - up)
			arm_l = arm_r
			fore_r = Vector3(-0.3, 0, 0)
			fore_l = fore_r
			jaw = 0.32
			brow = 0.8
			red = maxf(red, 0.6)
			hat = 0.10 * (1.0 - up)
			parts["hat"].position = parts["hat"].position.lerp(rest["hat"] + Vector3(0, 0.20 * (1.0 - up), 0), 1.0 - exp(-14.0 * delta))
			for i in 2:
				var n: String = ["leg_l", "leg_r"][i]
				parts[n].rotation.x = lerpf(parts[n].rotation.x, 0.45 * (1.0 if i == 0 else 0.7), 1.0 - exp(-10.0 * delta))
				parts[n].position = parts[n].position.lerp(rest[n] + Vector3(0, 0.10, 0), 1.0 - exp(-10.0 * delta))
			stiff = 220.0
		"stunned":
			# sees stars: hat over the eye, jaw on the floor, arms like wet noodles
			var r := t * 4.2
			lean = sin(r) * 0.11
			pitch = -0.10 + cos(r) * 0.08
			mode = 2
			jaw = 0.42 + 0.06 * sin(t * 7.0)
			brow = -1.0
			steam = 0.08
			red = 0.0
			hat = 0.42
			arm_r = Vector3(0.20 + sin(r) * 0.25, 0, 0.05 + 0.10 * cos(r))
			arm_l = Vector3(0.20 - sin(r) * 0.25, 0, 0.05 - 0.10 * cos(r))
			fore_r = Vector3(0.75, 0, 0)
			fore_l = fore_r
			stiff = 36.0
			_rest_legs(delta)
		"dying":
			mode = 1
			jaw = 0.38 + 0.12 * sin(t * 30.0)
			brow = -1.0
			steam = 1.0
			shift.x = sin(t * 70.0) * 0.05
			arm_r = Vector3(-1.4 + sin(t * 23.0) * 0.7, 0, 0.7)
			arm_l = Vector3(-1.4 + cos(t * 21.0) * 0.7, 0, 0.7)
			hat = 0.3 * sin(t * 13.0)
			_kick("loose", sin(t * 60.0) * 200.0 * delta)
		"rest":
			pitch = 0.09
			puff = Vector3(1.0 - 0.012 * sin(t * 9.0), 1.0 + 0.022 * sin(t * 9.0), 1.0)
			arm_r = Vector3(-0.15, 0, 0.30)
			arm_l = arm_r
			fore_r = Vector3(0.25, 0, 0)
			fore_l = fore_r
			jaw = 0.10 + 0.05 * sin(t * 9.0)
			steam = 0.6
			_rest_legs(delta)
		_:
			amt = _march(delta, 0.95, 0.42, 0.15, 0.055)
			pitch = 0.04 * amt + 0.012 * breathe
			puff = Vector3(1.0 - 0.006 * breathe, 1.0 + 0.010 * breathe, 1.0)
			arm_r = Vector3(0.05 + sin(_phase) * 0.55 * amt, 0, 0.08 + 0.02 * breathe)
			arm_l = Vector3(0.05 - sin(_phase) * 0.55 * amt, 0, 0.08 + 0.02 * breathe)
			fore_r = Vector3(-0.20 - 0.25 * amt * maxf(0.0, -sin(_phase)), 0, 0)
			fore_l = Vector3(-0.20 - 0.25 * amt * maxf(0.0, sin(_phase)), 0, 0)
	if talking:
		# shakes a fist to make the point
		var beat := 0.5 + 0.5 * sin(t * 2.3)
		arm_r = arm_r.lerp(Vector3(-1.55 + 0.22 * sin(t * 13.0), 0, 0.30), _ease(beat * 1.6 - 0.4))
		fore_r = fore_r.lerp(Vector3(-1.15, 0, 0), _ease(beat * 1.6 - 0.4))
		jaw = 0.03 + 0.30 * _chatter()
		pitch += 0.03 * sin(t * 6.1)
	if _hit_t < HIT_TIME and mode == 0:
		mode = 1
		brow = -0.6
	_pair("arm", arm_r, arm_l, stiff, sqrt(stiff) * 1.35, delta)
	_pair("fore", fore_r, fore_l, stiff * 1.2, sqrt(stiff) * 1.25, delta)
	parts["jaw"].rotation.x = _spring("jaw", jaw, 260.0, 14.0, delta)
	var br := _spring("brow", brow, 220.0, 18.0, delta)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var n: String = ["brow_l", "brow_r"][i]
		parts[n].rotation.z = s * (0.02 + 0.24 * br)
		parts[n].position = rest[n] + Vector3(0, -0.075 * br + (0.05 * sin(t * 1.3) if i == 0 and br < 0.6 else 0.0), 0)
	var loose := _spring("loose", 0.0, 380.0, 8.0, delta)
	var rattle := (sin(t * 43.0) * 0.012 + sin(_phase * 2.0) * 0.03 * amt) * (0.4 + steam)
	parts["stack_l"].rotation = Vector3(loose * 0.025 + rattle, 0, loose * 0.02 + rattle)
	parts["stack_r"].rotation = Vector3(loose * 0.025 - rattle, 0, -loose * 0.02 + rattle)
	var tip := _spring("hat", hat, 120.0, 8.0, delta)
	parts["hat"].rotation = Vector3(tip + 0.10 * sin(_phase * 2.0) * amt * 0.3, 0, -0.16 - tip * 0.35 + loose * 0.01)
	if state != "jump":
		parts["hat"].position = parts["hat"].position.lerp(rest["hat"] + Vector3(0, absf(loose) * 0.012, tip * 0.25), 1.0 - exp(-22.0 * delta))
	var c := (Color(1.0, 0.52, 0.10) if furious else Color(0.55, 0.93, 1.0)).lerp(RED_EYE, _spring("red", red, 140.0, 22.0, delta))
	var look := _looking("eye", delta, Vector2(sin(t * 0.6) * 0.3, 0.0))
	_eyes(["eye"], open * (1.0 - 0.12 * maxf(br, 0.0)), 0.4 * maxf(br, 0.0), look * 0.7, mode, c, 1.0 + red * 0.5, 0.0, delta)
	_eyes(["eye2"], open * (0.62 if mode == 0 else 1.0), -0.5 * maxf(br, 0.0), look * 0.5, mode, c, 0.75, 0.0, delta)
	parts["monocle"].rotation.z = loose * 0.01
	glow = maxf(power, red * 1.2)
	_puffing(steam)


## The Drill Sergeant: struts on his tracks, dives in head first, comes up spinning.
func _sergeant(delta: float) -> void:
	var speed := _vel.x * facing
	var red := 0.35 if furious else 0.0
	var brow := 0.6 + (0.3 if furious else 0.0)
	var jaw := 0.02
	var open := 1.0 if state in ["dig", "erupt", "spin_warn", "spin"] else 1.0 - _blinking(delta)
	var mode := 0
	var whirl := 5.0 + (4.0 if furious else 0.0)
	var steam := 0.2 + (0.5 if furious else 0.0)
	var arm_r := Vector3(0.0, 0, 0.12)
	var arm_l := arm_r
	var fore_r := Vector3(-0.10, 0, 0)
	var fore_l := fore_r
	var stiff := 90.0
	var droop := 0.0
	var hat := 0.0
	var beat := sin(t * 5.2)
	var amt := clampf(maxf(absf(_vel.x) / 1.4, moving), 0.0, 1.0)
	_miles += maxf(absf(_vel.x), moving * 1.4) * delta * (1.0 if speed >= 0.0 else -1.0)
	match state:
		"dig":
			# hops, flips over and screws himself into the ground
			var k := clampf(state_t / 0.17, 0.0, 1.0)
			roll = -facing * PI * _ease(k)
			shift.y = 0.75 * sin(PI * minf(k, 1.0) * 0.5) * (1.0 - 0.8 * _ease((state_t - 0.17) / 0.3))
			yaw = -facing * maxf(0.0, state_t - 0.10) * 16.0
			_springs["yaw"] = Vector2(deg_to_rad(turn_deg) * facing + yaw, 0.0)
			whirl = 46.0
			puff = Vector3(0.94, 1.06, 0.94)
			arm_r = Vector3(0.2, 0, 1.5)
			arm_l = arm_r
			brow = 1.0
			red = 0.8
			jaw = 0.25
			stiff = 260.0
		"under", "erupt_warn":
			whirl = 46.0
			roll = 0.0
		"erupt":
			# corkscrews out of the floor, then throws his arms wide
			var k := _ease(state_t / 0.65)
			yaw = facing * TAU * 2.0 * (1.0 - k)
			_springs["yaw"] = Vector2(deg_to_rad(turn_deg) * facing + yaw, 0.0)
			whirl = lerpf(50.0, 14.0, k)
			puff = Vector3(0.90, 1.16, 0.90).lerp(Vector3.ONE, k)
			arm_r = Vector3(0.0, 0, 0.0).lerp(Vector3(-0.5, 0, 1.5), k)
			arm_l = arm_r
			brow = 1.0
			jaw = 0.30
			red = 0.7
			stiff = 200.0
		"spin_warn":
			var k := _ease(state_t / 0.3)
			whirl = 40.0
			brow = 1.0
			red = 0.4 + 0.6 * k
			steam = 1.0
			shift = Vector3(sin(state_t * 60.0) * 0.03, 0.25 * k, 0)
			arm_r = Vector3(-0.9 * k, 0, 0.1)
			arm_l = arm_r
			fore_r = Vector3(-1.1 * k, 0, 0)
			fore_l = fore_r
		"spin":
			whirl = 50.0
			brow = 1.0
			red = 1.0
			steam = 1.0
			jaw = 0.25
			shift.y = 0.30
			arm_r = Vector3(-0.2, 0, 1.25)
			arm_l = arm_r
			fore_r = Vector3(-0.2, 0, 0)
			fore_l = fore_r
			stiff = 260.0
			_miles += delta * 6.0
		"stunned":
			var r := t * 4.0
			lean = sin(r) * 0.08
			pitch = 0.04 + cos(r) * 0.06
			whirl = 1.2
			mode = 2
			brow = -1.0
			jaw = 0.30 + 0.04 * sin(t * 6.0)
			droop = 1.0
			steam = 0.05
			hat = 0.20
			red = 0.0
			arm_r = Vector3(0.12 + 0.15 * sin(r), 0, 0.0)
			arm_l = Vector3(0.12 - 0.15 * sin(r), 0, 0.0)
			fore_r = Vector3(0.95, 0, 0)
			fore_l = fore_r
			stiff = 34.0
		"dying":
			mode = 1
			brow = -1.0
			whirl = 20.0 + 18.0 * sin(t * 9.0)
			steam = 1.0
			shift.x = sin(t * 71.0) * 0.05
			jaw = 0.30 + 0.10 * sin(t * 31.0)
			arm_r = Vector3(-0.8 + sin(t * 22.0) * 0.6, 0, 1.0)
			arm_l = Vector3(-0.8 + cos(t * 24.0) * 0.6, 0, 1.0)
			hat = 0.15 * sin(t * 17.0)
			_kick("loose", sin(t * 55.0) * 160.0 * delta)
		_:
			# parade-ground swagger
			lean = 0.022 * beat * amt
			pitch = 0.03 + 0.012 * sin(t * 2.0)
			shift.y = 0.012 * sin(t * 23.0) * amt
			arm_r = Vector3(-0.05 + 0.50 * beat * amt, 0, 0.16 + 0.02 * sin(t * 2.0))
			arm_l = Vector3(-0.05 - 0.50 * beat * amt, 0, 0.16 + 0.02 * sin(t * 2.0))
			fore_r = Vector3(-0.35 - 0.2 * amt, 0, 0)
			fore_l = fore_r
	if talking:
		# barks orders and jabs a finger at you
		var c := _chatter()
		jaw = 0.02 + 0.34 * c
		var jab := _ease(sin(t * 2.0) * 1.8)
		arm_r = arm_r.lerp(Vector3(-1.05 + 0.12 * sin(t * 15.0), 0, 0.15), jab)
		fore_r = fore_r.lerp(Vector3(-0.45, 0, 0), jab)
		pitch += 0.05 * c
		brow = 0.6 + 0.5 * c
	if _hit_t < HIT_TIME and mode == 0:
		mode = 1
	for n in ["track_l", "track_r"]:
		Lite.give((parts[n] as MeshInstance3D), "flow", Vector4(_miles / 3.85 * 20.0, 0, 0, 0))
	parts["bit"].rotation.y -= delta * _spring("whirl", whirl, 40.0, 13.0, delta)
	var rock := _spring("rock", clampf(-speed * 0.03, -0.12, 0.12), 60.0, 6.0, delta)
	parts["body"].rotation = Vector3(-rock, 0.05 * beat * amt, 0.018 * sin(t * 2.6))
	parts["body"].position = rest["body"] + Vector3(0, 0.012 * sin(t * 2.0) + 0.02 * absf(beat) * amt, 0)
	_pair("arm", arm_r, arm_l, stiff, sqrt(stiff) * 1.35, delta)
	_pair("fore", fore_r, fore_l, stiff * 1.2, sqrt(stiff) * 1.25, delta)
	parts["jaw"].rotation.x = _spring("jaw", jaw, 280.0, 15.0, delta)
	var br := _spring("brow", brow, 220.0, 18.0, delta)
	var loose := _spring("loose", 0.0, 300.0, 8.0, delta)
	var wag := _spring("wag", -0.10 * droop + 0.22 * parts["jaw"].rotation.x, 170.0, 8.0, delta)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var n: String = ["l", "r"][i]
		parts["brow_" + n].rotation.z = s * (0.08 + 0.30 * br)
		parts["brow_" + n].position = rest["brow_" + n] + Vector3(-s * 0.02 * br, -0.035 * br, 0)
		parts["stache_" + n].rotation = Vector3(0, s * 0.03 * sin(t * 2.2), s * (wag * 0.8 - 0.30 * droop + loose * 0.03 + 0.04 * sin(t * 3.1 + i)))
		parts["stache_" + n].position = rest["stache_" + n] + Vector3(0, 0.05 * parts["jaw"].rotation.x, 0)
	parts["medals"].rotation = Vector3(maxf(-0.12, loose * 0.04), 0, _spring("swing", -_vel.x * 0.05 + 0.05 * beat * amt, 90.0, 3.5, delta) + loose * 0.03)
	var tip := _spring("hat", hat, 120.0, 8.0, delta)
	parts["hat"].rotation = Vector3(tip * 0.8 - pitch * 0.3, 0, tip * 0.5 + loose * 0.008)
	var look := _looking("nose" if parts.has("nose") else "jaw", delta, Vector2(sin(t * 0.7) * 0.3, 0.0))
	var c2 := Color(1.0, 0.80, 0.28).lerp(RED_EYE, _spring("red", red, 140.0, 22.0, delta))
	_eyes(["eye_l", "eye_r"], open * (1.0 - 0.22 * maxf(br, 0.0)), 0.95 * maxf(br, 0.0) - 0.5 * maxf(-br, 0.0), look * 0.7, mode, c2, 1.0 + 0.5 * red, 0.0, delta)
	glow = maxf(power, red)
	_puffing(steam)


## Blockhead: a hovering glacier. Barely moves its face, until it does.
func _block(delta: float) -> void:
	var soft := Vector2.ONE.lerp(squash, 0.35)
	puff = Vector3(soft.x / squash.x, soft.y / squash.y, 1.0)
	var mad := 0.25 + (0.35 if furious else 0.0)
	var roar := false
	var fire := 0.25 + (0.4 if furious else 0.0)
	var open := 1.0 - 0.92 * _blinking(delta)
	var look := _looking("calm", delta, Vector2(sin(t * 0.5) * 0.5, -0.4))
	var orbit := 0.8 + (0.8 if furious else 0.0)
	var down := 0.0
	var wide := 0.0
	match state:
		"slam_warn":
			var k := _ease(state_t / 0.18)
			shift = Vector3(sin(state_t * 70.0) * 0.11, 0.30 * _ease(state_t / 0.4), 0)
			mad = 1.0
			roar = true
			fire = 1.3 * k
			open = 1.15
			orbit = 6.0
			puff.y *= 1.0 - 0.05 * k
			puff.x *= 1.0 + 0.03 * k
		"slam":
			mad = 1.0
			roar = true
			fire = 1.5
			puff.y *= 1.08
			puff.x *= 0.96
			look = Vector2(0, -1)
		"grounded":
			# winded: heavy lids, the light inside dims
			var k := _ease(state_t / 0.3)
			mad = lerpf(1.0, -0.9, k)
			open = lerpf(1.0, 0.42 + 0.10 * sin(t * 3.0), k)
			fire = lerpf(1.0, 0.05, k)
			down = 1.0
			orbit = 0.0
			lean = 0.012 * sin(t * 2.0)
			roar = state_t < 0.12
		"hop_up":
			mad = 0.8
			fire = 0.8
			look = Vector2(0, 0.8)
			shift.x = sin(state_t * 40.0) * 0.02
		"rain_move":
			mad = 0.6
			open = 0.25
			fire = 0.9
			orbit = 3.0
		"rain":
			mad = 0.9
			roar = true
			fire = 1.6 + 0.3 * sin(t * 20.0)
			open = 1.2
			orbit = 9.0
			wide = 0.5
			shift.x = sin(state_t * 50.0) * 0.08
			pitch = -0.08
		"dying":
			mad = -1.0
			roar = fmod(t, 0.5) < 0.35
			fire = 0.8 + 0.8 * sin(t * 37.0)
			shift.x = sin(t * 68.0) * 0.07
			orbit = -8.0
			wide = 0.6
		_:
			shift.y = sin(t * 1.5) * 0.03
			lean = sin(t * 0.9) * 0.018
			pitch = 0.03 * sin(t * 0.7)
	if talking:
		roar = _chatter() > 0.42
		fire = 0.4 + 0.8 * _chatter()
		shift.y += 0.04 * _chatter()
	var hurt := _hit_t < HIT_TIME
	if hurt:
		open = 0.35
		mad = 1.0
	glow = fire
	parts["roar"].visible = roar
	parts["calm"].visible = not roar
	var m := _spring("brow", mad, 200.0, 17.0, delta)
	var loose := _spring("loose", 0.0, 260.0, 10.0, delta)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var n: String = ["l", "r"][i]
		parts["brow_" + n].rotation.z = s * (0.03 + 0.25 * m) + loose * 0.004
		parts["brow_" + n].position = rest["brow_" + n] + Vector3(-s * 0.03 * maxf(m, 0.0), -0.10 * m + loose * 0.008, 0.03 * maxf(m, 0.0))
		parts["eye_" + n].position = rest["eye_" + n] + Vector3(look.x * 0.085, look.y * 0.065, 0)
		parts["eye_" + n].scale = Vector3(1.0, _spring("lid", clampf(open, 0.06, 1.2) * (1.0 - 0.15 * maxf(m, 0.0)), 700.0, 45.0, delta * 0.5), 1.0)
	if roar:
		parts["roar"].scale = Vector3(1.0 + 0.015 * sin(t * 44.0), 1.0 + 0.03 * sin(t * 53.0) + loose * 0.01, 1.0)
	parts["crown"].rotation.z = loose * 0.006
	# broken pieces circle round it, and drop when it lands
	_miles += orbit * delta
	var low := _spring("low", down, 60.0, 11.0, delta)
	for i in 5:
		var a := _miles * 0.7 + i * TAU / 5.0
		var far := 2.02 + 0.12 * sin(t * 1.1 + i * 2.0) + wide
		var y := lerpf(0.75 + 0.42 * ((i * 2) % 5) + 0.12 * sin(t * 1.6 + i), 0.10, clampf(low, 0.0, 1.05))
		var n := "shard%d" % i
		var front := _ease(cos(a) * 1.6)       # they dip under his chin, not across his face
		parts[n].position = Vector3(sin(a) * far, lerpf(y, 0.05, front), cos(a) * far * 0.62 + 0.25 * front - 0.1)
		parts[n].rotation = Vector3(t * 0.9 + i, t * 0.7, i * 1.3)
		if low > 0.5:
			parts[n].rotation = Vector3(i, i * 2.0, PI * 0.5 + i)
	_puffing(0.35 if down < 0.5 else 0.9)


## Baron von Flap: struts through the air, sneers, and folds his wings into a dart to swoop.
func _baron(delta: float) -> void:
	var flap_speed := 13.5 * (1.25 if furious else 1.0)
	var size_ := 0.62
	var hold := 0.0             # 0 = flapping, 1 = holding the pose below
	var up := 0.0
	var fold := 0.0
	var sweep := 0.0
	var snooty := 0.55          # how far the lids hang
	var angry := 0.15 + (0.3 if furious else 0.0)
	var mouth := 0.0
	var fire := 0.0
	var hat := 0.0
	var fast := 0.0
	var spread := 0.0
	var speed := clampf(_vel.x, -16.0, 16.0)
	var look := _looking("ball_r", delta, Vector2(sin(t * 0.8) * 0.4, -0.15))
	match state:
		"swoop_warn":
			# wings high, chest out, eyes narrow
			var k := _ease(state_t / 0.35)
			hold = k
			up = 1.15 + 0.05 * sin(state_t * 50.0)
			fold = -0.5
			angry = 1.0
			snooty = 0.62
			fire = k * 0.7
			pitch = -0.28 * k
			shift.y = 0.16 * k
			shift.x = sin(state_t * 55.0) * 0.02 * k
			mouth = 0.4 * k
		"swoop":
			hold = 1.0
			up = 0.42
			fold = -0.55
			sweep = 0.95
			angry = 1.0
			snooty = 0.60
			fire = 0.8
			mouth = 0.9
			pitch = 0.45
			hat = -0.25
			fast = 1.0
			lean = clampf(-speed * 0.018, -0.3, 0.3)
			puff = Vector3(1.05, 0.95, 1.05)
		"orbs":
			angry = 0.9
			snooty = 0.58
			mouth = 0.5 + 0.5 * clampf((squash.x - 1.0) * 5.0, 0.0, 1.0)
			fire = 0.6 + 0.6 * clampf((squash.x - 1.0) * 5.0, 0.0, 1.0)
			pitch = 0.08
		"lightning":
			# arms the storm: wings wide and trembling, hat lifting off his head
			var k := _ease(state_t / 0.5)
			hold = 0.85 * k
			up = 0.72 + 0.10 * sin(state_t * 38.0)
			fold = 0.30 + 0.10 * sin(state_t * 33.0)
			spread = 1.0
			angry = 0.9
			snooty = -0.1
			fire = 1.2 * k + 0.4 * float(fmod(t, 0.16) < 0.06)
			mouth = 0.8
			pitch = -0.16 * k
			hat = -0.10
			shift.x = sin(state_t * 47.0) * 0.015
		"tired":
			# down on the floor: wings dragging, monocle out, tongue-tied
			var k := _ease(state_t / 0.8)
			hold = k
			up = -0.62 + 0.05 * sin(t * 5.0)
			fold = -0.55
			snooty = 0.95
			angry = -0.6
			mouth = 0.35 + 0.3 * sin(t * 9.0)
			hat = 0.30
			puff = Vector3(1.0 - 0.02 * sin(t * 9.0), 1.0 + 0.035 * sin(t * 9.0), 1.0)
			pitch = 0.10
			lean = 0.05 * sin(t * 2.0)
			look = Vector2(0.5 * sin(t * 3.0), 0.4 * cos(t * 3.0))
		"dying":
			flap_speed = 34.0
			size_ = 0.5
			angry = -1.0
			snooty = -0.2
			mouth = 1.0
			hat = 0.25 * sin(t * 15.0)
			look = Vector2(sin(t * 13.0), cos(t * 11.0))
			shift.x = sin(t * 66.0) * 0.05
		_:
			lean = clampf(-speed * 0.05, -0.28, 0.28)
			pitch = 0.05
	if talking:
		mouth = _chatter()
		hat += 0.03 * sin(t * 5.0)
		snooty = 0.45 + 0.25 * sin(t * 1.1)
		pitch += 0.05 * sin(t * 2.7)
	var hurt := _hit_t < HIT_TIME
	_phase += delta * flap_speed
	var q := _phase + 0.45 * sin(_phase)
	var beat := sin(q)
	var late := sin(q - 1.05)
	var live := 1.0 - hold
	shift.y += (-late * 0.09 - beat * 0.03) * live
	var up_now := _spring("up", lerpf(0.10 + size_ * beat, up, hold), 900.0 if hold < 0.5 else 160.0, 50.0 if hold < 0.5 else 17.0, delta)
	var fold_now := _spring("fold", lerpf(-0.10 + size_ * 0.85 * late, fold, hold), 900.0 if hold < 0.5 else 160.0, 50.0 if hold < 0.5 else 17.0, delta)
	var sweep_now := _spring("sweep", sweep, 90.0, 14.0, delta)
	var loose := _spring("loose", 0.0, 260.0, 7.0, delta)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var n: String = ["l", "r"][i]
		parts["wing_" + n].rotation = Vector3(-0.16 * cos(q) * live, s * (0.10 * -late * live + sweep_now), s * up_now)
		parts["tip_" + n].rotation = Vector3(0, s * (-0.16 * late * live + sweep_now * 0.35), s * fold_now)
		parts["ear_" + n].rotation = Vector3(-0.35 * fast + loose * 0.03, 0, s * (-0.10 * angry + 0.05 * sin(t * 4.0 + i) - 0.35 * maxf(-angry, 0.0)))
		parts["foot_" + n].rotation = Vector3(0.25 + 0.75 * fast - 0.05 * late + sin(t * 1.6 + i) * 0.08 - 0.25 * float(state == "tired"), 0, s * 0.05)
		# waxed tips twitch when he talks
		parts["stache_" + n].rotation = Vector3(0, 0, s * (0.05 * sin(t * 2.4 + i) + 0.22 * mouth * (0.6 + 0.4 * sin(t * 19.0)) + loose * 0.03 - 0.30 * float(state == "tired")))
		# eyes: snooty by default, the monocle side opened a little wider
		var shut := 1.0 if hurt else _blink_at(delta if i == 0 else 0.0)
		var lid := lerpf(lerpf(58.0, 6.0, clampf(snooty + (0.12 if i == 0 else -0.10), -0.2, 1.0)), -3.0, shut)
		var key := "lid_" + n
		lid = _spring(key, lid, 800.0, 45.0, delta)
		parts["lid_top_" + n].rotation = Vector3(deg_to_rad(-lid), 0, s * 0.40 * angry)
		parts["lid_low_" + n].rotation = Vector3(deg_to_rad(maxf(lid * 0.9, 20.0 * (1.0 - shut)) + 12.0), 0, 0)
		parts["ball_" + n].rotation = Vector3(-look.y * 0.45, look.x * 0.5, 0)
	parts["mouth"].scale = Vector3(1.0 + 0.1 * mouth, 1.0 + 1.5 * _spring("mouth", mouth, 500.0, 30.0, delta), 1.0)
	var mono := _spring("mono", 1.0 if state == "tired" else 0.0, 90.0, 7.0, delta)
	parts["monocle"].position = rest["monocle"] + Vector3(0.05 * mono, -0.30 * mono, 0.10 * mono)
	parts["monocle"].rotation = Vector3(0.6 * mono, 0, loose * 0.03 - 0.3 * mono + 0.04 * sin(t * 6.0) * mono)
	var tip := _spring("hat", hat, 120.0, 8.0, delta)
	parts["hat"].rotation = Vector3(tip, 0, -tip * 0.4 + 0.02 * late * live + loose * 0.02)
	parts["hat"].position = rest["hat"] + Vector3(0, 0.035 * maxf(0.0, -late) * live + 0.10 * spread + absf(loose) * 0.01, 0)
	# the cape streams out behind
	var back := body.basis.inverse() * Vector3(-_vel.x * 0.07, 0.0, 0.0)
	var cx := _spring("cape_x", clampf(back.x, -0.8, 0.8), 40.0, 7.0, delta)
	var cz := _spring("cape_z", clampf(back.z - 0.05, -0.8, 0.10) - 0.25 * fast, 40.0, 7.0, delta)
	var cy := _spring("cape_y", 0.30 * fast + 0.25 * spread + 0.05 * late * live, 40.0, 7.0, delta)
	Lite.give((parts["cape"] as MeshInstance3D), "flow", Vector4(cx, cy, cz, 0.25 + 0.9 * fast + 0.6 * spread))
	glow = maxf(power, _spring("fire", fire, 160.0, 24.0, delta))


## One blink timer for two eyes: only the first eye moves it on.
func _blink_at(delta: float) -> float:
	if delta > 0.0:
		return _blinking(delta)
	return 1.0 - clampf(absf(_blink - 0.07) / 0.07, 0.0, 1.0)
