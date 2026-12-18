extends Node

const Progress := preload("res://progress/progress.gd")
const Memories := preload("res://progress/memories.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Cat := preload("res://cat/cat.gd")
const Hud := preload("res://ui/hud.gd")
const SCENE := preload("res://progress/Progress.tscn")
const SOIR := preload("res://progress/tests/Soir.tscn")

var progress: Progress
var cat: Cat
var hud: Hud
var skills: Array[StringName] = []
var _seed := Seed.game_seed
var _legacy := Legacy.data
var _age := Life.age
var _journal := Legacy.journal
var _multi_age := Legacy.multi_age
var _clock := [Clock.elapsed_seconds, Clock.phase, Clock.cycle, Clock._next_transition, Clock.time_scale]
var _mode := Input.mouse_mode
var _master := AudioServer.get_bus_volume_db(0)


func _ready() -> void:
	Seed.game_seed = 1234
	Legacy.data = {}
	Clock.elapsed_seconds = 0.0
	Clock.phase = Clock.DAY
	Clock.cycle = 1
	Clock._next_transition = Clock.DAY_SECONDS
	Clock.time_scale = 1.0
	Events.skill_learned.connect(func(id: StringName) -> void: skills.append(id))


func _exit_tree() -> void:
	Seed.game_seed = _seed
	Legacy.data = _legacy
	Legacy.journal = _journal
	Legacy.multi_age = _multi_age
	Life.age = _age
	Clock.elapsed_seconds = _clock[0]
	Clock.phase = _clock[1]
	Clock.cycle = _clock[2]
	Clock._next_transition = _clock[3]
	Clock.time_scale = _clock[4]
	Input.mouse_mode = _mode
	AudioServer.set_bus_volume_db(0, _master)
	Nav.clear()


func _start() -> void:
	progress = SCENE.instantiate()
	add_child(progress)


func _world(with_sound := false) -> void:
	var game := SOIR.instantiate()
	if not with_sound:
		game.get_node("Soundscape").free()
	add_child(game)
	cat = game.get_node("Cat")
	hud = game.get_node("Hud")
	progress = game.get_node("Progress")


func _mouse(id: StringName, pos: Vector3) -> Mouse:
	var mouse: Mouse = preload("res://fauna/Mouse.tscn").instantiate()
	mouse.name = id
	mouse.position = pos
	add_child(mouse)
	return mouse


func _pounce(pos: Vector3) -> void:
	Events.noise_emitted.emit(pos, 1.0, &"pounce_land", cat)
