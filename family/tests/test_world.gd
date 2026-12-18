extends "fixture.gd"


func _farm(age: StringName) -> void:
	Legacy.start_life(1234, false)
	Legacy.start_age(age)
	var world := preload("res://world/World.tscn").instantiate()
	add_child(world)
	cat = Cat.new()
	cat.add_to_group(&"player_cat")
	var spawn := get_tree().get_first_node_in_group(&"nest_spawn") as Marker3D
	if spawn:
		cat.position = spawn.global_position
	add_child(cat)
	add_child(preload("res://progress/Progress.tscn").instantiate())
	fauna = preload("res://fauna/Fauna.tscn").instantiate()
	add_child(fauna)
	fauna.set_physics_process(false)
	family = fauna.family
	if family:
		mother = family.mother
		fox = family.fox


func _has_places() -> bool:
	var nest := get_tree().get_first_node_in_group(&"nest_spawn")
	var gap := get_tree().get_first_node_in_group(&"tomcat_gap")
	if nest and gap:
		assert(family)
		return true
	# La carte doit fournir le nid et la brèche ensemble.
	assert(not ResourceLoader.exists("res://world/places.gd") and not family and not nest and not gap)
	push_warning("SKIP")
	return false


# Le chaton suit sa mère sur les chemins de la ferme, avec les trois souris en jeu.
func test_kitten_meets_family_only_on_a_farm_with_a_nest() -> void:
	_farm(&"kitten")
	assert(fauna.mice.size() == 3)
	if not _has_places():
		return
	assert(mother and fox and family.places.homes.size() >= 4)
	var jumped := false
	for i in 1200:
		if i > 50:
			cat.position = cat.position.move_toward(mother.position + Vector3.RIGHT * 0.62, 0.25)
		steps(0.1)
		jumped = jumped or mother.position.y > 0.95
		if mother.seen.size() == 3:
			break
	print("Ferme · ", mother.seen, " à %.1f s" % Clock.elapsed_seconds)
	assert(mother.seen.size() == 3 and jumped)
	Clock.advance(400.0 - Clock.elapsed_seconds)
	cat.position = family.places.nest
	assert(until(func() -> bool: return fox.state == Fox.State.DOOR, 25.0))
	assert(fox.position.distance_to(family.places.threshold) < 0.1)
	assert(not family.places.inside(fox.position))
	steps(20.0)
	assert(mother.position.distance_to(family.places.mother) < 0.1)
	for child in family.litter.siblings:
		assert(child.position.distance_to(family.places.nest) < 0.4)


func test_brother_follows_the_ridge_route_when_the_gap_exists() -> void:
	_farm(&"young")
	if not _has_places():
		return
	Clock.advance(360.0)
	assert(until(func() -> bool: return family.young.passage == Young.Passage.GONE, 100.0))
	assert(family.litter.brother.position.distance_to(family.places.ridge) < 0.1)


func test_adult_journal_has_no_confrontation_away_from_gap() -> void:
	_farm(&"adult")
	cat.position = Vector3(15, 0, 15)
	Clock.advance(Clock.DAY_SECONDS)
	steps(2.0)
	assert(not fact(&"tomcat_faced"))
	if not _has_places():
		return
	assert(family.tom and family.tom.visible)
	cat.position = family.places.gap
	steps(0.1)
	assert(fact(&"tomcat_faced"))


func test_real_fox_stops_at_threshold_for_each_home() -> void:
	_farm(&"kitten")
	if not _has_places():
		return
	Clock.advance(480.0)
	for id: StringName in [&"home_barn", &"home_lucien", &"home_loft", &"home_shelter"]:
		var home := get_tree().get_first_node_in_group(id) as Marker3D
		assert(home)
		cat.position = home.position + Vector3.RIGHT * 0.6
		for i in 1800:
			fox.advance(Fauna.STEP, [])
			assert(not fox.cornered and not family.places.inside(fox.position))
			if fox.state == Fox.State.DOOR:
				break
		assert(fox.state == Fox.State.DOOR and fox.position.distance_to(family.places.threshold) < 0.1,
				str(id, fox.state, fox.position))
		fox.advance(7.1, [])
		assert(fox.state == Fox.State.RETREAT)
		for i in 1800:
			fox.advance(Fauna.STEP, [])
			if fox.state == Fox.State.PATROL:
				break
		assert(fox.state == Fox.State.PATROL)
		Clock.advance(61.0)
