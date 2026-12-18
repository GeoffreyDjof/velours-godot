shader_type canvas_item;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 warmth = vec2(0.5, 0.42);
uniform float sleep : hint_range(0.0, 1.0);

void fragment() {
	vec2 p = (SCREEN_UV - vec2(0.5)) * vec2(1.05, 1.48);
	float edge = smoothstep(0.14, 0.75, length(p));
	float breath = 0.5 + 0.5 * sin(TIME * 2.45);
	float blur = 1.65 + 2.4 * edge + breath * 0.35;
	vec3 fur = textureLod(scene, SCREEN_UV, blur).rgb;
	vec2 d = (SCREEN_UV - warmth) * vec2(1.7, 1.0);
	float glow = exp(-dot(d,d) * 9.0);
	vec3 amber = vec3(1.0, 0.46, 0.16);
	vec3 milk = fur * vec3(1.08, 0.86, 0.77) + amber * glow * (0.13 + breath * 0.04);
	COLOR = vec4(mix(milk, vec3(0.035, 0.014, 0.018), edge) * (1.0 - sleep), 1.0);
}
