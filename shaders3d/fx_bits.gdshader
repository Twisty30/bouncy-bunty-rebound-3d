shader_type spatial;
// Glowing sparks, twinkles, motes and snowflakes. Drawn as "light plus a bit of body", so they
// shine at night and still stand out against a bright sky.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_swarm.gdshaderinc"

uniform sampler2D flake_tex : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 col_a = vec4(1.0, 0.7, 0.2, 2.0);     // young colour, brightness
PER_OBJECT vec4 col_b = vec4(1.0, 0.25, 0.05, 1.0);   // old colour, brightness
PER_OBJECT vec4 look = vec4(0.0, 0.12, 0.0, 0.7);     // 0 streak 1 twinkle 2 mote 3 snowflake; stretch; flicker; body

varying flat vec4 col_v;
varying flat vec2 mode_v;
varying flat vec2 cell_v;

void vertex() {
	Piece b = swarm(CUSTOM0, CUSTOM1, MODEL_MATRIX);
	float r = mix(size.x, size.y, b.k) * mix(1.0 - size.z, 1.0 + size.z, b.r.x) * b.unit * b.on;
	float fade = 1.0;
	int mode = int(look.x + 0.5);
	vec2 corner = UV * 2.0 - 1.0;
	vec3 c = (VIEW_MATRIX * vec4(b.pos, 1.0)).xyz;
	if (mode == 0) {
		vec3 v = mat3(VIEW_MATRIX) * b.vel;
		float len = length(v.xy);
		vec2 dir = len > 0.001 ? v.xy / len : vec2(1.0, 0.0);
		float reach = r + min(len * look.y, 1.6 * b.unit) * step(0.0001, r);
		c.xy += dir * (corner.x - 0.8) * reach + vec2(-dir.y, dir.x) * corner.y * r;
		fade = 1.0 - smoothstep(0.75, 1.0, b.k);
	} else {
		float turn = mode == 1 ? (b.r.y - 0.5) * 0.5 : b.r.y * TAU + (b.r.x - 0.5) * 3.0 * b.age;
		float beat = mix(1.0, 0.35 + 0.65 * abs(sin(b.age * mix(9.0, 16.0, b.r.w) + b.r.z * 9.0)), look.z);
		float pop = smoothstep(0.0, 0.12, b.k) * (1.0 - smoothstep(0.55, 1.0, b.k));
		r *= (mode == 3 ? min(pop * 2.0, 1.0) : pop * beat);
		vec2 ax = vec2(cos(turn), sin(turn));
		c.xy += (ax * corner.x + vec2(-ax.y, ax.x) * corner.y) * r;
	}
	c.z += 0.05;
	VERTEX = c;
	vec4 col = mix(col_a, col_b, smoothstep(0.1, 0.9, b.k + (b.r.w - 0.5) * 0.5));
	col_v = vec4(col.rgb * tint.rgb * col.a, fade * tint.a * clock.z);
	mode_v = vec2(look.x, look.w);
	cell_v = floor(vec2(b.r.x, b.r.y) * 1.999) * 0.5;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	int mode = int(mode_v.x + 0.5);
	float core;
	float halo;
	if (mode == 0) {
		float along = p.x * 0.5 + 0.5;
		float w = pow(along, 0.8) * (1.0 - smoothstep(0.86, 1.0, along));
		float d = abs(p.y) / max(w, 0.02);
		core = (1.0 - smoothstep(0.10, 0.50, d)) * smoothstep(0.1, 0.8, along);
		halo = (1.0 - smoothstep(0.55, 1.0, d)) * smoothstep(0.0, 0.35, along);
	} else if (mode == 1) {
		vec2 q = sqrt(abs(p));
		float s = 1.0 - (q.x + q.y);
		core = smoothstep(0.0, 0.10, s);
		halo = pow(max(1.0 - length(p), 0.0), 3.0) * 0.55 + smoothstep(-0.12, 0.1, s) * 0.5;
	} else if (mode == 2) {
		float d = length(p);
		core = 1.0 - smoothstep(0.22, 0.36, d);
		halo = pow(max(1.0 - d, 0.0), 2.2) * 0.7;
	} else {
		float s = texture(flake_tex, cell_v + UV * 0.5).r;
		core = smoothstep(0.35, 0.6, s);
		halo = smoothstep(0.02, 0.30, s);
	}
	float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
	float on = col_v.a * smoothstep(0.0, 0.12, gap + 0.1);
	vec3 white = hotter(col_v.rgb, mode == 3 ? 0.85 : 0.45) * 0.72;
	ALBEDO = mix(hotter(col_v.rgb, 1.6) * halo * 0.55, white, core) * on;
	ALPHA = clamp((core + halo) * mode_v.y, 0.0, 1.0) * on;
}
