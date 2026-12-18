extends "fixture.gd"

const Stalk := preload("stalk.gd")
const Lucien := preload("res://master/lucien.gd")


func _ready() -> void:
	super()
	_first_hunt()


func test_only_ronce_reaches_red_at_nine_metres() -> void:
	await get_tree().physics_frame
	_sit()
	var start := ronce.position
	Stalk.away(cat, ronce, 13.0)
	assert(ronce.state == &"sit" and ronce.visual.player.current_animation == &"sit")
	assert(ronce.position == start and ronce.motion.clear_line(cat.position))
	Stalk.away(cat, ronce, 14.0)
	# La rousse arrive au repas une fois Miso passé hors de sa vue.
	var red := _populate()
	var first_step := red.position
	red.position = start + Vector3.RIGHT * 5.0
	assert(ronce.position.distance_to(red.position) == 5.0)
	assert(absf(red.position.distance_to(cat.position) - 9.0) < 0.015)
	var butterfly := fauna.butterflies[0]
	butterfly.position = red.position.move_toward(first_step, 1.15) + Vector3.UP * 0.22
	Input.action_press(&"meow")
	cat.set_physics_process(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	cat.set_physics_process(false)
	Input.action_release(&"meow")
	for tick in 29:
		ronce.advance(STEP)
		fauna.advance(STEP)
	assert(red.state == Mouse.State.EAT and noises.is_empty())
	assert(butterfly.state == Butterfly.State.PERCH)
	assert(ronce.visual.greeting.curl > 0.95)
	ronce.advance(STEP)
	assert(noises == [&"meow"] and radii.meow == 15.0)
	assert(memories == [&"ronce_sat", &"ronce_called"])
	var meal := red.position
	fauna.advance(0.2)
	assert(red.state == Mouse.State.FLEE and red.position.distance_to(meal) > 0.3)
	assert(butterfly.state == Butterfly.State.BURST)


func test_calm_requires_four_uninterrupted_seconds_and_a_new_encounter() -> void:
	assert(ronce.is_in_group(&"ronce") and ronce.collision_layer == 4)
	cat.position = ronce.position + Vector3.LEFT * 0.9
	ronce.advance(3.9)
	assert(ronce.state == &"hunt")
	cat.position.x -= 0.2
	ronce.advance(0.1)
	cat.position.x += 0.2
	ronce.advance(3.9)
	assert(ronce.state == &"hunt")
	ronce.advance(0.1)
	assert(states == [&"hunt", &"sit"])
	cat.position.x -= 6.0
	for tick in 400:
		ronce.advance(0.1)
		if ronce.state != &"sit":
			break
	ronce.advance(0.2)
	cat.position = ronce.position + Vector3.LEFT * 2.0
	ronce.advance(0.1)
	ronce.advance(29 * STEP)
	assert(noises.is_empty() and ronce.visual.greeting.curl > 0.95)
	ronce.advance(STEP)
	ronce.advance(1.0)
	assert(noises == [&"meow"] and memories == [&"ronce_sat", &"ronce_sat", &"ronce_called"])


func test_return_during_the_same_sit_gets_one_greeting() -> void:
	_sit()
	cat.position = ronce.position + Vector3.RIGHT * 5.0
	ronce.advance(0.1)
	cat.position = ronce.position + Vector3.RIGHT * 3.5
	ronce.advance(0.6)
	assert(noises.is_empty())
	cat.position = ronce.position + Vector3.RIGHT * 5.5
	ronce.advance(0.1)
	cat.position = ronce.position + Vector3.RIGHT * 4.0
	ronce.advance(0.6)
	assert(noises.is_empty())
	cat.position = ronce.position + Vector3.RIGHT * 3.5
	ronce.advance(0.1 + 29 * STEP)
	assert(noises.is_empty() and ronce.state == &"sit")
	ronce.advance(STEP)
	assert(noises == [&"meow"])
	ronce.advance(1.0)
	assert(memories == [&"ronce_sat", &"ronce_called"])


func test_greeting_finishes_even_when_miso_returns_just_before_sit_ends() -> void:
	_sit()
	cat.position = ronce.position + Vector3.RIGHT * 5.5
	ronce.advance((ronce._sit_decisions - 2) * 0.1)
	cat.position = ronce.position + Vector3.RIGHT * 3.5
	ronce.advance(0.6)
	assert(noises == [&"meow"] and memories == [&"ronce_sat", &"ronce_called"])
	ronce.advance(0.1)
	assert(ronce.state != &"sit")


func _advance_with_lucien(lucien: Lucien, seconds: float) -> void:
	for tick in roundi(seconds / STEP):
		Clock.elapsed_seconds += STEP
		ronce.advance(STEP)
		lucien._physics_process(STEP)


func test_ronce_answer_then_greeting_wake_lucien_without_a_nearby_miso() -> void:
	Clock.cycle = 1
	Clock.elapsed_seconds = 0.0
	var lucien: Lucien = preload("res://master/Lucien.tscn").instantiate()
	add_child(lucien)
	ronce.position = Nav.point_position(&"lit") + Vector3.BACK
	_sit()
	cat.position = ronce.position + Vector3.RIGHT * 5.5
	assert(cat.position.distance_to(bed.position) > 3.0)
	cat._noise(&"meow", 15.0)
	assert(lucien.state == &"asleep")
	_advance_with_lucien(lucien, 0.5)
	assert(lucien.state == &"stirring" and noises == [&"meow"])
	_advance_with_lucien(lucien, 3.0)
	assert(lucien.state == &"eye_open" and lucien.points == 2)
	# Miso revient sans miauler. Seul le salut de Ronce peut achever le réveil.
	cat.position = ronce.position + Vector3.RIGHT * 3.5
	_advance_with_lucien(lucien, 7.0)
	assert(lucien.state == &"startled" and memories.count(&"lucien_woken") == 1, str(lucien.state))
	assert(noises == [&"meow", &"meow"] and memories.count(&"ronce_called") == 2)


func test_sitting_only_answers_miso_inside_fifteen_metres() -> void:
	cat._noise(&"meow", 15.0)
	ronce.advance(0.6)
	_sit()
	cat.position = ronce.position + Vector3.RIGHT * 15.1
	cat._noise(&"meow", 15.0)
	Events.noise_emitted.emit(ronce.position, 15.0, &"meow", world)
	ronce.advance(0.6)
	assert(noises.is_empty())


func test_sprint_at_two_and_a_half_metres_scares_both() -> void:
	await get_tree().physics_frame
	var red := _populate()
	var start := ronce.position
	red.position = start + Vector3.LEFT * 5.8
	cat.position = start + Vector3.RIGHT * 2.5
	cat.velocity = Vector3.LEFT * 6.0
	ronce.advance(0.1)
	assert(ronce.state == &"flee" and radii.run == 7.0)
	fauna.advance(0.1)
	assert(red.state == Mouse.State.FLEE)
	ronce.advance(0.5)
	assert(ronce.position.x < start.x - 2.9)
	assert(is_equal_approx(ronce.velocity.length(), 6.0))
	ronce.advance(1.2)
	assert(not ronce._at_spot and states == [&"hunt", &"flee"])
	cat.velocity = Vector3.ZERO
	ronce.advance(6.0)
	assert(states == [&"hunt", &"flee", &"hunt"])


func _start_stalking_mouse() -> void:
	var mouse: Mouse = preload("res://fauna/Mouse.tscn").instantiate()
	add_child(mouse)
	mouse.position = ronce.position + Vector3.RIGHT * 3.0
	ronce.advance(0.1)
	assert(ronce.state == &"hunt" and not ronce.motion.airborne)


func _check_undisturbed_grass(bands: Array[Node]) -> void:
	# Avant la première image, Godot peut encore avoir activé _process à l’entrée
	# dans l’arbre. Seule la trace laissée dans le matériau mesure les contacts.
	for band in bands.slice(1):
		var other: ShaderMaterial = band.get_node("Brins").material_override
		for ripple: Vector4 in other.get_shader_parameter("ripples"):
			assert(ripple == Vector4.ZERO)


func test_grass_ripples_only_under_moving_paws_at_most_ten_times_per_second() -> void:
	var bands := get_tree().get_nodes_in_group(&"tall_grass")
	var grass: Area3D = bands[0]
	grass.global_position = ronce.global_position
	var wind: ShaderMaterial = grass.get_node("Brins").material_override
	await get_tree().physics_frame
	ronce.advance(0.2)
	assert(wind.get_shader_parameter("ripples")[0] == Vector4.ZERO)
	_start_stalking_mouse()
	var stalk := ronce.global_position
	ronce._visit(1)
	ronce.advance(0.1)
	var walk := ronce.global_position
	cat.position = ronce.position + Vector3.LEFT * 2.0
	cat._noise(&"run", 7.0)
	ronce.advance(0.1)
	var run := ronce.global_position
	ronce.advance(5 * STEP)
	var ripples: PackedVector4Array = wind.get_shader_parameter("ripples")
	assert(ripples[0].is_equal_approx(Vector4(stalk.x, stalk.z, 0.3, 1.0)), str(ripples))
	assert(ripples[1].is_equal_approx(Vector4(walk.x, walk.z, 0.6, 1.0)), str(ripples))
	assert(ripples[2].is_equal_approx(Vector4(run.x, run.z, 1.0, 1.0)), str(ripples))
	assert(ripples[3] == Vector4.ZERO)
	_check_undisturbed_grass(bands)


func test_walk_emits_one_step_per_stride_and_only_grass_carries_it() -> void:
	var grass: Area3D = get_tree().get_first_node_in_group(&"tall_grass")
	for radius: float in [0.0, 0.5]:
		if radius > 0.0:
			grass.global_position = ronce.global_position
		await get_tree().physics_frame
		noises.clear()
		ronce._visit(1)
		ronce.advance(0.4)
		assert(noises == [&"step", &"step"], str(noises))
		assert(radii.step == radius)


func _pounce(success: bool) -> Mouse:
	var red := _populate()
	var side := Vector3.RIGHT if success else Vector3.LEFT
	red.position = ronce.position + side * 1.68
	for other in fauna.mice:
		if other != red:
			other.position = Vector3(2, 0, -10)
	noises.clear()
	ronce.advance(0.5)
	assert(absf(ronce.velocity.length() - 0.8) < 0.01)
	assert(noises == [&"stalk_step"] and radii.stalk_step == 1.6)
	for tick in 60:
		ronce.advance(STEP)
		if ronce.motion.airborne:
			ronce._success = success
		if &"pounce_land" in noises:
			break
	assert(noises.count(&"pounce_land") == 1 and radii.pounce_land == 1.0)
	fauna.advance(0.1)
	return red


func test_stalk_and_pounces_release_the_real_mouse() -> void:
	await get_tree().physics_frame
	assert(_pounce(false).state == Mouse.State.FLEE)
	var red := _pounce(true)
	assert(red.state == Mouse.State.CARRIED)
	assert(red.position.is_equal_approx(ronce.carry_anchor().global_position))
	ronce.advance(1.1)
	fauna.advance(0.2)
	assert(red.state == Mouse.State.FLEE)


var ear_height := 0.0
var tip_height := 0.0
var tip_direction := Vector3.ZERO


func _sample_pose() -> void:
	var rig := ronce.visual.rig
	ear_height = rig.get_bone_global_pose(rig.find_bone("Ear.L")).origin.y
	var tip := rig.get_bone_global_pose(rig.find_bone("Tail06"))
	tip_direction = tip.basis.y
	tip_height = (tip.origin + tip_direction * 0.047).y


func test_night_postures_and_hook_on_the_imported_skeleton() -> void:
	Clock.phase = Clock.NIGHT
	Clock.phase_changed.emit(Clock.phase)
	ronce.visual.rig.skeleton_updated.connect(_sample_pose)
	for i in 12:
		await get_tree().physics_frame
	var low := ear_height
	assert(low > 0.15 and low < 0.21 and tip_height < 0.16)
	_sit()
	ronce.advance(0.25)
	for i in 12:
		await get_tree().physics_frame
	assert(ear_height - low > 0.18)
	assert(tip_height > 0.32 and tip_direction.y > 0.9)
	cat._noise(&"meow", 15.0)
	ronce.advance(0.25)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(tip_direction.y < -0.3 and tip_direction.z > 0.6)
	assert(noises.is_empty())


func test_run_step_between_decisions_cancels_the_answer() -> void:
	_sit()
	cat._noise(&"meow", 15.0)
	ronce.advance(0.1)
	cat._noise(&"run", 7.0)
	cat.position.x += 3.5
	ronce.advance(0.5)
	assert(ronce.state == &"flee" and &"meow" not in noises)
	assert(not memories.has(&"ronce_called"))


func test_stalking_away_does_not_start_a_walk_together() -> void:
	_sit()
	cat.is_stalking = true
	cat.position.x += 1.0
	cat.velocity = Vector3.RIGHT * 0.8
	ronce.advance(0.5)
	assert(ronce.state == &"sit" and not memories.has(&"ronce_followed"))


func test_walking_away_starts_follow_even_within_one_metre() -> void:
	_sit()
	_walk_to(ronce.position + Vector3.RIGHT * 0.85)
	assert(ronce.state == &"follow" and memories == [&"ronce_sat", &"ronce_followed"])


func test_seated_duration_replays_for_near_and_distant_miso() -> void:
	var durations: Array[int] = []
	for value: int in [1234, 1237, 1234]:
		_setup(value)
		_sit()
		if durations.is_empty():
			cat.position.x += 12.0
		var elapsed := 0
		while ronce.state == &"sit" and elapsed <= 400:
			ronce.advance(0.1)
			elapsed += 1
		assert(elapsed >= 200 and elapsed <= 400, str(elapsed))
		durations.append(elapsed)
	assert(durations[0] == durations[2] and durations[0] != durations[1])


func test_no_new_greeting_on_catching_up_during_follow() -> void:
	await get_tree().physics_frame
	_sit()
	_walk_to(ronce.position + Vector3.RIGHT * 3.0)
	assert(ronce.state == &"follow")
	cat.position = ronce.position + Vector3.RIGHT * 5.5
	ronce.advance(1.0)
	assert(ronce.state == &"follow" and not ronce._separated)
	ronce.advance(0.6)
	assert(memories == [&"ronce_sat", &"ronce_followed"] and &"meow" not in noises)


func test_hunting_landing_emits_both_noises_in_order() -> void:
	await get_tree().physics_frame
	for success: bool in [false, true]:
		_pounce(success)
		assert(noises.slice(-2) == [&"land", &"pounce_land"], str(noises))
		assert(radii.land == 3.0 and radii.pounce_land == 1.0)


func test_fall_is_measured_from_the_peak_and_only_once() -> void:
	await get_tree().physics_frame
	for height: float in [0.24, 0.26]:
		ronce.position.y += height
		ronce.motion.approach(ronce.position + Vector3.RIGHT, 0.5)
		ronce.advance(0.5)
		assert(ronce.position.y < 0.01)
		assert(noises.count(&"land") == (1 if height > 0.25 else 0))
	assert(radii.land == 3.0 and &"pounce_land" not in noises)


func test_nearby_still_cat_does_not_suspend_release() -> void:
	await get_tree().physics_frame
	var red := _pounce(true)
	cat.position = ronce.position + Vector3.RIGHT * 0.65
	ronce.advance(59 * STEP)
	assert(red.state == Mouse.State.CARRIED)
	ronce.advance(STEP)
	assert(red.state != Mouse.State.CARRIED)
	fauna.advance(0.2)
	assert(red.state == Mouse.State.FLEE)


func test_run_on_the_last_tick_cancels_both_voice_and_memory() -> void:
	_sit()
	# Le dernier pas de la réponse tombe entre deux décisions à 10 Hz.
	ronce.advance(STEP)
	cat._noise(&"meow", 15.0)
	ronce.advance(29 * STEP)
	assert(noises.is_empty() and ronce.visual.greeting.curl > 0.95)
	cat._noise(&"run", 7.0)
	ronce.advance(STEP)
	assert(noises.is_empty() and not memories.has(&"ronce_called"))
	ronce.advance(0.1)
	assert(ronce.state == &"flee" and &"meow" not in noises)


func test_run_seen_on_the_response_tick_also_cancels_the_call() -> void:
	_sit()
	cat._noise(&"meow", 15.0)
	ronce.advance(29 * STEP)
	cat.velocity = Vector3.RIGHT * 6.0
	ronce.advance(STEP)
	assert(ronce.state == &"flee" and &"meow" not in noises and &"ronce_called" not in memories)
