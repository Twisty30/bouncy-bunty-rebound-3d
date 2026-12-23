extends "res://world3d/scene3d.gd"
## The film set for cutscene.gd: a strip of ground in one of the five worlds, 3D characters that
## follow the scene's 2D markers, and a camera that pushes in on whoever is talking.

const Cast := preload("res://cast.gd")
const Portrait := preload("res://world3d/portrait.gd")
const PX := 1.0 / 110.0              # the stage is 1152 px wide, about ten and a half units

var film: Node2D                     # cutscene.gd
var actors: Array = []               # {"mark", "node", "who", "bear", "last", "seen", "scale"}
var props3: Array = []               # {"mark", "node", "y"}
var speaker := ""
var ground: Node3D
var look := Vector3.ZERO
var push := 0.0


func setup(on: Node2D) -> void:
	film = on
	u = PX
	origin = Vector2(576, 468)
	begin(on)
	rig.fixed = {"at": Vector3(0, 1.62, 0), "dist": 9.4, "yaw": 0.0, "pitch": -5.0}


func set_theme(th: String) -> void:
	super(th)
	if ground != null:
		ground.queue_free()
	ground = Node3D.new()
	add_child(ground)
	var solid := {}
	for x in range(-30, 31):
		for y in range(12, 17):
			solid[Vector2i(x, y)] = th
	# keep the middle clear of torches and bushes that would hide the actors
	for x in range(-5, 6):
		used[Vector2i(x, 11)] = true
	build_ground(solid.keys(), solid, ground)


func add_actor(mark: Node2D, who: String, px: float) -> void:
	var info: Dictionary = Cast.CAST[who]
	var bear: bool = info.get("bear", false)
	var node: Node3D
	var size := px / 4.0
	if bear:
		node = BearScript.new()
		add_child(node)
		node.setup(who, Game.equipped("skin") if who == "BUNTY" else "", Game.equipped("hat") if who == "BUNTY" else "", 30)
	else:
		node = FoeScript.new()
		add_child(node)
		node.setup(info["foe"], env.theme)
		size = 24.0 * px * PX * 1.35 / Portrait.height_of(node)
	actors.append({"mark": mark, "node": node, "who": who, "bear": bear, "last": mark.position, "size": size, "z": -0.25 * (actors.size() % 3), "sad": false})
	_pose(actors[-1], 0.0)


## Looping effects that stand for things: the crystal and its shards get a real model.
func add_prop(mark: Node2D, fx: String, size: float) -> void:
	if fx != "shard":
		return
	var big := size > 2.5
	var node := _put(Props.make("crystal" if big else "shard"), to3(mark.position))
	node.scale = Vector3.ONE * (1.0 if big else 0.75)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.75, 1.0)
	light.light_energy = 2.2 if big else 0.8
	Lite.lamp(light)
	light.omni_range = 4.5 if big else 2.5
	light.position = Vector3(0, 0.6, 0.8)
	node.add_child(light)
	props3.append({"mark": mark, "node": node, "big": big})


func hop(mark: Node2D) -> void:
	for a in actors:
		if a["mark"] == mark and a["bear"]:
			a["node"].hop()


func sulk(mark: Node2D) -> void:
	for a in actors:
		if a["mark"] == mark:
			a["sad"] = true


func _pose(a: Dictionary, delta: float) -> void:
	var mark: Node2D = a["mark"]
	var n: Node3D = a["node"]
	var step: Vector2 = mark.position - a["last"]
	a["last"] = mark.position
	n.visible = mark.visible
	n.position = to3(mark.position, a["z"])
	var speed := absf(step.x) * PX / maxf(delta, 0.001)
	n.facing = int(mark.get_meta("dir", 1))
	n.squash = mark.scale
	n.scale = Vector3.ONE * a["size"]
	var up := mark.position.y < 468.0 - 6.0
	var talking: bool = speaker == a["who"] and film.dialog.open and film.dialog.shown < film.dialog.text_label.text.length()
	n.talking = talking
	if a["bear"]:
		n.run = clampf(speed / (6.0 * a["size"]), 0.0, 1.4)
		n.grounded = not up or absf(step.y) < 0.5     # the King's balcony counts as ground
		n.vy = -step.y * PX / maxf(delta, 0.001)
		n.crouch = 0.35 if a["sad"] and not talking else 0.0
	else:
		n.moving = 1.0 if speed > 0.4 else 0.0
		if up and a["who"] != "BLOCKHEAD":
			n.position.y += sin(t * 4.0) * 0.07


func _process(delta: float) -> void:
	t += delta
	for a in actors:
		_pose(a, delta)
	for p in props3:
		if not is_instance_valid(p["mark"]):
			p["node"].visible = false
			continue
		p["node"].visible = p["mark"].visible
		p["node"].position = to3(p["mark"].position, 0.0) + Vector3(0, sin(t * 1.7) * 0.05 - (0.45 if p["big"] else 0.0), 0)
		p["node"].rotation.y = t * (0.5 if p["big"] else 1.8)

	# camera: wide by default, leaning in on whoever talks
	var want := Vector3(0, 1.62, 0)
	var close := 0.0
	var high := 0.0
	for a in actors:
		if a["who"] == speaker and a["node"].visible:
			var at: Vector3 = a["node"].position
			# high fliers would hide behind the words, so look up at them
			want = Vector3(clampf(at.x, -4.0, 4.0) * 0.55, 1.45 + at.y * (0.35 if at.y < 1.2 else 0.95), 0)
			close = 1.0
		if a["node"].visible and a["node"].position.y > 1.2:
			high = 1.0
	if high > 0.0 and film.dialog.open:
		# somebody is up in the air: step back and look up, so the words don't hide them
		want = Vector3(want.x * 0.5, 3.0, 0)
		close = -1.7
	look = look.lerp(want, 1.0 - exp(-2.2 * delta)) if look != Vector3.ZERO else want
	push = lerpf(push, close, 1.0 - exp(-1.8 * delta))
	rig.fixed = {"at": look, "dist": 9.4 - push * 1.7, "yaw": sin(t * 0.23) * 3.5 + look.x * 2.2, "pitch": -5.0 + sin(t * 0.31) * 0.8}
	rig.shake = film.shake_amt * PX * 0.7
	rig.update(delta, look, Vector3.ZERO, 0.0)
	env.follow(rig.at)
	_update_twins(rig.at.x)
	_sway(actors.map(func(a: Dictionary) -> Vector3: return a["node"].position).slice(0, 4))
