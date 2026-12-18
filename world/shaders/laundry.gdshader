shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "wind.gdshaderinc"

uniform vec3 fabric : source_color;
uniform bool stripes;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 breeze = wind(p.xz, TIME);
	VERTEX.z += UV.y * (breeze.x + 0.055 * sin(UV.x * 17.0 + TIME * 3.0));
	VERTEX.x += UV.y * breeze.y;
	VERTEX.y += UV.y * breeze.x * 0.18;
}

void fragment() {
	float edge = step(0.925, UV.y) - step(0.951, UV.y);
	float line = stripes ? step(0.65, fract(UV.y * 12.0)) : edge;
	ALBEDO = mix(fabric, vec3(0.10, 0.24, 0.35), line * 0.77);
	ROUGHNESS = 1.0;
}
