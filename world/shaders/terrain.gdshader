shader_type spatial;
render_mode specular_disabled;

uniform vec3 orchard : source_color = vec3(0.514, 0.608, 0.380);
uniform vec3 wheat : source_color = vec3(0.855, 0.718, 0.420);
uniform vec3 clay : source_color = vec3(0.81, 0.647, 0.448);
uniform sampler2D shade : filter_linear, repeat_disable;
uniform sampler2D wear : filter_linear, repeat_disable;
uniform vec4 shelter = vec4(0., 0., 1., 1.);
uniform bool moonlight;
varying vec2 pos;

#include "res://look/paint.gdshaderinc"

void vertex() {
	pos = VERTEX.xz;
}

void fragment() {
	float patch = wash(pos * 0.24);
	float fleck = wash(pos * 2.8);
	float grain = wash(pos * 34.0);
	float strokes = wash(pos * vec2(7., 16.) + patch * 2.);
	float detail = patch * 0.37 + fleck * 0.32 + strokes * 0.20 + grain * 0.11;
	float field = smoothstep(7., 13., pos.x + 3.5 * (patch - 0.5));
	vec3 plants = mix(orchard, wheat, field) * mix(0.31, 1.53, detail);
	float verge = smoothstep(-0.43, 0.34, UV.x + (detail - 0.5) * 1.68);
	float path = texture(wear, pos / vec2(120., 80.) + 0.5).r;
	verge *= 1. - smoothstep(0.13, 0.91, path + (detail - 0.5) * 0.21);
	vec3 soil = mix(clay * vec3(0.65, 0.51, 0.56), clay * vec3(1.35, 1.41, 1.46), detail);
	soil += 0.15 * smoothstep(0.76, 0.91, strokes) * fleck;
	float shadow = texture(shade, pos / vec2(120., 80.) + 0.5).r;
	float radius = length((pos - shelter.xy) / shelter.zw);
	float damp = 1. - smoothstep(0.52, 1., radius + (fleck - 0.5) * 0.16);
	if (moonlight) {
		soil = mix(soil, vec3(0.88, 0.78, 0.68), 0.81 * (1. - damp));
		// Reflet diffus de la lune sur la craie à découvert, atténué sous les arbres.
		EMISSION = vec3(0.046, 0.050, 0.059) * (1. - verge) * (1. - shadow) * (1. - damp);
	}
	soil *= mix(vec3(1.), vec3(0.36, 0.30, 0.25), damp);
	ALBEDO = mix(soil, plants, verge) * mix(vec3(1.), vec3(0.38, 0.48, 0.54), shadow);
	ROUGHNESS = 1.;
}
