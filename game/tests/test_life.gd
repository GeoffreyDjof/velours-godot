extends "life_pilot.gd"


func test_full_life_and_a_new_kitten() -> void:
	await run()
	finish()


func _direct(age: StringName, saved := {}) -> void:
	Legacy.completion_file = "user://test-age-%d" % OS.get_process_id()
	Legacy.start_life(1234, false, age)
	Legacy.life.merge(saved)
	var error := get_tree().change_scene_to_file(Progress.MAIN)
	assert(error == OK)
	await _bind()
	await _ticks(6)


func test_old_cat_can_get_up_after_ten_minutes_and_remain_indefinitely() -> void:
	await _direct(&"old")
	Clock.advance(4000.0)
	await _hold(&"interact", 105)
	var last := ages.last
	assert(last.resting and not last.confirmed)
	await _ticks(3)
	await _hold(&"move_right", 5)
	assert(not last.resting and not last.confirmed and cat.is_physics_processing())
	assert(not get_tree().paused and not hud.get_node("Black").visible)
	await _hold(&"interact", 3)
	await _ticks(61)
	await _hold(&"interact", 2)
	assert(last.confirmed and get_tree().paused)
	last._process(6.0)
	assert(last.flashback and not game.get_node("Soundscape").grunt.playing)
	last._process(2.0)
	assert(not FileAccess.file_exists(Legacy.completion_file))
	finish()


func test_nest_finds_milk_before_thirty_seconds_even_without_input() -> void:
	await _direct(&"nest")
	Clock.time_scale = 6.0
	for tick in 300:
		if ages.leaving:
			break
		await get_tree().physics_frame
	assert(ages.leaving and Clock.elapsed_seconds < 30.0)
	assert(ages.nest.player.current_animation == &"sleep")
	assert(Legacy.journal.any(func(fact: Dictionary) -> bool:
		return fact.age == &"nest" and fact.id == &"nest_kneaded"))
	finish()


func test_turning_away_spares_the_brother() -> void:
	await _direct(&"nest")
	Clock.time_scale = 6.0
	Input.action_press(&"move_right")
	await _hold(&"move_forward", 145)
	Input.action_release(&"move_right")
	assert(ages.nest.player.current_animation == &"knead")
	assert(not ages.family.litter.bumped)
	finish()


func test_only_a_grounded_cat_can_choose_each_of_the_four_homes() -> void:
	await _direct(&"young")
	Clock.advance(Ages.SECOND_NIGHT)
	for key: StringName in [&"home_barn", &"home_lucien", &"home_loft", &"home_shelter"]:
		var spot := get_tree().get_first_node_in_group(key) as Marker3D
		cat.position = spot.global_position + Vector3.UP * 0.6
		assert(not ages._nearby_home())
		cat.position = spot.global_position + Vector3.UP * 0.025
		await _ticks(8)
		assert(ages._nearby_home() == spot, str(key, cat.position))
	assert(not Legacy.life.has("home"))
	finish()


func test_one_family_per_age() -> void:
	for age: StringName in Life.AGES:
		await _direct(age)
		assert(get_tree().get_nodes_in_group(&"family").size() == 1, str(age))
		assert(ages.family == game.get_node("Fauna").family)
		get_tree().unload_current_scene()
		Nav.clear()
	finish()


func test_kitten_timeout_saves_once_and_starts_winter() -> void:
	await _direct(&"kitten")
	var saves: Array[StringName] = []
	var saved := func(age: StringName) -> void: saves.append(age)
	Events.age_finished.connect(saved)
	Clock.advance(Clock.CYCLE_SECONDS)
	await _ticks(3)
	Events.age_finished.disconnect(saved)
	assert(saves == [&"kitten"] and Legacy.life.positions.size() == 3, str(saves))
	assert(ages.family.finished and ages.leaving)
	finish()


func test_double_press_does_not_confirm_last_sleep() -> void:
	await _direct(&"old")
	Clock.advance(601.0)
	await _hold(&"interact", 3)
	await _ticks(6)
	await _hold(&"interact", 2)
	assert(ages.last.resting and not ages.last.confirmed and not get_tree().paused)
	await _ticks(51)
	await _hold(&"interact", 2)
	assert(ages.last.confirmed)
	finish()


