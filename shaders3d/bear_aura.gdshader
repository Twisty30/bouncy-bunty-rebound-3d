// A soft glow around a bear (the DOOMSDAY costume, the Rebound King): the far side of a puffed
// up copy of him, so he hides its middle and only a halo shows round his outline.
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.3, 1.0, 0.42);
uniform float strength = 0.55;
uniform float puff = 0.17;

void vertex() {
	float t = TIME * 2.0;
	float lick = sin(VERTEX.x * 21.0 + t) * sin(VERTEX.y * 17.0 - t * 1.9) * 0.022;
	VERTEX += NORMAL * (puff * (0.92 + 0.10 * sin(TIME * 3.0)) + lick);
	// pushed away from the camera, so no part of it can float in front of him
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at += normalize(at - CAMERA_POSITION_WORLD) * 0.45;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float n = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float pulse = 0.72 + 0.28 * sin(TIME * 3.0);
	ALBEDO = color;
	ALPHA = clamp(n * n * strength * pulse, 0.0, 1.0);
}
