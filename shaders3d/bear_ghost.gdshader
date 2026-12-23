// Dash after-images: a glowing, unlit ghost, brighter toward its edge. The stencil lets every
// pixel be drawn only once, so overlapping parts and ghosts melt into one clean silhouette.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
stencil_mode read, write, compare_not_equal, 77;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 ghost : source_color = vec4(0.7, 0.9, 1.6, 0.5);
PER_OBJECT float puff = 0.02;     // stands in for the fur's thickness

void vertex() {
	VERTEX += NORMAL * puff;
	// a step away from the camera, so ghosts trail behind him and never cover him
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at += normalize(at - CAMERA_POSITION_WORLD) * 0.6;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = ghost.rgb;
	ALPHA = clamp(ghost.a * (0.55 + 0.6 * f * f), 0.0, 1.0);
	if (ALPHA < 0.01) {
		discard;
	}
}
