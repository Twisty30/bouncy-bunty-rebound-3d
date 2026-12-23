shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// Small lights: lamps, lever knobs, runes, coals, the clock face. prop_state mixes from color_off
// to color. mode 1 = coals (dark crust with glowing cracks), 2 = runes (a slow pulse).
#include "prop_common.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.2, 1.0, 0.35);
uniform vec3 color_off : source_color = vec3(1.0, 0.12, 0.08);
uniform float energy = 2.0;
uniform int mode = 0;
varying vec3 opos;
varying float phase;

void vertex() {
	opos = VERTEX;
	phase = MODEL_MATRIX[3].x * 0.7;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 c = mix(color_off, color, clamp(prop_state, 0.0, 1.0)) * prop_tint.rgb;
	ROUGHNESS = 0.12;
	if (mode == 1) {
		float k = texture(noise_tex, opos.xz * 1.9 + opos.y * 1.3).g * 0.7 + texture(noise_tex, opos.xy * 3.7).r * 0.5;
		float breathe = 0.75 + 0.25 * sin(TIME * 2.6 + opos.x * 19.0 + opos.z * 13.0) + 0.12 * sin(TIME * 7.1 + opos.z * 31.0);
		float hot = smoothstep(0.55, 0.15, k);
		ALBEDO = vec3(0.03, 0.022, 0.02);
		ROUGHNESS = 0.95;
		EMISSION = mix(c, vec3(1.0, 0.75, 0.25), hot * 0.5) * hot * energy * breathe;
	} else if (mode == 2) {
		float pulse = 0.62 + 0.38 * sin(TIME * 1.9 + opos.x * 2.2 - opos.y * 2.6 + phase);
		ALBEDO = c * 0.3;
		EMISSION = c * energy * pulse;
	} else {
		ALBEDO = c * 0.5;
		SPECULAR = 0.7;
		EMISSION = (mix(c * 0.55, mix(c, vec3(1.0), 0.22), pow(nv, 2.5))) * energy;
	}
	EMISSION += vec3(prop_flash);
	LITE(0.00)
}
