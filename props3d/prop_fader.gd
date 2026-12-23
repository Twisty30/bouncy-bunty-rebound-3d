extends Node3D
## A platform of blue energy that can dissolve.

const Lite := preload("res://world3d/lite.gd")

var art: GeometryInstance3D


## 1 = solid, 0 = gone. Around 0.12 only a faint outline is left.
func set_fade(a: float) -> void:
	Lite.give(art, "prop_state", clampf(a, 0.0, 1.0))
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if a > 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
