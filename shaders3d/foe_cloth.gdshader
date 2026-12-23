shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled;
#else
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#endif
#include "lite.gdshaderinc"
// Capes and pennants: uv.y 0 = where it is pinned, 1 = the loose end. flow = drag, flow.w = flap speed.

#include "res://shaders3d/foe_common.gdshaderinc"

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 flow = vec4(0.0, 0.0, 0.0, 0.0);

uniform vec3 outside : source_color = vec3(0.16, 0.10, 0.28);
uniform vec3 lining : source_color = vec3(0.72, 0.08, 0.14);
uniform vec3 trim : source_color = vec3(0.86, 0.62, 0.24);
uniform float wave = 0.10;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	float k = UV.y * UV.y;
	float t = TIME * (4.0 + flow.w * 8.0);
	float s = sin(UV.y * 7.0 - t + UV.x * 3.0) * wave * (0.6 + flow.w);
	VERTEX += NORMAL * s * k;
	VERTEX += flow.xyz * k;
	NORMAL = normalize(NORMAL + vec3(0.0, cos(UV.y * 7.0 - t + UV.x * 3.0) * wave * 5.0 * k, 0.0));
}

void fragment() {
	vec2 q = UV * vec2(60.0, 60.0);
	float weave = 0.5 + 0.12 * (sin(q.x * 6.2832) + sin(q.y * 6.2832));
	weave = mix(weave, 0.5, clamp(fwidth(q.x) * 1.5, 0.0, 1.0));
	vec4 g = texture(grunge, UV * 1.3);
	bool out_side = FRONT_FACING;
	float hem = smoothstep(0.93, 0.945, max(abs(UV.x - 0.5) * 2.0 * 0.99, UV.y));
	vec3 c = mix(out_side ? outside : lining, trim, hem);
	c *= 0.75 + weave * 0.3 + g.g * 0.2;
	ALBEDO = mix(c, vec3(1.0), flash);
	ROUGHNESS = mix(0.85, 0.45, hem);
	SPECULAR = 0.3;
	AO = mix(0.5, 1.0, COLOR.g);
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = c * f * f * 0.25 + vec3(flash * 1.6);
	LITE(0.00)
}
