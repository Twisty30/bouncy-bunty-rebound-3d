extends Node3D
## The time orb: its hands race around.

var hour: Node3D
var minute: Node3D


func _process(delta: float) -> void:
	minute.rotation.z = wrapf(minute.rotation.z - delta * 3.2, -TAU, 0.0)
	hour.rotation.z = wrapf(hour.rotation.z - delta * 3.2 / 6.0, -TAU, 0.0)
