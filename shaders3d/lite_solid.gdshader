shader_type spatial;
// Plain solid material for browsers and phones, see lite.gdshaderinc and world3d/lite.gd.
render_mode unshaded;
#include "lite.gdshaderinc"
uniform vec3 albedo : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform float glow_tex = 0.0;           // how much the picture itself shines
uniform float rough = 0.6;
uniform float metal = 0.0;

void fragment() {
	vec3 pic = texture(albedo_tex, UV).rgb;
	ALBEDO = albedo * pic;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
	EMISSION = glow + pic * glow_tex;
	LITE(0.0)
}
