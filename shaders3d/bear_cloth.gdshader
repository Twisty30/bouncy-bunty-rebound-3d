// Woven cloth for the bears' hats, capes and cloaks: threads, a velvety sheen toward the edge
// and, for things that hang (hang = 1), a swing that grows with UV.y (0 shoulders, 1 hem).
shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_back;
#else
render_mode cull_back;
#endif
#include "lite.gdshaderinc"

uniform vec3 color : source_color = vec3(0.7, 0.15, 0.2);
uniform float threads = 190.0;          // per unit
uniform float weave = 0.5;              // how deep the threads are
uniform float velvet = 0.5;             // soft glow at grazing angles
uniform float ermine = 0.0;             // white fur with little black tails
uniform float hang = 0.0;
uniform vec3 sway = vec3(0.0);          // world space push, from code

varying vec3 obj;
varying vec3 obj_n;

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
	obj_n = NORMAL;
	if (hang > 0.0) {
		float w = UV.y * UV.y * hang;
		vec3 push = transpose(mat3(MODEL_MATRIX)) * sway;
		push.z = min(push.z, 0.25);                 // never through his own back
		float t = TIME * 3.0;
		float ripple = sin(VERTEX.x * 14.0 + t * 1.7 + UV.y * 3.0) * 0.5 + sin(VERTEX.y * 11.0 - t * 2.3 + VERTEX.x * 6.0) * 0.5;
		float wild = 0.012 + min(length(sway), 1.5) * 0.030;
		VERTEX += push * w * 0.30;
		VERTEX.y += abs(push.z) * w * 0.10;
		VERTEX += NORMAL * ripple * wild * w * (hang > 0.5 ? 1.0 : 0.0);
	}
}

void fragment() {
	vec3 an = abs(obj_n);
	vec2 p = an.y > max(an.x, an.z) ? obj.xz : (an.x > an.z ? obj.zy : obj.xy);
	p *= threads;
	float fade = clamp(1.4 - max(fwidth(p.x), fwidth(p.y)) * 1.1, 0.0, 1.0);
	vec2 c = floor(p);
	float over = mod(c.x + c.y, 2.0);
	vec2 f = fract(p) - 0.5;
	float thread = mix(1.0 - 3.2 * f.x * f.x, 1.0 - 3.2 * f.y * f.y, over);
	float mottled = noise(obj * 34.0);
	float soft = noise(obj * 9.0);
	vec3 col = color * mix(0.86, 1.10, soft) * mix(0.93, 1.05, mottled);
	col *= mix(1.0, mix(0.62, 1.12, thread), weave * fade);
	if (ermine > 0.0) {
		vec3 q = obj * vec3(15.0, 11.0, 15.0);
		vec3 cell = floor(q);
		vec3 mid = vec3(hash(cell), hash(cell + 7.0), hash(cell + 13.0)) * 0.5 + 0.25;
		float tail = smoothstep(0.30, 0.16, length((fract(q) - mid) * vec3(1.3, 0.7, 1.3)));
		col = mix(col, vec3(0.03, 0.022, 0.02), tail * step(0.45, hash(cell + 3.0)));
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = col * (1.0 + velvet * fres * 1.6);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(mix(vec3(f.x, f.y, 0.0), vec3(f.y, f.x, 0.0), over), 0.0)).xyz * weave * fade * 0.35);
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	LITE(0.00)
}
