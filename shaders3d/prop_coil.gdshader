shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// The coil of a spring: prop_metal, but prop_state stretches it. UV2.y is the height of the wire's
// centre line, so only the line moves and the wire stays round. Coil from y = 0.10 up.
#include "prop_common.gdshaderinc"
uniform sampler2D nor_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(0.6);       // the metal, or its paint
uniform vec3 bare : source_color = vec3(0.62, 0.62, 0.64);   // what shows where the paint is gone
uniform float metal = 1.0;       // of the colour layer (paint: about 0.1)
uniform float rough = 0.35;
uniform float wear = 0.6;        // how much is rubbed off
uniform float grime = 0.5;
uniform float tex_scale = 1.3;
uniform float stripes = 0.0;     // 1 = black warning stripes
uniform float shine = 1.0;
varying vec3 opos;

void vertex() {
	opos = VERTEX;
	VERTEX.y += (UV2.y - 0.10) * (prop_state - 1.0);
}

void fragment() {
	vec2 uv = UV * tex_scale + COLOR.r * vec2(3.7, 5.1);
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 fine = texture(orm_tex, uv * 2.7 + 0.31).rgb;
	vec3 c = color * mix(0.90, 1.08, COLOR.r);
	if (stripes > 0.5) {
		float s = (UV.x + UV.y) * 4.6;
		float w = fwidth(s);
		float k = smoothstep(-w, w, abs(fract(s) - 0.5) - 0.25);
		c = mix(c, vec3(0.035, 0.033, 0.035), k);
	}
	float edge = COLOR.b;
	float chip = smoothstep(0.62, 0.80, edge * 0.75 + (fine.b - 0.5) * 0.9 + orm.r * 0.35 + (wear - 0.5) * 0.7);
	chip = max(chip, smoothstep(0.86, 0.95, fine.b * 0.6 + orm.b * 0.5) * wear * step(metal, 0.5));
	float m = mix(metal, 1.0, chip);
	c = mix(c, bare, chip);
	float dirt = clamp((1.0 - COLOR.g) * 1.5 + (orm.b - 0.62) * 1.2, 0.0, 1.0) * grime;
	c *= mix(vec3(1.0), vec3(0.24, 0.18, 0.15), dirt);
	float r = clamp(rough + (orm.g - 0.5) * 0.40 + dirt * 0.35 + chip * (0.32 - rough) * 0.7, 0.08, 1.0);
	c = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	ALBEDO = c;
	METALLIC = m * (1.0 - dirt * 0.6);
	ROUGHNESS = r;
	SPECULAR = 0.55;
	NORMAL_MAP = texture(nor_tex, uv).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	float ao = mix(0.35, 1.0, COLOR.g);
	AO = ao; AO_LIGHT_AFFECT = 0.4;
	vec3 st = studio(mirror_ray(VIEW, NORMAL, INV_VIEW_MATRIX), r);
	vec3 f0 = mix(vec3(0.05 + 0.4 * fresnel(VIEW, NORMAL, 4.0)), c, METALLIC);
	EMISSION = st * f0 * studio_gain * shine * ao + vec3(prop_flash * 0.8);
	LITE_BUMP
	LITE(0.00)
}
