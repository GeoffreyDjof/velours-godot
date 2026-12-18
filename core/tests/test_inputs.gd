extends RefCounted


func test_azerty_and_arrows() -> void:
	var keys := {
		&"move_forward": [KEY_W], &"look_up": [KEY_UP],
		&"move_back": [KEY_S], &"look_down": [KEY_DOWN],
		&"move_left": [KEY_A], &"look_left": [KEY_LEFT],
		&"move_right": [KEY_D], &"look_right": [KEY_RIGHT],
		&"run": [KEY_SHIFT], &"stalk": [KEY_CTRL], &"jump": [KEY_SPACE],
		&"interact": [KEY_E], &"meow": [KEY_SEMICOLON], &"pause": [KEY_ESCAPE],
	}
	for action: StringName in keys:
		for key: Key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			event.pressed = true
			assert(event.is_action_pressed(action), String(action))


func test_movement_and_camera_sticks() -> void:
	var axes := {
		JOY_AXIS_LEFT_X: [&"move_left", &"move_right"],
		JOY_AXIS_LEFT_Y: [&"move_forward", &"move_back"],
		JOY_AXIS_RIGHT_X: [&"look_left", &"look_right"],
		JOY_AXIS_RIGHT_Y: [&"look_up", &"look_down"],
	}
	for axis: JoyAxis in axes:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.device = 1
		event.axis_value = -1.0
		assert(event.is_action_pressed(axes[axis][0], false, true))
		event.axis_value = 1.0
		assert(event.is_action_pressed(axes[axis][1], false, true))
