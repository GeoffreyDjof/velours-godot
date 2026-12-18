extends "res://game/tests/pilot.gd"

const Prompts := preload("res://ui/prompts.gd")

class CountChoices extends Prompts:
	var calls := 0

	func _choose() -> Label:
		calls += 1
		return null


var prompts: Prompts
var red: Mouse
var help: Label
var _age := Life.age


func _ready() -> void:
	start(1234)
	Clock.time_scale = 0.0
	prompts = hud.get_node("Prompts")
	help = game.get_node("HUD/Help")
	help.hide()
	ronce.position = Ground.at(12, 12)
	for mouse in fauna.mice:
		mouse.position = Ground.at(14, 12)
	red = fauna.mice[0]


func _exit_tree() -> void:
	Life.age = _age
	super()


func _place(x := -10.0, z := -4.0, direction := Vector3.RIGHT) -> void:
	cat.position = Ground.at(x, z) + Vector3.UP * 0.01
	face(cat.position + direction)
	await ticks(5)


func _expect(text := "") -> void:
	await ticks(7)
	_check(text)


func _check(text := "") -> void:
	var shown: Array[String] = []
	for label: Label in prompts.get_children():
		if label.is_visible_in_tree():
			shown.append(label.text)
	assert(shown == ([text] if text else []), str(shown, " au lieu de « ", text, " »"))


func _f1() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F1
	key.pressed = true
	get_viewport().push_input(key)
	key.pressed = false
	get_viewport().push_input(key)


func test_catch_at_paws_wins_over_sleep_and_requires_free_paws() -> void:
	await _place()
	Clock.elapsed_seconds = 1920
	red.position = cat.position + Vector3.RIGHT * 0.4
	await _expect("E maintenu · dormir")
	red.position = cat.paws.global_position
	await _expect("E · attraper")
	assert(not cat.carried)
	await hold(&"interact", 2)
	await _expect()
	assert(cat.carried == red and prompts._counts == {&"catch": 1})


func test_push_only_in_front_of_ready_plank_and_count_after_opening() -> void:
	await _place(2, 1, Vector3.BACK)
	await _expect()
	face(Vector3(2, 0, 0))
	await _expect("E · pousser")
	var block := StaticBody3D.new()
	block.collision_layer = 2
	var hit := CollisionShape3D.new()
	hit.shape = SphereShape3D.new()
	block.add_child(hit)
	block.position = Vector3(2, 0.6, -1.0)
	add_child(block)
	await _expect()
	await hold(&"interact", 2)
	assert(not prompts._counts.has(&"push"))
	block.free()
	await _expect("E · pousser")
	await hold(&"interact", 2)
	await _expect()
	assert(not prompts._counts.has(&"push"))
	await ticks(36)
	await _expect()
	assert(prompts._counts[&"push"] == 1)


func test_plank_reports_push_without_triggering_the_fall() -> void:
	await _place(2, 1, Vector3.FORWARD)
	var plank := cat.nearest_interaction()
	assert(plank.has_method(&"can_push"))
	assert(plank.can_push(cat))
	await ticks(40)
	assert(plank.can_push(cat))
	await hold(&"interact", 2)
	assert(not plank.can_push(cat))
	await ticks(38)
	assert(not plank.can_push(cat))


func test_push_without_visible_hint_does_not_count_after_opening() -> void:
	await _place(2, 1, Vector3.BACK)
	await _expect()
	await hold(&"interact", 2)
	await ticks(40)
	assert(not cat.nearest_interaction())
	assert(not prompts._counts.has(&"push"))


func test_jump_only_toward_reachable_grip_and_success_on_landing() -> void:
	var point: Vector3 = first_tree().get_node("Fourche1").global_position
	await _place(point.x - 1.8, point.z, Vector3.LEFT)
	await _expect()
	face(point)
	Life.age = &"kitten"
	await _expect()
	Life.age = &"adult"
	await _expect("Espace maintenu · sauter")
	Input.action_press(&"jump")
	await ticks(22)
	_check("Espace maintenu · sauter")
	await ticks(1)
	_check()
	Input.action_release(&"jump")
	assert(not prompts._counts.has(&"jump"))
	await ticks(42)
	assert(cat.grip and prompts._counts[&"jump"] == 1)


