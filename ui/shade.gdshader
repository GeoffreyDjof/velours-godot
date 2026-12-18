shader_type canvas_item;

uniform bool menu = false;

void fragment() {
	float edge = smoothstep(0.20, 0.75, length(UV - 0.5));
	float falloff = menu ? 1.0 - smoothstep(0.19, 0.68, UV.x) : smoothstep(0.53, 0.89, UV.y);
	float shade = 0.09 + 0.73 * falloff + 0.14 * edge;
	COLOR = vec4(0.024, 0.078, 0.099, shade * COLOR.a);
}
