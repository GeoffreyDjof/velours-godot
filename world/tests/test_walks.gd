extends "res://game/tests/pilot.gd"


# Même pas que le pilote de la crête. Les deux sens d'une liaison doivent passer.
func _can_walk(a: Vector3, b: Vector3) -> bool:
	cat.position = Ground.at(a.x, a.z) + Vector3.UP * 0.02
	cat.velocity = Vector3.ZERO
	for tick in 5:
		cat._physics_process(STEP)
	var limit := ceili(a.distance_to(b) / (cat.WALK * STEP) * 1.25)
	Input.action_press(&"move_forward")
	for tick in limit:
		var offset := (b - cat.position).slide(Vector3.UP)
		if offset.length() < 0.1:
			break
		cat.camera.rotation.y = atan2(-offset.x, -offset.z)
		cat._physics_process(STEP)
	Input.action_release(&"move_forward")
	return cat.is_on_floor() and (b - cat.position).slide(Vector3.UP).length() < 0.1


func _check_both_ways(center: Vector3, step: Vector3) -> void:
	for direction: int in [-1, 1]:
		var offset := step * direction
		assert(_can_walk(center - offset, center + offset), str(Seed.game_seed, " ", offset, " ", cat.position))


func test_miso_walks_on_both_axes_and_diagonally_around_each_box() -> void:
	for value: int in [1234, 1237, 1240]:
		start(value)
		await ticks(3)
		var spot := Nav.point_position(ronce.circuit[2])
		var diagonal := Vector3(1, 0, -1).normalized()
		for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK, diagonal]:
			_check_both_ways(spot, axis * 1.6)
		# Longer les deux flancs du carton, parallèlement à l'autre diagonale.
		var box := world.ronce_spawn.get_parent() as Node3D
		for side: int in [-1, 1]:
			var middle := box.global_position + diagonal * side * 0.65
			_check_both_ways(middle, Vector3(1, 0, 1).normalized() * 1.2)


func test_yard_box_keeps_the_diagonal_to_the_barn_clear() -> void:
	start(1234)
	await ticks(3)
	var spot := Nav.point_position(ronce.circuit[2])
	var threshold := Vector3(-4, 0, -12.7)
	assert(spot.is_equal_approx(Vector3(2, 0, -10)))
	assert(_can_walk(spot, threshold), str(cat.position))
	assert(_can_walk(threshold, spot), str(cat.position))


func test_ditch_links_match_the_walkable_crossings_in_both_directions() -> void:
	start()
	await ticks(3)
	for z: int in World.Layout.Z:
		var a := world.layout.point(14, z)
		var b := world.layout.point(28, z)
		var out := _can_walk(Nav.point_position(a), Nav.point_position(b))
		var back := _can_walk(Nav.point_position(b), Nav.point_position(a))
		var linked := Nav.path(a, b, Nav.Species.CAT, &"miso").size() == 2
		assert(linked == (out and back), str("Fossé à z = ", z, " aller ", out, " retour ", back))
		assert(Nav.path(a, b, Nav.Species.MOUSE, &"souris").size() == 2)
