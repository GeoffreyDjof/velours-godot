extends "fixture.gd"

const Soundscape := preload("res://audio/soundscape.gd")

class Echo extends Node:
	var kinds: Array[StringName] = []

	func play_memory(kind: StringName) -> void:
		kinds.append(kind)


func test_complete_evening_on_the_real_world() -> void:
	_world(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Events.memory_recorded.emit(&"first_climb", {})
	Clock.advance(720.0)
	Events.memory_recorded.emit(&"ronce_called", {})
	Clock.advance(1200.0)
	Events.memory_recorded.emit(&"lucien_woken", {})
	Events.subtitle.emit("Encore toi…", self, 2.2)
	var camera := get_viewport().get_camera_3d()
	var start := camera.global_position
	Events.sleep_requested.emit(cat)
	var ending := progress.ending
	# Le chat se couche juste après sleep_requested.
	var animation: AnimationTree = cat.find_children("*", "AnimationTree", true, false).front()
	var playback: AnimationNodeStateMachinePlayback = animation.get("parameters/pose/playback")
	playback.travel(&"lie")
	Events.sleep_requested.emit(cat)
	Events.memory_recorded.emit(&"ronce_sat", {})
	Events.subtitle.emit("Encore toi…", self, 2.2)
	assert(get_tree().paused and ending == progress.ending and progress.journal.size() == 3)
	assert(hud.subtitles.active.is_empty() and not hud.menu.visible and not hud.memory.visible)
	assert(ending.camera == get_viewport().get_camera_3d() and ending.camera.global_position == start)
	for i in 180:
		ending.advance(1.0 / 60.0)
	assert(playback.get_current_node() == &"lie")
	var halfway := ending.camera.global_position.distance_to(cat.global_position)
	assert(halfway > start.distance_to(cat.global_position) and ending.index == -1)
	ending.advance(3.0)
	assert(ending.camera.global_position.distance_to(cat.global_position) > halfway)
	var stop := ending.camera.global_transform
	for i in 3:
		assert(ending.index == i and hud.memory.visible and is_zero_approx(hud.memory.modulate.a))
		assert(ending.voice.playing and not ending.voice.stream_paused)
		assert(ending.voice.stream == [Soundscape.LAND, Soundscape.RONCE, Soundscape.STARTLE][i])
		ending.advance(0.25)
		assert(hud.memory.modulate.a > 0 and hud.memory.modulate.a < 1.0)
		ending.advance(1.75)
		assert(hud.memory.modulate.a == 1.0)
		assert(hud.get_node("%Phrase").text == ending.memories[i].text)
		ending.advance(1.75)
		assert(hud.memory.modulate.a > 0 and hud.memory.modulate.a < 1.0)
		ending.advance(0.25)
	assert(ending.camera.global_transform.is_equal_approx(stop))
	assert(ending.index == 3 and not hud.memory.visible and hud.menu.visible)
	assert(not ending.voice.playing and hud.morning.has_focus())
	assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)


func test_empty_day_does_not_delay_menu() -> void:
	_world()
	Events.sleep_requested.emit(cat)
	progress.ending.advance(5.99)
	assert(not hud.menu.visible)
	progress.ending.advance(0.01)
	assert(hud.menu.visible and not hud.memory.visible)


