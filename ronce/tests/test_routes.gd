extends "fixture.gd"


func test_three_seeded_circuits_replay_the_same_stays() -> void:
	var first := ronce.circuit.duplicate()
	var duration := ronce._stay
	var circuits := [first]
	for value: int in [1237, 1240, 1234]:
		_setup(value)
		assert(ronce.circuit == world.layout.sites.ronce_spot)
		if value == 1234:
			assert(ronce.circuit == first and ronce._stay == duration)
		else:
			assert(not circuits.has(ronce.circuit))
			circuits.append(ronce.circuit)


func test_two_hunts_then_a_nap_and_more_hunting_at_dusk() -> void:
	await get_tree().physics_frame
	_first_hunt()
	var first := ronce._stay
	Clock.phase = Clock.DUSK
	ronce.advance(first)
	assert(ronce._leg == 0 and absf(ronce._stay - first * 0.5) < 0.1)
	var visited: Array[StringName] = []
	for i in 1500:
		ronce.advance(0.1)
		if ronce._at_spot and ronce._destination not in visited:
			assert(ronce.global_position.distance_to(Nav.point_position(ronce._destination)) < 0.10)
			visited.append(ronce._destination)
		if ronce.state == &"nap":
			break
	assert(visited == ronce.circuit and ronce.state == &"nap")
	ronce.advance(12.0)
	assert(ronce.state in [&"travel", &"hunt"] and ronce._leg == 0)


func _rebuild_ronce_on_stops(stops: Array[StringName]) -> void:
	ronce.free()
	var spots := get_tree().get_nodes_in_group(&"ronce_spot")
	for i in spots.size():
		spots[i].set_meta(&"nav_point", stops[i])
		spots[i].position = Nav.point_position(stops[i])
	ronce = preload("../Ronce.tscn").instantiate()
	add_child(ronce)
	ronce.set_physics_process(false)
	_first_hunt()


func test_ten_round_trips_through_the_open_board() -> void:
	await get_tree().physics_frame
	var orchard := world.layout.point(2, 4)
	var yard := world.layout.point(2, -4)
	assert(Nav.path(orchard, yard, Nav.Species.CAT, &"ronce").size() > 2)
	_open_board()
	await get_tree().physics_frame
	# Seuls les repères changent. Ronce enchaîne les vingt traversées,
	# les deux affûts et les siestes sans nouvelle consigne.
	_rebuild_ronce_on_stops([orchard, yard, orchard])
	var last := ronce.position
	var stalled := 0
	var trips := 0
	for tick in 11000:
		ronce.advance(0.1)
		assert(absf(ronce.position.x - 2.0) < 0.55)
		if ronce._at_spot or last.distance_to(ronce.position) > 0.01:
			stalled = 0
		else:
			stalled += 1
		assert(stalled <= 30)
		last = ronce.position
		var goal := Nav.point_position(yard if trips % 2 == 0 else orchard)
		if last.distance_to(goal) < 0.1:
			trips += 1
			if trips == 20:
				break
	assert(trips == 20)


func test_two_junctions_and_memory_of_the_shared_board() -> void:
	await get_tree().physics_frame
	_open_board()
	await get_tree().physics_frame
	ronce.position = Nav.point_position(world.layout.point(2, 4))
	_sit()
	_walk_to(Vector3(2, 0, -4))
	assert(ronce.state == &"follow")
	assert(ronce.route.preferred and ronce.route.preferred.id == &"planche")
	# Deux trajets presque équivalents, la préférence doit infléchir le choix.
	var start := world.layout.point(-10, 4)
	var via := world.layout.point(2, 4)
	var end := world.layout.point(2, -4)
	Nav.set_extra_cost(&"ronce", via, end, 0.5)
	assert(via not in Nav.path(start, end, Nav.Species.CAT, &"ronce"))
	assert(via in ronce.route.path_to(start, end))
	Nav.set_extra_cost(&"ronce", via, end, 0.0)
	_walk_to(Vector3(-10, 0, -4))
	ronce.advance(0.1) # Laisser passer la décision qui couvre le dernier pas.
	assert(ronce.state == &"travel" and ronce._turns == 2)
	assert(memories == [&"plank_pushed", &"ronce_sat", &"ronce_followed", &"ronce_breach_shared"])


