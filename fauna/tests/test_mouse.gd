extends "res://fauna/tests/fixture.gd"


func _next_routes(miss: bool) -> Array:
	_until(red, red.State.FLEE)
	fauna.advance(0.4)
	var impact := Vector3(2.45, 0, 0)
	for mouse in fauna.mice:
		assert((mouse.position.distance_to(impact) < 1.0) == (mouse == red))
	assert(red.state == red.State.FLEE)
	if miss:
		cat.position = impact
		cat.noise(&"land", 3.0)
		cat.noise(&"pounce_land", 1.0)
		cat.position = Vector3(-20, 0, 0)
		assert(Nav.extra_cost(&"rousse", &"muret", &"graines") == 20.0)
	var routes := {}
	for tick in 600:
		fauna.advance(0.1)
		for mouse in fauna.mice:
			if mouse.state == mouse.State.RETURN and not routes.has(mouse.name):
				routes[mouse.name] = mouse.route.points.duplicate()
		if routes.size() == 3:
			break
	return [routes.rousse, routes.grise, routes.creme]


func test_only_red_changes_her_next_route_after_a_miss() -> void:
	# La réception doit être à moins d'un mètre de la rousse seule.
	var control := _next_routes(false)
	_setup(1234)
	var scared := _next_routes(true)
	assert(control[0] == [&"nid", &"muret", &"graines"])
	assert(scared[0] == [&"nid", &"haie", &"graines"])
	assert(control.slice(1) == scared.slice(1))


func test_fear_expires_only_at_food() -> void:
	_next_routes(true)
	_until(red, red.State.EAT)
	assert(Nav.extra_cost(&"rousse", &"muret", &"graines") == 0.0)
	assert(Nav.path(&"nid", &"graines", Nav.Species.MOUSE, &"rousse")[1] == &"muret")


func test_run_flees_but_one_stalk_step_only_alerts() -> void:
	cat.position = red.position + Vector3.BACK * 1.5
	cat.noise(&"stalk_step", 1.6)
	cat.position = Vector3(-20, 0, 0)
	fauna.advance(0.1)
	assert(red.state == red.State.LISTEN)
	cat.position = red.position + Vector3.BACK * 6.0
	cat.noise(&"run", 7.0)
	fauna.advance(0.1)
	assert(red.state == red.State.FLEE)


func test_hearing_is_limited_by_both_radii() -> void:
	cat.position = red.position + Vector3.BACK * 7.1
	cat.noise(&"meow", 15.0)
	cat.position = red.position + Vector3.BACK * 1.5
	cat.noise(&"stalk_step", 0.8)
	cat.position = Vector3(-20, 0, 0)
	fauna.advance(0.1)
	assert(red.state == red.State.EAT)


func test_flight_reaches_a_mouse_accessible_burrow() -> void:
	cat.position = Vector3(-6, 0, 0)
	cat.noise(&"run", 7.0)
	fauna.advance(0.2)
	for mouse in fauna.mice:
		assert(mouse.route.points.back() == &"nid")
		_until(mouse, mouse.State.HIDE)
		assert(mouse.position.is_equal_approx(garden.get_node("nid").position))
		assert(not mouse.can_be_caught())


func test_capture_follows_local_muzzle_then_flees() -> void:
	cat.catch_prey(red)
	cat.position = Vector3(-0.2, 0, 0)
	cat.rotation.y = PI / 2.0
	fauna.advance(0.1)
	assert(red.position.is_equal_approx(Vector3(0.02, 0.12, 0.0)))
	assert(not red.can_be_caught())
	cat.release_prey(Vector3.ZERO)
	assert(red.can_be_caught() and red.state == red.State.FLEE)
	_until(red, red.State.HIDE)


func test_success_on_only_access_keeps_link_passable() -> void:
	Nav.clear()
	for id: StringName in [&"graines", &"nid", &"muret", &"impasse", &"haie"]:
		Nav.add_point(id, garden.get_node(NodePath(id)).position)
	Nav.add_link(&"cour", &"graines", &"nid")
	_until(red, red.State.FLEE)
	fauna.advance(0.3)
	cat.position = red.position
	cat.noise(&"pounce_land", 1.0)
	cat.catch_prey(red)
	assert(Nav.extra_cost(&"rousse", &"nid", &"graines") == 20.0)
	cat.release_prey(Vector3(5.5, 0, 0))
	cat.position = Vector3(-20, 0, 0)
	_until(red, red.State.RETURN)
	assert(red.route.points == [&"nid", &"graines"])
	assert(Nav.extra_cost(&"rousse", &"nid", &"graines") == 20.0)
	_until(red, red.State.EAT)
	assert(Nav.extra_cost(&"rousse", &"nid", &"graines") == 0.0)


