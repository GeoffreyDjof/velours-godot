extends "fixture.gd"


func test_litter_has_distinct_places_and_brother_moves_only_at_contact() -> void:
	start(&"nest")
	var litter := family.litter
	assert(litter.members.size() in [3, 4] and litter.members[0].name == &"Miso")
	var positions: Array[Vector3] = []
	for member in litter.members:
		assert(member.place not in positions and member.coat and member.name)
		positions.append(member.place)
	assert(litter.sister != litter.brother and mother.player.current_animation == &"lie_nursing")
	steps(0.1)
	assert(not fact(&"brother_bumped"))
	var before := litter.brother.position
	cat.position = before
	steps(0.2)
	assert(fact(&"brother_bumped") and litter.brother.position != before)
	assert(Legacy.journal.size() == 1 and Legacy.journal[0].age == &"nest")


func test_bump_follows_brother_even_if_rotated_and_centred() -> void:
	start(&"nest")
	var brother := family.litter.brother
	brother.rotation.y = 0.0
	family.litter.members[1].place.x = 0.0
	brother.position = NEST
	cat.position = brother.to_global(Vector3.RIGHT * 0.10)
	steps(Fauna.STEP)
	assert(not fact(&"brother_bumped"))
	cat.position = brother.to_global(Vector3.FORWARD * 0.10)
	steps(Fauna.STEP)
	assert(fact(&"brother_bumped") and brother.position.is_equal_approx(NEST + Vector3.BACK * 0.10))


func test_bump_at_same_pivot_still_moves_brother() -> void:
	start(&"nest")
	var brother := family.litter.brother
	family.litter.members[1].place.x = 0.0
	cat.position = brother.position
	steps(Fauna.STEP)
	assert(is_equal_approx(brother.position.distance_to(cat.position), 0.10))


func test_sloping_threshold_keeps_the_straw_on_the_floor() -> void:
	start()
	Nav.add_point(&"entree", DOOR + Vector3.FORWARD)
	Nav.add_point(&"seuil", DOOR + Vector3.BACK + Vector3.UP)
	Nav.add_link(&"porte_basse", &"seuil", &"entree")
	var places := Family.Places.new(get_tree())
	assert(places.outside.is_equal_approx(Vector3.BACK))
	assert(places.straw.is_equal_approx(NEST + Vector3.BACK * 0.8))


func test_guide_halts_turns_and_returns_beyond_twelve_metres() -> void:
	start()
	mouse._hide()
	mouse._timer = 60.0
	assert(until(func() -> bool: return mother.state == Mother.State.LOOK))
	var stop := mother.position
	steps(0.7)
	assert(stop == mother.position and mother.basis.z.dot(stop.direction_to(cat.position)) > 0.95)
	cat.position = stop + Vector3.LEFT * 12.0
	steps(0.1)
	assert(mother.state == Mother.State.LOOK)
	cat.position.x -= 0.1
	steps(0.1)
	assert(mother.state == Mother.State.FETCH)
	assert(until(func() -> bool: return mother.position.distance_to(cat.position) < 1.3))


func test_still_kitten_copies_paw_and_live_mouse_resumes_meal() -> void:
	meal(false)
	assert(mother.player.current_animation == &"paw_raised")
	assert(mouse.state == Mouse.State.LISTEN and &"paw" in mother.seen)
	assert(until(func() -> bool: return mouse.state == Mouse.State.EAT))
	assert(Clock.elapsed_seconds >= 0.7 and Clock.elapsed_seconds <= 1.65)
	assert(fact(&"paw_copied"))


func test_run_interrupts_meal_and_no_credit_for_copy() -> void:
	meal(false)
	cat.velocity = Vector3.RIGHT * 6.0
	steps(0.2)
	assert(mouse.state == Mouse.State.FLEE and not fact(&"paw_copied"))


func test_walking_in_place_cannot_hold_the_paw_forever() -> void:
	meal(false)
	cat.velocity = Vector3.RIGHT * 0.8
	steps(5.6)
	assert(mother.state == Mother.State.PAW and mouse.state == Mouse.State.LISTEN)
	steps(0.5)
	assert(mother.state != Mother.State.PAW and mouse.state == Mouse.State.FLEE)
	assert(not fact(&"paw_copied"))


func test_mouse_flees_at_close_range_during_lesson() -> void:
	meal(false)
	cat.position = mouse.position + Vector3.BACK * 0.55
	steps(0.1)
	assert(mouse.state == Mouse.State.FLEE and mother.state != Mother.State.PAW)


func test_listener_sees_a_slow_approach_beyond_thirty_centimetres() -> void:
	meal(false, Vector3.BACK * 1.5)
	mouse.rotation.y = PI
	cat.velocity = Vector3.FORWARD * 0.5
	_approach(34)
	assert(mouse.state == Mouse.State.LISTEN)
	_approach(6)
	assert(mouse.state == Mouse.State.FLEE and not fact(&"paw_copied"))


func _approach(ticks: int) -> void:
	for tick in ticks:
		cat.position += cat.velocity * Fauna.STEP
		steps(Fauna.STEP)


func _unseen_drop() -> void:
	meal(true)
	assert(until(func() -> bool: return mother.state == Mother.State.CARRY))
	cat.position = Vector3.RIGHT * 7.0
	assert(until(func() -> bool: return mother.state == Mother.State.DROP))
	assert(&"drop" not in mother.seen)


func test_late_witness_of_drop() -> void:
	_unseen_drop()
	steps(0.2)
	cat.position = NEST
	steps(Fauna.STEP)
	assert(&"drop" in mother.seen)


