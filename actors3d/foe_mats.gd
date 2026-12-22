extends RefCounted
## Paint pots and spare parts for the baddies. Everything is loaded once and shared: the
## models are taken apart into lists of parts, the materials are made from the small table
## below, and every foe on screen uses the same meshes and materials.

const FILES := {"res://models/foes.glb": [], "res://models/bosses.glb": []}
const BOSSES := ["clank", "drill_boss", "block", "flap"]
const SHADERS := "res://shaders3d/foe_%s.gdshader"
const TEX := "res://textures3d/foes/"

## name: [shader, settings]. Colours are written the way you would pick them on screen.
const MATS := {
	# paint
	"cyan": ["metal", {"paint": "2fc3f5", "paint_dark": "1489c4", "bare": "c3cad6", "wear": 0.62, "scratches": 0.5, "grime": 0.6, "paint_rough": 0.30}],
	"cyan_stripe": ["metal", {"paint": "2fc3f5", "paint_dark": "1489c4", "bare": "c3cad6", "wear": 0.62, "scratches": 0.5, "grime": 0.6, "paint_rough": 0.30, "pattern": 1, "pattern_color": "f4f7f8", "pattern_shape": Vector4(0, 0.075, 0, 0)}],
	"cyan_dark": ["metal", {"paint": "1680b8", "paint_dark": "0f5f90", "bare": "c3cad6", "wear": 0.7, "scratches": 0.5, "grime": 0.6}],
	"red_paint": ["metal", {"paint": "ff5a28", "paint_dark": "d43a1c", "bare": "cfc7c2", "wear": 0.62, "scratches": 0.55, "grime": 0.6, "paint_rough": 0.30}],
	"red_dark": ["metal", {"paint": "9c2c1a", "paint_dark": "741f16", "bare": "c9beb8", "wear": 0.7, "scratches": 0.5, "grime": 0.6}],
	"maroon": ["metal", {"paint": "7a2f2a", "paint_dark": "5a2024", "bare": "c08a5c", "wear": 0.55, "scratches": 0.4, "grime": 0.5, "paint_rough": 0.38}],
	"copper": ["metal", {"paint": "ef8f45", "paint_dark": "c9622f", "bare": "ffd0a0", "paint_metal": 0.55, "paint_rough": 0.34, "wear": 0.5, "scratches": 0.5, "grime": 0.5, "coat": 0.4}],
	"hazard": ["metal", {"paint": "f7c325", "paint_dark": "e0a118", "bare": "b9bcc4", "wear": 0.8, "scratches": 0.8, "grime": 0.7, "pattern": 2, "pattern_color": "1d1c22", "pattern_shape": Vector4(5.0, 0, 1.0, 0)}],
	"hazard_ring": ["metal", {"paint": "f7c325", "paint_dark": "e0a118", "bare": "b9bcc4", "wear": 0.6, "scratches": 0.6, "grime": 0.5, "pattern": 4, "pattern_color": "1d1c22", "pattern_shape": Vector4(8.0, 5.0, 0, 0)}],
	# metals
	"steel": ["metal", {"paint": "8f95aa", "paint_dark": "747a92", "bare": "d5d9e2", "paint_metal": 0.75, "paint_rough": 0.42, "wear": 0.7, "scratches": 0.7, "grime": 0.75, "coat": 0.1, "bump": 0.5}],
	"steel_light": ["metal", {"paint": "d3d8e2", "paint_dark": "b3bac8", "bare": "f2f4f8", "paint_metal": 0.8, "paint_rough": 0.30, "wear": 0.5, "scratches": 0.8, "grime": 0.6, "coat": 0.1, "bump": 0.4}],
	"steel_dark": ["metal", {"paint": "4a5068", "paint_dark": "363b50", "bare": "a9b0c0", "paint_metal": 0.7, "paint_rough": 0.45, "wear": 0.75, "scratches": 0.6, "grime": 0.6, "coat": 0.1, "bump": 0.5}],
	"drill_steel": ["metal", {"paint": "c9ced9", "paint_dark": "9aa1b2", "bare": "ffffff", "paint_metal": 0.95, "paint_rough": 0.24, "wear": 0.6, "scratches": 0.9, "grime": 0.35, "coat": 0.0, "bump": 0.3, "rim": 0.25}],
	"ball_steel": ["metal", {"paint": "a4a9bc", "paint_dark": "7d8399", "bare": "e6e9f0", "paint_metal": 0.85, "paint_rough": 0.33, "wear": 0.6, "scratches": 1.0, "grime": 0.6, "coat": 0.15, "bump": 0.7}],
	"spike": ["metal", {"paint": "6d7389", "paint_dark": "4f556b", "bare": "f0f2f7", "paint_metal": 0.85, "paint_rough": 0.35, "wear": 0.95, "scratches": 0.6, "grime": 0.6, "coat": 0.0}],
	"chain": ["metal", {"paint": "5c6177", "paint_dark": "464a60", "bare": "c8ccd8", "paint_metal": 0.85, "paint_rough": 0.42, "wear": 0.6, "scratches": 0.6, "grime": 0.5, "coat": 0.0}],
	"exhaust": ["metal", {"paint": "8e8a94", "paint_dark": "7a5a48", "bare": "d8c6b4", "paint_metal": 0.85, "paint_rough": 0.4, "wear": 0.5, "scratches": 0.5, "grime": 0.7, "coat": 0.0, "grime_color": "1a1412"}],
	"brass": ["metal", {"paint": "f0b545", "paint_dark": "c98527", "bare": "ffe3a0", "paint_metal": 0.95, "paint_rough": 0.27, "wear": 0.5, "scratches": 0.6, "grime": 0.6, "coat": 0.0, "bump": 0.4}],
	"copper_wire": ["metal", {"paint": "e8854a", "paint_dark": "b85a2c", "bare": "ffc9a0", "paint_metal": 1.0, "paint_rough": 0.26, "wear": 0.0, "scratches": 0.2, "grime": 0.8, "coat": 0.0, "bump": 0.2}],
	"iron": ["metal", {"paint": "4b4a58", "paint_dark": "57413c", "bare": "a7a6b2", "paint_metal": 0.7, "paint_rough": 0.55, "wear": 0.7, "scratches": 0.5, "grime": 0.7, "coat": 0.0, "bump": 0.8}],
	"iron_dark": ["metal", {"paint": "34333f", "paint_dark": "432f2c", "bare": "9a99a6", "paint_metal": 0.7, "paint_rough": 0.6, "wear": 0.75, "scratches": 0.5, "grime": 0.7, "coat": 0.0, "bump": 0.8}],
	"soot": ["metal", {"paint": "17151a", "paint_dark": "0e0c10", "bare": "3a3840", "paint_metal": 0.2, "paint_rough": 0.85, "wear": 0.2, "scratches": 0.1, "grime": 0.3, "coat": 0.0}],
	"feather": ["metal", {"bump": 0.12, "paint": "a3adc6", "paint_dark": "69738f", "bare": "f4f6fb", "paint_metal": 0.85, "paint_rough": 0.30, "wear": 0.8, "scratches": 0.9, "grime": 0.35, "coat": 0.0, "rim": 0.2}],
	# everything that is not metal
	"dark": ["metal", {"paint": "1b1d28", "paint_dark": "12131b", "bare": "3b3e4c", "bare_metal": 0.0, "paint_rough": 0.65, "bare_rough": 0.6, "wear": 0.4, "scratches": 0.2, "grime": 0.3, "coat": 0.0}],
	"bone": ["metal", {"paint": "f6efdc", "paint_dark": "e3d2ac", "bare": "fffaf0", "bare_metal": 0.0, "paint_rough": 0.35, "bare_rough": 0.4, "wear": 0.3, "scratches": 0.2, "grime": 0.7, "coat": 0.5, "bump": 0.15, "grime_color": "6b4a28"}],
	"ceramic": ["metal", {"paint": "efe9df", "paint_dark": "d8cdbd", "bare": "ffffff", "bare_metal": 0.0, "paint_rough": 0.16, "bare_rough": 0.3, "wear": 0.2, "scratches": 0.1, "grime": 0.8, "coat": 0.9, "bump": 0.1}],
	"snow": ["metal", {"paint": "f2f8ff", "paint_dark": "cfe2f7", "bare": "ffffff", "bare_metal": 0.0, "paint_rough": 0.85, "bare_rough": 0.9, "wear": 0.0, "scratches": 0.0, "grime": 0.0, "coat": 0.0, "bump": 0.9, "rim": 0.3}],
	"skin": ["metal", {"paint": "ff9dbb", "paint_dark": "f2749f", "bare": "ffc4d6", "bare_metal": 0.0, "paint_rough": 0.42, "wear": 0.0, "scratches": 0.0, "grime": 0.25, "coat": 0.35, "bump": 0.25, "grime_color": "a63a66", "rim": 0.45}],
	"skin_light": ["metal", {"paint": "ffc3d6", "paint_dark": "ff9dbb", "bare": "ffc4d6", "bare_metal": 0.0, "paint_rough": 0.4, "wear": 0.0, "scratches": 0.0, "grime": 0.2, "coat": 0.4, "bump": 0.2, "rim": 0.4}],
	"skin_dark": ["metal", {"paint": "e2628f", "paint_dark": "c54a7a", "bare": "ffc4d6", "bare_metal": 0.0, "paint_rough": 0.45, "wear": 0.0, "scratches": 0.0, "grime": 0.2, "coat": 0.3, "bump": 0.25, "rim": 0.4}],
	"cheek": ["metal", {"paint": "ff6f9c", "paint_dark": "ff6f9c", "bare": "ffc4d6", "bare_metal": 0.0, "paint_rough": 0.6, "wear": 0.0, "scratches": 0.0, "grime": 0.0, "coat": 0.0, "bump": 0.1}],
	"mouth": ["metal", {"paint": "4a1230", "paint_dark": "3a0e28", "bare": "4a1230", "bare_metal": 0.0, "paint_rough": 0.35, "wear": 0.0, "scratches": 0.0, "grime": 0.0, "coat": 0.5}],
	"suit": ["metal", {"paint": "a8395f", "paint_dark": "7d2849", "bare": "d77a98", "bare_metal": 0.0, "paint_rough": 0.75, "bare_rough": 0.7, "wear": 0.4, "scratches": 0.0, "grime": 0.6, "coat": 0.0, "bump": 0.6, "rim": 0.3}],
	"suit_dark": ["metal", {"paint": "5a1f3a", "paint_dark": "45182e", "bare": "8a4a62", "bare_metal": 0.0, "paint_rough": 0.8, "bare_rough": 0.8, "wear": 0.3, "scratches": 0.0, "grime": 0.5, "coat": 0.0}],
	# the big square one
	"block": ["metal", {"paint": "ffac12", "paint_dark": "ee7d10", "bare": "ffeaa0", "paint_metal": 0.35, "paint_rough": 0.36, "wear": 0.6, "scratches": 0.8, "grime": 0.7, "coat": 0.5, "bump": 0.45, "tex_scale": 0.6, "grime_color": "4a2410"}],
	"block_frame": ["metal", {"paint": "74353a", "paint_dark": "552531", "bare": "d9a070", "paint_metal": 0.45, "paint_rough": 0.42, "wear": 0.75, "scratches": 0.7, "grime": 0.6, "coat": 0.25, "bump": 0.8, "tex_scale": 0.8}],
	"block_rivet": ["metal", {"paint": "d98a5a", "paint_dark": "a85c3a", "bare": "ffdcb8", "paint_metal": 0.9, "paint_rough": 0.3, "wear": 0.4, "scratches": 0.5, "grime": 0.7, "coat": 0.0}],
	"iron_red": ["metal", {"paint": "8e1f1c", "paint_dark": "4d1218", "bare": "c7a49a", "paint_metal": 0.5, "paint_rough": 0.45, "wear": 0.7, "scratches": 0.8, "grime": 0.85, "coat": 0.3, "bump": 0.5, "tex_scale": 0.6, "grime_color": "160a0a"}],
	"iron_frame": ["metal", {"paint": "33303c", "paint_dark": "2a1f26", "bare": "a39aa6", "paint_metal": 0.8, "paint_rough": 0.45, "wear": 0.85, "scratches": 0.7, "grime": 0.7, "coat": 0.0, "bump": 1.0, "tex_scale": 0.8}],
	"stone_frost": ["metal", {"paint": "8fa6c4", "paint_dark": "64799c", "bare": "eef6ff", "bare_metal": 0.0, "paint_rough": 0.85, "bare_rough": 0.8, "wear": 0.85, "scratches": 0.3, "grime": 0.6, "coat": 0.0, "bump": 1.4, "tex_scale": 0.9, "grime_color": "2c3a5c", "rim": 0.3}],
	"ice_block": ["ice", {"deep": "0c5fa8", "shallow": "7fd2f8", "tex_scale": 0.75, "frost": 0.55, "thick": 0.5, "inner_light": 0.25}],
	"ice": ["ice", {"tex_scale": 1.6, "frost": 0.45, "thick": 0.2, "inner_light": 0.35}],
	"ice_clear": ["ice", {"deep": "2f8fd0", "shallow": "a9e6ff", "tex_scale": 1.5, "frost": 0.35, "thick": 0.16, "inner_light": 0.38, "bump": 0.6}],
	# light
	"screen_bot": ["screen", {"aspect": 2.5, "gap": 0.44, "eye": Vector2(0.20, 0.36)}],
	"screen_drill": ["screen", {"aspect": 2.54, "gap": 0.48, "eye": Vector2(0.21, 0.31)}],
	"screen_bat": ["screen", {"aspect": 2.18, "gap": 0.42, "eye": Vector2(0.19, 0.34)}],
	"lens_big": ["screen", {"lens": true, "aspect": 1.0, "energy": 2.4}],
	"eyeball": ["eye", {}],
	"glass": ["glass", {}],
	"glass_tip": ["glass", {"color": "bfe4ff", "clear": 0.10, "glow": 0.9}],
	"glow_red": ["glow", {"color": "ff4a30", "off_color": "5a130c", "idle": 0.30, "energy": 1.5}],
	"glow_plasma": ["glow", {"color": "ff4fc0", "off_color": "4a1238", "idle": 0.35, "energy": 1.7}],
	"glow_heat": ["glow", {"color": "ff4a0c", "off_color": "2a1512", "idle": 0.08, "energy": 2.6, "flicker": 1.0}],
	"glow_arc": ["glow", {"color": "7fc4ff", "off_color": "1c2740", "idle": 0.06, "energy": 3.4, "flicker": 1.0}],
	"glow_spark": ["glow", {"color": "ff5a28", "off_color": "2a100c", "idle": 0.7, "energy": 1.3}],
	"glow_storm": ["glow", {"color": "ffe25a", "off_color": "3a3010", "idle": 1.0, "energy": 3.2, "flicker": 0.4}],
	"block_eye": ["glow", {"color": "ffb23a", "off_color": "2c1408", "idle": 0.45, "energy": 1.3}],
	"block_eye_ice": ["glow", {"color": "7fe6ff", "off_color": "0c2a44", "idle": 0.55, "energy": 1.4}],
	"block_eye_red": ["glow", {"color": "ff3a1c", "off_color": "2c0808", "idle": 0.55, "energy": 1.4}],
	"glow_ghost": ["glow", {"color": "9ff4ff", "off_color": "9ff4ff", "idle": 0.9, "energy": 2.6}],
	"ghost": ["ghost", {}],
	"ghost_dark": ["glow", {"color": "1c2f8a", "off_color": "070b26", "idle": 0.10, "energy": 0.7, "rough": 0.5}],
	"tread": ["tread", {}],
	"storm_steel": ["metal", {"paint": "e8c23a", "paint_dark": "a9802a", "bare": "fff6cf", "paint_metal": 0.85, "paint_rough": 0.28, "wear": 0.8, "scratches": 0.8, "grime": 0.4, "coat": 0.2, "bump": 0.6, "rim": 0.5}],
	# the captain
	"navy": ["metal", {"paint": "26305c", "paint_dark": "1b2246", "bare": "4b5688", "bare_metal": 0.0, "paint_rough": 0.85, "bare_rough": 0.85, "wear": 0.4, "scratches": 0.0, "grime": 0.4, "coat": 0.0, "bump": 0.4, "rim": 0.3}],
	"navy_paint": ["metal", {"paint": "2b3768", "paint_dark": "1e274e", "bare": "b9c1d2", "wear": 0.7, "scratches": 0.6, "grime": 0.6, "tex_scale": 0.7}],
	"white_cloth": ["metal", {"paint": "f7f5ee", "paint_dark": "ddd8cc", "bare": "ffffff", "bare_metal": 0.0, "paint_rough": 0.85, "bare_rough": 0.85, "wear": 0.2, "scratches": 0.0, "grime": 0.55, "coat": 0.0, "bump": 0.5, "rim": 0.2, "grime_color": "7a6a58"}],
	"patent": ["metal", {"paint": "14151c", "paint_dark": "0e0f15", "bare": "3a3d4a", "bare_metal": 0.0, "paint_rough": 0.18, "bare_rough": 0.4, "wear": 0.3, "scratches": 0.4, "grime": 0.3, "coat": 1.0, "bump": 0.1, "rim": 0.2}],
	"glow_port": ["glow", {"color": "ffb04a", "off_color": "3a2208", "idle": 0.75, "energy": 1.2}],
	# the sergeant
	"leather_tan": ["metal", {"paint": "d99a4e", "paint_dark": "b06f30", "bare": "f0c78c", "bare_metal": 0.0, "paint_rough": 0.62, "bare_rough": 0.7, "wear": 0.6, "scratches": 0.5, "grime": 0.7, "coat": 0.0, "bump": 0.7, "rim": 0.2, "grime_color": "3c2210"}],
	"leather_dark": ["metal", {"paint": "5a3420", "paint_dark": "3f2316", "bare": "9a6a44", "bare_metal": 0.0, "paint_rough": 0.5, "bare_rough": 0.7, "wear": 0.7, "scratches": 0.6, "grime": 0.6, "coat": 0.2, "bump": 0.6, "rim": 0.15}],
	"felt": ["metal", {"paint": "8a7a4a", "paint_dark": "6b5d36", "bare": "b0a070", "bare_metal": 0.0, "paint_rough": 0.95, "bare_rough": 0.95, "wear": 0.5, "scratches": 0.0, "grime": 0.6, "coat": 0.0, "bump": 0.8, "rim": 0.35, "grime_color": "33291a"}],
	"nose": ["metal", {"paint": "ff8a5c", "paint_dark": "f0663c", "bare": "ffd0b0", "bare_metal": 0.3, "paint_rough": 0.25, "wear": 0.2, "scratches": 0.4, "grime": 0.3, "coat": 1.0}],
	"bristle": ["metal", {"paint": "c4cad6", "paint_dark": "8f97aa", "bare": "ffffff", "paint_metal": 0.85, "paint_rough": 0.34, "wear": 0.3, "scratches": 0.6, "grime": 0.8, "coat": 0.0, "bump": 0.2, "rim": 0.25}],
	"bristle_dark": ["metal", {"paint": "6d7488", "paint_dark": "50566a", "bare": "d0d6e2", "paint_metal": 0.85, "paint_rough": 0.4, "wear": 0.3, "scratches": 0.6, "grime": 0.8, "coat": 0.0, "bump": 0.2}],
	"ribbon_red": ["metal", {"paint": "d02838", "paint_dark": "a01c30", "bare": "e86070", "bare_metal": 0.0, "paint_rough": 0.6, "wear": 0.2, "scratches": 0.0, "grime": 0.3, "coat": 0.0, "bump": 0.3}],
	"ribbon_blue": ["metal", {"paint": "2f6fe0", "paint_dark": "2050b0", "bare": "80a8f0", "bare_metal": 0.0, "paint_rough": 0.6, "wear": 0.2, "scratches": 0.0, "grime": 0.3, "coat": 0.0, "bump": 0.3}],
	"ribbon_gold": ["metal", {"paint": "f2c030", "paint_dark": "d09a20", "bare": "ffe890", "bare_metal": 0.0, "paint_rough": 0.6, "wear": 0.2, "scratches": 0.0, "grime": 0.3, "coat": 0.0, "bump": 0.3}],
	"tread_big": ["tread", {"links": 20.0, "lug": 0.05}],
	# the cold one
	"stone_boss": ["metal", {"paint": "7f93b4", "paint_dark": "54678c", "bare": "eaf4ff", "bare_metal": 0.0, "paint_rough": 0.88, "bare_rough": 0.75, "wear": 0.75, "scratches": 0.35, "grime": 0.75, "coat": 0.0, "bump": 1.5, "tex_scale": 0.55, "grime_color": "24304e", "rim": 0.3}],
	"ice_boss": ["ice", {"deep": "0a4f9c", "shallow": "79cdf5", "tex_scale": 0.42, "frost": 0.42, "thick": 0.8, "inner_light": 0.24, "core_pos": Vector3(0, 1.35, 0.35), "core_size": 0.95, "core_glow": 0.9, "bump": 0.6}],
	"ice_boss_clear": ["ice", {"deep": "1f7fd0", "shallow": "a5e8ff", "tex_scale": 0.8, "frost": 0.30, "thick": 0.4, "inner_light": 0.42, "core_pos": Vector3(0, -0.4, 0.2), "core_size": 0.9, "core_glow": 0.7, "bump": 0.4}],
	"ice_dark": ["ice", {"deep": "04264f", "shallow": "0f4f8c", "tex_scale": 0.8, "frost": 0.1, "thick": 0.3, "inner_light": 0.08}],
	"fang": ["ice", {"deep": "7fc8f0", "shallow": "e2f7ff", "tex_scale": 1.0, "frost": 0.6, "thick": 0.2, "inner_light": 0.45}],
	"boss_eye": ["glow", {"color": "6fe8ff", "off_color": "0c2a44", "idle": 0.8, "energy": 1.5, "goes_red": 1.0}],
	"glow_core": ["glow", {"color": "4fd0ff", "off_color": "08233c", "idle": 0.55, "energy": 1.4, "goes_red": 1.0}],
	"throat": ["ice", {"deep": "010b1e", "shallow": "0a3a70", "tex_scale": 0.7, "frost": 0.0, "thick": 0.5, "inner_light": 0.02, "core_pos": Vector3(0, 0.02, -0.35), "core_size": 0.42, "core_glow": 0.55, "bump": 0.3}],
	"nose_dark": ["metal", {"paint": "3a1626", "paint_dark": "280f1c", "bare": "804058", "bare_metal": 0.0, "paint_rough": 0.2, "wear": 0.1, "scratches": 0.1, "grime": 0.2, "coat": 1.0, "rim": 0.3}],
	"lid_plum": ["metal", {"paint": "8a4a86", "paint_dark": "6a3470", "bare": "d8a0d0", "paint_metal": 0.3, "paint_rough": 0.35, "wear": 0.2, "scratches": 0.3, "grime": 0.3, "coat": 0.5, "rim": 0.2}],
	# the baron
	"plum_coat": ["metal", {"paint": "5b2f7e", "paint_dark": "3f1f5c", "bare": "c99ae0", "bare_metal": 0.6, "paint_rough": 0.38, "wear": 0.45, "scratches": 0.4, "grime": 0.4, "coat": 0.6, "tex_scale": 0.8, "rim": 0.25}],
	"plum_dark": ["metal", {"paint": "3a1c55", "paint_dark": "2a143f", "bare": "8a60a8", "bare_metal": 0.0, "paint_rough": 0.55, "wear": 0.3, "scratches": 0.2, "grime": 0.4, "coat": 0.2, "rim": 0.3}],
	"silk": ["metal", {"paint": "2c1a42", "paint_dark": "1e112f", "bare": "6d5290", "bare_metal": 0.0, "paint_rough": 0.35, "bare_rough": 0.5, "wear": 0.3, "scratches": 0.2, "grime": 0.35, "coat": 0.5, "bump": 0.3, "rim": 0.45}],
	"copper_dark": ["metal", {"paint": "b85f34", "paint_dark": "8f4526", "bare": "ffc090", "paint_metal": 0.5, "paint_rough": 0.38, "wear": 0.3, "scratches": 0.4, "grime": 0.4, "coat": 0.3}],
	"wax_black": ["metal", {"paint": "1d1622", "paint_dark": "140f18", "bare": "4c4058", "bare_metal": 0.0, "paint_rough": 0.22, "bare_rough": 0.3, "wear": 0.1, "scratches": 0.2, "grime": 0.1, "coat": 1.0, "bump": 0.15, "rim": 0.35}],
	"feather_big": ["metal", {"paint": "8d97b6", "paint_dark": "5a6388", "bare": "f2f4fa", "paint_metal": 0.85, "paint_rough": 0.32, "wear": 0.75, "scratches": 0.8, "grime": 0.4, "coat": 0.0, "bump": 0.12, "rim": 0.2, "tex_scale": 0.9}],
	"cape": ["cloth", {}],
	"eyeball_baron": ["eye", {"iris": "a05cf0", "glow": "fff06a", "iris_size": 0.55, "pupil_size": 0.27}],
	"glass_mono": ["glass", {"clear": 0.10, "edge": 0.35}],
	"goggle": ["glow", {"color": "4fd8c8", "off_color": "0d3a3c", "idle": 0.12, "energy": 1.0, "rough": 0.08}],
	"glow_ruby": ["glow", {"color": "ff2440", "off_color": "70081c", "idle": 0.35, "energy": 1.6, "rough": 0.1}],
}

