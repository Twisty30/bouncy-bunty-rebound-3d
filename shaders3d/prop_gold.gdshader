shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// Gold for coins, stars and trim: warm highlights over deep amber, fine scratches, and a glint
// that sweeps across now and then so pickups catch the eye.
#include "prop_common.gdshaderinc"
uniform sampler2D nor_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 bright : source_color = vec3(1.0, 0.70, 0.17);
uniform vec3 deep : source_color = vec3(0.86, 0.34, 0.02);
uniform float rough = 0.24;
uniform float glint = 1.0;        // the sweeping shine
uniform float glow = 0.0;         // light of its own
uniform float metal = 1.0;
varying vec3 opos;
varying float phase;

void vertex() {
	opos = VERTEX;
	vec3 w = MODEL_MATRIX[3].xyz;
	phase = w.x * 0.11 + w.y * 0.07;      // neighbours sparkle one after the other
}

void fragment() {
	vec2 uv = UV * 1.6;
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 c = mix(deep, bright, smoothstep(0.05, 0.85, facing * 0.75 + COLOR.b * 0.35));
	float dirt = smoothstep(0.75, 0.15, COLOR.g);
	c = mix(c, c * vec3(0.55, 0.36, 0.22), dirt);
	c = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	float r = clamp(rough + (orm.g - 0.5) * 0.14 + dirt * 0.25, 0.08, 1.0);
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = r;
	SPECULAR = 0.6;
	NORMAL_MAP = texture(nor_tex, uv).rgb;
	NORMAL_MAP_DEPTH = 0.16;
	float ao = mix(0.45, 1.0, COLOR.g);
	AO = ao; AO_LIGHT_AFFECT = 0.35;
	vec3 ray = mirror_ray(VIEW, n, INV_VIEW_MATRIX);
	vec3 st = studio(ray, r * 0.8);
	float lum = dot(st, vec3(0.3, 0.55, 0.15));
	vec3 warm = c * (0.25 + 1.5 * lum) + vec3(1.0, 0.93, 0.75) * smoothstep(0.9, 2.2, lum) * 0.8;
	// the glint: a slanted band that runs over the object every few seconds
	float t = fract(TIME * 0.33 + phase) * 7.0 - 1.2;
	float band = smoothstep(0.13, 0.0, abs(opos.x + opos.y * 0.55 - t)) * glint;
	EMISSION = warm * studio_gain * ao * 1.5 + (vec3(1.0, 0.85, 0.5) * band * (0.25 + studio_gain) + c * glow) + vec3(prop_flash * 0.8);
	LITE_BUMP
	LITE(0.00)
}
