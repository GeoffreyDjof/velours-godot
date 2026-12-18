shader_type spatial;
render_mode specular_disabled;
#include "paint.gdshaderinc"

uniform vec3 tint : source_color;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = vec2(local.x + local.z, local.y);
	float knot = wash(p * vec2(9., 3.));
	float fibers = wash(p * vec2(49., 4.) + knot * 2.);
	ALBEDO = tint * (0.65 + knot * 0.39 + fibers * 0.36);
	ROUGHNESS = 1.;
}
