// Real shell fur. The skin mesh is drawn many times as one MultiMesh (a single draw call),
// each copy a little further out; fur_strands.png says where a hair still stands at that
// height, so the see-through copies stack up into thousands of soft little hairs. They are
// drawn from the skin outward and write depth, so they blend correctly without any sorting.
// The solid skin itself is a normal mesh with fur_skin.gdshader.
//
// Vertex colour: rgb = fur colour as it should look (sRGB), a = length (0.6 is normal).
shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, depth_draw_always, cull_back;
#else
render_mode blend_mix, depth_draw_always, cull_back;
#endif
#include "lite.gdshaderinc"
#include "fur_common.gdshaderinc"

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tufts : filter_linear_mipmap, repeat_enable;
uniform float density = 2.4;            // map repeats per unit: how fine the hairs are
uniform float fur_length = 0.080;       // units, at vertex alpha 1
uniform float clump = 0.42;             // hairs lean together into tufts
uniform float comb = 0.55;              // lying flat, away from groom_from
uniform float droop = 0.35;             // gravity
uniform vec3 sway = vec3(0.0);          // world space push, from code (velocity, wind)
uniform float shine = 0.0;              // golden: metallic hairs and a sweeping glint
uniform vec3 rim_color : source_color = vec3(1.0, 0.86, 0.68);
uniform float rim_power = 0.6;
uniform vec3 glow_color : source_color = vec3(0.0);   // crystal-powered fur: glowing hair tips
uniform float glow = 0.0;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT float layers = 24.0;
PER_OBJECT float long_hair = 1.0;
PER_OBJECT vec3 groom_from = vec3(0.0, 1.0, 0.0);   // in the part's own space
PER_OBJECT vec4 press = vec4(0.0);                  // a hat sits here: xyz, radius

varying float height;
varying vec3 fur;
varying float wy;
varying float obj_x;
varying float fluff;
varying vec3 hair_dir;
varying float occl;

void vertex() {
	height = (float(INSTANCE_ID) + 1.0) / layers;
	fluff = COLOR.a * long_hair;
	if (press.w > 0.0) {
		fluff *= mix(0.12, 1.0, smoothstep(press.w * 0.8, press.w * 1.15, distance(VERTEX, press.xyz)));
	}
	vec3 away = VERTEX - groom_from;
	vec3 push = normalize(away + vec3(0.0, 0.0001, 0.0)) * comb;
	push += transpose(mat3(MODEL_MATRIX)) * (sway + vec3(0.0, -droop, 0.0));
	push -= NORMAL * dot(push, NORMAL);
	push *= min(1.0, 1.15 / (length(push) + 0.0001));
	hair_dir = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * (NORMAL + push * height * 1.5));
	VERTEX += (NORMAL * height + push * height * height * 0.75) * fluff * fur_length;
	NORMAL = normalize(NORMAL + push * height * 0.18);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wy = at.y;
	obj_x = at.x;
	fur = fur_colour(COLOR.rgb, wy, TIME);
}

