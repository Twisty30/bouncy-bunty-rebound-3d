shader_type spatial;
// Fire tongues on a few layered sheets that turn around their own axis to face the camera. The local
// +Y axis is where the fire points. Works for torches, jets, pillars and dark magic flames.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 fire = vec4(0.4, 1.2, 0.5, 1.6);      // half width, height, raggedness, speed
PER_OBJECT vec4 form = vec4(0.0, 0.0, 0.0, 1.0);      // 0 torch 1 jet 2 pillar; ring radius (many small tongues); dark middle; share of the sheets used
PER_OBJECT vec4 hot = vec4(1.0, 0.36, 0.06, 1.6);     // flame colour, brightness
PER_OBJECT vec4 edge = vec4(0.55, 0.06, 0.01, 0.85);  // cool outer colour, body
PER_OBJECT vec4 grow = vec4(0.08, 0.3, 0.0, 0.0);     // one-shots: rise time, die-down time (seconds)

varying vec2 st;
varying flat vec3 pick;
varying flat float soft_v;

void vertex() {
	float id = UV2.x;                          // which sheet, 0..1
	float unit = length(MODEL_MATRIX[1].xyz);
	float h1 = hash11(id * 91.7 + clock.w * 13.0);
	float h2 = hash11(id * 37.3 + 4.0 + clock.w * 7.0);
	vec3 base = vec3(0.0);
	float wide = fire.x;
	float tall = fire.y;
	if (form.y > 0.0) {
		float a = id * TAU * 0.98;
		base = vec3(cos(a) * form.y, 0.0, sin(a) * form.y);
		tall *= mix(0.65, 1.1, h1);
		wide *= mix(0.8, 1.2, h2);
	} else {
		wide *= mix(1.0, 0.72, id);
		tall *= mix(1.0, 0.86, id) ;
	}
	float up = clock.z;
	if (clock.y > 0.0) {
		up *= ease_out(clock.x / max(grow.x, 0.001), 2.5) * (1.0 - smoothstep(clock.y - grow.y, clock.y, clock.x) * 0.8);
	}
	tall *= form.x > 0.5 ? up : mix(0.25, 1.0, up);
	st = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
	vec3 at = (mv * vec4(base, 1.0)).xyz;
	vec3 axis = normalize(mat3(mv) * vec3(0.0, 1.0, 0.0));
	vec3 side = normalize(cross(axis, normalize(-at)));
	at += axis * st.y * tall * unit + side * st.x * wide * unit;
	at.z += (form.y > 0.0 ? 0.0 : (id - 0.5) * 0.3 * fire.x) * unit;
	VERTEX = at;
	pick = vec3(h1 * 5.0, h2 * 5.0, step(id, form.w));
	soft_v = 0.25 * wide * unit + 0.02;
}

void fragment() {
	if (pick.z < 0.5) {
		discard;
	}
	float v = st.y;
	float u = st.x;
	float t = clock.x * fire.w;
	int mode = int(form.x + 0.5);
	float stretch = fire.y / max(fire.x, 0.01) * 0.10;
	float bend = texture(noise_tex, vec2(u * 0.12 + pick.x, v * stretch * 0.7 - t * 0.42 + pick.y)).r - 0.5;
	float uu = u + bend * fire.z * 1.6 * smoothstep(0.0, 0.5, v);
	float n = texture(noise_tex, vec2(uu * 0.22 + pick.y, v * stretch - t * 0.62 + pick.x)).r;
	float n2 = texture(noise_tex, vec2(uu * 0.40 - pick.x, v * stretch * 1.9 - t * 0.95)).a;
	float lick = n * 0.62 + n2 * 0.38;
	float prof;
	float top;
	if (mode == 0) {
		prof = pow(smoothstep(-0.06, 0.24, v), 0.7) * pow(max(1.0 - v, 0.0), 0.75) * 1.12;
		top = v * 0.95;
	} else if (mode == 1) {
		prof = mix(0.34, 0.92, smoothstep(0.0, 0.45, v)) * (1.0 - smoothstep(0.82, 1.0, v) * 0.6);
		top = smoothstep(0.45, 1.0, v);
	} else {
		prof = mix(1.0, 0.74, smoothstep(0.0, 0.12, v)) * (1.0 - 0.15 * v);
		top = smoothstep(0.72, 1.0, v);
	}
	float body = prof - abs(uu);
	float heat = body * 1.25 + (lick - 0.50) * (0.55 + top * 1.5) * (0.5 + fire.z) - top * 0.42;
	float a = smoothstep(0.0, 0.10, heat);
	// tongues of hotter and cooler gas run through the body, so it never clips to one flat colour
	float temp = clamp(heat * 0.85 + ((n2 - 0.5) * 0.95 + (n - 0.5) * 0.5) * smoothstep(0.04, 0.30, fire.z) + (1.0 - v) * 0.10, 0.0, 1.0);
	float on = tint.a * smoothstep(0.0, 0.35, clock.z);
	if (clock.y > 0.0) {
		float left = 1.0 - smoothstep(clock.y - grow.y, clock.y, clock.x);
		a *= smoothstep(0.0, 0.25, heat - (1.0 - left) * 0.9 + 0.12);
		on *= smoothstep(0.0, 0.2, left);
	}
	float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
	on *= smoothstep(0.0, soft_v, gap + 0.02);
	vec3 c = mix(edge.rgb * tint.rgb, fire_ramp(hot.rgb * tint.rgb, clamp(temp + 0.10, 0.0, 1.0)) * hot.a, smoothstep(0.0, 0.22, heat));
	c *= 1.0 - form.z * smoothstep(0.25, 0.75, heat) * 0.97;
	ALBEDO = c * a * on;
	ALPHA = clamp(a * edge.a, 0.0, 1.0) * on;
}
