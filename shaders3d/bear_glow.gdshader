// Small burning things: the mask's eye slits, the halo.
shader_type spatial;
render_mode unshaded;

uniform vec3 color : source_color = vec3(0.3, 1.0, 0.42);
uniform float power = 2.4;
uniform float pulse = 0.25;

void fragment() {
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	float p = 1.0 - pulse * (0.5 + 0.5 * sin(TIME * 3.0));
	ALBEDO = (color * mix(0.75, 1.0, core) + vec3(0.45) * core * core) * power * p;
}
