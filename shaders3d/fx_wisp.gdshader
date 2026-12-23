shader_type spatial;
// A little ghost light: a glowing drop with a waving tail and two dark eyes.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 core = vec4(0.85, 1.0, 1.0, 2.0);
PER_OBJECT vec4 edge = vec4(0.05, 0.75, 0.85, 0.85);
PER_OBJECT vec4 lean = vec4(0.0, 0.0, 0.0, 0.0);      // where the tail drags to (x, y), look direction

varying vec3 spot;
varying float tail_v;

void vertex() {
	vec3 n = normalize(VERTEX);
	spot = n;
	float up = smoothstep(0.1, 1.0, n.y);
	float t = clock.x;
	vec3 p = n * 0.21;
	p.xz *= 1.0 - 0.72 * up;
	p.y += up * up * 0.42;
	p.x += up * up * (lean.x + sin(t * 6.0 - up * 3.0 + clock.w * 6.0) * 0.07);
	p.z += up * up * sin(t * 4.3 - up * 2.0) * 0.05;
	VERTEX = p * mix(0.2, 1.0, clock.z);
	NORMAL = n;
	tail_v = up;
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float n = texture(noise_tex, spot.xy * 0.5 + vec2(0.0, -clock.x * 0.5)).r;
	float hotness = clamp(pow(face, 1.3) * 1.2 - tail_v * 0.6 + (n - 0.5) * 0.4, 0.0, 1.0);
	vec3 c = mix(edge.rgb * tint.rgb * core.a * 0.6, core.rgb * tint.rgb * core.a, smoothstep(0.3, 0.9, hotness));
	float a = smoothstep(0.0, 0.4, face) * (1.0 - smoothstep(0.55, 1.0, tail_v + (n - 0.5) * 0.7));
	vec2 q = spot.xy - vec2(lean.z * 0.25, 0.02);
	float blink = step(0.06, fract(clock.x * 0.31 + clock.w));
	float eye = (1.0 - smoothstep(0.75, 1.0, length((vec2(abs(q.x), q.y) - vec2(0.27, 0.0)) / vec2(0.10, 0.19 * blink + 0.02)))) * step(0.0, spot.z);
	c = mix(c, vec3(0.0, 0.05, 0.08), eye);
	float on = tint.a * clock.z;
	ALBEDO = c * a * on;
	ALPHA = clamp(a * edge.a, 0.0, 1.0) * on;
}
