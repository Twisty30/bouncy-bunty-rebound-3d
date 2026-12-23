shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#endif
#include "lite.gdshaderinc"
// Tank tread: the lugs are pushed out of a smooth belt and scrolled along it (flow.x = distance).

#include "res://shaders3d/foe_common.gdshaderinc"

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 flow = vec4(0.0);

uniform float links = 14.0;
uniform float lug = 0.022;
uniform vec3 rubber : source_color = vec3(0.10, 0.10, 0.115);
uniform vec3 worn : source_color = vec3(0.42, 0.42, 0.45);

varying float up;

float lug_at(float u) {
	float q = abs(fract(u * links + flow.x) - 0.5);
	return smoothstep(0.30, 0.18, q);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	up = lug_at(UV.x) * smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.95, UV.y);
	VERTEX += NORMAL * up * lug;
}

void fragment() {
	vec4 g = tri_grunge(lp * 1.6 + 0.4, tri_weights(normalize(ln)));
	float k = lug_at(UV.x);
	float side = smoothstep(0.06, 0.0, abs(k - 0.5) - 0.42);
	float shine = smoothstep(0.55, 1.0, k) * (0.35 + 0.65 * g.b);
	vec3 c = mix(rubber * (0.45 + 0.55 * k), worn, shine * 0.55);
	c = mix(c, vec3(0.20, 0.14, 0.09), smoothstep(0.55, 0.9, g.g) * 0.5 * (1.0 - k));
	ALBEDO = mix(c, vec3(1.0), flash);
	METALLIC = shine * 0.7;
	ROUGHNESS = mix(0.8, 0.45, shine);
	AO = mix(0.35, 1.0, COLOR.g) * mix(0.55, 1.0, k);
	AO_LIGHT_AFFECT = 0.5;
	EMISSION = hot(0.0) * heat * (1.0 - k) * 0.12 + vec3(flash * 1.6);
	LITE(0.00)
}