func test_flee_speed_and_free_shelters() -> void:
	for x in [9, 12]:
		var id := StringName("refuge_%d" % x)
		garden._mark(id, Vector3(x, 0, 0), &"burrow")
		Nav.add_link(id, &"nid", id)
	_spawn()
	cat.position = Vector3(-5, 0, 0)
	cat.noise(&"run", 7.0)
	fauna.advance(0.2)
	for i in 3:
		var mouse: CharacterBody3D = fauna.mice[i]
		assert(mouse.route.points.back() == [&"nid", &"refuge_9", &"refuge_12"][i])
	var start: Vector3 = fauna.mice[0].position
	fauna.advance(0.5)
	assert(is_equal_approx(start.distance_to(fauna.mice[0].position), 1.75))


func test_view_range_cone_and_occlusion() -> void:
	red.rotation = Vector3.ZERO
	var wall := _wall(red.position + Vector3(0, 0.3, -1), Vector3(1, 0.6, 0.2))
	await get_tree().physics_frame
	await get_tree().physics_frame
	cat.position = red.position + Vector3.FORWARD * 2.0
	fauna.advance(0.1)
	assert(red.state == red.State.EAT)
	wall.free()
	cat.position = red.position + Vector3.FORWARD * 4.1
	fauna.advance(0.1)
	assert(red.state == red.State.EAT)
	cat.position = red.position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(61)) * 3.9
	fauna.advance(0.1)
	assert(red.state == red.State.EAT)
	cat.position = red.position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(59)) * 3.9
	fauna.advance(0.1)
	assert(red.state == red.State.FLEE)


func test_obstacle_forces_replan_after_one_second() -> void:
	_wall(Vector3(1.5, 0.3, 0), Vector3(0.15, 0.6, 1.3))
	await get_tree().physics_frame
	await get_tree().physics_frame
	cat.position = Vector3(-5, 0, 0)
	cat.noise(&"run", 7.0)
	fauna.advance(1.0)
	assert(red.route.points[1] == &"muret")
	fauna.advance(0.6)
	assert(red.route.points[1] == &"haie")
	_until(red, red.State.HIDE)


func test_interrupt_return_can_continue_to_next_junction() -> void:
	garden._mark(&"talus", Vector3(-2, 0, 0), &"burrow")
	Nav.add_link(&"planche", &"graines", &"talus", Nav.Species.ALL, false)
	_spawn()
	_until(red, red.State.RETURN)
	for tick in 60:
		if red.position.x < 0.8:
			break
		fauna.advance(0.1)
	Nav.open_link(&"planche")
	var before := red.position.x
	cat.position = Vector3(3.5, 0, 0)
	cat.noise(&"run", 7.0)
	fauna.advance(0.1)
	assert(red.state == red.State.FLEE)
	assert(red.route.points == [&"graines", &"talus"])
	assert(red.position.x < before)


func test_stalking_branch_drop_is_not_a_pounce() -> void:
	_until(red, red.State.FLEE)
	fauna.advance(0.3)
	cat.is_stalking = true
	cat.position = red.position
	cat.noise(&"land", 3.0)
	assert(Nav.extra_cost(&"rousse", &"graines", &"muret") == 0.0)


func test_scare_during_first_meal_applies_to_first_exit() -> void:
	cat.position = red.position
	cat.noise(&"pounce_land", 1.0)
	cat.position = Vector3(-20, 0, 0)
	fauna.advance(0.1)
	assert(Nav.extra_cost(&"rousse", &"graines", &"muret") == 20.0)
	_until(red, red.State.RETURN)
	assert(red.route.points[1] == &"haie")


func test_one_quiet_step_does_not_cause_delayed_flight() -> void:
	cat.position = red.position + Vector3.BACK * 1.5
	cat.noise(&"stalk_step", 1.6)
	cat.position = Vector3(-20, 0, 0)
	fauna.advance(2.0)
	assert(red.state == red.State.EAT)


func test_catch_without_pounce_does_not_add_fear() -> void:
	_until(red, red.State.FLEE)
	fauna.advance(0.3)
	cat.catch_prey(red)
	assert(Nav.extra_cost(&"rousse", &"graines", &"muret") == 0.0)


func test_only_red_remembers_pounce_beside_grey() -> void:
	var grey: CharacterBody3D = fauna.mice[1]
	grey.position = red.position + Vector3.RIGHT * 0.45
	cat.position = red.position
	cat.noise(&"pounce_land", 1.0)
	cat.noise(&"land", 3.0)
	cat.position = Vector3.LEFT * 20.0
	fauna.advance(0.1)
	assert(red.state == red.State.FLEE and grey.state == grey.State.FLEE)
	assert(Nav.extra_cost(&"rousse", &"graines", &"muret") == 20.0)
	assert(Nav.extra_cost(&"grise", &"graines", &"muret") == 0.0)


func test_nearest_mouse_wins_even_if_second_in_tree() -> void:
	var grey: CharacterBody3D = fauna.mice[1]
	grey.position = red.position + Vector3.RIGHT * 0.45
	cat.position = grey.position
	cat.noise(&"pounce_land", 1.0)
	fauna.advance(0.1)
	assert(Nav.extra_cost(&"rousse", &"graines", &"muret") == 0.0)
	assert(Nav.extra_cost(&"grise", &"graines", &"muret") == 20.0)


