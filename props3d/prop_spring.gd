extends Node3D
## A spring: a red cap on a steel coil. Rests about 0.56 high, reaches about 1.1 stretched.

const Lite := preload("res://world3d/lite.gd")

const FOOT := 0.10        # height where the coil starts
const TOP := 0.425        # height of the cap's underside at rest

var coil: GeometryInstance3D
var cap: Node3D
var stretch := 0.0
var _tw: Tween


## 0 = at rest, 1 = fully out. A bit below 0 squashes it.
func set_stretch(k: float) -> void:
	stretch = clampf(k, -0.6, 1.4)
	var s := 1.0 + stretch * 1.66
	Lite.give(coil, "prop_state", s)
	cap.position.y = FOOT + (TOP - FOOT) * s


## The whole move: dip, shoot out, and wobble back to rest.
func bounce() -> void:
	if _tw != null:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(set_stretch, stretch, -0.35, 0.04)
	_tw.tween_method(set_stretch, -0.35, 1.0, 0.07).set_ease(Tween.EASE_OUT)
	_tw.tween_interval(0.08)
	_tw.tween_method(set_stretch, 1.0, 0.0, 0.75).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
