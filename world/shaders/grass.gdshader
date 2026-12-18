shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "wind.gdshaderinc"

uniform vec4 ripples[4]; // x, z, force, fraction de temps restant
uniform float fade_end = 26.0;
uniform bool tall = false;
uniform sampler2D wear : filter_linear, repeat_disable;
uniform bool flattened = false;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float d = distance(base, CAMERA_POSITION_WORLD);
	float bend = 0.0;
	vec2 spread = vec2(0.);
	if (tall) {
		for (int i = 0; i < 4; i++) {
			vec2 diff = base.xz - ripples[i].xy;
			float amplitude = ripples[i].w * ripples[i].z * (1.0 - smoothstep(0.05, 0.6, length(diff)));
			spread += diff * 2.7 * amplitude;
			bend = max(bend, amplitude);
		}
	}
	float path = textureLod(wear, base.xz / vec2(120., 80.) + 0.5, 0.).r;
	VERTEX.y *= 1.0 - smoothstep(0., 0.98, path);
	VERTEX.xz *= 1.0 - smoothstep(0.60, 0.98, path);
	float height = VERTEX.y;
	if (flattened && abs(base.x - 2.) < 0.2 && abs(base.z) < 1.98) {
		VERTEX.y *= 0.07;
	}
	VERTEX.y *= 1.0 - bend * 0.54;
	vec2 breeze = wind(base.xz, TIME);
	vec2 sway = breeze * (1.0 + 1.7 * height) + spread;
	VERTEX.xz += height * (transpose(mat3(MODEL_MATRIX)) * vec3(sway.x, 0., sway.y)).xz;
	VERTEX *= 1.0 - smoothstep(fade_end - 6., fade_end, d);
	VERTEX *= 1.0 - UV.y * smoothstep(6., 12., d);
	COLOR.rgb *= 0.96 + breeze.x * 0.47;
	COLOR.rgb = mix(COLOR.rgb, vec3(0.95, 0.79, 0.35), min(bend, 1.) * 0.82);
	NORMAL = vec3(0., 1., 0.);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.;
	BACKLIGHT = COLOR.rgb * 0.43;
}
