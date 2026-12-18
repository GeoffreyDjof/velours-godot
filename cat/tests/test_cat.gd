extends "res://cat/tests/cat_fixture.gd"


func test_full_jump_from_run() -> void:
	await _start()
	_press(&"run")
	_press(&"move_forward")
	await _ticks(8)
	var start := cat.position
	await _jump()
	assert(absf(start.z - cat.position.z - 2.4) <= 0.1)
	assert(absf(apex - start.y - 1.15) <= 0.02)


func test_minimum_jump() -> void:
	await _start()
	var start := cat.position
	await _jump(1)
	assert(absf(start.z - cat.position.z - 1.0) <= 0.1)
	assert(absf(apex - start.y - 0.45) <= 0.02)


func _edge(lift := 0.0) -> void:
	yard.get_node("Wall").position.y += lift
	await _start(Vector3(3.2, 0.602 + lift, 2.0))
	_press(&"move_forward")
	for i in 20:
		await _ticks(1)
		if not cat.is_on_floor():
			return
	assert(false, "Le chat n'a pas quitté le muret")


func test_coyote_at_six_ticks() -> void:
	await _edge()
	await _hold(&"jump", 5)
	await _ticks(1)
	assert(cat.velocity.y > 0.0)


func test_no_coyote_at_seven_ticks() -> void:
	await _edge()
	await _ticks(6)
	await _hold(&"jump", 1)
	await _ticks(1)
	assert(cat.velocity.y < 0.0)


func test_coyote_full_charge_started_at_six_ticks() -> void:
	await _edge(4.0)
	await _ticks(5)
	await _hold(&"jump", 27)
	assert(not cat.is_on_floor() and cat.velocity.y < 0.0)
	await _ticks(1)
	assert(cat.velocity.y > 6.0)


func test_coyote_expired_charge() -> void:
	await _edge(4.0)
	await _hold(&"jump", 33)
	await _ticks(1)
	assert(cat.velocity.y < 0.0)


func test_coyote_charge_survives_touchdown() -> void:
	await _edge()
	await _hold(&"jump", 27)
	assert(cat.is_on_floor())
	await _ticks(1)
	assert(cat.velocity.y > 6.0)


func test_ten_round_trips() -> void:
	await _start(Vector3(0, 0.002, -2.0))
	for lap in 10:
		for branch in yard.branches:
			await _jump()
			assert(cat.grip == branch, "Tour %d, position %s" % [lap + 1, cat.position])
			assert(absf(cat.position.y - branch.global_position.y) < 0.01)
			await _ticks(4)
			assert(cat.is_on_floor())
		await _jump()
		assert(cat.position.y < 0.01 and not cat.grip)
		# Contourner les trois fourches pour revenir au départ sans téléportation.
		await _hold(&"move_right", 60)
		await _hold(&"move_back", roundi((-1.5 - cat.position.z) * 30.0))
		await _hold(&"move_left", 60)
		await _hold(&"move_forward", 15)
		assert(cat.position.distance_to(Vector3(0, 0, -2.0)) < 0.05)


func test_branch_balance_and_lower_grip() -> void:
	await _start(Vector3(0.0, 1.205, -5.48))
	var before := absf(cat.position.z + 5.6)
	await _ticks(10)
	assert(absf(cat.position.z + 5.6) < before * 0.6)
	_press(&"run")
	await _hold(&"move_right", 10)
	assert(absf(cat.position.x - 0.25) < 0.01)
	await _hold(&"move_back", 18)
	await _jump()
	assert(cat.grip == yard.branches[0])


func test_free_landing_outside_grip_cone() -> void:
	await _start(Vector3(1.0, 0.002, -2.0))
	await _jump()
	# Pas de correction latérale à 26,6°, mais la branche s'étend sous les pattes.
	assert(cat.grip == yard.branches[0] and absf(cat.position.x - 1.0) < 0.02)


func test_grip_too_far() -> void:
	await _start(Vector3(0.55, 0.002, -1.6))
	await _jump()
	assert(not cat.grip and absf(cat.position.x - 0.55) < 0.02)


