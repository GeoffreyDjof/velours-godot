shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, depth_draw_never;
#include "paint.gdshaderinc"

uniform vec3 light_dir;
uniform vec3 lining : source_color;
uniform vec3 shade : source_color;
uniform float moon;
varying vec3 ray;

void vertex() {
	// À l'infini, y compris pour les plans sur trépied et la caméra du chat.
	ray = VERTEX;
	VERTEX += CAMERA_POSITION_WORLD;
}

float cloud(vec2 p) {
	return wash(p) * 0.58 + wash(p * 2.71) * 0.26 + wash(p * 6.43) * 0.12 + wash(p * 16.) * 0.04;
}

void fragment() {
	vec3 dir = normalize(ray);
	float altitude = max(dir.y, 0.);
	vec2 uv = dir.xz / (altitude + 0.19) * 2.65 + vec2(TIME * 0.008, 0.);
	float bank = cloud(uv);
	float feather = wash(uv * vec2(1.4, 4.) + 31.);
	float opacity = smoothstep(0.49, 0.62, bank);
	float sun = distance(dir, light_dir);
	float flash = exp(-sun * 4.);
	float edge = smoothstep(0.03, 0.19, bank - cloud(uv * 0.947));
	vec3 vapor = mix(shade, lining, clamp(0.2 + edge * 0.67 + feather * 0.38 + flash, 0., 1.));
	float alpha = (opacity * 0.87 + feather * 0.1) * smoothstep(0., 0.18, altitude);
	// Les astres sont fixes dans le ciel, indépendants du vent.
	vec2 cell = dir.xz / (altitude + 1.) * 155.;
	float star = smoothstep(0.982, 1., hash(floor(cell))) * (1. - smoothstep(0., 0.14, length(fract(cell) - 0.5)));
	float disc = 1. - smoothstep(0.031, 0.034, sun);
	float light = max(star * moon * (1. - alpha), disc);
	ALBEDO = mix(vapor, mix(vec3(5., 3.9, 2.), vec3(1.45, 1.85, 2.4), moon), light);
	ALPHA = max(alpha, light);
}
