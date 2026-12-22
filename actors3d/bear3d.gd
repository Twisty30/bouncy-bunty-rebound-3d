extends Node3D
## A furry 3D bear: Bunty, Miss Bear, King Bear or the crystal-powered Rebound King.
## The game calls setup() once, then writes the state variables below every frame; the bear
## animates himself. Origin at his feet, 1 unit = 1 tile, about 1.1 units tall.
##
## The model is a handful of stiff, furry parts that overlap at the joints. Every frame a pose
## (one position and one rotation per joint) is mixed from the poses of everything he is doing
## right now, so nothing ever pops, and springs on the ears, tail and head do the rest.

const Data := preload("res://actors3d/bear_data.gd")
const BEAR := preload("res://models/bear.glb")
const HATS := preload("res://models/hats.glb")
const DOOM := preload("res://models/doomsday.glb")
const FUR := preload("res://shaders3d/fur.gdshader")
const SKIN := preload("res://shaders3d/fur_skin.gdshader")
const EYE := preload("res://shaders3d/bear_eye.gdshader")
const GHOST := preload("res://shaders3d/bear_ghost.gdshader")
const CLOTH := preload("res://shaders3d/bear_cloth.gdshader")
const METAL := preload("res://shaders3d/bear_metal.gdshader")
const GLOW := preload("res://shaders3d/bear_glow.gdshader")
const AURA := preload("res://shaders3d/bear_aura.gdshader")

## Joints of a pose: p = position offset, r = rotation. Near and far are seen from the camera
## while he faces right (near = his right side); poses are mirrored when he faces left.
enum {BODY_P, BODY_R, HEAD_P, HEAD_R, NEAR_ARM_P, NEAR_ARM_R, FAR_ARM_P, FAR_ARM_R,
	NEAR_LEG_P, NEAR_LEG_R, FAR_LEG_P, FAR_LEG_R, NEAR_EAR, FAR_EAR, TAIL, JOINTS}

const MIDDLE := 0.52                    # height he spins around in a flip
const GROOM := {                        # the hair lies flat, away from this spot (part space)
	"head": Vector3(0, 0.19, 0.42), "body": Vector3(0, 0.40, 0.10), "king_body": Vector3(0, 0.42, 0.10),
	"arm_l": Vector3(-0.03, 0.12, 0), "arm_r": Vector3(0.03, 0.12, 0),
	"leg_l": Vector3(0, 0.15, -0.02), "leg_r": Vector3(0, 0.15, -0.02),
	"ear_l": Vector3(0, -0.02, 0.03), "ear_r": Vector3(0, -0.02, 0.03),
	"tail": Vector3(0, 0.02, 0.06), "jaw": Vector3(0, 0.02, 0.16),
	"king_collar": Vector3(0, 0.40, 0), "king_ermine": Vector3(0, 0.75, 0),
}
const DOOM_GREEN := Color(0.30, 1.0, 0.42)

# ---- written by the game every frame
var facing := 1             # 1 right, -1 left
var run := 0.0              # ground speed / top speed
var grounded := true
var vy := 0.0               # units per second, + is up
var crouch := 0.0
var sliding := false
var dashing := false
var pounding := false
var pound_spin := 0.0       # 0..1 progress of the front flip that starts a ground pound
var stunned := false
var squash := Vector2.ONE   # x = width, y = height
var lean := 0.0             # radians, + = clockwise on screen
var flash := false
var star := false
var talking := false
var tint := Color.WHITE
var frozen_view := false    # always face the camera (portraits, shop)

# ---- the model
static var _parts := {}         # name -> {mesh, furry, xform, parent, at}: shared by every bear
static var _extras := {}        # the same for the hats, cape and costume
static var _maps: Array = []    # the two fur textures, with mipmaps
static var _mats := {}          # shared plain materials by name

var _who := ""
var _skin := ""
var _hat := ""
var _layers := 24
var _tilt := Node3D.new()       # lean and squash, on screen
var _turn := Node3D.new()       # which way he faces
var _flip := Node3D.new()       # spins in a ground pound
var _joint := {}                # name -> Node3D
var _rest := {}                 # name -> rest Transform3D
var _shells: Array = []         # MultiMeshInstance3D per furry part
var _solid: Array = []          # everything that isn't fur (flashes white with an overlay)
var _fur: ShaderMaterial
var _skin_mat: ShaderMaterial
var _eye: ShaderMaterial
var _white: ShaderMaterial      # the king's ermine
var _hang: Array = []           # materials of cloth that swings (cape, cloak)
var _bare: Array = []           # everything the DOOMSDAY costume covers
var _hat_node: Node3D
var _costume: Array = []        # nodes of the costume, empty when he isn't wearing it
var _ghosts := {}               # joint -> mesh used for after-images
var _shown_layers := 0

# ---- animation
var _pose := PackedVector3Array()
var _side := 0.0                # 0 facing right .. 1 facing left (mirrors the pose)
var _yaw := 0.6
var _yaw_v := 0.0
var _w := {"air": 0.0, "fall": 0.0, "crouch": 0.0, "slide": 0.0, "dash": 0.0, "pound": 0.0, "stun": 0.0, "run": 0.0, "star": 0.0, "talk": 0.0}
var _t := 0.0
var _hidden_t := 0.0
var _phase := 0.0               # of the run cycle, 0..1
var _spring := {}               # name -> [value, velocity] (Vector3)
var _last_pos := Vector3.INF
var _vel := Vector3.ZERO
var _acc := Vector3.ZERO
var _blink := 0.0
var _blink_t := 1.5
var _look := Vector2.ZERO       # where he is glancing, x = yaw, y = pitch
var _look_to := Vector2.ZERO
var _look_t := 2.0
var _twitch := [0.0, 0.0]
var _attack := 0
var _attack_t := 0.0
var _big_near := 0.0            # the swinging paw grows a little
var _big_far := 0.0
var _hurt_t := 0.0
var _cheer_t := 0.0
var _hop_t := 0.0
var _hop_y := 0.0
var _jaw := 0.0
var _was_flash := false
var _hat_ears := 0.0
var _hat_bob := 0.0

const ATTACK_TIME := [0.0, 0.26, 0.28, 0.38]
const CHEER_TIME := 1.15
const HOP_TIME := 0.42
const HURT_TIME := 0.35


func _init() -> void:
	_pose.resize(JOINTS)
	add_child(_tilt)
	_tilt.add_child(_turn)
	_flip.position.y = MIDDLE
	_turn.add_child(_flip)


## who: "BUNTY", "MISS BEAR", "KING BEAR" or "REBOUND KING". layers: how dense the fur may get.
func setup(who: String, skin_id := "classic", hat_id := "none", layers := 24) -> void:
	_who = who if Data.WHO.has(who) else "BUNTY"
	_layers = maxi(layers, 6)
	_load_parts()
	for c in _flip.get_children():
		_flip.remove_child(c)
		c.queue_free()
	_joint.clear()
	_rest.clear()
	_shells.clear()
	_solid.clear()
	_costume.clear()
	_bare.clear()
	_hang.clear()
	_ghosts.clear()
	_hat_node = null
	_skin = ""
	_hat = ""
	_make_materials()
	var king: bool = _info().get("king", false)
	var lashes: bool = _info().get("lashes", false)
	for part: String in _parts:
		if (part == "king_body" or part.begins_with("brow")) and not king:
			continue
		if (part.begins_with("lash") and not lashes) or (part == "tail" and king):
			continue
		if part == "body" and king:
			_add_joint(part, "king_body")
		elif part != "king_body":
			_add_joint(part, part)
	if king:
		_wear("king_collar", "body")
		_wear("king_cape", "body")
		# the cape lies on his back
		_joint["body"].get_node("fur").set_instance_shader_parameter("press", Vector4(0, 0.10, -0.30, 0.30))
	if _info().has("glow"):
		_add_aura(_info()["glow"], 0.45, null)
	dress(skin_id, hat_id)
	_apply_layers(_layers)


