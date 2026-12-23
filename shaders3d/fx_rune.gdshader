shader_type spatial;
// Glowing magic circle on the floor. The outer band and the inner star turn against each other, it
// writes itself in from the middle, and little pulses run outward.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D rune_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 core = vec4(0.95, 0.72, 1.0, 2.6);    // line colour, brightness
PER_OBJECT vec4 edge = vec4(0.42, 0.10, 0.95, 0.65);  // glow colour, body
PER_OBJECT vec4 look = vec4(0.5, 0.25, 0.35, 0.0);    // turning speed, share of life to draw, share to fade, urgent blinking

vec4 turned(vec2 p, float a) {
	float c = cos(a), s = sin(a);
	vec2 q = vec2(p.x * c - p.y * s, p.x * s + p.y * c);
	return textureLod(rune_tex, q * 0.5 + 0.5, 0.0);
}

void fragment() {
	bool once = clock.y > 0.0;
	float k = once ? clamp(clock.x / clock.y, 0.0, 1.0) : 0.5;
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	vec4 a = turned(p, clock.x * look.x);
	vec4 b = turned(p, -clock.x * look.x * 1.7);
	float n = texture(noise_tex, p * 0.35 + clock.x * 0.05).r;
	float drawn = once ? ease_out(k / look.y, 2.0) * 1.3 : clock.z * 1.3;
	float show = 1.0 - smoothstep(drawn - 0.12, drawn, d + n * 0.12);
	float front = (1.0 - smoothstep(0.0, 0.10, abs(d - drawn + 0.06))) * step(drawn, 1.2);
	float pulse = pow(1.0 - fract(clock.x * 0.55 - d * 0.6), 3.0);
	float blink = mix(1.0, 0.55 + 0.45 * sin(k * k * 46.0), look.w);
	float line = max(a.r, b.g);
	float glow = max(a.b, b.a);
	float on = tint.a * clock.z;
	if (once) {
		on *= 1.0 - smoothstep(1.0 - look.z, 1.0, k + n * 0.1 * k);
	}
	float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
	on *= mix(0.4, 1.0, 1.0 - smoothstep(0.3, 1.0, gap));
	float fillin = (1.0 - smoothstep(0.55, 1.0, d)) * (0.10 + 0.12 * n + 0.18 * pulse);
	vec3 t = tint.rgb;
	float hotline = line * show * (0.75 + 0.5 * pulse) + front * 0.8;
	float soft = (glow * 0.85 + fillin) * show;
	ALBEDO = (core.rgb * t * hotline * core.a + edge.rgb * t * soft * core.a * 0.55) * on * blink;
	ALPHA = clamp(line * show + soft * 0.7 + front * 0.5, 0.0, 1.0) * edge.a * on;
}
