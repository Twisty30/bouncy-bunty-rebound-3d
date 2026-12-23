extends RefCounted
## The game on browsers and phones (Godot's Compatibility renderer). Materials light themselves
## there, see shaders3d/lite.gdshaderinc; this hands them the light of the world they are in.
## On the desktop renderer nothing here does anything.

static var on := RenderingServer.get_current_rendering_method() == "gl_compatibility"
## Portraits and icons stand this high up, which tells the shaders to use studio light.
static var studio := Vector3(0, 1000, 0) if on else Vector3.ZERO


static func _give(what: String, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set("lite_" + what, value)


static func _rgb(c: Color, energy: float = 1.0) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b) * energy


static func set_look(look: Dictionary, sun: Node3D, rim: Node3D) -> void:
	if not on:
		return
	_give("sun_dir", sun.transform.basis.z.normalized())
	_give("sun", _rgb(look["sun"], look["sun_energy"]))
	_give("rim_dir", rim.transform.basis.z.normalized())
	_give("rim", _rgb(look["rim"], look["rim_energy"]))
	_give("ambient", _rgb(look["ambient"], look["ambient_energy"] * 1.45))
	_give("sky_high", _rgb(look["sky_top"]))
	_give("sky_low", _rgb(look["haze"]))
	_give("lamp", _rgb(look.get("hero_color", Color.BLACK), look.get("hero", 0.0)))
	for i in 3:
		bear(i, Vector3(0, -999, 0))


## Where the bears are: for their lamp, and the round shadow under their feet.
static func bear(i: int, at: Vector3) -> void:
	if on and i < 3:
		_give("bear_" + "abc"[i], Vector4(at.x, at.y, at.z, 1.0))


## The same look as a StandardMaterial3D, but quick to compile.
static func solid(m: StandardMaterial3D) -> Material:
	if not on or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return m
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders3d/lite_solid.gdshader")
	s.set_shader_parameter("albedo", m.albedo_color)
	s.set_shader_parameter("rough", m.roughness)
	s.set_shader_parameter("metal", m.metallic)
	if m.albedo_texture != null:
		s.set_shader_parameter("albedo_tex", m.albedo_texture)
	if m.emission_enabled:
		if m.emission_texture != null:
			s.set_shader_parameter("glow_tex", m.emission_energy_multiplier)
		else:
			s.set_shader_parameter("glow", m.emission * m.emission_energy_multiplier)
	return s


# ---------------------------------------------------------------- values of a single object

## Sets a PER_OBJECT value of a shader. On Compatibility the object gets its own copy of its
## materials for that. tied: later put() calls on the original reach the copy too.
static func give(g: GeometryInstance3D, what: StringName, value: Variant, tied := false) -> void:
	if not on:
		g.set_instance_shader_parameter(what, value)
		return
	for m: ShaderMaterial in _own(g, tied):
		while m != null:
			m.set_shader_parameter(what, value)
			m = m.next_pass as ShaderMaterial


## Sets a value of a shared material, and of the copies tied to it.
static func put(m: ShaderMaterial, what: StringName, value: Variant) -> void:
	m.set_shader_parameter(what, value)
	if on and m.has_meta(&"copies"):
		for w: WeakRef in m.get_meta(&"copies"):
			var c: ShaderMaterial = w.get_ref()
			if c != null:
				c.set_shader_parameter(what, value)


static func _own(g: GeometryInstance3D, tied: bool) -> Array:
	if g.has_meta(&"own"):
		var had: Array = g.get_meta(&"own")
		if g.material_override == null or g.material_override in had:
			return had
	var out := []
	if g.material_override != null:
		if g.material_override is ShaderMaterial:
			g.material_override = _copy(g.material_override, tied)
			out.append(g.material_override)
	elif g is MeshInstance3D and g.mesh != null:
		for i in g.mesh.get_surface_count():
			var m: Material = g.get_active_material(i)
			if m is ShaderMaterial:
				var c := _copy(m, tied)
				g.set_surface_override_material(i, c)
				out.append(c)
	g.set_meta(&"own", out)
	return out


static func _copy(m: ShaderMaterial, tied: bool) -> ShaderMaterial:
	var c: ShaderMaterial = m.duplicate()
	c.remove_meta(&"copies")
	if m.next_pass is ShaderMaterial:
		c.next_pass = _copy(m.next_pass, tied)
	if tied:
		var all: Array = m.get_meta(&"copies", []).filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
		all.append(weakref(c))
		m.set_meta(&"copies", all)
	return c


# ---------------------------------------------------------------- no stutter later

## The effects any level may show. fx_bolt is slow to build, so only the levels that use it do.
const EFFECTS := ["fx_puffs", "fx_bits", "fx_flare", "fx_ring", "fx_slash", "fx_flame", "fx_trail", "fx_orb", "fx_chunks", "fx_solid",
	"fx_beam", "fx_crack", "fx_rune", "fx_ripple", "fx_wisp", "fx_spike", "fx_splash", "fx_saw", "fx_critter"]
static var warmed := {}


## Browsers and phones build a shader the first time something uses it, and the game stands still
## meanwhile. So right after a level is built, while the transition still covers the screen, show
## every material in it once on a ball the size of a crumb.
static func warm(root: Node, cam: Camera3D, extra: Array = []) -> void:
	if not on:
		return
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var many := n is MultiMeshInstance3D
		var g := n as GeometryInstance3D
		var mesh: Mesh = null
		if many and n.multimesh != null:
			mesh = n.multimesh.mesh
		elif n is MeshInstance3D:
			mesh = n.mesh
		var mats: Array = [g.material_override, g.material_overlay]
		if mesh != null:
			for i in mesh.get_surface_count():
				mats.append(n.get_active_material(i) if n is MeshInstance3D else mesh.surface_get_material(i))
		for m: Variant in mats:
			while m is ShaderMaterial:
				show_ball(m.shader, many, cam)
				m = m.next_pass
	for e in extra:
		show_ball(load("res://shaders3d/%s.gdshader" % e), false, cam)


static func show_ball(sh: Shader, many: bool, cam: Camera3D) -> void:
	var key := [sh, many]
	if sh == null or warmed.has(key):
		return
	warmed[key] = true
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var ball := SphereMesh.new()
	ball.radius = 0.004
	ball.height = 0.008
	ball.radial_segments = 4
	ball.rings = 2
	var n: GeometryInstance3D
	if many:
		n = MultiMeshInstance3D.new()
		n.multimesh = MultiMesh.new()
		n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		n.multimesh.mesh = ball
		n.multimesh.instance_count = 1
	else:
		n = MeshInstance3D.new()
		n.mesh = ball
	n.material_override = mat
	if sh.resource_path.get_file().begins_with("fx_"):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -50.0, Vector3.ONE * 100.0)
	n.position = Vector3(0, 0, -6)
	cam.add_child(n)
	cam.get_tree().create_timer(0.15, true, false, true).timeout.connect(n.queue_free)


## The extra lamps only light the ground here, and would make its shader twice as slow to build.
static func lamp(light: Light3D) -> void:
	light.visible = not on
