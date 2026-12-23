shader_type spatial;
// Lightning. One mesh of eight strips is bent into jagged, camera-facing bolts here; they jump to a
// new shape many times a second. Modes: a strike with branches, arcs climbing between two posts,
// tendrils around a ball.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 from = vec4(0.0, 6.0, 0.0, 0.0);      // start; w: 0 strike 1 climbing arcs 2 tendrils
PER_OBJECT vec4 to = vec4(0.0, 0.0, 0.0, 0.5);        // end (tendrils: x = first radius, y = last radius); wobble
PER_OBJECT vec4 core = vec4(0.95, 0.98, 1.0, 4.0);    // inner colour, brightness
PER_OBJECT vec4 edge = vec4(0.20, 0.45, 1.0, 0.5);    // glow colour, body
PER_OBJECT vec4 look = vec4(0.10, 14.0, 1.0, 0.5);    // half width (with glow), jumps per second, share of the strips used, branch length
PER_OBJECT vec4 grow = vec4(0.0, 1.0, 0.0, 0.0);      // time to reach the end, when it starts to die (share), flatten depth, smooth climb speed

varying vec2 st;
varying flat float on_v;
varying flat float dim_v;

float kink(float x, float s) {
	float i = floor(x);
	return mix(hash11(i + s * 17.31), hash11(i + 1.0 + s * 17.31), x - i) * 2.0 - 1.0;
}

vec3 jag(float u, float s, float count) {
	vec3 o = vec3(0.0);
	float a = 1.0;
	float f = count;
	for (int i = 0; i < 3; i++) {
		o += a * vec3(kink(u * f, s + float(i) * 3.1), kink(u * f, s + 5.7 + float(i) * 2.3), kink(u * f, s + 9.1 + float(i) * 1.7));
		a *= 0.48;
		f *= 2.6;
	}
	return o;
}

vec3 path(float u, float id, float s) {
	int mode = int(from.w + 0.5);
	float hold = smoothstep(0.0, 0.14, u) * smoothstep(1.0, 0.86, u);
	if (mode == 0) {
		vec3 a = from.xyz;
		vec3 b = to.xyz;
		float len = length(b - a);
		if (id < 0.5) {
			return mix(a, b, u) + jag(u, s, 4.0) * to.w * hold;
		}
		// a branch leaves the main bolt and forks away from it
		float at = mix(0.12, 0.85, hash11(id * 3.7 + s));
		vec3 root = mix(a, b, at) + jag(at, s, 4.0) * to.w * smoothstep(0.0, 0.14, at) * smoothstep(1.0, 0.86, at);
		vec3 d = normalize(b - a);
		vec3 off = hash31(id * 11.3 + s) * 2.0 - 1.0;
		off = normalize(off - d * dot(off, d) + d * 0.9);
		return root + off * u * len * look.w * mix(0.4, 1.0, hash11(id + s * 2.0)) + jag(u, s + id * 7.0, 3.0) * to.w * 0.5 * smoothstep(0.0, 0.2, u);
	}
	if (mode == 1) {
		float n = 8.0 * look.z;
		float climb = fract(id / max(n, 1.0) + clock.x * grow.w);
		vec3 p = vec3(mix(from.x, to.x, u), climb * from.y, 0.0);
		p.y += sin(u * PI) * 0.28 + jag(u, s + id * 7.0, 4.0).y * to.w * hold;
		p.x += jag(u, s + id * 7.0, 4.0).x * to.w * 0.3 * hold;
		p.z += jag(u, s + id * 7.0, 3.0).z * to.w * hold;
		return p;
	}
	vec3 d = normalize(hash31(id * 5.1 + s * 3.0) * 2.0 - 1.0 + 0.001);
	vec3 q = normalize(cross(d, vec3(0.31, 0.9, 0.2)));
	float reach = mix(0.55, 1.0, hash11(id * 9.0 + s));
	return from.xyz + d * mix(to.x, to.y * reach, u) + q * sin(u * 2.5) * to.y * 0.35 * (hash11(id + s) - 0.5) + jag(u, s + id * 7.0, 3.0) * to.w * u;
}

void vertex() {
	float id = floor(UV2.x + 0.5);              // which strip, 0..7
	float u = UV.x;
	float s = floor(clock.x * look.y + id * 0.37) * 1.37 + clock.w * 51.0;
	float used = step(id + 0.5, 8.0 * look.z);
	mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
	vec3 flat_z = vec3(1.0, 1.0, 1.0 - grow.z);
	vec3 p = (mv * vec4(path(u, id, s) * flat_z, 1.0)).xyz;
	float du = u > 0.98 ? -0.02 : 0.02;
	vec3 q = (mv * vec4(path(u + du, id, s) * flat_z, 1.0)).xyz;
	vec3 dir = (q - p) * sign(du);
	vec2 side = normalize(vec2(-dir.y, dir.x) + 0.00001);
	bool branch = from.w < 0.5 && id > 0.5;
	float w = look.x * length(MODEL_MATRIX[1].xyz);
	w *= branch ? mix(0.62, 0.12, u) : from.w > 1.5 ? mix(1.0, 0.25, u) : 1.0;
	w *= mix(0.75, 1.25, hash11(s + id));
	p.xy += side * (UV.y * 2.0 - 1.0) * w * used;
	p.z += 0.06;
	VERTEX = p;
	st = vec2(u, UV.y * 2.0 - 1.0);
	on_v = used * mix(0.55, 1.0, hash11(s * 1.7 + id * 2.0));
	dim_v = branch ? 0.55 : 1.0;
}

void fragment() {
	float k = clock.y > 0.0 ? clock.x / clock.y : 0.0;
	float shown = grow.x > 0.0 ? step(st.x, clock.x / grow.x) : 1.0;
	float die = clock.y > 0.0 ? 1.0 - smoothstep(grow.y, 1.0, k) : 1.0;
	float d = abs(st.y);
	float inner = 1.0 - smoothstep(0.10 * die, 0.24 * die + 0.02, d);
	float outer = pow(max(1.0 - d, 0.0), 2.4);
	float skin = 1.0 - smoothstep(0.22 * die, 0.46 * die + 0.02, d);      // a saturated edge that also shows on a bright sky
	float on = tint.a * clock.z * on_v * shown * smoothstep(0.0, 0.25, die);
	vec3 t = tint.rgb;
	vec3 rim = hotter(edge.rgb * t, 1.35);
	vec3 body = mix(rim * min(core.a, 2.4) * 0.55 * max(outer, skin * 0.8), mix(core.rgb, core.rgb * t, 0.6) * core.a * 0.8, inner);
	ALBEDO = body * on * dim_v;
	ALPHA = clamp(max(inner, skin * 0.85) + outer * edge.a * 0.5, 0.0, 1.0) * on * 0.92;
}
