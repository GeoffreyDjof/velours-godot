extends "fixture.gd"

const Ending := preload("res://progress/ending.gd")


func test_clock_and_snapshot_even_for_unknown_facts() -> void:
	_start()
	var data := {"place": {"x": 1}}
	for day in range(1, 4):
		Clock.advance(2.5 if day == 1 else Clock.CYCLE_SECONDS)
		Events.memory_recorded.emit(&"visite", data)
		var fact := progress.journal[day - 1]
		assert(fact.age == &"adult")
		assert(fact.cycle == day and fact.seconds == (day - 1) * 720 + 2.5)
	data.place.x = -1
	assert(progress.journal[0].data.place.x == 1)
	assert(Memories.choose(progress.journal).is_empty())


func test_one_fact_in_both_signal_orders_without_losing_repeats() -> void:
	_world()
	var mouse: Mouse = $Soir/Fauna.mice[0]
	var butterfly: Node = $Soir/Fauna.butterflies[0]
	Events.passage_opened.emit(&"planche")
	Events.memory_recorded.emit(&"plank_pushed", {"side": 1})
	Events.passage_opened.emit(&"planche")
	Events.memory_recorded.emit(&"mouse_caught", {"prey": mouse.name})
	Events.prey_caught.emit(mouse)
	Events.prey_caught.emit(butterfly)
	Events.memory_recorded.emit(&"butterfly_caught", {"flower": 3})
	assert(progress.journal.size() == 3)
	assert(progress.journal[0].data.side == 1 and progress.legacy.passages == ["planche"])
	assert(progress.journal[1].id == &"mouse_caught")
	assert(progress.journal[2].id == &"butterfly_caught" and progress.journal[2].data.flower == 3)
	Clock.advance(1.0)
	Events.prey_caught.emit(mouse)
	Events.prey_caught.emit($Soir/Fauna.mice[1])
	assert(progress.journal.size() == 5)


func test_night_return_requires_leaving_and_coming_back_alone() -> void:
	_world()
	var bed: Node3D = get_tree().get_first_node_in_group(&"cat_bed")
	var ronce := Node3D.new()
	add_child(ronce)
	ronce.add_to_group(&"ronce")
	ronce.position = bed.position
	for i in 3:
		cat.position = bed.position + Vector3.RIGHT * 9.0
		progress._physics_process(0.1)
		cat.position = bed.position
		progress._physics_process(0.1)
		if i == 0:
			Clock.advance(480.0)
		if i == 1:
			ronce.position += Vector3.RIGHT * 10
		if i < 2:
			assert(progress.journal.is_empty())
	assert(progress.journal.size() == 1 and progress.journal[0].id == &"home_alone")
	Events.memory_recorded.emit(&"ronce_found_bed", {})
	Events.ronce_changed.emit(&"nap")
	assert(progress.journal.size() == 2)
	ronce.position = bed.position
	Events.ronce_changed.emit(&"nap")
	assert(progress.journal.back().id == &"ronce_returned")


func test_the_night_return_follows_the_chosen_home() -> void:
	Legacy.life.home = "home_shelter"
	_world()
	var shelter := get_tree().get_first_node_in_group(&"home_shelter") as Marker3D
	var bed := get_tree().get_first_node_in_group(&"cat_bed") as Node3D
	Clock.advance(480.0)
	cat.global_position = bed.global_position
	progress._physics_process(0.1)
	assert(not progress.journal.any(func(fact: Dictionary) -> bool: return fact.id == &"home_alone"))
	cat.global_position = shelter.global_position
	progress._physics_process(0.1)
	assert(progress.journal.back().id == &"home_alone")
	assert(progress.journal.back().data.position == shelter.global_position)


