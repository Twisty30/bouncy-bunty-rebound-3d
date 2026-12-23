shader_type spatial;
// One glowing picture that faces the camera: flash balls, star bursts, halos, god rays.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 form = vec4(0.0, 0.5, 1.0, 0.0);      // 0 ball 1 star 2 halo ring 3 god rays 4 cross glint; first radius, last radius, spin
PER_OBJECT vec4 rays = vec4(9.0, 0.6, 0.5, 0.3);      // how many, how thin, how uneven, share of life to grow
PER_OBJECT vec4 core = vec4(1.0, 0.95, 0.8, 3.0);     // inner colour, brightness
PER_OBJECT vec4 edge = vec4(1.0, 0.45, 0.08, 0.6);    // outer colour, body (how much it covers what is behind)
PER_OBJECT vec4 beat = vec4(0.05, 0.6, 0.0, 0.1);     // fade in, fade out (shares of life), pulse, pull toward the camera

varying flat float radius_v;

void vertex() {
	float k = clock.y > 0.0 ? clamp(clock.x / clock.y, 0.0, 1.0) : 0.5;
	float r = mix(form.y, form.z, ease_out(k / max(rays.w, 0.01), 3.0));
	r *= 1.0 + beat.z * sin(clock.x * 5.0 + clock.w * TAU);
	r *= length(MODEL_MATRIX[1].xyz) * mix(0.4, 1.0, clock.z);
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	c.z += beat.w;
	c.xy += (UV * 2.0 - 1.0) * r;
	VERTEX = c;
	radius_v = r;
}

void fragment() {
	float k = clock.y > 0.0 ? clamp(clock.x / clock.y, 0.0, 1.0) : 0.5;
	// flashes die by getting thinner and smaller inside, not by turning into pale glass
	float left = clock.y > 0.0 ? 1.0 - smoothstep(1.0 - beat.y, 1.0, k) : 1.0;
	float on = clock.y > 0.0 ? smoothstep(0.0, max(beat.x, 0.0001), k) * smoothstep(0.0, 0.45, left) : 1.0;
	on *= tint.a * clock.z;
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x) + form.w * clock.x + clock.w * TAU;
	float inner = 0.0;
	float outer = 0.0;
	float solid = 0.0;
	int mode = int(form.x + 0.5);
	if (mode == 0) {
		// a flash has a solid ball in it, a halo that stays only glows
		inner = clock.y > 0.0 ? 1.0 - smoothstep(0.05 * left, 0.08 + 0.42 * left, d) : pow(max(1.0 - d * 1.15, 0.0), 2.6);
		outer = pow(max(1.0 - d, 0.0), 1.7);
		solid = max(inner, outer * outer * 1.2);
	} else if (mode == 1) {
		// uneven spikes around a hot ball
		float s = ang / TAU * rays.x;
		float id = floor(s);
		float across = abs(fract(s) - 0.5) * 2.0;
		float len = mix(1.0, 0.35 + 0.65 * hash11(mod(id, rays.x) + clock.w * 37.0), rays.z);
		float wide = max(1.0 - d / len, 0.0) * (0.25 + 0.75 * left);
		float ray = (1.0 - smoothstep(wide * rays.y * 0.6, wide * rays.y + 0.03, across * (0.25 + d))) * step(d, len);
		float ball = 1.0 - smoothstep(0.10 * left, 0.08 + 0.26 * left, d);
		float vein = (1.0 - smoothstep(wide * rays.y * 0.15, wide * rays.y * 0.55 + 0.02, across * (0.25 + d))) * step(d, len);
		inner = clamp(vein * smoothstep(1.0, 0.3, d / len) + ball, 0.0, 1.0);
		float glow = pow(max(1.0 - d * 1.25, 0.0), 2.2);
		outer = max(ray, glow * left);
		solid = max(ray, max(inner, glow * glow));
	} else if (mode == 2) {
		// crisp front, soft tail toward the middle
		float w = mix(0.42, 0.13, k) * (0.4 + 0.6 * left);
		float x = (0.97 - d) / w;
		float aa = fwidth(d) * 1.5 / w;
		float front = smoothstep(-aa, aa, x);
		outer = front * pow(max(1.0 - x, 0.0), 1.6);
		inner = front * (1.0 - smoothstep(0.10, 0.34, x));
		solid = max(outer * outer, inner);
	} else if (mode == 3) {
		float n1 = texture(noise_tex, vec2(ang / TAU * 3.0, 0.13 + clock.x * 0.020)).r;
		float n2 = texture(noise_tex, vec2(ang / TAU * 5.0 + 0.4, 0.71 - clock.x * 0.027)).r;
		float s = abs(fract((ang) / TAU * rays.x) - 0.5) * 2.0;
		float spikes = (1.0 - smoothstep(0.0, 0.75 * (1.0 - d), s)) * 0.8;
		float shaft = smoothstep(0.35, 0.95, n1 * 0.6 + n2 * 0.55) + spikes * rays.z;
		float fall = pow(max(1.0 - d, 0.0), 1.35);
		outer = shaft * fall + pow(max(1.0 - d, 0.0), 4.0) * 0.8;
		inner = pow(max(1.0 - d * 1.9, 0.0), 2.0) + shaft * fall * fall * 0.35;
		solid = clamp(outer, 0.0, 1.0);
	} else {
		vec2 q = abs(p);
		float cr = max(0.0, 1.0 - q.x) * exp(-q.y * 26.0 / max(1.0 - q.x, 0.05)) + max(0.0, 1.0 - q.y) * exp(-q.x * 26.0 / max(1.0 - q.y, 0.05));
		outer = clamp(cr, 0.0, 1.0) + pow(max(1.0 - d, 0.0), 5.0) * 0.6;
		inner = clamp(cr * cr, 0.0, 1.0) + 1.0 - smoothstep(0.03, 0.12, d);
		solid = clamp(cr, 0.0, 1.0);
	}
	float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
	on *= smoothstep(0.0, radius_v * 0.35, gap);
	vec3 t = tint.rgb;
	vec3 cool = hotter(edge.rgb * t, 1.4) * min(core.a, 2.2) * 0.58;
	vec3 warm = mix(core.rgb, core.rgb * t, 0.65) * core.a * 0.62;
	float centre = mode == 2 ? 0.35 : mode == 4 ? 1.0 : 1.0 - smoothstep(0.08, 0.42, d);
	warm = mix(hotter(edge.rgb * t, 0.40) * min(core.a, 2.6) * 0.66, warm, centre);
	ALBEDO = mix(cool * outer, warm, clamp(inner, 0.0, 1.0)) * on;
	float body = mode == 0 || mode == 3 ? edge.a : min(edge.a * 1.7, 1.0);   // shapes cover, glows do not
	ALPHA = clamp(max(inner * 0.95, solid * body), 0.0, 1.0) * on;
	ALPHA = min(ALPHA, max(max(ALBEDO.r, ALBEDO.g), ALBEDO.b) * 1.25);      // a faint glow never leaves a grey smudge
}
