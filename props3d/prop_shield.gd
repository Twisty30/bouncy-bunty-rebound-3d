extends Node3D
## The bubble around a shielded bear. pop_amount: 0 whole, 1 burst (it eats itself away).

var skin: GeometryInstance3D
var pop_amount := 0.0:
	set(v):
		pop_amount = clampf(v, 0.0, 1.0)
		skin.set_instance_shader_parameter("pop_amount", pop_amount)
		skin.visible = pop_amount < 0.99
