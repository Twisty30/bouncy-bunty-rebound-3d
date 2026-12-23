shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// Sawn wood. Tone (vertex alpha) goes from the dark frame wood to the pale board wood.
// UV2.x = 1 marks end grain, which gets growth rings instead of fibres.
#include "prop_common.gdshaderinc"
uniform sampler2D col_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 dark_wood : source_color = vec3(0.56, 0.36, 0.28);
uniform vec3 mid_wood : source_color = vec3(0.92, 0.68, 0.52);
uniform vec3 pale_wood : source_color = vec3(1.0, 0.92, 0.76);

void fragment() {
	vec2 uv = UV;
	float end = step(0.5, UV2.x);
	if (end > 0.5) {
		vec2 p = UV + vec2(0.13 + 0.10 * COLOR.r, 0.16);
		uv = vec2(atan(p.y, p.x) * 0.12 + COLOR.r * 3.0, length(p) * 1.5 + COLOR.r * 5.0);
	}
	vec3 c = texture(col_tex, uv).rgb;
	vec3 orm = texture(orm_tex, uv).rgb;
	float tone = COLOR.a;
	vec3 wood = tone < 0.5 ? mix(dark_wood, mid_wood, tone * 2.0) : mix(mid_wood, pale_wood, tone * 2.0 - 1.0);
	// every board a little redder, greyer, lighter or darker than the next
	float r2 = fract(COLOR.r * 7.31);
	wood *= mix(0.84, 1.14, COLOR.r) * mix(vec3(1.04, 0.97, 0.92), vec3(0.96, 1.0, 1.04), r2);
	c = mix(c, c * c * 1.25, 0.45) * wood;          // deeper grain contrast
	c *= mix(1.0, 0.66, end);
	// worn edges show raw wood, corners collect dirt
	float wear = smoothstep(0.35, 0.95, COLOR.b * (0.55 + 0.9 * orm.b));
	c = mix(c, vec3(0.80, 0.58, 0.38) * (0.55 + 0.6 * orm.b), wear * 0.55 * (1.0 - 0.5 * end));
	float ao = COLOR.g;
	c *= mix(vec3(0.34, 0.24, 0.20), vec3(1.0), smoothstep(0.15, 0.85, ao));
	c = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	ALBEDO = c;
	NORMAL_MAP = texture(nor_tex, uv).rgb;
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = clamp(orm.g - wear * 0.12, 0.3, 1.0);
	SPECULAR = 0.4;
	AO = min(orm.r, mix(0.4, 1.0, ao));
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = vec3(prop_flash * 0.8);
	LITE_BUMP
	LITE(0.00)
}
