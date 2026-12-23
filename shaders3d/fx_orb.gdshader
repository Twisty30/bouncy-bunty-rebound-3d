shader_type spatial;
// Balls of energy: plasma, fire, ghost light, the black hole of dark blasts and thin energy domes.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 ball = vec4(0.3, 0.3, 0.12, 0.0);     // first radius, last radius, lumpiness, tail length along -x
PER_OBJECT vec4 core = vec4(1.0, 0.98, 0.9, 2.6);     // hot colour, brightness
PER_OBJECT vec4 edge = vec4(0.2, 0.9, 0.5, 0.95);     // rim colour, body
PER_OBJECT vec4 look = vec4(0.0, 1.5, 0.5, 0.0);      // 0 energy 1 black hole 2 dome; churn speed; ease; grow the noise away at the end
PER_OBJECT vec4 beat = vec4(0.05, 0.4, 0.0, 0.0);     // fade in, fade out

varying vec3 spot;

void vertex() {
	float k = clock.y > 0.0 ? clamp(clock.x / clock.y, 0.0, 1.0) : 1.0;
	float r = mix(ball.x, ball.y, ease_out(k, 3.0)) * mix(0.2, 1.0, clock.z);
	vec3 n = normalize(VERTEX);
	spot = n;
	float t = clock.x * look.y;
	float lump = textureLod(noise_tex, n.xy * 0.4 + vec2(t * 0.21, n.z * 0.3 + t * 0.13), 0.0).r - 0.5;
	r *= 1.0 + lump * ball.z * 2.0;
	vec3 p = n * r;
	if (ball.w > 0.0) {
		float back = smoothstep(0.25, -1.0, n.x);
		float wave = sin(clock.x * 9.0 - back * 4.0 + clock.w * TAU) * 0.18 * back * r;
		p.x -= back * back * ball.w;
		p.yz *= 1.0 - 0.55 * back;
		p.y += wave;
	}
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	float k = clock.y > 0.0 ? clamp(clock.x / clock.y, 0.0, 1.0) : 0.5;
	float on = (clock.y > 0.0 ? window(k, beat.x, beat.y) : 1.0) * tint.a * clock.z;
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float t = clock.x * look.y;
	vec2 q = spot.xy * 0.45 + spot.z * 0.25;
	float warp = texture(noise_tex, q * 0.8 + t * 0.07).r;
	float n = texture(noise_tex, q * 1.3 + vec2(warp * 0.35 - t * 0.18, t * 0.11)).b;
	float n2 = texture(noise_tex, q * 0.9 - vec2(t * 0.12, warp * 0.3)).g;
	int mode = int(look.x + 0.5);
	vec3 tt = tint.rgb;
	vec3 e = edge.rgb * tt;
	vec3 h = mix(core.rgb, core.rgb * tt, 0.6);
	vec3 c;
	float a;
	if (mode == 0) {
		float hotness = clamp(pow(face, 1.5) * 1.1 + (n2 - 0.5) * 0.7 + smoothstep(0.75, 1.0, n) * 0.5, 0.0, 1.0);
		c = mix(e * min(core.a, 1.8) * 0.45, hotter(e, 0.45) * 1.35, smoothstep(0.25, 0.65, hotness));
		c = mix(c, h * core.a * 0.75, smoothstep(0.72, 1.05, hotness));
		a = smoothstep(0.0, 0.35, face);
		if (look.w > 0.0) {
			float eat = smoothstep(0.35, 1.0, k) * look.w;
			a *= smoothstep(eat - 0.15, eat + 0.05, n2 * 0.7 + face * 0.4);
		}
	} else if (mode == 1) {
		float rim = pow(1.0 - face, 2.4);
		c = e * core.a * rim * 1.6 + h * core.a * pow(1.0 - face, 7.0) + e * smoothstep(0.86, 1.0, n) * 0.35 * (1.0 - face);
		a = 1.0;
		c *= smoothstep(0.0, 0.05, face);
	} else {
		float rim = pow(1.0 - face, 2.2);
		float web = smoothstep(0.72, 0.98, n) * 0.5;
		float eat = smoothstep(0.2, 1.0, k);
		float keep = smoothstep(eat - 0.25, eat + 0.05, n2 + 0.15);
		c = (e * (rim * 1.1 + web * 0.8) + h * pow(rim, 3.0)) * core.a * keep;
		a = clamp(rim + web * 0.5, 0.0, 1.0) * keep * smoothstep(0.0, 0.08, face);
		c *= smoothstep(0.0, 0.08, face);
	}
	if (mode == 2) {
		float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
		on *= smoothstep(0.0, 0.3, gap);
	}
	ALBEDO = c * a * on;
	ALPHA = a * edge.a * on;
}