## The same model dressed for another world: material name -> material to use instead.
const THEMES := {
	"thwomp:snow": {"block": "ice_block", "block_frame": "stone_frost", "block_rivet": "stone_frost", "block_eye": "block_eye_ice"},
	"thwomp:castle": {"block": "iron_red", "block_frame": "iron_frame", "block_rivet": "iron_frame", "block_eye": "block_eye_red"},
	"spark:storm": {"ball_steel": "storm_steel", "glow_spark": "glow_storm"},
}

static var _mats := {}
static var _kits := {}
static var _tex := {}


## A shared material by name.
static func mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var info: Array = MATS.get(name, MATS["steel"])
	var m := _make(info[0], info[1])
	if info[1].get("bare_metal", 1.0) == 0.0 and not name.begins_with("stone"):
		m.set_shader_parameter("heats", 0.0)
	if info[0] == "ghost":
		# the inner side of the hem is drawn first, the outside over it
		var inner := _make("ghost_in", info[1])
		inner.set_shader_parameter("inside", 1.0)
		inner.render_priority = -1
		m.next_pass = inner
	_mats[name] = m
	return m


## Smoke, steam or mist for a boss's pipes.
static func steam(light: Color, shade: Color) -> Material:
	var key := "steam" + light.to_html() + shade.to_html()
	if not _mats.has(key):
		_mats[key] = _make("steam", {"color": light, "shade": shade})
	return _mats[key]