func _info() -> Dictionary:
	return Data.WHO[_who]


## Change fur colour, costume and hat at any time (the shop does).
func dress(skin_id: String, hat_id: String) -> void:
	if _joint.is_empty():
		return
	if not Data.SKINS.has(skin_id):
		skin_id = "classic"
	if not Data.HATS.has(hat_id):
		hat_id = "none"
	if hat_id == "none":
		hat_id = _info().get("hat", "none")
	if skin_id != _skin:
		_skin = skin_id
		var s: Dictionary = Data.SKINS[skin_id]
		for m: ShaderMaterial in [_fur, _skin_mat]:
			m.set_shader_parameter("hue", s.get("hue", 0.0))
			m.set_shader_parameter("sat", float(s.get("sat", 1.0)) * float(_info().get("sat", 1.0)))
			m.set_shader_parameter("val", s.get("val", 1.0))
			m.set_shader_parameter("rainbow", s.get("rainbow", 0.0))
		_fur.set_shader_parameter("shine", s.get("shine", 0.0))
		_put_costume(s.get("costume", false))
	_put_hat(hat_id)


func _put_costume(on: bool) -> void:
	for n: Node in _costume:
		_forget(n)
	_costume.clear()
	for n: Node3D in _bare:
		n.visible = not on
	if not on:
		return
	for part: String in ["head", "ear_l", "ear_r", "arm_l", "arm_r", "leg_l", "leg_r", "body"]:
		_costume.append(_wear("doom_" + part, part))
	_costume.append(_wear("doom_cloak", "body"))
	_add_aura(DOOM_GREEN, 0.50, _costume)


func _put_hat(hat_id: String) -> void:
	_hat = hat_id
	if _hat_node != null:
		_forget(_hat_node)
		for c in _hat_node.get_children():
			_forget(c)
		_hat_node = null
	var h: Dictionary = Data.HATS[hat_id]
	var masked := not _costume.is_empty()
	_hat_ears = 0.0 if masked else float(h.get("ears", 0.0))
	_hat_bob = h.get("bob", 0.0)
	var fur := _joint["head"].get_node_or_null("fur") as MultiMeshInstance3D
	if fur != null:
		fur.set_instance_shader_parameter("press", h.get("press", Vector4.ZERO))
	if not h.has("node"):
		return
	_hat_node = _wear(h["node"], "head")
	if hat_id == "king_crown":
		_wear("king_ermine", "head").reparent(_hat_node, false)
	if masked:      # the hood is thicker than his fur
		_hat_node.scale = Vector3.ONE * 1.12
		_hat_node.position += Vector3(0, 0.03, 0.045) if hat_id != "shades" else Vector3(0, -0.03, 0.02)
	_hat_node.set_meta("y", _hat_node.position.y)


## Take off something put on with _wear().
func _forget(n: Node) -> void:
	_solid.erase(n)
	_shells = _shells.filter(func(f: Node) -> bool: return f != n and f.get_parent() != n)
	if n.get_parent() != null:
		n.get_parent().remove_child(n)
	n.queue_free()


## Hang a piece of clothing on a joint.
func _wear(piece: String, joint: String) -> Node3D:
	var info: Dictionary = _extras[piece]
	var n: Node3D
	if info["furry"]:
		n = Node3D.new()
		_add_fur(n, piece, info["mesh"], _white, _white)
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = info["mesh"]
		for i in mi.mesh.get_surface_count():
			if piece in ["king_cape", "doom_cloak"]:      # each bear swings his own
				var m: ShaderMaterial = mi.mesh.surface_get_material(i).duplicate()
				m.set_shader_parameter("hang", 1.0)
				mi.set_surface_override_material(i, m)
				_hang.append(m)
		if piece == "halo":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_solid.append(mi)
		n = mi
	n.name = piece
	n.position = info["at"] - (_parts[joint]["at"] as Vector3)
	(_joint[joint] as Node3D).add_child(n)
	if piece.begins_with("doom_") and piece != "doom_cloak":
		_ghosts["doom_" + joint] = info["mesh"]
	return n


## A soft glow round his outline. Goes in list, if given, so it can be taken off again.
func _add_aura(color: Color, strength: float, list: Variant) -> void:
	var m := ShaderMaterial.new()
	m.shader = AURA
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("strength", strength)
	for part: String in ["head", "body"]:
		var mi := MeshInstance3D.new()
		mi.mesh = _parts[part]["mesh"]
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.sorting_offset = -1.0        # behind his fur
		(_joint[part] as Node3D).add_child(mi)
		if list != null:
			(list as Array).append(mi)


# ------------------------------------------------------------------ building him

static func _load_parts() -> void:
	if not _parts.is_empty():
		return
	for n in ["strands", "tufts"]:
		var im: Image = (load("res://textures3d/fur_%s.png" % n) as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.generate_mipmaps()
		_maps.append(ImageTexture.create_from_image(im))
	for pack: Array in [[BEAR, "bear", _parts], [HATS, "hats", _extras], [DOOM, "doomsday", _extras]]:
		var scene: Node = (pack[0] as PackedScene).instantiate()
		_collect(scene.get_node(pack[1]) if scene.has_node(pack[1]) else scene, "", pack[2], Vector3.ZERO)
		scene.free()


## Take the meshes out of the imported scene. They are copied without their LODs: the fur
## shells and the skin under them must stay exactly the same shape.
static func _collect(node: Node, parent: String, into: Dictionary, at: Vector3) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			var m: Mesh = c.mesh
			var mesh := ArrayMesh.new()
			for i in m.get_surface_count():
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i))
				mesh.surface_set_material(i, _plain(m.surface_get_material(i)))
			var furry := m.surface_get_material(0) != null and m.surface_get_material(0).resource_name == "fur"
			var here: Vector3 = at + c.transform.origin
			into[String(c.name)] = {"mesh": mesh, "furry": furry, "xform": c.transform, "parent": parent, "at": here}
			_collect(c, c.name, into, here)


