shader_type spatial;
// Butterflies, birds and bats: small meshes whose wings really flap. COLOR.a says how far out on the
// wing a point is, COLOR.b which side; UV carries the pattern (see fx_meshes.gd).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled;
#else
render_mode cull_disabled;
#endif
#include "lite.gdshaderinc"

#include "res://shaders3d/fx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 col_a = vec4(0.12, 0.55, 1.0, 0.25);  // main colour, own light
PER_OBJECT vec4 col_b = vec4(0.03, 0.05, 0.16, 0.0);  // dark pattern colour, kind: 0 butterfly 1 bird 2 bat
PER_OBJECT vec4 col_c = vec4(1.0, 0.62, 0.15, 0.0);   // accent
PER_OBJECT vec4 flap = vec4(11.0, 1.1, 0.25, 0.0);    // beats (radians per second), swing, resting lift, glide (0..1)

varying vec2 pat;
varying float wing;
varying vec3 spot;

vec3 roll(vec3 v, float a) {
	float c = cos(a), s = sin(a);
	return vec3(v.x * c - v.y * s, v.x * s + v.y * c, v.z);
}

void vertex() {
	// the critter flies toward +Z in its own space, wings along X
	wing = COLOR.a;
	float side = COLOR.b * 2.0 - 1.0;
	pat = UV;
	spot = VERTEX;
	if (wing > 0.001) {
		float beat = clock.x * flap.x;
		float lag = wing * 0.9;
		float a = flap.z + flap.y * mix(sin(beat - lag * (col_b.a > 0.5 ? 1.0 : 0.25)), 0.15, flap.w);
		vec3 v = VERTEX;
		v.x *= side;
		vec3 n = NORMAL;
		n.x *= side;
		v = roll(v, a);
		n = roll(n, a);
		v.x *= side;
		n.x *= side;
		VERTEX = v;
		NORMAL = n;
	}
	VERTEX.y += sin(clock.x * flap.x + 1.4) * 0.05 * flap.y * (1.0 - flap.w);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = n;
	int kind = int(col_b.a + 0.5);
	vec3 c;
	float own = col_a.a;
	if (kind == 0) {
		if (wing > 0.001) {
			float r = pat.x;                   // 0 root .. 1 rim
			float veins = smoothstep(0.80, 0.97, abs(sin(pat.y * PI * 6.0)));
			c = mix(mix(col_a.rgb, vec3(1.0), 0.35), col_a.rgb * 0.8, smoothstep(0.0, 0.7, r));
			c = mix(c, col_b.rgb, veins * 0.55);
			float border = smoothstep(0.66, 0.74, r + 0.05 * sin(pat.y * 40.0));
			c = mix(c, col_b.rgb, border);
			vec2 dots = vec2(fract(pat.y * 9.0) - 0.5, (r - 0.86) * 5.0);
			float dotmask = 1.0 - smoothstep(0.18, 0.28, length(dots));
			c = mix(c, vec3(1.0), dotmask * 0.9);
			float eye = 1.0 - smoothstep(0.09, 0.12, length(vec2((pat.y - 0.12) * 1.2, r - 0.52)));
			c = mix(c, col_c.rgb, eye * COLOR.g);
			own *= 1.0 - border * 0.8 + dotmask;
		} else {
			c = col_b.rgb * 1.2;
			own = 0.0;
		}
	} else if (kind == 1) {
		float feather = texture(noise_tex, vec2(pat.x * 0.9, pat.y * 0.25)).a;
		if (wing > 0.001) {
			float rows = smoothstep(0.35, 0.65, abs(fract(pat.x * 5.0) - 0.5) * 2.0);
			c = mix(col_a.rgb, col_b.rgb, smoothstep(0.35, 0.95, pat.y) * 0.8);
			c *= 0.80 + 0.25 * rows + 0.2 * feather;
		} else {
			float belly = smoothstep(0.02, -0.03, spot.y - 0.02 + spot.z * 0.10);
			c = mix(col_a.rgb, col_c.rgb, belly * step(COLOR.g, 0.5));
			c = mix(c, vec3(1.0, 0.72, 0.12), step(0.75, COLOR.g));
			c = mix(c, vec3(0.01), step(COLOR.r, 0.25));
			c *= 0.85 + 0.3 * feather;
		}
	} else {
		float rib = smoothstep(0.80, 0.98, abs(sin(pat.y * PI * 3.0 + 0.1)));
		if (wing > 0.001) {
			c = mix(col_a.rgb, col_b.rgb, 0.35 + 0.5 * pat.x);
			c = mix(c, col_b.rgb * 0.6, rib * 0.8);
			BACKLIGHT = col_a.rgb * 0.7;
		} else {
			c = mix(col_a.rgb, col_c.rgb, smoothstep(0.02, 0.12, spot.z + spot.y * 0.5));
			c = mix(c, vec3(1.0, 0.95, 0.4) * 2.0, step(COLOR.r, 0.25));
			own = mix(own, 2.0, step(COLOR.r, 0.25));
		}
	}
	c *= tint.rgb;
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = c * own;
	ROUGHNESS = kind == 0 ? 0.45 : 0.75;
	// no real fading on solid things: they vanish in a fine dither instead
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (tint.a < 0.98 && grain > tint.a) {
		discard;
	}
	LITE(0.00)
}
