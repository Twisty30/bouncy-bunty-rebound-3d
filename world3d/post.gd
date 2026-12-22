extends CanvasLayer
## Full-screen finish: soft vignette, a red pulse when hurt, colour fringing on heavy hits,
## speed blur while dashing, and heat shimmer in hot places.

var rect := ColorRect.new()
var mat := ShaderMaterial.new()
var hurt := 0.0
var hit := 0.0
var speed := 0.0
var want_speed := 0.0


func _ready() -> void:
	layer = 1
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat.shader = preload("res://shaders3d/post.gdshader")
	mat.set_shader_parameter("noise_tex", preload("res://textures3d/noise.png"))
	rect.material = mat
	add_child(rect)


func set_theme(th: String) -> void:
	mat.set_shader_parameter("heat", {"sand": 0.45, "castle": 0.6}.get(th, 0.0))


func _process(delta: float) -> void:
	hurt = maxf(hurt - delta * 1.8, 0.0)
	hit = maxf(hit - delta * 5.0, 0.0)
	speed = lerpf(speed, want_speed, 1.0 - exp(-12.0 * delta))
	mat.set_shader_parameter("hurt", hurt)
	mat.set_shader_parameter("hit", hit)
	mat.set_shader_parameter("speed", speed)