## The hard bits' materials: glossy nose, horn claws, leathery pads.
static func _plain(from: Material) -> Material:
	var n: String = from.resource_name if from != null else ""
	if n in ["fur", "eye", ""]:
		return null
	if _mats.has(n):
		return _mats[n]
	var base := Color.WHITE
	if from is StandardMaterial3D:
		base = (from as StandardMaterial3D).albedo_color
	if n.begins_with("cloth") or n.begins_with("metal") or n in ["doom_eye", "halo_glow"]:
		var sm := ShaderMaterial.new()
		sm.shader = CLOTH if n.begins_with("cloth") else (METAL if n.begins_with("metal") else GLOW)
		sm.set_shader_parameter("color", base)
		match n:
			"cloth_red", "cloth_lining":
				sm.set_shader_parameter("velvet", 1.1)
				sm.set_shader_parameter("weave", 0.12)
			"cloth_ermine":
				sm.set_shader_parameter("ermine", 1.0)
				sm.set_shader_parameter("weave", 0.0)
			"cloth_petal", "cloth_leaf", "cloth_yellow":
				sm.set_shader_parameter("weave", 0.25)
			"metal_iron":
				sm.set_shader_parameter("rough", 0.42)
				sm.set_shader_parameter("wear", 1.0)
			"metal_darkiron":
				sm.set_shader_parameter("rough", 0.50)
				sm.set_shader_parameter("wear", 1.0)
			"metal_gold":
				sm.set_shader_parameter("lift", 0.22)
				sm.set_shader_parameter("rough", 0.24)
				sm.set_shader_parameter("wear", 0.3)
			"halo_glow":
				sm.set_shader_parameter("power", 2.0)
				sm.set_shader_parameter("pulse", 0.12)
		_mats[n] = sm
		return sm
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	match n:
		"nose":
			m.albedo_color = Color(0.045, 0.03, 0.03)
			m.roughness = 0.28
			m.clearcoat_enabled = true
			m.clearcoat_roughness = 0.12
		"claw":
			m.albedo_color = Color(0.70, 0.58, 0.45)
			m.roughness = 0.38
		"pad":
			m.albedo_color = Color(0.45, 0.25, 0.21)
			m.roughness = 0.62
		"mouth":
			m.albedo_color = Color(0.20, 0.045, 0.045)
			m.roughness = 0.6
		"tongue":
			m.albedo_color = Color(0.86, 0.36, 0.38)
			m.roughness = 0.4
		"lash":
			m.albedo_color = Color(0.05, 0.03, 0.05)
			m.roughness = 0.5
		"gem_red", "gem_blue", "gem_green":
			m.roughness = 0.04
			m.metallic = 0.35
			m.emission_enabled = true
			m.emission = base
			m.emission_energy_multiplier = 0.55
		"pearl":
			m.roughness = 0.2
			m.rim_enabled = true
			m.rim = 0.6
		"shade_frame":
			m.roughness = 0.16
			m.clearcoat_enabled = true
		"shade_lens":
			m.roughness = 0.03
			m.metallic = 0.6
			m.albedo_color = Color(0.05, 0.05, 0.09)
		"leather":
			m.roughness = 0.55
		"void":
			m.roughness = 0.9
	_mats[n] = m
	return m


func _make_materials() -> void:
	_fur = ShaderMaterial.new()
	_fur.shader = FUR
	_fur.set_shader_parameter("strands", _maps[0])
	_fur.set_shader_parameter("tufts", _maps[1])
	_skin_mat = ShaderMaterial.new()
	_skin_mat.shader = SKIN
	if _info().get("king", false):
		_white = ShaderMaterial.new()
		_white.shader = FUR
		_white.set_shader_parameter("strands", _maps[0])
		_white.set_shader_parameter("tufts", _maps[1])
	_eye = ShaderMaterial.new()
	_eye.shader = EYE
	_eye.set_shader_parameter("iris", _info().get("iris", Color(0.42, 0.17, 0.06)))
	if _info().has("glow"):
		var g: Color = _info()["glow"]
		_fur.set_shader_parameter("glow_color", g)
		_fur.set_shader_parameter("glow", 0.55)
		_fur.set_shader_parameter("rim_color", g.lightened(0.2))
		_fur.set_shader_parameter("rim_power", 1.2)
		_eye.set_shader_parameter("glow_color", g)
		_eye.set_shader_parameter("glow", 1.0)


func _add_joint(part: String, use: String) -> void:
	var info: Dictionary = _parts[use]
	var n := Node3D.new()
	n.name = part
	n.transform = info["xform"]
	(_joint[info["parent"]] if info["parent"] != "" else _flip).add_child(n)
	if info["parent"] == "":
		n.position.y -= MIDDLE
	_joint[part] = n
	_rest[part] = n.transform
	if info["furry"]:
		_ghosts[part] = info["mesh"]
		_add_fur(n, use, info["mesh"], _fur, _skin_mat)
		_bare.append_array(n.get_children())
		return
	var body := MeshInstance3D.new()
	body.mesh = info["mesh"]
	n.add_child(body)
	if part.begins_with("eye"):
		body.material_override = _eye
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_solid.append(body)
	_bare.append(body)


## The solid skin and, round it, the shells of hair.
func _add_fur(n: Node3D, use: String, mesh: Mesh, hair: ShaderMaterial, skin: ShaderMaterial) -> void:
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.name = "skin"
	if skin != hair:
		body.material_override = skin
	else:
		if not _mats.has("ermine_skin"):
			var m := ShaderMaterial.new()
			m.shader = SKIN
			_mats["ermine_skin"] = m
		body.material_override = _mats["ermine_skin"]
	n.add_child(body)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = _layers * 2
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	mm.custom_aabb = mesh.get_aabb().grow(0.1)
	var fur := MultiMeshInstance3D.new()
	fur.name = "fur"
	fur.multimesh = mm
	fur.material_override = hair
	fur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fur.set_instance_shader_parameter("groom_from", GROOM.get(use, Vector3(0, 0.1, 0)))
	n.add_child(fur)
	_shells.append(fur)
	_shown_layers = 0


func _apply_layers(n: int) -> void:
	_shown_layers = n
	for f: MultiMeshInstance3D in _shells:
		f.multimesh.visible_instance_count = n
		f.set_instance_shader_parameter("layers", float(n))


## Only as many layers as this size on screen needs: a dozen in play, more in a close-up.
func _pick_layers() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _shells.is_empty():
		return
	var tall := float(get_viewport().get_visible_rect().size.y)
	var px := tall / maxf(cam.size, 0.01)
	if cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
		px = tall / (2.0 * maxf(cam.global_position.distance_to(global_position), 0.2) * tan(deg_to_rad(cam.fov) * 0.5))
	px *= global_basis.get_scale().y
	var want := clampi(int(px * 0.05 * 0.9) + 8, 6, _layers * 2)
	if absi(want - _shown_layers) >= 3 or _shown_layers == 0:
		_apply_layers(want)


# ------------------------------------------------------------------ one-shot actions

## 1 = near paw swipe, 2 = far paw uppercut, 3 = both paws, crossing.
func attack(n: int) -> void:
	_attack = clampi(n, 1, 3)
	_attack_t = 0.0


func hurt() -> void:
	_hurt_t = HURT_TIME
	_attack = 0
	_kick("head", Vector3(-9.0, 0, signf(randf() - 0.5) * 4.0))
	_kick("ears", Vector3(-14.0, 0, 0))


## A victory hop with the arms up.
func cheer() -> void:
	_cheer_t = CHEER_TIME


## A small excited hop.
func hop() -> void:
	_hop_t = HOP_TIME


