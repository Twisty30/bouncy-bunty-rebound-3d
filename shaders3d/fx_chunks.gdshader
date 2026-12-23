shader_type spatial;
// Solid bits that fly, tumble, bounce and shrink away: rock and earth lumps, ice shards, crystal
// splinters, water drops, confetti. Lit like everything else in the level.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled, skip_vertex_transform;
#else
render_mode cull_disabled, skip_vertex_transform;
#endif
#include "lite.gdshaderinc"

#include "res://shaders3d/fx_swarm.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 col_a = vec4(0.5, 0.36, 0.24, 0.9);   // one colour, roughness
PER_OBJECT vec4 col_b = vec4(0.36, 0.25, 0.17, 0.0);  // the other colour, glow
PER_OBJECT vec4 look = vec4(0.0, 6.0, 0.0, 0.0);      // 0 rock 1 glassy 2 confetti; spin; flutter; metal

varying vec3 col_v;
varying vec3 spot;
varying flat float seed_v;

vec3 turn(vec3 v, vec3 axis, float a) {
	float c = cos(a);
	return v * c + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - c);
}

void vertex() {
	Piece b = swarm(CUSTOM0, CUSTOM1, MODEL_MATRIX);
	float r = mix(size.x, size.y, b.k) * mix(1.0 - size.z, 1.0 + size.z, b.r.x) * b.unit * b.on;
	r *= 1.0 - smoothstep(0.72, 1.0, b.k);
	vec3 axis = normalize(CUSTOM1.xyz - 0.5 + 0.001);
	float a = b.r.y * TAU + b.age * look.y * mix(0.5, 1.5, b.r.w);
	vec3 v = turn(VERTEX, axis, a);
	vec3 n = turn(NORMAL, axis, a);
	if (look.x > 1.5) {
		float w = b.age * 5.0 + b.r.x * 20.0;
		b.pos += vec3(sin(w), 0.0, cos(w * 0.8)) * look.z * b.k * b.unit;
	}
	VERTEX = (VIEW_MATRIX * vec4(b.pos + v * r, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	spot = v;
	seed_v = b.r.w;
	if (look.x > 1.5) {
		float h = floor(b.r.w * 5.999);
		vec3 c = h < 1.0 ? vec3(1.0, 0.08, 0.22) : h < 2.0 ? vec3(1.0, 0.58, 0.03) : h < 3.0 ? vec3(0.10, 0.62, 1.0)
				: h < 4.0 ? vec3(0.16, 0.85, 0.18) : h < 5.0 ? vec3(0.62, 0.20, 1.0) : vec3(1.0, 0.95, 0.9);
		col_v = c;
	} else {
		col_v = mix(col_a.rgb, col_b.rgb, b.r.z);
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = n;
	float grain = texture(noise_tex, spot.xy * 0.35 + spot.z * 0.2 + seed_v * 7.0).a;
	vec3 c = col_v * tint.rgb;
	if (look.x < 0.5) {
		c *= 0.55 + 0.75 * grain;
	}
	float rim = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = c;
	ROUGHNESS = col_a.a;
	METALLIC = look.w;
	SPECULAR = look.x > 0.5 && look.x < 1.5 ? 0.9 : 0.4;
	EMISSION = c * col_b.a * (look.x > 0.5 ? 0.35 + rim * 1.6 : 1.0);
	LITE(0.00)
}
