extends RefCounted
## HUD icons photographed once from the real 3D models, so the heart on the HUD is the heart you
## pick up. Icons.tex("heart") gives a texture with a clear background.

const Props := preload("res://props3d/props.gd")
const Lite := preload("res://world3d/lite.gd")
const SIZE := 160
## how to pose each model: [turn, tilt, width of the picture in units]
const POSE := {
	"heart": [14.0, 0.0, 0.92], "coin": [28.0, 0.0, 1.0], "gem": [12.0, -10.0, 0.96], "star": [10.0, 0.0, 1.08], "clock": [12.0, 0.0, 1.1],
	"speed": [22.0, 0.0, 0.9], "jump": [22.0, 0.0, 0.9], "super": [22.0, 0.0, 0.9], "magnet": [22.0, 0.0, 0.9], "shield": [22.0, 0.0, 0.9],
}

static var cache := {}


static func tex(name: String) -> Texture2D:
	if Lite.on:
		return load("res://textures3d/icons/%s.png" % name)      # made by tools/bake_icons.gd: browsers trip over these cameras
	if cache.has(name) and is_instance_valid(cache[name]):
		return cache[name].get_texture()
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X if Lite.on else Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.97, 0.95)
	env.ambient_light_energy = 0.75
	var sky := Sky.new()
	var pan := ProceduralSkyMaterial.new()
	pan.sky_top_color = Color(0.75, 0.85, 1.0)
	pan.ground_bottom_color = Color(0.35, 0.3, 0.4)
	sky.sky_material = pan
	if not Lite.on:
		env.sky = sky
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -28, 0)
	sun.light_energy = 2.2
	Lite.lamp(sun)
	vp.add_child(sun)
	var pose: Array = POSE.get(name, [15.0, 0.0, 1.0])
	var node: Node3D = Props.make("icon_" + name if name in Props.KINDS else name)
	node.rotation_degrees = Vector3(pose[1], pose[0], 0)
	node.position = Lite.studio
	node.process_mode = Node.PROCESS_MODE_DISABLED
	vp.add_child(node)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = pose[2]
	cam.position = Vector3(0, 0, 4) + Lite.studio
	vp.add_child(cam)
	Game.add_child(vp)
	cache[name] = vp
	return vp.get_texture()