func _return_to_yard(together: bool) -> void:
	await get_tree().physics_frame
	_open_board()
	await get_tree().physics_frame
	ronce.position = Nav.point_position(world.layout.point(2, 4))
	cat.position = ronce.position + Vector3.RIGHT * 0.65
	if together:
		_sit()
	_walk_to(Vector3(2, 0, -2))
	_walk_to(Vector3(-3, 0, -6.5))
	_walk_to(Vector3(-24, 0, -6.5))
	_walk_to(Nav.point_position(&"lit"))


func test_returning_alone_never_teaches_the_bed() -> void:
	await _return_to_yard(false)
	cat.position = bed.position
	for tick in 1500:
		ronce.advance(0.1)
		assert(ronce.position.distance_to(bed.position) > 4.0)
	Clock.phase = Clock.NIGHT
	ronce.advance(90.0)
	assert(ronce.state == &"nap" and not ronce.found_bed)
	assert(ronce.position.distance_to(Nav.point_position(ronce.circuit[2])) < 0.1)
	assert(not memories.has(&"ronce_found_bed"))


func test_shared_return_then_solo_night_on_the_mattress() -> void:
	await _return_to_yard(true)
	assert(ronce.found_bed and memories.count(&"ronce_found_bed") == 1)
	cat.position = Vector3(2, 0, 4)
	ronce.advance(12.0)
	assert(ronce.position.distance_to(bed.position) > 5.0)
	Clock.phase = Clock.NIGHT
	ronce.advance(90.0)
	assert(ronce.state == &"nap")
	assert(ronce.position.distance_to(bed.position) < 0.1)
	assert(memories.count(&"ronce_found_bed") == 1)
	Clock.phase = Clock.DAY
	ronce.advance(10.0)
	assert(ronce.state in [&"travel", &"hunt"] and ronce.position.distance_to(bed.position) > 5.0)


func test_shared_return_through_seeded_hedge_gap_teaches_the_bed() -> void:
	await get_tree().physics_frame
	var x: int = world.layout.sites.breaches[0]
	var orchard := world.layout.point(x, 4)
	var yard := world.layout.point(x, -4)
	ronce.position = Nav.point_position(orchard)
	_sit()
	_walk_to(Nav.point_position(yard))
	_walk_to(Nav.point_position(&"lit"))
	assert(ronce.state == &"follow" and ronce.position.distance_to(bed.position) < 4.0)
	assert(ronce.found_bed and memories.count(&"ronce_found_bed") == 1, str(x, " ", memories))
	assert(ronce.route.preferred.a == orchard and ronce.route.preferred.b == yard)


func test_only_open_hedge_gaps_are_remembered_and_crossed_on_foot() -> void:
	await get_tree().physics_frame
	for x: int in [-40, -30, -24, -17, -10, 14]:
		var start := Nav.point_position(world.layout.point(x, 4))
		var goal := world.layout.point(x, -4)
		var passage := ronce.route.crossing(start, Nav.point_position(goal))
		if x not in world.layout.sites.breaches:
			assert(not passage, str(x))
			continue
		assert(passage and ronce.route.crossing(Nav.point_position(goal), start) == passage, str(x))
		ronce.position = start
		ronce.circuit[0] = goal
		ronce._visit(0)
		ronce.advance(4.5)
		assert(ronce.position.distance_to(Nav.point_position(goal)) < 0.1)
		assert(&"land" not in noises)


func test_all_three_wall_jumps_in_both_directions() -> void:
	await get_tree().physics_frame
	var walls := 0
	for link in world.layout.links:
		if link.species != Nav.Species.CAT:
			continue
		walls += 1
		for ends: Array in [[link.a, link.b], [link.b, link.a]]:
			ronce.position = Nav.point_position(ends[0])
			ronce.circuit[0] = ends[1]
			ronce._visit(0)
			noises.clear()
			ronce.advance(0.4)
			assert(ronce.motion.airborne)
			ronce.advance(1.6)
			assert(ronce._at_spot and not ronce.motion.airborne, str(ends, " ", ronce.position))
			assert(ronce.position.distance_to(Nav.point_position(ends[1])) < 0.10)
			assert(noises == [&"land"] and radii.land == 3.0)
	assert(walls == 3)


