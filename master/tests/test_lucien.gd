extends Node

const World := preload("res://world/world.gd")
const Cat := preload("res://cat/cat.gd")
const Lucien := preload("res://master/lucien.gd")
const Fauna := preload("res://fauna/fauna.gd")
const Mouse := preload("res://fauna/mouse.gd")


class Visitor extends Node3D:
	func refuge_under_bed(pos: Vector3) -> void:
		global_position = pos


var world: World
var cat: Cat
var lucien: Lucien
var bed: Vector3
var states: Array[StringName] = []
var lines: Array[String] = []
var memories: Array[StringName] = []
var _seed := Seed.game_seed
var _time := Clock.elapsed_seconds
var _phase := Clock.phase
var _cycle := Clock.cycle
var _scale := Clock.time_scale
var _next := Clock._next_transition
var _running := Clock.is_physics_processing()


func _ready() -> void:
	Clock.set_physics_process(false)
	Clock.time_scale = 1.0
	Events.lucien_changed.connect(func(id: StringName) -> void: states.append(id))
	Events.subtitle.connect(_subtitle)
	Events.memory_recorded.connect(_memory)
	_build(1234)


func _build(game_seed: int) -> void:
	Seed.game_seed = game_seed
	Clock.elapsed_seconds = 0.0
	Clock.phase = Clock.DAY
	Clock.cycle = 1
	Clock._next_transition = Clock.DAY_SECONDS
	world = preload("res://world/World.tscn").instantiate()
	add_child(world)
	var marker: Marker3D = get_tree().get_first_node_in_group(&"cat_bed")
	bed = marker.global_position
	_spawn_cat(Vector3(0.06, 0.01, 0.31))
	lucien = preload("res://master/Lucien.tscn").instantiate()
	add_child(lucien)


func _spawn_cat(offset: Vector3) -> void:
	cat = preload("res://cat/Cat.tscn").instantiate()
	cat.position = bed + offset
	add_child(cat)


func _exit_tree() -> void:
	for action: StringName in [&"jump", &"interact", &"meow"]:
		Input.action_release(action)
	Seed.game_seed = _seed
	Clock.elapsed_seconds = _time
	Clock.phase = _phase
	Clock.cycle = _cycle
	Clock.time_scale = _scale
	Clock._next_transition = _next
	Clock.set_physics_process(_running)
	Nav.clear()


func _subtitle(line: String, source: Node, duration: float) -> void:
	if source == lucien:
		assert(duration > 0.0)
		lines.append(line)


func _memory(id: StringName, data: Dictionary) -> void:
	if String(id).begins_with("lucien_"):
		assert(data.position == lucien.global_position and data.cycle == Clock.cycle)
		memories.append(id)


func _ticks(count: int = 2) -> void:
	for i in count:
		await get_tree().physics_frame


func _after(seconds: float) -> void:
	Clock.advance(seconds)
	await _ticks()


func _press(action: StringName, frames: int = 1) -> void:
	Input.action_press(action)
	await _ticks(frames)
	Input.action_release(action)
	await _ticks()


func _noise(kind: StringName, source: Node3D = cat) -> void:
	Events.noise_emitted.emit(source.global_position, 15.0 if kind == &"meow" else 3.0, kind, source)


func _reach_pet_stage() -> void:
	_noise(&"meow")
	await _after(3.0)
	assert(lucien.points == 2)
	await _after(3.0)
	_noise(&"land")


func _wake() -> void:
	await _reach_pet_stage()
	await _after(4.0)
	_noise(&"land")


func _visitor(group: StringName, offset: Vector3) -> Visitor:
	var animal := Visitor.new()
	add_child(animal)
	animal.add_to_group(group)
	animal.global_position = bed + offset
	return animal


