shader_type spatial;
// Broken ground: cracks that shoot out from the middle, glow like lava and cool down, with a scorched
// stain around them. It only shows where there really is floor right underneath.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D round_tex : filter_linear, repeat_disable;
uniform sampler2D long_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 hot = vec4(1.0, 0.38, 0.06, 2.5);     // glow colour, brightness
PER_OBJECT vec4 dark = vec4(0.05, 0.035, 0.03, 0.75); // crack and stain colour, strength
PER_OBJECT vec4 look = vec4(0.0, 0.18, 0.55, 0.35);   // 0 round 1 long; share of life to spread; share it glows; share to fade

void fragment() {
	float k = clamp(clock.x / clock.y, 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	bool wide = look.x > 0.5;
	float d = wide ? abs(p.x) : length(p);
	vec3 c = wide ? texture(long_tex, UV).rgb : texture(round_tex, UV).rgb;
	float n = texture(noise_tex, p * (wide ? vec2(1.2, 0.35) : vec2(0.45)) + clock.w).r;
	float reach = ease_out(k / look.y, 2.4) * 1.1;
	float open = 1.0 - smoothstep(reach - 0.10, reach, d);
	float body = c.r * open;
	float line = smoothstep(0.50, 0.62, body);
	float near = smoothstep(0.02, 0.6, body);
	float edge_fade = wide ? (1.0 - smoothstep(0.55, 1.0, abs(p.y))) * (1.0 - smoothstep(0.8, 1.0, d)) : 1.0 - smoothstep(0.55, 1.0, d);
	float stain = edge_fade * open * smoothstep(0.30, 0.75, n + (1.0 - d) * 0.35);
	float heat = (1.0 - smoothstep(look.z * 0.25, look.z, k + d * 0.18 * k)) * (0.8 + 0.2 * sin(clock.x * 30.0 + n * 20.0));
	float tip = (1.0 - smoothstep(0.0, 0.16, abs(d - reach + 0.05))) * step(reach, 1.05);
	float on = tint.a * (1.0 - smoothstep(1.0 - look.w, 1.0, k + n * 0.08 * k));
	float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
	on *= 1.0 - smoothstep(0.35, 0.9, gap);
	vec3 h = hot.rgb * tint.rgb;
	vec3 glow = fire_ramp(h, clamp(heat * (0.45 + 0.55 * line) + tip * 0.4, 0.0, 1.0)) * hot.a * (line + near * near * 0.28);
	float cover = clamp(line * 0.95 + stain * 0.55 * dark.a + near * 0.25, 0.0, 1.0) * dark.a;
	ALBEDO = (dark.rgb * cover + glow * max(heat, tip * line)) * on;
	ALPHA = clamp(max(cover, line * heat), 0.0, 1.0) * on;
}
