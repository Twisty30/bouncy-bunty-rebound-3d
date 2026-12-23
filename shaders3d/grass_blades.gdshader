shader_type spatial;
// Little tufts of curved blades for a MultiMesh. Gusts roll over the meadow, bears push the blades
// aside, and far tufts shrink into the ground instead of popping.
//   UV.y height along the blade, UV.x a random number per blade   COLOR optional colour per tuft
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled, world_vertex_coords;
#else
render_mode cull_disabled, world_vertex_coords;
#endif
#include "lite.gdshaderinc"

uniform vec3 root : source_color = vec3(0.07, 0.20, 0.05);
uniform vec3 tip : source_color = vec3(0.42, 0.66, 0.16);
uniform vec3 tip_b : source_color = vec3(0.62, 0.74, 0.24);      // some patches lean to this colour
uniform vec3 dry : source_color = vec3(0.74, 0.66, 0.36);        // single dry blades
uniform float dry_share : hint_range(0.0, 1.0) = 0.05;
uniform float translucency = 0.55;
uniform float height = 1.0;

group_uniforms wind;
uniform vec2 wind = vec2(0.9, 0.25);
uniform float sway = 0.16;
uniform float speed = 1.0;

group_uniforms bears;
uniform vec4 pushers[4];                                 // xyz = where, w = how far around (0 = off)

group_uniforms distance_fade;
uniform float fade_start = 42.0;
uniform float fade_end = 54.0;

varying vec3 tone;
varying float along;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	float id = hash(home.xz * 7.3 + UV.x * 19.0);
	float far = distance(home, CAMERA_POSITION_WORLD);
	float keep = 1.0 - smoothstep(fade_start, fade_end, far + id * 4.0);
	vec3 rel = VERTEX - home;
	rel.y *= height * (0.82 + 0.36 * id);
	// far blades grow a touch wider so that they do not shimmer
	rel.xz *= 1.0 + clamp((far - 14.0) * 0.012, 0.0, 0.5);
	rel *= keep;

	float t = TIME * speed;
	float front = dot(home.xz, normalize(wind)) * 0.42 - t * 1.7 + sin(home.z * 0.35 + t * 0.23) * 1.2;
	float gust = pow(0.5 + 0.5 * sin(front), 3.0) + 0.35 * pow(0.5 + 0.5 * sin(front * 2.3 + 1.7), 2.0);
	float quiver = sin(t * 5.2 + id * 6.28 + home.x * 1.9) * 0.22 + sin(t * 8.1 + id * 11.0) * 0.10;
	vec2 bend = wind * (0.25 + gust * 1.25 + quiver * (0.35 + gust)) * sway;
	for (int i = 0; i < 4; i++) {
		float r = pushers[i].w;
		if (r > 0.0) {
			vec2 d = home.xz - pushers[i].xz;
			float near = (1.0 - smoothstep(r * 0.25, r, length(d))) * (1.0 - smoothstep(r * 0.8, r * 1.8, abs(home.y - pushers[i].y)));
			bend += normalize(d + vec2(0.001)) * near * 0.42;
		}
	}
	float len = max(rel.y, 0.0);
	float k = h * h;
	rel.xz += bend * k;
	rel.y -= min(dot(bend, bend) * k * 1.4, len * 0.75);
	VERTEX = home + rel;

	float patch_ = 0.5 + 0.5 * sin(home.x * 0.37 + sin(home.z * 0.51) * 1.7) * sin(home.z * 0.43 + home.x * 0.13);
	vec3 end = mix(tip, tip_b, clamp(patch_ * 0.75 + (id - 0.5) * 0.5, 0.0, 1.0));
	end = mix(end, dry, step(1.0 - dry_share, fract(id * 7.77)));
	tone = mix(root, end, smoothstep(0.0, 0.95, h)) * (0.86 + 0.28 * hash(home.zx * 3.1)) * (1.0 + gust * 0.10 * h) * COLOR.rgb;
	along = h;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.62) + vec3(bend.x, 0.0, bend.y) * 0.9 * h);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;                                  // both sides are lit like the meadow around them
	}
	ALBEDO = tone;
	ROUGHNESS = 0.62;
	SPECULAR = 0.28 * along;
	BACKLIGHT = tone * translucency * along;
	AO = mix(0.35, 1.0, along);
	AO_LIGHT_AFFECT = 0.4;
	LITE(0.30)
}