func test_baker_at_arrival_and_each_stage() -> void:
	await _ticks()
	var baker := lucien.baker
	assert(lucien.is_in_group(&"lucien") and lucien.global_position == bed)
	assert(states == [&"asleep"] and baker.player.current_animation == &"Sleep")
	assert(baker.head.mesh == baker.eyes_closed and baker.shoes.is_visible_in_tree())
	var pants: MeshInstance3D = baker.rig.get_node("Farmer_Pants")
	assert(pants.get_active_material(0).albedo_color.is_equal_approx(Color("426782")))
	_noise(&"land")
	_noise(&"pounce_land")
	await _after(0.22)
	assert(lucien.points == 1 and baker.pose.stir > 0.9)
	_noise(&"pounce_land")
	await _after(2.78)
	assert(lucien.points == 2 and baker.head.mesh == baker.one_eye)
	await _after(3.0)
	_noise(&"land")
	await _ticks(20)
	assert(lucien.points == 3 and baker.target == cat and baker.pose.reach == 1.0)
	assert(memories == [&"lucien_petted"])
	var slipper := baker.shoes.slipper
	var start := slipper.global_position
	await _after(4.0)
	_noise(&"land")
	assert(not slipper.freeze and slipper.linear_velocity.y > 0.0)
	await _ticks(18)
	assert(lucien.points == 4 and slipper.global_position.y > start.y + 0.1)
	assert(baker.pose.seated == 1.0 and memories.back() == &"lucien_woken")
	assert(states == [&"asleep", &"stirring", &"eye_open", &"petting", &"startled"])
	await _ticks(102)
	assert(slipper.sleeping and slipper.global_position.y > 0.0)
	assert(slipper.global_position.distance_to(bed) < 3.0)


func test_eight_seconds_since_last_noise_then_one_point_per_second() -> void:
	await _ticks()
	await _reach_pet_stage()
	await _ticks(20)
	await _after(4.0)
	_noise(&"land")
	await _after(7.5)
	_noise(&"land")
	await _after(7.99)
	assert(lucien.points == 4)
	await _after(0.01)
	await _ticks(20)
	assert(lucien.points == 3 and lucien.baker.target == cat)
	assert(memories.count(&"lucien_petted") == 1)
	_noise(&"meow")
	assert(lucien.points == 4 and memories.count(&"lucien_woken") == 1)
	for step in 4:
		await _after(8.0 if step == 0 else 1.0)
		assert(lucien.points == 3 - step)
	assert(lucien.state == &"asleep" and lucien.baker.shoes.slipper.freeze)
	assert(memories == [&"lucien_petted", &"lucien_woken"])


func test_returning_to_the_hand_and_waking_again_only_record_once_per_nap() -> void:
	cat.set_physics_process(false)
	for nap in [1, 2]:
		await _wake()
		await _after(8.0)
		await _ticks(20)
		assert(lucien.baker.target == cat)
		cat.position += Vector3.RIGHT * 2.0
		await _ticks(20)
		assert(not lucien.baker.target)
		cat.position = bed + Vector3(0.06, 0.01, 0.31)
		await _ticks(20)
		assert(lucien.baker.target == cat and lucien.baker.pose.reach == 1.0)
		_noise(&"meow")
		assert(lucien.points == 4)
		assert(memories.count(&"lucien_woken") == nap)
		assert(memories.count(&"lucien_petted") == nap)
		if nap == 1:
			await _after(world.lucien_nap_minute * 60 - Clock.elapsed_seconds)
	assert(lines.count("Encore toi…") == 1)


func test_meow_one_second_after_landing_reaches_petting_at_six_seconds() -> void:
	_noise(&"land")
	await _after(1.0)
	_noise(&"meow")
	await _after(1.99)
	assert(lucien.points == 1)
	await _after(0.01)
	assert(lucien.points == 2 and lucien.state == &"eye_open")
	await _after(2.99)
	assert(lucien.points == 2)
	await _after(0.01)
	assert(lucien.points == 3 and lucien.state == &"petting", str(lucien.points))
	assert(lucien.baker.target == cat)


func test_meow_spam_at_one_metre_cannot_skip_stages_or_wake_before_ten_seconds() -> void:
	cat.set_physics_process(false)
	cat.position = bed + Vector3.RIGHT
	var rises: Array[int] = []
	for tick in 201:
		_noise(&"meow")
		while lucien.points > rises.size():
			rises.append(tick)
		if lucien.points == 4:
			break
		await _after(0.1)
	print("Lucien · paliers en dixièmes de seconde à 1 m · ", rises)
	assert(rises.size() == 4 and rises.back() >= 100, str(rises))
	for i in range(1, 4):
		assert(rises[i] - rises[i - 1] >= 30, str(rises))
	await _after(3.0)
	assert(lucien.points == 4)
	await _after(5.0)
	assert(lucien.points == 3)