## A cheap glowing copy of the current pose for after-images. The caller adds it to the scene
## (it already has its global transform), fades it with set_alpha() and frees it.
func snapshot(color: Color, alpha: float) -> Node3D:
	var g := Ghost.new()
	if not _mats.has("ghost"):
		var m := ShaderMaterial.new()
		m.shader = GHOST
		_mats["ghost"] = m
	var dressed := not _costume.is_empty()
	for part: String in ["body", "head", "ear_l", "ear_r", "arm_l", "arm_r", "leg_l", "leg_r", "tail"]:
		var key := "doom_" + part if dressed else part
		if not _joint.has(part) or not _ghosts.has(key):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = _ghosts[key]
		mi.material_override = _mats["ghost"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = _to_me(_joint[part])
		mi.set_instance_shader_parameter("puff", 0.0 if dressed else 0.03)
		g.add_child(mi)
	g.color = color
	g.set_alpha(alpha)
	g.transform = global_transform if is_inside_tree() else transform
	return g


func _to_me(n: Node3D) -> Transform3D:
	var x := n.transform
	var p := n.get_parent_node_3d()
	while p != null and p != self:
		x = p.transform * x
		p = p.get_parent_node_3d()
	return x


class Ghost extends Node3D:
	var color := Color.WHITE

	func set_alpha(a: float) -> void:
		for c in get_children():
			(c as MeshInstance3D).set_instance_shader_parameter("ghost", Color(color.r, color.g, color.b, a))


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if _joint.is_empty():
		return
	# asleep while hidden, but not for the short gaps of the hurt blink
	_hidden_t = 0.0 if is_visible_in_tree() else _hidden_t + delta
	if _hidden_t > 0.25:
		_last_pos = Vector3.INF
		return
	var dt := minf(delta, 0.05)
	_t += dt
	_measure(maxf(delta, 0.0001))
	_pick_layers()
	_weigh(dt)
	_make_pose(dt)
	_face(dt)
	_apply(dt)
	_dress_up(dt)


## His own speed and jolts, from how the game moves him: they drive the fur and the springs.
func _measure(delta: float) -> void:
	var p := global_position
	if _last_pos == Vector3.INF or p.distance_to(_last_pos) > 2.5:
		_last_pos = p
	var v := (p - _last_pos) / delta
	_last_pos = p
	var smooth_v := _vel.lerp(v, 1.0 - exp(-30.0 * delta))
	_acc = ((smooth_v - _vel) / delta).limit_length(90.0)
	_vel = smooth_v


func _ease_to(key: String, target: float, rate: float, dt: float) -> void:
	_w[key] = lerpf(_w[key], target, 1.0 - exp(-rate * dt))


func _weigh(dt: float) -> void:
	var air := not grounded and not sliding
	_ease_to("air", 1.0 if air else 0.0, 16.0 if air else 22.0, dt)
	_ease_to("fall", smoothstep(3.0, -4.0, vy), 12.0, dt)
	_ease_to("crouch", crouch, 24.0, dt)
	_ease_to("slide", 1.0 if sliding else 0.0, 16.0, dt)
	_ease_to("dash", 1.0 if dashing else 0.0, 38.0 if dashing else 14.0, dt)
	_ease_to("pound", 1.0 if pounding else 0.0, 34.0 if pounding else 14.0, dt)
	_ease_to("stun", 1.0 if (stunned or _hurt_t > 0.0) else 0.0, 26.0 if stunned else 10.0, dt)
	_ease_to("run", run if grounded else run * 0.4, 14.0, dt)
	_ease_to("star", 1.0 if star else 0.0, 10.0, dt)
	_ease_to("talk", 1.0 if talking else 0.0, 12.0, dt)
	_hurt_t = maxf(_hurt_t - dt, 0.0)


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _mix(a: PackedVector3Array, b: PackedVector3Array, w: float) -> void:
	if w < 0.002:
		return
	for i in JOINTS:
		a[i] = a[i].lerp(b[i], w)


static func _blank() -> PackedVector3Array:
	var p := PackedVector3Array()
	p.resize(JOINTS)
	return p


func _make_pose(dt: float) -> void:
	var run_w := smoothstep(0.03, 0.35, float(_w["run"]))
	var p := _pose_idle()
	_phase = fposmod(_phase + dt * lerpf(1.5, 3.1, clampf(_w["run"], 0.0, 1.3)) * clampf(float(_w["run"]) * 4.0, 0.0, 1.0), 1.0)
	_mix(p, _pose_run(), run_w)
	_mix(p, _pose_crouch(run_w), _w["crouch"])
	if _w["air"] > 0.002:
		var a := _pose_rise()
		_mix(a, _pose_fall(), _w["fall"])
		_mix(p, a, _w["air"])
	if _w["slide"] > 0.002:
		_mix(p, _pose_slide(), _w["slide"])
	if _w["dash"] > 0.002:
		_mix(p, _pose_dash(), _w["dash"])
	if _w["pound"] > 0.002:
		_mix(p, _pose_pound(), _w["pound"])
	if _w["stun"] > 0.002:
		_mix(p, _pose_stun(), _w["stun"])
	# a real little leap between steps
	var gap := (fposmod(_phase, 0.5) - 0.36) / 0.14
	_hop_y = _arc(clampf(gap, 0.0, 1.0)) * 0.055 * run_w * smoothstep(0.5, 1.0, float(_w["run"])) * (1.0 - float(_w["air"])) * (1.0 - float(_w["dash"]))
	_cheer(p, dt)
	_swing(p, dt)
	# glancing around, talking
	var calm := (1.0 - run_w * 0.7) * (1.0 - float(_w["dash"])) * (1.0 - float(_w["pound"]))
	p[HEAD_R] += _v(-_look.y, _look.x, -_look.x * 0.18) * calm
	if _w["talk"] > 0.002:
		var tw: float = _w["talk"]
		p[HEAD_R] += _v(sin(_t * 9.0) * 0.045 + 0.02, sin(_t * 3.1) * 0.07, sin(_t * 4.3) * 0.06) * tw
		p[NEAR_ARM_R] += _v(-0.35 - 0.30 * sin(_t * 4.7), 0, -0.10) * tw * (1.0 - run_w)
		p[FAR_ARM_R] += _v(-0.20 - 0.25 * sin(_t * 3.7 + 1.0), 0, 0.10) * tw * (1.0 - run_w)
	_pose = p


# ------------------------------------------------------------------ the poses
# Rotations: x + tips forward (arms and legs: x - swings them forward and up), y + turns
# toward his left, z + tips toward his right. near = his right side.

func _pose_idle() -> PackedVector3Array:
	var p := _blank()
	var br := sin(_t * 2.6)
	var sw := sin(_t * 0.9)
	p[BODY_P] = _v(sw * 0.010, br * 0.006, 0)
	p[BODY_R] = _v(0.02 + br * 0.012, sw * 0.03, -sw * 0.028)
	p[HEAD_P] = _v(0, br * 0.005, 0)
	p[HEAD_R] = _v(-0.03 - br * 0.018, -sw * 0.02, sw * 0.045)
	p[NEAR_ARM_R] = _v(-0.10 + br * 0.03, 0, -0.10 - br * 0.05)
	p[FAR_ARM_R] = _v(-0.10 + br * 0.03, 0, 0.10 + br * 0.05)
	p[NEAR_LEG_R] = _v(0, -0.16, 0)
	p[FAR_LEG_R] = _v(0, 0.16, 0)
	p[TAIL] = _v(0, sin(_t * 5.2) * 0.12 * smoothstep(0.4, 1.0, sin(_t * 0.7)), 0)
	return p


## One foot of the run cycle: x = forward (1) .. back (-1), y = lift 0..1.
static func _foot(ph: float, planted: float) -> Vector2:
	ph = fposmod(ph, 1.0)
	if ph < planted:
		return Vector2(lerpf(1.0, -1.0, ph / planted), 0.0)
	var u := (ph - planted) / (1.0 - planted)
	return Vector2(lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, u)), sin(u * PI))


func _pose_run() -> PackedVector3Array:
	var p := _blank()
	var a := clampf(_w["run"], 0.0, 1.35)
	var k := lerpf(0.45, 1.0, minf(a, 1.0)) * (1.0 + maxf(a - 1.0, 0.0) * 0.4)
	var planted := lerpf(0.55, 0.36, minf(a, 1.0))
	var near := _foot(_phase, planted)
	var far := _foot(_phase + 0.5, planted)
	# highest when both feet are off the ground, lowest while a foot takes the weight
	var beat := cos((_phase - planted * 0.45) * 2.0 * TAU)
	var twist := (near.x - far.x) * 0.5
	p[NEAR_LEG_P] = _v(0, near.y * 0.085 * k, near.x * 0.075 * k)
	p[NEAR_LEG_R] = _v(-near.x * 0.78 * k + near.y * 0.35 * k, 0, 0)
	p[FAR_LEG_P] = _v(0, far.y * 0.085 * k, far.x * 0.075 * k)
	p[FAR_LEG_R] = _v(-far.x * 0.78 * k + far.y * 0.35 * k, 0, 0)
	p[BODY_P] = _v(0, (0.5 - 0.5 * beat) * 0.080 * k - 0.014, 0.02 * a)
	p[BODY_R] = _v(0.10 + 0.13 * a + beat * 0.035 * k, -twist * 0.24 * k, (near.y - far.y) * 0.075 * k)
	p[HEAD_P] = _v(0, -beat * 0.010 * k, 0.01 * a)
	p[HEAD_R] = _v(-0.07 - 0.10 * a - beat * 0.05 * k, twist * 0.22 * k, -(near.y - far.y) * 0.085 * k)
	p[NEAR_ARM_R] = _v(near.x * 1.05 * k - 0.25, 0, -0.42 * k)
	p[FAR_ARM_R] = _v(far.x * 1.05 * k - 0.25, 0, 0.42 * k)
	p[NEAR_EAR] = _v(-0.10 * a - beat * 0.05, 0, 0)
	p[FAR_EAR] = p[NEAR_EAR]
	p[TAIL] = _v(0.15 * a, twist * 0.5 * k, 0)
	return p


