extends "res://cat/tests/orchard_fixture.gd"

const TOY := preload("res://cat/tests/toy.gd")
const PREY := preload("res://cat/tests/prey.gd")
const CHIME := "Tintement de la gamelle"

var _fed: Array[Node] = []
var _sleep: Array[Node] = []


func _ready() -> void:
	super()
	Events.cat_fed.connect(func(source: Node) -> void:
		if source == cat:
			_fed.append(source))
	Events.sleep_requested.connect(func(source: Node) -> void:
		if source == cat:
			_sleep.append(source))


func _time_at(seconds: float) -> void:
	Clock.elapsed_seconds = seconds
	await _ticks(2)


func _press_e() -> void:
	# Une action simulée dans physics_frame devient « just_pressed » au pas suivant.
	_press(&"interact")
	await _ticks(1)
	assert(Input.is_action_just_pressed("interact"))


func _nearby_toy() -> TOY:
	var toy := TOY.new()
	toy.add_to_group(&"interactable")
	toy.position = cat.position + Vector3.LEFT * 0.2
	add_child(toy)
	return toy


func test_hunger_calls_from_nearby_bowl_only_once_per_minute() -> void:
	var rig := cat.visual.find_child("Skeleton3D", true, false) as Skeleton3D
	var ears: Dictionary[int, Quaternion] = {}
	rig.skeleton_updated.connect(func() -> void:
		for id: String in ["Ear.L", "Ear.R"]:
			var ear := rig.find_bone(id)
			ears[ear] = rig.get_bone_global_pose(ear).basis.get_rotation_quaternion()
	)
	await _place(bowl.position + Vector3.RIGHT * 19.9)
	await _time_at(179.99)
	assert(not subtitles.has(CHIME))
	await _place(bowl.position + Vector3.RIGHT * 20.1)
	await _time_at(180.0)
	assert(not subtitles.has(CHIME))
	await _place(bowl.position + Vector3.RIGHT * 19.9)
	assert(subtitles == [CHIME])
	# Godot restaure les os après skeleton_updated. Mesurer les deux pavillons dressés.
	assert(ears.size() == 2 and cat.visual._expression.side < 0.0)
	for ear: int in ears:
		var raw := rig.get_bone_global_pose(ear).basis.get_rotation_quaternion()
		assert(raw.angle_to(ears[ear]) > deg_to_rad(20.0))
	await _time_at(239.99)
	assert(subtitles == [CHIME])
	await _time_at(240.0)
	assert(subtitles == [CHIME, CHIME])


func test_eat_at_bowl_for_two_seconds_then_hungry_after_eight_minutes() -> void:
	await _place(bowl.position + Vector3.BACK * 0.61)
	await _time_at(180.0)
	await _hold(&"interact", 1)
	await _ticks(120)
	assert(_fed.is_empty())
	await _place(bowl.position + Vector3.BACK * 0.59)
	await _press_e()
	await _hold(&"move_left", 119)
	var muzzle := cat.mouth.global_position - bowl.global_position
	assert(_clip() == &"eat" and muzzle.slide(Vector3.UP).length() < 0.13)
	assert(muzzle.y > 0.12 and muzzle.y < 0.16, str(muzzle))
	assert(_fed.is_empty())
	Clock.elapsed_seconds = 182.0
	await _ticks(1)
	assert(_fed == [cat])
	await _time_at(661.99)
	assert(subtitles == [CHIME])
	await _time_at(662.0)
	assert(subtitles == [CHIME, CHIME] and _fed == [cat])


func _sprint(seconds: int) -> void:
	# Allers-retours sur une bande dégagée du chemin à l'ouest de la planche.
	for i in seconds:
		cat.camera.rotation.y = PI / 2 if i % 2 == 0 else -PI / 2
		var start := cat.global_position
		await _ticks(60)
		assert(absf(start.distance_to(cat.global_position) - 6.0) < 0.05)


func _check_six_second_sprint() -> void:
	await _place(Vector3(-10, 0, -4))
	_press(&"move_forward")
	_press(&"run")
	await _sprint(6)
	await _ticks(1)
	assert(is_equal_approx(cat.velocity.length(), 2.0))


func test_bonus_lasts_six_seconds_then_four_after_recovery() -> void:
	await _ticks(5)
	await _time_at(180.0)
	await _press_e()
	await _ticks(120)
	Input.action_release(&"interact")
	assert(_fed == [cat])
	await _check_six_second_sprint()
	await _ticks(179)
	await _sprint(4)
	await _ticks(1)
	assert(is_equal_approx(cat.velocity.length(), 2.0))


func test_meal_after_exhaustion_restores_six_seconds() -> void:
	await _place(Vector3(-10, 0, -4))
	_press(&"move_forward")
	_press(&"run")
	await _sprint(4)
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	assert(cat._exhausted and cat._sprint < 0.01, str(cat._sprint))
	await _place(bowl.position + Vector3.BACK * 0.45)
	await _hold(&"interact", 122)
	assert(_fed == [cat])
	await _check_six_second_sprint()