func test_quiet_cancels_the_pending_startle() -> void:
	_noise(&"meow")
	_noise(&"meow")
	await _after(3.0)
	await _after(3.0)
	assert(lucien.points == 3)
	await _after(2.0)
	assert(lucien.points == 2)
	await _after(2.0)
	assert(lucien.state == &"asleep" and not memories.has(&"lucien_woken"))


func test_slipper_launch_follows_lucien_and_stops_near_bed_after_two_seconds() -> void:
	lucien.rotation.y = PI / 2.0
	await _ticks()
	await _wake()
	var slipper := lucien.baker.shoes.slipper
	var launch := lucien.global_basis.inverse() * slipper.linear_velocity
	await _ticks(120)
	assert(slipper.global_position.y > 0.0 and slipper.global_position.distance_to(bed) < 3.0)
	assert(slipper.sleeping)
	assert(launch.y > 0.0 and launch.z > absf(launch.x) and slipper.collision_mask == 1)


func test_ronce_can_wake_him_and_he_notices_both_cats() -> void:
	await _ticks()
	var ronce := _visitor(&"ronce", Vector3.LEFT)
	_noise(&"meow", ronce)
	assert(lucien.points == 1)
	await _after(2.5)
	_noise(&"meow", ronce)
	await _after(0.5)
	assert(lucien.points == 2)
	await _after(3.0)
	assert(lucien.points == 3)
	await _after(4.0)
	assert(lucien.state == &"startled" and "Encore toi…" not in lines)
	assert(lucien.voices == ["ronce"])
	_noise(&"meow", ronce)
	await _after(2.3)
	assert(lines == ["Tu lui as montré le chemin ?"])
	assert(memories == [&"lucien_woken"])


func test_pair_line_waits_for_the_reply_and_both_cats_in_range() -> void:
	var ronce := _visitor(&"ronce", Vector3.LEFT)
	await _wake_by_voice(cat)
	assert(lines == ["Encore toi…"])
	_noise(&"meow") # Le dernier bruit doit dater de moins de huit secondes.
	ronce.position = bed + Vector3.LEFT * 4.0
	await _after(2.3)
	assert("Tu lui as montré le chemin ?" not in lines)
	ronce.position += Vector3.RIGHT * 0.1
	await _ticks()
	assert(lines == ["Encore toi…", "Tu lui as montré le chemin ?"])


func _wake_by_voice(source: Node3D) -> void:
	_noise(&"meow", source)
	await _after(3.0)
	_noise(&"meow", source)
	await _after(3.0)
	await _after(4.0)
	assert(lucien.state == &"startled")


func test_ronce_gets_the_tap_then_miso_gets_the_correction() -> void:
	cat.set_physics_process(false)
	cat.position = bed + Vector3.RIGHT * 6.0
	var ronce := _visitor(&"ronce", Vector3.BACK)
	await _wake_by_voice(ronce)
	assert(lucien.wake_voices == [["ronce"]] and "Encore toi…" not in lines)
	await _after(11.0)
	_noise(&"meow", ronce)
	await _ticks(20)
	var pose := lucien.baker.pose
	assert(pose.reach == 1.0 and not lucien.baker.target)
	var low := pose.hand.y
	await _after(0.21)
	assert(pose.hand.y > low + 0.1)
	await _after(11.0)
	ronce.position = bed + Vector3.RIGHT * 6.0
	cat.position = bed + Vector3.BACK
	_noise(&"meow")
	await _ticks(20)
	assert(pose.reach == 1.0 and "Ah. C'est toi." not in lines)
	await _after(0.7)
	assert(lines == ["Ah. C'est toi."])
	await _after(2.3)
	_noise(&"meow")
	await _after(3.0)
	await _after(4.0)
	assert(lucien.wake_voices == [["ronce"], ["miso"]])
	assert(lucien.voices == ["ronce", "miso"] and lines == ["Ah. C'est toi."])


