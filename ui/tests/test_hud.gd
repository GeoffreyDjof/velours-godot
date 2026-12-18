extends Node

const Hud := preload("res://ui/hud.gd")
const SCENE := preload("res://ui/Hud.tscn")
var hud: Hud
var requests: Array[Array] = []
var _seed := Seed.game_seed


func _ready() -> void:
	Seed.game_seed = 1234
	hud = SCENE.instantiate()
	add_child(hud)
	hud.restart_requested.connect(_request)


func _exit_tree() -> void:
	Seed.game_seed = _seed


func _request(keep: bool, value: int) -> void:
	requests.append([keep, value])


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event)
	event.pressed = false
	get_viewport().push_input(event)


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	get_viewport().push_input(event, true)
	event.pressed = false
	get_viewport().push_input(event, true)


func test_subtitle_fades_inside_the_requested_duration() -> void:
	var lines := hud.subtitles
	var label: Label = lines.get_child(0)
	Events.subtitle.emit("Encore toi…", self, 2.2)
	assert(label.visible and label.text == "Encore toi…" and label.modulate.a == 0.0)
	lines._process(0.09)
	assert(is_equal_approx(label.modulate.a, 0.5))
	lines._process(1.0)
	assert(label.modulate.a == 1.0)
	lines._process(1.02)
	assert(is_equal_approx(label.modulate.a, 0.5))
	lines._process(0.09)
	assert(not label.visible and lines.active.is_empty())


func test_two_lines_fifo_and_overshoot() -> void:
	var lines := hud.subtitles
	Events.subtitle.emit("A\nB", self, 1.0)
	Events.subtitle.emit("C", self, 2.0)
	Events.subtitle.emit("D", self, 1.5)
	assert(lines.active.size() == 2 and lines.queue.size() == 2)
	assert(lines.get_child(0).text == "A" and lines.get_child(1).text == "B")
	lines._process(1.5)
	assert(lines.get_child(0).text == "C" and lines.get_child(1).text == "D")
	lines._process(1.0)
	assert(lines.active.size() == 1 and lines.get_child(0).text == "C")
	assert(not lines.get_child(1).visible)
	lines._process(0.5)
	assert(lines.active.is_empty() and lines.queue.is_empty())


func test_long_subtitles_wrap_within_sixty_percent_of_the_screen() -> void:
	var lines := hud.subtitles
	var text := "Dans les herbes hautes, ".repeat(6) + "\n" + "Miaou".repeat(28)
	Events.subtitle.emit(text, self, 3.0)
	assert(lines.active.size() == 2 and not lines.queue.is_empty())
	var width := hud.get_viewport().get_visible_rect().size.x
	var shown := ""
	var pages := ceili((lines.active.size() + lines.queue.size()) / 2.0)
	for page in pages:
		lines.set_process(false)
		await get_tree().process_frame
		await get_tree().process_frame
		var count := 0
		for label: Label in lines.get_children():
			if not label.visible:
				continue
			assert(label.size.x <= 0.6 * width + 1, str(label.size))
			count += label.get_visible_line_count()
			assert(absf(label.get_global_rect().get_center().x - width * 0.5) <= 1.0)
			shown += label.text
		assert(count > 0 and count <= 2)
		lines._process(3.0 / pages)
	assert(lines.active.is_empty() and lines.queue.is_empty())
	assert(shown.replace(" ", "") == text.replace(" ", "").replace("\n", ""))


func test_one_duration_for_all_pages_including_explicit_breaks() -> void:
	var lines := hud.subtitles
	Events.subtitle.emit("A\nB\nC\nD\nE", self, 3.0)
	lines._process(1.0)
	assert(lines.active[0].text == "C" and lines.active[1].text == "D")
	lines._process(1.99)
	assert(lines.active.size() == 1 and lines.active[0].text == "E")
	lines._process(0.01)
	assert(lines.active.is_empty() and lines.queue.is_empty())


func test_multi_page_message_waits_for_both_lines() -> void:
	var lines := hud.subtitles
	Events.subtitle.emit("Avant", self, 1.0)
	Events.subtitle.emit("A\nB\nC", self, 2.0)
	lines._process(1.0)
	assert(lines.active.size() == 2 and lines.active[0].text == "A" and lines.active[1].text == "B")
	lines._process(1.0)
	assert(lines.active.size() == 1 and lines.active[0].text == "C")
	lines._process(1.0)
	assert(lines.active.is_empty() and lines.queue.is_empty())


func test_subtitle_clock_stops_in_pause_except_during_ending() -> void:
	var lines := hud.subtitles
	Events.subtitle.emit("Encore toi…", self, 2.2)
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	var paused_age: float = lines.active[0].age
	hud.begin_sleep()
	lines.enqueue("Fin", self, 2.2)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	assert(paused_age == 0.0 and lines.active[0].age > 0.0, str(paused_age))


func test_real_first_stalk_step_announces_once_and_sleep_flushes_the_queue() -> void:
	var cat := preload("res://cat/Cat.tscn").instantiate()
	add_child(cat)
	Events.skill_learned.emit(&"stalk")
	assert(hud.subtitles.active.is_empty())
	cat.is_stalking = true
	cat._steps(0.35, false, 1.0)
	cat._steps(0.35, false, 1.0)
	assert(hud.subtitles.active.size() == 1)
	assert(hud.subtitles.get_child(0).text == cat.FIRST_USE[&"stalk"])
	Events.subtitle.emit("A\nB", self, 1.0)
	assert(hud.subtitles.queue.size() == 2)
	hud.begin_sleep()
	Events.subtitle.emit("A", self, 1.0)
	assert(hud.subtitles.active.is_empty() and hud.subtitles.queue.is_empty())
	assert(not hud.subtitles.get_child(0).visible and not hud.subtitles.get_child(1).visible)


