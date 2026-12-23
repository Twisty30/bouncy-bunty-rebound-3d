shader_type spatial;
// The ground you walk on, and the hills behind. Three layers mapped straight from world space
// (no UVs, so any tile layout works): the top (grass, sand, snow...) spills over the edge, the
// side (soil) sits under it and turns to rock further down. COLOR.r = how far below the
// surface (0 .. 1 = 4 units), COLOR.g = baked shade.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled;      // quicker to build; sky light is added below
#else
render_mode diffuse_burley, specular_schlick_ggx;
#endif

uniform sampler2D top_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D top_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D top_o : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D side_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D side_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D side_o : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D deep_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D deep_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D deep_o : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 top_tint = vec3(1.0);
uniform vec3 side_tint = vec3(1.0);
uniform float side_soft = 0.0;       // 1 = flatten the pattern of the side texture
uniform float cap = 0.34;            // how far the top layer spills down the side, in units
uniform float deep_at = 1.7;         // where soil turns to rock
uniform float tex_scale = 0.3;
uniform float wet = 0.0;
uniform float sparkle = 0.0;
uniform float glow_low = 0.0;        // lava light creeping up from below
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
global uniform vec4 lite_bear_a;     // where the bears are, for the round shadow under their feet
global uniform vec4 lite_bear_b;
global uniform vec3 lite_lamp;
global uniform vec3 lite_ambient;
global uniform vec3 lite_sky_low;
global uniform vec4 lite_bear_c;

float under_bear(vec4 bear, vec3 at) {
	float gap = bear.y - at.y;
	return smoothstep(0.55, 0.1, distance(bear.xz, at.xz)) * step(-0.3, gap) * (1.0 - clamp(gap / 9.0, 0.0, 0.7));
}
#endif
uniform bool hills = false;          // landscape mode: top or side by slope

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

struct Layer { vec3 alb; vec3 nrm; vec3 orm; };

