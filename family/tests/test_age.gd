extends "fixture.gd"

var _clock_running := Clock.is_physics_processing()


func _ready() -> void:
	Clock.set_physics_process(false)


func _exit_tree() -> void:
	Clock.set_physics_process(_clock_running)
	super()


func _make_cat() -> CharacterBody3D:
	return preload("res://cat/Cat.tscn").instantiate()


func _key_e(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.keycode = KEY_E
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _hold_e() -> void:
	# Poser les pattes, puis laisser Godot distribuer l’appui au pas suivant.
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(cat.is_on_floor())
	_key_e(true)
	await get_tree().physics_frame
	for i in 89:
		await get_tree().physics_frame
	var early: bool = cat.is_busy()
	await get_tree().physics_frame
	_key_e(false)
	assert(not early)


func test_progress_before_family_saves_kitten_on_timeout() -> void:
	start(&"kitten", 1234, true)
	Clock.advance(720.0)
	steps(Fauna.STEP)
	assert(family.finished and Legacy.life.get("positions", {}).has("rousse"))


func test_kitten_without_family_saves_normally() -> void:
	start()
	family.free()
	Clock.advance(300.0)
	await _hold_e()
	assert(Legacy.life.has("positions"))


func test_sleep_requires_two_distinct_seen_gestures_and_the_nest() -> void:
	meal(false)
	steps(1.7)
	assert(mother.seen == [&"paw"])
	cat.position = NEST
	Clock.advance(300.0 - Clock.elapsed_seconds)
	await _hold_e()
	assert(not cat.is_busy() and not family.finished and not get_tree().paused)
	cat.position = Vector3(0.38, 0, 0.72)
	assert(until(func() -> bool: return &"drop" in mother.seen))
	# À la porte, E attraperait la souris que la mère vient de déposer.
	cat.position = NEST + Vector3.RIGHT
	await _hold_e()
	assert(not cat.carried and not cat.is_busy() and not family.finished)
	cat.position = NEST
	await _hold_e()
	assert(cat.is_busy() and family.finished and Legacy.life.has("positions"))


func test_only_player_sleep_triggers_one_ellipse() -> void:
	start()
	mother.seen.assign([&"paw", &"cut"])
	var ends: Array[bool] = []
	family.kitten_finished.connect(func() -> void: ends.append(family.finished))
	Clock.advance(300.0)
	assert(not family.can_sleep_at_nest(family.litter.brother))
	await _hold_e()
	assert(ends == [true] and Legacy.life.has("positions"))
	Clock.advance(420.0)
	steps(0.1)
	assert(ends == [true] and not get_tree().paused)


func test_change_age_updates_family_and_stops_kitten_sleep() -> void:
	start(&"adult")
	Legacy.start_age(&"kitten")
	assert(family.mother and family.fox and not family.tom)
	family.mother.seen.assign([&"paw", &"cut"])
	Clock.advance(299.99)
	await _hold_e()
	assert(not cat.carried and not cat.is_busy() and not family.finished)
	Clock.advance(0.01)
	await _hold_e()
	assert(family.finished and Legacy.life.has("positions"))
	Legacy.start_age(&"young")
	assert(not cat.is_busy() and not cat.can_sleep())
	assert(family.young and family.tom and not family.fox and not family.mother)
	assert(not family.finished and family.litter.siblings.size() in [2, 3])
	steps(0.1)


func test_sleep_threshold_follows_the_current_age() -> void:
	start(&"nest")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(cat.can_sleep())
	for age: StringName in [&"young", &"adult", &"old"]:
		Legacy.start_age(age)
		Clock.advance(599.99 if age == &"old" else 1919.99)
		assert(not cat.can_sleep())
		Clock.advance(0.01)
		assert(cat.can_sleep())


func test_change_age_reassigns_nest_and_gap_meals() -> void:
	start(&"adult")
	var pantry := _marker(&"nest_mouse", Vector3.ZERO)
	pantry.set_meta(&"nav_point", &"graines")
	family.places.pantry = pantry
	family.places.ambush = &"muret"
	Legacy.start_age(&"kitten")
	assert(fauna.mice[0]._food == pantry and fauna.mice[1]._food.has_meta(&"gap"))
	Legacy.start_age(&"young")
	assert(fauna.mice[0]._food.has_meta(&"gap") and fauna.mice[1]._food != pantry)
	Legacy.start_age(&"adult")
	assert(get_tree().get_nodes_in_group(&"prey").filter(func(node: Node) -> bool:
		return node is Mouse).size() == 3)
	for prey in fauna.mice:
		assert(not prey._food.has_meta(&"gap") and prey._food != pantry)
	assert(not fact(&"tomcat_faced"))
