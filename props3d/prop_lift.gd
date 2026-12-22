extends Node3D
## The moving platform: its propeller and gears turn by themselves.

var prop: Node3D
var gear_a: Node3D
var gear_b: Node3D
var speed := 1.0


func _process(delta: float) -> void:
	prop.rotation.y = wrapf(prop.rotation.y + delta * 17.0 * speed, 0.0, TAU)
	gear_a.rotation.z = wrapf(gear_a.rotation.z + delta * 1.6 * speed, 0.0, TAU)
	gear_b.rotation.z = -gear_a.rotation.z * 12.0 / 8.0 + 0.26
