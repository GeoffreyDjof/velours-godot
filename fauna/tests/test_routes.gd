extends "res://fauna/tests/fixture.gd"


func _run_near(pos: Vector3) -> void:
	cat.position = pos
	cat.noise(&"run", 7.0)
	cat.position = Vector3.LEFT * 20.0


func _block_entrance() -> StaticBody3D:
	garden.get_node("nid").position.z = 0.9
	return _wall(Vector3(6, 0.3, 0.9), Vector3(1.4, 0.6, 0.6))


func test_blocked_final_edge_reaches_the_only_burrow_by_detour() -> void:
	garden.get_node("impasse").free()
	Nav.clear()
	for id: StringName in [&"graines", &"nid", &"muret", &"haie"]:
		Nav.add_point(id, garden.get_node(NodePath(id)).position)
	Nav.add_link(&"direct", &"graines", &"nid")
	Nav.add_link(&"verger", &"graines", &"haie")
	Nav.add_link(&"pre", &"haie", &"nid")
	_wall(Vector3(3, 0.3, 0), Vector3(0.15, 0.6, 3))
	_spawn()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_run_near(Vector3.LEFT)
	var passed_hedge := false
	for tick in range(1, 20 * 10):
		fauna.advance(0.1)
		if tick == 1:
			assert(red.route.points == [&"graines", &"nid"])
		if red.position.z < -1.8:
			passed_hedge = true
		if red.state == red.State.HIDE:
			print("Premier abri après détour · %.1f s" % (tick * 0.1))
			break
	assert(red.state == red.State.HIDE, "Terrier non atteint en moins de 20 s")
	assert(red.position.is_equal_approx(garden.get_node("nid").position))
	assert(passed_hedge)
	assert(Nav.extra_cost(red.name, &"graines", &"nid") == 0.0)


func test_blocked_last_leg_chooses_another_burrow() -> void:
	_block_entrance()
	garden._mark(&"buisson", Vector3(6, 0, -2), &"burrow")
	Nav.add_link(&"detour", &"nid", &"buisson")
	_spawn()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_run_near(Vector3.LEFT)
	fauna.advance(0.1)
	assert(red.route.points.back() == &"nid")
	fauna.advance(4.0)
	assert(red.state == red.State.HIDE)
	assert(red.position.is_equal_approx(garden.get_node("buisson").position))


func test_three_blocks_on_same_edge_change_the_destination() -> void:
	Nav.clear()
	for id: StringName in [&"graines", &"muret", &"nid", &"impasse", &"haie"]:
		Nav.add_point(id, garden.get_node(NodePath(id)).position)
	Nav.add_link(&"cour", &"graines", &"muret")
	Nav.add_link(&"sentier", &"muret", &"nid")
	garden._mark(&"bosquet", Vector3(-7, 0, 0), &"burrow")
	Nav.add_link(&"bois", &"graines", &"bosquet")
	_wall(Vector3(0.85, 0.3, 0), Vector3(0.15, 0.6, 10))
	_spawn()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_run_near(Vector3.FORWARD)
	fauna.advance(2.9)
	assert(red.state == red.State.FLEE and red.route.points.back() == &"nid")
	fauna.advance(2.1)
	assert(red.route.points.back() == &"bosquet")
	fauna.advance(2.0)
	assert(red.state == red.State.HIDE and red.position.x == -7.0)


func test_blocked_return_changes_food_spot() -> void:
	garden.get_node("graines").position.z = 0.9
	_spawn()
	_until(red, red.State.HIDE)
	garden._mark(&"reserve", Vector3(0, 0, -1.5), &"food_spot")
	Nav.add_link(&"reserve", &"graines", &"reserve")
	_wall(Vector3(0, 0.3, 0.9), Vector3(1.4, 0.6, 0.6))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_until(red, red.State.RETURN)
	fauna.advance(9.8)
	assert(red.state == red.State.EAT)
	assert(red.position.distance_to(garden.get_node("reserve").position) < 0.6)


func test_without_alternative_hide_five_seconds_then_retry() -> void:
	var wall := _block_entrance()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_run_near(Vector3.LEFT)
	for i in 50:
		fauna.advance(0.1)
		if red.state == red.State.HIDE:
			break
	assert(red.state == red.State.HIDE and not red.can_be_caught())
	var stop := red.position
	wall.free()
	fauna.advance(4.9)
	assert(red.state == red.State.HIDE and red.position == stop)
	fauna.advance(0.1)
	assert(red.state == red.State.FLEE and red.can_be_caught())
	_until(red, red.State.HIDE)
	assert(red.position.is_equal_approx(garden.get_node("nid").position))


func test_no_refuge_runs_three_metres_away_then_hides() -> void:
	Nav.clear()
	Nav.add_point(&"graines", Vector3.ZERO)
	var start := red.position
	_run_near(start + Vector3.LEFT)
	fauna.advance(0.4)
	assert(red.state == red.State.FLEE)
	assert(red.position.is_equal_approx(start + Vector3.RIGHT * 1.4))
	fauna.advance(0.6)
	assert(red.state == red.State.HIDE)
	assert(red.position.is_equal_approx(start + Vector3.RIGHT * 3.0))