func _pose_crouch(moving: float) -> PackedVector3Array:
	var p := _blank()
	var br := sin(_t * 3.2)
	var near := _foot(_phase, 0.55) * moving
	var far := _foot(_phase + 0.5, 0.55) * moving
	p[BODY_P] = _v(0, -0.085 + br * 0.004, -0.02)
	p[BODY_R] = _v(0.30, -(near.x - far.x) * 0.10, (near.y - far.y) * 0.06)
	p[HEAD_P] = _v(0, -0.085, 0.045)
	p[HEAD_R] = _v(-0.26 + br * 0.015, 0, 0)
	p[NEAR_ARM_R] = _v(-0.62 + near.x * 0.4, 0, -0.42)
	p[FAR_ARM_R] = _v(-0.62 + far.x * 0.4, 0, 0.42)
	p[NEAR_LEG_P] = _v(-0.045, -0.012 + near.y * 0.05, 0.035 + near.x * 0.04)
	p[NEAR_LEG_R] = _v(-0.18 - near.x * 0.35, -0.42, 0)
	p[FAR_LEG_P] = _v(0.045, -0.012 + far.y * 0.05, 0.035 + far.x * 0.04)
	p[FAR_LEG_R] = _v(-0.18 - far.x * 0.35, 0.42, 0)
	p[NEAR_EAR] = _v(-0.45, 0, 0.35)
	p[FAR_EAR] = _v(-0.45, 0, -0.35)
	p[TAIL] = _v(-0.3, 0, 0)
	return p


func _pose_rise() -> PackedVector3Array:
	var p := _blank()
	p[BODY_P] = _v(0, 0.02, 0)
	p[BODY_R] = _v(-0.10, -0.10, 0)
	p[HEAD_P] = _v(0, 0.012, 0)
	p[HEAD_R] = _v(-0.24, 0.06, 0)
	p[NEAR_ARM_P] = _v(-0.09, 0.05, 0.06)
	p[NEAR_ARM_R] = _v(0.45, 0, -2.20)
	p[FAR_ARM_P] = _v(0.09, 0.05, 0.08)
	p[FAR_ARM_R] = _v(0.55, 0, 2.10)
	p[NEAR_LEG_P] = _v(0, 0.045, 0.05)
	p[NEAR_LEG_R] = _v(-0.95, -0.1, 0)
	p[FAR_LEG_P] = _v(0, 0.02, -0.04)
	p[FAR_LEG_R] = _v(0.55, 0.1, 0)
	p[NEAR_EAR] = _v(-0.32, 0, 0.12)
	p[FAR_EAR] = _v(-0.32, 0, -0.12)
	p[TAIL] = _v(0.5, 0, 0)
	return p


func _pose_fall() -> PackedVector3Array:
	var p := _blank()
	var f := sin(_t * 21.0)
	var g := sin(_t * 21.0 + 1.9)
	p[BODY_P] = _v(0, 0.02, 0)
	p[BODY_R] = _v(0.14, 0.05 * f, 0.03 * g)
	p[HEAD_P] = _v(0, 0.015, 0)
	p[HEAD_R] = _v(0.10, -0.04 * f, 0)
	p[NEAR_ARM_P] = _v(-0.07, 0.02, 0.06)
	p[NEAR_ARM_R] = _v(0.25 + 0.30 * g, 0, -1.80 + 0.38 * f)
	p[FAR_ARM_P] = _v(0.07, 0.02, 0.09)
	p[FAR_ARM_R] = _v(0.35 - 0.30 * g, 0, 1.80 + 0.38 * f)
	p[NEAR_LEG_P] = _v(-0.01, 0.02, 0.03)
	p[NEAR_LEG_R] = _v(-0.50 + 0.30 * g, 0, -0.18)
	p[FAR_LEG_P] = _v(0.01, 0.02, 0.0)
	p[FAR_LEG_R] = _v(-0.10 - 0.30 * g, 0, 0.18)
	p[NEAR_EAR] = _v(0.10, 0, -0.14)
	p[FAR_EAR] = _v(0.10, 0, 0.14)
	p[TAIL] = _v(-0.6, 0, 0)
	return p


## His back is against the wall, one paw reaching up to hold on, looking for the way out.
func _pose_slide() -> PackedVector3Array:
	var p := _blank()
	var j := sin(_t * 26.0) * 0.012
	p[BODY_P] = _v(j, 0.0, -0.06)
	p[BODY_R] = _v(-0.16, 0, 0.04)
	p[HEAD_R] = _v(0.12, 0.30, -0.05)
	p[NEAR_ARM_P] = _v(-0.08, 0.05, -0.05)
	p[NEAR_ARM_R] = _v(-0.55 + j * 4.0, 0, -2.25)
	p[FAR_ARM_P] = _v(0.03, 0, -0.02)
	p[FAR_ARM_R] = _v(0.75, 0, 0.75)
	p[NEAR_LEG_P] = _v(0, 0.05, 0.05)
	p[NEAR_LEG_R] = _v(-0.85, -0.2, 0)
	p[FAR_LEG_P] = _v(0, -0.01, -0.05)
	p[FAR_LEG_R] = _v(0.25, 0.25, 0)
	p[NEAR_EAR] = _v(0.12, 0, -0.1)
	p[FAR_EAR] = _v(0.12, 0, 0.1)
	return p


func _pose_dash() -> PackedVector3Array:
	var p := _blank()
	var f := sin(_t * 40.0) * 0.06
	p[BODY_P] = _v(0, 0.20, -0.02)
	p[BODY_R] = _v(1.22, 0, 0)
	p[HEAD_P] = _v(0, -0.02, 0.04)
	p[HEAD_R] = _v(-1.02, 0, 0)
	p[NEAR_ARM_P] = _v(0.02, 0.27, 0.20)
	p[NEAR_ARM_R] = _v(-2.95, 0, -0.12)
	p[FAR_ARM_P] = _v(-0.02, 0.20, 0.20)
	p[FAR_ARM_R] = _v(-2.80 + f, 0, 0.20)
	p[NEAR_LEG_P] = _v(0, 0.17, -0.21)
	p[NEAR_LEG_R] = _v(1.30 + f, 0, 0)
	p[FAR_LEG_P] = _v(0, 0.23, -0.19)
	p[FAR_LEG_R] = _v(1.55 - f, 0, 0)
	p[NEAR_EAR] = _v(-0.85, 0, 0.2)
	p[FAR_EAR] = _v(-0.85, 0, -0.2)
	p[TAIL] = _v(0.4, 0, 0)
	return p