func test_replan_avoids_a_blocked_edge_and_restores_its_cost() -> void:
	_first_hunt()
	var start := world.layout.point(-17, -4)
	var goal := world.layout.point(-10, -4)
	Nav.set_extra_cost(&"ronce", start, goal, 0.25)
	world.get_node("Bocage").solid(Vector3(-15, 0.5, -4), Vector3(0.20, 1, 4))
	await get_tree().physics_frame
	ronce.circuit[0] = goal
	ronce._visit(0)
	ronce.advance(2.0)
	assert(ronce.route.points == [goal])
	# Les rayons l'ont décalée, mais le mur est trop long pour passer sur le côté.
	assert(absf(ronce.position.z + 4.0) > 0.5)
	ronce.advance(0.3)
	assert(ronce.route.points.size() > 2)
	assert(Nav.extra_cost(&"ronce", start, goal) == 0.25)
	ronce.advance(13.0)
	assert(ronce.position.distance_to(Nav.point_position(goal)) < 0.10, str(ronce.position))


func test_patrol_replans_via_the_preferred_board_when_one_approach_is_blocked() -> void:
	_open_board()
	await get_tree().physics_frame
	var start := world.layout.point(-10, 12)
	var blocked := world.layout.point(2, 12)
	var other := world.layout.point(-10, 4)
	var board := world.layout.point(2, 4)
	var goal := world.layout.point(2, -4)
	ronce.position = Nav.point_position(start)
	ronce.route.preferred = ronce.route.crossing(Nav.point_position(board), Nav.point_position(goal))
	# Le trajet direct passe par la haie. Deux chemins mènent à la planche.
	Nav.set_extra_cost(&"ronce", other, board, 1.0)
	Nav.set_extra_cost(&"ronce", board, goal, 1.0)
	assert(board not in Nav.path(start, goal, Nav.Species.CAT, &"ronce"))
	ronce.route.go_to(goal)
	ronce.route.steer(ronce.WALK)
	assert(ronce.route.points == [blocked, board, goal], str(ronce.route.points))
	ronce.route._replan()
	assert(ronce.route.points == [start, other, board, goal], str(ronce.route.points))


func test_patrol_bypasses_the_preferred_board_when_it_is_blocked() -> void:
	_open_board()
	await get_tree().physics_frame
	var start := world.layout.point(2, -4)
	var board := world.layout.point(2, 4)
	var gap := world.layout.point(-10, -4)
	var goal := world.layout.point(-10, 4)
	ronce.position = Nav.point_position(start)
	ronce.route.preferred = ronce.route.crossing(Nav.point_position(start), Nav.point_position(board))
	ronce.route.go_to(goal)
	ronce.route.steer(ronce.WALK)
	assert(ronce.route.points == [board, goal])
	ronce.route._replan()
	assert(ronce.route.points == [start, gap, goal], str(ronce.route.points))


func test_follow_over_a_wall_remembers_the_joint_jump() -> void:
	await get_tree().physics_frame
	var takeoff := Nav.point_position(&"muret_nord_a")
	var landing := Nav.point_position(&"muret_nord_b")
	ronce.position = takeoff + Vector3.LEFT * 2.5
	_sit()
	_walk_to(takeoff)
	assert(ronce.state == &"follow")
	_jump_with_miso(takeoff, landing)
	ronce.advance(2.0)
	assert(ronce.state == &"follow" and ronce.position.x > 8.5, str(ronce.state, ronce.position))
	assert(ronce.route.preferred and ronce.route.preferred.id == &"muret_nord")
	assert(not ronce.shared_breach and &"ronce_breach_shared" not in memories)


