shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back;
#endif
#include "lite.gdshaderinc"
// Cut stones. The stone is a convex solid, so the shader knows all its facets as planes and
// really follows the view ray through it: bend on the way in, bounce around, leave with a splash
// of light in slightly different directions for red, green and blue. That gives true gem sparkle.
// Used for the red gems and, with a glowing heart and a rainbow film, for the crystal shards.
#include "prop_common.gdshaderinc"
const int MAX_PLANES = 44;
uniform vec4 planes[MAX_PLANES];      // normal, distance: set by props.gd from the mesh
uniform int plane_count = 0;
uniform vec3 color : source_color = vec3(1.0, 0.10, 0.22);
uniform vec3 absorb = vec3(0.35, 6.0, 3.9);    // how fast each colour dies inside
uniform float ior = 1.75;
uniform float fire = 0.035;           // colour splitting
uniform float bright = 1.0;
uniform float film = 0.0;             // rainbow film on the surface
uniform vec3 heart_color : source_color = vec3(0.8, 0.5, 1.0);
uniform float heart_glow = 0.0;       // light in the middle of the stone
uniform float heart_size = 0.3;
varying vec3 lpos;
varying vec3 lcam;
varying flat vec3 lnor;
varying flat vec3 mx;      // the model matrix, also right inside a MultiMesh
varying flat vec3 my;
varying flat vec3 mz;

void vertex() {
	lpos = VERTEX;
	lnor = NORMAL;
	mx = normalize(MODEL_MATRIX[0].xyz);
	my = normalize(MODEL_MATRIX[1].xyz);
	mz = normalize(MODEL_MATRIX[2].xyz);
	lcam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// what a ray sees when it leaves the stone: sky, ground and a few hard bright lamps
vec3 surroundings(vec3 r) {
	vec3 c = mix(vec3(0.16, 0.13, 0.15), vec3(0.75, 0.85, 1.0), smoothstep(-0.35, 0.75, r.y));
	c += vec3(1.0, 0.96, 0.9) * 11.0 * smoothstep(0.93, 0.975, dot(r, vec3(-0.51, 0.71, 0.485)));
	c += vec3(1.0, 0.98, 0.95) * 6.0 * smoothstep(0.92, 0.96, dot(r, vec3(0.74, 0.40, 0.54)));
	c += vec3(1.0, 0.9, 0.95) * 3.0 * smoothstep(0.94, 0.97, dot(r, vec3(0.1, -0.35, 0.93)));
	c += vec3(0.8, 0.9, 1.0) * 2.5 * smoothstep(0.88, 0.95, dot(r, vec3(-0.2, 0.35, -0.915)));
	// pin-point lamps: the ones that make a turning stone twinkle
	vec3 a = vec3(max(dot(r, vec3(0.36, 0.80, 0.48)), 0.0), max(dot(r, vec3(-0.80, 0.10, 0.59)), 0.0), max(dot(r, vec3(0.60, -0.64, 0.48)), 0.0));
	vec3 b = vec3(max(dot(r, vec3(-0.36, -0.48, 0.80)), 0.0), max(dot(r, vec3(0.0, 0.96, -0.28)), 0.0), max(dot(r, vec3(0.96, 0.0, -0.28)), 0.0));
	c += vec3(26.0) * (dot(pow(a, vec3(420.0)), vec3(1.0)) + dot(pow(b, vec3(420.0)), vec3(1.0)));
	return c;
}

void fragment() {
	mat3 m = mat3(mx, my, mz);
	vec3 n = normalize(lnor);
	vec3 rd = normalize(lpos - lcam);
	vec3 d = refract(rd, n, 1.0 / ior);
	vec3 p = lpos;
	vec3 sum = vec3(0.0);
	float w = 1.0;
	float run = 0.0;
	float core = 0.0;
	for (int b = 0; b < 4; b++) {
		float t = 1e6;
		vec3 hn = vec3(0.0, 1.0, 0.0);
		for (int i = 0; i < plane_count; i++) {
			float dn = dot(planes[i].xyz, d);
			if (dn > 1e-4) {
				float ti = (planes[i].w - dot(planes[i].xyz, p)) / dn;
				if (ti < t) {
					t = ti;
					hn = planes[i].xyz;
				}
			}
		}
		t = max(t, 0.0);
		// how close this stretch passes to the glowing middle
		float tc = clamp(-dot(p, d), 0.0, t);
		vec3 q = (p + d * tc) * vec3(1.0, 0.5, 1.0);
		core += w * exp(-dot(q, q) / (heart_size * heart_size));
		p += d * t;
		run += t;
		vec3 o = refract(d, -hn, ior);
		vec3 tint = exp(-absorb * run);
		if (dot(o, o) > 0.01) {
			float c0 = clamp(dot(d, hn), 0.0, 1.0);
			float f = 0.06 + 0.94 * pow(1.0 - c0, 4.0);
			vec3 wo = normalize(m * o);
			vec3 side = normalize(m * hn) * fire;
			vec3 e = vec3(surroundings(normalize(wo + side)).r, surroundings(wo).g, surroundings(normalize(wo - side)).b);
			sum += w * (1.0 - f) * tint * e;
			w *= f;
		}
		d = reflect(d, hn);
	}
	sum += w * exp(-absorb * run) * surroundings(normalize(m * d));
	vec3 nv = normalize(NORMAL);
	float fr = fresnel(VIEW, nv, 3.0);
	vec3 c = sum * mix(vec3(1.0), color, 0.6) * bright;
	c += heart_color * core * heart_glow * (0.85 + 0.15 * sin(TIME * 2.2));
	// thin film: hue slides with the angle
	float ph = dot(VIEW, nv) * 2.4 + lpos.y * 0.7 + lpos.x * 0.9;
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (ph + vec3(0.0, 0.33, 0.67)));
	c = mix(c, c * (0.55 + 1.1 * rainbow) + rainbow * 0.10, film);
	c *= prop_tint.rgb;
	ALBEDO = color * 0.10;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ROUGHNESS = 0.05;
	EMISSION = c * (0.45 + studio_gain) * (1.0 - fr * 0.4) + studio(mirror_ray(VIEW, nv, INV_VIEW_MATRIX), 0.0) * (0.045 + 0.5 * fr) * studio_gain * 1.5 + vec3(prop_flash);
	LITE(0.00)
}