func test_two_meals_still_give_at_most_six_seconds_of_sprint() -> void:
	await _ticks(5)
	for meal in 2:
		await _hold(&"interact", 121)
		await _ticks(1)
	assert(_fed == [cat, cat])
	await _check_six_second_sprint()


func test_interactive_bowl_starts_a_meal() -> void:
	await _ticks(5)
	var other := _nearby_toy()
	other.add_to_group(&"bowl")
	await _hold(&"interact", 125)
	assert(_fed == [cat] and other.touches == 0)
	assert(cat.global_basis.z.dot(Vector3.RIGHT) > 0.99)


func test_second_bowl_marker_in_range_starts_a_meal() -> void:
	await _place(bowl.position + Vector3.BACK * 2.0)
	var other := Marker3D.new()
	other.add_to_group(&"bowl")
	other.position = cat.position + Vector3.RIGHT * 0.33
	add_child(other)
	await _hold(&"interact", 125)
	assert(_fed == [cat])


func _away_from_bowl() -> void:
	await _place(bowl.position + Vector3.BACK * 2.0)
	assert(cat.global_position.distance_to(bowl.global_position) > 0.6)


func test_sleep_only_after_minute_32_and_uninterrupted_hold() -> void:
	await _away_from_bowl()
	await _time_at(1919.99)
	await _hold(&"interact", 95)
	assert(_sleep.is_empty() and _clip() != &"lie")
	await _time_at(1920.0)
	await _press_e()
	await _ticks(89)
	Input.action_release(&"interact")
	await _ticks(2)
	await _press_e()
	await _ticks(89)
	assert(_sleep.is_empty())
	await _ticks(1)
	assert(_sleep == [cat])
	await _ticks(100)
	Input.action_release(&"interact")
	await _ticks(10)
	assert(_sleep == [cat] and _clip() == &"lie")
	await _hold(&"move_left", 10)
	assert(_clip() == &"move")


func test_walking_cancels_sleep_until_e_is_pressed_again() -> void:
	await _away_from_bowl()
	await _time_at(1920.0)
	var start := cat.position
	await _press_e()
	await _ticks(45)
	await _hold(&"move_back", 100)
	await _ticks(100)
	assert(cat.position.distance_to(start) > 2.0)
	assert(_sleep.is_empty() and _fed.is_empty())


func test_jump_charge_interrupts_sleep_hold() -> void:
	await _away_from_bowl()
	await _time_at(1920.0)
	await _press_e()
	await _ticks(89)
	_press(&"jump")
	await _ticks(100)
	assert(_sleep.is_empty() and _clip() == &"pounce_ready")


func _fall_asleep() -> void:
	await _away_from_bowl()
	await _time_at(1920.0)
	await _hold(&"interact", 100)
	await _ticks(5)
	assert(_sleep == [cat] and _clip() == &"lie")


func test_wake_does_not_restart_sleep_hold() -> void:
	await _fall_asleep()
	await _hold(&"interact", 100)
	assert(_sleep == [cat] and _clip() == &"move")


func test_wake_does_not_interact_until_next_press() -> void:
	await _fall_asleep()
	var toy := _nearby_toy()
	await _hold(&"interact", 5)
	assert(_clip() == &"move" and toy.touches == 0)
	await _ticks(2)
	await _hold(&"interact", 5)
	assert(toy.touches == 1)


func test_interaction_consumes_whole_hold_even_after_target_moves() -> void:
	await _away_from_bowl()
	await _time_at(1920.0)
	var toy := _nearby_toy()
	await _hold(&"interact", 125)
	assert(toy.touches == 1 and _fed.is_empty() and _sleep.is_empty())
	await _ticks(1)
	await _hold(&"interact", 100)
	assert(_sleep == [cat] and _fed.is_empty())


func test_nearer_interaction_before_meal_at_bowl() -> void:
	await _ticks(5)
	await _time_at(1920.0)
	var toy := _nearby_toy()
	await _hold(&"interact", 125)
	assert(toy.touches == 1 and _fed.is_empty())
	await _ticks(1)
	await _hold(&"interact", 220)
	assert(_fed == [cat] and _sleep.is_empty())


func _catch_then_release() -> void:
	var mouse := PREY.new()
	mouse.add_to_group(&"prey")
	mouse.collision_layer = 4
	mouse.position = cat.paws.global_position
	var hit := CollisionShape3D.new()
	hit.shape = SphereShape3D.new()
	hit.shape.radius = 0.03
	mouse.add_child(hit)
	add_child(mouse)
	await _ticks(2)
	await _hold(&"interact", 125)
	assert(cat.carried == mouse and _fed.is_empty() and _sleep.is_empty())
	await _ticks(2)
	await _hold(&"interact", 125)
	assert(not cat.carried and _fed.is_empty() and _sleep.is_empty())


func test_catch_then_release_before_meal_at_bowl() -> void:
	await _ticks(5)
	await _time_at(1920.0)
	await _catch_then_release()


func test_catch_then_release_consumes_sleep_hold() -> void:
	await _away_from_bowl()
	await _time_at(1920.0)
	await _catch_then_release()
