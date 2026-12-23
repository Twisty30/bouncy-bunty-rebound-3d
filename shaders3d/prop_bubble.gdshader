shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
#else
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
#endif
#include "lite.gdshaderinc"
// A soap bubble: clear in the middle, a rainbow film toward the rim, window reflections, and a
// slow wobble. The same shader makes the shield around a bear, with a honeycomb and a pop.
#include "prop_common.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.7, 0.9, 1.0);
uniform float hex_amount = 0.0;
uniform float wobble = 0.007;
uniform float film_amount = 0.62;
uniform float rim_power = 2.2;
#include "res://shaders3d/per_object.gdshaderinc"
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform float pop_amount = 0.0;     // 0 whole .. 1 gone
#else
instance uniform float pop_amount : instance_index(3) = 0.0;     // 0 whole .. 1 gone
#endif
varying vec3 opos;

void vertex() {
	opos = VERTEX;
	float t = TIME * 1.7 + MODEL_MATRIX[3].x;
	VERTEX += NORMAL * wobble * (sin(VERTEX.y * 7.0 + t) + sin(VERTEX.x * 6.0 - t * 1.3) + sin(VERTEX.z * 5.0 + t * 0.8));
	VERTEX *= 1.0 + pop_amount * 0.35;
}

float hex_lines(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hc.xy * s, p - (hc.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	float d = 0.5 - max(q.x, dot(q, s * 0.5));
	float w = fwidth(p.x) + fwidth(p.y);
	return smoothstep(0.05 + w, 0.02, d);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - nv, rim_power);
	// the film gets thicker toward the bottom and swirls
	vec2 suv = vec2(atan(opos.x, opos.z) * 0.16, normalize(opos).y * 0.32);
	float swirl = texture(noise_tex, suv + vec2(TIME * 0.02, TIME * -0.03)).r + 0.6 * texture(noise_tex, suv * 2.1 - TIME * 0.025).r;
	float thick = swirl * 1.3 - normalize(opos).y * 0.45 + (1.0 - nv) * 1.5;
	vec3 film = 0.5 + 0.5 * cos(6.2831 * (thick * vec3(1.0, 1.22, 1.45) + vec3(0.0, 0.08, 0.2)));
	vec3 c = mix(color, film * 1.25, film_amount);
	float a = 0.07 + rim * 0.95;
	// two curved window reflections, top left and a small one bottom right
	vec2 q = n.xy;
	float win = smoothstep(0.30, 0.26, abs(length(q - vec2(0.10, -0.12)) - 0.78) * 2.6) * smoothstep(0.62, 0.74, dot(normalize(q + 1e-4), normalize(vec2(-0.75, 0.75))) * 0.9);
	win *= smoothstep(0.02, 0.05, abs(dot(normalize(q + 1e-4), normalize(vec2(0.75, 0.75)))));
	float win2 = smoothstep(0.10, 0.06, length((q - vec2(0.46, -0.50)) * vec2(1.0, 1.0)));
	float hx = 0.0;
	if (hex_amount > 0.0) {
		vec3 an = abs(normalize(opos)); vec3 on = opos * 4.4;
		vec3 bw = pow(an, vec3(6.0)); bw /= bw.x + bw.y + bw.z;
		hx = hex_lines(on.xy) * bw.z + hex_lines(on.zy) * bw.x + hex_lines(on.xz) * bw.y;
		float sweep = 0.35 + 0.65 * smoothstep(0.35, 0.0, abs(fract(TIME * 0.35) * 3.2 - 1.6 - opos.y));
		hx *= hex_amount * sweep;
		a += hx * (0.18 + 0.45 * rim);
		c = mix(c, color * 1.6, clamp(hx, 0.0, 1.0) * 0.7);
	}
	a = clamp(a + win * 0.75 + win2 * 0.5, 0.0, 1.0);
	c = mix(c, vec3(1.0), clamp(win + win2, 0.0, 1.0) * 0.85);
	// popping: holes eat through the skin, with a bright edge
	if (pop_amount > 0.001) {
		float h = texture(noise_tex, suv * 1.7).g * 0.75 + texture(noise_tex, suv * 3.0).r * 0.25;
		float cut = pop_amount * 1.15;
		a *= smoothstep(cut - 0.02, cut + 0.03, h);
		float burn = smoothstep(cut + 0.16, cut, h);
		c = mix(c, vec3(1.0), burn);
		a = max(a, burn * step(cut, h) * 0.9 * (1.0 - pop_amount));
	}
	c = mix(c * prop_tint.rgb, vec3(1.0), prop_flash);
	ALBEDO = c * 0.35;
	EMISSION = c * (0.35 + 0.65 * rim) * (0.55 + studio_gain) * (1.0 + win * 1.2);
	METALLIC = 0.0;
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	ALPHA = a;
	LITE(0.00)
}
