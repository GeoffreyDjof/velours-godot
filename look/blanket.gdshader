shader_type spatial;
render_mode specular_disabled;
#include "paint.gdshaderinc"

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = vec2(local.x, local.z - local.y);
	float line = 1. - smoothstep(0.001, 0.003, abs(fract((p.x + 0.022) * 5.) - 0.5) * 0.2);
	float check = step(0.5, fract(p.x * 6.)) + step(0.5, fract(p.y * 6.));
	vec3 thread = mix(vec3(0.055, 0.17, 0.27), vec3(0.25, 0.51, 0.55), check * 0.4);
	float stitch = step(0.42, fract(p.y * 34.)) * line;
	ALBEDO = mix(thread, vec3(0.92, 0.72, 0.46), stitch) * (0.89 + 0.22 * wash(p * vec2(158., 77.)));
	ROUGHNESS = 1.;
}
