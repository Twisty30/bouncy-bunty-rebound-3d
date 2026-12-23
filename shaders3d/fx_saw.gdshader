shader_type spatial;
// The spinning energy blade: a real toothed disc, white-hot at the cutting edge, with blue swirls.
render_mode unshaded, blend_premul_alpha, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 core = vec4(0.92, 0.98, 1.0, 2.2);
PER_OBJECT vec4 edge = vec4(0.10, 0.38, 1.0, 0.96);
PER_OBJECT vec4 look = vec4(22.0, 1.0, 0.0, 0.0);     // spin speed, size

varying vec3 spot;

void vertex() {
	float a = -clock.x * look.x;
	float c = cos(a), s = sin(a);
	spot = VERTEX;
	vec3 v = VERTEX * look.y * mix(0.15, 1.0, clock.z);
	VERTEX = vec3(v.x * c - v.y * s, v.x * s + v.y * c, v.z);
	NORMAL = vec3(NORMAL.x * c - NORMAL.y * s, NORMAL.x * s + NORMAL.y * c, NORMAL.z);
}

void fragment() {
	float d = length(spot.xy);
	float ang = atan(spot.y, spot.x);
	float arm = sin(ang * 4.0 + d * 13.0) * 0.5 + 0.5;
	float n = texture(noise_tex, vec2(ang / TAU * 4.0 + d * 1.2, d * 0.8)).a;
	float rimlight = smoothstep(0.62, 1.0, d);
	float slope = 1.0 - abs(normalize(NORMAL).z);
	float hotness = clamp(smoothstep(0.55, 0.95, arm + (n - 0.5) * 0.5) * 0.75 + rimlight * 0.9 + slope * 0.4 + smoothstep(0.24, 0.12, d), 0.0, 1.0);
	hotness *= mix(1.0, 0.25, smoothstep(0.20, 0.25, d) * smoothstep(0.34, 0.28, d));
	vec3 e = edge.rgb * tint.rgb;
	vec3 c = mix(e * (0.25 + 0.5 * n) * core.a, mix(core.rgb * tint.rgb, vec3(1.0), 0.35) * core.a, hotness * hotness);
	float on = tint.a * clock.z;
	ALBEDO = c * on;
	ALPHA = edge.a * on;
}
