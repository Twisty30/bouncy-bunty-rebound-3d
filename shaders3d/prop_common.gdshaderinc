// Shared by the prop shaders.
// Vertex colour: r = random per piece, g = ambient occlusion, b = edge wear, a = tone.
// Per object: prop_tint multiplies the colour (its alpha is unused), prop_flash mixes to white.
#include "res://shaders3d/per_object.gdshaderinc"
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform vec4 prop_tint : source_color = vec4(1.0);
#else
instance uniform vec4 prop_tint : source_color, instance_index(0) = vec4(1.0);
#endif
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform float prop_flash = 0.0;
#else
instance uniform float prop_flash : instance_index(1) = 0.0;
#endif
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform float prop_state = 1.0;   // on / off, stretch, fade: see each shader
#else
instance uniform float prop_state : instance_index(2) = 1.0;   // on / off, stretch, fade: see each shader
#endif

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
global uniform float lite_gain;
#define studio_gain lite_gain
#else
uniform float studio_gain = 0.35;   // strength of the made-up studio reflections, see Props.set_light()
#endif

// A soft photo studio seen in a mirror: bright sky, dark horizon, warm floor, a key light and a
// strip light. Metals look like metal even under a flat sky. r = reflected ray (world), blur 0..1.
vec3 studio(vec3 r, float blur) {
	float b = 0.04 + blur * 0.5;
	float sky = smoothstep(-0.02 - b, 0.55 + b, r.y);
	float horizon = smoothstep(0.16 + b, 0.0, abs(r.y + 0.06));
	float ground = smoothstep(0.05, -0.75, r.y);
	float key = smoothstep(0.90 - b * 0.9, 0.97 + b * 0.1, dot(r, normalize(vec3(-0.5, 0.72, 0.48))));
	float strip = smoothstep(0.22 + b, 0.05, abs(r.x - 0.72)) * smoothstep(-0.5, 0.1, r.y) * smoothstep(-0.2, 0.3, r.z);
	vec3 c = vec3(0.62, 0.72, 0.86) * sky * 0.75 + vec3(0.42, 0.30, 0.20) * ground * 0.6;
	c += vec3(1.0, 0.95, 0.86) * (key * 2.6 * (1.0 - blur * 0.6) + strip * 0.8 * (1.0 - blur * 0.5));
	return c * (1.0 - horizon * 0.75);
}

vec3 mirror_ray(vec3 view, vec3 normal, mat4 inv_view) {
	return normalize((inv_view * vec4(reflect(-view, normal), 0.0)).xyz);
}

float fresnel(vec3 view, vec3 normal, float power) {
	return pow(clamp(1.0 - dot(view, normal), 0.0, 1.0), power);
}