func test_confirmation_waits_for_the_question_even_if_already_resting() -> void:
	await _direct(&"old")
	await _hold(&"interact", 3)
	await _ticks(70)
	Clock.advance(600.0)
	await _ticks(8)
	assert(hud.get_node("AtPaws").text == Hud.FINAL)
	await _hold(&"interact", 2)
	assert(ages.last.resting and not ages.last.confirmed)
	finish()


func _mouse_at_paws() -> Node3D:
	Clock.time_scale = 0.0
	var mouse: Node3D = game.get_node("Fauna").mice[0]
	mouse.global_position = cat.paws.global_position
	await _ticks(2)
	assert(cat.prey_at_paws() == mouse)
	return mouse


func test_old_cat_catches_mouse_after_ten_minutes() -> void:
	await _direct(&"old")
	Clock.advance(601.0)
	var mouse := await _mouse_at_paws()
	await _hold(&"interact", 2)
	assert(cat.carried == mouse and not ages.last.resting)
	await _ticks(2)
	await _hold(&"interact", 2)
	assert(not cat.carried and not ages.last.resting)
	finish()


func test_old_cat_eats_after_ten_minutes() -> void:
	await _direct(&"old")
	Clock.advance(601.0)
	var bowl := get_tree().get_first_node_in_group(&"bowl") as Marker3D
	cat.global_position = bowl.global_position + Vector3.BACK * 0.35
	await _ticks(6)
	assert(cat.nearest_interaction() == bowl)
	await _hold(&"interact", 2)
	assert(cat.is_busy() and not ages.last.resting)
	finish()


func test_adult_sleep_at_paws_and_in_help() -> void:
	await _direct(&"adult", {"prompts": {"sleep": 3, "jump": 2}})
	var label: Label = hud.get_node("AtPaws")
	assert(not label.visible)
	Clock.advance(Life.profile().sleep_after_s)
	await _ticks(8)
	assert(label.is_visible_in_tree() and label.text == "E maintenu · dormir")
	assert("dormir" in game.get_node("HUD/Help").text.to_lower())
	var mouse := await _mouse_at_paws()
	assert(not label.visible)
	await _hold(&"interact", 2)
	assert(cat.carried == mouse and not ages.leaving)
	finish()


func test_sleep_counter_does_not_cross_ages() -> void:
	Legacy.start_life(1234, false, &"kitten")
	Legacy.life.prompts = {&"sleep": 3, &"jump": 2}
	Legacy.start_age(&"young")
	assert(Legacy.life.prompts == {&"jump": 2})
	finish()


func _at_shelter() -> Marker3D:
	await _direct(&"young")
	Clock.advance(Ages.SECOND_NIGHT)
	var shelter := get_tree().get_first_node_in_group(&"home_shelter") as Marker3D
	cat.global_position = shelter.global_position + Vector3.UP * 0.025
	await _ticks(8)
	assert(Clock.phase == Clock.NIGHT and ages._nearby_home() == shelter)
	return shelter


func test_young_home_requires_continuous_hold() -> void:
	await _at_shelter()
	await _hold(&"interact", 5)
	await _ticks(2)
	assert(not ages.leaving and not Legacy.life.has("home"))
	await _hold(&"interact", 88)
	assert(not ages.leaving)
	await _ticks(2)
	await _hold(&"interact", 91)
	assert(ages.leaving and Legacy.life.home == "home_shelter")
	finish()


func test_young_catch_and_release_do_not_choose_a_home() -> void:
	await _at_shelter()
	var mouse := await _mouse_at_paws()
	await _hold(&"interact", 95)
	assert(cat.carried == mouse and not ages.leaving)
	await _ticks(3)
	await _hold(&"interact", 95)
	assert(not cat.carried and not ages.leaving)
	finish()


func test_young_interaction_takes_priority_over_home() -> void:
	var shelter := await _at_shelter()
	var bowl := get_tree().get_first_node_in_group(&"bowl") as Marker3D
	bowl.global_position = shelter.global_position + Vector3.BACK * 0.35
	await _ticks(2)
	assert(not hud.get_node("AtPaws").visible)
	Input.action_press(&"interact")
	await _ticks(5)
	assert(cat.is_busy())
	await _ticks(125)
	Input.action_release(&"interact")
	assert(not ages.leaving and not Legacy.life.has("home"))
	finish()


func test_young_saves_group_even_if_marker_is_renamed() -> void:
	var shelter := await _at_shelter()
	shelter.name = "Remise"
	await _hold(&"interact", 91)
	assert(Legacy.life.home == "home_shelter")
	finish()


