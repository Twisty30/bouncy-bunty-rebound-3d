shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled;
#else
render_mode cull_disabled;
#endif
#include "lite.gdshaderinc"
// The flag: heavy woven cloth that ripples in the wind. UV.x = 0 at the pole.
#include "prop_common.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.95, 0.24, 0.12);
uniform vec3 color2 : source_color = vec3(1.0, 0.45, 0.16);
uniform float wind = 1.0;

vec3 ripple(vec3 p, float u, float t) {
	float k = u * (0.35 + 0.65 * u);
	p.z += (sin(p.x * 6.0 - t * 5.2 + p.y * 1.3) * 0.13 + sin(p.x * 11.0 - t * 7.7 - p.y * 3.0) * 0.035) * k * wind;
	p.y += (sin(p.x * 3.4 - t * 3.1) * 0.05 - 0.05 * u) * k;
	p.x -= 0.10 * k * (0.6 + 0.4 * sin(t * 2.3));
	return p;
}

void vertex() {
	float t = TIME + MODEL_MATRIX[3].x;
	vec3 p = ripple(VERTEX, UV.x, t);
	vec3 px = ripple(VERTEX + vec3(0.02, 0.0, 0.0), UV.x + 0.02, t);
	vec3 py = ripple(VERTEX + vec3(0.0, 0.02, 0.0), UV.x, t);
	VERTEX = p;
	NORMAL = normalize(cross(px - p, py - p));
}

float paw(vec2 p) {
	float d = length(p * vec2(0.85, 1.05) - vec2(0.0, -0.075)) - 0.115;
	for (int i = 0; i < 4; i++) {
		float a = (float(i) - 1.5);
		vec2 c = vec2(a * 0.105, 0.115 - abs(a) * abs(a) * 0.032);
		d = min(d, length((p - c) * vec2(1.25, 0.95)) - 0.046);
	}
	return d;
}

void fragment() {
	vec2 q = vec2((UV.x - 0.47) * 1.0, (0.5 - UV.y) * 0.62);
	float weave = sin(UV.x * 620.0) * sin(UV.y * 400.0);
	float soft = clamp(1.0 - fwidth(UV.x) * 260.0, 0.0, 1.0);
	float nz = texture(noise_tex, UV * vec2(1.3, 0.8)).r;
	vec3 c = mix(color, color2, smoothstep(0.2, 0.9, nz) * 0.25);
	float d = paw(q);
	float w = fwidth(d);
	c = mix(c, vec3(1.0, 0.93, 0.82), smoothstep(w, -w, d));
	float hem = min(min(UV.y, 1.0 - UV.y) * 0.62, min(UV.x, 1.0 - UV.x) * 1.0);
	c *= 1.0 - 0.28 * smoothstep(0.006, 0.0, abs(hem - 0.026));
	c *= 1.0 + 0.10 * weave * soft;
	ALBEDO = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.45;
	LITE(0.00)
}
