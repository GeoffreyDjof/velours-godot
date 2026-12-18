shader_type spatial;
render_mode specular_disabled;
#include "res://look/paint.gdshaderinc"
varying vec3 local;
varying float top;

void vertex() {
	local = VERTEX;
	top = abs(NORMAL.y);
}

void fragment() {
	vec2 p = vec2(local.x + local.z, local.y + local.z * 0.065);
	float loose = wash(p * vec2(4., 15.));
	float fibers = wash(p * vec2(11., 160.) + loose * 3.);
	float cut = wash(local.xz * vec2(21., 165.));
	float stroke = mix(fibers, cut, top * 0.4);
	ALBEDO = mix(vec3(0.28, 0.12, 0.036), vec3(1., 0.63, 0.13), stroke * 0.80 + loose * 0.20);
	ROUGHNESS = 1.;
}
