shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
// Twisted hemp rope on a tube: U runs along it, V around it. Also used for ribbed rubber.
#include "prop_common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.86, 0.66, 0.40);
uniform float pitch = 14.0;

void fragment() {
	float s = UV.x * pitch + UV.y * 2.0;
	float t = abs(fract(s) - 0.5) * 2.0;           // 0 on a strand, 1 in the groove
	float fib = fract(s * 5.0 + UV.y * 3.0);
	float detail = clamp(1.0 - fwidth(s) * 1.2, 0.0, 1.0);
	vec3 c = color * mix(0.72, 1.0, 1.0 - detail * t * t) * (1.0 - 0.18 * abs(fib - 0.5) * detail);
	ALBEDO = mix(c * mix(0.35, 1.0, COLOR.g) * prop_tint.rgb, vec3(1.0), prop_flash);
	NORMAL_MAP = vec3(0.5 + 0.42 * sin((fract(s) - 0.5) * 6.2831) * detail, 0.5 + 0.12 * detail * sin(fract(s) * 6.2831), 0.85);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	AO = COLOR.g;
	EMISSION = vec3(prop_flash * 0.8);
	LITE_BUMP
	LITE(0.00)
}