func test_miso_alone_and_both_voices_on_the_second_morning() -> void:
	await _wake_by_voice(cat)
	assert(lucien.wake_voices == [["miso"]] and lines == ["Encore toi…"])
	await _after(world.lucien_nap_minute * 60 - Clock.elapsed_seconds)
	var ronce := _visitor(&"ronce", Vector3.BACK)
	_noise(&"meow", ronce)
	await _wake_by_voice(cat)
	assert(lucien.wake_voices == [["miso"], ["ronce", "miso"]])
	assert(lucien.voices == ["miso", "ronce"] and "Ah. C'est toi." not in lines)


func test_silent_wake_knows_miso_but_not_ronce_calling_afterwards() -> void:
	var ronce := _visitor(&"ronce", Vector3.BACK)
	_noise(&"meow", ronce)
	await _after(12.0)
	assert(lucien.state == &"asleep")
	for seconds: float in [0.0, 3.0, 3.0, 4.0]:
		await _after(seconds)
		_noise(&"land")
	assert(lucien.state == &"startled" and lucien.wake_voices == [[]])
	assert(lucien.voices == ["miso"] and "Encore toi…" not in lines)
	_noise(&"meow", ronce)
	assert(lucien.wake_voices == [[]])
	await _after(11.0)
	_noise(&"meow", ronce)
	await _ticks(20)
	assert(lucien.baker.pose.reach == 0.0)
	await _after(11.0)
	_noise(&"meow")
	await _ticks(20)
	assert(lucien.baker.pose.reach == 1.0)
	await _after(0.7)
	assert("Ah. C'est toi." not in lines)


func test_a_late_ronce_cannot_earn_the_tap() -> void:
	await _wake_by_voice(cat)
	var ronce := _visitor(&"ronce", Vector3.BACK)
	_noise(&"meow", ronce)
	await _after(11.0)
	_noise(&"meow", ronce)
	await _ticks(20)
	assert(lucien.baker.pose.reach == 0.0 and lucien.wake_voices == [["miso"]])


func test_misos_late_call_waits_for_an_actual_invitation_before_correction() -> void:
	var ronce := _visitor(&"ronce", Vector3.BACK)
	await _wake_by_voice(ronce)
	_noise(&"meow")
	await _after(0.7)
	assert("Ah. C'est toi." not in lines)
	await _after(11.0)
	_noise(&"meow")
	await _ticks(20)
	assert(lucien.baker.pose.reach == 1.0)
	await _after(0.7)
	assert(lines.count("Ah. C'est toi.") == 1 and lucien.wake_voices == [["ronce"]])


func test_silent_miso_on_the_mattress_is_recognized_even_without_a_landing() -> void:
	for seconds: float in [0.0, 3.0, 3.0, 4.0]:
		await _after(seconds)
		_noise(&"run", _visitor(&"mouse", Vector3.BACK))
	assert(lucien.state == &"startled" and lucien.wake_voices == [[]])
	await _after(11.0)
	_noise(&"meow")
	await _ticks(20)
	assert(lucien.baker.pose.reach == 1.0)


func test_only_a_familiar_meow_invites_a_jump() -> void:
	await _ticks()
	cat.set_physics_process(false)
	cat.position = bed + Vector3(0, -0.54, 1.6)
	_noise(&"meow")
	await _ticks(18)
	assert(lucien.baker.pose.reach == 0.0)
	await _after(3.0)
	await _after(3.0)
	_noise(&"meow")
	await _after(4.0)
	assert(lucien.state == &"startled")
	await _after(11.0)
	_noise(&"meow", _visitor(&"ronce", Vector3.BACK))
	await _ticks(18)
	assert(lucien.baker.pose.reach == 0.0)
	await _after(10.0)
	_noise(&"meow")
	await _ticks(18)
	var pose := lucien.baker.pose
	assert(lucien.state == &"stirring" and pose.reach == 1.0)
	var first := pose.hand.y
	await _after(0.21)
	assert(pose.hand.y > first + 0.1 and not lucien.baker.target)
	await _after(1.3)
	await _ticks(18)
	assert(pose.reach == 0.0 and not memories.has(&"lucien_petted"))
	await _after(1.49)
	assert(lucien.state == &"eye_open")


func test_familiar_meow_also_taps_from_stage_one() -> void:
	await _wake()
	await _after(11.0)
	cat.position = bed + Vector3(0, -0.54, 1.6)
	_noise(&"land")
	await _after(3.0)
	assert(lucien.points == 1)
	_noise(&"meow")
	await _ticks(20)
	assert(lucien.baker.pose.reach == 1.0 and not lucien.baker.target)
	var first := lucien.baker.pose.hand.y
	await _after(0.21)
	assert(lucien.baker.pose.hand.y > first + 0.1)