func test_all_circuits_reach_both_hunts_and_sleep_with_live_fauna() -> void:
	for value: int in [1234, 1237, 1240]:
		if value != 1234:
			fauna.free()
			_setup(value)
		_populate()
		await get_tree().physics_frame
		ronce.advance(ronce._stay + 0.1)
		assert(ronce.state == &"travel")
		var reached: Array[StringName] = []
		for tick in 1800:
			for frame in 6:
				fauna.advance(STEP)
				ronce.advance(STEP)
			if ronce._at_spot and ronce._destination not in reached:
				assert(ronce.global_position.distance_to(Nav.point_position(ronce._destination)) < 0.10)
				reached.append(ronce._destination)
			if ronce.state == &"nap":
				break
		assert(reached == ronce.circuit, str(value, " ", reached, " ", ronce.position))
		assert(ronce.state == &"nap")


func test_flee_rejoins_visible_circuit_on_this_side_of_the_wall() -> void:
	var hidden := world.layout.point(-17, -4)
	var goal := world.layout.point(-10, -4)
	world.get_node("Bocage").solid(Vector3(-15, 0.5, -4), Vector3(0.20, 1, 7))
	await get_tree().physics_frame
	ronce.circuit[0] = goal
	ronce.position = Vector3(-6, 0, -4)
	ronce._visit(0)
	cat.position = ronce.position + Vector3.RIGHT * 2.0
	cat._noise(&"run", 7.0)
	ronce.advance(1.6)
	assert(ronce.route.nearest(ronce.position) == hidden, str(ronce.position))
	assert(not ronce.motion.clear_line(Nav.point_position(hidden)))
	assert(ronce.motion.clear_line(Nav.point_position(goal)))
	ronce.advance(8.3)
	assert(ronce._at_spot and ronce.position.distance_to(Nav.point_position(goal)) < 0.1)


func test_stuck_before_first_point_switches_to_another_visible_start() -> void:
	await get_tree().physics_frame
	ronce.position = Vector3(-15, 0, -4)
	var goal := world.layout.point(-10, -4)
	var first := world.layout.point(-17, -4)
	ronce.circuit[0] = goal
	ronce._visit(0)
	assert(ronce.route.points[0] == first)
	# Le rayon passe sous la barre, mais elle arrête la capsule de 34 cm.
	world.get_node("Bocage").solid(Vector3(-16, 0.3, -4), Vector3(0.2, 0.16, 4))
	await get_tree().physics_frame
	ronce.advance(1.0)
	assert(ronce.motion.clear_line(Nav.point_position(first)) and ronce.route.points[0] == first)
	ronce.advance(7.0)
	assert(ronce._at_spot and ronce.position.distance_to(Nav.point_position(goal)) < 0.1)


func test_diagonal_from_meadow_to_yard_stops_at_second_junction() -> void:
	await get_tree().physics_frame
	var takeoff := Nav.point_position(&"muret_nord_b")
	var landing := Nav.point_position(&"muret_nord_a")
	ronce.position = Nav.point_position(world.layout.point(14, -10))
	_sit()
	_walk_to(takeoff)
	assert(ronce.state == &"follow")
	_jump_with_miso(takeoff, landing)
	_walk_to(Vector3(2, 0, -10))
	_walk_to(Vector3(-2, 0, -9))
	assert(ronce.state == &"follow" and ronce._turns == 1, str(ronce.position, ronce._turns))
	# La diagonale frôle la zone de (-10, -4) entre deux décisions à 10 Hz.
	_walk_to(Vector3(-12, 0, -1.34))
	assert(ronce.state == &"travel" and ronce._turns == 2, str(ronce.position, ronce._turns))


func test_a_route_preference_alone_does_not_teach_the_bed() -> void:
	for value: int in [1234, 1237, 1240]:
		_setup(value)
		await get_tree().physics_frame
		ronce.position = Nav.point_position(world.layout.point(-17, -4))
		# Un chemin favori ne suffit pas à prouver une traversée commune.
		ronce.route.preferred = ronce.route.passages[0]
		_sit()
		_walk_to(Nav.point_position(&"lit"))
		assert(ronce.position.distance_to(bed.position) < 4.0, str(value, ronce.position))
		assert(not ronce.found_bed and not memories.has(&"ronce_found_bed"), str(value))


