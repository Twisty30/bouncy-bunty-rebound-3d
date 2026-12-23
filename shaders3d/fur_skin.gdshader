// The solid skin under the fur: dark roots seen between the hairs. It is also what casts the
// shadow and what screen-space effects see.
shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"
#include "fur_common.gdshaderinc"

varying vec3 fur;

void vertex() {
	fur = fur_colour(COLOR.rgb, (MODEL_MATRIX * vec4(VERTEX, 1.0)).y, TIME);
}

void fragment() {
	ALBEDO = mix(fur * fur * 0.9 + fur * 0.12, vec3(1.0), flash);
	EMISSION = vec3(1.1) * flash + fur * 0.3 * star;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	LITE(0.40)
}
