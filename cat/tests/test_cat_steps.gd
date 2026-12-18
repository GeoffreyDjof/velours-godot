extends "res://cat/tests/cat_fixture.gd"


func _step_box(z: float, height: float) -> void:
	yard._box("Step", Vector3(-8, height * 0.5, z), Vector3(2, height, 1), Color.WHITE)


func _walk_stairs(from: float, to: float, height: float) -> void:
	_step_box(7.5, 0.05)
	_step_box(6.5, 0.15)
	await _start(Vector3(-8, height + 0.002, from))
	landings.clear()
	_press(&"move_forward" if from > to else &"move_back")
	for i in 60:
		await _ticks(1)
		assert(cat.is_on_floor(), "Décollage à %s" % cat.position)
		assert(landings.is_empty())
		if i == 29:
			assert(absf(cat.position.y - 0.05) < 0.005)
	assert(absf(cat.position.z - to) < 0.03, "Blocage à %s" % cat.position)
	assert(absf(cat.position.y - (0.15 - height)) < 0.005)


func test_up_five_and_ten_cm() -> void:
	await _walk_stairs(8.5, 6.5, 0.0)


func test_down_ten_and_five_cm() -> void:
	await _walk_stairs(6.5, 8.5, 0.15)


func test_step_up_limit() -> void:
	_step_box(7.5, 0.12)
	_step_box(6.5, 0.25)
	await _start(Vector3(-8, 0.002, 8.5))
	await _hold(&"move_forward", 60)
	assert(cat.is_on_floor() and absf(cat.position.y - 0.12) < 0.005)
	assert(cat.position.z > 7.0 and cat.position.z < 7.2)


func test_snap_fifteen_cm() -> void:
	_step_box(7.5, 0.15)
	await _start(Vector3(-8, 0.152, 7.5))
	landings.clear()
	_press(&"move_forward")
	for i in 30:
		await _ticks(1)
		assert(cat.is_on_floor())
	assert(cat.position.y < 0.005 and landings.is_empty())


func test_land_requires_more_than_quarter_metre() -> void:
	_step_box(7.5, 0.25)
	_step_box(5.5, 0.26)
	await _start(Vector3(-8, 0.252, 7.5))
	landings.clear()
	await _hold(&"move_forward", 35)
	assert(cat.is_on_floor() and cat.position.y < 0.005 and landings.is_empty())
	await _start(Vector3(-8, 0.262, 5.5))
	landings.clear()
	await _hold(&"move_forward", 35)
	assert(cat.is_on_floor() and landings == [&"land"])
