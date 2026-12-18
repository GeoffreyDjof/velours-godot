extends "fixture.gd"


func test_sister_hunts_and_miso_can_cut_the_same_route() -> void:
	start(&"young")
	assert(not mother and not fox)
	cat.position = GAP
	steps(0.1)
	assert(not fact(&"took_mother_place"))
	mouse.hear(Vector3.ZERO, 7.0, &"run")
	steps(0.2)
	assert(young.chasing == mouse and family.litter.sister.player.current_animation == &"run")
	assert(fact(&"took_mother_place"))
	steps(6.0)
	assert(family.litter.sister.position.distance_to(family.places.yard[0]) < 0.6)


func _cross() -> void:
	cat.position = PLANK + Vector3.FORWARD * 0.6
	steps(0.6)
	cat.position = PLANK + Vector3.BACK * 0.6
	steps(0.6)


func _confrontation() -> void:
	cat.position = NEST
	Clock.advance(Clock.DAY_SECONDS + young.visit_time - Clock.elapsed_seconds - 0.3)
	steps(0.1)
	assert(young.passage == Young.Passage.HOME)
	assert(until(func() -> bool: return young.passage == Young.Passage.FACING))
	assert(tom.player.current_animation == &"threat" and tom.opponent == family.litter.brother)
	assert(until(func() -> bool: return tom.state == Tom.State.CHASE))


func test_lowered_plank_alone_cannot_keep_brother() -> void:
	start(&"young")
	_cross()
	assert(not young.shown)
	Nav.open_link(&"planche")
	_confrontation()
	assert(until(func() -> bool: return young.passage == Young.Passage.GONE))
	assert(not family.litter.brother.visible and fact(&"brother_left") and not fact(&"brother_kept"))
	assert(family.litter.brother.position.distance_to(family.places.ridge) < 0.1)
	assert(Legacy.life.brother_relation == "gone")


func test_showing_open_plank_keeps_the_same_passage_next_evening() -> void:
	start(&"young")
	Nav.open_link(&"planche")
	_cross()
	assert(young.shown)
	_confrontation()
	assert(until(func() -> bool: return young.passage == Young.Passage.DETOUR))
	assert(fact(&"brother_kept") and not fact(&"brother_left"))
	assert(Legacy.life.brother_relation == "kept")
	assert(until(func() -> bool: return young.passage == Young.Passage.HOME))
	Clock.advance(Clock.CYCLE_SECONDS + Clock.DAY_SECONDS + young.visit_time - Clock.elapsed_seconds - 0.2)
	steps(0.1)
	assert(young.passage == Young.Passage.HOME)
	steps(0.2)
	assert(young.passage == Young.Passage.DETOUR)


func test_crossing_away_from_brother_does_not_show_him() -> void:
	start(&"young")
	Nav.open_link(&"planche")
	family.litter.brother.position = Vector3(15, 0, 0)
	_cross()
	assert(not young.shown)