func test_short_jump_hint_disappears_exactly_when_in_reach() -> void:
	var point: Vector3 = first_tree().get_node("Fourche1").global_position
	await _place(point.x - 1.20, point.z)
	await _expect("Espace · sauter")
	Input.action_press(&"jump")
	await ticks(11)
	_check("Espace · sauter")
	await ticks(1)
	_check()
	Input.action_release(&"jump")
	await ticks(42)
	assert(cat.grip and prompts._counts == {&"jump": 1})


func test_chain_changes_long_hint_to_short_and_lands_on_real_second_fork() -> void:
	var first := first_tree().get_node("Fourche1") as Marker3D
	var second := first_tree().get_node("Fourche2") as Marker3D
	cat.position = first.global_position + Vector3.UP * 0.3
	face(second.global_position)
	await ticks(18)
	assert(cat.grip == first)
	await _expect("Espace maintenu · sauter")
	Events.skill_learned.emit(&"climb_chain")
	await _expect("Espace · sauter")
	await jump_to(second.global_position, 15)
	assert(cat.grip == second and prompts._counts == {&"jump": 1})


func test_jump_without_visible_hint_does_not_count_on_landing() -> void:
	var point: Vector3 = first_tree().get_node("Fourche1").global_position
	await _place(point.x - 1.8, point.z)
	await _expect("Espace maintenu · sauter")
	prompts.hide()
	await jump_to(point, 24)
	assert(cat.grip and not prompts._counts.has(&"jump"))


func test_bed_hint_holds_through_short_charge_and_counts_on_landing() -> void:
	await _place(bed.x + 0.08, bed.z + 1.88, Vector3.FORWARD)
	await _expect("Espace maintenu · sauter")
	Input.action_press(&"jump")
	await ticks(18)
	_check("Espace maintenu · sauter")
	await ticks(6)
	_check()
	Input.action_release(&"jump")
	await ticks(10)
	assert(not prompts._counts.has(&"jump"))
	await ticks(40)
	assert(cat.position.distance_to(bed) < 0.02 and prompts._counts == {&"jump": 1})
	await _expect("M · miauler")


func test_meow_before_sleep_at_the_bed() -> void:
	Clock.elapsed_seconds = 1920
	await _place(bed.x + 1.5, bed.z)
	await _expect("M · miauler")


func test_meow_exit_margin_keeps_hint_stable() -> void:
	await _place()
	ronce.position = cat.position + Vector3.RIGHT * 7.99
	await _expect("M · miauler")
	ronce.position.x += 0.48
	await _expect("M · miauler")
	ronce.position.x += 0.05
	await _expect()


func test_meow_near_bed_or_within_eight_meters_of_ronce() -> void:
	await _place(bed.x + 1.5, bed.z)
	await _expect("M · miauler")
	await _place()
	ronce.position = cat.position + Vector3.RIGHT * 8.0
	await _expect()
	ronce.position.x -= 0.01
	await _expect("M · miauler")
	Events.noise_emitted.emit(ronce.position, 15, &"meow", ronce)
	for i in 3:
		await _expect("M · miauler")
		await hold(&"meow", 2)
	await _expect()
	assert(prompts._counts == {&"meow": 3})
	_f1()
	await _expect("M · miauler")
	_f1()
	await _expect()


func test_first_mouse_requires_camera_visibility_and_a_clear_ray() -> void:
	await _place()
	red.position = cat.position + Vector3.RIGHT * 6.0
	await _expect()
	red.position = cat.position + Vector3.LEFT * 4.0
	await _expect()
	red.position = cat.position + Vector3.RIGHT * 3.0
	red.state = Mouse.State.HIDE
	await _expect()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	wall.position = cat.position + Vector3(1, 0.5, 0)
	add_child(wall)
	red.state = Mouse.State.EAT
	await _expect()
	wall.free()
	await _expect("C · se tapir")
	await ticks(60)
	await hold(&"stalk", 40)
	await _expect()
	assert(prompts._counts == {&"stalk": 1})
	_f1()
	await _expect("C · se tapir")
	red.position = cat.position + Vector3.RIGHT * 6.51
	await _expect()


