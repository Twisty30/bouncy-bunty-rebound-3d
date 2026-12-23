shader_type spatial;
// Smoke, dust and fireballs. Each puff is a picture of a real 3D cloud, baked with light from six
// sides (fx3d/bake_textures.py), so the sun and every lamp shade it like a solid volume. The heat
// channel glows from between the billows and cools down with age.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
#else
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled, skip_vertex_transform;
#endif
#include "lite.gdshaderinc"

#include "res://shaders3d/fx_swarm.gdshaderinc"

uniform sampler2D puff_a : filter_linear, repeat_disable;
uniform sampler2D puff_b : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 col_a = vec4(0.8, 0.78, 0.74, 1.0);   // young colour, opacity
PER_OBJECT vec4 col_b = vec4(0.6, 0.6, 0.62, 0.8);    // old colour, opacity
PER_OBJECT vec4 hot = vec4(1.0, 0.32, 0.05, 0.0);     // fire colour, strength
PER_OBJECT vec4 burn = vec4(0.5, 0.0, 1.0, 2.0);      // share of life it burns, first and last picture (0..1), swell power

varying flat vec4 frame_uv;
varying flat float frame_mix;
varying flat vec4 axes;       // the picture's own x and y axis on screen
varying flat vec4 albedo_v;
varying flat vec2 heat_v;
varying flat float soft_v;
varying vec3 six_a;
varying vec3 six_b;

void vertex() {
	Piece b = swarm(CUSTOM0, CUSTOM1, MODEL_MATRIX);
	float grow = ease_out(b.k, burn.w);
	float r = mix(size.x, size.y, grow) * mix(1.0 - size.z, 1.0 + size.z, b.r.x) * b.unit * b.on;
	r *= mix(0.6, 1.0, clock.z);
	float turn = b.r.y * TAU + (b.r.x - 0.5) * 1.6 * b.age;
	float side = b.r.z > 0.5 ? 1.0 : -1.0;
	vec2 ax = vec2(cos(turn), sin(turn));
	vec2 ay = vec2(-ax.y, ax.x);
	ax *= side;
	vec2 corner = UV * 2.0 - 1.0;
	vec3 c = (VIEW_MATRIX * vec4(b.pos, 1.0)).xyz;
	c.xy += (ax * corner.x + ay * corner.y) * r;
	VERTEX = c;
	NORMAL = vec3(0.0, 0.0, 1.0);
	axes = vec4(ax, ay);
	float f = clamp(mix(burn.y, burn.z, b.k), 0.0, 1.0) * 35.0;
	float f0 = min(floor(f), 34.0);
	frame_mix = f - f0;
	frame_uv = vec4(mod(f0, 6.0), floor(f0 / 6.0), mod(f0 + 1.0, 6.0), floor((f0 + 1.0) / 6.0)) / 6.0;
	vec3 up = (b.pos - MODEL_MATRIX[3].xyz) / max(b.unit, 0.001);
	float shade = clamp(0.80 + 0.28 * up.y / (length(up) + 0.35), 0.0, 1.15);
	albedo_v = vec4(mix(col_a.rgb, col_b.rgb, smoothstep(0.0, 0.7, b.k)) * shade * mix(0.88, 1.08, b.r.w),
			mix(col_a.a, col_b.a, b.k));
	float cool = burn.x > 0.0 ? 1.0 - smoothstep(burn.x * 0.30, burn.x, b.k * mix(0.85, 1.15, b.r.w)) : 0.0;
	heat_v = vec2(cool, b.k);
	soft_v = max(r * 0.55, 0.05);
}

void fragment() {
	vec2 uv = clamp(vec2(UV.x, 1.0 - UV.y), 0.006, 0.994) / 6.0;
	vec4 a = mix(texture(puff_a, frame_uv.xy + uv), texture(puff_a, frame_uv.zw + uv), frame_mix);
	if (a.a < 0.012) {
		discard;      // a third of every picture is empty: skip its lighting
	}
	vec4 b = mix(texture(puff_b, frame_uv.xy + uv), texture(puff_b, frame_uv.zw + uv), frame_mix);
	float gap = gap_behind(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
	float alpha = a.a * albedo_v.a * tint.a * clock.z * smoothstep(0.0, soft_v, gap);
	ALBEDO = clamp(albedo_v.rgb * tint.rgb, 0.0, 1.2);
	six_a = a.rgb;
	six_b = b.rgb;
	vec3 n = vec3(a.r - b.r, a.g - b.g, 0.35 + b.b * 0.5);
	NORMAL = normalize(vec3(axes.xy * n.x + axes.zw * n.y, n.z));
	AO = mix(0.15, 0.95, b.b * b.b);
	ROUGHNESS = 1.0;
	float t = clamp(b.a * 1.15 * smoothstep(0.0, 0.8, heat_v.x) + (heat_v.x - 0.85) * 0.9, 0.0, 1.0) * smoothstep(0.0, 0.05, heat_v.x);
	vec3 glow = fire_ramp(hot.rgb * tint.rgb, t) * hot.a;
	EMISSION = glow;
	ALBEDO *= 1.0 - 0.8 * smoothstep(0.2, 0.7, t) * min(hot.a, 1.0);
	ALPHA = clamp(alpha, 0.0, 1.0);
	LITE(0.80)
}

void light() {
	vec3 l = vec3(dot(LIGHT.xy, axes.xy), dot(LIGHT.xy, axes.zw), LIGHT.z);
	vec3 w = l * l;
	float s = w.x * (l.x > 0.0 ? six_a.r : six_b.r) + w.y * (l.y > 0.0 ? six_a.g : six_b.g)
			+ w.z * (l.z > 0.0 ? six_b.b : six_a.b);
	DIFFUSE_LIGHT += s * s * 1.35 * ATTENUATION * LIGHT_COLOR / PI;
}
