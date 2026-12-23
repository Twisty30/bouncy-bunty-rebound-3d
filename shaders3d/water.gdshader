shader_type spatial;
// Water and lava, for rivers, pools and the sheets that pour over the front edge.
// `flow` is the direction the surface moves in; falls use it straight down.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, cull_disabled, depth_draw_opaque;
#else
render_mode blend_mix, cull_disabled, specular_schlick_ggx, depth_draw_opaque;
#endif
#include "lite.gdshaderinc"

uniform vec3 shallow : source_color = vec3(0.1, 0.45, 0.55);
uniform vec3 deep : source_color = vec3(0.01, 0.14, 0.25);
uniform vec3 foam : source_color = vec3(0.92, 0.98, 1.0);
uniform bool lava = false;
uniform bool falls = false;          // vertical sheet: uv from x / y
uniform vec2 flow = vec2(0.25, 0.06);
uniform float wave = 0.05;
uniform float clear = 0.55;          // how far you can see into it, in units
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#endif
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 wpos;

float height(vec2 p) {
	return sin(p.x * 1.9 + TIME * 1.7) * 0.4 + sin(p.y * 2.7 - TIME * 1.3 + p.x) * 0.35 + sin((p.x + p.y) * 4.1 + TIME * 2.6) * 0.25;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!falls) {
		VERTEX.y += height(wpos.xz) * wave;
	} else {
		VERTEX.z += (texture(noise_tex, vec2(wpos.x * 0.21, wpos.y * 0.05 + TIME * 0.35)).r - 0.5) * 0.16;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = falls ? vec2(wpos.x, wpos.y * (lava ? 0.16 : 0.38)) : wpos.xz;
	vec2 dir = falls ? vec2(0.0, lava ? 0.22 : 0.85) : flow;
	vec2 u1 = p * 0.19 + dir * TIME * 0.32;
	vec2 u2 = p * 0.33 - dir.yx * TIME * 0.21 + 0.4;
	float a = texture(noise_tex, u1).r;
	float b = texture(noise_tex, u2).r;
	float cells = texture(noise_tex, p * 0.3 + dir * TIME * 0.4 + (a - 0.5) * 0.2).g;
	if (lava) {
		float heat = a * 0.55 + b * 0.45;
		float crust = smoothstep(0.40, 0.58, heat + (cells - 0.4) * 0.35 + (falls ? 0.05 : 0.0));
		vec3 hot = mix(vec3(1.0, 0.16, 0.015), vec3(1.0, 0.62, 0.12), smoothstep(0.5, 0.25, heat));
		float crack = texture(noise_tex, p * 0.62 + (b - 0.5) * 0.14 + dir * TIME * 0.18).b;
		ALBEDO = mix(vec3(0.4, 0.08, 0.02), vec3(0.035, 0.018, 0.02), crust);
		ROUGHNESS = mix(0.45, 0.9, crust);
		vec3 e = mix(hot * (falls ? 1.25 : 1.9), hot * 1.2 * smoothstep(0.62, 0.95, crack), crust);
		EMISSION = e * (0.9 + 0.12 * sin(TIME * 1.7 + p.x));
		vec3 ln = normalize(vec3((a - 0.5) * 0.9, 1.0, (b - 0.5) * 0.9));
		NORMAL = normalize((VIEW_MATRIX * vec4(falls ? ln.xzy : ln, 0.0)).xyz);
		ALPHA = 1.0;
	} else {
		float e = 0.012;
		float hx = texture(noise_tex, u1 + vec2(e, 0.0)).r + texture(noise_tex, u2 + vec2(e, 0.0)).r - a - b;
		float hy = texture(noise_tex, u1 + vec2(0.0, e)).r + texture(noise_tex, u2 + vec2(0.0, e)).r - a - b;
		vec3 ln = normalize(vec3(-hx * 2.4, 1.0, -hy * 2.4));
		vec3 vn = normalize((VIEW_MATRIX * vec4(falls ? vec3(ln.x, ln.z, ln.y) : ln, 0.0)).xyz);
		NORMAL = vn;
		float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		raw = raw * 2.0 - 1.0;       // OpenGL counts depth from -1 to 1
#endif
		vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
		float behind = max(VERTEX.z - up.z / up.w, 0.0);
		float thick = 1.0 - exp(-behind / clear);
		float fres = pow(1.0 - clamp(dot(vn, VIEW), 0.0, 1.0), 4.0);
		vec3 body = mix(shallow, deep, smoothstep(0.1, 0.95, thick));
		float shore = smoothstep(0.38, 0.0, behind) * smoothstep(0.35, 0.6, a + (1.0 - cells) * 0.3);
		float streak = falls ? smoothstep(0.54, 0.8, texture(noise_tex, vec2(p.x * 0.55, p.y * 0.12 + TIME * 0.42)).r + (1.0 - cells) * 0.12) : smoothstep(0.7, 0.86, a * 0.6 + b * 0.5) * 0.45;
		float white = clamp(shore * 0.85 + streak, 0.0, 1.0);
		ALBEDO = mix(body, foam, white);
		float see = (1.0 - thick) * (1.0 - white) * (1.0 - fres) * 0.9;
		ROUGHNESS = mix(0.06, 0.6, white);
		SPECULAR = 0.6;
		METALLIC = 0.0;
		ALPHA = falls ? 0.93 : 1.0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ALPHA *= 1.0 - see;          // plain see-through: browsers can't copy the picture here
#else
		vec2 bend = SCREEN_UV + vn.xy * 0.025 * clamp(behind, 0.0, 1.0);
		EMISSION = textureLod(screen_tex, bend, 0.0).rgb * see;
#endif
	}
	LITE(0.00)
}