func test_cancel_and_pause_are_consumed_from_sleep_through_menu() -> void:
	_world()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.memory_recorded.emit(&"first_climb", {})
	Events.sleep_requested.emit(cat)
	for seconds: float in [0.0, 7.0, 3.0]:
		progress.ending.advance(seconds)
		for action: StringName in [&"ui_cancel", &"pause"]:
			var event := InputEventAction.new()
			event.action = action
			for pressed: bool in [true, false]:
				event.pressed = pressed
				get_viewport().push_input(event)
				assert(get_viewport().is_input_handled(), str([seconds, action, pressed]))
				assert(get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	assert(hud.menu.visible and hud.morning.has_focus())


func test_audio_hook_once_and_no_new_noise_during_replay() -> void:
	_start()
	var echo := Echo.new()
	add_child(echo)
	echo.add_to_group(&"soundscape")
	var miso := Node3D.new()
	add_child(miso)
	miso.add_to_group(&"player_cat")
	Events.memory_recorded.emit(&"butterfly_caught", {})
	Events.sleep_requested.emit(miso)
	progress.ending.advance(6.1)
	progress.ending.advance(0.2)
	assert(echo.kinds == [&"rustle"] and not progress.ending.voice.playing)


func test_sleep_snapshots_the_four_animals_in_world_coordinates() -> void:
	_world()
	$Soir/Fauna.position = Vector3(3, 2, 1)
	var ronce := Node3D.new()
	$Soir/Fauna.add_child(ronce)
	ronce.add_to_group(&"ronce")
	ronce.position = Vector3(-1, 0.25, 2)
	var expected := {"ronce": [2.0, 2.25, 3.0]}
	for mouse: Mouse in $Soir/Fauna.mice:
		mouse.position = Vector3(expected.size(), -1.5, 0.5)
		expected[String(mouse.name)] = [3.0 + expected.size(), 0.5, 1.5]
	Events.sleep_requested.emit(cat)
	ronce.position = Vector3.ZERO
	assert(progress.legacy.get("positions") == expected and expected.size() == 4)
	Legacy.start_morning(progress.legacy, 1234)
	progress.legacy.positions.clear()
	assert(JSON.parse_string(JSON.stringify(Legacy.snapshot())).positions == expected)


func test_restart_keeps_serializable_legacy_and_replays_skills_once() -> void:
	_start()
	Events.passage_opened.emit(&"planche")
	Events.passage_opened.emit(&"autre")
	Events.memory_recorded.emit(&"ronce_found_bed", {})
	Events.memory_recorded.emit(&"lucien_woken", {})
	progress.legacy.skills.append("stalk")
	var expected := {"passages": ["planche", "autre"], "passages_dir": {}, "skills": ["stalk"],
		"ronce_found_bed": true, "lucien_woken": true, "positions": {}}
	assert(JSON.parse_string(JSON.stringify(progress.legacy)) == expected)
	Clock.advance(2159.0)
	Clock.time_scale = 60.0
	progress.restart(true, 1234)
	assert(Clock.elapsed_seconds == 0.0 and Clock.time_scale == 1.0 and Clock.cycle == 1)
	assert(Clock.phase == Clock.DAY and Clock._next_transition == Clock.DAY_SECONDS)
	progress.legacy.skills.clear()
	progress.free()
	await get_tree().scene_changed
	var game := get_tree().current_scene
	assert(game.scene_file_path == Progress.MAIN and Seed.game_seed == 1234)
	assert(Legacy.data == expected)
	# Tant que A n'a pas encore ajouté Progress à Main.
	progress = get_tree().get_first_node_in_group(&"progress")
	if not progress:
		_start()
	await get_tree().process_frame
	assert(progress.legacy == expected and progress.journal.is_empty())
	assert(skills == [&"stalk"])
	game.free()


func test_restart_discards_legacy_and_replaces_the_scene() -> void:
	Legacy.data = {"passages": ["planche"], "skills": [], "ronce_found_bed": true,
		"lucien_woken": true, "positions": {"ronce": [1, 2, 3]}}
	_start()
	Clock.advance(2000.0)
	progress.restart(false, 4567)
	await get_tree().scene_changed
	var game := get_tree().current_scene
	assert(game.scene_file_path == Progress.MAIN and Seed.game_seed == 4567)
	assert(Legacy.data.is_empty() and Clock.cycle == 1 and not get_tree().paused)
	game.free()
	assert(Legacy.snapshot() == {"passages": [], "passages_dir": {}, "skills": [], "ronce_found_bed": false,
		"lucien_woken": false, "positions": {}})


func test_click_on_paused_main_reloads_without_recapturing_the_mouse_first() -> void:
	var tree := get_tree()
	Legacy.start_morning({}, 1234)
	var error := tree.change_scene_to_file(Progress.MAIN)
	assert(error == OK)
	await tree.scene_changed
	var game := tree.current_scene
	progress = tree.get_first_node_in_group(&"progress")
	if not progress:
		progress = SCENE.instantiate()
		game.add_child(progress)
	hud = tree.get_first_node_in_group(&"hud")
	if not hud:
		hud = preload("res://ui/Hud.tscn").instantiate()
		game.add_child(hud)
	await tree.physics_frame
	Events.memory_recorded.emit(&"lucien_woken", {})
	Events.sleep_requested.emit(game.get_node("Cat"))
	progress.ending.advance(10.0)
	await tree.process_frame
	await tree.process_frame
	assert(tree.paused and hud.morning.is_visible_in_tree())
	var click := InputEventMouseButton.new()
	click.position = hud.morning.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	get_viewport().push_input(click, true)
	assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	click.pressed = false
	get_viewport().push_input(click, true)
	assert(Legacy.data.lucien_woken)
	await tree.scene_changed
	assert(not tree.paused)
	assert(tree.current_scene.scene_file_path == Progress.MAIN and Legacy.data.lucien_woken)
	tree.current_scene.free()
