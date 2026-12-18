extends "fixture.gd"


func _approach(mouse: Mouse) -> void:
	cat.is_stalking = true
	cat.position = mouse.position + Vector3.BACK * 2.2
	progress._physics_process(0.1)
	cat.position.z -= 0.3
	progress._physics_process(0.1)
	progress._physics_process(0.1)


func _yard() -> void:
	_start()
	cat = preload("res://cat/Cat.tscn").instantiate()
	add_child(cat)


func test_two_calm_mice_once_only() -> void:
	_yard()
	var red := _mouse(&"rousse", Vector3.ZERO)
	var grey := _mouse(&"grise", Vector3.RIGHT * 8)
	_approach(red)
	_approach(red)
	assert(skills.is_empty())
	_approach(grey)
	_approach(grey)
	assert(skills == [&"stalk"])
	assert(progress.legacy.skills == ["stalk"])


func test_alert_before_threshold_or_on_next_perception_invalidates_attempt() -> void:
	_yard()
	_approach(_mouse(&"rousse", Vector3.ZERO))
	var mouse := _mouse(&"grise", Vector3.RIGHT * 8)
	for state in [Mouse.State.LISTEN, Mouse.State.FLEE, Mouse.State.HIDE, Mouse.State.CARRIED]:
		cat.is_stalking = false
		progress._physics_process(0.1)
		cat.is_stalking = true
		mouse.state = state
		cat.position = mouse.position + Vector3.BACK * 2.3
		progress._physics_process(0.1)
		mouse.state = Mouse.State.EAT
		_approach(mouse)
		assert(skills.is_empty())
	cat.is_stalking = false
	progress._physics_process(0.1)
	cat.is_stalking = true
	progress._physics_process(0.02)
	cat.position.z -= 0.05
	progress._physics_process(0.02)
	mouse.state = Mouse.State.LISTEN
	progress._physics_process(0.1)
	assert(skills.is_empty())
	cat.is_stalking = false
	progress._physics_process(0.1)
	mouse.state = Mouse.State.EAT
	_approach(mouse)
	assert(skills == [&"stalk"])


func test_walking_stillness_and_exactly_two_metres_do_not_count() -> void:
	_yard()
	var red := _mouse(&"rousse", Vector3.ZERO)
	cat.position = Vector3.BACK * 1.8
	progress._physics_process(0.1)
	cat.position.z = 1.7
	progress._physics_process(0.1)
	cat.is_stalking = true
	progress._physics_process(0.1)
	# La rousse s’éloigne à 2,2 m, puis Miso s’arrête à 2 m exactement.
	red.position.z = -0.5
	progress._physics_process(0.1)
	progress._physics_process(0.1)
	cat.position.z = 2.0
	progress._physics_process(0.1)
	cat.position.z = 1.5
	progress._physics_process(0.1)
	progress._physics_process(0.1)
	assert(progress.practice.approached.is_empty())


func test_mouse_approaching_a_still_stalking_cat_counts() -> void:
	_yard()
	cat.is_stalking = true
	for id: StringName in [&"rousse", &"grise"]:
		var mouse := _mouse(id, Vector3.RIGHT * 2.1)
		mouse.state = Mouse.State.RETURN
		progress._physics_process(0.1)
		mouse.position.x = 1.9
		progress._physics_process(0.1)
		progress._physics_process(0.1)
	assert(skills == [&"stalk"])


func test_mouse_approaching_a_still_cat_outside_stalk_does_not_count() -> void:
	_yard()
	cat.is_stalking = false
	var mouse := _mouse(&"rousse", Vector3.RIGHT * 2.1)
	mouse.state = Mouse.State.RETURN
	progress._physics_process(0.1)
	mouse.position.x = 1.9
	progress._physics_process(0.1)
	progress._physics_process(0.1)
	assert(progress.practice.approached.is_empty())
	# Commencer à traquer après le rapprochement ne le valide pas rétroactivement.
	cat.is_stalking = true
	progress._physics_process(0.1)
	progress._physics_process(0.1)
	assert(progress.practice.approached.is_empty())


func test_two_real_pear_trees_and_only_miso() -> void:
	_world()
	var trees := get_tree().get_nodes_in_group(&"pear_tree")
	var first := trees[0].get_node("Fourche1")
	var other := trees[1].get_node("Fourche1")
	Events.grip_reached.emit(first, cat)
	Events.grip_reached.emit(trees[0].get_node("Fourche2"), cat)
	Events.grip_reached.emit(other, self)
	Events.grip_reached.emit(cat, cat)
	assert(skills.is_empty())
	Events.grip_reached.emit(other, cat)
	Events.grip_reached.emit(other, cat)
	assert(skills == [&"climb_chain"])