func test_successful_pounce_can_land_after_capture() -> void:
	_until(red, red.State.FLEE)
	fauna.advance(0.3)
	cat.position = red.position
	cat.catch_prey(red)
	cat.noise(&"pounce_land", 1.0)
	assert(Nav.extra_cost(&"rousse", &"graines", &"muret") == 20.0)


func test_one_squeak_per_flight_without_a_chain_reaction() -> void:
	var cries: Array[Node] = []
	Events.noise_emitted.connect(func(pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
		if kind == &"squeak":
			assert(radius == 4.0 and pos == red.global_position)
			cries.append(source)
	)
	red.hear(red.position, 1.0, &"run")
	fauna.advance(0.1)
	red.hear(red.position, 1.0, &"run")
	fauna.advance(0.1)
	assert(cries == [red])
	assert(fauna.mice[1].state == red.State.EAT and fauna.mice[2].state == red.State.EAT)


func _neighbor() -> Cat:
	var neighbor := Cat.new()
	garden.add_child(neighbor)
	neighbor.add_to_group(&"ronce")
	return neighbor


func test_ronce_adds_no_fear_and_preserves_misos_miss_until_food() -> void:
	var neighbor := _neighbor()
	red.on_caught(neighbor)
	neighbor.noise(&"pounce_land", 1.0)
	red.on_released(Vector3.ZERO)
	fauna.advance(0.3)
	assert(Nav.extra_cost(red.name, &"graines", &"muret") == 0.0)
	cat.position = red.position
	cat.noise(&"pounce_land", 1.0)
	cat.position = Vector3.LEFT * 20.0
	assert(Nav.extra_cost(red.name, &"graines", &"muret") == 20.0)
	red.on_caught(neighbor)
	neighbor.noise(&"pounce_land", 1.0)
	assert(Nav.extra_cost(red.name, &"graines", &"muret") == 20.0)
	red.on_released(garden.get_node("nid").position)
	_until(red, red.State.RETURN)
	assert(red.route.points[1] == &"haie")
	_until(red, red.State.EAT)
	assert(Nav.extra_cost(red.name, &"graines", &"muret") == 0.0)


func test_ronce_preserves_misos_miss_before_the_first_route() -> void:
	red.remember_pounce()
	red.on_caught(_neighbor())
	red.on_released(Vector3.ZERO)
	assert(Nav.extra_cost(red.name, &"graines", &"muret") == 20.0)


func test_bed_descent_takes_at_least_three_tenths_of_a_second() -> void:
	red.position = Vector3.UP * 0.54
	red.refuge_under_bed(Vector3.RIGHT * 0.35)
	assert(is_equal_approx(red.position.y, 0.54))
	for tick in 17:
		var before := red.position.y
		red.advance(1.0 / 60.0)
		assert(red.position.y > 0.0 and red.position.y < before)
		assert(before - red.position.y < 0.06 and red.state == red.State.FLEE)
	fauna.advance(0.4)
	assert(red.state == red.State.HIDE and not red._under_bed)
	assert(red.position.distance_to(Vector3.RIGHT * 0.35) < 0.01)


func test_inaccessible_bed_expires_and_mouse_hears_again() -> void:
	# Prolonger le sol jusqu'à 35 m. La cible à 50 m reste hors du terrain.
	_wall(Vector3(25, -0.1, 0), Vector3(20, 0.2, 4))
	await get_tree().physics_frame
	await get_tree().physics_frame
	red.refuge_under_bed(Vector3.RIGHT * 50.0)
	fauna.advance(7.9)
	red.hear(red.position, 1.0, &"run")
	assert(red._under_bed and not red._danger.is_finite())
	fauna.advance(0.1)
	red.hear(red.position, 1.0, &"run")
	assert(not red._under_bed and red._danger.is_finite())
	fauna.advance(0.1)
	assert(red._shelter == garden.get_node("nid") and not red.route.points.is_empty())


func test_wall_under_bed_does_not_deafen_the_next_flight() -> void:
	_wall(Vector3(0.5, 0.3, 0), Vector3(0.2, 0.6, 8))
	await get_tree().physics_frame
	await get_tree().physics_frame
	red.refuge_under_bed(Vector3.RIGHT * 2.0)
	fauna.advance(2.0)
	assert(red.state == red.State.HIDE and not red._under_bed)
	_until(red, red.State.FLEE)
	red.hear(red.position, 1.0, &"run")
	assert(red._danger.is_finite())


func test_bed_protection_ends_on_return_and_release() -> void:
	red.refuge_under_bed(Vector3.RIGHT)
	red._return_to_food()
	assert(red.state == red.State.RETURN and not red._under_bed)
	red.refuge_under_bed(Vector3.RIGHT)
	red.on_released(Vector3.ZERO)
	red.hear(red.position, 1.0, &"run")
	assert(not red._under_bed and red._danger.is_finite())
