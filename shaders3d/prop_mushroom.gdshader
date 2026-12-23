shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// Toadstool skin: waxy and glossy, lit softly from inside. kind 0 = red cap, 1 = white spots,
// 2 = gills, 3 = stem. The jelly wobble of the cap is done here: `prop_state` is its strength and
// `hit` where it was hit (x along the cap) and how long ago.
#include "prop_common.gdshaderinc"
#include "res://shaders3d/per_object.gdshaderinc"
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform vec2 hit = vec2(0.0, 9.0);
#else
instance uniform vec2 hit : instance_index(3) = vec2(0.0, 9.0);
#endif
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D orm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(0.80, 0.045, 0.03);
uniform vec3 color2 : source_color = vec3(1.0, 0.30, 0.06);
uniform vec3 glow_color : source_color = vec3(1.0, 0.25, 0.08);
uniform float gloss = 1.0;
uniform float glow = 0.05;
uniform int kind = 0;
varying vec3 opos;

void vertex() {
	opos = VERTEX;
	if (kind < 3 && hit.y < 1.5) {
		// rings of jelly that run away from the spot that was hit
		float d = length(vec2(VERTEX.x - hit.x, VERTEX.z * 0.8));
		float wave = sin(d * 7.0 - hit.y * 26.0) * exp(-hit.y * 4.5) * smoothstep(hit.y * 9.0 + 0.3, hit.y * 9.0 - 0.3, d);
		VERTEX += NORMAL * wave * 0.075;
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float f = fresnel(VIEW, n, 2.5);
	vec3 nz = texture(noise_tex, opos.xz * 0.35 + opos.y * 0.21).rgb;
	vec3 fine = texture(noise_tex, UV * 2.3).rgb;
	vec3 c = color;
	float r = 0.5;
	if (kind == 0) {
		c = mix(color, color2, smoothstep(0.72, 1.0, COLOR.a) * 0.75 + (nz.r - 0.5) * 0.35);
		c *= 0.86 + 0.28 * fine.b;
		r = 0.20 + 0.14 * nz.b;
	} else if (kind == 1) {
		c = mix(color, color2, smoothstep(0.55, 0.25, nz.r) * 0.5 + (1.0 - fine.b) * 0.35);
		r = 0.62;
	} else if (kind == 2) {
		c = mix(color2, color, COLOR.a);
		c *= mix(0.55, 1.0, COLOR.g);
		r = 0.7;
	} else {
		float fib = texture(noise_tex, vec2(UV.x * 5.0, UV.y * 1.0)).b * 0.6 + texture(noise_tex, vec2(UV.x * 11.0, UV.y * 2.0)).b * 0.4;
		c = mix(color2, color, smoothstep(0.2, 0.75, fib)) * (0.88 + 0.2 * nz.r);
		r = 0.6;
	}
	c *= mix(vec3(0.42, 0.26, 0.24), vec3(1.0), smoothstep(0.1, 0.8, COLOR.g));
	c = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.35;
	CLEARCOAT = 0.6 * gloss;
	CLEARCOAT_ROUGHNESS = 0.12;
	BACKLIGHT = glow_color * 0.25;
	AO = mix(0.4, 1.0, COLOR.g);
	vec3 st = studio(mirror_ray(VIEW, n, INV_VIEW_MATRIX), 0.25);
	EMISSION = glow_color * c * (0.7 + 0.9 * f) * mix(0.4, 1.0, COLOR.g) * glow * prop_tint.rgb + st * (0.03 + 0.35 * fresnel(VIEW, n, 4.0)) * gloss * studio_gain * 1.3 + vec3(prop_flash * 0.8);
	LITE(0.00)
}