func test_pet_only_the_closest_cat_in_reach() -> void:
	await _ticks()
	cat.set_physics_process(false)
	cat.position = bed + Vector3.RIGHT * 1.8
	var ronce := _visitor(&"ronce", Vector3.LEFT * 2.0)
	await _reach_pet_stage()
	assert(lucien.points == 3 and not lucien.baker.target and memories.is_empty())
	cat.position = bed + Vector3(0, 0, 0.3)
	ronce.position = bed + Vector3(0.36, 0, -0.3)
	await _ticks(20)
	assert(lucien.baker.target == ronce and not lucien.baker.pose.left)
	assert(memories == [&"lucien_petted"])
	ronce.position = bed + Vector3.LEFT * 1.2
	await _ticks(20)
	assert(lucien.baker.target == cat and lucien.baker.pose.left)
	assert(memories == [&"lucien_petted"])
	await _after(Clock.DAY_SECONDS - Clock.elapsed_seconds)
	_noise(&"meow")
	assert(lucien.state == &"window")


func test_leaving_before_contact_does_not_create_a_memory() -> void:
	await _ticks()
	await _reach_pet_stage()
	assert(lucien.state == &"petting")
	cat.position += Vector3.RIGHT * 3.2
	await _ticks(20)
	assert(lucien.state == &"eye_open" and memories.is_empty())


func test_only_nearby_relevant_noise_counts() -> void:
	await _ticks()
	_noise(&"run")
	_noise(&"stalk_step")
	_noise(&"wood")
	_noise(&"meow", _visitor(&"ronce", Vector3.BACK * 3.0))
	_noise(&"land", _visitor(&"ronce", Vector3.LEFT * 3.01))
	assert(lucien.points == 0)
	_noise(&"run", _visitor(&"mouse", Vector3.LEFT * 2.99))
	assert(lucien.points == 1)


func test_landings_count_once_in_either_order_within_a_tenth_of_a_second() -> void:
	var scores: Array[int] = []
	for pair in [[&"land", &"pounce_land"], [&"pounce_land", &"land"],
			[&"land", &"land"], [&"pounce_land", &"pounce_land"]]:
		_noise(pair[0])
		await _after(0.09)
		_noise(pair[1])
		await _after(3.0)
		scores.append(lucien.points)
		await _after(10.0)
	assert(scores == [1, 1, 1, 1], str(scores))


func test_distinct_landings_count_for_other_sources_and_after_a_tenth() -> void:
	_noise(&"land")
	_noise(&"pounce_land", _visitor(&"ronce", Vector3.LEFT))
	await _after(3.0)
	assert(lucien.points == 2)
	await _after(10.0)
	_noise(&"land")
	await _after(0.1)
	_noise(&"pounce_land")
	await _after(3.0)
	assert(lucien.points == 2)


func test_one_point_for_a_fleeing_mouse_even_if_it_also_runs() -> void:
	await _ticks()
	var mouse: Mouse = preload("res://fauna/Mouse.tscn").instantiate()
	add_child(mouse)
	mouse.state = Mouse.State.FLEE
	mouse.position = bed + Vector3.RIGHT * 3.1
	await _ticks()
	assert(lucien.points == 0)
	mouse.position -= Vector3.RIGHT
	_noise(&"run", mouse)
	await _ticks(8)
	assert(lucien.points == 1)
	mouse.state = Mouse.State.LISTEN
	await _after(3.0)
	assert(lucien.points == 1)
	mouse.state = Mouse.State.FLEE
	await _ticks(5)
	assert(lucien.points == 2)


func test_release_near_edge_and_reject_butterfly_or_distant_mouse() -> void:
	await _ticks()
	var mouse := _visitor(&"mouse", Vector3.ZERO)
	Events.prey_released.emit(_visitor(&"butterfly", Vector3.ZERO), bed)
	Events.prey_released.emit(mouse, bed + Vector3.LEFT * 1.65)
	assert(lucien.points == 0)
	Events.prey_released.emit(mouse, bed + Vector3.LEFT * 1.60)
	await _ticks()
	assert(mouse.position.y < 0.01 and absf(mouse.position.x - bed.x) < 1.0)
	assert(lucien.points == 1 and lucien.baker.pose.tuck == 1.0)
	await _after(1.6)
	assert(lucien.baker.pose.tuck == 0.0)
	await _after(1.4)
	assert(lucien.points == 2)


