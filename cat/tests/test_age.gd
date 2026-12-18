extends "res://cat/tests/cat_fixture.gd"

var _bones: Dictionary[StringName, Transform3D] = {}


func _body(age: StringName, sprint: int, height: float) -> void:
	Life.age = age
	await _start(Vector3(-8, 0.002, 10))
	assert(is_equal_approx(cat.camera.global_position.y - cat.position.y, height))
	assert(cat._sprint == sprint and cat._sprint_limit == sprint)
	_press(&"run")
	await _hold(&"move_forward", sprint * 60 if sprint else 1)
	if sprint:
		assert(cat._exhausted and is_equal_approx(cat.velocity.length(), 6.0))
	await _hold(&"move_forward", 1)
	assert(cat.velocity.length() <= 2.0)
	Input.action_release(&"run")
	var bowl := Marker3D.new()
	bowl.add_to_group(&"bowl")
	bowl.position = cat.position + Vector3.FORWARD * 0.33
	add_child(bowl)
	await _hold(&"interact", 122)
	assert(cat._sprint == (sprint + 2 if sprint else 0))


func _range_at(frames: int, distance: float) -> void:
	await _start()
	var start := cat.position
	await _jump(frames)
	var travel := start.slide(Vector3.UP).distance_to(cat.position.slide(Vector3.UP))
	assert(absf(travel - distance) < 0.001, "%s · %d pas · %f m" % [Life.age, frames, travel])


func test_nest_has_neither_sprint_nor_jump_even_after_meal() -> void:
	await _body(&"nest", 0, 0.08)
	await _hold(&"jump", 40)
	assert(cat._charge == 0.0)
	await _ticks(2)
	assert(cat.is_on_floor() and cat.velocity.is_zero_approx())


func test_kitten_stays_short_even_with_inherited_chain() -> void:
	await _body(&"kitten", 2, 0.20)
	await _range_at(12, 1.20)
	await _range_at(60, 1.20)
	# Revenir en vol au-dessus de la branche pour provoquer une vraie réception.
	yard.branches[0].set_meta(&"next_grip", yard.branches[1])
	Events.skill_learned.emit(&"climb_chain")
	for frames in [1, 12, 15, 18, 27]:
		cat.position = Vector3(0, 0.85, -4)
		await _ticks(15)
		assert(cat.grip == yard.branches[0])
		assert(not cat._next_fork(Vector3.FORWARD))
		await _jump(frames)
		assert(cat.grip != yard.branches[1])


func test_young_unlocks_long_jump() -> void:
	await _body(&"young", 3, 0.33)
	await _range_at(15, 1.20)
	await _range_at(27, 2.40)


func test_adult_short_plateau_then_progressive_charge() -> void:
	await _body(&"adult", 4, 0.45)
	for frames in range(12, 19):
		await _range_at(frames, 1.20)
	for frames in range(19, 28):
		await _range_at(frames, 1.20 + (frames - 18) * 1.20 / 9.0)


func test_old_has_short_sprint_but_keeps_both_jumps() -> void:
	await _body(&"old", 2, 0.45)
	await _range_at(18, 1.20)
	await _range_at(45, 2.40)


func test_age_change_cancels_pending_charge() -> void:
	await _start()
	await _hold(&"jump", 27)
	Life.age = &"nest"
	await _ticks(2)
	assert(cat.is_on_floor() and cat._charge == 0.0 and cat._sprint == 0.0)


func test_chain_reaches_second_fork_throughout_short_charge() -> void:
	yard.branches[0].set_meta(&"next_grip", yard.branches[1])
	Events.skill_learned.emit(&"climb_chain")
	var missed: Array[int] = []
	for frames in range(12, 20):
		cat.position = Vector3(0, 0.85, -4)
		await _ticks(15)
		assert(cat.grip == yard.branches[0])
		await _jump(frames)
		if cat.grip != yard.branches[1]:
			missed.append(frames)
	assert(missed.is_empty(), str(missed))


