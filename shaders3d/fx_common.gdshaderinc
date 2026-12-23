// Shared by every 3D effect shader. All effects run on their own clock, handed in per object, so
// hit-stop, speed changes and pausing just work and nothing depends on the frame rate.

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 clock = vec4(0.0, 1.0, 1.0, 0.0);   // age, life, gain (0..1, loops), seed
PER_OBJECT vec4 tint = vec4(1.0);                   // colour (may exceed 1), opacity

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

vec2 hash21(float p) {
	vec3 q = fract(vec3(p) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

vec3 hash31(float p) {
	vec3 q = fract(vec3(p) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

float ease_out(float x, float power) {
	return 1.0 - pow(1.0 - clamp(x, 0.0, 1.0), power);
}

// Pops past the target and settles.
float ease_back(float x) {
	x = clamp(x, 0.0, 1.0) - 1.0;
	return 1.0 + 2.9 * x * x * x + 1.9 * x * x;
}

// 0 -> 1 over the first `a` of life, 1 -> 0 over the last `b`.
float window(float k, float a, float b) {
	return smoothstep(0.0, max(a, 0.0001), k) * (1.0 - smoothstep(1.0 - max(b, 0.0001), 1.0, k));
}

// How far behind this pixel the solid world is (view units). Used for soft edges and ground hugging.
float gap_behind(sampler2D depth, vec2 uv, mat4 inv_projection, float view_z) {
	float d = textureLod(depth, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;       // OpenGL counts depth from -1 to 1
#endif
	vec4 p = inv_projection * vec4(uv * 2.0 - 1.0, d, 1.0);
	return view_z - p.z / p.w;
}

// A hotter version of a colour: the weaker channels catch up, so orange turns yellow and violet turns
// pink instead of everything just fading to white.
vec3 hotter(vec3 c, float how) {
	float top = max(max(c.r, c.g), max(c.b, 0.0001));
	return pow(clamp(c / top, 0.0, 1.0), vec3(how)) * top;
}

// Fire colour: t 0..1 from dim to white-hot, for any flame colour.
vec3 fire_ramp(vec3 hot, float t) {
	vec3 c = mix(hot * hot * 0.45, hot * 1.05, smoothstep(0.05, 0.40, t));
	c = mix(c, hotter(hot, 0.60) * 1.25, smoothstep(0.42, 0.80, t));
	return mix(c, hotter(hot, 0.34) * 1.55, smoothstep(0.84, 1.0, t)) * smoothstep(0.0, 0.18, t);
}
