shader_type spatial;
// The ribbon behind a dashing bear or a star-powered run. UV.x = 0 at the head, 1 at the tail.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 col = vec4(1.0, 0.6, 0.2, 1.0);
PER_OBJECT vec4 life = vec4(0.0, 1.0, 0.0, 0.0);      // clock, strength

void fragment() {
	float u = UV.x;
	float v = abs(UV.y * 2.0 - 1.0);
	float n = texture(noise_tex, vec2(u * 0.7 - life.x * 1.6, UV.y * 0.9)).a;
	float n2 = texture(noise_tex, vec2(u * 0.25 - life.x * 0.9, UV.y * 2.2 + 0.4)).a;
	float fade = pow(1.0 - u, 1.4);
	float body = smoothstep(1.0, 0.35, v + u * 0.4) * smoothstep(u * 0.85 - 0.1, u * 0.85 + 0.25, n * 0.55 + n2 * 0.6);
	float line = smoothstep(0.55, 0.9, n2) * body;
	float edge_line = smoothstep(0.16, 0.0, abs(v - 0.86 + u * 0.3)) * 0.8;
	float a = clamp(body * 0.55 + line * 0.5 + edge_line, 0.0, 1.0) * fade * life.y * smoothstep(0.0, 0.04, u);
	vec3 white = mix(col.rgb, vec3(1.0), 0.6);
	ALBEDO = mix(hotter(col.rgb, 1.3) * 1.1, hotter(white, 0.8) * 1.5, clamp(line * 0.7 + edge_line * 0.5, 0.0, 1.0)) * a;
	ALPHA = min(a * 1.8, 0.95);      // covers what is behind it, so it keeps its colour in daylight
}
