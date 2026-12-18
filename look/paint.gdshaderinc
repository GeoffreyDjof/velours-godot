// Lavis continu, échantillonné dans le repère du décor.
float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float wash(vec2 p) {
	vec2 s = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(s), hash(s + vec2(1,0)), t.x),
		mix(hash(s + vec2(0,1)), hash(s + vec2(1)), t.x), t.y);
}