func test_discovery_and_first_nap_are_not_a_return() -> void:
	_world()
	var ronce := Node3D.new()
	add_child(ronce)
	ronce.add_to_group(&"ronce")
	ronce.global_position = get_tree().get_first_node_in_group(&"cat_bed").global_position
	Events.ronce_changed.emit(&"follow")
	Events.memory_recorded.emit(&"ronce_found_bed", {})
	Events.ronce_changed.emit(&"nap")
	assert(progress.journal.size() == 1 and progress.journal[0].id == &"ronce_found_bed")
	Events.memory_recorded.emit(&"ronce_returned", {})
	assert(progress.journal.size() == 1)
	progress._physics_process(1.0)
	Events.ronce_changed.emit(&"nap")
	assert(progress.journal.size() == 1)
	Events.ronce_changed.emit(&"sit")
	Events.ronce_changed.emit(&"nap")
	assert(progress.journal.size() == 2 and progress.journal.back().id == &"ronce_returned")
	progress._physics_process(1.0)
	Events.ronce_changed.emit(&"nap")
	assert(progress.journal.size() == 2)


func test_silent_departure_requires_more_than_four_metres() -> void:
	_world()
	var ronce := Node3D.new()
	add_child(ronce)
	ronce.add_to_group(&"ronce")
	var bed: Node3D = get_tree().get_first_node_in_group(&"cat_bed")
	ronce.global_position = bed.global_position
	Events.memory_recorded.emit(&"ronce_found_bed", {})
	for distance: float in [4.0, 4.1]:
		ronce.global_position = bed.global_position + Vector3.RIGHT * distance
		progress._physics_process(0.1)
		ronce.global_position = bed.global_position
		Events.ronce_changed.emit(&"nap")
		assert(progress.journal.size() == (1 if distance == 4.0 else 2))
	assert(progress.journal.back().id == &"ronce_returned")


func test_repeated_facts_still_leave_one_real_memory_per_day() -> void:
	_start()
	Events.memory_recorded.emit(&"ronce_sat", {})
	Events.memory_recorded.emit(&"first_climb", {})
	Clock.advance(720.0)
	Events.memory_recorded.emit(&"ronce_sat", {})
	Clock.advance(720.0)
	Events.memory_recorded.emit(&"first_climb", {})
	Events.memory_recorded.emit(&"mouse_caught", {"kind": &"squeak"})
	var result := Memories.choose(progress.journal)
	assert(result.size() == 3 and result[2].kind == &"squeak")
	var expected := [&"first_climb", &"ronce_sat", &"mouse_caught"]
	for i in result.size():
		assert(result[i].age == &"adult")
		assert(result[i].cycle == i + 1 and result[i].id == expected[i])
	assert(result == Memories.choose(progress.journal))


func test_repeated_facts_with_three_candidates_per_day_depend_on_the_seed() -> void:
	_start()
	for day: Array in [
		[&"ronce_sat", &"first_climb", &"butterfly_caught"],
		[&"ronce_called", &"home_alone", &"plank_pushed"],
		[&"mouse_caught", &"ronce_called", &"lucien_woken"],
	]:
		for id: StringName in day:
			Events.memory_recorded.emit(id, {})
		Clock.advance(Clock.CYCLE_SECONDS)
	var expected := [&"butterfly_caught", &"plank_pushed", &"mouse_caught"]
	assert(_selected_ids() == expected, str(_selected_ids()))
	progress.journal.reverse()
	assert(_selected_ids() == expected)
	Seed.game_seed = 1235
	assert(_selected_ids() == [&"first_climb", &"home_alone", &"ronce_called"])


func _selected_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for memory in Memories.choose(progress.journal):
		ids.append(memory.id)
	return ids


func test_no_filler_or_duplicate_when_only_one_fact_repeats() -> void:
	_start()
	for i in 3:
		Events.memory_recorded.emit(&"ronce_called", {})
		Clock.advance(720.0)
	var result := Memories.choose(progress.journal)
	assert(result.size() == 1 and result[0].id == &"ronce_called")
	assert(result[0].kind == &"ronce_meow")


func test_short_unique_memories_with_playable_sounds() -> void:
	assert(Memories.LINES.size() <= 27)
	for id: StringName in [&"nest_kneaded", &"winter", &"home_chosen", &"adult_sleep", &"last_sleep"]:
		assert(Memories.LINES.has(id))
	for id: StringName in [&"brother_bumped", &"paw_copied", &"fox_seen", &"fox_escaped_under_door",
			&"took_mother_place", &"brother_kept", &"brother_left", &"tomcat_faced"]:
		assert(Memories.LINES.has(id) and Memories.LINES[id][0].begins_with("Je "))
	var phrases: Array[String] = []
	for line: Array in Memories.LINES.values():
		var length := String(line[0]).split(" ", false).size()
		assert(length > 0 and length < 12 and line[0] not in phrases)
		assert(Ending.SOUNDS[line[1]] is AudioStream)
		phrases.append(line[0])


