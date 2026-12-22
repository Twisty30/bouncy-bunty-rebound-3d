extends Node3D
## A soap bubble with a power-up inside. The icon floats and turns by itself.

var icon: Node3D
var skin: GeometryInstance3D
var _t := 0.0


func _ready() -> void:
	_t = position.x * 1.3


func _process(delta: float) -> void:
	_t += delta
	icon.position = Vector3(0, sin(_t * 2.2) * 0.028, 0)
	icon.rotation = Vector3(0.10 * sin(_t * 1.4), sin(_t * 1.1) * 0.75, 0.07 * sin(_t * 1.9))
