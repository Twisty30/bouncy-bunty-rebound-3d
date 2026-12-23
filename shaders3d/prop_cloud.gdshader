shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// Solid storm clouds: no hard shadow side, a lit silver rim and a slow breathing motion.
#include "prop_common.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 light_col : source_color = vec3(0.83, 0.86, 0.92);
uniform vec3 shade_col : source_color = vec3(0.40, 0.50, 0.72);
varying vec3 opos;
varying vec3 onor;

void vertex() {
	opos = VERTEX; onor = NORMAL;
	float t = TIME * 0.7;
	float k = smoothstep(-0.02, -0.25, VERTEX.y);       // the walkable top keeps still
	VERTEX += NORMAL * k * 0.018 * (sin(VERTEX.x * 4.0 + t) + sin(VERTEX.z * 5.0 - t * 1.3) + sin(VERTEX.y * 6.0 + t * 0.7));
}

// height of the fluff around a point, from the three sides it can be seen from
float fluff(vec3 p, vec3 w) {
	return dot(w, vec3(texture(noise_tex, p.zy).r, texture(noise_tex, p.xz).r, texture(noise_tex, p.xy).r));
}

void fragment() {
	vec3 w = pow(abs(onor), vec3(3.0)); w /= w.x + w.y + w.z;
	vec3 p = opos * 0.55;
	float n1 = fluff(p, w);
	// small billows: bend the normal down the slopes of the noise
	vec3 q = opos * 0.42 + 0.37;
	float b0 = fluff(q, w);
	const float e = 0.03;
	vec3 slope = vec3(fluff(q + vec3(e, 0.0, 0.0), w), fluff(q + vec3(0.0, e, 0.0), w), fluff(q + vec3(0.0, 0.0, e), w)) - b0;
	vec3 bent = normalize(onor - slope * 1.5);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	p *= 3.1;
	float n2 = dot(w, vec3(texture(noise_tex, p.zy).b, texture(noise_tex, p.xz).b, texture(noise_tex, p.xy).b));
	float puff = n1 * 0.6 + n2 * 0.4;
	float h = smoothstep(-0.75, 0.0, opos.y);
	float k = clamp(h * 0.80 + (puff - 0.5) * 0.55 + (b0 - 0.5) * 0.7 + (COLOR.g - 0.72) * 1.1, 0.0, 1.0);
	vec3 c = mix(shade_col, light_col, k);
	ALBEDO = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	AO = mix(0.55, 1.0, COLOR.g);
	float f = fresnel(VIEW, normalize(NORMAL), 2.5);
	EMISSION = (c * 0.10 + light_col * f * 0.18) * studio_gain * 2.0 * prop_tint.rgb + vec3(prop_flash * 0.5);
	LITE(0.50)
}

// wrapped light: it creeps around the puffs instead of stopping at the edge
void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = clamp((nl + 0.55) / 1.55, 0.0, 1.0);
	float through = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0) * 0.35;
	DIFFUSE_LIGHT += (wrap * wrap * mix(0.45, 1.0, ATTENUATION) + through * ATTENUATION) * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
}
