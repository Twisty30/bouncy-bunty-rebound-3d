extends Node3D
## Petals, sand, snow, rain and embers in 3D, falling in a box that follows the camera.

const Lite := preload("res://world3d/lite.gd")

var kind := ""
var fx: Array = []


func set_kind(k: String, amount: float = 1.0) -> void:
	if k == kind:
		return
	kind = k
	for f in fx:
		f.queue_free()
	fx.clear()
	match k:
		"petals":
			_add(int(70 * amount), 12.0, Vector3(-0.8, -0.7, 0.1), 0.5, _flake(Vector2(0.13, 0.09), Color(1.0, 0.68, 0.82), 0.35), 1.6, 3.0)
		"dust":
			_add(int(260 * amount), 6.0, Vector3(-6.0, -0.1, 0.4), 1.2, _dot(0.035, Color(1.0, 0.84, 0.6, 0.8), 0.25), 0.6, 0.0)
		"snow":
			_add(int(900 * amount), 9.0, Vector3(-0.9, -1.7, 0.2), 0.55, _dot(0.05, Color(1, 1, 1, 0.95), 0.5), 0.9, 0.0)
		"rain":
			_add(int(1100 * amount), 1.1, Vector3(-3.4, -21.0, 0.0), 1.0, _streak(), 0.0, 0.0)
		"embers":
			_add(int(220 * amount), 7.0, Vector3(0.4, 1.3, 0.1), 0.6, _dot(0.045, Color(1.0, 0.45, 0.1), 5.0), 1.6, 0.0)


func _add(amount: int, life: float, vel: Vector3, spread: float, mesh: Mesh, turbulence: float, spin: float) -> void:
	if Lite.on:
		_add_lite(amount, vel, mesh, turbulence, spin)
		return
	var p := GPUParticles3D.new()
	p.amount = maxi(amount, 8)
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.randomness = 0.6
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var travel := vel * life
	m.emission_box_extents = Vector3(26, 14, 15) if vel.y > -10.0 else Vector3(26, 1, 15)
	p.position = Vector3(-travel.x * 0.5, 4.0 if vel.y > -10.0 else 16.0, -5.0)
	m.direction = vel.normalized()
	m.spread = 14.0 * spread
	m.initial_velocity_min = vel.length() * 0.6
	m.initial_velocity_max = vel.length() * 1.25
	m.gravity = Vector3.ZERO
	m.scale_min = 0.6
	m.scale_max = 1.4
	if spin > 0.0:
		m.particle_flag_rotate_y = true
		m.angular_velocity_min = -160.0
		m.angular_velocity_max = 160.0
	if turbulence > 0.0:
		m.turbulence_enabled = true
		m.turbulence_noise_strength = turbulence
		m.turbulence_noise_scale = 3.0
		m.turbulence_influence_min = 0.05
		m.turbulence_influence_max = 0.14
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.12, 1))
	fade.add_point(Vector2(0.85, 1))
	fade.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = fade
	m.scale_curve = ct
	p.process_material = m
	p.draw_pass_1 = mesh
	p.visibility_aabb = AABB(Vector3(-40, -30, -30), Vector3(80, 60, 60))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "rain":
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	add_child(p)
	fx.append(p)


## Godot's particle shader takes 13 seconds to compile in Chrome on Windows, so there the weather
## is one crowd of flakes moved by shaders3d/weather.gdshader.
func _add_lite(amount: int, vel: Vector3, mesh: Mesh, turbulence: float, spin: float) -> void:
	var look: StandardMaterial3D = mesh.surface_get_material(0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders3d/weather.gdshader")
	var c := look.albedo_color.srgb_to_linear() * (0.8 + minf(look.emission_energy_multiplier, 3.0) * 0.6)
	mat.set_shader_parameter("color", Vector4(c.r, c.g, c.b, look.albedo_color.a))
	mat.set_shader_parameter("vel", vel)
	mat.set_shader_parameter("swirl", turbulence * 0.6)
	mat.set_shader_parameter("spin", spin)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = maxi(amount, 8)
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.position = Vector3(0, 4, -5)
	n.custom_aabb = AABB(Vector3(-40, -30, -30), Vector3(80, 60, 60))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	fx.append(n)


func _mat(color: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = glow > 0.0
	m.emission = Color(color, 1.0)
	m.emission_energy_multiplier = glow
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# nothing big right in front of the lens
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA if color.a < 1.0 else BaseMaterial3D.DISTANCE_FADE_OBJECT_DITHER
	m.distance_fade_min_distance = 4.0
	m.distance_fade_max_distance = 7.5
	return m


func _dot(size: float, color: Color, glow: float) -> Mesh:
	var s := SphereMesh.new()
	s.radius = size
	s.height = size * 2.0
	s.radial_segments = 6
	s.rings = 3
	s.material = _mat(color, glow)
	return s


func _flake(size: Vector2, color: Color, glow: float) -> Mesh:
	var q := QuadMesh.new()
	q.size = size
	q.material = _mat(color, glow)
	return q


func _streak() -> Mesh:
	var q := BoxMesh.new()
	q.size = Vector3(0.012, 0.75, 0.012)
	q.material = _mat(Color(0.7, 0.8, 1.0, 0.32), 0.25)
	return q