func test_memory_shade_follows_the_fade() -> void:
	var screen := SubViewport.new()
	screen.size = Vector2i(128, 128)
	screen.transparent_bg = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	hud.reparent(screen)
	var opacity: Array[float] = []
	for alpha: float in [0.0, 0.5, 1.0]:
		hud.show_memory({"cycle": 1, "text": "Soir"}, alpha)
		assert(hud.memory.visible and hud.memory.modulate.a == alpha)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			opacity.append(screen.get_texture().get_image().get_pixel(64, 120).a)
	if not opacity.is_empty():
		print("Fondu du fond · ", opacity)
		assert(opacity[0] == 0.0 and opacity[2] > 0.7)
		assert(absf(opacity[1] - opacity[2] * 0.5) < 0.01)


func test_keyboard_morning_and_seed_dialog() -> void:
	hud.show_menu()
	await get_tree().process_frame
	_key(KEY_ENTER)
	assert(requests == [[true, 1234]])
	_key(KEY_DOWN)
	assert(hud.change.has_focus())
	_key(KEY_ENTER)
	assert(hud.field.has_focus())
	_key(KEY_ESCAPE)
	assert(hud.change.has_focus() and not hud.field.is_visible_in_tree())


func test_mouse_and_numeric_seed_including_zero() -> void:
	hud.show_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	_click(hud.change)
	assert(hud.field.is_visible_in_tree())
	hud.field.text = "1234x"
	hud.field.text_changed.emit(hud.field.text)
	assert(hud.play.disabled)
	_key(KEY_ENTER)
	assert(requests.is_empty())
	hud.field.text = "0"
	hud.field.text_changed.emit(hud.field.text)
	await get_tree().process_frame
	_click(hud.play)
	assert(requests == [[false, 0]])


func test_empty_seed_draws_from_the_menu_sequence() -> void:
	hud.show_menu()
	hud.change.pressed.emit()
	var expected := Seed.rng_for(&"ui", &"graines").randi()
	_key(KEY_ENTER)
	assert(requests == [[false, expected]], str(requests))


func test_signed_seed_boundaries_do_not_saturate() -> void:
	hud.show_menu()
	hud.change.pressed.emit()
	for invalid: String in ["9223372036854775808", "-9223372036854775809", "2.5", "1e9"]:
		hud.field.text = invalid
		hud.field.text_submitted.emit(invalid)
		assert(hud.play.disabled and requests.is_empty())
	hud.field.text = "-001234"
	hud.field.text_submitted.emit(hud.field.text)
	assert(requests == [[false, -1234]])


func test_age_picker_after_first_life_and_keyboard_back() -> void:
	var before := Legacy.completed
	Legacy.completed = true
	var selected: Array[StringName] = []
	hud.age_requested.connect(func(age: StringName) -> void: selected.append(age))
	hud.show_title()
	Legacy.completed = before
	await get_tree().process_frame
	assert(hud.morning.text == "Une vie")
	_key(KEY_DOWN)
	var resume := hud.get_node("%Resume") as Button
	assert(resume.has_focus() and not resume.disabled)
	_key(KEY_ENTER)
	await get_tree().process_frame
	var choices := hud.get_node("%Ages")
	assert(choices.visible and choices.get_child(0).has_focus())
	_key(KEY_ESCAPE)
	assert(resume.has_focus() and not choices.visible)
	_key(KEY_ENTER)
	await get_tree().process_frame
	for i in Life.AGES.size():
		var button := choices.get_child(i) as Button
		assert(button.text == Hud.AGES[i])
		_click(button)
	assert(selected == Life.AGES)


func test_title_accepts_an_explicit_seed_and_starts_in_the_nest() -> void:
	var starts: Array[StringName] = []
	hud.age_requested.connect(func(age: StringName) -> void: starts.append(age))
	hud.show_title()
	hud.change.pressed.emit()
	hud.field.text = "4567"
	hud.field.text_submitted.emit(hud.field.text)
	assert(starts == [&"nest"] and Seed.game_seed == 4567)


func test_paw_prompt_stays_inside_the_viewport_and_clears_on_sleep() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	var label := hud.get_node("AtPaws") as Label
	for paw: Vector3 in [Vector3.LEFT, Vector3(3, -4, -1), Vector3(0, 0, -2)]:
		hud.at_paws(Hud.FINAL, paw)
		assert(label.visible and get_viewport().get_visible_rect().encloses(label.get_global_rect()))
		assert(not hud.get_node("Prompts").visible)
	hud.begin_sleep()
	assert(not label.visible)


func test_album_centers_the_choices_and_the_seed_editor() -> void:
	hud.begin_sleep()
	hud.prepare_album()
	hud.show_menu()
	await get_tree().process_frame
	var center := get_viewport().get_visible_rect().get_center()
	assert(absf(hud.morning.get_global_rect().get_center().x - center.x) < 1)
	hud.change.pressed.emit()
	await get_tree().process_frame
	assert(absf(hud.field.get_global_rect().get_center().x - center.x) < 1)
