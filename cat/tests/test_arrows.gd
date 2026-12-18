extends "res://cat/tests/cat_fixture.gd"

var _mode := Input.mouse_mode


func _exit_tree() -> void:
	Input.mouse_mode = _mode
	super()


func _key(code: Key, pressed: bool, logical: Key = KEY_NONE) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code if logical == KEY_NONE else logical
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	return event


func test_arrows_belong_to_camera_even_without_miso() -> void:
	cat.free()
	var arrows := {KEY_LEFT: &"look_left", KEY_RIGHT: &"look_right",
		KEY_UP: &"look_up", KEY_DOWN: &"look_down"}
	for key: Key in arrows:
		var event := _key(key, true)
		_key(key, false)
		assert(event.is_action_pressed(arrows[key]))
		for move: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
			assert(not event.is_action_pressed(move))


func test_azerty_and_qwerty_physical_and_logical_codes() -> void:
	await _start()
	var physical := [KEY_W, KEY_A, KEY_S, KEY_D]
	var moves := [&"move_forward", &"move_left", &"move_back", &"move_right"]
	var directions := [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]
	for logical: Array in [[KEY_Z, KEY_Q, KEY_S, KEY_D], [KEY_W, KEY_A, KEY_S, KEY_D]]:
		for i in physical.size():
			var start := cat.position
			var event := _key(physical[i], true, logical[i])
			await _ticks(6)
			_key(physical[i], false, logical[i])
			assert(event.is_action_pressed(moves[i]))
			assert((cat.position - start).dot(directions[i]) > 0.19)


func _turn(code: Key, action: StringName) -> void:
	var start := cat.position
	var event := _key(code, true)
	await _ticks(6)
	_key(code, false)
	assert(event.is_action_pressed(action))
	for move: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		assert(not event.is_action_pressed(move))
	assert(cat.position.distance_to(start) < 0.001)


func test_arrows_orbit_without_moving_or_capturing_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _start()
	var yaw := cat.camera.rotation.y
	var pitch := cat.camera.pitch
	await _turn(KEY_LEFT, &"look_left")
	assert(cat.camera.rotation.y > yaw + 0.20)
	await _turn(KEY_RIGHT, &"look_right")
	assert(absf(cat.camera.rotation.y - yaw) < 0.001)
	await _turn(KEY_UP, &"look_up")
	assert(cat.camera.pitch > pitch + 0.20)
	await _turn(KEY_DOWN, &"look_down")
	assert(absf(cat.camera.pitch - pitch) < 0.001)
	assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)


func test_zqsd_walks_while_arrows_turn() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _start()
	for key: Key in [KEY_Z, KEY_Q, KEY_S, KEY_D]:
		var start := cat.position
		_key(key, true)
		_key(KEY_RIGHT, true)
		await _ticks(6)
		_key(KEY_RIGHT, false)
		_key(key, false)
		assert(cat.position.distance_to(start) > 0.19)
	assert(cat.camera.rotation.y < -0.9)
