shader_type spatial;
// Royal cloth that hangs from a pole and rolls slowly in the draught. UV.y: 0 at the pole, 1 at the hem.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled, world_vertex_coords, alpha_to_coverage;
#else
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage;
#endif
#include "lite.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway = 0.22;
uniform float speed = 1.0;
uniform vec3 shine_through : source_color = vec3(0.45, 0.08, 0.06);

void vertex() {
	vec3 side = normalize(MODEL_MATRIX[0].xyz);
	vec3 front = normalize(MODEL_MATRIX[2].xyz);
	float home = dot(MODEL_MATRIX[3].xyz, vec3(0.7, 0.3, 0.5));
	float t = TIME * speed + home;
	float h = UV.y;
	float roll = sin(t * 1.5 - h * 4.2 + UV.x * 1.4) + 0.45 * sin(t * 2.7 - h * 7.5 - UV.x * 2.6);
	float slope = -4.2 * cos(t * 1.5 - h * 4.2 + UV.x * 1.4) - 3.4 * cos(t * 2.7 - h * 7.5 - UV.x * 2.6);
	VERTEX += front * roll * sway * h * 0.55 + side * sin(t * 0.8) * sway * h * h * 0.35;
	NORMAL = normalize(NORMAL + vec3(0.0, 1.0, 0.0) * slope * sway * h * 0.10);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float gold = smoothstep(0.10, 0.30, tex.g - tex.b * 0.6);
	ALBEDO = tex.rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	METALLIC = gold * 0.55;
	ROUGHNESS = mix(0.9, 0.42, gold);
	SPECULAR = 0.3;
	BACKLIGHT = shine_through * (1.0 - gold);
	AO = UV2.y;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));
	LITE_BUMP
	LITE(0.00)
}
