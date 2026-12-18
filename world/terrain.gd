extends RefCounted
## Coordonnées en mètres. Même diagonale pour le maillage, les repères et les plantations.

const HALF_X := 60
const HALF_Z := 40
const STRIDE := 121

static var heights := PackedFloat32Array()


static func lane(x: float) -> float:
	return 4.0 + smoothstep(9.0, 27.0, x) * 4.0 * sin(x * 0.17) + 8.0 * smoothstep(14, 40, x)


static func relief(x: float, z: float) -> float:
	var hill := 3.8 * exp(-Vector2((x + 38) / 10, (z - 19) / 9).length_squared())
	var crest := 5.2 * smoothstep(12, 44, x) - 2.8 * smoothstep(46, 60, x)
	var rolling := 0.6 * sin(x * 0.19 + z * 0.08) + 0.35 * sin(z * 0.31)
	var lane_cut := 0.80 * (1.0 - smoothstep(0.7, 4.3, absf(z - lane(x))))
	var ditch := 1.15 * (1.0 - smoothstep(0.2, 2.7, absf(x - 21 - 1.5 * sin(z * 0.21))))
	var ford := smoothstep(1.0, 5.0, absf(z - lane(x)))
	var court := maxf(absf(x + 15.0) - 19.0, absf(z + 12.0) - 14.0)
	return (hill + crest + rolling - lane_cut - ditch * ford) * smoothstep(0, 7, court)


static func build_grid() -> void:
	heights.clear()
	for z in range(-HALF_Z, HALF_Z + 1):
		for x in range(-HALF_X, HALF_X + 1):
			heights.append(relief(x, z))


static func height(x: float, z: float) -> float:
	if heights.is_empty():
		build_grid()
	var ix := clampi(floori(x), -HALF_X, HALF_X - 1)
	var iz := clampi(floori(z), -HALF_Z, HALF_Z - 1)
	var u := clampf(x - ix, 0, 1)
	var v := clampf(z - iz, 0, 1)
	var i := (iz + HALF_Z) * STRIDE + ix + HALF_X
	if u + v <= 1:
		return heights[i] * (1 - u - v) + heights[i + 1] * u + heights[i + STRIDE] * v
	return heights[i + STRIDE + 1] * (u + v - 1) + heights[i + 1] * (1 - v) + heights[i + STRIDE] * (1 - u)


static func at(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)


static func path_distance(x: float, z: float) -> float:
	var road := absf(z - lane(x)) - 1.05
	var door := absf(x + 21.6 - 1.1 * sin(z * 0.32))
	var yard := Vector2((x + 22) * 0.65, z + 8.5).length() - 3.15
	var barn := absf(x + 4.0 + 1.5 * sin(z * 0.26))
	var fork := minf(door - 0.82, barn - 1.12)
	return minf(minf(road, yard), maxf(fork, maxf(z - 4.0, -z - 16.0)))
