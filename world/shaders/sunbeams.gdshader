shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

uniform vec3 toward_sun;
uniform vec3 sunlight : source_color;
varying float distance_to_floor;

// Chaque ruban part du jour entre deux planches à l'ouest, suit le soleil
// et s'arrête sur le sol. Les sommets hauts portent la distance parcourue.
void vertex() {
	float height = VERTEX.y;
	VERTEX -= toward_sun * (UV.y * height / max(toward_sun.y, 0.3));
	distance_to_floor = VERTEX.y;
}

void fragment() {
	float stripe = 1. - smoothstep(0.06, 0.5, abs(UV.x - 0.5));
	float falloff = smoothstep(0., 0.15, UV.y) * (1. - smoothstep(0.44, 1., UV.y));
	ALBEDO = sunlight;
	ALPHA = 0.13 * stripe * falloff * smoothstep(0., 0.32, distance_to_floor);
}
