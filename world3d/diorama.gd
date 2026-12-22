extends "res://world3d/scene3d.gd"
## The living picture behind the menus and the title: Bunty jogs through an endless strip of a
## world, hopping for coins, with the camera cruising alongside.

const SPEED := 4.2
const CHUNK := 16

var marker := Node2D.new()
var bear: Node3D
var bear_x := 0.0
var bear_y := 0.0
var vy := 0.0
var chunks := {}             # index -> Node3D
var coins: Array = []        # [node, x, y]
var frame_x := -3.1          # where the bear sits, left (-) or right (+) of the middle
var frame := -3.1
var dist := 9.6
var yaw := -15.0
var low := 2.15
var running := true


func setup() -> void:
	add_child(marker)
	marker.visible = false
	begin(marker)
	bear = BearScript.new()
	add_child(bear)
	dress()


func dress() -> void:
	bear.setup("BUNTY", Game.equipped("skin"), Game.equipped("hat"), 30)


func set_theme(th: String) -> void:
	if th == env.theme:
		return
	super(th)
	for k in chunks:
		chunks[k].queue_free()
	chunks.clear()
	coins.clear()
	torches.clear()
	_process(0.0)      # so the very first picture is right


func _chunk(i: int) -> void:
	var root := Node3D.new()
	add_child(root)
	chunks[i] = root
	var solid := {}
	var mine: Array = []
	for x in range(i * CHUNK - 1, (i + 1) * CHUNK + 1):
		for y in range(12, 17):
			solid[Vector2i(x, y)] = env.theme
			if x >= i * CHUNK and x < (i + 1) * CHUNK:
				mine.append(Vector2i(x, y))
	build_ground(mine, solid, root)
	for k in 5:
		var n := Props.make("coin")
		var x := i * CHUNK + 4.0 + k * 1.1
		var y := 0.95 + sin(PI * k / 4.0) * 1.15
		n.position = Vector3(x, y, 0)
		root.add_child(n)
		coins.append([n, x, y])


func _process(delta: float) -> void:
	t += delta
	if running:
		bear_x += SPEED * delta
	vy -= 24.0 * delta
	bear_y = maxf(bear_y + vy * delta, 0.0)
	if bear_y <= 0.0:
		vy = 0.0
		if fposmod(bear_x, CHUNK) > 3.4 and fposmod(bear_x, CHUNK) < 3.4 + SPEED * delta * 1.5:
			vy = 9.6
			_dust(7)
	bear.position = Vector3(bear_x, bear_y, 0)
	bear.facing = 1
	bear.run = 0.8 if running else 0.0
	bear.grounded = bear_y <= 0.01
	bear.vy = vy
	var here := floori(bear_x / CHUNK)
	for i in range(here - 2, here + 4):
		if not chunks.has(i):
			_chunk(i)
	for i in chunks.keys():
		if i < here - 2:
			chunks[i].queue_free()
			chunks.erase(i)
	for k in range(coins.size() - 1, -1, -1):
		var c: Array = coins[k]
		if not is_instance_valid(c[0]):
			coins.remove_at(k)
			continue
		c[0].rotation.y = t * 3.0 + c[1]
		if absf(c[1] - bear_x) < 0.5 and absf(c[2] - bear_y - 0.5) < 0.9:
			coins.remove_at(k)
			var tw: Tween = c[0].create_tween().set_parallel()
			tw.tween_property(c[0], "position:y", c[2] + 1.2, 0.3).set_ease(Tween.EASE_OUT)
			tw.tween_property(c[0], "scale", Vector3.ONE * 0.01, 0.3)
			tw.chain().tween_callback(c[0].queue_free)
			var s := Fx3D.make("collect", {"scale": 1.0})
			if s != null:
				_put(s, Vector3(c[1], c[2], 0.2))
	frame = lerpf(frame, frame_x, 1.0 - exp(-4.0 * delta))
	rig.fixed = {"at": Vector3(bear_x - frame, low, 0), "dist": dist, "yaw": yaw + sin(t * 0.21) * 4.0, "pitch": -4.5 + sin(t * 0.17) * 0.8}
	rig.update(delta, rig.fixed["at"], Vector3.ZERO, 0.0)
	rig.at = rig.fixed["at"]          # no lag: he runs for ever
	env.follow(rig.at)
	_sway([bear.position])


func _dust(n: int) -> void:
	var b := Fx3D.burst(n, Color(0.96, 0.93, 0.86, 0.9), 2.0, Vector3(-0.4, 1, 0.2).normalized(), 70.0, 3.5, 0.14, 0.45)
	if b != null:
		_put(b, bear.position)