func test_flee_perceives_a_new_danger_after_a_completed_trip() -> void:
	garden._mark(&"talus", Vector3(-2, 0, 0), &"burrow")
	Nav.add_link(&"passage", &"graines", &"talus", Nav.Species.ALL, false)
	_spawn()
	_until(red, red.State.HIDE)
	_until(red, red.State.EAT)
	cat.position = red.position
	cat.noise(&"run", 0.1)
	cat.position = Vector3.LEFT * 20.0
	fauna.advance(0.4)
	assert(red.state == red.State.FLEE and red.route.points.back() == &"nid")
	Nav.open_link(&"passage")
	_run_near(Vector3(5, 0, 0))
	fauna.advance(0.1)
	assert(red.route.points.back() == &"talus")


func test_ten_minutes_with_walls_blocked_marker_and_running_cat() -> void:
	_block_entrance()
	_wall(Vector3(1.5, 0.3, 0), Vector3(0.15, 0.6, 1.1))
	_wall(Vector3(4.5, 0.3, 0), Vector3(0.15, 0.6, 1.1))
	garden._mark(&"buisson", Vector3(3, 0, -3), &"burrow")
	Nav.add_link(&"buis", &"haie", &"buisson")
	_spawn()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var away := [0, 0, 0]
	var trips := [0, 0, 0]
	var target := 0
	for tick in 6000:
		var step := tick % 300
		if step == 0:
			cat.position = fauna.mice[target].position + Vector3(-1, 0, -1.5)
			target = (target + 1) % 3
		if step < 6:
			cat.position.z += 0.6
			cat.noise(&"run", 7.0)
		elif step == 6:
			cat.position = Vector3.LEFT * 20.0
		fauna.advance(0.1)
		for i in 3:
			var mouse: CharacterBody3D = fauna.mice[i]
			if mouse.state in [mouse.State.EAT, mouse.State.HIDE]:
				if away[i] > 0:
					trips[i] += 1
				away[i] = 0
			else:
				away[i] += 1
				assert(away[i] <= 100, "%s hors abri depuis plus de 10 s à %.1f s · %s" %
					[mouse.name, tick * 0.1, mouse.position])
	for count: int in trips:
		assert(count > 20)


func test_release_in_disconnected_component_uses_local_burrow_and_food() -> void:
	var drop: Vector3 = garden.get_node("impasse").position
	garden.get_node("impasse").remove_from_group(&"burrow")
	Nav.add_point(&"talus", drop + Vector3.FORWARD * 0.2)
	garden._mark(&"buisson", Vector3(1, 0, -5), &"burrow")
	Nav.add_link(&"passage", &"talus", &"buisson", Nav.Species.MOUSE)
	Nav.add_link(&"planche", &"impasse", &"talus", Nav.Species.ALL, false)
	_spawn()
	garden._mark(&"reserve", Vector3(4, 0, -5), &"food_spot")
	Nav.add_link(&"bois", &"buisson", &"reserve")

	cat.position = red.position
	cat.catch_prey(red)
	cat.position = drop
	fauna.advance(0.1)
	cat.release_prey(drop)
	cat.position = Vector3.LEFT * 20.0
	# L'impasse sous le chat lui est réservée. Le talus n'a aucun repère.
	assert(red.state == red.State.FLEE)
	assert(red.route.points == [&"talus", &"buisson"])
	_until(red, red.State.HIDE)
	assert(red.position.is_equal_approx(garden.get_node("buisson").position))
	_until(red, red.State.EAT)
	assert(red.position.distance_to(garden.get_node("reserve").position) < 0.6)


func test_release_from_height_falls_before_fleeing() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	cat.catch_prey(red)
	cat.release_prey(Vector3(1, 1.5, 0))
	assert(red.state != red.State.FLEE)
	fauna.advance(0.2)
	assert(absf(red.position.y - 1.14) < 0.04)
	for tick in 23:
		assert(red.position.x == 1.0 and red.position.z == 0.0)
		if red.state == red.State.FLEE:
			break
		fauna.advance(1.0 / 60.0)
	assert(red.state == red.State.FLEE and absf(red.position.y) < 0.001)
	fauna.advance(0.1)
	assert(red.position.x != 1.0 and absf(red.position.y) < 0.001)


func test_elevated_mouse_falls_even_during_meal() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var start := red.position
	red.position.y += 1.5
	fauna.advance(0.2)
	assert(absf(red.position.y - 1.14) < 0.04)
	fauna.advance(0.3)
	assert(red.position.distance_to(start) < 0.001)


func test_high_markers_project_meal_and_route_end_to_ground() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	garden.get_node("graines").position.y = 2.9
	garden.get_node("nid").position.y = 2.9
	_spawn()
	assert(absf(red.position.y) < 0.001)
	_until(red, red.State.HIDE)
	assert(absf(red.position.y) < 0.001)
	_until(red, red.State.EAT)
	assert(absf(red.position.y) < 0.001)


func test_high_marker_beyond_probe_never_lifts_a_grounded_mouse() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	garden.get_node("graines").position.y = 4.0
	garden.get_node("nid").position.y = 4.0
	_spawn()
	fauna.advance(0.8)
	assert(absf(red.position.y) < 0.001)
	_until(red, red.State.HIDE)
	assert(absf(red.position.y) < 0.001)
	_until(red, red.State.EAT)
	assert(absf(red.position.y) < 0.001)
