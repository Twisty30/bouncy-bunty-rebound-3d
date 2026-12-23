shader_type spatial;
// Light shafts, magic columns and the low walls of energy around shock rings: an open tube whose
// middle glows softly and whose rim shines, with streaks running up it.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 tube = vec4(0.5, 0.4, 5.0, 5.0);      // first radius, last radius, first height, last height
PER_OBJECT vec4 core = vec4(1.0, 0.97, 0.85, 1.6);    // inner colour, brightness
PER_OBJECT vec4 edge = vec4(1.0, 0.75, 0.25, 0.45);   // outer colour, body
PER_OBJECT vec4 flow = vec4(5.0, 1.2, 0.6, 1.0);      // streaks around, speed up, streak strength, flare of the top (1 = straight)
PER_OBJECT vec4 beat = vec4(0.12, 0.4, 0.5, 0.5);     // fade in, fade out, softness of the top, rim (0) or middle (1)

void vertex() {
	float k = clock.y > 0.0 ? clamp(clock.x / clock.y, 0.0, 1.0) : 1.0;
	float e = ease_out(k, 3.0);
	float r = mix(tube.x, tube.y, e) * mix(1.0, flow.w, VERTEX.y) * mix(0.3, 1.0, clock.z);
	VERTEX = vec3(VERTEX.x * r, VERTEX.y * mix(tube.z, tube.w, e), VERTEX.z * r);
}

void fragment() {
	float k = clock.y > 0.0 ? clamp(clock.x / clock.y, 0.0, 1.0) : 0.5;
	float on = (clock.y > 0.0 ? window(k, beat.x, beat.y) : 1.0) * tint.a * clock.z;
	float v = 1.0 - UV.y;                       // 0 at the floor
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float middle = pow(face, 1.6);
	float rim = pow(1.0 - face, 1.5) * smoothstep(0.0, 0.22, face);
	float n = texture(noise_tex, vec2(UV.x * flow.x, v * 0.22 - clock.x * flow.y * 0.2 + clock.w)).a;
	float n2 = texture(noise_tex, vec2(UV.x * flow.x * 0.5 + 0.37, v * 0.06 - clock.x * flow.y * 0.09)).r;
	float streak = mix(1.0, smoothstep(0.30, 0.95, n * 0.55 + n2 * 0.6) * 2.0, flow.z);
	float up = 1.0 - smoothstep(1.0 - beat.z, 1.0, v + (n - 0.5) * 0.35 * beat.z);
	up *= smoothstep(0.0, 0.03, v);
	float a = mix(rim * 2.2, middle, beat.w) * streak * up;
	float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
	on *= smoothstep(0.0, 0.25, gap);
	vec3 t = tint.rgb;
	float hotpart = smoothstep(0.45, 1.3, a + (1.0 - v) * 0.15);
	ALBEDO = (hotter(edge.rgb * t, 1.25) * a * core.a * 0.6 + mix(core.rgb, core.rgb * t, 0.65) * hotpart * core.a * 0.8) * on;
	ALPHA = clamp(a * edge.a * 1.6, 0.0, 0.92) * on;
}
