// The bear's glossy button eyes: painted catch-lights that slide a little with his gaze, a
// warm glow in the lower half, and lids done by squashing the ball into a curved line
// (happy = 1 closes them as ^ ^, -1 as u u).
shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"

uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float happy : hint_range(-1.0, 1.0) = 0.0;
uniform vec2 gaze = vec2(0.0);
uniform vec3 iris : source_color = vec3(0.42, 0.17, 0.06);
uniform vec3 glow_color : source_color = vec3(0.7, 0.3, 1.0);
uniform float glow = 0.0;               // crystal-powered: the whole eye burns
uniform float flash = 0.0;

const vec3 R = vec3(0.063, 0.075, 0.040);   // the ball's half size, see make_bear.py
varying vec3 p;

void vertex() {
	p = VERTEX / R;
	float shut = smoothstep(0.0, 1.0, blink);
	VERTEX.y *= mix(1.0, 0.17, shut);
	VERTEX.y += (happy * (0.45 - p.x * p.x) * 0.034 - 0.004) * shut;
	VERTEX.x *= 1.0 + 0.10 * shut;
	VERTEX.z += 0.010 * shut;
}

float spot(vec2 at, vec2 c, vec2 r) {
	return smoothstep(1.15, 0.85, length((at - c) / r));
}

void fragment() {
	float open = 1.0 - smoothstep(0.35, 0.8, blink);
	vec2 q = p.xy;
	float low = smoothstep(0.15, -0.95, q.y + gaze.y * 0.2) * smoothstep(1.05, 0.55, length(q));
	vec3 c = vec3(0.006, 0.005, 0.006);
	c += iris * low * 0.55 * open;
	float big = spot(q, vec2(0.26, 0.40) + gaze * 0.16, vec2(0.27, 0.27));
	float small = spot(q, vec2(-0.30, -0.36) + gaze * 0.10, vec2(0.12, 0.12));
	ALBEDO = mix(c, vec3(1.0), max(big, small * 0.8) * open);
	EMISSION = vec3(0.85) * (big + small * 0.45) * open + iris * low * 0.10 * open;
	if (glow > 0.0) {
		float core = smoothstep(1.05, 0.2, length(q * vec2(1.0, 1.1)));
		float pulse = 0.85 + 0.15 * sin(TIME * 5.0);
		EMISSION = mix(EMISSION, (glow_color * (0.5 + 1.5 * core) + vec3(0.30) * core * core * core) * pulse, glow * (1.0 - 0.75 * blink));
	}
	ALBEDO = mix(ALBEDO, vec3(1.0), flash);
	EMISSION += vec3(1.0) * flash;
	ROUGHNESS = mix(0.09, 0.6, blink);
	SPECULAR = 0.5 * (1.0 - 0.8 * blink);
	LITE(0.00)
}
