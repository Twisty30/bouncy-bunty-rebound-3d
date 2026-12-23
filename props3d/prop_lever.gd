extends Node3D
## A lever: the arm leans left (off, red knob) or right (on, green knob).

const Lite := preload("res://world3d/lite.gd")

const LEAN := 0.72

var arm: Node3D
var knob: GeometryInstance3D
var on := false
var _tw: Tween


## Pulls the lever, with a little overshoot.
func set_on(value: bool) -> void:
	if value == on:
		return
	on = value
	if not is_inside_tree():
		snap(value)
		return
	if _tw != null:
		_tw.kill()
	_tw = create_tween().set_parallel()
	_tw.tween_property(arm, "rotation:z", -LEAN if on else LEAN, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_method(_glow, 0.0 if on else 1.0, 1.0 if on else 0.0, 0.25)


## The same without moving through the middle.
func snap(value: bool) -> void:
	on = value
	arm.rotation.z = -LEAN if on else LEAN
	_glow(1.0 if on else 0.0)


func _glow(k: float) -> void:
	Lite.give(knob, "prop_state", k)