void fragment() {
	vec2 uv = UV * density;
	vec3 t = texture(tufts, uv).rgb;
	vec2 to_mid = (t.rg - 0.5) * 2.0;             // 1 = one tuft wide
	float k = clump * height * height;
	vec2 at = uv - to_mid / 11.0 * k / (1.0 - k);
	vec3 s = texture(strands, at).rgb;
	// where the fur is short (face, paws) the hairs are finer too
	float fine = smoothstep(0.42, 0.24, fluff);
	if (fine > 0.0) {
		s = mix(s, texture(strands, at * 2.0).rgb, fine);
	}
	float edge = clamp(length(to_mid) * 1.6, 0.0, 1.0);
	float hair = s.r * mix(0.74, 1.12, t.b) * (1.0 - 0.38 * edge * edge * height);
	float a = clamp((hair - height) * 3.2 + 0.5, 0.0, 1.0);
	if (a < 0.06) {
		discard;
	}
	ALPHA = a;

	// each tuft is a little round tuffet, so the light rolls over it
	vec3 bend = (TANGENT * to_mid.x - BINORMAL * to_mid.y) * 0.55 * height * (1.0 - 0.6 * fine);
	NORMAL = normalize(NORMAL - bend);

	occl = mix(0.34, 1.0, smoothstep(0.0, 0.85, height + 0.08)) * mix(1.0, 0.80, edge * (1.0 - height));
	vec3 c = max(fur, vec3(0.0)) * mix(0.78, 1.18, s.g) * mix(0.90, 1.10, s.b) * mix(0.92, 1.08, t.b);
	c = mix(c * c * 1.1, c, clamp(occl * 0.75 + 0.35, 0.0, 1.0));     // roots are deeper in colour, not just darker

	if (shine > 0.0) {      // spun gold: deeper and more orange down between the hairs
		c *= mix(vec3(0.82, 0.48, 0.12), vec3(1.10, 0.94, 0.48), height);
	}
	ALBEDO = c * mix(0.75, 1.0, occl);
	AO = occl;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 lit = vec3(0.0);
	if (shine > 0.0) {
		METALLIC = clamp(shine * 1.7 * height, 0.0, 1.0);
		ROUGHNESS = 0.34;
		float band = smoothstep(0.90, 1.0, sin((obj_x * 0.7 + wy) * 5.0 - TIME * 2.6));
		lit += c * (band * 2.4 + 0.22) * shine * occl;
	}
	if (glow > 0.0) {
		float pulse = 0.75 + 0.25 * sin(TIME * 3.0 + wy * 7.0);
		lit += glow_color * glow * pulse * (fres * 1.3 + 0.45 * height * height * step(0.72, s.g));
	}
	if (star > 0.0) {
		vec3 rb = to_linear(hsv2rgb(vec3(fract(TIME * 1.2 - wy * 0.9 + s.g * 0.08), 0.75, 1.0)));
		ALBEDO = mix(ALBEDO, rb * occl, 0.45 * star);
		float spark = step(0.965, fract(s.g * 7.0 + TIME * 0.9)) * height;
		lit += rb * star * (0.35 * occl + 1.0 * fres) + vec3(2.0) * spark * star;
	}
	ALBEDO = mix(ALBEDO, vec3(1.0), flash);
	EMISSION = lit + vec3(1.1) * flash;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// the soft light in the hair tips that light() makes on the desktop
	vec3 tips = mix(vec3(1.0), sqrt(max(fur, vec3(0.0)) + 0.02), 0.75) * rim_color * occl;
	ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.45, 0.45, 0.1))) * vec3(1.15, 1.0, 0.8), 0.30) * vec3(1.10, 1.42, 1.40);
	EMISSION += tips * (lite_sun * 0.055 + lite_ambient * 0.3) * (0.45 + 1.6 * fres);
#endif
	LITE(0.40)
}

void light() {
	// soft wrapped light through the fluff, a silky glint along the hairs, and a rim
	float nl = dot(NORMAL, LIGHT);
	float d = clamp((nl + 0.45) / 1.45, 0.0, 1.0);
	d = d * d * 0.55 + clamp(nl, 0.0, 1.0) * 0.45 + 0.10 * d;
	vec3 lit = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += lit * d * occl;
	float th = dot(normalize(hair_dir), normalize(LIGHT + VIEW));
	float sheen = pow(sqrt(clamp(1.0 - th * th, 0.0, 1.0)), 26.0) * clamp(nl + 0.25, 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float back = clamp(dot(-VIEW, LIGHT) * 0.5 + 0.65, 0.0, 1.0);
	// (at a triangle's edge MSAA can push fur a little below zero)
	vec3 hair_tint = mix(vec3(1.0), sqrt(max(fur, vec3(0.0)) + 0.02), 0.75);
	SPECULAR_LIGHT += lit * occl * hair_tint * (sheen * mix(0.10, 2.2, METALLIC)
			+ fres * back * rim_power * rim_color * clamp(nl + 0.6, 0.0, 1.0));
}
