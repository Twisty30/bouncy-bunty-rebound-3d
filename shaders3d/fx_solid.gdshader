shader_type spatial;
// Shiny enamel for solid pop-up shapes: the "!" mark, dizzy stars, the POW burst, LEVEL UP letters.
// The back shell (vertex colour black) makes the dark outline.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, cull_disabled;
#else
render_mode cull_disabled;
#endif
#include "lite.gdshaderinc"

#include "res://shaders3d/fx_common.gdshaderinc"

#include "res://shaders3d/per_object.gdshaderinc"
PER_OBJECT vec4 col_a = vec4(1.0, 0.78, 0.12, 0.45);  // top colour, own light
PER_OBJECT vec4 col_b = vec4(1.0, 0.45, 0.04, 0.22);  // bottom colour, roughness
PER_OBJECT vec4 span = vec4(-0.5, 0.5, 0.0, 0.0);     // from and to height of the colour blend; radial instead; metal

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = n;
	float g = span.z > 0.5 && span.z < 1.5 ? length(spot.xy) : spot.y;
	float v = smoothstep(span.x, span.y, g);
	vec3 c = mix(col_b.rgb, col_a.rgb, v) * tint.rgb;
	float dark = 1.0 - COLOR.r;
	c = mix(c, c * vec3(0.16, 0.07, 0.05), dark);
	float rim = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = clamp(c * c * 0.85, 0.0, 1.0);      // deep toy-plastic colours that survive full sun
	EMISSION = c * c * col_a.a * (1.0 - dark) * (1.0 + rim * 1.2);
	ROUGHNESS = col_b.a;
	METALLIC = span.w * (1.0 - dark);
	SPECULAR = 0.6;
	LITE(0.00)
}
