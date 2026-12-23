extends Node
## Saves the HUD icons as pictures for browsers and phones. Run it with the desktop renderer
## after changing one of the models:  godot res://tools/bake_icons.tscn
const Icons := preload("res://world3d/icons.gd")


func _ready() -> void:
	for n: String in Icons.POSE:
		var t := Icons.tex(n)
		for i in 6:
			await RenderingServer.frame_post_draw
		print(n, " ", t.get_image().save_png("res://textures3d/icons/%s.png" % n))
	get_tree().quit()
