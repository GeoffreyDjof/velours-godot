extends "res://family/tests/fixture.gd"


func _wall(pos: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.08, 2.0, 12.0)
	wall.add_child(shape)
	wall.position = pos + Vector3.UP
	garden.add_child(wall)


func test_nearest_rejects_points_behind_wall_from_either_end() -> void:
	start(&"adult")
	_wall(Vector3.RIGHT * 0.25)
	tom.position = Vector3.RIGHT * 0.5
	assert(tom._nearest(tom.position) == &"impasse")
	assert(tom._nearest(Vector3.LEFT) == &"graines")


func test_animal_cannot_walk_through_thin_wall_even_in_one_step() -> void:
	start()
	mother.position = Vector3.LEFT
	_wall(Vector3.ZERO)
	for i in 5:
		mother.travel(Vector3.RIGHT, 1.0, 4.0)
	assert(mother.position.x < 0.0)


func test_fox_waits_instead_of_crossing_wall_at_path_end() -> void:
	start()
	var across := Vector3.RIGHT * -signf(fox.position.x)
	_wall(across * 0.25)
	cat.position = across * 0.45 + Vector3.BACK
	Clock.advance(480.0)
	for i in 300:
		fox.advance(Fauna.STEP, [])
		if fox.state == Fox.State.DOOR:
			break
	assert(fox.state == Fox.State.DOOR and not fox.cornered)
	assert(fox.position.distance_to(Vector3.BACK) < 0.1)


func test_fox_stays_on_links_even_with_clear_view_of_kitten() -> void:
	start()
	cat.position = Vector3(1.9, 0, -0.5)
	Clock.advance(480.0)
	for i in 240:
		fox.advance(Fauna.STEP, [])
		assert(is_equal_approx(fox.position.z, 1.0) or is_zero_approx(fox.position.x))
	assert(fox.state == Fox.State.DOOR and not fox.cornered)


func test_fox_reaches_a_kitten_partway_along_the_first_link() -> void:
	start()
	cat.position = fox.position.move_toward(Vector3.BACK, 2.0)
	Clock.advance(480.0)
	for i in 60:
		fox.advance(Fauna.STEP, [])
	assert(fox.state == Fox.State.CORNER and fox.cornered == cat)
	assert(fox.position.distance_to(cat.position) < 0.45)


func _wait_at_door(target: Vector3) -> void:
	cat.position = target
	Clock.advance(Clock.DAY_SECONDS + Clock.DUSK_SECONDS)
	for i in 300:
		fox.advance(Fauna.STEP, [])
		assert(not family.places.inside(fox.position) and not fox.cornered)
		if fox.state == Fox.State.DOOR:
			break
	assert(fox.state == Fox.State.DOOR and fox.position.distance_to(family.places.threshold) < 0.07)


func test_fox_leaves_kitten_at_back_of_barn_alone() -> void:
	start()
	var back := DOOR + Vector3(3.2, 0, -8.0)
	_wait_at_door(back)
	assert(family.places.inside(back))
	assert(not family.places.inside(DOOR + Vector3(4.5, 0, -2.0)))


func test_fox_leaves_miso_by_luciens_bed_at_night() -> void:
	start()
	_wait_at_door(garden.get_node("home_bed").position + Vector3(0.7, 0.54, 0.2))


func test_fox_patrol_then_threshold_and_escape_under_door() -> void:
	start()
	var origin := fox.position
	steps(1.0)
	assert(fox.position != origin and fox.state == Fox.State.PATROL)
	Clock.advance(Clock.DAY_SECONDS + 22)
	cat.position = DOOR + Vector3.BACK * 0.9
	family.litter.sister.position = cat.position
	steps(0.1)
	assert(fox.state == Fox.State.HUNT and fact(&"fox_seen"))
	cat.position = DOOR + Vector3.FORWARD * 0.1
	steps(0.1)
	assert(fact(&"fox_escaped_under_door"))
	assert(until(func() -> bool: return fox.state == Fox.State.DOOR))
	assert(fox.position.distance_to(DOOR) < 0.65 and not family.places.inside(fox.position))
	assert(family.places.inside(family.litter.sister.position))
	var stop := fox.position
	steps(2.0)
	assert(stop == fox.position)
	steps(6.0)
	assert(fox.position != stop)


func test_night_corner_summons_mother_and_all_survive() -> void:
	start()
	Clock.advance(Clock.DAY_SECONDS + Clock.DUSK_SECONDS)
	var brother := family.litter.brother
	brother.position = fox.position + Vector3.RIGHT * 0.3
	steps(0.1)
	assert(fox.cornered == brother and mother.state == Mother.State.RESCUE)
	assert(brother.player.current_animation == &"lie")
	assert(until(func() -> bool: return mother.position.distance_to(brother.position) < 0.45))
	steps(4.0)
	assert(not fox.cornered and brother.visible and brother.is_inside_tree())
	assert(not fact(&"fox_escaped_under_door"))


func test_adult_without_an_encounter_keeps_tomcat_out_of_journal() -> void:
	start(&"adult")
	Clock.advance(Clock.DAY_SECONDS)
	steps(2.0)
	assert(tom.visible and tom.state == Tom.State.GUARD)
	Clock.advance(Clock.DUSK_SECONDS)
	steps(0.1)
	assert(not tom.visible and not fact(&"tomcat_faced"))


func test_tomcat_guards_only_at_dusk_and_can_yield_or_chase_and_swipe() -> void:
	start(&"adult")
	assert(not mother and not fox and not tom.visible)
	cat.position = GAP + Vector3.FORWARD * 0.9
	steps(0.2)
	assert(not fact(&"tomcat_faced"))
	Clock.advance(Clock.DAY_SECONDS)
	steps(0.1)
	assert(tom.visible and tom.player.current_animation == &"threat" and fact(&"tomcat_faced"))
	var yielded := false
	var chased := false
	var swiped := false
	var before := cat.position
	for i in 900:
		steps(0.1)
		yielded = yielded or (tom.state == Tom.State.YIELD and tom.position.distance_to(GAP) > 1.5)
		chased = chased or tom.state == Tom.State.CHASE
		swiped = swiped or (tom.state == Tom.State.SWIPE and tom.player.current_animation == &"attack")
		if yielded and chased and swiped:
			break
	assert(yielded and chased and swiped and cat.position == before)
	Clock.advance(120.0)
	steps(0.1)
	assert(not tom.visible)
	start(&"old")
	assert(not family.tom and not family.fox and not family.mother)


func test_young_miso_faces_the_tomcat_before_the_brother_arrives() -> void:
	start(&"young")
	cat.position = GAP + Vector3.FORWARD
	Clock.advance(Clock.DAY_SECONDS)
	steps(0.1)
	assert(tom.state == Tom.State.THREAT and tom.opponent == cat)
	assert(fact(&"tomcat_faced") and not fact(&"brother_left"))


func test_fox_escape_requires_the_threshold() -> void:
	start()
	Clock.advance(400.0)
	cat.position = DOOR + Vector3(1.0, 0, 0.1)
	steps(0.1)
	cat.position.z -= 0.2
	steps(0.1)
	assert(fact(&"fox_seen") and not fact(&"fox_escaped_under_door"))
