shader_type spatial;
// Glowing coals: dark crust, bright cracks, a slow breath of air going over them.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, world_vertex_coords;
#else
render_mode world_vertex_coords;
#endif
#include "lite.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;      // noise_rgba.png
uniform vec3 hot : source_color = vec3(1.0, 0.62, 0.16);
uniform vec3 warm : source_color = vec3(0.9, 0.13, 0.02);
uniform float power = 5.0;

varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec4 n = texture(noise_tex, pos.xz * 0.9 + pos.y * 0.4);
	float breath = 0.65 + 0.35 * sin(TIME * 1.7 + pos.x * 3.0 + n.r * 5.0);
	float heat = smoothstep(0.55, 0.05, n.g) * 0.8 + smoothstep(0.55, 0.95, n.r) * 0.6;
	heat = clamp(heat * breath + 0.12, 0.0, 1.0);
	ALBEDO = vec3(0.035, 0.022, 0.02);
	ROUGHNESS = 0.95;
	EMISSION = mix(warm, hot, heat * heat) * heat * power;
	LITE(0.00)
}