func test_old_obsolete_home_falls_back_to_cat_spawn() -> void:
	await _direct(&"old", {"home": "home_disparu"})
	var spawn := get_tree().get_first_node_in_group(&"cat_spawn") as Marker3D
	assert(cat.global_position.distance_to(spawn.global_position) < 0.05)
	assert(cat.model_scene.resource_path.ends_with("Vieux.tscn"))
	finish()


func test_old_ronce_sleeps_on_known_bed_instead_of_returning_to_box() -> void:
	await _direct(&"old", {"ronce_found_bed": true, "positions": {"ronce": [2, 0, -10]}})
	var ronce := game.get_node("Ronce")
	var bed := get_tree().get_first_node_in_group(&"cat_bed") as Marker3D
	assert(not game.has_node("World/Ferme/Carton"))
	assert(ronce.found_bed and ronce.global_position.distance_to(bed.global_position) < 0.1)
	await _check_nap(ronce)
	finish()


func test_old_ronce_sleeps_next_to_lucien_without_a_known_bed() -> void:
	await _direct(&"old")
	var ronce := game.get_node("Ronce")
	var bed := get_tree().get_first_node_in_group(&"cat_bed") as Marker3D
	assert(not ronce.found_bed and ronce.global_position.distance_to(bed.global_position) < 1.5)
	assert(ronce.global_position.y < 0.1 and not game.has_node("World/Ferme/Carton"))
	await _check_nap(ronce)
	finish()


func _check_nap(ronce: Node3D) -> void:
	var place := ronce.global_position
	game.get_node("World/Planche").lower()
	Events.noise_emitted.emit(place, 7.0, &"run", cat)
	Clock.time_scale = 60.0
	await _ticks(45)
	assert(ronce.state == &"nap" and ronce.visual.player.current_animation == &"sleep")
	assert(ronce.global_position.is_equal_approx(place))


func test_change_seed_after_album_starts_with_an_empty_world() -> void:
	await _direct(&"old")
	game.get_node("World/Planche").lower()
	Clock.advance(601.0)
	await _hold(&"interact", 65)
	await _ticks(2)
	await _hold(&"interact", 2)
	ages.last._process(6.0)
	ages.last._process(2.0)
	ages.progress.ending.advance(30.0)
	assert(hud.menu.visible and Legacy.world.passages == ["planche"])
	assert(game.get_node("World/Prairie")._wind.get_shader_parameter("flattened"))
	hud.change.pressed.emit()
	hud.field.text = "4567"
	hud.play.pressed.emit()
	await _bind()
	assert(Seed.game_seed == 4567 and Life.age == &"nest")
	assert(Legacy.world.is_empty() and not game.get_node("World/Planche").is_open())
	assert(not game.get_node("World/Prairie")._wind.get_shader_parameter("flattened"))
	finish()


func test_mouse_arriving_during_rest_takes_priority_over_confirmation() -> void:
	await _direct(&"old")
	Clock.advance(601.0)
	await _hold(&"interact", 65)
	await _ticks(3)
	var mouse := await _mouse_at_paws()
	await _hold(&"interact", 2)
	assert(cat.carried == mouse and not ages.last.confirmed and not ages.last.resting)
	finish()


func test_old_cat_pushes_the_plank_after_ten_minutes() -> void:
	await _direct(&"old")
	Clock.advance(601.0)
	var board := game.get_node("World/Planche") as Node3D
	cat.global_position = board.global_position + Vector3(0, 0.025, 0.9)
	await _ticks(6)
	await _hold(&"interact", 2)
	await _ticks(40)
	assert(board.is_open() and not ages.last.resting)
	finish()


func test_young_home_hold_is_cancelled_when_an_interaction_appears() -> void:
	await _at_shelter()
	Input.action_press(&"interact")
	await _ticks(50)
	var toy := preload("res://cat/tests/toy.gd").new()
	toy.add_to_group(&"interactable")
	game.add_child(toy)
	toy.global_position = cat.global_position + Vector3.RIGHT * 0.3
	await _ticks(3)
	assert(not hud.get_node("AtPaws").visible)
	toy.free()
	await _ticks(95)
	Input.action_release(&"interact")
	assert(not ages.leaving and not Legacy.life.has("home"))
	finish()
