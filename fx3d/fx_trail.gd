extends Node3D
## A glowing ribbon left behind by whatever node this is a child of (dash, star power, stomps).

const Lite := preload("res://world3d/lite.gd")

const FxNode := preload("res://fx3d/fx_node.gd")
const POINTS := 26
const TIME := 0.32        # how long the ribbon remembers

var color := Color(1, 0.7, 0.3)
var width := 0.6
var strength := 0.0
var _on := true
var _path: Array = []     # [position, age]
var _mesh := ImmediateMesh.new()
var _view: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	_view = MeshInstance3D.new()
	_view.mesh = _mesh
	_view.top_level = true
	_view.material_override = FxNode.material("trail")
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)
	set_tint(color)


func set_active(on: bool) -> void:
	_on = on


func set_tint(c: Color) -> void:
	color = c
	if _view != null:
		Lite.give(_view, &"col", FxNode._raw(c))


func set_alpha(a: float) -> void:
	color.a = a


func set_speed(_s: float) -> void:
	pass


func stop(_time := 0.25) -> void:
	_on = false
	get_tree().create_timer(TIME, false).timeout.connect(queue_free)


func _process(delta: float) -> void:
	_t += delta
	strength = move_toward(strength, 1.0 if _on else 0.0, delta / 0.12)
	for p in _path:
		p[1] += delta
	while not _path.is_empty() and _path[-1][1] > TIME:
		_path.pop_back()
	var at := global_position
	if _on and (_path.is_empty() or at.distance_to(_path[0][0]) > 0.04):
		if not _path.is_empty() and at.distance_to(_path[0][0]) > 4.0:
			_path.clear()        # teleported: no streak across the level
		_path.push_front([at, 0.0])
		if _path.size() > POINTS:
			_path.pop_back()
	_mesh.clear_surfaces()
	if _path.size() < 3 or strength <= 0.0:
		return
	Lite.give(_view, &"life", Vector4(_t, strength * color.a, 0, 0))
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _path.size():
		var here: Vector3 = _path[i][0]
		var ahead: Vector3 = _path[maxi(i - 1, 0)][0]
		var behind: Vector3 = _path[mini(i + 1, _path.size() - 1)][0]
		var dir := (ahead - behind).normalized()
		var side := Vector3(-dir.y, dir.x, 0).normalized()
		var u := clampf(_path[i][1] / TIME, 0.0, 1.0)
		var w := width * 0.5 * (1.0 - u * 0.65)
		_mesh.surface_set_uv(Vector2(u, 0))
		_mesh.surface_add_vertex(here + side * w - Vector3(0, 0, 0.05))
		_mesh.surface_set_uv(Vector2(u, 1))
		_mesh.surface_add_vertex(here - side * w - Vector3(0, 0, 0.05))
	_mesh.surface_end()
