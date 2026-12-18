extends "fixture.gd"

const Ronce := preload("res://ronce/ronce.gd")
const Lucien := preload("res://master/lucien.gd")
const LIFE := {
	"skills": ["stalk"], "home": "barn", "ronce_found_bed": true, "ronce_relation": "ally",
	"brother_relation": "gone", "lucien_woken": true, "lucien_voices": ["ronce"],
	"positions": {"ronce": [1.0, 0.0, -4.0]},
}
const WORLD := {"passages": ["planche"], "passages_dir": {"planche": -1},
	"worn_paths": ["verger"]}


func test_age_changes_once_after_clock_reset_and_preserves_both_scopes() -> void:
	var inheritance := LIFE.merged(WORLD).duplicate(true)
	Legacy.start_morning(inheritance, 1234)
	inheritance.skills.clear()
	inheritance.passages.clear()
	Clock.advance(750.0)
	Clock.time_scale = 60.0
	var changes: Array[StringName] = []
	var observe := func(age: StringName) -> void:
		assert(age == Life.age and Clock.elapsed_seconds == 0.0 and Clock.cycle == 1)
		assert(Clock.time_scale == 1.0 and Clock.phase == Clock.DAY)
		changes.append(age)
	Events.age_changed.connect(observe)
	Legacy.start_age(&"old")
	Legacy.start_age(&"old")
	Events.age_changed.disconnect(observe)
	assert(changes == [&"old"] and Seed.game_seed == 1234)
	var copy := Legacy.snapshot()
	copy.positions.ronce.clear()
	copy.passages_dir.clear()
	assert(Legacy.life == LIFE and Legacy.world == WORLD)
	assert(Legacy.snapshot() == LIFE.merged(WORLD))


func test_new_life_inherits_only_landmarks_of_the_same_farm() -> void:
	Legacy.start_morning(LIFE.merged(WORLD), 1234)
	Legacy.journal.append({"id": &"mouse_caught"})
	Clock.advance(900.0)
	Legacy.start_life(1234, true)
	assert(Life.age == &"nest" and Clock.elapsed_seconds == 0.0)
	assert(Legacy.life.is_empty() and Legacy.journal.is_empty())
	assert(Legacy.world == WORLD and Legacy.data == WORLD)
	assert(Legacy.snapshot().skills.is_empty() and not Legacy.snapshot().lucien_woken)
	Legacy.start_life(1234, false)
	assert(Legacy.world.is_empty() and Legacy.life.is_empty())
	Legacy.start_morning(LIFE.merged(WORLD), 1234)
	Legacy.start_life(4567, true)
	assert(Seed.game_seed == 4567 and Legacy.world.is_empty() and Legacy.life.is_empty())


func test_sleep_then_ellipse_restores_gains_and_paths_without_replaying_facts() -> void:
	Legacy.start_age(&"young")
	_world()
	Legacy.life.home = "barn"
	Legacy.world.worn_paths = ["verger"]
	progress._learn(&"stalk")
	Events.passage_opened.emit(&"planche")
	Events.memory_recorded.emit(&"plank_pushed", {"side": 1})
	Events.memory_recorded.emit(&"lucien_woken", {})
	Events.sleep_requested.emit(cat)
	assert(Legacy.life.positions.size() == 3)
	assert(progress.legacy.home == "barn" and progress.legacy.worn_paths == ["verger"])
	progress.legacy.positions.clear()
	progress.legacy.passages.clear()
	$Soir.free()
	Legacy.start_age(&"adult")
	skills.clear()
	_start()
	await get_tree().process_frame
	assert(skills == [&"stalk"])
	assert(progress.legacy.home == "barn" and progress.legacy.lucien_woken)
	assert(progress.legacy.skills == ["stalk"] and progress.legacy.positions.size() == 3)
	assert(Legacy.world == {"worn_paths": ["verger"], "passages": ["planche"],
		"passages_dir": {"planche": 1}})
	assert(progress.journal.size() == 2 and progress.journal[0].age == &"young")
	Legacy.start_morning(progress.legacy, 1234)
	assert(Legacy.journal.is_empty() and not Legacy.multi_age and Life.age == &"adult")


