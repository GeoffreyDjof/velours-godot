extends "res://game/tests/pilot.gd"


func test_walk_from_the_yard_to_the_visible_ridge_on_twenty_seeds() -> void:
	var longest := 0.0
	for value in range(1234, 1254):
		start(value)
		await ticks(3)
		var summit := get_tree().get_first_node_in_group(&"ridge_view") as World.Ridge
		assert(summit.global_position.is_equal_approx(Ground.at(44, -4)))
		_check_view(summit)
		var path := Nav.path(&"cour_37", summit.get_meta(&"nav_point"), Nav.Species.CAT, &"miso")
		assert(path.back() == &"pre_42" and world.layout.point(28, 4) in path, str(path))
		var elapsed := _walk_path(path)
		assert(elapsed < 180.0, str(value, " ", cat.position, " ", path))
		longest = maxf(longest, elapsed)
		await ticks(60)
		assert(cat.is_on_floor() and cat.position.distance_to(summit.position) < 0.18)
		assert(cat.visual._playback.get_current_node() == &"sit")
		var visits := progress.journal.filter(_is_ridge)
		assert(visits.size() == 1 and visits[0].data.position.distance_to(summit.position) <= summit.RADIUS)
	print("Crête · 20 graines · au plus %.2f s à pied depuis le départ" % longest)


func _check_view(summit: World.Ridge) -> void:
	var camera := get_viewport().get_camera_3d()
	var fork := summit.tree.global_position + Vector3.UP * 3.0
	assert(camera.is_position_in_frustum(fork))
	var space := world.get_world_3d().direct_space_state
	for eye: Vector3 in [camera.global_position, Nav.point_position(&"cour_37") + Vector3.UP * 0.45]:
		var ray := PhysicsRayQueryParameters3D.create(eye, fork, 1)
		assert(space.intersect_ray(ray).is_empty(), str(eye, " → ", fork, " ", space.intersect_ray(ray)))


# Avancer le vrai contrôleur à 60 Hz sans attendre 20 fois la durée de la marche.
func _walk_path(path: Array[StringName]) -> float:
	var frames := 0
	Input.action_press(&"move_forward")
	for id in path:
		var point := Nav.point_position(id)
		for step in 720:
			var offset := point - cat.position
			if offset.slide(Vector3.UP).length() < 0.11:
				break
			cat.camera.rotation.y = atan2(-offset.x, -offset.z)
			cat._physics_process(STEP)
			frames += 1
		if point.distance_to(cat.position) > 0.2:
			Input.action_release(&"move_forward")
			return INF
	Input.action_release(&"move_forward")
	return frames * STEP


func test_sitting_at_dusk_leaves_calls_and_departure_free() -> void:
	start(1234)
	Clock.advance(Clock.DAY_SECONDS)
	cat.position = Ground.at(44, -4) + Vector3.UP * 0.02
	await ticks(108)
	assert(cat.visual._playback.get_current_node() == &"sit")
	await hold(&"meow", 2)
	await ticks(8)
	assert(cat.visual._playback.get_current_node() == &"call")
	await ticks(145)
	assert(cat.visual._playback.get_current_node() == &"sit")
	await hold(&"move_forward", 65)
	assert(cat.position.x > 45.5 and cat.visual._playback.get_current_node() == &"move")
	assert(await walk(44, -4))
	await ticks(60)
	var visits := progress.journal.filter(_is_ridge)
	assert(visits.size() == 1 and visits[0].age == &"adult")


func test_airborne_cat_cannot_claim_the_viewpoint() -> void:
	start(1234)
	cat.position = Ground.at(44, -4) + Vector3.UP
	await ticks(3)
	assert(not cat.is_on_floor())
	assert(not progress.journal.any(_is_ridge))
	await ticks(26)
	assert(cat.is_on_floor())
	assert(not progress.journal.any(_is_ridge))
	await ticks(60)
	assert(cat.visual._playback.get_current_node() == &"sit")
	assert(progress.journal.any(_is_ridge))


func _is_ridge(fact: Dictionary) -> bool:
	return fact.id == &"ridge_reached"


func test_walking_through_the_ridge_without_stopping_leaves_no_memory() -> void:
	start()
	cat.position = Ground.at(42, -4) + Vector3.UP * 0.02
	await ticks(5)
	assert(await walk(46, -4))
	await ticks(60)
	assert(not progress.journal.any(_is_ridge))


func test_sitting_at_the_ridge_in_old_age_leaves_no_memory() -> void:
	var age := Life.age
	Life.age = &"old"
	start()
	cat.position = Ground.at(44, -4) + Vector3.UP * 0.02
	await ticks(90)
	Life.age = age
	assert(cat.visual._playback.get_current_node() == &"sit")
	assert(not progress.journal.any(_is_ridge))
