shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

uniform float evening;
varying float brightness;

void vertex() {
	vec3 pos = MODEL_MATRIX[3].xyz;
	float phase = dot(pos, vec3(7.23, 8.13, 1.7));
	float t = TIME * 0.57 + phase;
	float d = distance(pos, CAMERA_POSITION_WORLD);
	float pulse = 0.5 + 0.5 * sin(t * 3.17);
	brightness = (1. - smoothstep(7., 17., d)) * smoothstep(0.8, 2., d) * pulse * pulse;
	pos += vec3(cos(t), sin(t * 1.3), sin(t)) * vec3(0.29, 0.18, 0.25);
	vec4 view = VIEW_MATRIX * vec4(pos, 1.);
	view.xy += VERTEX.xy * (0.5 + evening);
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float r = length(UV - 0.5);
	ALBEDO = vec3(1., 0.76, 0.28) * (1. + 2. * evening);
	ALPHA = brightness * (1. - smoothstep(0., 0.15, r) + 0.18 * (1. - smoothstep(0., 0.5, r)));
}