func test_shared_breach_and_ronces_voice_survive_an_age_but_not_a_new_life() -> void:
	var main := preload("res://game/Main.tscn")
	var game := main.instantiate()
	add_child(game)
	await get_tree().physics_frame
	var ronce := game.get_node("Ronce") as Ronce
	var lucien := game.get_node("Lucien") as Lucien
	cat = game.get_node("Cat")
	progress = game.get_node("Progress")
	var x: int = game.get_node("World").layout.sites.breaches[0]
	var passage := _cross_gap(ronce, x)
	_wake_lucien(ronce, lucien)
	# Miso se manifeste seulement après le sursaut.
	cat.position = lucien.position + Vector3.RIGHT
	cat._noise(&"meow", 15.0)
	Events.sleep_requested.emit(cat)
	assert(Legacy.life.ronce_breach_shared == String(passage) and not Legacy.life.ronce_found_bed)
	assert(Legacy.life.lucien_voices == ["ronce", "miso"] and Legacy.life.lucien_wakes == [["ronce"]])
	game.free()
	Legacy.start_age(&"old")
	game = main.instantiate()
	add_child(game)
	ronce = game.get_node("Ronce")
	lucien = game.get_node("Lucien")
	assert(ronce.shared_breach == passage and ronce.route.preferred.id == passage)
	assert(lucien.voices == ["ronce", "miso"] and lucien.wake_voices == [["ronce"]])
	_check_mistake_after_ellipse(game.get_node("Cat"), lucien)
	game.free()
	Legacy.start_life(1234, true)
	assert(Legacy.life.is_empty())


func _check_mistake_after_ellipse(miso: Cat, lucien: Lucien) -> void:
	var lines: Array[String] = []
	var hear := func(line: String, source: Node, _duration: float) -> void:
		if source == lucien:
			lines.append(line)
	Events.subtitle.connect(hear)
	miso.position = lucien.position + Vector3.RIGHT
	miso._noise(&"meow", 15.0)
	Clock.advance(0.7)
	lucien._physics_process(1.0 / 60.0)
	Events.subtitle.disconnect(hear)
	assert(lines.count("Ah. C'est toi.") == 1)


func test_shared_board_restored_even_when_lowered_after_ronce_arrives() -> void:
	var game := preload("res://game/Main.tscn").instantiate()
	add_child(game)
	await get_tree().physics_frame
	var ronce := game.get_node("Ronce") as Ronce
	cat = game.get_node("Cat")
	progress = game.get_node("Progress")
	game.get_node("World/Planche").lower()
	var passage := _cross_gap(ronce, 2)
	assert(passage == &"planche")
	Events.sleep_requested.emit(cat)
	assert(Legacy.life.ronce_breach_shared == "planche" and Legacy.world.passages == ["planche"])
	game.free()
	Legacy.start_age(&"old")
	var world := preload("res://world/World.tscn").instantiate()
	add_child(world)
	ronce = preload("res://ronce/Ronce.tscn").instantiate()
	add_child(ronce)
	ronce.resume_morning(false, Legacy.life.positions.ronce)
	assert(not ronce.shared_breach)
	world.get_node("Planche").lower()
	assert(ronce.shared_breach == &"planche" and ronce.route.preferred.id == &"planche")
	assert(not ronce._waiting_at_box and not ronce.found_bed)
	Legacy.start_life(1234, true)
	assert(Legacy.life.is_empty() and Legacy.world.passages == ["planche"])


func test_morning_after_a_solo_opening_redirects_a_hunt_to_the_box() -> void:
	Legacy.world.passages = ["planche"]
	var world := preload("res://world/World.tscn").instantiate()
	add_child(world)
	world.get_node("Planche").lower()
	var ronce := preload("res://ronce/Ronce.tscn").instantiate() as Ronce
	add_child(ronce)
	await get_tree().physics_frame
	ronce._visit(0)
	var hunt := Nav.point_position(ronce.circuit[0])
	ronce.resume_morning(false, [hunt.x, hunt.y, hunt.z])
	ronce.advance(90.0)
	assert(ronce.state == &"nap" and ronce.position.distance_to(Nav.point_position(ronce.circuit[2])) < 0.1)


func _cross_gap(ronce: Ronce, x: int) -> StringName:
	ronce.set_physics_process(false)
	ronce.position = Vector3(x, 0, 1)
	cat.position = ronce.position + Vector3.RIGHT * 0.65
	ronce.advance(4.0)
	cat.velocity = Vector3.FORWARD * 2.0
	for tick in 20:
		cat.position.z -= 0.2
		ronce.advance(0.1)
	assert(ronce.shared_breach and not ronce.found_bed)
	assert(progress.legacy.ronce_breach_shared == String(ronce.shared_breach))
	return ronce.shared_breach


func _wake_lucien(ronce: Ronce, lucien: Lucien) -> void:
	ronce.position = lucien.position + Vector3.BACK
	for seconds: float in [0.0, 3.0, 3.0, 4.0]:
		Clock.advance(seconds)
		lucien._physics_process(1.0 / 60.0)
		if lucien.points in [0, 2]:
			ronce._noise(&"meow", 15.0)
	assert(lucien.wake_voices == [["ronce"]])


func test_start_at_an_age_skips_the_nest_and_clears_the_previous_cat() -> void:
	Legacy.data = LIFE.merged(WORLD)
	Legacy.start_life(1234, false, &"adult")
	assert(Life.age == &"adult" and Legacy.multi_age and not Legacy.title_pending)
	assert(Legacy.life.is_empty() and Legacy.world.is_empty())
