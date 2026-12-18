shader_type spatial;

// Le GLB encode les rayures et le bout crème par sommet. Le reflet froid
// se concentre sur le contour du pelage à distance, sans éclairer le sol.
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
	float distance_fade = smoothstep(3.0, 12.0, length(VERTEX));
	float grazing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float silver = smoothstep(0.35, 0.9, grazing);
	float cream = smoothstep(0.4, 0.8, COLOR.r);
	EMISSION = distance_fade * (vec3(0.12, 0.21, 0.36) * silver + COLOR.rgb * cream * 0.52);
}
