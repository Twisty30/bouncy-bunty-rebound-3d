shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled;
// The surface of the goal portal: a spiral of light that sinks into the distance. Four layers sit
// at different depths and slide against each other when the camera moves. uv = -1..1.
#include "prop_common.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 dark : source_color = vec3(0.05, 0.01, 0.20);
uniform vec3 mid : source_color = vec3(0.42, 0.10, 0.95);
uniform vec3 light : source_color = vec3(0.30, 0.66, 1.0);
uniform float power = 1.0;

float spiral(vec2 p, float arms, float twist, float speed, float seed) {
	float r = length(p) + 1e-4;
	float a = atan(p.y, p.x) / 6.2831;
	float s = a * arms + log(r) * twist - TIME * speed;
	float n = textureLod(noise_tex, vec2(a + log(r) * 0.32 - TIME * speed * 0.16 + seed, log(r) * 0.42 + TIME * 0.12), 0.0).r;
	float v = 0.5 + 0.5 * sin(6.2831 * (s + n * 0.75));
	return pow(v, 2.6) * (0.45 + 0.9 * n);
}

void fragment() {
	vec2 uv = UV;                 // the mesh stores -1..1
	uv.y = 1.0 - uv.y;
	vec3 v = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), abs(dot(VIEW, NORMAL)) + 0.35));
	vec2 shift = -vec2(v.x, v.y) / v.z;
	float r = length(uv);
	vec3 c = dark * (1.1 - r * 0.4);
	for (int i = 3; i >= 0; i--) {
		float depth = float(i) * 0.22;
		vec2 p = (uv + shift * depth * (1.0 - r * 0.45)) * (1.0 + depth * 0.7);
		float s = spiral(p, 3.0 + float(i % 2), 0.95 + 0.12 * float(i), 0.34 + 0.09 * float(i), float(i) * 0.37);
		vec3 tone = mix(mid, light, clamp(s * 1.1 - 0.42 + (1.0 - depth) * 0.22, 0.0, 1.0));
		c = mix(c, tone * (1.35 - depth * 0.9), s * (0.92 - depth * 0.75));
	}
	// a bright far end, small stars falling in, and a burning rim
	c += mix(light, vec3(1.0), 0.6) * exp(-r * r * 42.0) * (1.0 + 0.25 * sin(TIME * 3.0));
	c += mid * exp(-r * r * 6.0) * 0.5;
	float a = atan(uv.y, uv.x) / 6.2831;
	vec2 g = vec2((a + log(r + 0.001) * 0.16) * 34.0, log(r + 0.001) * 5.0 + TIME * 1.5);
	vec2 id = floor(g);
	float rnd = fract(sin(dot(vec2(mod(id.x, 34.0), id.y), vec2(12.98, 78.23))) * 43758.5);
	float star = smoothstep(0.22, 0.0, length((fract(g) - 0.5) * vec2(1.0, 0.8))) * step(0.90, rnd);
	c += vec3(0.8, 0.95, 1.0) * star * 2.2 * smoothstep(0.06, 0.3, r);
	float lick = texture(noise_tex, vec2(a * 2.0 + TIME * 0.05, r * 0.6 - TIME * 0.28)).r;
	float edge = smoothstep(0.80, 1.02, r + (lick - 0.5) * 0.16);
	c += mix(light, vec3(0.9, 0.97, 1.0), edge) * edge * edge * 1.5;
	ALBEDO = c * power * prop_tint.rgb;
	ALPHA = clamp(prop_state, 0.0, 1.0);
}
