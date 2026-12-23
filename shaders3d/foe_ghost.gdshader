shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, depth_draw_always, cull_back;
#else
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert_wrap, specular_disabled;
#endif
#include "lite.gdshaderinc"
// Spectral bed-sheet: bright at the rim, thin in the middle, the hem frays into wisps and
// trails behind when the ghost moves (flow = where the tail drags to, in model space).

#include "res://shaders3d/foe_common.gdshaderinc"

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 flow = vec4(0.0);

uniform vec3 color : source_color = vec3(0.80, 0.92, 1.0);
uniform vec3 deep : source_color = vec3(0.22, 0.42, 0.95);
uniform float height = 1.08;
uniform float inside = 0.0;      // 1 for the pass that draws the inner side of the hem
uniform float solid = 0.80;

varying float hang;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	vec3 p = VERTEX;
	hang = clamp(1.0 - UV.y / 0.55, 0.0, 1.0);
	float h2 = hang * hang;
	float t = TIME * 3.2 + flow.w;
	float a = atan(p.z, p.x);
	p.xz += normalize(p.xz + 1e-4) * (sin(a * 5.0 + t * 0.9) * 0.05 + sin(a * 3.0 - t * 1.3) * 0.035) * hang;
	p.x += sin(p.y * 6.5 + t) * 0.055 * hang;
	p.z += cos(p.y * 5.5 + t * 0.8) * 0.045 * hang;
	p += flow.xyz * h2;
	VERTEX = p;
}

void fragment() {
	vec3 w = tri_weights(normalize(ln));
	vec3 fp = lp * vec3(0.9, 0.55, 0.9);
	vec4 g = tri_grunge(fp + vec3(0.0, TIME * 0.09, 0.0), w);
	vec4 g2 = tri_grunge(fp * 0.5 - vec3(0.05, TIME * 0.05, 0.0), w);
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(f, 1.6);
	float fray = smoothstep(0.0, 0.16, UV.y - 0.015 - max(g.g * 0.55 + g2.g * 0.45 - 0.45, 0.0) * 0.55);
	vec3 c = mix(mix(deep, color, 0.12 + 0.88 * smoothstep(0.05, 0.62, UV.y)), color, rim * 0.6);
	c = mix(c, deep * vec3(1.1, 1.25, 1.15), smoothstep(0.35, 0.95, f) * 0.62);   // blue outline, as on the sprite
	c = mix(c, deep * 0.6, inside * 0.7);
	float a = mix(solid, 0.98, rim) - (1.0 - smoothstep(0.05, 0.6, UV.y)) * 0.22 + (g2.g - 0.5) * 0.22;
	ALBEDO = mix(c, vec3(1.0), flash);
	EMISSION = c * (0.26 + rim * 0.75 + (1.0 - UV.y) * 0.30) * (1.0 - inside * 0.6) + vec3(flash * 1.4);
	ROUGHNESS = 0.9;
	ALPHA = clamp(a * fray * (1.0 - inside * 0.35), 0.0, 1.0);
	LITE(0.00)
}
