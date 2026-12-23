// Shared by all the baddie shaders: per-object numbers, and the wear-and-tear textures
// projected from three sides so no model needs neat UVs.

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT float flash : hint_range(0.0, 1.0) = 0.0;   // hit flash, white
PER_OBJECT float heat : hint_range(0.0, 1.0) = 0.0;    // furious boss: red-hot lines
PER_OBJECT float power : hint_range(0.0, 4.0) = 0.0;   // charging / switched on

uniform sampler2D grunge : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D bumps : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;

varying vec3 lp;   // position on the model
varying vec3 ln;   // normal on the model

vec3 tri_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(5.0));
	return w / (w.x + w.y + w.z);
}

vec4 tri_grunge(vec3 p, vec3 w) {
	return texture(grunge, p.zy) * w.x + texture(grunge, p.xz + 0.37) * w.y + texture(grunge, p.xy + 0.71) * w.z;
}

// bumped normal, still in model space
vec3 tri_normal(vec3 p, vec3 n, vec3 w, float amount) {
	vec2 a = texture(bumps, p.zy).xy * 2.0 - 1.0;
	vec2 b = texture(bumps, p.xz + 0.37).xy * 2.0 - 1.0;
	vec2 c = texture(bumps, p.xy + 0.71).xy * 2.0 - 1.0;
	vec3 d = vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z;
	return normalize(n + d * amount);
}

vec3 hot(float k) {
	return mix(vec3(1.0, 0.08, 0.01), vec3(1.0, 0.62, 0.18), clamp(k, 0.0, 1.0));
}
