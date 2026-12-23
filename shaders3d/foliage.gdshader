shader_type spatial;
// Leaves, needles, fronds and flowers cut out of a picture: they sway in the wind, let the sun
// shine through and never look quite the same twice.
//   COLOR.rgb tint, COLOR.a flutter   UV2.x how far the wind may push, UV2.y open sky (occlusion)
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled, world_vertex_coords, alpha_to_coverage, depth_draw_opaque;
#else
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage, depth_draw_opaque;
#endif
#include "lite.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;

group_uniforms look;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);          // every plant picks a mix of tint and tint_b
uniform float brightness = 1.18;
uniform float saturation = 1.0;
uniform float variation = 0.10;                          // light and dark plants
uniform vec3 glow_through : source_color = vec3(0.78, 0.86, 0.22);
uniform float translucency = 0.55;
uniform float normal_depth = 0.7;
uniform float rough = 0.62;
uniform float gloss = 0.35;
uniform float edge_fade = 1.0;                           // hides cards that are seen edge-on
uniform float cutoff = 0.42;

group_uniforms weather;
uniform vec2 wind = vec2(1.0, 0.25);                     // direction and strength over the ground
uniform float sway = 0.22;                               // units moved at full weight
uniform float flutter = 0.035;
uniform float speed = 1.0;
uniform float snow : hint_range(0.0, 1.0) = 0.0;         // lies on whatever looks up

varying flat vec3 plant_tint;
varying vec3 world_normal;
varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float pick = hash(floor(home.xz * 13.0));
	float lift = hash(floor(home.zx * 17.0) + 4.0);
	plant_tint = mix(tint, tint_b, pick) * (1.0 + (lift - 0.5) * 2.0 * variation);
	float t = TIME * speed;
	float phase = home.x * 0.55 + home.z * 0.8;
	// a slow lean, a gust front that travels with the wind and a quick shiver of the leaves
	float gust = 0.5 + 0.5 * sin(dot(VERTEX.xz, wind) * 0.32 - t * 1.35 + sin(VERTEX.z * 0.21 + t * 0.31) * 1.4);
	float lean = 0.32 + 0.30 * sin(t * 0.83 + phase) + 0.62 * gust * gust;
	float w = UV2.x * UV2.x * sway;
	vec3 push = vec3(wind.x, 0.0, wind.y) * lean * w;
	push.y -= lean * lean * w * 0.22;
	push += vec3(0.35, 0.18, 0.55) * sin(t * vec3(1.9, 2.3, 1.6) + phase + VERTEX.y * 0.9) * w * 0.35;
	float shiver = sin(t * 6.3 + dot(VERTEX, vec3(3.7, 4.9, 4.1))) + 0.6 * sin(t * 9.1 + dot(VERTEX, vec3(-5.3, 2.7, 6.1)));
	VERTEX += push + NORMAL * shiver * flutter * COLOR.a * (0.4 + gust);
	world_normal = NORMAL;
	world_pos = VERTEX;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec2 px = UV * vec2(textureSize(albedo_tex, 0));
	vec2 sx = dFdx(px);
	vec2 sy = dFdy(px);
	float lod = 0.5 * log2(max(max(dot(sx, sx), dot(sy, sy)), 1.0));
#else
	float lod = textureQueryLod(albedo_tex, UV).x;
#endif
	float a = tex.a * (1.0 + max(lod, 0.0) * 0.22);       // keep far crowns as full as near ones
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float facing = abs(dot(flat_n, VIEW));
	a *= mix(1.0, smoothstep(0.06, 0.34, facing), edge_fade);

	vec3 col = tex.rgb * COLOR.rgb * plant_tint * brightness;
	float grey = dot(col, vec3(0.3, 0.59, 0.11));
	col = max(mix(vec3(grey), col, saturation), vec3(0.0));
	float open = UV2.y;
	float cover = 0.0;
	if (snow > 0.001) {
		// clings to the bright middle of every spray first, then grows together
		float lumps = 0.5 + 0.5 * sin(world_pos.x * 4.1 + world_pos.z * 3.7) * sin(world_pos.y * 3.3 - world_pos.x * 1.9);
		float lies = normalize(world_normal).y * 0.7 + open * 0.45 + dot(tex.rgb, vec3(0.5)) + lumps * 0.35 + snow * 1.1;
		cover = smoothstep(1.45, 2.15, lies) * min(snow * 4.0, 1.0);
		col = mix(col, vec3(0.86, 0.91, 0.98), cover);
	}
	ALBEDO = col * mix(0.62, 1.0, open);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;                                  // cards borrow the normal of the whole crown
	}
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth * (1.0 - cover * 0.6);
	ROUGHNESS = mix(rough, 0.8, cover);
	SPECULAR = gloss * open;
	BACKLIGHT = (col * 0.6 + glow_through * grey) * translucency * open * (1.0 - cover * 0.7);
	AO = open;
	AO_LIGHT_AFFECT = 0.45;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ALPHA_ANTIALIASING_EDGE = cutoff * 0.7;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO *= 0.78;
#endif
	LITE_BUMP
	LITE(0.25)
}
