shader_type sky;
// Sky for every world: gradient, sun or moon, stars and drifting cumulus clouds lit from the
// sun's side. `flash` lights the clouds up from inside during a thunderstorm.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// no half resolution pass on browsers and phones: the clouds are drawn along with the rest
#else
render_mode use_half_res_pass;
#endif

uniform vec3 sky_top : source_color = vec3(0.1, 0.3, 0.7);
uniform vec3 sky_low : source_color = vec3(0.4, 0.7, 1.0);
uniform vec3 haze : source_color = vec3(0.8, 0.9, 1.0);
uniform vec3 cloud : source_color = vec3(1.0);
uniform vec3 cloud_dark : source_color = vec3(0.6, 0.7, 0.85);
uniform float cover = 0.5;
uniform float stars = 0.0;
uniform float moon = 0.0;
uniform float flash = 0.0;
uniform float drift = 0.004;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

float puff(vec2 p) {
	float a = textureLod(noise_tex, p, 0.0).r;
	float b = textureLod(noise_tex, p * 2.7 + 0.31, 0.0).g;
	float c = textureLod(noise_tex, p * 6.1 + 0.77, 0.0).a;
	return a * 0.62 + (1.0 - b) * 0.27 + c * 0.11;
}

vec4 clouds(vec3 d) {
	float el = d.y;
	vec2 p = vec2(atan(d.x, -d.z) * 0.62, el * 1.75);
	p.x += TIME * drift;
	// towering near the horizon, thinning out higher up; flat bases come from the el term
	float band = smoothstep(-0.03, 0.07, el) * (1.0 - smoothstep(0.4, 0.95, el) * 0.7);
	float n = puff(p);
	float edge = mix(0.8, 0.36, cover);
	float dens = smoothstep(edge, edge + 0.16, n * (0.55 + 0.45 * band));
	vec2 sun_step = vec2(LIGHT0_DIRECTION.x * 0.02, 0.03);
	float lit = clamp((n - puff(p + sun_step)) * 5.0 + 0.55, 0.0, 1.0);
	lit = mix(lit, 1.0, 0.25 * (1.0 - dens));
	vec3 col = mix(cloud_dark, cloud, lit);
	col = mix(col, haze, 1.0 - smoothstep(0.0, 0.22, el));
	return vec4(col, dens * band);
}

void sky() {
	vec3 d = EYEDIR;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	if (AT_HALF_RES_PASS) {
		vec4 c = clouds(d);
		COLOR = c.rgb;
		ALPHA = c.a;
	} else
#endif
	{
		float el = d.y;
		vec3 col = mix(sky_low, sky_top, smoothstep(0.02, 0.62, el));
		col = mix(haze, col, smoothstep(-0.05, 0.2, el));
		if (el < 0.0) {
			col = haze * mix(1.0, 0.75, clamp(-el * 3.0, 0.0, 1.0));
		}
		if (stars > 0.0 && el > 0.0) {
			vec2 g = vec2(atan(d.x, -d.z) * 60.0, el * 70.0);
			vec2 id = floor(g);
			float r = fract(sin(dot(id, vec2(12.98, 78.23))) * 43758.5);
			vec2 off = fract(g) - 0.5 - (vec2(fract(r * 91.7), fract(r * 37.3)) - 0.5) * 0.6;
			float tw = 0.6 + 0.4 * sin(TIME * (1.0 + r * 3.0) + r * 40.0);
			col += stars * step(0.86, r) * smoothstep(0.13, 0.0, length(off)) * tw * vec3(1.0, 0.92, 0.85) * smoothstep(0.02, 0.3, el);
		}
		if (LIGHT0_ENABLED && moon < 0.5) {
			float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
			col += LIGHT0_COLOR * (pow(s, 900.0) * 6.0 + pow(s, 12.0) * 0.22);
		}
		if (moon > 0.0) {
			vec3 md = normalize(vec3(0.34, 0.2, -1.0));
			float s = dot(d, md);
			float disc = smoothstep(0.99845, 0.9986, s);
			float crater = textureLod(noise_tex, d.xy * 5.0, 0.0).r * 0.35 + 0.7;
			col = mix(col, vec3(1.0, 0.9, 0.78) * crater * 1.7, disc * moon);
			col += moon * vec3(1.0, 0.6, 0.45) * pow(max(s, 0.0), 260.0) * 0.55;
		}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec4 c = AT_CUBEMAP_PASS ? vec4(0.0) : clouds(d);
#else
		vec4 c = HALF_RES_COLOR;
#endif
		vec3 cl = c.rgb * (1.0 + flash * 2.5) + flash * vec3(0.4, 0.45, 0.7) * c.a;
		if (AT_CUBEMAP_PASS) {
			c = vec4(cloud * 0.8, 0.0);
			cl = c.rgb;
		}
		COLOR = mix(col + flash * vec3(0.08, 0.1, 0.2), cl, c.a);
	}
}
