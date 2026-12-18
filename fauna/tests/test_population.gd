extends "res://fauna/tests/fixture.gd"


func test_population_ids_coats_and_prey_contract() -> void:
	assert(fauna.mice.size() == 3 and fauna.butterflies.size() == 6)
	var colors := []
	for id: String in ["rousse", "grise", "creme"]:
		var mouse := fauna.get_node(id)
		var mesh: MeshInstance3D = mouse.find_child("Rat", true, false)
		var color: Color = mesh.get_active_material(0).albedo_color
		assert(color not in colors)
		colors.append(color)
		assert(is_equal_approx(mouse.get_node("Model").scale.x * 3.7295, 0.12))
	for node: Node3D in fauna.get_children():
		assert(node.is_in_group(&"prey") and node.can_be_caught())
		assert(node.has_method(&"on_caught") and node.has_method(&"on_released"))
		if node.is_in_group(&"butterfly"):
			assert(absf(node.get_node("Model").scale.x * 10.44 - 0.14) < 0.00001)


func _exits() -> Array[StringName]:
	var sequence: Array[StringName] = []
	var outside := {}
	for tick in 1200:
		fauna.advance(0.1)
		for mouse in fauna.mice:
			if mouse.state == mouse.State.RETURN and not outside.has(mouse.name):
				sequence.append(mouse.name)
				outside[mouse.name] = true
			elif mouse.state == mouse.State.HIDE:
				outside.erase(mouse.name)
	return sequence


func test_seed_replays_exits_and_different_seed_changes_them() -> void:
	var first := _exits()
	assert(first.size() > 5)
	_setup(1234)
	assert(first == _exits())
	_setup(3456)
	assert(first != _exits())


func _exit_count(phase: StringName) -> int:
	_setup(1234)
	Clock.phase = phase
	_until(red, red.State.HIDE)
	var exits := 0
	var cats: Array[Node] = []
	for trial in 200:
		# Une occasion de sortir par tirage, sans simuler un trajet entre deux essais.
		red.state = red.State.HIDE
		red.think(3.0, cats)
		if red.state == red.State.RETURN:
			exits += 1
	return exits


func test_twice_as_many_exits_at_dusk_over_200_trials() -> void:
	var day := _exit_count(Clock.DAY)
	var dusk := _exit_count(Clock.DUSK)
	print("Sorties sur 200 tirages · jour %d · crépuscule %d" % [day, dusk])
	assert(day > 0 and dusk >= 1.6 * day and dusk <= 2.4 * day)
	assert(_exit_count(Clock.NIGHT) == day)


func test_ten_minutes_off_camera_without_stalling() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	Clock.time_scale = 6.0
	var still := [0, 0, 0]
	var trips := [0, 0, 0]
	var last: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF]
	for tick in 6000:
		if tick == 3600:
			Clock.phase = Clock.DUSK
		if tick == 4800:
			Clock.phase = Clock.NIGHT
		fauna._physics_process(1.0 / 60.0)
		for i in 3:
			var mouse: CharacterBody3D = fauna.mice[i]
			if mouse.state in [mouse.State.FLEE, mouse.State.RETURN]:
				if not last[i].is_finite():
					trips[i] += 1
				still[i] = still[i] + 1 if last[i].distance_to(mouse.position) < 0.01 else 0
				assert(still[i] <= 20, "%s ne progresse plus" % mouse.name)
				last[i] = mouse.position
			else:
				last[i] = Vector3.INF
	for count: int in trips:
		assert(count > 20)


func test_ignore_food_cut_off_from_all_burrows() -> void:
	garden._mark(&"isolated", Vector3(-2, 0, 0), &"food_spot")
	Nav.add_link(&"climb", &"isolated", &"graines", Nav.Species.CAT)
	_spawn()
	assert(fauna.mice.size() == 3)
	for mouse in fauna.mice:
		assert(mouse.position.distance_to(Vector3.ZERO) < 0.6)


func test_individual_positions_do_not_overlap_at_spawn() -> void:
	var positions: Array[Vector3] = []
	for animal: Node3D in fauna.get_children():
		for pos in positions:
			assert(pos.distance_to(animal.position) >= 0.08)
		positions.append(animal.position)


func test_fear_is_removed_when_population_is_replaced() -> void:
	_until(red, red.State.FLEE)
	cat.position = red.position
	cat.noise(&"pounce_land", 1.0)
	fauna.advance(0.1)
	assert(Nav.extra_cost(&"rousse", &"graines", &"muret") == 20.0)
	_spawn()
	assert(Nav.extra_cost(&"rousse", &"graines", &"muret") == 0.0)


func test_both_prey_follow_optional_carry_anchor() -> void:
	var carrier: CharacterBody3D = preload("res://fauna/tests/FakeCat.tscn").instantiate()
	garden.add_child(carrier)
	for prey: CharacterBody3D in [red, fauna.butterflies[0]]:
		carrier.catch_prey(prey)
		carrier.carry_anchor().position += Vector3(0.15, 0.23, -0.07)
		carrier.rotate_y(0.4)
		fauna.advance(0.1)
		assert(prey.global_position.is_equal_approx(carrier.carry_anchor().global_position))
		carrier.release_prey(Vector3.ZERO)


func test_butterfly_follows_local_muzzle_without_anchor() -> void:
	var insect: CharacterBody3D = fauna.butterflies[0]
	cat.catch_prey(insect)
	cat.position = Vector3.ONE
	cat.rotation.y = -PI / 2.0
	fauna.advance(0.1)
	assert(insect.global_position.is_equal_approx(Vector3(0.78, 1.12, 1.0)))


func test_meals_are_at_least_40_cm_apart() -> void:
	for mouse in fauna.mice:
		for other in fauna.mice:
			if mouse != other:
				assert(mouse.position.distance_to(other.position) >= 0.4)


class Warnings extends Logger:
	var messages := PackedStringArray()

	func _log_error(_function: String, _file: String, _line: int, code: String,
			rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			messages.append(code + rationale)


func test_missing_groups_warn_at_ready() -> void:
	garden.free()
	var warnings := Warnings.new()
	OS.add_logger(warnings)
	var empty := Population.instantiate()
	add_child(empty)
	OS.remove_logger(warnings)
	for group: String in ["food_spot", "burrow", "flower_patch"]:
		assert(group in " ".join(warnings.messages), "Groupe absent sans avertissement · " + group)


func test_mice_use_distinct_accessible_food_spots_when_available() -> void:
	for x in [-2, -4]:
		var id := StringName("grange_%d" % -x)
		garden._mark(id, Vector3(x, 0, 0), &"food_spot")
		Nav.add_link(id, &"graines", id)
	_spawn()
	for x in [0, -2, -4]:
		var center := Vector3(x, 0, 0)
		assert(fauna.mice.any(func(mouse: Node3D) -> bool:
			return mouse.position.distance_to(center) < 0.6))
