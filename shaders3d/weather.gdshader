shader_type spatial;
// Petals, sand, snow, rain and embers for browsers and phones (world3d/weather.gd). No particle
// system: every flake works out where it is from the clock alone, inside a box that follows the
// camera, and comes back in on the other side.
//   INSTANCE_CUSTOM = random place in the box (xyz) and a random number (w)
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform, depth_draw_never;

uniform vec3 vel = vec3(-0.9, -1.7, 0.2);
uniform vec3 box = vec3(52.0, 28.0, 30.0);
uniform float swirl = 0.5;
uniform float spin = 0.0;
uniform vec4 color = vec4(1.0);
varying float seen;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec4 r = INSTANCE_CUSTOM;
	vec3 at = r.xyz * box + vel * (0.6 + 0.7 * r.w) * TIME;
	at += vec3(sin(TIME * 0.9 + r.w * 40.0), sin(TIME * 0.7 + r.x * 50.0) * 0.5, sin(TIME * 0.8 + r.y * 60.0)) * swirl;
	at = mod(at - mid, box) - box * 0.5;            // stays put in the world while the camera moves on
	vec3 p = VERTEX * (0.6 + 0.8 * r.w);
	if (spin > 0.0) {
		float a = TIME * spin * (0.5 + r.w) + r.x * 6.28;
		p = vec3(p.x * cos(a), p.y * cos(a * 0.7) - p.x * sin(a) * 0.6, p.x * sin(a) + p.y * sin(a * 0.7));
	} else {
		p += normalize(vel) * p.y - vec3(0.0, p.y, 0.0);        // rain leans the way it falls
	}
	vec3 eye = (VIEW_MATRIX * vec4(mid + at + p, 1.0)).xyz;
	vec3 edge = smoothstep(0.5, 0.42, abs(at / box));
	seen = edge.x * edge.y * edge.z * smoothstep(4.0, 7.5, -eye.z);        // nothing big right in front of the lens
	VERTEX = eye;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a * seen;
}
