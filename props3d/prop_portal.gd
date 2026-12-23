extends Node3D
## The goal: rune stones circle the ring. set_open(0..1) fades the gate's surface.

const Lite := preload("res://world3d/lite.gd")

var swirl: GeometryInstance3D
var stones: Array[Node3D] = []
var _t := 0.0


func set_open(a: float) -> void:
	Lite.give(swirl, "prop_state", clampf(a, 0.0, 1.0))
	swirl.visible = a > 0.01


func arrange(t: float) -> void:
	for i in stones.size():
		var a := TAU * i / stones.size() + t * 0.55
		# a tilted orbit: in front of the ring at the bottom, behind it at the top
		var at := Vector3(cos(a) * 1.46, 1.62 + sin(a) * 0.98, 0.42 - sin(a) * 0.36)
		at.y += sin(t * 1.7 + i * 2.1) * 0.05
		stones[i].position = at
		stones[i].rotation = Vector3(sin(t * 0.9 + i) * 0.22, sin(t * 0.6 + i * 1.7) * 0.7, sin(t * 0.8 + i * 2.6) * 0.25)


func _process(delta: float) -> void:
	_t += delta
	arrange(_t)
