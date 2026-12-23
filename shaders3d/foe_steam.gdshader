shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#else
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
#endif
#include "lite.gdshaderinc"
// Puffs of steam, smoke or cold mist from the bosses' pipes: a soft ball that frays as it ages.

uniform vec3 color : source_color = vec3(0.9, 0.93, 0.97);
uniform vec3 shade : source_color = vec3(0.45, 0.50, 0.60);
uniform float strength = 0.75;
uniform sampler2D grunge : filter_linear_mipmap, repeat_enable, hint_default_white;

varying float age;
varying float rnd;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	rnd = fract(float(INSTANCE_ID) * 0.618);
	float s = length(MODEL_MATRIX[0].xyz);
	float a = rnd * 6.28 + age * (rnd - 0.5) * 3.0;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xy = r * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz * s, 0.0), vec4(INV_VIEW_MATRIX[1].xyz * s, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * s, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(grunge, UV * 0.35 + rnd * 3.0).g;
	float n2 = texture(grunge, UV * 0.8 + rnd * 5.0).b;
	float d = 1.0 - length(p);
	float a = smoothstep(0.0, 0.5, d) * smoothstep(0.0, 0.45, d + (n - 0.5) * 0.7 - age * 0.15);
	a *= smoothstep(age * 0.7 - 0.1, age * 0.7 + 0.45, n * 0.65 + n2 * 0.35 + 0.30);
	a *= smoothstep(0.0, 0.10, age) * (1.0 - age);
	ALBEDO = mix(shade, color, clamp(0.55 - p.y * 0.45 + (n - 0.5) * 0.7, 0.0, 1.0));
	NORMAL = normalize(vec3(p.x, -p.y, 0.9));
	ROUGHNESS = 1.0;
	ALPHA = a * strength * COLOR.a;
	LITE(0.00)
}
