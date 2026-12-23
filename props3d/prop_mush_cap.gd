extends Node3D
## The cap of a bouncy mushroom. bounce() makes it squash, spring up and wobble like jelly.

const Lite := preload("res://world3d/lite.gd")

const FOOT := -0.95       # the height where the stem holds it

var art: MeshInstance3D
var width := 3.0
var _pivot := Node3D.new()
var _squash := 0.0
var _speed := 0.0
var _t := 9.0
var _x := 0.0


func setup(part: MeshInstance3D, k: float) -> void:
	art = part
	width = k
	_pivot.name = "pivot"
	add_child(_pivot)
	art.reparent(_pivot, false)
	_pivot.position = Vector3(k / 2.0, FOOT, -0.1)
	art.position = -_pivot.position
	set_process(false)


## x: where it was hit, along the cap from its left end (default the middle). power 1 = a jump.
func bounce(x := -1.0, power := 1.0) -> void:
	_x = width / 2.0 if x < 0.0 else x
	_speed += 9.0 * power
	_t = 0.0
	set_process(true)


func _process(delta: float) -> void:
	# a damped spring; small steps keep it steady when a frame takes long
	var left := minf(delta, 0.1)
	while left > 0.0:
		var h := minf(left, 0.008)
		_speed += (-520.0 * _squash - 9.0 * _speed) * h
		_squash += _speed * h
		left -= h
	_t += delta
	var s := clampf(_squash, -0.35, 0.45)
	_pivot.scale = Vector3(1.0 + s * 0.35, 1.0 - s, 1.0 + s * 0.35)
	Lite.give(art, "hit", Vector2(_x, _t))
	if _t > 1.6 and absf(_squash) < 0.002:
		_squash = 0.0
		_speed = 0.0
		_pivot.scale = Vector3.ONE
		set_process(false)
