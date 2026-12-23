shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#endif
#include "lite.gdshaderinc"
// Wet eyeball that looks along its own +Z. `power` shrinks the pupil and lights the iris.

#include "res://shaders3d/foe_common.gdshaderinc"

uniform vec3 iris : source_color = vec3(0.25, 0.75, 0.95);
uniform vec3 glow : source_color = vec3(1.0, 0.25, 0.75);
uniform float iris_size = 0.62;
uniform float pupil_size = 0.34;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 n = normalize(ln);
	float r = acos(clamp(n.z, -1.0, 1.0));
	float a = atan(n.y, n.x);
	float aa = fwidth(r) + 0.004;
	float fib = texture(grunge, vec2(a * 0.95, r * 0.25)).b;
	float inside = 1.0 - smoothstep(iris_size - aa, iris_size + aa, r);
	float ps = pupil_size * (1.0 - clamp(power, 0.0, 1.0) * 0.45);
	float pup = 1.0 - smoothstep(ps - aa, ps + aa, r);
	vec3 ic = mix(iris, glow, clamp(power, 0.0, 1.0)) * (0.55 + 0.75 * fib) * mix(1.25, 0.35, smoothstep(ps, iris_size, r));
	vec3 white = mix(vec3(0.96, 0.95, 0.93), vec3(0.95, 0.62, 0.62), smoothstep(0.9, 1.7, r) * 0.7);
	vec3 c = mix(white, ic, inside);
	c = mix(c, vec3(0.012, 0.008, 0.02), pup);
	ALBEDO = mix(c, vec3(1.0), flash);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
	AO = mix(0.45, 1.0, COLOR.g);
	EMISSION = glow * power * ((inside - pup) * 1.1 + inside * 0.15) + white * 0.06 + ic * inside * 0.12 * (1.0 - pup) + vec3(flash * 1.6);
	LITE(0.00)
}
