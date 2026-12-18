// Même progression des rafales sur le pré et sur le fil à linge.
vec2 wind(vec2 p, float time) {
	float swell = sin(dot(p, vec2(0.79, 0.34)) - time * 2.1);
	float gust = sin(dot(p, vec2(1.27, -0.75)) - time * 3.5);
	return vec2(0.16 + 0.14 * swell + 0.055 * gust, 0.07 * gust);
}