func test_recovery_at_rest_stalking_and_perched() -> void:
	for stance: String in ["debout", "tapi", "perché"]:
		await _start(Vector3(-8, 0.002, 10))
		_press(&"run")
		await _hold(&"move_forward", 240)
		Input.action_release(&"run")
		assert(cat._exhausted)
		if stance == "tapi":
			_press(&"stalk")
		if stance == "perché":
			cat.position = Vector3(0, 0.56, -4)
			cat.grip = yard.branches[0]
		await _ticks(179)
		assert(cat._exhausted and cat._sprint < 4.0, stance)
		assert(cat.is_stalking == (stance == "tapi") and (cat.grip != null) == (stance == "perché"))
		await _ticks(1)
		assert(not cat._exhausted and is_equal_approx(cat._sprint, 4.0), stance)
		Input.action_release(&"stalk")


func _sample(rig: Skeleton3D) -> void:
	for id: StringName in [&"Pelvis", &"Hindpaw.L", &"Forepaw.R", &"Tail06", &"Ear.L", &"Ear.R"]:
		_bones[id] = rig.get_bone_global_pose(rig.find_bone(id))


func _deflection(id: StringName) -> float:
	var rig := cat.visual._skeleton
	var raw := rig.get_bone_global_pose(rig.find_bone(id)).basis.get_rotation_quaternion()
	return rad_to_deg(raw.angle_to(_bones[id].basis.get_rotation_quaternion()))


func test_long_signal_flattens_both_ears_and_amplifies_tail_at_tick_27() -> void:
	var rig := cat.visual._skeleton
	rig.skeleton_updated.connect(_sample.bind(rig))
	await _start()
	for age: StringName in [&"kitten", &"adult"]:
		Life.age = age
		_press(&"jump")
		await _ticks(26)
		assert(_deflection(&"Ear.L") < 0.1 and _deflection(&"Ear.R") < 0.1)
		var before := _deflection(&"Tail06")
		await _ticks(1)
		for ear: StringName in [&"Ear.L", &"Ear.R"]:
			assert(_deflection(ear) > 30.0 if age == &"adult" else _deflection(ear) < 0.1)
		if age == &"adult":
			assert(_deflection(&"Tail06") > before * 1.5)
		else:
			assert(_deflection(&"Tail06") <= before)
		Input.action_release(&"jump")
		await _ticks(1)
		assert(_deflection(&"Ear.L") < 0.1 and _deflection(&"Ear.R") < 0.1)
		await _ticks(48)


func test_miso_tail_at_tick_twelve_and_haunches_only_on_long_charge() -> void:
	var rig := cat.visual._skeleton
	rig.skeleton_updated.connect(_sample.bind(rig))
	await _start()
	for age: StringName in [&"kitten", &"adult"]:
		Life.age = age
		_press(&"jump")
		await _ticks(11)
		var tail := rig.find_bone("Tail06")
		assert(_bones[&"Tail06"].is_equal_approx(rig.get_bone_global_pose(tail)))
		await _ticks(1)
		assert(not _bones[&"Tail06"].is_equal_approx(rig.get_bone_global_pose(tail)))
		await _ticks(6)
		assert(cat.visual._expression.sink == 0.0)
		await _ticks(9)
		var pelvis := rig.get_bone_global_pose(rig.find_bone("Pelvis"))
		var drop := pelvis.origin.y - _bones[&"Pelvis"].origin.y
		assert(absf(drop - (0.04 if age == &"adult" else 0.0)) < 0.001)
		for foot: StringName in [&"Hindpaw.L", &"Forepaw.R"]:
			assert(_bones[foot].is_equal_approx(rig.get_bone_global_pose(rig.find_bone(foot))))
		Input.action_release(&"jump")
		await _ticks(50)
		assert(cat.visual._expression.tremor == 0.0 and cat.visual._expression.sink == 0.0)
