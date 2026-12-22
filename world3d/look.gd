extends RefCounted
## How each world looks in 3D: sky, light, fog, ground materials, water, weather and post
## colours. The themes match THEMES in levels.gd.

## One tile (36 px in the 2D simulation) is one unit in 3D.
const U := 1.0 / 36.0
## The walkable strip runs along x; this is how deep it is.
const Z_FRONT := 1.5
const Z_BACK := -1.9

const LOOK := {
	"grass": {
		"sky_top": Color(0.07, 0.27, 0.72), "sky_low": Color(0.36, 0.68, 0.98), "haze": Color(0.78, 0.9, 1.0),
		"cloud": Color(1.0, 0.99, 0.97), "cloud_dark": Color(0.6, 0.7, 0.86), "cover": 0.5, "stars": 0.0, "moon": 0.0,
		"sun": Color(1.0, 0.92, 0.77), "sun_energy": 2.7, "sun_dir": Vector3(-42, -52, 0),
		"rim": Color(0.65, 0.85, 1.0), "rim_energy": 0.5, "ambient": Color(0.62, 0.78, 1.0), "ambient_energy": 0.52,
		"fog": Color(0.5, 0.72, 0.95), "fog_density": 0.0026, "vol": 0.0025, "vol_color": Color(0.95, 0.95, 0.85),
		"top": "grass", "side": "dirt", "deep": "rock", "top_tint": Color(0.95, 1.05, 0.8), "cap": 0.34,
		"land_top": "grass", "land_side": "rock", "land_tint": Color(0.85, 1.0, 0.75),
		"base": "water", "water": Color(0.05, 0.36, 0.5), "water_deep": Color(0.01, 0.12, 0.24), "blades": 1.0,
		"side_tint": Color(0.9, 0.86, 0.8),
		"exposure": 1.0, "saturation": 1.12, "contrast": 1.1},
	"sand": {
		"sky_top": Color(0.2, 0.3, 0.62), "sky_low": Color(0.98, 0.6, 0.36), "haze": Color(1.0, 0.83, 0.58),
		"cloud": Color(1.0, 0.86, 0.72), "cloud_dark": Color(0.76, 0.46, 0.46), "cover": 0.36, "stars": 0.0, "moon": 0.0,
		"sun": Color(1.0, 0.78, 0.5), "sun_energy": 2.5, "sun_dir": Vector3(-28, -56, 0),
		"rim": Color(1.0, 0.62, 0.42), "rim_energy": 0.7, "ambient": Color(0.78, 0.7, 0.8), "ambient_energy": 0.6,
		"fog": Color(1.0, 0.76, 0.52), "fog_density": 0.0045, "vol": 0.004, "vol_color": Color(1.0, 0.82, 0.6),
		"top": "sand", "side": "sandstone", "deep": "sandstone", "top_tint": Color(1.0, 0.94, 0.84), "cap": 0.26,
		"land_top": "sand", "land_side": "sandstone", "land_tint": Color(1.0, 0.92, 0.8),
		"base": "water", "water": Color(0.1, 0.42, 0.42), "water_deep": Color(0.04, 0.17, 0.2), "blades": 0.12,
		"side_tint": Color(0.95, 0.88, 0.85), "side_soft": 0.3,
		"exposure": 1.0, "saturation": 1.0, "contrast": 1.06},
	"snow": {
		"sky_top": Color(0.16, 0.38, 0.76), "sky_low": Color(0.56, 0.78, 0.98), "haze": Color(0.9, 0.95, 1.0),
		"cloud": Color(1.0, 1.0, 1.0), "cloud_dark": Color(0.66, 0.76, 0.9), "cover": 0.56, "stars": 0.0, "moon": 0.0,
		"sun": Color(1.0, 0.94, 0.86), "sun_energy": 1.6, "sun_dir": Vector3(-26, -58, 0),
		"rim": Color(0.6, 0.82, 1.0), "rim_energy": 0.6, "ambient": Color(0.45, 0.62, 1.0), "ambient_energy": 0.6,
		"fog": Color(0.8, 0.9, 1.0), "fog_density": 0.0055, "vol": 0.004, "vol_color": Color(0.9, 0.95, 1.0),
		"top": "snow", "side": "ice", "deep": "rock", "top_tint": Color(1.0, 1.0, 1.0), "cap": 0.42,
		"land_top": "snow", "land_side": "rock", "land_tint": Color(1.0, 1.0, 1.0),
		"base": "water", "water": Color(0.16, 0.42, 0.6), "water_deep": Color(0.04, 0.16, 0.3), "blades": 0.0,
		"side_tint": Color(0.7, 0.86, 0.95), "side_soft": 0.6,
		"exposure": 0.85, "saturation": 1.08, "contrast": 1.05},
	"storm": {
		"sky_top": Color(0.035, 0.045, 0.12), "sky_low": Color(0.19, 0.23, 0.32), "haze": Color(0.32, 0.37, 0.48),
		"cloud": Color(0.34, 0.37, 0.52), "cloud_dark": Color(0.07, 0.08, 0.16), "cover": 0.78, "stars": 0.0, "moon": 0.0,
		"sun": Color(0.78, 0.86, 1.0), "sun_energy": 1.1, "sun_dir": Vector3(-52, -28, 0),
		"rim": Color(0.62, 0.74, 1.0), "rim_energy": 1.0, "ambient": Color(0.46, 0.55, 0.72), "ambient_energy": 0.7,
		"fog": Color(0.17, 0.21, 0.29), "fog_density": 0.009, "vol": 0.01, "vol_color": Color(0.75, 0.82, 0.95),
		"hero": 0.9, "hero_color": Color(0.85, 0.92, 1.0),
		"top": "grass", "side": "mossrock", "deep": "rock", "top_tint": Color(0.62, 0.78, 0.62), "cap": 0.3,
		"land_top": "grass", "land_side": "mossrock", "land_tint": Color(0.5, 0.62, 0.58),
		"base": "water", "water": Color(0.05, 0.12, 0.24), "water_deep": Color(0.01, 0.03, 0.09), "blades": 0.9, "wet": 0.75,
		"exposure": 1.2, "saturation": 1.0, "contrast": 1.06},
	"castle": {
		"sky_top": Color(0.025, 0.012, 0.055), "sky_low": Color(0.15, 0.055, 0.15), "haze": Color(0.36, 0.14, 0.2),
		"cloud": Color(0.36, 0.2, 0.32), "cloud_dark": Color(0.07, 0.03, 0.09), "cover": 0.5, "stars": 1.0, "moon": 1.0,
		"sun": Color(0.66, 0.68, 1.0), "sun_energy": 1.0, "sun_dir": Vector3(-44, -30, 0),
		"rim": Color(1.0, 0.5, 0.28), "rim_energy": 1.1, "ambient": Color(0.5, 0.45, 0.66), "ambient_energy": 0.62,
		"fog": Color(0.13, 0.075, 0.17), "fog_density": 0.009, "vol": 0.009, "vol_color": Color(1.0, 0.5, 0.35),
		"hero": 1.5, "hero_color": Color(1.0, 0.82, 0.62),
		"top": "slab", "side": "brick", "deep": "brick", "top_tint": Color(0.92, 0.86, 1.05), "cap": 0.14,
		"land_top": "rock", "land_side": "rock", "land_tint": Color(0.42, 0.34, 0.48),
		"base": "lava", "water": Color(1.0, 0.3, 0.05), "water_deep": Color(0.3, 0.02, 0.0), "blades": 0.0,
		"exposure": 1.1, "saturation": 1.04, "contrast": 1.06},
}


static func of(theme: String) -> Dictionary:
	return LOOK.get(theme, LOOK["grass"])


## A ground texture set: "albedo", "normal" or "orm" of textures3d/terrain.
static func tex(set_name: String, map: String) -> Texture2D:
	var path := "res://textures3d/terrain/%s_%s.png" % [set_name, map]
	return load(path) if ResourceLoader.exists(path) else null


static func noise() -> Texture2D:
	return load("res://textures3d/noise.png")
