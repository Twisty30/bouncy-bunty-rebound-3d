shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#endif
#include "lite.gdshaderinc"
// A dark glass visor with glowing eyes behind it, drawn from a handful of numbers, so one
// little panel can blink, glare, look around, go dizzy or give up.
//   face_a = open (0..1), angry (-1 sad .. 1 furious), look x, look y
//   face_b = mode (0 eyes, 1 crosses, 2 dizzy spirals, 3 happy arcs, 4 hurt > <), brightness, shake, talk
// lens = true draws one round camera-like eye that fills the panel.

#include "res://shaders3d/foe_common.gdshaderinc"

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 tint : source_color = vec4(0.35, 0.9, 1.0, 1.0);
PER_OBJECT vec4 face_a = vec4(1.0, 0.0, 0.0, 0.0);
PER_OBJECT vec4 face_b = vec4(0.0, 1.0, 0.0, 0.0);

uniform bool lens = false;
uniform float aspect = 2.6;
uniform float gap = 0.42;               // half the distance between the eyes
uniform vec2 eye = vec2(0.17, 0.33);    // half size of an eye, in panel heights
uniform vec3 back : source_color = vec3(0.012, 0.018, 0.03);
uniform float energy = 2.1;
uniform float mirror_x = 1.0;

float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float seg(vec2 p, vec2 a, vec2 b, float r) {
	vec2 q = p - a, d = b - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r;
}

float one_eye(vec2 p, float side) {
	int mode = int(face_b.x + 0.5);
	if (mode == 1) {
		float s = eye.y * 0.62;
		return min(seg(p, vec2(-s), vec2(s), 0.055), seg(p, vec2(-s, s), vec2(s, -s), 0.055));
	}
	if (mode == 2) {
		float r = length(p);
		float a = atan(p.y, p.x) * side;
		float k = abs(fract(r * 7.5 - a / 6.2832 + TIME * 1.8) - 0.5) - 0.22;
		return max(k * 0.13, r - eye.y * 0.95);
	}
	if (mode == 3) {
		vec2 q = p + vec2(0.0, eye.y * 0.45);
		return max(abs(length(q * vec2(1.0, 0.9)) - eye.x * 1.15) - 0.06, -q.y + 0.02);
	}
	if (mode == 4) {
		float s = eye.x * 1.05;
		return min(seg(p, vec2(side * s, s * 1.1), vec2(-side * s * 0.7, 0.0), 0.055),
				seg(p, vec2(side * s, -s * 1.1), vec2(-side * s * 0.7, 0.0), 0.055));
	}
	float open = clamp(face_a.x, 0.0, 1.3);
	vec2 b = vec2(eye.x * (1.0 + (1.0 - min(open, 1.0)) * 0.25), max(eye.y * open, 0.035));
	float d = rbox(p, b, min(min(b.x, b.y), 0.16));
	float ang = face_a.y;
	float lid = p.y - p.x * side * ang * 0.95 - b.y * (1.0 - abs(ang) * 0.62);
	return max(d, lid * 0.72);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	p.x *= mirror_x;
	vec2 look = face_a.zw;
	p.x += sin(TIME * 90.0) * 0.03 * face_b.z;
	float d;
	float core = 0.0;
	if (lens) {
		vec2 q = p - look * vec2(0.16, 0.14);
		float r = length(q);
		float open = clamp(face_a.x, 0.0, 1.3);
		int mode = int(face_b.x + 0.5);
		if (mode == 0) {
			float ringd = abs(r - 0.29) - 0.075;
			float pup = r - 0.125;
			d = min(ringd, pup);
			core = 1.0 - smoothstep(0.0, 0.16, r);
		} else if (mode == 1) {
			d = min(seg(q, vec2(-0.2), vec2(0.2), 0.05), seg(q, vec2(-0.2, 0.2), vec2(0.2, -0.2), 0.05));
		} else {
			float k = abs(fract(r * 5.0 - atan(q.y, q.x) / 6.2832 + TIME * 1.8) - 0.5) - 0.24;
			d = max(k * 0.18, r - 0.42);
		}
		// eyelid: a dark cut from above, tilted when angry
		float lid = p.y - p.x * face_a.y * 0.55 - mix(-0.5, 0.5, open) + abs(face_a.y) * 0.10;
		d = max(d, lid);
	} else {
		vec2 q = p - look * vec2(0.16, 0.10);
		float side = q.x < 0.0 ? -1.0 : 1.0;
		d = one_eye(q - vec2(side * gap, 0.0), side);
	}
	float aa = fwidth(p.y) * 0.8 + 0.004;
	float on = 1.0 - smoothstep(-aa, aa, d);
	float halo = exp(-max(d, 0.0) * 11.0) * 0.10;
	// tiny lamps you only notice close up
	float cell = fwidth(p.y) * 60.0;
	vec2 gr = abs(fract(p * 34.0) - 0.5);
	float dots = mix(1.0 - smoothstep(0.30, 0.5, max(gr.x, gr.y)) * 0.5, 1.0, smoothstep(0.3, 1.2, cell));
	vec4 g = texture(grunge, UV * vec2(aspect, 1.0) * 0.45 + 0.13);

	vec3 light = tint.rgb * (on * dots * (lens ? 0.9 : 1.0) + halo);
	light += mix(tint.rgb, vec3(1.0), 0.65) * (on * 0.10 + core * on * 0.5);
	float rimd = smoothstep(0.5, 0.36, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	ALBEDO = mix(back + 0.02 * g.g, vec3(1.0), flash);
	METALLIC = 0.0;
	SPECULAR = 0.75;
	ROUGHNESS = 0.07 + g.g * 0.10 + g.r * 0.35;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
	AO = mix(0.5, 1.0, COLOR.g);
	EMISSION = light * energy * face_b.y * (1.0 + power * 0.8) * (0.4 + 0.6 * rimd) + vec3(flash * 1.6);
	LITE(0.00)
}