func test_brief_glance_does_not_use_up_stalk_hint() -> void:
	await _place()
	for i in 2:
		red.position = cat.position + Vector3.RIGHT * 3.0
		await _expect("C · se tapir")
		await ticks(31)
		assert(not prompts._seen_mouse)
		red.position = cat.position + Vector3.RIGHT * 7.0
		await _expect()
	red.position = cat.position + Vector3.RIGHT * 3.0
	await _expect("C · se tapir")
	await ticks(60)
	assert(prompts._seen_mouse)
	red.position = cat.position + Vector3.RIGHT * 7.0
	await _expect()
	red.position = cat.position + Vector3.RIGHT * 3.0
	await _expect()


func test_sleep_at_minute_32_only_at_rest_and_clear_on_ending() -> void:
	await _place()
	Clock.elapsed_seconds = 1919.99
	await _expect()
	Clock.elapsed_seconds = 1920.0
	Input.action_press(&"move_forward")
	await _expect()
	Input.action_release(&"move_forward")
	await _expect("E maintenu · dormir")
	await hold(&"interact", 80)
	await _expect("E maintenu · dormir")
	assert(not prompts._counts.has(&"sleep"))
	await hold(&"interact", 95)
	await _expect()
	assert(progress.ending and Legacy.life.prompts[&"sleep"] == 1)
	assert(not prompts.visible)


func test_unprompted_meows_do_not_retire_the_bed_hint() -> void:
	await _place()
	await _expect()
	for i in 3:
		await hold(&"meow", 2)
		await ticks(2)
	assert(not prompts._counts.has(&"meow"))
	await _place(bed.x + 1.5, bed.z)
	await _expect("M · miauler")


func test_only_the_displayed_action_counts() -> void:
	await _place()
	Clock.elapsed_seconds = 1920
	await _expect("E maintenu · dormir")
	await hold(&"meow", 2)
	assert(not prompts._counts.has(&"meow"))


func test_choices_run_ten_times_per_second() -> void:
	await _place()
	var counter := CountChoices.new()
	hud.add_child(counter)
	await ticks(60)
	assert(counter.calls == 10, str(counter.calls))


func test_prompts_leave_space_for_two_subtitles_and_help_is_four_lines() -> void:
	await _place()
	ronce.position = cat.position + Vector3.RIGHT * 4.0
	Events.subtitle.emit("Un\nDeux", self, 2.0)
	await _expect("M · miauler")
	await get_tree().process_frame
	await get_tree().process_frame
	var label := prompts._current
	assert(absf(label.get_global_rect().get_center().x - get_viewport().get_visible_rect().size.x / 2.0) < 1)
	assert(hud.subtitles.get_global_rect().end.y < label.get_global_rect().position.y)
	_f1()
	assert(help.visible and help.get_line_count() == 4 and "Flèches" in help.text and "ZQSD" in help.text)


func test_budget_counts_both_jump_hints_and_covers_the_displayed_help() -> void:
	var budget := preload("res://progress/tests/test_text.gd").new()
	add_child(budget)
	var lines := budget._hud_text()
	var hints: Array[String] = []
	for label: Label in prompts.get_children():
		assert(lines.count(label.text) == 1)
		hints.append(label.text)
	assert("Espace · sauter" in hints and "Espace maintenu · sauter" in hints)
	assert(hints.size() == 7 and budget._words(hints) == 17)
	# Le budget global lit le libellé de Main avant _ready.
	var scene := MAIN.instantiate()
	var original: String = scene.get_node("HUD/Help").text
	scene.free()
	assert(budget._words([help.text]) <= budget._words([original]))
	print("Invites · ", budget._words(hints), " mots · aide affichée · ", budget._words([help.text]))
