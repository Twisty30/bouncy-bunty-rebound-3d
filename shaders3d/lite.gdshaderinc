// Compact lighting for browsers and phones (Godot's Compatibility renderer).
// Godot's own light code takes about 2 seconds per material to compile in Chrome and Edge on
// Windows. With this the materials are "unshaded" and light themselves: sun, back light, sky,
// a lamp on the bear and a highlight. That compiles about 20 times faster and draws faster too.
// Only terrain.gdshader still uses Godot's lights, so real shadows fall on the ground.
// On the desktop renderer (Forward+) none of this is used.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY

global uniform vec3 lite_sun_dir;       // towards the sun, world space
global uniform vec3 lite_sun;           // linear colour x energy
global uniform vec3 lite_rim_dir;
global uniform vec3 lite_rim;
global uniform vec3 lite_ambient;
global uniform vec3 lite_sky_high;
global uniform vec3 lite_sky_low;
global uniform vec3 lite_lamp;          // the light a bear carries in dark worlds (black = none)
global uniform vec4 lite_bear_a;        // where player 1 stands (world3d/lite.gd)

vec3 lite_shade(vec3 alb, vec3 n, vec3 view, vec3 at, mat4 inv_view, float rough, float metal, float spec, float ao,
		vec3 back, vec3 emission, float wrap) {
	vec3 N = normalize(mat3(inv_view) * n);
	vec3 V = normalize(mat3(inv_view) * view);
	vec3 P = (inv_view * vec4(at, 1.0)).xyz;
	vec3 sun_dir = lite_sun_dir;
	vec3 sun = lite_sun;
	vec3 rim_dir = lite_rim_dir;
	vec3 rim = lite_rim;
	vec3 amb = lite_ambient;
	vec3 high = lite_sky_high;
	vec3 low = lite_sky_low;
	vec3 lamp = lite_lamp;
	if (inv_view[3].y > 500.0) {        // portraits and icons stand 1000 units up, in a studio
		sun_dir = vec3(0.46, 0.56, 0.69);
		sun = vec3(1.9, 1.7, 1.45);
		rim_dir = vec3(-0.6, 0.35, -0.72);
		rim = vec3(0.6, 1.0, 1.5);
		amb = vec3(0.36, 0.36, 0.5);
		high = vec3(0.75, 0.85, 1.0);
		low = vec3(0.4, 0.36, 0.45);
		lamp = vec3(0.0);
	}
	rough = clamp(rough, 0.08, 1.0);
	float nl = dot(N, sun_dir);
	float day = clamp((nl + wrap) / (1.0 + wrap), 0.0, 1.0);
	vec3 light = sun * day + rim * clamp(dot(N, rim_dir), 0.0, 1.0) + amb * (0.78 + 0.22 * N.y) * ao;
	light += back / max(alb, vec3(0.05)) * sun * clamp(0.3 - nl * 0.7, 0.0, 1.0) * 0.25;
	vec3 to_lamp = lite_bear_a.xyz + vec3(0.0, 2.2, 2.4) - P;
	float far = clamp(1.0 - dot(to_lamp, to_lamp) / 30.0, 0.0, 1.0);
	light += lamp * far * far * clamp(dot(N, normalize(to_lamp)) * 0.8 + 0.2, 0.0, 1.0);

	vec3 f0 = mix(vec3(0.16 * spec * spec), alb, metal);
	vec3 H = normalize(sun_dir + V);
	float nh = clamp(dot(N, H), 0.0, 1.0);
	float lh = clamp(dot(sun_dir, H), 0.0, 1.0);
	float a2 = rough * rough * rough * rough;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float shine = min(a2 / (d * d * max(lh * lh, 0.1) * (rough * 4.0 + 2.0)), 12.0);
	vec3 glint = f0 * sun * shine * clamp(nl, 0.0, 1.0);

	vec3 R = reflect(-V, N);
	vec3 around = mix(low * 0.3, mix(low, high, smoothstep(0.1, 0.8, R.y)), smoothstep(-0.25 - rough * 0.5, 0.12 + rough * 0.5, R.y));
	float edge = pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 5.0);
	vec3 mirror = around * (f0 + (max(vec3(1.0 - rough), f0) - f0) * edge) * ao;
	return alb * (1.0 - metal) * light + glint + mirror + emission;
}

vec3 lite_bump(vec3 n, vec3 t, vec3 b, vec3 map, float depth) {
	vec2 m = map.xy * 2.0 - 1.0;
	float z = sqrt(max(1.0 - dot(m, m), 0.0));
	return normalize(mix(n, normalize(t * m.x + b * m.y + n * z), depth));
}

#define LITE(wrap) ALBEDO = lite_shade(ALBEDO, NORMAL, VIEW, VERTEX, INV_VIEW_MATRIX, ROUGHNESS, METALLIC, SPECULAR, AO, BACKLIGHT, EMISSION, wrap);
#define LITE_BUMP NORMAL = lite_bump(NORMAL, TANGENT, BINORMAL, NORMAL_MAP, NORMAL_MAP_DEPTH);
#else
#define LITE(wrap)
#define LITE_BUMP
#endif
