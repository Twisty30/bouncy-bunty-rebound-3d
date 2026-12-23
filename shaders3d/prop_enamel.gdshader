shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// Thick glossy enamel or candy: the heart, the spring cap, the power-up icons.
#include "prop_common.gdshaderinc"
uniform sampler2D orm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(0.9, 0.08, 0.08);
uniform vec3 rim : source_color = vec3(1.0, 0.35, 0.25);     // light bleeding through the edges
uniform float glow = 0.12;
uniform float wear = 0.0;
uniform float rough = 0.16;
uniform float gloss = 1.0;

void fragment() {
	vec3 orm = texture(orm_tex, UV * 1.4 + COLOR.r).rgb;
	vec3 n = normalize(NORMAL);
	float f = fresnel(VIEW, n, 2.2);
	vec3 c = color * mix(1.0, 0.62, f) * mix(0.45, 1.0, COLOR.g);
	float chip = smoothstep(0.62, 0.78, COLOR.b * 0.8 + (orm.b - 0.5) * 0.9) * wear;
	c = mix(c, vec3(0.55), chip);
	c = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	ALBEDO = c;
	METALLIC = chip * 0.9;
	ROUGHNESS = clamp(rough + (orm.g - 0.5) * 0.16 + chip * 0.2, 0.06, 1.0);
	SPECULAR = 0.35;
	CLEARCOAT = gloss * 0.7;
	CLEARCOAT_ROUGHNESS = 0.22;
	AO = mix(0.4, 1.0, COLOR.g);
	vec3 st = studio(mirror_ray(VIEW, n, INV_VIEW_MATRIX), 0.45);
	// one crisp window-shaped highlight, whatever the sky looks like
	vec3 ray = mirror_ray(VIEW, n, INV_VIEW_MATRIX);
	float win = smoothstep(0.945, 0.965, dot(ray, normalize(vec3(-0.45, 0.62, 0.64)))) * gloss;
	EMISSION = vec3(win * (0.35 + studio_gain * 1.3)) + rim * prop_tint.rgb * (f * 0.75 + 0.25) * glow * 2.0 + st * (0.045 + 0.35 * fresnel(VIEW, n, 5.0)) * studio_gain * 1.6 * gloss + vec3(prop_flash * 0.8);
	LITE(0.00)
}
