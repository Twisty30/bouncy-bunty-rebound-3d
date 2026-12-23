shader_type spatial;
// Things that burst out of the floor: stone spikes, ice, thorny vines. Every spike in the mesh knows
// its own foot (CUSTOM0) and its turn (CUSTOM1), shoots up past its height, settles, and sinks or
// crumbles at the end.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back;
#endif
#include "lite.gdshaderinc"

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 col_a = vec4(0.62, 0.42, 0.24, 0.85); // tip colour, roughness
PER_OBJECT vec4 col_b = vec4(0.26, 0.16, 0.10, 0.0);  // foot colour, inner light
PER_OBJECT vec4 rise = vec4(0.05, 0.30, 0.10, 0.30);  // first delay, spread of delays, time to shoot up, time to go away (seconds)
PER_OBJECT vec4 look = vec4(0.0, 0.0, 0.0, 0.0);      // 0 stone 1 ice 2 thorn; bulge before bursting; -; -

varying vec3 spot;
varying float high;
varying float fresh;

void vertex() {
	if (clock.y <= 0.0) {
		// already out and flying (the ice lance): nothing grows, "high" runs along x
		spot = VERTEX;
		high = clamp(1.0 + VERTEX.x / 1.42, 0.0, 1.0);
		fresh = 0.0;
		VERTEX *= clock.z;
	} else {
		vec3 foot = CUSTOM0.xyz;
		float order = CUSTOM1.x;
		float a = clock.x - rise.x - order * rise.y;
		float g = a < 0.0 ? 0.0 : ease_back(a / rise.z);
		float gone = smoothstep(clock.y - rise.w * mix(1.0, 0.7, CUSTOM1.y), clock.y - rise.w * 0.25 * CUSTOM1.y, clock.x);
		float peek = look.y * smoothstep(0.0, max(rise.x, 0.01), clock.x) * step(a, 0.0);
		float up = max(g, peek) * (1.0 - gone);
		vec3 v = VERTEX - foot;
		spot = VERTEX;
		high = clamp(v.y / max(CUSTOM1.z, 0.01), 0.0, 1.0);
		fresh = exp(-max(a, 0.0) * 5.0) * step(0.0, a);
		v.xz *= mix(0.55, 1.0, clamp(up, 0.0, 1.0)) * step(0.001, up) * (1.0 - gone * 0.6);
		v.y = v.y * up - (1.0 - min(up, 1.0)) * 0.05;
		VERTEX = foot + v;
	}
}

void fragment() {
	int mode = int(look.x + 0.5);
	vec3 n = normalize(NORMAL);
	vec3 view = normalize(VIEW);
	float g1 = texture(noise_tex, spot.xy * 0.55 + spot.z * 0.4).a;
	float g2 = texture(noise_tex, vec2(spot.x * 0.6 + spot.z * 0.5, spot.y * 0.25)).r;
	float rim = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 3.0);
	vec3 c;
	if (mode == 0) {
		float band = smoothstep(0.35, 0.65, texture(noise_tex, vec2(spot.x * 0.1, spot.y * 0.9 + g2 * 0.12)).r);
		c = mix(col_b.rgb, col_a.rgb, clamp(high * 0.9 + 0.1 + (g2 - 0.5) * 0.5, 0.0, 1.0));
		c *= 0.62 + 0.55 * g1 + 0.18 * band;
		c = mix(c, col_a.rgb * 1.5, smoothstep(0.75, 1.0, high) * 0.45);
		SPECULAR = 0.35;
		ROUGHNESS = col_a.a;
		EMISSION = vec3(0.0);
	} else if (mode == 1) {
		float vein = texture(noise_tex, spot.xy * 0.45 + spot.z * 0.7).b;
		c = mix(col_b.rgb, col_a.rgb, clamp(high * 0.8 + 0.25 * g2, 0.0, 1.0));
		c = mix(c, vec3(0.86, 0.96, 1.0), smoothstep(0.80, 1.05, high + g1 * 0.25) * 0.7);
		c = mix(c, vec3(0.95, 1.0, 1.0), smoothstep(0.86, 0.97, vein) * 0.5);
		float inside = 1.0 - rim;
		EMISSION = (col_b.rgb * (0.35 + 0.5 * inside * g2) + vec3(0.5, 0.85, 1.0) * rim * 0.7) * col_b.a
				+ vec3(0.20, 0.62, 1.0) * fresh * 0.75;
		SPECULAR = 0.9;
		ROUGHNESS = mix(0.06, 0.35, g1 * g1);
	} else {
		float leaf = smoothstep(0.55, 0.25, high);
		c = mix(col_a.rgb, col_b.rgb, leaf);
		c *= 0.65 + 0.6 * g1;
		c = mix(c, vec3(0.98, 0.93, 0.78), smoothstep(0.86, 1.0, high) * 0.8);
		SPECULAR = 0.4;
		ROUGHNESS = col_a.a;
		EMISSION = vec3(0.7, 1.0, 0.25) * fresh * 0.5;
	}
	ALBEDO = clamp(c * tint.rgb, 0.0, 1.0);
	AO = mix(0.45, 1.0, smoothstep(0.0, 0.35, high));
	RIM = mode == 1 ? 0.5 : 0.15;
	LITE(0.00)
}
