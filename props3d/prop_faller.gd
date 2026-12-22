extends Node3D
## A cracked platform that shakes before it drops.

var art: Node3D


## x: sideways offset in units while it shakes (0 = still). It also tips a little.
func set_shake(x: float) -> void:
	art.position.x = x
	art.rotation.z = x * 0.18
	art.position.y = -absf(x) * 0.25
