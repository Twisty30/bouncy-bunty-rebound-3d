shader_type spatial;
// Bark, rock, wood, stone, plaster: solid things of the landscape. Textures come from the UVs or,
// for rocks and walls, straight from the world position (no seams, and every copy looks different).
// Something soft (moss, snow, grass) may lie on the faces that look up.
//   COLOR.rgb tint, COLOR.a how much of the top layer may lie here   UV2.x wind, UV2.y occlusion
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, world_vertex_coords;
#else
render_mode world_vertex_coords;
#endif
#include "lite.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool from_world = false;                         // texture by world position
uniform bool has_orm = false;                            // else roughness sits in the albedo alpha
uniform float baked = 1.0;                              // 0 for meshes that carry no occlusion in UV2.y
uniform float tile = 3.0;                                // units per repeat (from_world), else a uv factor
uniform vec3 tint : source_color = vec3(1.0);
uniform float brightness = 1.0;
uniform float variation = 0.08;
uniform float normal_depth = 1.0;
uniform float rough_mul = 1.0;
uniform float metal = 0.0;
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_power = 0.0;

group_uniforms top_layer;
uniform float top_amount : hint_range(0.0, 1.0) = 0.0;
uniform float top_tile = 2.5;
uniform vec3 top_tint : source_color = vec3(1.0);
uniform sampler2D top_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D top_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

group_uniforms weather;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec2 wind = vec2(1.0, 0.25);
uniform float sway = 0.22;
uniform float speed = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying flat float shade;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	shade = 1.0 + (hash(floor(home.xz * 13.0)) - 0.5) * 2.0 * variation;
	world_pos = VERTEX;
	world_normal = NORMAL;
	if (UV2.x > 0.001) {                                   // same breeze as foliage.gdshader
		float t = TIME * speed;
		float phase = home.x * 0.55 + home.z * 0.8;
		float gust = 0.5 + 0.5 * sin(dot(VERTEX.xz, wind) * 0.32 - t * 1.35 + sin(VERTEX.z * 0.21 + t * 0.31) * 1.4);
		float lean = 0.32 + 0.30 * sin(t * 0.83 + phase) + 0.62 * gust * gust;
		float w = UV2.x * UV2.x * sway;
		VERTEX += vec3(wind.x, 0.0, wind.y) * lean * w;
		VERTEX.y -= lean * lean * w * 0.22;
		VERTEX += vec3(0.35, 0.18, 0.55) * sin(t * vec3(1.9, 2.3, 1.6) + phase + VERTEX.y * 0.9) * w * 0.35;
	}
}

vec3 unpack(vec3 n, float depth) {
	vec3 q = n * 2.0 - 1.0;
	q.xy *= depth;
	q.z = sqrt(max(1.0 - dot(q.xy, q.xy), 0.02));
	return q;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec4 alb;
	vec3 orm;
	vec3 wn = n;
	if (from_world) {
		vec3 w = pow(abs(n), vec3(5.0));
		w /= w.x + w.y + w.z;
		vec3 p = world_pos / tile;
		vec3 s = sign(n);
		vec2 ux = vec2(-p.z * s.x, -p.y);
		vec2 uy = vec2(p.x, p.z * s.y) + 0.37;
		vec2 uz = vec2(p.x * s.z, -p.y) + 0.71;
		alb = texture(albedo_tex, ux) * w.x + texture(albedo_tex, uy) * w.y + texture(albedo_tex, uz) * w.z;
		orm = has_orm ? texture(orm_tex, ux).rgb * w.x + texture(orm_tex, uy).rgb * w.y + texture(orm_tex, uz).rgb * w.z : vec3(1.0, alb.a, 0.5);
		vec3 nx = unpack(texture(normal_tex, ux).rgb, normal_depth);
		vec3 ny = unpack(texture(normal_tex, uy).rgb, normal_depth);
		vec3 nz = unpack(texture(normal_tex, uz).rgb, normal_depth);
		// bend the smooth normal by the bumps of each side
		wn = normalize(n
			+ vec3(0.0, nx.y, -nx.x * s.x) * w.x
			+ vec3(ny.x, 0.0, -ny.y * s.y) * w.y
			+ vec3(nz.x * s.z, nz.y, 0.0) * w.z);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	} else {
		vec2 uv = UV * tile;
		alb = texture(albedo_tex, uv);
		orm = has_orm ? texture(orm_tex, uv).rgb : vec3(1.0, alb.a, 0.5);
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	vec3 col = alb.rgb * COLOR.rgb * tint * brightness * shade;
	float rough = orm.g * rough_mul;
	float open = mix(1.0, UV2.y, baked);
	float top = 0.0;
	if (top_amount > 0.001) {
		float ragged = (orm.b - 0.5) * 0.35 + (dot(alb.rgb, vec3(0.33)) - 0.3) * 0.3;
		top = smoothstep(0.62, 0.78, n.y * 0.62 + wn.y * 0.25 + top_amount * 0.55 - 0.32 + ragged) * COLOR.a;
		vec2 tuv = world_pos.xz / top_tile;
		vec3 tc = texture(top_albedo, tuv).rgb * top_tint;
		vec3 tn = unpack(texture(top_normal, tuv).rgb, 1.0);
		vec3 twn = normalize(n + vec3(tn.x, 0.0, -tn.y));
		col = mix(col, tc, top);
		rough = mix(rough, 0.86, top);
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(twn, 0.0)).xyz, top));
		NORMAL_MAP_DEPTH = from_world ? 0.0 : normal_depth * (1.0 - top);
	}
	float wet = wetness * (1.0 - top);
	ALBEDO = col * mix(0.72, 1.0, open) * mix(1.0, 0.62, wet);
	ROUGHNESS = clamp(mix(rough, rough * 0.42, wet), 0.05, 1.0);
	METALLIC = metal;
	AO = open * orm.r;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = emission * emission_power;
	LITE_BUMP
	LITE(0.00)
}
