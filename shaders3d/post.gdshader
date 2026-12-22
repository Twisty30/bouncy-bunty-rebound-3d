shader_type canvas_item;
// See world3d/post.gd.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float hurt = 0.0;
uniform float hit = 0.0;
uniform float speed = 0.0;
uniform float heat = 0.0;
uniform float vignette = 0.17;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.0, 0.8));
	if (heat > 0.0) {
		float n = texture(noise_tex, uv * vec2(1.6, 0.9) + vec2(0.0, TIME * 0.11)).r - 0.5;
		uv += vec2(n, n * 0.5) * 0.0042 * heat * smoothstep(0.35, 0.8, UV.y);
	}
	vec3 col;
	float fringe = 0.0006 + hit * 0.007 + hurt * 0.004 + speed * 0.0022;
	if (speed > 0.02) {
		vec3 sum = vec3(0.0);
		for (int i = 0; i < 7; i++) {
			float k = 1.0 - speed * 0.05 * float(i) / 6.0 * smoothstep(0.12, 0.6, r);
			sum += texture(screen_tex, 0.5 + (uv - 0.5) * k).rgb;
		}
		col = sum / 7.0;
		col.r = mix(col.r, texture(screen_tex, uv + c * fringe).r, 0.5);
	} else {
		col.r = texture(screen_tex, uv + c * fringe * 2.0).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - c * fringe * 2.0).b;
	}
	col *= 1.0 - vignette * smoothstep(0.34, 0.78, r);
	col = mix(col, vec3(0.8, 0.03, 0.05), hurt * 0.55 * smoothstep(0.2, 0.7, r));
	COLOR = vec4(col, 1.0);
}