static func _make(shader: String, settings: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS % shader)
	m.set_shader_parameter("grunge", _texture("foe_grunge.png"))
	m.set_shader_parameter("bumps", _texture("foe_bump.png"))
	for k in settings:
		var v: Variant = settings[k]
		m.set_shader_parameter(k, Color(v) if v is String else v)
	return m


## The wear textures, always with mipmaps whatever the import settings say.
static func _texture(file: String) -> Texture2D:
	if not _tex.has(file):
		var img: Image = (load(TEX + file) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_tex[file] = ImageTexture.create_from_image(img)
	return _tex[file]


## The parts of one baddie: a list of {name, parent, pos, mesh}, parents first.
static func kit(kind: String) -> Array:
	if not _kits.has(kind):
		_open("res://models/bosses.glb" if kind in BOSSES else "res://models/foes.glb")
	return _kits.get(kind, [])


static func _open(file: String) -> void:
	var scene: Node = (load(file) as PackedScene).instantiate()
	for root in scene.get_children():
		var list := []
		_collect(root, "", str(root.name) + "_", list)
		_kits[str(root.name)] = list
	scene.free()


static func _collect(node: Node, parent: String, prefix: String, list: Array) -> void:
	for c in node.get_children():
		if not c is Node3D:
			continue
		var part := {"name": str(c.name).trim_prefix(prefix), "parent": parent, "pos": (c as Node3D).position, "mesh": null}
		if c is MeshInstance3D:
			var mesh: Mesh = (c as MeshInstance3D).mesh
			var names := []
			for i in mesh.get_surface_count():
				var old := mesh.surface_get_material(i)
				var n := old.resource_name if old != null else "steel"
				names.append(n)
			part["mesh"] = mesh
			part["mats"] = names
			for i in names.size():
				mesh.surface_set_material(i, mat(names[i]))
		list.append(part)
		_collect(c, part["name"], prefix, list)