## Curls into a ball for the flip, then drops bottom first with the fists up.
func _pose_pound() -> PackedVector3Array:
	var ball := _blank()
	ball[BODY_P] = _v(0, 0.02, 0)
	ball[BODY_R] = _v(0.42, 0, 0)
	ball[HEAD_P] = _v(0, -0.05, 0.03)
	ball[HEAD_R] = _v(0.28, 0, 0)
	ball[NEAR_ARM_R] = _v(-1.25, 0.35, -0.10)
	ball[FAR_ARM_R] = _v(-1.25, -0.35, 0.10)
	ball[NEAR_LEG_P] = _v(0, 0.10, 0.08)
	ball[NEAR_LEG_R] = _v(-1.35, 0, 0)
	ball[FAR_LEG_P] = ball[NEAR_LEG_P]
	ball[FAR_LEG_R] = ball[NEAR_LEG_R]
	ball[NEAR_EAR] = _v(-0.5, 0, 0)
	ball[FAR_EAR] = ball[NEAR_EAR]
	var p := _blank()
	p[BODY_P] = _v(0, -0.02, -0.02)
	p[BODY_R] = _v(-0.22, 0, 0)
	p[HEAD_P] = _v(0, -0.02, 0.02)
	p[HEAD_R] = _v(0.34, 0, 0)
	p[NEAR_ARM_P] = _v(-0.09, 0.07, 0.05)
	p[NEAR_ARM_R] = _v(0.35, 0, -2.35)
	p[FAR_ARM_P] = _v(0.09, 0.07, 0.07)
	p[FAR_ARM_R] = _v(0.35, 0, 2.35)
	p[NEAR_LEG_P] = _v(-0.01, 0.055, 0.10)
	p[NEAR_LEG_R] = _v(-1.45, -0.25, 0)
	p[FAR_LEG_P] = _v(0.01, 0.055, 0.10)
	p[FAR_LEG_R] = _v(-1.45, 0.25, 0)
	p[NEAR_EAR] = _v(0.25, 0, -0.1)
	p[FAR_EAR] = _v(0.25, 0, 0.1)
	p[TAIL] = _v(-0.6, 0, 0)
	_mix(ball, p, smoothstep(0.70, 1.0, pound_spin))
	return ball


func _pose_stun() -> PackedVector3Array:
	var p := _blank()
	var f := sin(_t * 24.0)
	p[BODY_P] = _v(0, 0.02, -0.03)
	p[BODY_R] = _v(-0.40, 0, 0.05 * f)
	p[HEAD_R] = _v(-0.20 + 0.10 * cos(_t * 13.0), 0, 0.17 * sin(_t * 13.0))
	p[NEAR_ARM_P] = _v(-0.07, 0.02, 0.06)
	p[NEAR_ARM_R] = _v(0.50 + 0.30 * f, 0, -1.70 + 0.2 * f)
	p[FAR_ARM_P] = _v(0.07, 0.02, 0.09)
	p[FAR_ARM_R] = _v(0.60 - 0.30 * f, 0, 1.70 + 0.2 * f)
	p[NEAR_LEG_P] = _v(0, 0.04, 0.07)
	p[NEAR_LEG_R] = _v(-0.95 + 0.2 * f, -0.2, 0)
	p[FAR_LEG_P] = _v(0, 0.02, 0.05)
	p[FAR_LEG_R] = _v(-0.60 - 0.2 * f, 0.2, 0)
	p[NEAR_EAR] = _v(-0.5, 0, 0.45)
	p[FAR_EAR] = _v(-0.5, 0, -0.45)
	return p


## Cheering and the little hop: they move the whole bear, so they go on top of the pose.
func _cheer(p: PackedVector3Array, dt: float) -> void:
	if _cheer_t > 0.0:
		_cheer_t -= dt
		var u := 1.0 - maxf(_cheer_t, 0.0) / CHEER_TIME
		var w := smoothstep(0.0, 0.10, u) * smoothstep(1.0, 0.84, u)
		var c := _blank()
		var wave := sin(_t * 17.0)
		# crouch, big hop, small hop
		var up := 0.0
		var dip := 0.0
		if u < 0.14:
			dip = sin(u / 0.14 * PI)
		elif u < 0.58:
			up = _arc((u - 0.14) / 0.44) * 0.40
		elif u < 0.66:
			dip = sin((u - 0.58) / 0.08 * PI)
		elif u < 0.90:
			up = _arc((u - 0.66) / 0.24) * 0.13
		else:
			dip = sin((u - 0.90) / 0.10 * PI) * 0.6
		_hop_y = up
		c[BODY_P] = _v(0, -0.06 * dip, 0)
		c[BODY_R] = _v(-0.08 + dip * 0.2, 0, wave * 0.05)
		c[HEAD_R] = _v(-0.22, 0, -wave * 0.07)
		c[NEAR_ARM_P] = _v(-0.10, 0.07, 0.04)
		c[NEAR_ARM_R] = _v(0.25, 0, -2.40 + wave * 0.22)
		c[FAR_ARM_P] = _v(0.10, 0.07, 0.04)
		c[FAR_ARM_R] = _v(0.25, 0, 2.40 + wave * 0.22)
		c[NEAR_LEG_P] = _v(-0.01, up * 0.12, 0)
		c[NEAR_LEG_R] = _v(-up * 1.2, -0.25, -up * 1.1)
		c[FAR_LEG_P] = _v(0.01, up * 0.12, 0)
		c[FAR_LEG_R] = _v(up * 0.8, 0.25, up * 1.1)
		_mix(p, c, w)
	if _hop_t > 0.0:
		_hop_t -= dt
		var u := 1.0 - maxf(_hop_t, 0.0) / HOP_TIME
		var up := _arc(clampf((u - 0.18) / 0.62, 0.0, 1.0))
		var dip := sin(clampf(u / 0.18, 0.0, 1.0) * PI) + sin(clampf((u - 0.80) / 0.20, 0.0, 1.0) * PI)
		_hop_y += up * 0.16
		p[BODY_P] += _v(0, -0.045 * dip, 0)
		p[BODY_R] += _v(0.10 * dip - 0.06 * up, 0, 0)
		p[NEAR_ARM_R] = p[NEAR_ARM_R].lerp(_v(-1.5, 0, -0.9), up * 0.8)
		p[FAR_ARM_R] = p[FAR_ARM_R].lerp(_v(-1.5, 0, 0.9), up * 0.8)
		p[NEAR_LEG_R] += _v(0.35, 0, 0) * up
		p[FAR_LEG_R] += _v(0.35, 0, 0) * up


static func _arc(u: float) -> float:
	return 4.0 * u * (1.0 - u)


