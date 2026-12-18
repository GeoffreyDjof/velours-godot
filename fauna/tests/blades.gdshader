shader_type spatial;
render_mode cull_disabled;

uniform vec3 wake = vec3(-15.0);
uniform float strength = 0.0;

void vertex() {
	float bend = smoothstep(0.0, 0.11, VERTEX.y);
	vec2 offset = VERTEX.xz - wake.xz;
	float pressure = (1.0 - smoothstep(0.05, 0.32, length(offset))) * strength;
	VERTEX.xz += offset * bend * pressure * 0.65;
	VERTEX.y *= 1.0 - pressure * 0.64;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
