shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#endif
#include "lite.gdshaderinc"
// Painted metal (and, with other numbers, rubber, leather, brass and stone).
// Paint chips off the sharp edges, scratches show the metal below, dirt sits in the corners.
// The model's vertex colours say where: R sharp edge, G occlusion, B free mask.

#include "res://shaders3d/foe_common.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.1, 0.6, 0.85);
uniform vec3 paint_dark : source_color = vec3(0.05, 0.35, 0.6);   // shade it drifts to low down / in blotches
uniform vec3 bare : source_color = vec3(0.7, 0.72, 0.76);
uniform vec3 grime_color : source_color = vec3(0.10, 0.075, 0.06);
uniform float paint_metal = 0.0;
uniform float paint_rough = 0.34;
uniform float bare_metal = 1.0;
uniform float bare_rough = 0.32;
uniform float coat = 0.6;
uniform float wear = 0.5;        // how much paint is gone from the edges
uniform float scratches = 0.5;
uniform float grime = 0.5;
uniform float bump = 0.35;
uniform float tex_scale = 1.3;
uniform float rim = 0.10;
uniform vec2 dark_y = vec2(0.0, 0.0);   // y range over which paint_dark fades out
// 0 none, 1 stripe over the middle, 2 diagonal hazard stripes, 3 bands along y, 4 stripes round y
uniform int pattern = 0;
uniform vec3 pattern_color : source_color = vec3(0.95);
uniform vec4 pattern_shape = vec4(0.0, 0.07, 0.0, 0.0);
uniform float heats = 1.0;       // how much a furious boss's heat shows here (cloth and leather: hardly)
uniform float glow_mask = 0.0;   // light in the masked parts, driven by `power`
uniform vec3 glow_color : source_color = vec3(1.0, 0.5, 0.15);

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 n = normalize(ln);
	vec3 w = tri_weights(n);
	vec4 g = tri_grunge(lp * tex_scale, w);
	vec4 g2 = tri_grunge(lp * tex_scale * 0.31 + 0.2, w);
	float edge = COLOR.r;
	float occ = COLOR.g;

	// paint
	float low = dark_y.y > dark_y.x ? 1.0 - smoothstep(dark_y.x, dark_y.y, lp.y) : 0.0;
	vec3 col = mix(paint, paint_dark, clamp(low + (g2.g - 0.45) * 0.5, 0.0, 1.0));
	if (pattern == 1) {
		float d = abs(lp.x - pattern_shape.x) - pattern_shape.y;
		float aa = fwidth(lp.x) + 0.0005;
		col = mix(col, pattern_color, 1.0 - smoothstep(-aa, aa, d));
	} else if (pattern == 2) {
		float q = (lp.x + lp.y * pattern_shape.z + lp.z * pattern_shape.w) * pattern_shape.x;
		float aa = fwidth(q) + 0.001;
		float s = abs(fract(q) - 0.5) - 0.25;
		col = mix(col, pattern_color, smoothstep(-aa, aa, s));
	} else if (pattern == 3) {
		float q = lp.y * pattern_shape.x;
		float aa = fwidth(q) + 0.001;
		col = mix(col, pattern_color, smoothstep(-aa, aa, abs(fract(q) - 0.5) - pattern_shape.y));
	}
	else if (pattern == 4) {
		float q = atan(lp.z, lp.x) / 6.2832 * pattern_shape.x + lp.y * pattern_shape.y;
		float s = abs(fract(q) - 0.5) - 0.25;
		float aa = min(fwidth(q), 0.2) + 0.001;
		col = mix(col, pattern_color, smoothstep(-aa, aa, s));
	}
	col *= 0.86 + 0.28 * g2.b;

	// where it is worn through
	float chip = smoothstep(0.94, 1.03, edge * (0.30 + wear * 0.62) + (mix(g.b, g2.b, 0.45) - 0.35) * 0.95 * min(wear * 2.0, 1.0));
	float line = smoothstep(0.30, 0.75, g.r) * scratches;
	float gone = clamp(chip + line * 0.75, 0.0, 1.0);
	vec3 metal_col = bare * (0.75 + 0.4 * g.b);
	vec3 a = mix(col, metal_col, gone);
	float metal = mix(paint_metal, bare_metal, gone);
	float rough = mix(paint_rough + (g.g - 0.5) * 0.22 , bare_rough + (g.g - 0.5) * 0.25, gone);

	// dirt in the corners and in streaks
	float dirt = clamp((1.0 - occ) * 1.35 - 0.18 + (g2.g - 0.62) * 0.8, 0.0, 1.0) * grime;
	a = mix(a, grime_color, dirt * 0.85);
	rough = mix(rough, 0.85, dirt);
	metal *= 1.0 - dirt * 0.7;

	vec3 bn = tri_normal(lp * tex_scale * 0.8, n, w, bump);
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * bn) * (FRONT_FACING ? 1.0 : -1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	ALBEDO = mix(a, vec3(1.0), flash);
	METALLIC = metal * (1.0 - flash);
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	SPECULAR = 0.5;
	CLEARCOAT = coat * (1.0 - gone) * (1.0 - dirt);
	CLEARCOAT_ROUGHNESS = 0.12;
	AO = mix(0.35, 1.0, occ);
	AO_LIGHT_AFFECT = 0.4;

	vec3 em = mix(a, vec3(0.8, 0.9, 1.0), 0.4) * fres * rim * occ;
	em += glow_color * COLOR.b * glow_mask * power;
	if (heat > 0.001) {
		float pulse = 0.72 + 0.28 * sin(TIME * 7.0 + lp.y * 5.0);
		// thin cracks of heat through the paint, and a glow deep in the seams
		vec4 g3 = tri_grunge(lp * tex_scale * 0.6 + 0.53, w);
		float vein = smoothstep(0.25, 0.8, g3.a) * smoothstep(0.25, 0.55, g3.g + low * 0.3);
		float seams = smoothstep(0.55, 1.0, 1.0 - occ);
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.0, 0.55, 0.45), heat * heats * 0.45);
		ALBEDO *= 1.0 - clamp(vein + seams, 0.0, 1.0) * heat * heats * 0.8;
		em += (hot(vein * 0.55) * vein * 2.4 + hot(0.0) * seams * 1.1) * heat * heats * pulse;
	}
	EMISSION = em + vec3(1.0, 0.97, 0.9) * flash * 1.6;
	LITE(0.00)
}
