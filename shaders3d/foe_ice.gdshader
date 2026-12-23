shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#endif
#include "lite.gdshaderinc"
// Solid ice without real transparency (so nothing sorts wrongly): the view ray is bent into
// the block and picks up cracks at three depths plus a glowing core; edges and tops are frosted.

#include "res://shaders3d/foe_common.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.02, 0.16, 0.38);
uniform vec3 shallow : source_color = vec3(0.42, 0.80, 0.98);
uniform vec3 frost_color : source_color = vec3(0.90, 0.96, 1.0);
uniform vec3 core_color : source_color = vec3(0.25, 0.85, 1.0);
uniform vec3 core_hot : source_color = vec3(1.0, 0.20, 0.08);
uniform vec3 core_pos = vec3(0.0);
uniform float core_size = 0.5;
uniform float core_glow = 0.0;
uniform float tex_scale = 0.8;
uniform float frost = 0.5;
uniform float thick = 0.35;      // how far you can see in
uniform float bump = 0.5;
uniform float inner_light = 0.22;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float crack(vec3 p, vec3 w) {
	vec4 g = tri_grunge(p, w);
	return g.a * 0.9 + g.r * 0.35 + smoothstep(0.72, 1.0, g.g) * 0.25;
}

void fragment() {
	vec3 n = normalize(ln);
	vec3 w = tri_weights(n);
	vec4 g = tri_grunge(lp * tex_scale * 1.7, w);
	vec3 bn = tri_normal(lp * tex_scale, n, w, bump);
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * bn);
	mat3 to_model = inverse(mat3(MODEL_MATRIX));
	vec3 vw = normalize(to_model * mat3(INV_VIEW_MATRIX) * -VIEW);
	vec3 ray = refract(vw, bn, 1.0 / 1.31);

	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float inner = 0.0;
	vec3 c = mix(deep, shallow, 0.18 + 0.75 * f * f + 0.18 * (g.g - 0.5));
	for (int i = 1; i <= 3; i++) {
		float d = thick * float(i) * 0.33;
		inner += crack((lp + ray * d) * tex_scale * 0.55 + float(i) * 0.23, w) * (1.1 - float(i) * 0.27);
	}
	c = mix(c, frost_color, clamp(inner * 0.55, 0.0, 0.8));

	float up = clamp((mat3(MODEL_MATRIX) * n).y, 0.0, 1.0);
	float fr = clamp(COLOR.r * 0.9 + smoothstep(0.55, 0.95, up) * 0.8 + (1.0 - COLOR.g) * 0.35 + (g.b - 0.62) * 1.3, 0.0, 1.0);
	fr = smoothstep(0.35, 0.8, fr * (0.5 + frost));
	vec3 snow = frost_color * (0.85 + 0.2 * g.b);

	// closest pass of the bent ray to the core
	vec3 to = core_pos - lp;
	float along = max(dot(to, ray), 0.0);
	float miss = length(to - ray * along);
	float core = exp(-pow(miss / core_size, 2.0) * 2.2) * core_glow;
	vec3 cc = mix(core_color, core_hot, clamp(heat, 0.0, 1.0));
	c *= mix(vec3(1.0), vec3(0.45, 0.16, 0.22), heat * clamp(exp(-pow(miss / core_size, 2.0) * 1.1) * 1.2 * step(0.001, core_glow), 0.0, 1.0));
	float pulse = 0.85 + 0.15 * sin(TIME * (2.4 + heat * 6.0));

	ALBEDO = mix(mix(c, snow, fr), vec3(1.0), flash);
	ROUGHNESS = mix(0.10 + g.r * 0.3 + g.g * 0.10, 0.75, fr);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	CLEARCOAT = 0.7 * (1.0 - fr);
	CLEARCOAT_ROUGHNESS = 0.05;
	BACKLIGHT = shallow * 0.35;
	AO = mix(0.4, 1.0, COLOR.g);
	vec3 em = c * inner_light * (1.0 - fr) + shallow * f * f * f * 0.35 * (1.0 - fr * 0.6);
	em += cc * core * pulse * (1.0 + power * 1.4) * (1.0 - fr * 0.55) * (1.0 + inner * 0.9);
	em += hot(0.3) * heat * smoothstep(0.55, 0.95, 1.0 - COLOR.g) * 0.6;
	EMISSION = em + vec3(flash * 1.6);
	LITE(0.00)
}