func test_mouse_released_on_ground_thirty_cm_from_edge_with_separate_height_limit() -> void:
	var mouse := _visitor(&"mouse", Vector3(0, -0.54, 0.705))
	Events.prey_released.emit(mouse, bed + Vector3.UP * 1.01)
	Events.prey_released.emit(mouse, bed + Vector3.DOWN * 1.01)
	assert(lucien.points == 0)
	Events.prey_released.emit(mouse, mouse.global_position)
	await _ticks()
	assert(mouse.global_position.distance_to(bed + Vector3(0, -0.54, -0.12)) < 0.01)
	assert(lucien.baker.pose.tuck == 1.0)
	await _after(3.0)
	assert(lucien.points == 2)


func test_miso_releases_a_real_mouse_on_the_mattress() -> void:
	var fauna: Fauna = preload("res://fauna/Fauna.tscn").instantiate()
	add_child(fauna)
	await _ticks()
	var mouse := fauna.mice[0]
	mouse.on_caught(cat)
	cat.carried = mouse
	await _press(&"interact")
	assert(not cat.carried and mouse.global_position.y > 0.1)
	assert((mouse.global_position - bed).slide(Vector3.UP).length() < 0.8)
	var height := mouse.global_position.y
	await _ticks(9)
	assert(mouse.global_position.y > 0.0 and mouse.global_position.y < height)
	await _ticks(30)
	assert(mouse.global_position.y < 0.01 and not mouse._under_bed)
	assert(lucien.points == 1 and lucien.baker.pose.tuck == 1.0)
	assert(mouse.state == Mouse.State.HIDE, str(mouse.state))
	await _after(3.0)
	assert(lucien.points == 2)


func test_second_nap_uses_world_seed_and_only_that_morning() -> void:
	var mornings: Array[int] = []
	for game_seed in [1234, 42]:
		if game_seed != 1234:
			lucien.free()
			cat.free()
			world.free()
			_build(game_seed)
		await _ticks()
		var start := world.lucien_nap_minute * 60
		mornings.append(floori(float(start) / Clock.CYCLE_SECONDS))
		await _after(Clock.DAY_SECONDS)
		assert(lucien.state == &"away" and not lucien.baker.shoes.is_visible_in_tree())
		_noise(&"meow")
		assert(lucien.points == 0)
		await _after(start - Clock.elapsed_seconds - 0.1)
		assert(not lucien.visible)
		await _after(0.1)
		assert(lucien.visible and lucien.state == &"asleep" and Clock.phase == Clock.DAY)
		await _after(Clock.DAY_SECONDS)
		assert(not lucien.visible)
	assert(1 in mornings and 2 in mornings, str(mornings))


func test_window_from_miso_only_after_petting_until_dusk_ends() -> void:
	await _ticks()
	var pane: MeshInstance3D = world.get_node("Ferme/Fenetre")
	var glow: OmniLight3D = world.get_node("Ferme/Lueur")
	var glass: StandardMaterial3D = pane.material_override
	var night_energy := glow.light_energy
	await _reach_pet_stage()
	await _ticks(20)
	await _after(Clock.DAY_SECONDS - Clock.elapsed_seconds)
	_noise(&"meow", _visitor(&"ronce", Vector3.LEFT * 2.0))
	Events.noise_emitted.emit(pane.global_position + Vector3.RIGHT * 15, 15.0, &"meow", cat)
	assert(not glow.visible and lucien.state == &"away")
	Events.noise_emitted.emit(pane.global_position + Vector3.RIGHT * 14.99, 15.0, &"meow", cat)
	assert(glow.visible and glass.emission_enabled and lucien.state == &"window")
	assert(memories == [&"lucien_petted", &"lucien_window"] and lines == ["Par ici, Miso."])
	var start := glow.light_energy
	await _after(0.55)
	assert(glow.light_energy > start)
	await _after(1.7)
	assert(not glow.visible and not glass.emission_enabled and lucien.state == &"away")
	await _after(Clock.DUSK_SECONDS - 2.5)
	_noise(&"meow")
	assert(glow.visible and lucien.state == &"window")
	assert(memories.count(&"lucien_window") == 1 and lines == ["Par ici, Miso."])
	await _after(0.3)
	assert(glow.visible and glass.emission_enabled and glow.light_energy == night_energy)
	assert(lucien.state == &"away")
	await _after(Clock.CYCLE_SECONDS - 1.0)
	_noise(&"meow")
	assert(Clock.phase == Clock.DUSK and lucien.state == &"away")
	await _after(world.lucien_nap_minute * 60 - Clock.elapsed_seconds)
	await _reach_pet_stage()
	await _ticks(20)
	var dusk := (Clock.cycle - 1) * Clock.CYCLE_SECONDS + Clock.DAY_SECONDS
	await _after(dusk - Clock.elapsed_seconds)
	_noise(&"meow")
	assert(lucien.state == &"window" and memories.count(&"lucien_window") == 2)
	assert(lines.count("Par ici, Miso.") == 2)