func test_a_joint_wall_jump_teaches_the_bed_without_recording_a_breach() -> void:
	await get_tree().physics_frame
	var takeoff := Nav.point_position(&"muret_nord_b")
	ronce.position = Nav.point_position(world.layout.point(14, -10))
	_sit()
	_walk_to(takeoff)
	_jump_with_miso(takeoff, Nav.point_position(&"muret_nord_a"))
	_walk_to(Vector3(2, 0, -10))
	_walk_to(Vector3(-3, 0, -6.5))
	_walk_to(Vector3(-24, 0, -6.5))
	_walk_to(Nav.point_position(&"lit"))
	assert(ronce.state == &"follow" and ronce.position.distance_to(bed.position) < 4.0)
	assert(ronce.route.preferred.id == &"muret_nord" and &"ronce_breach_shared" not in memories)
	assert(ronce.found_bed and memories.count(&"ronce_found_bed") == 1)


func test_second_breach_only_changes_the_preferred_route() -> void:
	await get_tree().physics_frame
	var first: StringName
	for x: int in world.layout.sites.breaches:
		ronce.position = Nav.point_position(world.layout.point(x, 4))
		_sit()
		_walk_to(Nav.point_position(world.layout.point(x, -4)))
		assert(ronce.route.preferred.a == world.layout.point(x, 4))
		if not first:
			first = ronce.shared_breach
		ronce.advance(4.1)
	assert(memories.count(&"ronce_breach_shared") == 1)
	assert(ronce.shared_breach == first and ronce.route.preferred.id != first)


func test_shared_breach_survives_a_butterfly_stop_before_the_bed() -> void:
	_open_board()
	await get_tree().physics_frame
	ronce.position = Nav.point_position(world.layout.point(2, 4))
	_sit()
	_walk_to(Vector3(2, 0, -2))
	_populate()
	var wings: Butterfly = fauna.butterflies[0]
	cat.carried = wings
	wings.on_caught(cat)
	ronce.advance(1.0)
	wings.advance(1.0)
	assert(not cat.carried)
	ronce.advance(3.0)
	assert(ronce.state == &"travel" and ronce.route.preferred.id == &"planche")
	assert(ronce.shared_breach == &"planche" and not ronce.found_bed)
	_sit()
	_walk_to(Vector3(-3, 0, -6.5))
	_walk_to(Vector3(-24, 0, -6.5))
	_walk_to(Nav.point_position(&"lit"))
	assert(ronce.position.distance_to(bed.position) < 4.0 and ronce.found_bed)
	assert(memories.count(&"ronce_followed") == 2)
	assert(memories.count(&"ronce_breach_shared") == 1 and memories.count(&"ronce_found_bed") == 1)


func test_box_is_the_start_of_each_route_and_ronce_walks_out() -> void:
	for value: int in [1234, 1237, 1240]:
		_setup(value)
		await get_tree().physics_frame
		var den := Nav.point_position(ronce.circuit[2])
		var box := world.ronce_spawn
		assert(ronce.position.is_equal_approx(box.global_position))
		assert(ronce.position.distance_to(den) < 1.0 and not ronce.found_bed)
		assert(ronce.state == &"hunt" and not ronce.shared_breach)
		ronce.advance(ronce._stay + 0.56)
		assert(ronce.state == &"travel" and ronce.position.distance_to(den) < 0.3, str(value, ronce.position))


func test_opening_the_board_alone_leaves_ronce_at_the_box() -> void:
	await get_tree().physics_frame
	_open_board()
	ronce.advance(90.0)
	assert(ronce.position.is_equal_approx(world.ronce_spawn.global_position))
	assert(not ronce.shared_breach and not ronce.found_bed)
	assert(&"ronce_breach_shared" not in memories)


func test_ronce_returns_to_the_box_if_miso_opens_the_board_while_she_hunts() -> void:
	await get_tree().physics_frame
	_first_hunt()
	_open_board()
	ronce.advance(90.0)
	assert(ronce.position.distance_to(Nav.point_position(ronce.circuit[2])) < 0.1)
	assert(ronce.state == &"nap" and not ronce.shared_breach and not ronce.found_bed)


