extends RefCounted
## Water and lava surfaces.

const Look := preload("res://world3d/look.gd")
static var cache := {}


static func material(theme: String, falls: bool = false, river: bool = false) -> ShaderMaterial:
	var key := "%s %s %s" % [theme, falls, river]
	if cache.has(key):
		return cache[key]
	var look := Look.of(theme)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders3d/water.gdshader")
	m.set_shader_parameter("noise_tex", Look.noise())
	m.set_shader_parameter("lava", look["base"] == "lava")
	m.set_shader_parameter("falls", falls)
	m.set_shader_parameter("shallow", look["water"])
	m.set_shader_parameter("deep", look["water_deep"])
	m.set_shader_parameter("clear", 1.6 if river else 0.9)
	m.set_shader_parameter("wave", 0.09 if river else 0.045)
	cache[key] = m
	return m


## A pool from tile column x0 to x1 (inclusive) with a sheet pouring down its front.
static func pool(theme: String, x0: int, x1: int) -> Node3D:
	var root := Node3D.new()
	var w := float(x1 - x0 + 1)
	var top := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(w, Look.Z_FRONT - Look.Z_BACK)
	plane.subdivide_width = int(w) * 3
	plane.subdivide_depth = 8
	top.mesh = plane
	top.position = Vector3(x0 + w / 2.0, -0.24, (Look.Z_FRONT + Look.Z_BACK) / 2.0)
	top.material_override = material(theme)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(top)
	var sheet := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.orientation = PlaneMesh.FACE_Z
	quad.size = Vector2(w, 6.0)
	quad.subdivide_width = int(w) * 3
	quad.subdivide_depth = 12
	sheet.mesh = quad
	sheet.position = Vector3(x0 + w / 2.0, -3.26, Look.Z_FRONT - 0.04)
	sheet.material_override = material(theme, true)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sheet)
	return root
