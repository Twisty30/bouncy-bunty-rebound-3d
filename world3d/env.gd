extends Node3D
## Sky, sun, fog, post colours, landscape and weather for one theme. Used by levels, the menu
## and the cutscenes. Call set_theme() once, then follow() every frame.

const Look := preload("res://world3d/look.gd")
const LandscapeScript := preload("res://world3d/landscape.gd")
const WeatherScript := preload("res://world3d/weather.gd")
const Levels := preload("res://levels.gd")
const Lite := preload("res://world3d/lite.gd")

var theme := ""
var world := WorldEnvironment.new()
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var land: Node3D
var weather: Node3D
var flash_amt := 0.0
var sun_base := 1.0


func _ready() -> void:
	sky_mat.shader = preload("res://shaders3d/sky.gdshader")
	sky_mat.set_shader_parameter("noise_tex", Look.noise())
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.75
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_aerial_perspective = 0.35
	env.fog_sun_scatter = 0.12
	env.adjustment_enabled = true
	world.environment = env
	add_child(world)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_split_1 = 0.2
	sun.directional_shadow_split_2 = 0.3
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	sun.light_angular_distance = 0.6
	add_child(sun)
	# light from behind that draws a bright edge round everything on the path
	rim.shadow_enabled = false
	rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	rim.rotation_degrees = Vector3(-26, 158, 0)
	rim.light_specular = 0.2
	rim.light_volumetric_fog_energy = 0.0
	add_child(rim)
	land = LandscapeScript.new()
	add_child(land)
	weather = WeatherScript.new()
	add_child(weather)
	apply_quality()


func set_theme(th: String) -> void:
	if th == theme:
		return
	theme = th
	var look := Look.of(th)
	for k in ["sky_top", "sky_low", "haze", "cloud", "cloud_dark", "cover", "stars", "moon"]:
		sky_mat.set_shader_parameter(k, look[k])
	sky_mat.set_shader_parameter("drift", 0.016 if th == "storm" else 0.004)
	sun.light_color = look["sun"]
	sun_base = look["sun_energy"]
	sun.light_energy = sun_base
	sun.rotation_degrees = look["sun_dir"]
	rim.light_color = look["rim"]
	rim.light_energy = look["rim_energy"]
	Lite.set_look(look, sun, rim)
	env.ambient_light_color = look["ambient"]
	env.ambient_light_energy = look["ambient_energy"]
	env.fog_light_color = look["fog"]
	env.fog_density = look["fog_density"]
	env.fog_sky_affect = 0.0
	env.volumetric_fog_density = look["vol"]
	env.volumetric_fog_albedo = look["vol_color"]
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_sky_affect = 0.0
	env.tonemap_exposure = look["exposure"] * (0.8 if Lite.on else 1.0)
	env.adjustment_saturation = look["saturation"]
	env.adjustment_contrast = look["contrast"] if not Lite.on else 1.0
	if Lite.on:
		env.fog_density *= 1.3
		env.ambient_light_energy *= 1.3
	land.setup(th)
	weather.set_kind(Levels.THEMES[th]["weather"], [0.35, 0.7, 1.0, 1.3][Game.setting("gfx")])


## Graphics setting: 0 low, 1 medium, 2 high, 3 ultra.
func apply_quality() -> void:
	var q: int = Game.setting("gfx")
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.1
	env.ssao_intensity = 2.2
	env.ssao_power = 1.5
	env.ssao_light_affect = 0.15
	env.ssil_enabled = q >= 3
	env.ssil_intensity = 0.8
	env.ssr_enabled = q >= 2
	env.ssr_max_steps = 40 if q == 2 else 72
	env.volumetric_fog_enabled = q >= 2
	env.glow_enabled = true
	land.detail = [0.25, 0.6, 1.0, 1.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096, 6144][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	if Lite.on:
		_lite_quality(q)
		return
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = [0.67, 0.85, 1.0, 1.0][q]


## The same four levels for browsers and phones: no screen-space effects there, and one kind of
## shadow for all, because every other kind would be one more slow shader to compile.
func _lite_quality(q: int) -> void:
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.ssr_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = q >= 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.35
	sun.directional_shadow_max_distance = 70.0
	var small := Game.weak > 0
	RenderingServer.directional_shadow_atlas_set_size([1536, 2048, 3072, 4096][q] if not small else 1024, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.7, 0.85, 1.0, 1.0][q] * [1.0, 0.8, 0.62][Game.weak]


func follow(at: Vector3) -> void:
	land.follow(at.x)
	weather.position = Vector3(at.x, at.y - 2.0, 0.0)


## A lightning flash that lights the whole scene.
func lightning(power: float = 1.0) -> void:
	flash_amt = maxf(flash_amt, power)


func _process(delta: float) -> void:
	if flash_amt > 0.0 or sun.light_energy != sun_base:
		flash_amt = maxf(flash_amt - delta * 2.6, 0.0)
		var f := flash_amt * (0.6 + 0.4 * sin(flash_amt * 34.0))
		sky_mat.set_shader_parameter("flash", f)
		sun.light_energy = sun_base + f * 3.2
