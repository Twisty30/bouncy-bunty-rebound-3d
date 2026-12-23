extends Node3D
## The camera: follows the bears with a bit of lead, leans into the run, kicks on big hits and
## shakes. Three views to pick from (C key, or Options): SIDE, ANGLE and CLOSE.

const MODES := ["SIDE VIEW", "3D ANGLE", "CLOSE UP"]
## dist: how far away, yaw / pitch in degrees, lead: how far ahead it looks, up: height above feet
const VIEWS := [
	{"dist": 19.0, "yaw": -5.0, "pitch": -5.5, "lead": 1.0, "up": 1.6, "low": 2.75},
	{"dist": 17.0, "yaw": -37.0, "pitch": -15.0, "lead": 3.4, "up": 1.2, "low": 1.7},
	{"dist": 13.5, "yaw": -9.0, "pitch": -7.0, "lead": 1.4, "up": 1.0, "low": 1.5},
]
const FOV := 36.0

var cam := Camera3D.new()
var attrs := CameraAttributesPractical.new()
var at := Vector3.ZERO           # smoothed point of interest
var dist := 20.0
var yaw := 0.0
var pitch := -8.0
var lead := 0.0
var sway := 0.0
var kick := 0.0                  # fov punch, fades by itself
var shake := 0.0                 # in units
var peek := Vector2.ZERO         # right stick / mouse drag / swipe: look around
var peek_drag := Vector2.ZERO
var mouse_held := false
var finger := -1                 # the finger that swipes the view round
var fixed := {}                  # boss arenas and cutscenes: {"at", "dist", "yaw", "pitch"}
var min_x := -INF
var max_x := INF
var t := 0.0
var started := false


func _ready() -> void:
	add_child(cam)
	cam.fov = FOV
	cam.near = 0.3
	cam.far = 420.0
	attrs.dof_blur_amount = 0.045
	apply_quality()
	cam.attributes = attrs
	cam.make_current()


func apply_quality() -> void:
	attrs.dof_blur_far_enabled = Game.setting("gfx") >= 2


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_LEFT):
		mouse_held = true
		_drag(event.relative)


## Swipe anywhere that is not a touch button to look around. Any finger will do, so you can run
## and jump with your thumbs at the same time.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not Game.touch.owns(event.position):
			finger = event.index
		elif not event.pressed and event.index == finger:
			finger = -1
	elif event is InputEventScreenDrag and event.index == finger:
		_drag(event.relative)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		finger = -1
		mouse_held = false


func _drag(by: Vector2) -> void:
	peek_drag = (peek_drag + by * Vector2(-0.22, -0.16)).clamp(Vector2(-55, -30), Vector2(55, 14))


## focus: where the bears are. vel: their average speed in units per second. spread: how far
## apart they are (co-op zooms out to keep everybody in).
func update(delta: float, focus: Vector3, vel: Vector3, spread: float) -> void:
	t += delta
	var v: Dictionary = VIEWS[clampi(Game.setting("cam"), 0, VIEWS.size() - 1)]
	var want_at: Vector3
	var want_dist: float
	var want_yaw: float
	var want_pitch: float
	var k := 1.0 - exp(-5.5 * delta)
	lead = lerpf(lead, clampf(vel.x / 7.2, -1.4, 1.4) * v["lead"], 1.0 - exp(-2.4 * delta))
	if not fixed.is_empty():
		want_at = fixed["at"]
		want_dist = fixed["dist"]
		want_yaw = fixed.get("yaw", 0.0)
		want_pitch = fixed.get("pitch", -6.0)
		k = 1.0 - exp(-fixed.get("pace", 3.2) * delta)
		want_at.x += (focus.x - want_at.x) * fixed.get("follow", 0.0)
	else:
		want_dist = v["dist"] + clampf(spread - 9.0, 0.0, 24.0) * 0.8 + clampf(vel.length() - 9.0, 0.0, 14.0) * 0.12
		want_at = Vector3(focus.x + lead, maxf(focus.y + v["up"], v["low"]), 0.0)
		want_yaw = v["yaw"]
		want_pitch = v["pitch"]
		var half := want_dist * tan(deg_to_rad(FOV / 2.0)) * 1.78
		if v["yaw"] > -20.0 and max_x - min_x > half * 2.0:
			want_at.x = clampf(want_at.x, min_x + half * 0.8, max_x - half * 0.8)
	if not started:
		started = true
		at = want_at
		dist = want_dist
		yaw = want_yaw
		pitch = want_pitch
	at.x = lerpf(at.x, want_at.x, k)
	# rise lazily, drop quickly, so jumps don't make the view bob
	var ky := 1.0 - exp(-(3.2 if want_at.y > at.y else 6.5) * delta)
	at.y = lerpf(at.y, want_at.y, ky)
	at.z = lerpf(at.z, want_at.z, k)
	dist = lerpf(dist, want_dist, 1.0 - exp(-2.2 * delta))
	yaw = lerpf(yaw, want_yaw, 1.0 - exp(-3.0 * delta))
	pitch = lerpf(pitch, want_pitch, 1.0 - exp(-3.0 * delta))
	sway = lerpf(sway, clampf(vel.x * 0.32, -3.4, 3.4), 1.0 - exp(-2.0 * delta))

	# look around with the right stick, by dragging with the mouse or by swiping; let go and it swings back
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() < 0.2:
		stick = Vector2.ZERO
	mouse_held = mouse_held and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if not mouse_held and finger < 0:
		peek_drag = peek_drag.lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
	peek = peek.lerp(stick * Vector2(-45, -20) + peek_drag, 1.0 - exp(-8.0 * delta))

	var yy := deg_to_rad(yaw + sway + peek.x)
	var pp := deg_to_rad(clampf(pitch + peek.y, -60.0, 8.0))
	var b := Basis(Vector3.UP, yy) * Basis(Vector3.RIGHT, pp)
	kick = lerpf(kick, 0.0, 1.0 - exp(-9.0 * delta))
	cam.fov = FOV - kick
	var pos := at + b * Vector3(0, 0, dist)
	var s := shake
	var jolt := Vector3(sin(t * 61.0) + sin(t * 37.0 + 1.0), sin(t * 53.0 + 2.0) + sin(t * 71.0), 0.0) * 0.5 * s
	cam.global_transform = Transform3D(b * Basis(Vector3.BACK, jolt.x * 0.03), pos + b * jolt)
	attrs.dof_blur_far_distance = dist + 13.0
	attrs.dof_blur_far_transition = 46.0


## Quick zoom-in on a heavy hit.
func punch(amount: float) -> void:
	kick = maxf(kick, amount)
