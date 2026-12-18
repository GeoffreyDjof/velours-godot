extends Node

const Ages := preload("res://game/ages.gd")
const Hud := preload("res://ui/hud.gd")
const Cat := preload("res://cat/cat.gd")
const Progress := preload("res://progress/progress.gd")
const OUT := "res://build/vie/"

var game: Node
var hud: Hud
var cat: Cat
var ages: Ages
var _capture := false
var _previous_position: Vector3
var _seed := Seed.game_seed
var _age := Life.age
var _data := Legacy.data
var _journal := Legacy.journal
var _multi := Legacy.multi_age
var _title := Legacy.title_pending
var _completed := Legacy.completed
var _path := Legacy.completion_file
var _mode := Input.mouse_mode
var _clock := [Clock.elapsed_seconds, Clock.phase, Clock.cycle, Clock._next_transition, Clock.time_scale, Clock.limit]
var _volume := AudioServer.get_bus_volume_db(0)


func finish() -> void:
	for key: StringName in [&"interact", &"move_forward", &"move_right"]:
		Input.action_release(key)
	if game and get_tree().current_scene == game:
		get_tree().unload_current_scene()
	get_tree().paused = false
	Input.mouse_mode = _mode
	Seed.game_seed = _seed
	Life.age = _age
	Legacy.data = _data
	Legacy.journal = _journal
	Legacy.multi_age = _multi
	Legacy.title_pending = _title
	if Legacy.completion_file != _path and FileAccess.file_exists(Legacy.completion_file):
		DirAccess.remove_absolute(Legacy.completion_file)
	Legacy.completion_file = _path
	Legacy.completed = _completed
	Clock.elapsed_seconds = _clock[0]
	Clock.phase = _clock[1]
	Clock.cycle = _clock[2]
	Clock._next_transition = _clock[3]
	Clock.time_scale = _clock[4]
	Clock.limit = _clock[5]
	AudioServer.set_bus_volume_db(0, _volume)
	Nav.clear()


func run(capture := false) -> void:
	_capture = capture
	process_mode = Node.PROCESS_MODE_ALWAYS
	Seed.game_seed = 1234
	Legacy.completion_file = "user://test-age-%d" % OS.get_process_id()
	Legacy.completed = false
	Legacy.data = {}
	Legacy.title_pending = true
	Life.age = &"adult"
	Clock.reset()
	if capture:
		DirAccess.make_dir_recursive_absolute(OUT)
	var error := get_tree().change_scene_to_file(Progress.MAIN)
	assert(error == OK)
	await _bind()
	await _ticks(10)
	assert(get_tree().paused and hud.menu.visible and hud.get_node("%Resume").disabled)
	await _shot("00-menu")
	if "--menu-only" in OS.get_cmdline_user_args():
		return
	hud.morning.pressed.emit()
	await _bind()
	await _birth()
	await _kitten()
	await _young()
	await _adult()
	await _old()
	await _again()


func _bind() -> void:
	await get_tree().scene_changed
	game = get_tree().current_scene
	cat = game.get_node("Cat")
	hud = game.get_node("Hud")
	ages = game.get_node_or_null("Ages")
	print("Âge · ", Life.age, " · ", cat.position)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _hold(key: StringName, frames: int) -> void:
	Input.action_press(key)
	await _ticks(frames)
	Input.action_release(key)


