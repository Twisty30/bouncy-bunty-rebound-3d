shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, depth_draw_always, cull_back;
#else
render_mode blend_mix, depth_draw_always, cull_back;
#endif
#include "lite.gdshaderinc"
// The fading platforms: a slab of cold light. prop_state = fade, 1 solid .. 0 gone. On the way it
// is eaten away by noise with a burning edge and leaves only a faint outline.
#include "prop_common.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.02, 0.08, 0.50);
uniform vec3 color : source_color = vec3(0.07, 0.38, 1.0);
uniform vec3 hot : source_color = vec3(0.40, 0.88, 1.0);
varying vec3 opos;
varying vec3 onor;
varying vec3 ocam;

void vertex() {
	opos = VERTEX;
	onor = NORMAL;
	ocam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float tri(vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z;
	return dot(w, vec3(texture(noise_tex, p.zy * s).r, texture(noise_tex, p.xz * s).r, texture(noise_tex, p.xy * s).r));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float f = fresnel(VIEW, n, 2.0);
	// veins at two depths under the surface
	vec3 vdir = normalize(ocam - opos);
	vec3 in1 = opos - vdir * 0.10;
	vec3 in2 = opos - vdir * 0.26;
	float a1 = tri(in1 + vec3(TIME * 0.05, 0.0, TIME * 0.03), onor, 0.55);
	float a2 = tri(in2 - vec3(TIME * 0.04, 0.0, 0.0), onor, 0.32);
	float vein = smoothstep(0.035, 0.0, abs(a1 - 0.5)) + 0.5 * smoothstep(0.05, 0.0, abs(a2 - 0.48));
	float facet = fract(sin(dot(floor(onor * 17.0), vec3(3.1, 7.7, 5.3))) * 437.5);
	vec3 c = mix(deep, color, 0.25 + 0.45 * a2 + 0.35 * facet);
	c = mix(c, hot, clamp(vein * 0.45 + smoothstep(0.55, 1.0, COLOR.b) * 0.65, 0.0, 1.0));
	float fade = clamp(prop_state, 0.0, 1.0);
	float h = tri(opos, onor, 0.85) * 0.8 + 0.1;
	float cut = 1.02 - fade * 1.04;
	float solid = smoothstep(cut - 0.01, cut + 0.03, h);
	float burn = smoothstep(cut + 0.14, cut, h) * step(0.002, 1.0 - fade) * smoothstep(1.0, 0.93, fade);
	float ghost = (0.05 + 0.45 * pow(f, 1.2) + 0.40 * smoothstep(0.5, 1.0, COLOR.b)) * smoothstep(0.0, 0.10, fade);
	c = c * prop_tint.rgb;
	ALBEDO = c * 0.55 * solid;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7 * solid;
	vec3 st = studio(mirror_ray(VIEW, n, INV_VIEW_MATRIX), 0.05);
	EMISSION = (c * (0.42 + 0.8 * f + vein * 0.55) + st * (0.10 + 0.5 * f) * studio_gain) * solid + mix(color, hot, 0.5) * ghost * (1.0 - solid) + hot * burn * solid * 2.2 + vec3(prop_flash);
	ALPHA = clamp(mix(ghost, 0.80 + 0.20 * f, solid), 0.0, 1.0);
	LITE(0.00)
}
