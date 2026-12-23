shader_type spatial;
// Claw marks: three curved blades of light (strips of one mesh) swept along an arc. A white-hot edge
// races ahead, colour follows, and noise eats the tail away.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 arc = vec4(1.0, 1.2, -1.2, 0.22);     // radius, first angle, last angle, width
PER_OBJECT vec4 fan = vec4(0.26, 0.10, 0.12, 0.35);   // gap between marks, their stagger along the arc, delay per mark, bulge toward the camera
PER_OBJECT vec4 sweep = vec4(0.28, 0.45, 0.0, 0.0);   // share of life to swing, when the tail starts to follow, flip the edge, share of marks (0 = all)
PER_OBJECT vec4 hot = vec4(1.0, 0.55, 0.10, 3.0);     // colour, brightness
PER_OBJECT vec4 edge = vec4(0.75, 0.08, 0.02, 0.8);   // dark rim colour, body

varying vec3 st;        // along, across, which mark
varying float glow_v;

void vertex() {
	float id = UV2.x;                          // -1, 0, 1
	float glow = UV2.y;                        // 1 on the wide soft copy
	float u = UV.x;
	float s = mix(-0.06, 1.06, u);
	float a = mix(arc.y, arc.z, s) + id * fan.y;
	float point = pow(max(sin(clamp(u, 0.0, 1.0) * PI), 0.0), 0.75);
	float w = arc.w * point * (id == 0.0 ? 1.25 : 0.95) * mix(1.0, 2.6, glow);
	float side = (UV.y - 0.5);
	float r = arc.x + id * fan.x + side * w;
	VERTEX = vec3(cos(a) * r, sin(a) * r, sin(u * PI) * fan.w + id * 0.04 + side * w * 0.5);
	NORMAL = vec3(0.0, 0.0, 1.0);
	st = vec3(u, UV.y, id);
	glow_v = glow;
}

void fragment() {
	float k = clock.x / clock.y - (st.z + 1.0) * 0.5 * fan.z;
	float head = ease_out(k / sweep.x, 2.0) * 1.12;
	float late = smoothstep(sweep.y, 1.0, k);
	float u = st.x;
	float v = st.y;                            // 1 = the outer, cutting edge
	float n = texture(noise_tex, vec2(u * 0.55 - k * 0.35 + st.z * 0.31, v * 0.35 + st.z * 0.2 + clock.w)).a;
	float n2 = texture(noise_tex, vec2(u * 0.13 - k * 0.15 + clock.w, v * 1.3 + st.z * 0.37)).a;
	float shown = smoothstep(0.0, 0.05, head - u) * step(0.0, k);
	float across = abs(v - 0.5) * 2.0;
	vec3 mid = hot.rgb * tint.rgb;
	vec3 rim = edge.rgb * tint.rgb;
	vec3 c;
	float a;
	float cover;
	if (glow_v > 0.5) {
		a = pow(max(1.0 - across, 0.0), 2.4) * 0.30 * shown * (1.0 - smoothstep(0.25, 0.8, k));
		c = mid * hot.a * 0.6;
		cover = 0.15;
	} else {
		// the blade gets thinner toward its cutting edge as it dies, torn up by streaks of noise
		float cut = mix(0.0, 0.80, smoothstep(0.18, 0.95, k)) + (1.0 - u) * 0.25 * smoothstep(0.25, 0.8, k);
		float edge_in = smoothstep(cut, cut + 0.10, v + (n2 - 0.5) * 0.30 * smoothstep(0.05, 0.5, k));
		float edge_out = 1.0 - smoothstep(0.93, 1.0, v);
		// the racing head is a sharp point, not a cut-off end
		float point = smoothstep(0.0, 0.30, head - u);
		edge_out *= 1.0 - smoothstep(point * 0.55, point * 0.55 + 0.05, abs(v - 0.60)) * (1.0 - point);
		float eaten = smoothstep(0.0, 0.12, n * 0.55 + n2 * 0.55 - late * 1.15 + 0.10);
		a = edge_in * edge_out * shown * eaten;
		float into = clamp((v - cut) / max(1.0 - cut, 0.05), 0.0, 1.0);
		float bright = smoothstep(0.30, 0.62, into + (n2 - 0.5) * 0.35);
		float lead = smoothstep(0.62, 0.80, into) * (1.0 - smoothstep(0.90, 1.0, into));
		float tip = smoothstep(0.22, 0.0, head - u) * (1.0 - smoothstep(1.0, 1.12, head));
		float white = clamp(lead * (1.0 - smoothstep(0.30, 0.75, k)) + tip * 0.8, 0.0, 1.0);
		c = mix(rim, mid * hot.a * 0.48, bright);
		c = mix(c, hotter(mid, 0.22) * hot.a * 0.80, white);
		cover = edge.a;
	}
	float on = tint.a;
	ALBEDO = c * a * on;
	ALPHA = clamp(a * cover, 0.0, 1.0) * on;
}