func test_petting_ronce_alone_does_not_unlock_the_window() -> void:
	cat.set_physics_process(false)
	cat.position = bed + Vector3.RIGHT * 1.8
	var ronce := _visitor(&"ronce", Vector3(0.36, 0, -0.3))
	await _reach_pet_stage()
	await _ticks(20)
	assert(lucien.baker.target == ronce and memories == [&"lucien_petted"])
	await _after(Clock.DAY_SECONDS - Clock.elapsed_seconds)
	_noise(&"meow")
	assert(lucien.state == &"away" and lines.is_empty() and not memories.has(&"lucien_window"))


class WindowWarnings extends Logger:
	var subject: Lucien
	var listening := false
	var message := ""

	func _log_error(_function: String, _file: String, _line: int, code: String,
			rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			message += code + rationale
			listening = Events.noise_emitted.is_connected(subject._hear) and \
					Events.prey_released.is_connected(subject._release) and \
					Clock.phase_changed.is_connected(subject._schedule.unbind(1))


func test_missing_window_nodes_warn_after_connecting_and_leave_lucien_playable() -> void:
	for path: String in ["Ferme/Fenetre", "Ferme/Lueur"]:
		lucien.free()
		var part := world.get_node(path)
		part.name = "Absent"
		lucien = preload("res://master/Lucien.tscn").instantiate()
		var warnings := WindowWarnings.new()
		warnings.subject = lucien
		OS.add_logger(warnings)
		add_child(lucien)
		OS.remove_logger(warnings)
		part.name = path.get_file()
		assert(path in warnings.message and warnings.listening)
		_noise(&"land")
		assert(lucien.state == &"stirring")
		assert(not lucien._window.respond(bed))


func test_window_stays_dark_without_a_caress() -> void:
	await _ticks()
	await _after(Clock.DAY_SECONDS)
	_noise(&"meow")
	assert(lucien.state == &"away" and memories.is_empty() and lines.is_empty())


func test_played_wake_in_ten_to_twenty_seconds() -> void:
	# En temps normal, sans signaux simulés : appel au pied du lit, saut, second appel.
	cat.free()
	_spawn_cat(Vector3(0.08, -0.53, 1.88))
	Clock.set_physics_process(true)
	await _ticks(5)
	assert(lucien.points == 0)
	var start := Clock.elapsed_seconds
	await _press(&"meow")
	assert(lucien.state == &"stirring")
	await _ticks(265)
	assert(lucien.state == &"eye_open")
	# Le bord du lit est à 1,475 m. Dépasser le palier du bond court de 1,20 m.
	await _press(&"jump", 24)
	await _ticks(90)
	assert(cat.is_on_floor() and absf(cat.position.y - bed.y) < 0.01, str(cat.position))
	assert(lucien.state == &"petting", str(lucien.points))
	await _ticks(288)
	assert(lucien.state == &"petting")
	await _press(&"meow")
	var seconds := Clock.elapsed_seconds - start
	print("Lucien · réveil joué en %.2f s" % seconds)
	assert(lucien.state == &"startled" and seconds >= 10.0 and seconds <= 20.0)