func test_abandoned_escort_after_opening_the_board_returns_to_the_box() -> void:
	await get_tree().physics_frame
	_first_hunt()
	ronce.position = Nav.point_position(world.layout.point(2, 4))
	_sit()
	_walk_to(Vector3(2, 0, 0.6))
	var board := world.get_node("Planche")
	board.interact(cat)
	board._physics_process(0.6)
	assert(ronce.state == &"follow" and &"plank_pushed" in memories)
	ronce.advance(4.1)
	assert(ronce.state == &"travel" and ronce.route.points.back() == ronce.circuit[2])
	ronce.advance(90.0)
	assert(ronce.state == &"nap" and ronce.position.distance_to(Nav.point_position(ronce.circuit[2])) < 0.1)
	assert(&"ronce_breach_shared" not in memories and not ronce.found_bed)


func test_hunt_is_announced_only_at_the_next_hunting_spot() -> void:
	await get_tree().physics_frame
	ronce._visit(2)
	for tick in 600:
		ronce.advance(0.1)
		if ronce.state == &"nap":
			break
	assert(ronce.state == &"nap")
	states.clear()
	ronce.advance(ronce._stay + 0.2)
	assert(not ronce._at_spot and states.is_empty())
	for tick in 600:
		ronce.advance(0.1)
		if ronce._at_spot:
			break
		assert(states.is_empty())
	assert(ronce._at_spot and states == [&"hunt"])


func test_follow_takes_direct_path_even_when_patrol_prefers_the_board() -> void:
	_open_board()
	await get_tree().physics_frame
	var start := world.layout.point(-10, 4)
	var via := world.layout.point(2, 4)
	var end := world.layout.point(2, -4)
	for passage in ronce.route.passages:
		if passage.id == &"planche":
			ronce.route.preferred = passage
	Nav.set_extra_cost(&"ronce", via, end, 0.5)
	var direct := Nav.path(start, end, Nav.Species.CAT, &"ronce")
	assert(via not in direct and via in ronce.route.path_to(start, end))
	ronce.position = Vector3(-4.65, 0, 0.85)
	_sit()
	cat.position = Vector3(-3.35, 0, -0.85)
	cat.velocity = Vector3.FORWARD * 2.0
	ronce.advance(0.1)
	assert(ronce.state == &"follow" and not ronce.motion.clear_line(cat.position))
	assert(ronce.route.points == direct, str(ronce.route.points, " ", direct))
	assert(via in ronce.route.path_to(start, end))
	# Miso revient du même côté de la haie avant que Ronce n'atteigne la brèche.
	cat.position = ronce.position + Vector3.RIGHT * 2.0
	cat.velocity = Vector3.RIGHT * 2.0
	ronce.advance(0.1)
	assert(ronce.route.points.is_empty() and ronce.velocity.x > 1.9)


func _jump_with_miso(takeoff: Vector3, landing: Vector3) -> void:
	for step in range(1, 44):
		var t := step / 43.0
		var previous := cat.position
		cat.position = takeoff.lerp(landing, t) + Vector3.UP * 4.0 * 1.15 * t * (1.0 - t)
		cat.velocity = (cat.position - previous) / STEP
		ronce.advance(STEP)
	cat.velocity = Vector3.ZERO


func test_late_world_reports_once_and_starts_the_circuit() -> void:
	var output: Array = []
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--script", "res://ronce/tests/late_world.gd", "--", "--seed=1234"]
	var result := OS.execute(OS.get_executable_path(), args, output, true)
	var log_text := "\n".join(output)
	assert(result == 0, log_text)
	assert(log_text.count("ERROR:") == 1 and "Ronce" in log_text, log_text)


func test_late_world_exits_even_if_the_loading_method_stops() -> void:
	var output: Array = []
	# Le plafond d'images protège aussi ce test si le délai de secours disparaît.
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--fixed-fps", "60", "--quit-after", "600", "--script", "res://ronce/tests/stalled_world.gd"]
	var result := OS.execute(OS.get_executable_path(), args, output, true)
	assert(result == 2, str(result, " ", output))
