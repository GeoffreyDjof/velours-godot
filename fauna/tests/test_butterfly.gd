extends "res://fauna/tests/fixture.gd"


func _line() -> void:
	var x := [0.0, 1.49, 2.98, 4.49, 6.1, 7.7]
	for i in 6:
		fauna.butterflies[i].position = Vector3(x[i], 0.22, 5)


func test_cascade_travels_one_hop_at_a_time_and_stops() -> void:
	_line()
	var insects: Array = fauna.butterflies
	cat.position = Vector3(-0.9, 0, 5)
	fauna.advance(0.1)
	assert(insects[0].state == insects[0].State.BURST)
	assert(insects[1].state == insects[1].State.PERCH)
	fauna.advance(0.1)
	assert(insects[1].state == insects[1].State.BURST)
	assert(insects[2].state == insects[2].State.PERCH)
	fauna.advance(0.1)
	assert(insects[2].state == insects[2].State.BURST)
	fauna.advance(0.6)
	assert(insects[0].position.y > 1.3)
	assert(insects[3].state == insects[3].State.PERCH)


func test_mouse_lifts_insect_inside_one_metre() -> void:
	_line()
	var first: CharacterBody3D = fauna.butterflies[0]
	red.position = first.position + Vector3.LEFT * 1.01
	fauna.advance(0.1)
	assert(first.state == first.State.PERCH)
	red.position = first.position + Vector3.LEFT * 0.99
	fauna.advance(0.1)
	assert(first.state == first.State.BURST)


func test_butterfly_escapes_unaided_after_one_second() -> void:
	var first: CharacterBody3D = fauna.butterflies[0]
	fauna.advance(0.5)
	cat.catch_prey(first)
	fauna.advance(59.0 / 60.0)
	assert(first.state == first.State.HELD and not first.can_be_caught())
	fauna.advance(1.0 / 60.0)
	assert(first.state == first.State.BURST and first.can_be_caught())
	assert(first.collision_layer == 4 and not cat.carried)
	fauna.advance(0.4)
	assert(first.position.y > 0.3)
	assert(absf(first.rotation.z) > 0.01)


func test_dawn_flower_choice_and_scare_take_separate_ticks() -> void:
	var first: CharacterBody3D = fauna.butterflies[0]
	Clock.phase = Clock.NIGHT
	fauna.advance(0.1)
	assert(first.state == first.State.NIGHT)
	cat.position = first.position
	Clock.phase = Clock.DAY
	fauna.advance(0.1)
	assert(first.state == first.State.FLUTTER)
	fauna.advance(0.1)
	assert(first.state == first.State.BURST)


func test_foraging_landing_at_night_then_dawn() -> void:
	var first: CharacterBody3D = fauna.butterflies[0]
	var start := first.position
	fauna.advance(6.0)
	assert(first.position != start)
	Clock.phase = Clock.NIGHT
	fauna.advance(5.0)
	var perch := first.position
	cat.position = perch
	fauna.advance(3.0)
	assert(first.position == perch)
	for insect in fauna.butterflies:
		assert(insect.state == insect.State.NIGHT)
	Clock.phase = Clock.DAY
	fauna.advance(0.5)
	assert(first.position != perch)