func test_missed_pounces_count_once_per_landing_even_with_two_prey() -> void:
	_yard()
	var red := _mouse(&"rousse", Vector3.RIGHT)
	_mouse(&"grise", Vector3.LEFT)
	_pounce(Vector3.ZERO)
	Events.noise_emitted.emit(red.position, 1.0, &"pounce_land", self)
	Events.noise_emitted.emit(red.position, 3.0, &"land", cat)
	red.state = Mouse.State.HIDE
	_pounce(red.position)
	assert(progress.practice.pounces == 0)
	red.state = Mouse.State.EAT
	red.position = Vector3.LEFT * 0.8
	_pounce(Vector3.LEFT)
	assert(skills.is_empty() and progress.practice.pounces == 1)
	_pounce(Vector3.LEFT)
	_pounce(Vector3.LEFT)
	assert(not cat.carried and skills == [&"charge_pivot"])


func test_real_catch_before_landing_and_butterfly_both_count() -> void:
	_world()
	var mouse: Mouse = $Soir/Fauna.mice[0]
	cat.is_stalking = true
	cat._jump(0.0, 1.0 / 60.0)
	cat.carried = mouse
	mouse.on_caught(cat)
	Events.prey_caught.emit(mouse)
	cat._land()
	assert(progress.practice.pounces == 1)
	cat._jump(0.0, 1.0 / 60.0)
	cat._land()
	assert(progress.practice.pounces == 1 and skills.is_empty())
	_pounce($Soir/Fauna.butterflies[0].global_position)
	assert(skills == [&"charge_pivot"])
	assert(progress.journal.size() == 1 and progress.journal[0].id == &"mouse_caught")


func test_mouse_picked_up_on_the_ground_never_counts_in_empty_pounces() -> void:
	_world()
	var mouse: Mouse = $Soir/Fauna.mice[0]
	cat.carried = mouse
	mouse.on_caught(cat)
	Events.prey_caught.emit(mouse)
	cat.is_stalking = true
	for i in 2:
		cat._jump(0.0, 1.0 / 60.0)
		cat._land()
	assert(progress.practice.pounces == 0 and skills.is_empty())


func test_real_fauna_thinks_after_the_missed_pounce() -> void:
	_world()
	var mouse: Mouse = $Soir/Fauna.mice[0]
	_pounce(mouse.global_position + Vector3.RIGHT * 0.3)
	assert(progress.journal.is_empty())
	$Soir/Fauna.advance(0.1)
	progress._physics_process(0.1)
	assert(mouse.state == Mouse.State.FLEE)
	assert(progress.journal.size() == 1 and progress.journal[0].id == &"mouse_escaped")
	assert(progress.journal[0].data.prey == mouse.name)


func test_only_target_can_escape_and_only_just_after_landing() -> void:
	_yard()
	var first := _mouse(&"rousse", Vector3.RIGHT * 0.8)
	var target := _mouse(&"grise", Vector3.RIGHT * 0.3)
	_pounce(Vector3.ZERO)
	first.state = Mouse.State.FLEE
	progress._physics_process(0.1)
	Clock.advance(Clock.TOTAL_SECONDS)
	progress._physics_process(0.2)
	target.state = Mouse.State.FLEE
	progress._physics_process(0.1)
	assert(progress.journal.is_empty())
	target.state = Mouse.State.EAT
	_pounce(Vector3.ZERO)
	Events.prey_caught.emit(target)
	target.state = Mouse.State.FLEE
	progress._physics_process(0.1)
	assert(progress.journal.size() == 1 and progress.journal[0].id == &"mouse_caught")


func test_real_stalk_steps_from_behind_two_feeding_mice() -> void:
	_world()
	var fauna := $Soir/Fauna
	for mouse: Mouse in [fauna.mice[0], fauna.mice[1]]:
		var back := mouse.global_basis.z.slide(Vector3.UP).normalized()
		cat.global_position = mouse.global_position + back * 2.2 + Vector3.UP * 0.02
		cat.camera.rotation.y = atan2(back.x, back.z)
		Input.action_press(&"stalk")
		Input.action_press(&"move_forward")
		for i in 30:
			await get_tree().physics_frame
		Input.action_release(&"stalk")
		Input.action_release(&"move_forward")
		assert(mouse.state == Mouse.State.EAT and progress.practice.approached.has(mouse))
		await get_tree().physics_frame
	assert(skills == [&"stalk"])