func test_exhaustion_recovers_in_one_second_still_and_two_walking() -> void:
	await _start(Vector3(-8, 0.002, 10))
	_press(&"run")
	_press(&"move_forward")
	await _ticks(240)
	assert(absf(cat.position.z + 14.0) < 0.05)
	Input.action_release("move_forward")
	await _ticks(60)
	_press(&"move_forward")
	await _ticks(120)
	assert(absf(cat.position.z + 18.0) < 0.05)
	await _ticks(1)
	assert(absf(cat.velocity.length() - 6.0) < 0.01)


func test_slope_and_wall() -> void:
	await _start(Vector3(-3.5, 0.002, 4))
	await _hold(&"move_forward", 75)
	assert(cat.is_on_floor() and cat.position.y > 0.55)
	await _start(Vector3(3.2, 0.002, 3.0))
	await _hold(&"move_forward", 50)
	assert(cat.position.z > 2.25 and cat.position.y < 0.01)


func test_slope_over_thirty_degrees() -> void:
	var slope := yard.get_node("Slope") as StaticBody3D
	slope.rotation.x = deg_to_rad(35.0)
	slope.position.y = 0.75
	await _start(Vector3(-3.5, 0.002, 4))
	await _hold(&"move_forward", 75)
	assert(cat.position.y < 0.05 and cat.position.z > 3.0)


func test_high_grip_is_ignored() -> void:
	await _start(Vector3(0.45, 0.002, -2.0))
	yard.get_node("Branch1").position.y += 0.64
	await _jump()
	assert(not cat.grip and absf(cat.position.x - 0.45) < 0.02)


func test_free_landing_along_branch() -> void:
	await _start(Vector3(0.70, 0.57, -4.0))
	_press(&"run")
	await _hold(&"move_left", 12)
	assert(cat.grip == yard.branches[0])
	assert(absf(cat.position.x - 0.4) < 0.01)


func test_grip_requires_charge() -> void:
	await _start(Vector3(0, 0.002, -2.0))
	await _jump(1)
	assert(not cat.grip and absf(cat.position.z + 3.0) < 0.05)
	await _start(Vector3(0, 0.002, -2.0))
	await _jump()
	assert(cat.grip == yard.branches[0])


func test_short_jump_ignores_high_grip() -> void:
	yard.get_node("Branch1").position.y += 0.2
	await _start(Vector3(0.35, 0.002, -3.0))
	await _jump(1)
	assert(not cat.grip and absf(cat.position.x - 0.35) < 0.01)


func test_stalking_aims_from_ground_and_branch() -> void:
	await _start(Vector3(0.45, 0.002, -2.0))
	_press(&"stalk")
	await _jump()
	assert(cat.grip == yard.branches[0] and absf(cat.position.x) < 0.02)
	await _jump()
	assert(cat.grip == yard.branches[1] and absf(cat.position.z + 5.6) < 0.02)


func test_partial_sprint_recovers_walking() -> void:
	yard._box("Track", Vector3(-8, -0.10, -95), Vector3(3, 0.20, 130), Color.WHITE)
	await _start(Vector3(-8, 0.002, 10))
	_press(&"move_forward")
	await _hold(&"run", 180)
	assert(absf(cat.position.z + 8.0) < 0.05)
	await _ticks(3600)
	assert(absf(cat.position.z + 128.0) < 0.05)
	var start := cat.position.z
	await _hold(&"run", 240)
	assert(absf(start - cat.position.z - 24.0) < 0.05)


func test_partial_sprint_recovers_at_rest() -> void:
	await _start(Vector3(-8, 0.002, 10))
	_press(&"move_forward")
	await _hold(&"run", 180)
	Input.action_release("move_forward")
	await _ticks(45)
	_press(&"move_forward")
	_press(&"run")
	await _ticks(120)
	assert(absf(cat.position.z + 20.0) < 0.05)
	await _ticks(1)
	assert(is_equal_approx(cat.velocity.length(), 2.0))


func test_blocked_run_does_not_spend_sprint() -> void:
	await _start(Vector3(3.2, 0.002, 2.5))
	await _hold(&"move_forward", 15)
	_press(&"run")
	await _hold(&"move_forward", 240)
	await _hold(&"move_back", 10)
	assert(absf(cat.velocity.length() - 6.0) < 0.01)


func test_near_grip_cannot_raise_minimum_jump() -> void:
	await _start(Vector3(0, 0.002, -3.1))
	var start := cat.position
	await _jump(1)
	assert(not cat.grip and apex - start.y < 0.47)
