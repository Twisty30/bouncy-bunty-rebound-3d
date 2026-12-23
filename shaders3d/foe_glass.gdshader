shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
#else
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
#endif
#include "lite.gdshaderinc"
// Clear bubble: almost invisible in the middle, bright at the rim, with a crisp window glint.

#include "res://shaders3d/foe_common.gdshaderinc"

uniform vec3 color : source_color = vec3(0.72, 0.92, 1.0);
uniform float clear = 0.07;
uniform float edge = 0.85;
uniform float glow = 0.0;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float ring = smoothstep(0.42, 0.95, f);
	vec3 w = tri_weights(normalize(ln));
	vec4 g = tri_grunge(lp * 1.1, w);
	// soft-box reflection, upper left, that stays with the camera
	vec2 q = NORMAL.xy;
	float glint = smoothstep(0.03, 0.0, max(abs(q.x + 0.42 + q.y * 0.18) - 0.10, abs(q.y - 0.46) - 0.17));
	float glint2 = smoothstep(0.05, 0.0, abs(length(q) - 0.80) - 0.035) * smoothstep(0.2, 0.6, dot(normalize(q + 1e-4), normalize(vec2(0.7, -0.7))));
	ALBEDO = mix(color, vec3(1.0), 0.3 + flash * 0.7);
	ROUGHNESS = 0.04 + g.r * 0.2;
	SPECULAR = 0.8;
	METALLIC = 0.0;
	EMISSION = color * ring * 0.28 + vec3(1.0) * (glint * 0.55 + glint2 * 0.35) + color * power * glow * (0.3 + ring) + vec3(flash);
	ALPHA = clamp(clear + ring * edge + glint * 0.75 + glint2 * 0.4 + g.r * 0.10 + flash * 0.6, 0.0, 1.0);
	LITE(0.00)
}
