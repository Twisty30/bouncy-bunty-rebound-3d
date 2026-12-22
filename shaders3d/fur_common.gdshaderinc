// Fur colour shared by fur.gdshader (the hairs) and fur_skin.gdshader (the solid skin under
// them): the shop's recolouring, same maths as the 2D game's skin.gdshader.
uniform float hue = 0.0;
uniform float sat = 1.0;
uniform float val = 1.0;
uniform float rainbow = 0.0;
uniform vec3 tint = vec3(1.0);          // multiplies the finished colour, may go over 1
uniform float flash = 0.0;              // hit: all white
uniform float star = 0.0;               // power star: rainbow sheen

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1.0e-10)), d / (q.x + 1.0e-10), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

// c: painted colour (sRGB), y: world height, now: TIME
vec3 fur_colour(vec3 c, float y, float now) {
	vec3 h = rgb2hsv(c);
	h.x = fract(h.x + hue + rainbow * (now * 0.35 - y * 0.55));
	h.y = clamp(h.y * sat, 0.0, 1.0);
	h.z = clamp(h.z * val, 0.0, 1.0);
	return to_linear(clamp(hsv2rgb(h) * tint, vec3(0.0), vec3(1.0)));
}
