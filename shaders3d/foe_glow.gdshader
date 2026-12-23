shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#endif
#include "lite.gdshaderinc"
// Lamps, heated rings and glowing tips: dull when off, bright with `power`.

#include "res://shaders3d/foe_common.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.45, 0.12);
uniform vec3 off_color : source_color = vec3(0.12, 0.05, 0.04);
uniform float idle = 0.0;       // light when nothing is happening
uniform float energy = 4.0;
uniform float flicker = 0.0;
uniform float rough = 0.3;
uniform float goes_red = 0.0;    // turns red-hot when the boss is furious

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	float k = idle + power * (1.0 - flicker * 0.35 * (0.5 + 0.5 * sin(TIME * 41.0) * sin(TIME * 27.0 + 1.0)));
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 col = mix(color, vec3(1.0, 0.05, 0.012), heat * goes_red);
	ALBEDO = mix(mix(off_color, col, clamp(k, 0.0, 1.0) * 0.6), vec3(1.0), flash);
	ROUGHNESS = rough;
	SPECULAR = 0.6;
	CLEARCOAT = 0.6;
	EMISSION = mix(col, vec3(1.0), 0.12 * f * min(k, 1.0)) * k * energy * (0.45 + 0.55 * f) + vec3(flash * 1.6);
	LITE(0.00)
}
