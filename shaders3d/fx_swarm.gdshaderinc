// Particles without a particle system: every piece works out where it is from its age alone.
// CUSTOM0 = random direction on a sphere + rank 0..1, CUSTOM1 = four random numbers.

#include "res://shaders3d/fx_common.gdshaderinc"

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 move = vec4(1.0, 2.0, 2.0, 0.0);    // slowest, fastest, drag, pull up (+) or down (-)
PER_OBJECT vec4 aim = vec4(0.0, 1.0, 0.0, 1.0);     // direction, spread (0 = straight, 1 = all around)
PER_OBJECT vec4 area = vec4(0.1, 0.1, 0.1, 0.0);    // birth box, shape: 0 blob 1 ring 2 shell 3 line along +x
PER_OBJECT vec4 size = vec4(0.3, 0.6, 0.4, 0.5);    // first radius, last radius, randomness, share of the pieces used
PER_OBJECT vec4 extra = vec4(0.0);                  // birth spread in seconds, swirl, radial (-1..1), flags
// flags: 1 loop, 2 swirl around z (else y), 4 stay above the floor, 8 bounce on the floor

struct Piece {
	vec3 pos;      // world
	vec3 vel;      // world
	float age;
	float k;       // 0..1 of its life
	float on;
	vec4 r;
	float unit;    // world scale of the effect
};

bool flag(int bit) {
	return (int(extra.w + 0.5) & bit) != 0;
}

Piece swarm(vec4 c0, vec4 c1, mat4 model) {
	Piece b;
	vec4 r = fract(c1 + clock.w * vec4(0.618, 0.381, 0.754, 0.569));
	b.unit = length(model[1].xyz);
	float a;
	float life;
	b.on = step(c0.w, size.w);
	vec3 rd = c0.xyz;
	if (flag(1)) {
		life = clock.y * mix(0.65, 1.0, r.z);
		float turn = clock.x / life + r.w;
		a = fract(turn) * life;
		r = fract(r + floor(turn) * vec4(0.618, 0.754, 0.569, 0.0));
		rd = normalize(rd + (vec3(r.x, r.y, r.z) - 0.5) * 1.3);
	} else {
		float when = area.w > 2.5 ? r.x : r.w;
		life = max(clock.y - extra.x, 0.01) * mix(0.55, 1.0, r.z);
		a = clock.x - when * extra.x;
		b.on *= step(0.0, a) * step(a, life);
		a = clamp(a, 0.0, life);
	}
	b.age = a;
	b.k = a / life;
	vec3 p0;
	if (area.w < 0.5) {
		p0 = rd * pow(r.x, 0.4) * area.xyz;
	} else if (area.w < 1.5) {
		vec2 c = normalize(rd.xz + vec2(0.0001));
		p0 = vec3(c.x * area.x, (r.x * 2.0 - 1.0) * area.y, c.y * area.z);
	} else if (area.w < 2.5) {
		p0 = rd * area.xyz;
	} else {
		p0 = vec3(r.x * area.x, rd.y * area.y, rd.z * area.z);
	}
	vec3 d = normalize(mix(aim.xyz, rd, aim.w) + vec3(0.0001));
	d = normalize(mix(d, normalize(p0 + vec3(0.0001)) * sign(extra.z), abs(extra.z)) + vec3(0.00001));
	float sp = mix(move.x, move.y, r.y) * mix(0.35, 1.0, clock.z);
	float drag = move.z;
	float slow = drag > 0.001 ? exp(-drag * a) : 1.0;
	float path = drag > 0.001 ? (1.0 - slow) / drag : a;
	float fall = drag > 0.001 ? (a - path) / drag : 0.5 * a * a;
	vec3 p = p0 + d * sp * path;
	vec3 v = d * sp * slow;
	if (abs(extra.y) > 0.001) {
		float w = extra.y * a;
		float cs = cos(w), sn = sin(w);
		if (flag(2)) {
			p.xy = mat2(vec2(cs, sn), vec2(-sn, cs)) * p.xy;
			v.xy = mat2(vec2(cs, sn), vec2(-sn, cs)) * v.xy + vec2(-p.y, p.x) * extra.y;
		} else {
			p.xz = mat2(vec2(cs, sn), vec2(-sn, cs)) * p.xz;
			v.xz = mat2(vec2(cs, sn), vec2(-sn, cs)) * v.xz + vec2(-p.z, p.x) * extra.y;
		}
	}
	b.pos = (model * vec4(p, 1.0)).xyz;
	b.vel = mat3(model) * v;
	float ground = model[3].y;
	if (flag(8) && move.w < -0.001) {
		// throw, hit the floor, two smaller hops, rest
		float g = -move.w * b.unit;
		float y0 = max(b.pos.y - ground, 0.0) - (mat3(model) * (d * sp * path)).y;
		y0 = max(y0, 0.0);
		float vy = (mat3(model) * (d * sp)).y;
		float t1 = (vy + sqrt(vy * vy + 2.0 * g * y0)) / g;
		float hit = 0.42 * abs(vy - g * t1);
		float t2 = 2.0 * hit / g;
		float t3 = t2 * 0.4;
		float s;
		if (a < t1) {
			b.pos.y = ground + y0 + vy * a - 0.5 * g * a * a;
			b.vel.y = vy - g * a;
			s = a;
		} else if (a < t1 + t2) {
			float q = a - t1;
			b.pos.y = ground + hit * q - 0.5 * g * q * q;
			b.vel.y = hit - g * q;
			s = t1 + q * 0.55;
		} else {
			float q = min(a - t1 - t2, t3);
			b.pos.y = ground + hit * 0.4 * q - 0.5 * g * q * q;
			b.vel.y = 0.0;
			s = t1 + t2 * 0.55 + q * 0.3;
		}
		vec3 flat_v = mat3(model) * (d * sp);
		vec3 at = (model * vec4(p0, 1.0)).xyz;
		float reach = drag > 0.001 ? (1.0 - exp(-drag * s)) / drag : s;
		b.pos.x = at.x + flat_v.x * reach;
		b.pos.z = at.z + flat_v.z * reach;
		b.age = s;       // spinning stops when it rests
	} else {
		b.pos.y += move.w * fall * b.unit;
		b.vel.y += move.w * path * b.unit;
		if (flag(4)) {
			b.pos.y = max(b.pos.y, ground + 0.02);
		}
	}
	b.r = r;
	return b;
}
