extends "res://cat/tests/orchard_fixture.gd"

var _noises: Array[Array] = []
var _grips: Array[Node3D] = []
var _memories: Array[Dictionary] = []


func _ready() -> void:
	super()
	Events.noise_emitted.connect(_noise)
	Events.grip_reached.connect(_grip)
	Events.memory_recorded.connect(func(id: StringName, data: Dictionary) -> void:
		if id == &"first_climb":
			assert(cat.grip and data.get("position") == cat.grip.global_position)
			_memories.append(data))


func _noise(_pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
	if source == cat:
		_noises.append([kind, radius])


func _grip(marker: Node3D, source: Node) -> void:
	if source != cat:
		return
	assert(cat.grip == marker and cat.is_on_floor())
	_grips.append(marker)


func _face(marker: Marker3D) -> void:
	var target := marker.global_position
	cat.look_at(Vector3(target.x, cat.position.y, target.z))
	cat.camera.rotation.y = cat.rotation.y


func _approach() -> void:
	await _place(pear.get_node("Fourche1").global_position + Vector3.LEFT * 1.8)
	_face(pear.get_node("Fourche1"))


func _land() -> void:
	await _ticks(1)
	assert(not cat.is_on_floor())
	for i in 60:
		await _ticks(1)
		if cat.is_on_floor():
			return
	assert(false, "Réception absente")


func _perch() -> void:
	await _approach()
	await _hold(&"jump", 27)
	await _land()
	assert(cat.grip == pear.get_node("Fourche1"))


func test_stalk_announced_on_first_quiet_step() -> void:
	await _perch()
	assert(_noises == [[&"land", 3.0]], str(_noises))
	_noises.clear()
	cat.camera.rotation.y = cat.grip.global_rotation.y
	_press(&"stalk")
	await _hold(&"move_forward", 4)
	assert(_noises == [[&"stalk_step", 1.6]])
	Events.skill_learned.emit(&"stalk")
	await _ticks(5)
	assert(not subtitles.has(CAT.FIRST_USE[&"stalk"]))
	await _hold(&"move_forward", 5)
	Events.skill_learned.emit(&"stalk")
	await _hold(&"move_forward", 30)
	assert(_noises.size() >= 3)
	for step: Array in _noises.slice(1):
		assert(step == [&"stalk_step", 0.8])
	assert(subtitles == ["Mes pas se font plus légers."])


func test_charge_pivot_camera_and_input_limited_to_half_turn_per_second() -> void:
	await _perch()
	var yaw := cat.rotation.y
	var pos := cat.position
	cat.camera.rotation.y += PI / 2.0
	_press(&"jump")
	await _hold(&"move_forward", 12)
	assert(is_equal_approx(cat.rotation.y, yaw))
	cat.camera.rotation.y = yaw
	Events.skill_learned.emit(&"charge_pivot")
	await _ticks(3)
	assert(not subtitles.has(CAT.FIRST_USE[&"charge_pivot"]))
	cat.camera.rotation.y += PI / 2.0
	await _ticks(10)
	assert(absf(angle_difference(yaw, cat.rotation.y) - PI / 6.0) < 0.001)
	Events.skill_learned.emit(&"charge_pivot")
	await _hold(&"move_right", 15)
	assert(absf(angle_difference(yaw, cat.rotation.y)) < 0.001)
	assert(cat.position.distance_to(pos) < 0.01)
	assert(subtitles == ["Je tourne en prenant mon élan."])


func test_pivot_announcement_needs_ten_degrees_in_one_charge() -> void:
	await _place(Vector3(-10, 0, -4))
	Events.skill_learned.emit(&"charge_pivot")
	cat.camera.rotation.y = cat.rotation.y + deg_to_rad(6.0)
	await _hold(&"jump", 4)
	await _land()
	assert(not subtitles.has(CAT.FIRST_USE[&"charge_pivot"]))
	var yaw := cat.rotation.y
	cat.camera.rotation.y = yaw + deg_to_rad(9.0)
	_press(&"jump")
	await _ticks(5)
	assert(not subtitles.has(CAT.FIRST_USE[&"charge_pivot"]))
	# Le degré parcouru en sens inverse compte aussi dans le cumul.
	cat.camera.rotation.y = yaw + deg_to_rad(8.0)
	await _ticks(1)
	assert(subtitles == ["Je tourne en prenant mon élan."])


func test_short_jump_reaches_first_fork_from_close_up() -> void:
	var first: Marker3D = pear.get_node("Fourche1")
	await _place(first.global_position + Vector3.LEFT * 1.15)
	_face(first)
	await _hold(&"jump", 12)
	await _land()
	assert(cat.grip == first and cat.position.distance_to(first.global_position) < 0.02)


func test_intermediate_charge_keeps_clearance_on_real_pear_tree() -> void:
	var second: Marker3D = pear.get_node("Fourche2")
	for frames in range(12, 28):
		await _perch()
		_face(second)
		var start := cat.position
		await _hold(&"jump", frames)
		await _ticks(1)
		var aimed := cat.visual._state == &"climb"
		var peak := cat.position.y
		for i in 60:
			await _ticks(1)
			peak = maxf(peak, cat.position.y)
			if cat.is_on_floor():
				break
		assert(cat.is_on_floor() and not cat.is_on_wall(), str(frames))
		# À 1,41 m et 65 cm plus haut, il faut au moins 87 cm de flèche.
		assert(aimed == (frames >= 20), str(frames))
		assert(peak - start.y <= 0.82 + 0.33 * maxi(frames - 18, 0) / 9.0 + 0.002)
		if aimed:
			assert(cat.grip == second and cat.position.distance_to(second.global_position) < 0.02)


func test_climb_chain_uses_next_grip_on_renamed_forks() -> void:
	await _perch()
	var second: Marker3D = pear.get_node("Fourche2")
	var third: Marker3D = pear.get_node("Fourche3")
	cat.grip.name = "Bas"
	second.name = "Milieu"
	third.name = "Haut"
	cat.grip.set_meta(&"next_grip", second)
	second.set_meta(&"next_grip", second.get_path_to(third))
	Events.skill_learned.emit(&"climb_chain")
	for fork: Marker3D in [second, third]:
		_face(fork)
		await _hold(&"jump", 1)
		await _land()
		assert(cat.grip == fork)


func test_explicit_missing_next_grip_disables_name_fallback() -> void:
	await _perch()
	var second: Marker3D = pear.get_node("Fourche2")
	cat.grip.set_meta(&"next_grip", ^"../Absente")
	Events.skill_learned.emit(&"climb_chain")
	_face(second)
	await _hold(&"jump", 1)
	await _land()
	assert(cat.grip != second and not subtitles.has(CAT.FIRST_USE[&"climb_chain"]))


func test_climb_chain_minimum_charge_between_forks_only() -> void:
	await _perch()
	_face(pear.get_node("Fourche2"))
	await _hold(&"jump", 1)
	await _land()
	assert(cat.grip != pear.get_node("Fourche2"))
	Events.skill_learned.emit(&"climb_chain")
	await _approach()
	await _hold(&"jump", 1)
	await _land()
	assert(not cat.grip and not subtitles.has(CAT.FIRST_USE[&"climb_chain"]))
	await _perch()
	for fork: String in ["Fourche2", "Fourche3"]:
		_face(pear.get_node(fork))
		await _hold(&"jump", 1)
		await _land()
		assert(cat.grip == pear.get_node(fork), str(cat.position))
	assert(subtitles == ["D'une branche à l'autre, sans m'arrêter."])


func test_climb_chain_buffers_both_jumps_without_landing_pause() -> void:
	await _approach()
	await _hold(&"jump", 27)
	await _ticks(33)
	await _hold(&"jump", 1)
	await _land()
	await _ticks(5)
	assert(cat.grip == pear.get_node("Fourche1") and cat.is_on_floor())
	# Redescendre avant de rejouer exactement la même entrée avec le gain.
	cat.rotation.y = PI / 2
	await _hold(&"jump", 27)
	await _land()
	await _approach()
	Events.skill_learned.emit(&"climb_chain")
	await _hold(&"jump", 27)
	await _ticks(33)
	assert(not cat.is_on_floor() and cat.velocity.y < 0.0)
	await _hold(&"jump", 1)
	await _land()
	assert(cat.grip == pear.get_node("Fourche1"))
	# La troisième prise n'est pas dans l'axe du premier saut. Viser via la caméra.
	var second: Marker3D = pear.get_node("Fourche2")
	var third: Marker3D = pear.get_node("Fourche3")
	var axis := third.global_position - second.global_position
	cat.camera.rotation.y = atan2(-axis.x, -axis.z)
	await _ticks(24)
	assert(not cat.is_on_floor() and cat.velocity.y < 0.0)
	_press(&"move_forward")
	await _hold(&"jump", 1)
	await _land()
	assert(cat.grip == second)
	Input.action_release(&"move_forward")
	await _land()
	assert(cat.grip == third)
	assert(subtitles == ["D'une branche à l'autre, sans m'arrêter."])


func test_climb_chain_does_not_redirect_a_jump_away_from_tree() -> void:
	await _perch()
	Events.skill_learned.emit(&"climb_chain")
	cat.rotation.y = PI / 2
	var start := cat.position
	await _hold(&"jump", 1)
	await _land()
	assert(not cat.grip and cat.position.x < start.x - 0.9 and not subtitles.has(CAT.FIRST_USE[&"climb_chain"]))


func test_grip_reached_once_per_landing_even_on_return() -> void:
	await _perch()
	await _ticks(20)
	_face(pear.get_node("Fourche2"))
	await _hold(&"jump", 27)
	await _land()
	_face(pear.get_node("Fourche1"))
	await _hold(&"jump", 27)
	await _land()
	await _ticks(5)
	assert(_grips == [pear.get_node("Fourche1"), pear.get_node("Fourche2"), pear.get_node("Fourche1")])
	assert(_memories == [{"position": _grips[0].global_position}])


func test_meal_on_landing_cancels_buffered_jump() -> void:
	await _approach()
	# Rapprocher la gamelle pour faire coïncider activité et impulsion anticipée.
	var first: Marker3D = pear.get_node("Fourche1")
	bowl.global_position = first.global_position + Vector3.RIGHT * 0.33
	Events.grip_reached.connect(func(marker: Node3D, source: Node) -> void:
		if source != cat:
			return
		assert(marker == first)
		_press(&"interact"))
	Events.skill_learned.emit(&"climb_chain")
	await _hold(&"jump", 27)
	await _ticks(33)
	await _hold(&"jump", 1)
	await _land()
	await _ticks(15)
	assert(_clip() == &"eat")
	await _ticks(110)
	assert(cat.is_on_floor() and cat.grip == first and not subtitles.has(CAT.FIRST_USE[&"climb_chain"]))


func test_meal_clears_queued_fork_before_next_physics_step() -> void:
	await _approach()
	var first: Marker3D = pear.get_node("Fourche1")
	bowl.global_position = first.global_position + Vector3.RIGHT * 0.33
	Events.skill_learned.emit(&"climb_chain")
	await _hold(&"jump", 27)
	await _ticks(33)
	await _hold(&"jump", 1)
	await _land()
	assert(cat._queued_fork == pear.get_node("Fourche2"))
	cat.start_meal(bowl)
	assert(not cat._queued_fork)
	await _ticks(15)
	assert(_clip() == &"eat")
	await _ticks(110)
	assert(cat.is_on_floor() and cat.grip == first and not subtitles.has(CAT.FIRST_USE[&"climb_chain"]))