func _shot(id: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var result := image.save_png(OUT + id + ".png")
	assert(result == OK and image.get_size() == Vector2i(1920, 1080))
	print("Capture · ", id)


func _birth() -> void:
	assert(Life.age == &"nest" and not get_tree().paused)
	var start := cat.position
	Clock.time_scale = 6.0
	Input.action_press(&"move_forward")
	await _ticks(55)
	await _shot("01-nid")
	await _ticks(55)
	Input.action_release(&"move_forward")
	print("Nid · ", start.distance_to(cat.position), " · ", cat.position, " · ", Clock.elapsed_seconds, " · ", ages.nest.player.current_animation)
	assert(absf(start.distance_to(cat.position) - 0.15) < 0.0001)
	assert(ages.nest.player.current_animation == &"knead")
	assert(ages.family.litter.bumped)
	assert(Legacy.journal.any(func(fact: Dictionary) -> bool:
		return fact.age == &"nest" and fact.id == &"brother_bumped"))
	await _ticks(40)
	assert(Clock.elapsed_seconds < 30 and ages.leaving)
	await _card("02-six-semaines", "Six semaines")
	await _bind()


func _card(id: String, text: String) -> void:
	var label: Label = hud.get_node("Black/Card")
	for i in 450:
		if label.text == text and label.modulate.a > 0.98:
			break
		await get_tree().physics_frame
	assert(label.text == text and label.is_visible_in_tree() and label.modulate.a > 0.98)
	await _shot(id)


func _until(seconds: float) -> void:
	Clock.time_scale = 60.0
	for tick in Clock.TOTAL_SECONDS + 1:
		if Clock.elapsed_seconds >= seconds:
			break
		await get_tree().physics_frame
	Clock.time_scale = 1.0
	assert(Clock.elapsed_seconds >= seconds)


func _kitten() -> void:
	assert(Life.age == &"kitten" and cat.model_scene.resource_path.ends_with("Chaton.tscn"))
	await _ticks(12)
	await _shot("03-chaton")
	await _until(5.0)
	await _walk(Nav.point_position(&"entree"))
	await _walk(Nav.point_position(&"seuil"))
	# La mère rentre par la lucarne. Le Chaton prend la porte basse.
	var mother := ages.family.mother
	await _watch(func() -> bool: return mother.state == mother.State.CARRY)
	await _return_to_nest()
	await _watch(func() -> bool: return &"drop" in mother.seen)
	await _walk(Nav.point_position(&"entree"))
	await _walk(Nav.point_position(&"seuil"))
	await _watch_ambush()
	await _return_to_nest()
	await _until(Life.profile().sleep_after_s)
	assert(ages.family.can_sleep_at_nest(cat) and not ages.leaving)
	var saves: Array[StringName] = []
	var saved := func(age: StringName) -> void: saves.append(age)
	Events.age_finished.connect(saved)
	await _hold(&"interact", 95)
	Events.age_finished.disconnect(saved)
	assert(saves == [&"kitten"] and Clock.elapsed_seconds < Clock.CYCLE_SECONDS and cat.is_busy())
	assert(ages.family.finished and ages.leaving and Legacy.life.has("positions"))
	print("Coucher au nid · ", ages.family.mother.seen, " · ", Clock.elapsed_seconds, " s")
	await _card("04-hiver", "Ma mère est morte cet hiver.")
	await _card("05-un-printemps", "Un printemps")
	await _bind()


func _return_to_nest() -> void:
	await _walk(Nav.point_position(&"entree"))
	await _walk(ages.family.places.nest)


func _watch(until: Callable) -> void:
	Clock.time_scale = 60.0
	while Clock.elapsed_seconds < Clock.DAY_SECONDS and not until.call():
		await get_tree().physics_frame
	Clock.time_scale = 1.0


func _watch_ambush() -> void:
	var mother := ages.family.mother
	var ambush := Nav.point_position(ages.family.places.ambush)
	while mother.seen.size() < 2 and Clock.elapsed_seconds < Clock.DAY_SECONDS:
		await _watch(func() -> bool: return mother.global_position.distance_to(ambush) < 6.0)
		# En retrait du repas, hors du champ de vision de la souris.
		await _walk(ambush + Vector3(3.7, 0, -1.25))
		await _watch(func() -> bool:
			return mother.seen.size() >= 2 or mother.global_position.distance_to(ambush) > 6.0)
		await _walk(Nav.point_position(&"seuil"))
	assert(mother.seen.size() >= 2, str(mother.seen))


func _walk(goal: Vector3) -> void:
	var seconds := cat.global_position.distance_to(goal) / Cat.WALK
	Input.action_press(&"move_forward")
	for tick in ceili((seconds + 2.0) * Engine.physics_ticks_per_second):
		var offset := (goal - cat.global_position).slide(Vector3.UP)
		if offset.length() < 0.1:
			break
		cat.camera.rotation.y = atan2(-offset.x, -offset.z)
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	await _ticks(2)
	assert((goal - cat.global_position).slide(Vector3.UP).length() < 0.1,
			"Trajet bloqué en %s vers %s" % [cat.global_position, goal])


func _young() -> void:
	assert(Life.age == &"young")
	await _until(Ages.SECOND_NIGHT)
	assert(Clock.phase == Clock.DUSK)
	await _hold(&"interact", 1)
	assert(not Legacy.life.has("home"))
	_previous_position = cat.global_position
	get_tree().physics_frame.connect(_check_walk)
	var gap: int = game.get_node("World").layout.sites.breaches[0]
	await _walk(Vector3(gap, 0, -1.5))
	await _walk(Vector3(gap, 0, 1.5))
	assert(Clock.phase == Clock.NIGHT and cat.position.z > 0.5)
	var shelter: Marker3D = get_tree().get_first_node_in_group(&"home_shelter")
	await _walk(Nav.point_position(&"remise"))
	await _walk(shelter.global_position + Vector3.FORWARD * 0.4)
	get_tree().physics_frame.disconnect(_check_walk)
	cat.camera.rotation.y = PI + 0.4
	await _ticks(25)
	if _capture:
		# Laisser défiler les légendes encore en attente après l'accélération.
		for tick in 600:
			if hud.subtitles.active.is_empty():
				break
			await get_tree().physics_frame
	game.get_node("HUD/Help").hide()
	assert(ages._nearby_home() == shelter)
	assert(hud.get_node("AtPaws").text == Hud.HOME)
	await _shot("06-foyer")
	await _hold(&"interact", 95)
	assert(Legacy.life.home == "home_shelter")
	await _card("07-trois-ans", "Trois ans")
	await _bind()


func _check_walk() -> void:
	# La pente modifie la foulée. Comparer au déplacement physique réel du chat.
	var stride := (cat.global_position - _previous_position).slide(Vector3.UP)
	_previous_position = cat.global_position
	assert(stride.is_equal_approx(cat.get_position_delta().slide(Vector3.UP)), str(stride))


func _adult() -> void:
	assert(Life.age == &"adult" and Legacy.life.home == "home_shelter")
	await _ticks(12)
	await _shot("08-adulte")
	var board := game.get_node("World/Planche") as Node3D
	cat.position = board.global_position + Vector3(0, 0.025, 0.9)
	await _ticks(6)
	await _hold(&"interact", 2)
	await _ticks(45)
	assert(ages.progress.legacy.passages == ["planche"])
	ages.progress._learn(&"stalk")
	await _walk(board.global_position + Vector3.BACK * 4.0)
	cat.camera.rotation.y = 0.2
	await _until(Life.profile().sleep_after_s)
	await _ticks(8)
	assert(hud.get_node("AtPaws").is_visible_in_tree())
	await _shot("08b-dormir")
	await _hold(&"interact", 96)
	assert(Legacy.life.skills.has("stalk"))
	await _card("09-treize-ans", "Treize ans")
	await _bind()


func _old() -> void:
	assert(Life.age == &"old")
	var home := get_tree().get_first_node_in_group(&"home_shelter") as Marker3D
	assert(cat.global_position.distance_to(home.global_position) < 0.1)
	await _ticks(10)
	var last := ages.last
	assert(cat._skills.has(&"stalk"))
	await _hold(&"interact", 3)
	await _ticks(2)
	await _hold(&"interact", 3)
	assert(last.resting and not last.confirmed and not hud.get_node("AtPaws").visible)
	await _hold(&"move_forward", 5)
	assert(not last.resting)
	await _until(1090)
	cat.position = Vector3(-22, 0.04, -6.75)
	cat.rotation.y = PI / 2
	cat.camera.rotation.y = 0.2
	game.get_node("HUD/Help").hide()
	await _ticks(130)
	await _hold(&"interact", 100)
	assert(last.resting and not last.confirmed and not last.released)
	assert(hud.get_node("AtPaws").text == Hud.FINAL)
	await _shot("10-dernier-sommeil")
	await _ticks(3)
	assert(last.released)
	await _hold(&"interact", 2)
	assert(last.confirmed and get_tree().paused)
	await _ticks(346)
	assert(not last.flashback)
	await _shot("11-pattes")
	await _ticks(16)
	assert(last.flashback and last.elapsed >= 6.0 and last.elapsed < 8.0)
	var bumped := Legacy.journal.any(func(fact: Dictionary) -> bool:
		return fact.age == &"nest" and fact.id == &"brother_bumped")
	assert(game.get_node("Soundscape").grunt.playing == bumped)
	await _ticks(21)
	await _shot("12-raccord")
	await _ticks(104)
	assert(last.elapsed >= 8.0 and hud.get_node("Black").visible)
	assert(Legacy.completed and FileAccess.file_exists(Legacy.completion_file))


func _again() -> void:
	var album := ages.progress.ending
	assert(album.memories.size() == 5)
	for i in Life.AGES.size():
		for tick in 310:
			if album.index == i and hud.memory.modulate.a >= 0.95:
				break
			await get_tree().physics_frame
		assert(album.memories[i].age == Life.AGES[i] and album.index == i)
		assert(hud.get_node("%Phrase").text == album.memories[i].text)
		await _shot("13-souvenir-%s" % Life.AGES[i])
	for tick in 270:
		if hud.menu.visible:
			break
		await get_tree().physics_frame
	assert(hud.menu.visible and hud.morning.text == "Une autre vie")
	await _ticks(5)
	await _shot("14-autre-vie")
	var paths: Dictionary = Legacy.world.worn_paths.duplicate()
	assert(not paths.is_empty())
	hud.morning.pressed.emit()
	await _bind()
	assert(Life.age == &"nest" and Seed.game_seed == 1234)
	assert(Legacy.life.is_empty() and Legacy.journal.is_empty() and cat._skills.is_empty())
	assert(Legacy.world.worn_paths == paths and Legacy.world.passages == ["planche"])
	assert(game.get_node("World/Planche").is_open())
	assert(game.get_node("World/Prairie")._wind.get_shader_parameter("flattened"))
	print("Nouvelle vie · ", paths.size(), " traces · planche ouverte · acquis remis à zéro")
