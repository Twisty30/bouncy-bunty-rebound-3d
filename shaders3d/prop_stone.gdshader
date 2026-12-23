shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// Cracked stone. Tone picks between two colours; edges are chipped pale, gaps are dark.
#include "prop_common.gdshaderinc"
uniform sampler2D col_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 low : source_color = vec3(0.85, 0.62, 0.48);
uniform vec3 high : source_color = vec3(1.0, 0.92, 0.80);
uniform vec3 edge_color : source_color = vec3(1.0, 0.86, 0.66);
uniform float grey = 0.0;           // takes the sandy colour out of the texture
uniform float tex_scale = 1.0;
uniform float edge_amount = 0.6;

void fragment() {
	vec2 uv = UV * tex_scale;
	vec3 c = texture(col_tex, uv).rgb;
	vec3 orm = texture(orm_tex, uv).rgb;
	c = mix(c, vec3(dot(c, vec3(0.35, 0.5, 0.15))) * 1.15, grey);
	c *= mix(low, high, COLOR.a) * mix(0.86, 1.10, COLOR.r);
	float e = smoothstep(0.3, 0.9, COLOR.b * (0.5 + orm.b));
	c = mix(c, edge_color * (0.45 + 0.7 * orm.b), e * edge_amount);
	c *= mix(vec3(0.30, 0.22, 0.20), vec3(1.0), smoothstep(0.1, 0.85, COLOR.g));
	c = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	ALBEDO = c;
	ROUGHNESS = orm.g;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(nor_tex, uv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	AO = min(orm.r, mix(0.35, 1.0, COLOR.g));
	AO_LIGHT_AFFECT = 0.5;
	EMISSION = vec3(prop_flash * 0.8);
	LITE_BUMP
	LITE(0.00)
}