func test_late_witness_of_retry() -> void:
	_unseen_drop()
	steps(0.18)
	Events.noise_emitted.emit(mouse.position, 1.0, &"pounce_land", cat)
	steps(Fauna.STEP)
	assert(mother.state == Mother.State.RETRY and &"drop" not in mother.seen)
	cat.position = NEST
	steps(Fauna.STEP)
	assert(&"drop" in mother.seen)


func _another_meal() -> void:
	steps(5.0)
	mouse.position = Vector3.BACK * 0.01
	mouse._eat()
	mouse.rotation.y = 0.0
	mother.position = Vector3.BACK * 0.62
	cat.position = Vector3(0.38, 0, 0.72)
	steps(0.2)


func test_only_two_unseen_deliveries_per_day() -> void:
	_unseen_drop()
	_another_meal()
	assert(until(func() -> bool: return mother.state == Mother.State.CARRY))
	cat.position = Vector3.RIGHT * 7.0
	assert(until(func() -> bool: return mother.state == Mother.State.DROP))
	assert(&"drop" not in mother.seen)
	_another_meal()
	assert(mother.state == Mother.State.PAW)


func test_drop_reuses_living_prey_and_miso_can_keep_it() -> void:
	release_mouse()
	assert(mouse.state == Mouse.State.FLEE and mouse.get_node("Model").visible)
	assert(mouse.position.is_equal_approx(family.places.straw) and &"drop" in mother.seen)
	assert(not fact(&"mouse_caught"))
	cat.catch_prey(mouse)
	cat.noise(&"pounce_land", 1.0)
	steps(0.6)
	assert(cat.carried == mouse and mother.retries == 0 and fact(&"mouse_caught"))


func test_exactly_one_retry_after_missed_pounce() -> void:
	release_mouse()
	cat.position = mouse.position + Vector3.RIGHT * 0.5
	cat.noise(&"pounce_land", 1.0)
	assert(until(func() -> bool: return mother.state == Mother.State.CARRY, 0.5))
	assert(mother.retries == 1 and mouse.state == Mouse.State.CARRIED)
	assert(until(func() -> bool: return mother.state == Mother.State.DROP))
	cat.noise(&"pounce_land", 1.0)
	steps(0.2)
	assert(mouse.state == Mouse.State.FLEE and mother.retries == 1)


func test_retry_misses_a_mouse_that_has_a_head_start() -> void:
	release_mouse()
	steps(0.28)
	cat.position = mouse.position + Vector3.RIGHT * 0.4
	cat.noise(&"pounce_land", 1.0)
	steps(0.5)
	assert(mother.retries == 1 and mouse.state == Mouse.State.FLEE)


func test_mother_does_not_take_back_an_uncontested_drop_on_a_timer() -> void:
	release_mouse()
	steps(3.1)
	assert(mother.retries == 0 and mouse.state != Mouse.State.CARRIED)


func test_cut_reaches_gap_before_mouse_and_changes_its_flight() -> void:
	start()
	mother.position = Vector3(1, 0, -1)
	mouse.hear(Vector3.ZERO, 7.0, &"run")
	assert(until(func() -> bool: return mother.state == Mother.State.WAIT))
	assert(mother.position.distance_to(GAP) < 0.2 and mother.player.current_animation == &"pounce_ready")
	assert(mouse.position.x < GAP.x and &"cut" in mother.seen)
	steps(0.5)
	assert(mouse.position.x < GAP.x and mouse.state != Mouse.State.CARRIED)


func test_dusk_brings_litter_back_to_nest() -> void:
	start()
	steps(1.0)
	Clock.advance(Clock.DAY_SECONDS)
	steps(2.0)
	assert(mother.state == Mother.State.HOME and mother.position.distance_to(NEST) < 0.4)
	for child in family.litter.siblings:
		assert(child.position.distance_to(NEST) < 0.35 and child.player.current_animation == &"sleep")


func test_twelve_minute_limit_even_without_lessons() -> void:
	start()
	Clock.advance(719.9)
	steps(0.05)
	assert(not family.finished)
	steps(0.1)
	assert(family.finished and mother.seen.is_empty())


func test_lucarne_in_both_directions_while_kitten_can_go_under_door() -> void:
	start()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(6, 0.45, 0.1)
	wall.position = DOOR + Vector3.UP * 0.415
	wall.add_child(shape)
	garden.add_child(wall)
	var inside := DOOR + Vector3.FORWARD * 1.15
	var yard := DOOR + Vector3.BACK * 1.15
	Nav.add_point(&"cour_haute", yard)
	Nav.add_point(&"fenil", inside)
	Nav.add_link(&"lucarne", &"cour_haute", &"fenil", mother.species)
	mother.position = inside
	for dest: Vector3 in [yard, inside]:
		var apex := 0.0
		for i in 60:
			if mother.travel(dest, Fauna.STEP, 1.5):
				break
			apex = maxf(apex, mother.position.y)
		assert(apex >= 1.09 and apex <= 1.11)
		assert(mother.position.distance_to(dest) < 0.05)
	var brother := family.litter.brother
	brother.position = yard
	for i in 120:
		brother.travel(inside, Fauna.STEP, 2.0, &"run")
		assert(brother.position.y < 0.01)
	assert(brother.position.distance_to(inside) < 0.05)


func test_wait_begins_at_last_step_and_running_overrides_it() -> void:
	meal(false)
	cat.velocity = Vector3.RIGHT * 0.8
	steps(1.7)
	assert(mouse.state == Mouse.State.LISTEN and not fact(&"paw_copied"))
	cat.velocity = Vector3.ZERO
	var stop := Clock.elapsed_seconds
	assert(until(func() -> bool: return mouse.state == Mouse.State.EAT))
	var quiet := Clock.elapsed_seconds - stop
	assert(quiet >= 0.7 and quiet <= 1.6 + 0.0001 and fact(&"paw_copied"))