func test_escape_keeps_the_targets_squeak_once() -> void:
	_world()
	var mouse: Mouse = $Soir/Fauna.mice[0]
	_pounce(mouse.global_position)
	Events.noise_emitted.emit(mouse.global_position, 1.0, &"squeak", mouse)
	$Soir/Fauna.advance(0.1)
	progress._physics_process(0.1)
	Events.memory_recorded.emit(&"mouse_escaped", {"prey": mouse.name})
	assert(progress.journal.size() == 1)
	assert(Memories.choose(progress.journal)[0].kind == &"squeak")


func test_new_facts_after_clock_stops_are_not_duplicates() -> void:
	_start()
	Clock.advance(Clock.TOTAL_SECONDS)
	Events.memory_recorded.emit(&"ronce_sat", {})
	Events.memory_recorded.emit(&"ronce_sat", {})
	progress._physics_process(5.0)
	Events.memory_recorded.emit(&"ronce_sat", {})
	assert(progress.journal.size() == 2)


func test_five_distinct_memories_in_age_order_across_scene_changes() -> void:
	Legacy.start_life(1234, false)
	var ids := [&"first_climb", &"mouse_caught", &"butterfly_caught", &"ronce_sat", &"home_alone"]
	for i in Life.AGES.size():
		Legacy.start_age(Life.AGES[i])
		_start()
		Events.memory_recorded.emit(ids[i], {"kind": &"rustle"})
		if i > 0:
			Clock.advance(Clock.CYCLE_SECONDS)
			Events.memory_recorded.emit(ids[i - 1], {})
		progress.free()
	var result := Memories.choose(Legacy.journal)
	assert(result.size() == 5)
	for i in result.size():
		assert(result[i].age == Life.AGES[i] and result[i].id == ids[i])
		assert(result[i].cycle == 1 and result[i].kind == &"rustle")
	Legacy.journal.reverse()
	assert(result == Memories.choose(Legacy.journal))


func test_same_tick_in_two_ages_records_both_but_never_repeats_a_line() -> void:
	_start()
	for age: StringName in [&"kitten", &"young"]:
		Legacy.start_age(age)
		Events.memory_recorded.emit(&"mouse_escaped", {})
		Events.memory_recorded.emit(&"mouse_escaped", {})
	assert(progress.journal.size() == 2)
	assert(progress.journal[0].age == &"kitten" and progress.journal[1].age == &"young")
	var result := Memories.choose(progress.journal)
	assert(result.size() == 1 and result[0].id == &"mouse_escaped")


func test_adult_in_a_life_with_silent_earlier_ages_keeps_one_memory() -> void:
	Legacy.start_life(1234, false)
	Legacy.start_age(&"adult")
	_world()
	Events.memory_recorded.emit(&"first_climb", {})
	Clock.advance(Clock.CYCLE_SECONDS)
	Events.memory_recorded.emit(&"mouse_escaped", {})
	Events.sleep_requested.emit(cat)
	assert(progress.ending.memories.size() == 1)
	assert(progress.ending.memories[0].age == &"adult")


func test_recorded_ridge_and_shared_breach_replay_by_seed() -> void:
	_start()
	Events.memory_recorded.emit(&"ronce_breach_shared", {"passage": &"planche"})
	assert(_selected_ids() == [&"ronce_breach_shared"])
	Clock.advance(Clock.CYCLE_SECONDS)
	Events.memory_recorded.emit(&"ridge_reached", {})
	assert(_selected_ids() == [&"ronce_breach_shared", &"ridge_reached"])
	Events.memory_recorded.emit(&"mouse_escaped", {})
	var chosen := Memories.choose(progress.journal)
	progress.journal.reverse()
	assert(chosen == Memories.choose(progress.journal))