## The claws. A swing is three keys: wound up, through the target, follow-through.
func _swing(p: PackedVector3Array, dt: float) -> void:
	_big_near = 0.0
	_big_far = 0.0
	if _attack == 0:
		return
	_attack_t += dt
	var long: float = ATTACK_TIME[_attack]
	var u := _attack_t / long
	if u >= 1.0:
		_attack = 0
		return
	var a := _blank()
	var b := _blank()
	var c := _blank()
	match _attack:
		1:
			a[NEAR_ARM_P] = _v(-0.10, 0.07, 0.02)
			a[NEAR_ARM_R] = _v(0.10, 0, -2.45)
			b[NEAR_ARM_P] = _v(0.02, 0.06, 0.20)
			b[NEAR_ARM_R] = _v(-1.55, 0.30, -0.10)
			c[NEAR_ARM_P] = _v(0.05, -0.01, 0.16)
			c[NEAR_ARM_R] = _v(-0.70, 0.70, 0.35)
			a[FAR_ARM_R] = _v(-0.6, 0, 0.5)
			b[FAR_ARM_R] = _v(0.7, 0, 0.6)
			c[FAR_ARM_R] = _v(0.8, 0, 0.5)
			a[BODY_R] = _v(-0.10, -0.55, 0)
			b[BODY_R] = _v(0.26, 0.55, 0)
			c[BODY_R] = _v(0.34, 0.75, 0)
			b[BODY_P] = _v(0, 0, 0.09)
			c[BODY_P] = _v(0, -0.02, 0.08)
			a[HEAD_R] = _v(0, 0.35, 0)
			b[HEAD_R] = _v(-0.12, -0.35, 0.06)
			c[HEAD_R] = _v(-0.18, -0.50, 0.08)
		2:
			a[FAR_ARM_P] = _v(0, -0.02, -0.02)
			a[FAR_ARM_R] = _v(0.75, 0, 0.25)
			b[FAR_ARM_P] = _v(-0.03, 0.04, 0.22)
			b[FAR_ARM_R] = _v(-1.65, -0.35, 0.05)
			c[FAR_ARM_P] = _v(0.0, 0.20, 0.25)
			c[FAR_ARM_R] = _v(-2.75, -0.2, 0.10)
			a[NEAR_ARM_R] = _v(-0.5, 0, -0.5)
			b[NEAR_ARM_R] = _v(0.6, 0, -0.55)
			c[NEAR_ARM_R] = _v(0.75, 0, -0.5)
			a[BODY_R] = _v(0.30, 0.50, 0)
			b[BODY_R] = _v(0.02, -0.45, 0)
			c[BODY_R] = _v(-0.20, -0.65, 0)
			a[BODY_P] = _v(0, -0.04, 0)
			b[BODY_P] = _v(0, 0.05, 0.08)
			c[BODY_P] = _v(0, 0.08, 0.06)
			a[HEAD_R] = _v(-0.1, -0.3, 0)
			b[HEAD_R] = _v(-0.16, 0.30, -0.06)
			c[HEAD_R] = _v(-0.24, 0.45, -0.08)
		3:
			a[NEAR_ARM_P] = _v(-0.11, 0.08, 0.02)
			a[NEAR_ARM_R] = _v(0.10, 0, -2.45)
			a[FAR_ARM_P] = _v(0.11, 0.08, 0.02)
			a[FAR_ARM_R] = _v(0.10, 0, 2.45)
			b[NEAR_ARM_P] = _v(0.02, 0.06, 0.22)
			b[NEAR_ARM_R] = _v(-1.65, 0.35, 0.0)
			b[FAR_ARM_P] = _v(-0.02, 0.06, 0.22)
			b[FAR_ARM_R] = _v(-1.65, -0.35, 0.0)
			c[NEAR_ARM_P] = _v(0.08, -0.02, 0.17)
			c[NEAR_ARM_R] = _v(-0.60, 0.85, 0.45)
			c[FAR_ARM_P] = _v(-0.08, -0.02, 0.17)
			c[FAR_ARM_R] = _v(-0.60, -0.85, -0.45)
			a[BODY_R] = _v(-0.34, 0, 0)
			b[BODY_R] = _v(0.42, 0, 0)
			c[BODY_R] = _v(0.58, 0, 0)
			a[BODY_P] = _v(0, 0.05, -0.04)
			b[BODY_P] = _v(0, 0.02, 0.13)
			c[BODY_P] = _v(0, -0.04, 0.12)
			a[HEAD_R] = _v(-0.10, 0, 0)
			b[HEAD_R] = _v(-0.30, 0, 0)
			c[HEAD_R] = _v(-0.42, 0, 0)
	for k in [a, b, c]:
		k[HEAD_P] = p[HEAD_P]
	# a lunging step, unless he is in the air
	var step := (1.0 - float(_w["air"])) * (0.6 if _attack < 3 else 1.0)
	for k in [a, b, c]:
		k[NEAR_LEG_P] = p[NEAR_LEG_P]
		k[NEAR_LEG_R] = p[NEAR_LEG_R] + _v(0.45 * step if k != a else 0.0, 0, 0)
		k[FAR_LEG_P] = p[FAR_LEG_P] + _v(0, 0, 0.05 * step if k != a else 0.0)
		k[FAR_LEG_R] = p[FAR_LEG_R] + _v(-0.45 * step if k != a else 0.0, 0, 0)
		k[NEAR_EAR] = _v(-0.3, 0, 0)
		k[FAR_EAR] = _v(-0.3, 0, 0)
	if _attack == 2:
		_hop_y += _arc(clampf((u - 0.1) / 0.7, 0.0, 1.0)) * 0.07 * step
	elif _attack == 3:
		_hop_y += _arc(clampf(u / 0.45, 0.0, 1.0)) * 0.09 * step
	# snappy: 12% wind-up, through by 40%, then ease out
	if u < 0.40:
		_mix(a, b, smoothstep(0.12, 0.40, u))
	else:
		a = b
		var o := clampf((u - 0.40) / 0.25, 0.0, 1.0)
		_mix(a, c, 1.0 - (1.0 - o) * (1.0 - o))
	var on := smoothstep(0.0, 0.10, u) * smoothstep(1.0, 0.68, u)
	_mix(p, a, on)
	# cartoon rule: a paw that hits is a bigger paw
	_big_near = on if _attack != 2 else 0.0
	_big_far = on if _attack != 1 else 0.0


# ------------------------------------------------------------------ putting it on the model

func _face(dt: float) -> void:
	# at a wall he turns his back to it
	var way := -facing if sliding else facing
	var angle := lerpf(36.0, 68.0, smoothstep(0.02, 0.6, float(_w["run"])))
	angle = lerpf(angle, 60.0, _w["air"])
	angle = lerpf(angle, 48.0, _w["slide"])
	angle = lerpf(angle, 78.0, maxf(_w["dash"], _w["pound"]))
	if _attack != 0:
		angle = maxf(angle, 62.0)
	if _cheer_t > 0.0:
		angle = 20.0
	if not _costume.is_empty():
		angle *= 0.80        # or the hood would hide the mask
	var to := deg_to_rad(angle) * way
	if frozen_view:
		to = deg_to_rad(6.0) * way
	# a critically damped spring: quick, and it swings through the camera side
	var k := 17.0
	var x := _yaw - to
	var e := exp(-k * dt)
	var tmp := (_yaw_v + k * x) * dt
	_yaw_v = (_yaw_v - k * tmp) * e
	_yaw = to + (x + tmp) * e
	_side = clampf(0.5 - _yaw / deg_to_rad(44.0), 0.0, 1.0)
	_side = smoothstep(0.0, 1.0, _side)


## Damped spring toward target. Returns the new value.
func _bounce_to(key: String, target: Vector3, stiff: float, damp: float, dt: float) -> Vector3:
	if not _spring.has(key):
		_spring[key] = [target, Vector3.ZERO]
	var s: Array = _spring[key]
	var left := dt
	while left > 0.0:      # small steps, so a slow frame can't blow it up
		var h := minf(left, 1.0 / 120.0)
		s[1] += ((target - s[0]) * stiff - s[1] * damp) * h
		s[0] += s[1] * h
		left -= h
	return s[0]


func _kick(key: String, v: Vector3) -> void:
	if _spring.has(key):
		_spring[key][1] += v


static func _mirror_p(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)


static func _mirror_r(v: Vector3) -> Vector3:
	return Vector3(v.x, -v.y, -v.z)


func _put(part: String, pos: Vector3, rot: Vector3) -> void:
	var n: Node3D = _joint.get(part)
	if n == null:
		return
	var r: Transform3D = _rest[part]
	n.transform = Transform3D(r.basis * Basis.from_euler(rot), r.origin + pos)


