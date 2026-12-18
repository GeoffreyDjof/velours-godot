shader_type spatial;
render_mode specular_disabled;
#include "res://look/paint.gdshaderinc"
uniform sampler2D palette : source_color, filter_linear_mipmap;
uniform vec3 lime : source_color = vec3(0.953, 0.886, 0.749);
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	vec3 original = texture(palette, UV).rgb;
	// Le nuancier du cottage réserve les beiges clairs à l'enduit.
	float plaster = smoothstep(0.23, 0.30, original.g);
	vec2 wall = vec2(pos.x + pos.z, pos.y);
	float stain = wash(wall * 2.7) * 0.65 + wash(wall * 12.) * 0.35;
	float grain = wash(wall * vec2(21., 1.2) + stain);
	vec3 timber = mix(original, vec3(0.24, 0.108, 0.064), 0.21) * (0.82 + grain * 0.46);
	vec3 chalk = lime * (0.77 + stain * 0.4 + wash(wall * 62.) * 0.06);
	ALBEDO = mix(timber, chalk, plaster) * mix(vec3(0.52, 0.54, 0.67), vec3(1.), smoothstep(0., 0.65, pos.y));
	ROUGHNESS = 1.;
}
