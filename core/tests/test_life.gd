extends Node

var _age := Life.age


func _exit_tree() -> void:
	Life.age = _age


func _check(age: StringName, sprint: float, short: float, long_jump: float, fits: bool,
		height: float, territory: StringName, sleep_after: float) -> void:
	Life.age = age
	var body := Life.profile()
	assert(body.sprint_base == sprint and Life.sprint_limit() == sprint)
	assert(body.jump_short_m == short and body.jump_long_m == long_jump)
	assert(body.charge_short_s == 0.20 and body.charge_long_s == 0.45)
	assert(body.fits_barn_door == fits and body.camera_height == height)
	assert(body.territory == territory)
	assert(body.sleep_after_s == sleep_after)
	assert(Life.sprint_limit(-1.0) == sprint)
	assert(Life.sprint_limit(10.0) == (sprint + 2.0 if sprint else 0.0))
	body.sprint_base = 99.0
	assert(Life.profile().sprint_base == sprint)


func test_nest_crawl_only() -> void:
	_check(&"nest", 0.0, 0.0, 0.0, true, 0.08, &"nest", 0.0)


func test_kitten_short_jump_and_low_door() -> void:
	_check(&"kitten", 2.0, 1.20, 0.0, true, 0.20, &"barn_yard", 300.0)


func test_young_shoulders_stop_at_the_door() -> void:
	_check(&"young", 3.0, 1.20, 2.40, false, 0.33, &"hedge", 1920.0)


func test_adult_preserves_the_slice_by_default() -> void:
	assert(Life.age == &"adult")
	_check(&"adult", 4.0, 1.20, 2.40, false, 0.45, &"ridge", 1920.0)
	assert(Life.sprint_limit(1.0) == 5.0 and Life.sprint_limit(2.0) == 6.0)


func test_old_keeps_the_long_jump() -> void:
	_check(&"old", 2.0, 1.20, 2.40, false, 0.45, &"shortcuts", 600.0)
