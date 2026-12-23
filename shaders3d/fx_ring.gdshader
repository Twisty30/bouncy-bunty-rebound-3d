shader_type spatial;
// Shock rings: a bright front running outward with torn, dissolving streaks behind it. The mesh is a
// square, lying on the floor or standing up.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 ring = vec4(0.1, 0.95, 0.35, 0.06);   // first radius, last radius (1 = mesh edge), first width, last width
PER_OBJECT vec4 core = vec4(1.0, 0.95, 0.85, 2.5);    // front colour, brightness
PER_OBJECT vec4 edge = vec4(1.0, 0.5, 0.15, 0.6);     // tail colour, body
PER_OBJECT vec4 look = vec4(3.0, 0.5, 0.0, 1.0);      // ease power, raggedness, needs ground under it, streak count scale

void fragment() {
	float k = clamp(clock.x / clock.y, 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x) / TAU + clock.w;
	float r = mix(ring.x, ring.y, ease_out(k, look.x));
	float w = mix(ring.z, ring.w, ease_out(k, 1.6));
	float n = texture(noise_tex, vec2(ang * 6.0 * look.w, d * 0.35 - k * 0.6)).a;
	float n2 = texture(noise_tex, vec2(ang * 3.0 * look.w + 0.3, 0.2)).r;
	r += (n2 - 0.5) * 0.06 * look.y;
	float front = d - r;                       // > 0 outside
	float aa = fwidth(d) * 1.2;
	float inside = -front / max(w, 0.001);      // 0 at the front, 1 at the end of the tail
	float shape = (1.0 - smoothstep(-aa, aa, front)) * (1.0 - smoothstep(0.0, 1.0, inside));
	float tear = smoothstep(inside * 0.9 + k * 0.9 - 0.55, inside * 0.9 + k * 0.9 - 0.25, n + (1.0 - look.y) * 0.8);
	float line = (1.0 - smoothstep(0.0, 0.20, abs(inside - 0.10)));
	float on = tint.a * (1.0 - smoothstep(0.70, 1.0, k)) * smoothstep(0.0, 0.04, k);
	float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
	on *= mix(1.0, mix(0.25, 1.0, 1.0 - smoothstep(0.25, 0.9, gap)), look.z);
	float body = shape * shape * tear;
	float hotline = line * shape * tear;
	vec3 t = tint.rgb;
	ALBEDO = mix(hotter(edge.rgb * t, 1.4) * body * core.a * 0.55, mix(hotter(edge.rgb * t, 0.40), mix(core.rgb, core.rgb * t, 0.65), 0.5) * core.a * 0.72, clamp(hotline, 0.0, 1.0)) * on;
	ALPHA = clamp(max(body * 1.5 * min(edge.a * 1.6, 1.0), hotline * 0.95), 0.0, 1.0) * on;
}
