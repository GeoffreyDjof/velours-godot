extends RefCounted

const Cat := preload("res://cat/cat.gd")
const Ronce := preload("../ronce.gd")
const STEP := 1.0 / 60.0


# Même parcours au sol dans le test sonore et les captures à 13 m.
static func away(cat: Cat, ronce: Ronce, distance: float) -> void:
	var start := ronce.position
	Input.action_press(&"stalk")
	Input.action_press(&"move_right")
	for tick in 18 * 60:
		cat._physics_process(STEP)
		ronce.advance(STEP)
		if cat.position.distance_to(start) >= distance - 0.005:
			break
	Input.action_release(&"move_right")
	Input.action_release(&"stalk")
	assert(absf(cat.position.distance_to(start) - distance) < 0.015, str(cat.position))
