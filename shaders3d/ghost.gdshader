// Dash after-images: a glowing, unlit ghost, brighter toward its edge.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_always, cull_back, shadows_disabled;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 ghost : source_color = vec4(0.7, 0.9, 1.6, 0.5);
PER_OBJECT float puff = 0.02;     // stands in for the fur's thickness

void vertex() {
	VERTEX += NORMAL * puff;
}

void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = ghost.rgb;
	ALPHA = clamp(ghost.a * (0.35 + 0.9 * f * f), 0.0, 1.0);
	if (ALPHA < 0.01) {
		discard;
	}
}
