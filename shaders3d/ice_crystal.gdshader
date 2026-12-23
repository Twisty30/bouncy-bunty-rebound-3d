shader_type spatial;
// Clear blue ice: bright rims, cloudy cracks that seem to lie deep inside, a cold glow of its own.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, world_vertex_coords;
#else
render_mode world_vertex_coords;
#endif
#include "lite.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;      // noise_rgba.png
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.04, 0.24, 0.52);
uniform vec3 pale : source_color = vec3(0.55, 0.86, 1.0);
uniform float glow = 0.35;

varying vec3 pos;
varying vec3 nor;

void vertex() {
	pos = VERTEX;
	nor = NORMAL;
}

void fragment() {
	vec3 n = normalize(nor);
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// look a little way into the crystal along the bent view ray
	vec3 ray = refract(-view, n, 0.77);
	vec3 p1 = pos + ray * 0.10;
	vec3 p2 = pos + ray * 0.32;
	float crack = texture(noise_tex, p1.xy * 0.9 + p1.z * 0.7).b;
	float cloud = texture(noise_tex, p2.xy * 0.55 - p2.z * 0.4).r;
	float cells = texture(noise_tex, p2.zy * 0.7 + p2.x * 0.5).g;
	float veil = smoothstep(0.80, 0.98, crack) * 0.8 + smoothstep(0.45, 0.95, cloud) * 0.55 + (1.0 - smoothstep(0.0, 0.22, cells)) * 0.3;
	float rim = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 2.5);
	float up = COLOR.b;
	vec3 col = mix(deep, pale, clamp(veil + rim * 0.8 + 0.12, 0.0, 1.0)) * COLOR.rgb;
	ALBEDO = col;
	ROUGHNESS = mix(0.07, 0.30, clamp(veil, 0.0, 1.0));
	SPECULAR = 0.75;
	NORMAL_MAP = texture(normal_tex, pos.xy * 0.6 + pos.z * 0.35).rgb;
	NORMAL_MAP_DEPTH = 0.35;
	BACKLIGHT = pale * 0.5;
	EMISSION = (mix(deep, pale, clamp(veil * 0.6 + rim, 0.0, 1.0)) * (0.35 + rim)) * glow * up;
	AO = UV2.y;
	LITE_BUMP
	LITE(0.00)
}
