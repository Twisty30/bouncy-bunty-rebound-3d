shader_type spatial;
// Bends the picture behind it in a ring that runs outward, like heat or a pressure wave.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
#endif
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 wave = vec4(1.0, 0.03, 0.22, 0.0);    // radius, strength (share of the screen height), width

void vertex() {
	float r = wave.x * length(MODEL_MATRIX[1].xyz);
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	c.xy += (UV * 2.0 - 1.0) * r;
	c.z += 0.1;
	VERTEX = c;
}

void fragment() {
	float k = clamp(clock.x / clock.y, 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float r = mix(0.12, 1.0 - wave.z, ease_out(k, 2.6));
	float x = (d - r) / wave.z;
	float bump = exp(-x * x * 4.0);
	float slope = x * bump * 2.3;
	float on = (1.0 - k) * (1.0 - smoothstep(0.88, 1.0, d)) * tint.a;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// browsers can't copy the picture here, so just a soft bright ring
	ALBEDO = vec3(1.0);
	ALPHA = bump * on * 0.16;
#else
	vec2 dir = d > 0.001 ? p / d : vec2(0.0);
	vec2 aspect = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
	vec2 off = dir * slope * wave.y * on * aspect;
	float split = 0.12;
	vec3 c;
	c.r = textureLod(screen_tex, SCREEN_UV - off * (1.0 - split), 0.0).r;
	c.g = textureLod(screen_tex, SCREEN_UV - off, 0.0).g;
	c.b = textureLod(screen_tex, SCREEN_UV - off * (1.0 + split), 0.0).b;
	ALBEDO = c * (1.0 + bump * 0.10 * on);
	ALPHA = smoothstep(0.02, 0.2, bump * on);
#endif
}