Layer pick(sampler2D a, sampler2D n, sampler2D o, vec2 uv, vec2 dx, vec2 dy, vec3 uax, vec3 vax, vec3 base) {
	Layer l;
	l.alb = textureGrad(a, uv, dx, dy).rgb;
	vec2 t = textureGrad(n, uv, dx, dy).xy * 2.0 - 1.0;
	l.nrm = normalize(base + uax * t.x + vax * t.y);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	l.orm = vec3(1.0, 0.85, 0.5);     // three pictures less to look up
#else
	l.orm = textureGrad(o, uv, dx, dy).rgb;
#endif
	return l;
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 an = abs(n);
	vec3 px = dFdx(wpos);
	vec3 py = dFdy(wpos);
	vec2 uv;
	vec2 dx;
	vec2 dy;
	vec3 uax;
	vec3 vax;
	if (an.y > max(an.x, an.z)) {
		uv = wpos.xz; dx = px.xz; dy = py.xz; uax = vec3(1, 0, 0); vax = vec3(0, 0, -1);
	} else if (an.z > an.x) {
		uv = vec2(wpos.x, -wpos.y); dx = vec2(px.x, -px.y); dy = vec2(py.x, -py.y); uax = vec3(1, 0, 0); vax = vec3(0, 1, 0);
	} else {
		uv = vec2(wpos.z, -wpos.y); dx = vec2(px.z, -px.y); dy = vec2(py.z, -py.y); uax = vec3(0, 0, 1); vax = vec3(0, 1, 0);
	}
	uv *= tex_scale; dx *= tex_scale; dy *= tex_scale;
	float macro = texture(noise_tex, wpos.xz * 0.021 + wpos.yy * 0.013).r;
	float fine = texture(noise_tex, uv * 1.3).a;
	Layer top = pick(top_a, top_n, top_o, uv, dx, dy, uax, vax, n);
	Layer side = pick(side_a, side_n, side_o, uv, dx, dy, uax, vax, n);
	Layer deep = pick(deep_a, deep_n, deep_o, uv * 0.72 + 0.37, dx * 0.72, dy * 0.72, uax, vax, n);
	top.alb *= top_tint * mix(0.72, 1.25, macro);
	// a second, much larger sample hides the repeat of the tile
	top.alb *= mix(0.75, 1.3, texture(noise_tex, wpos.xz * 0.0065 + 0.4).r);
	side.alb = mix(side.alb, textureLod(side_a, uv, 7.0).rgb, side_soft) * side_tint;
	deep.alb *= mix(vec3(1.0), side_tint, 0.5);

	float down = COLOR.r * 4.0;
	float k_top;
	float k_deep;
	if (hills) {
		float slope = n.y + (fine - 0.5) * 0.25 + (macro - 0.5) * 0.2;
		k_top = smoothstep(0.62, 0.78, slope);
		k_deep = smoothstep(0.4, 0.7, macro);
	} else {
		// ragged edge: noise at two scales plus the height maps, so it frays like real turf
		float edge = cap * (0.55 + 0.9 * texture(noise_tex, vec2(wpos.x * 0.17 + wpos.z * 0.11, 0.3)).r)
			+ (fine - 0.5) * 0.2 + (top.orm.b - side.orm.b) * 0.12;
		k_top = 1.0 - smoothstep(edge - 0.035, edge + 0.035, down);
		k_deep = smoothstep(-0.35, 0.35, down - deep_at + (macro - 0.5) * 1.6 + (deep.orm.b - side.orm.b) * 0.8);
	}
	vec3 alb = mix(side.alb, deep.alb, k_deep);
	vec3 nrm = mix(side.nrm, deep.nrm, k_deep);
	vec3 orm = mix(side.orm, deep.orm, k_deep);
	// the top layer throws a soft contact shadow on what is under it
	float under = hills ? 1.0 : mix(0.5, 1.0, smoothstep(0.0, 0.3, down - cap));
	alb *= mix(under, 1.0, k_top);
	alb = mix(alb, top.alb, k_top);
	nrm = normalize(mix(nrm, top.nrm, k_top));
	orm = mix(orm, top.orm, k_top);

	float shade = COLOR.g;
	ALBEDO = alb * mix(0.55, 1.0, shade) * (1.0 - 0.28 * wet);
	ROUGHNESS = clamp(orm.g * mix(1.0, 0.42, wet * (0.45 + 0.55 * n.y) * smoothstep(0.35, 0.65, macro + 0.15)), 0.05, 1.0);
	SPECULAR = mix(0.4, 0.6, wet);
	AO = orm.r * mix(0.6, 1.0, shade);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (!hills && n.y > 0.5) {
		ALBEDO *= 1.0 - 0.6 * max(under_bear(lite_bear_a, wpos), max(under_bear(lite_bear_b, wpos), under_bear(lite_bear_c, wpos)));
	}
#endif
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	EMISSION += ALBEDO * lite_ambient * (0.75 + 0.25 * nrm.y) * AO;
	EMISSION += lite_sky_low * wet * 0.35 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * (0.4 + macro);
	vec3 to_lamp = lite_bear_a.xyz + vec3(0.0, 2.2, 2.4) - wpos;
	float lit = clamp(1.0 - dot(to_lamp, to_lamp) / 30.0, 0.0, 1.0);
	EMISSION += ALBEDO * lite_lamp * lit * lit * clamp(dot(nrm, normalize(to_lamp)), 0.0, 1.0);
#endif
	if (sparkle > 0.0) {
		// snow crystals catch the light as the camera moves
		float g = texture(noise_tex, uv * 9.0 + VIEW.xy * 0.35).a * texture(noise_tex, uv * 13.0 - VIEW.yx * 0.3).a;
		EMISSION += vec3(0.85, 0.95, 1.0) * smoothstep(0.62, 0.8, g) * sparkle * k_top;
	}
	if (glow_low > 0.0) {
		float g = clamp(1.0 - (wpos.y + 6.0) / 5.0, 0.0, 1.0);
		EMISSION += vec3(1.0, 0.23, 0.04) * g * g * g * glow_low * (0.55 + 0.45 * (1.0 - orm.r));
	}
}
