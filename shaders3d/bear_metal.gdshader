// Worn metal for crowns, buckles, the iron mask and armour: fine scratches, duller patches and
// a bit of grime, all from the object's own coordinates so nothing needs unwrapping.
shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded;
#endif
#include "lite.gdshaderinc"

uniform vec3 color : source_color = vec3(0.95, 0.70, 0.22);
uniform float rough = 0.28;
uniform float wear = 0.5;               // 0 polished .. 1 battered
uniform float lift = 0.10;              // a touch of own light, so gold stays gold in the shade

varying vec3 obj;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	obj = VERTEX;
}

void fragment() {
	float big = noise(obj * 13.0) * 0.6 + noise(obj * 31.0) * 0.4;
	vec3 q = vec3(obj.x * 0.8 + obj.y * 0.6, obj.y * 0.8 - obj.x * 0.6, obj.z);
	float fade = clamp(1.3 - length(fwidth(obj)) * 90.0, 0.0, 1.0);
	float scratch = smoothstep(0.70, 0.95, noise(q * vec3(16.0, 420.0, 16.0))) + smoothstep(0.74, 0.96, noise(q.yxz * vec3(23.0, 380.0, 23.0)));
	scratch *= fade * wear;
	float dents = noise(obj * 24.0);
	ALBEDO = color * mix(1.0, mix(0.55, 1.12, big), wear) + color * scratch * 0.35;
	METALLIC = 0.88 - 0.35 * wear * smoothstep(0.55, 0.25, big);
	ROUGHNESS = clamp(rough + (big - 0.45) * 0.35 * wear + scratch * 0.18, 0.06, 0.95);
	vec3 slope = vec3(dFdx(dents), dFdy(dents), 0.0) / max(length(fwidth(obj)), 0.0005);
	NORMAL = normalize(NORMAL - slope * 0.0035 * wear);
	EMISSION = color * vec3(1.0, 0.86, 0.60) * lift * (0.6 + 0.4 * NORMAL.y);
	LITE(0.00)
}