func _apply(dt: float) -> void:
	var p := _pose
	var m := _side
	_tilt.transform = Transform3D(Basis(Vector3.BACK, -lean) * Basis.from_scale(_squash3()), Vector3(0, _hop_y, 0))
	_turn.rotation.y = _yaw
	_flip.rotation.x = TAU * smoothstep(0.0, 1.0, pound_spin) if (pounding and pound_spin < 1.0) else 0.0

	# jolts in his own space: he lags behind sudden moves
	var pull := (_turn.global_basis.orthonormalized().inverse() * _acc)
	var head := _bounce_to("head", Vector3(-pull.z * 0.0035, 0, pull.x * 0.0035), 190.0, 15.0, dt)
	var drop := _bounce_to("drop", Vector3(0, clampf(-pull.y * 0.0006, -0.035, 0.025) + (squash.y - 1.0) * 0.05, 0), 260.0, 14.0, dt)
	var ears := _bounce_to("ears", Vector3(clampf(-pull.z * 0.012 - pull.y * 0.003, -0.7, 0.7), 0, clampf(pull.x * 0.012, -0.5, 0.5)), 170.0, 9.0, dt)
	var tail := _bounce_to("tail", Vector3(clampf(pull.y * 0.010, -0.7, 0.7), clampf(-pull.x * 0.015, -0.6, 0.6), 0), 140.0, 8.0, dt)

	_put("body", p[BODY_P].lerp(_mirror_p(p[BODY_P]), m) + drop * 0.5, p[BODY_R].lerp(_mirror_r(p[BODY_R]), m))
	_put("head", p[HEAD_P].lerp(_mirror_p(p[HEAD_P]), m) + drop, p[HEAD_R].lerp(_mirror_r(p[HEAD_R]), m) + head)
	_put("arm_r", p[NEAR_ARM_P].lerp(_mirror_p(p[FAR_ARM_P]), m), p[NEAR_ARM_R].lerp(_mirror_r(p[FAR_ARM_R]), m))
	_put("arm_l", p[FAR_ARM_P].lerp(_mirror_p(p[NEAR_ARM_P]), m), p[FAR_ARM_R].lerp(_mirror_r(p[NEAR_ARM_R]), m))
	_put("leg_r", p[NEAR_LEG_P].lerp(_mirror_p(p[FAR_LEG_P]), m), p[NEAR_LEG_R].lerp(_mirror_r(p[FAR_LEG_R]), m))
	_put("leg_l", p[FAR_LEG_P].lerp(_mirror_p(p[NEAR_LEG_P]), m), p[FAR_LEG_R].lerp(_mirror_r(p[NEAR_LEG_R]), m))
	(_joint["arm_r"] as Node3D).scale = Vector3.ONE * (1.0 + 0.28 * lerpf(_big_near, _big_far, m))
	(_joint["arm_l"] as Node3D).scale = Vector3.ONE * (1.0 + 0.28 * lerpf(_big_far, _big_near, m))
	var fold := Vector3(0, 0, _hat_ears)
	var tw := Vector3(-0.25, 0, 0.3)
	_put("ear_r", Vector3.ZERO, p[NEAR_EAR].lerp(_mirror_r(p[FAR_EAR]), m) + ears + fold + tw * sin(float(_twitch[0]) * PI * 3.0) * float(_twitch[0]))
	_put("ear_l", Vector3.ZERO, p[FAR_EAR].lerp(_mirror_r(p[NEAR_EAR]), m) + ears * 1.12 - fold + _mirror_r(tw) * sin(float(_twitch[1]) * PI * 3.0) * float(_twitch[1]))
	_put("tail", Vector3.ZERO, p[TAIL].lerp(_mirror_r(p[TAIL]), m) + tail)


func _squash3() -> Vector3:
	var s := squash.clamp(Vector2(0.25, 0.25), Vector2(2.2, 2.2))
	s.y *= lerpf(1.0, 0.90, _w["crouch"])
	s.x *= lerpf(1.0, 1.05, _w["crouch"])
	return Vector3(s.x, s.y, clampf(1.0 / sqrt(maxf(s.x * s.y, 0.05)) * sqrt(s.x), 0.6, 1.6))


## Eyes, mouth, fur and hat.
func _dress_up(dt: float) -> void:
	# glance around, blink, twitch an ear
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = randf_range(1.4, 4.0)
		_look_to = Vector2.ZERO if randf() < 0.45 else Vector2(randf_range(-0.42, 0.42), randf_range(-0.10, 0.20))
		if randf() < 0.35:
			_twitch[randi() % 2] = 1.0
	_look = _look.lerp(_look_to, 1.0 - exp(-7.0 * dt))
	for i in 2:
		_twitch[i] = maxf(float(_twitch[i]) - dt * 3.2, 0.0)
	_blink_t -= dt
	if _blink_t <= -0.13:
		_blink_t = 0.16 if randf() < 0.18 else randf_range(1.6, 4.6)
	var shut := 1.0 if _blink_t < 0.0 else 0.0
	var happy := 0.0
	if _cheer_t > 0.0 or _hop_t > 0.0:
		shut = 1.0
		happy = 1.0
	if _w["stun"] > 0.3:
		shut = 0.92
		happy = 0.9
	elif _attack != 0 or _w["pound"] > 0.4 or _w["dash"] > 0.4:
		shut = maxf(shut, 0.36)
	_blink = lerpf(_blink, shut, 1.0 - exp(-38.0 * dt))
	_eye.set_shader_parameter("blink", _blink)
	_eye.set_shader_parameter("happy", happy)
	_eye.set_shader_parameter("gaze", Vector2(_look_to.x, _look_to.y) * 1.5)

	var open := 0.0
	if talking:
		open = maxf(0.0, sin(_t * 17.0) * 0.6 + sin(_t * 11.3 + 1.0) * 0.5 + 0.15)
	if _cheer_t > 0.0 or stunned or _hurt_t > 0.0:
		open = 0.95
	elif _attack == 3 or (not grounded and vy < -9.0):
		open = 0.7
	_jaw = lerpf(_jaw, open, 1.0 - exp(-30.0 * dt))
	_put("jaw", Vector3(0, lerpf(0.018, -0.014, _jaw), lerpf(-0.022, 0.0, _jaw)), Vector3(0.12 * _jaw, 0, 0))
	var maw: Node3D = _joint["maw"]
	maw.visible = _jaw > 0.04
	maw.scale = Vector3(lerpf(0.7, 1.0, _jaw), maxf(_jaw, 0.05), lerpf(0.35, 1.0, _jaw))

	# the fur streams behind him; a breath of wind when he stands
	var wind := Vector3(sin(_t * 1.3) * 0.10 + sin(_t * 3.7) * 0.05, 0, sin(_t * 0.9 + 1.0) * 0.05)
	var sway := _bounce_to("sway", (-_vel * 0.15).limit_length(1.5) + wind, 120.0, 11.0, dt)
	_fur.set_shader_parameter("sway", sway)
	if _white != null:
		_white.set_shader_parameter("sway", sway)
		_white.set_shader_parameter("flash", 1.0 if flash else 0.0)
	for m: ShaderMaterial in _hang:
		m.set_shader_parameter("sway", sway)
	if _hat_node != null and _hat_bob > 0.0:
		_hat_node.position.y = float(_hat_node.get_meta("y", 0.0)) + sin(_t * 2.4) * 0.018
		_hat_node.rotation = Vector3(sin(_t * 1.7) * 0.05, 0, sin(_t * 1.3) * 0.06)
	var t := tint * (_info().get("tint", Color.WHITE) as Color)
	var white := 1.0 if flash else 0.0
	for m: ShaderMaterial in [_fur, _skin_mat]:
		m.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
		m.set_shader_parameter("flash", white)
		m.set_shader_parameter("star", _w["star"])
	_eye.set_shader_parameter("flash", white)
	if flash != _was_flash:
		_was_flash = flash
		if not _mats.has("white"):
			var w := StandardMaterial3D.new()
			w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			w.albedo_color = Color(1.5, 1.5, 1.5)
			_mats["white"] = w
		for s: GeometryInstance3D in _solid:
			s.material_overlay = _mats["white"] if flash else null
