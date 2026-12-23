shader_type spatial;
// The water crown of a splash: a thin wall of water thrown up in a ring, fingers at its rim, that
// thins out and falls back.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#else
render_mode cull_disabled, depth_draw_never, blend_mix;
#endif
#include "lite.gdshaderinc"

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 crown = vec4(0.25, 0.95, 1.25, 0.6);  // first radius, last radius, height, flare
PER_OBJECT vec4 col_a = vec4(0.25, 0.68, 0.95, 0.75); // water colour, opacity

varying float high;
varying float around;

void vertex() {
	float k = clamp(clock.x / clock.y, 0.0, 1.0);
	float v = VERTEX.y;
	around = UV.x;
	float ang = UV.x * TAU;
	float lobes = 0.72 + 0.28 * sin(ang * 9.0 + clock.w * 20.0) + 0.16 * sin(ang * 4.0 + 1.3);
	float jump = 4.0 * k * (1.0 - k) * (1.25 - 0.25 * k);
	float tall = crown.z * jump * mix(1.0, lobes, v);
	float r = mix(crown.x, crown.y, ease_out(k, 2.0)) * (1.0 + crown.w * v * v * (0.5 + k));
	VERTEX = vec3(cos(ang) * r, v * tall, sin(ang) * r);
	NORMAL = normalize(vec3(cos(ang), -0.55 * v, sin(ang)));
	high = v;
}

void fragment() {
	float k = clamp(clock.x / clock.y, 0.0, 1.0);
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) {
		n = -n;
	}
	float w = texture(noise_tex, vec2(around * 5.0, high * 0.35 - k * 0.7)).a;
	float w2 = texture(noise_tex, vec2(around * 3.0 + 0.4, high * 0.6 - k * 0.5)).g;
	NORMAL = normalize(n + (vec3(w, w2, w * w2) - 0.5) * 0.7);
	float rim = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 2.0);
	float foam = smoothstep(0.62, 0.95, high + (w - 0.5) * 0.7);
	float hole = smoothstep(k * 1.35 - 0.45, k * 1.35 - 0.25, w2 * 0.8 + (1.0 - high) * 0.35);
	ALBEDO = mix(col_a.rgb, vec3(0.95, 0.99, 1.0), clamp(foam + rim * 0.4, 0.0, 1.0)) * clamp(tint.rgb, 0.0, 1.5);
	EMISSION = col_a.rgb * tint.rgb * (0.10 + 0.25 * rim);
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	ALPHA = clamp((col_a.a * (0.55 + 0.45 * rim) + foam * 0.5) * hole, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, k)) * tint.a;
	LITE(0.00)
}
