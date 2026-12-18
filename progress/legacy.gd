## Deux portées en mémoire, sans rechargement de scène implicite.
## life suit Miso entre les âges : skills, home, ronce_found_bed, ronce_relation,
## ronce_breach_shared (liaison), brother_relation, lucien_woken, lucien_voices,
## lucien_wakes (voix par réveil) et positions [x, y, z] par animal.
## world suit la ferme sur une même graine : passages, passages_dir (sens de
## bascule sur Z local, -1 ou 1) et worn_paths (chemins usés).
## data et snapshot() gardent le format plat de la tranche. Les clés nouvelles
## sont facultatives. Seules les clés du monde traversent une nouvelle vie.
## Le journal passe les ellipses et disparaît au début de la vie suivante.
## Main rétablit les passages, les positions, le lit de Ronce et la reconnaissance
## de Miso par Lucien. Progress réémet les acquis une fois le chat prêt.
extends Node

const WORLD_KEYS := ["passages", "passages_dir", "worn_paths"]

var life: Dictionary = {}
var world: Dictionary = {}
var journal: Array[Dictionary] = []

# Même sans fait au Nid, l’Adulte d’une vie entière ne garde qu’un souvenir.
var multi_age := false
var title_pending := true
var completion_file := "user://vie-terminee"
var completed := false
var _quitting := false

var data: Dictionary:
	get:
		return life.merged(world)
	set(value):
		life = value.duplicate(true)
		world = {}
		for key: String in WORLD_KEYS:
			if life.has(key):
				world[key] = life[key]
				life.erase(key)
		journal = []
		multi_age = false


# Au démarrage, Cat.tree_entered choisit déjà le corps avant le premier _ready.
func _enter_tree() -> void:
	completed = FileAccess.file_exists(completion_file)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--age="):
			var age := StringName(arg.trim_prefix("--age="))
			if age in Life.AGES:
				multi_age = true
				start_age(age)
			else:
				push_error("Âge inconnu · " + String(age))
				get_tree().quit(1)
			return


func complete() -> void:
	completed = true
	var file := FileAccess.open(completion_file, FileAccess.WRITE)
	if file:
		file.store_line("1")
	else:
		push_warning("Impossible de conserver le déblocage des âges.")


func snapshot() -> Dictionary:
	var result := {"passages": [], "passages_dir": {}, "skills": [], "ronce_found_bed": false,
		"lucien_woken": false, "positions": {}}
	result.merge(data.duplicate(true), true)
	return result


# Progress travaille sur une copie. Au coucher, reprendre seulement ses champs
# pour préserver le foyer, les relations et les chemins ajoutés pendant cet âge.
func save_age(current: Dictionary) -> void:
	var saved := current.duplicate(true)
	for key: String in ["skills", "positions", "ronce_found_bed", "lucien_woken"]:
		life[key] = saved[key]
	for key: String in ["ronce_breach_shared", "lucien_voices", "lucien_wakes"]:
		if saved.has(key):
			life[key] = saved[key]
	world.passages = saved.passages
	world.passages_dir = saved.passages_dir


func start_morning(inheritance: Dictionary, new_seed: int) -> void:
	data = inheritance
	Seed.game_seed = new_seed
	print("Velours · graine ", new_seed)
	start_age(&"adult")


func start_age(age: StringName) -> void:
	if age not in Life.AGES:
		push_error("Âge inconnu · " + String(age))
		return
	title_pending = false
	multi_age = multi_age or age != &"adult"
	if age != Life.age and life.has("prompts"):
		life.prompts.erase(&"sleep")
	Clock.reset()
	Life.age = age


func start_life(new_seed: int, keep_world: bool, age := &"nest") -> void:
	life = {}
	journal = []
	if not keep_world or new_seed != Seed.game_seed:
		world = {}
	Seed.game_seed = new_seed
	multi_age = true
	start_age(age)


# Quitter la scène avant age_changed. Aucun habitant sortant ne doit se
# réinitialiser ni écrire dans le journal du prochain âge.
func travel(age: StringName, fresh := false, seed_value := 0, keep_world := false) -> void:
	get_tree().unload_current_scene()
	if fresh:
		start_life(seed_value, keep_world, age)
	else:
		start_age(age)
	reload_world("res://game/Main.tscn")


func reload_world(path: String) -> void:
	var scene := load(path) as PackedScene
	if not scene or not scene.can_instantiate():
		push_error("Scène de départ illisible · " + path)
		return
	# Détruire l'ancien squelette avant ses derniers rappels de fin de trame.
	var tree := get_tree()
	if tree.current_scene:
		tree.unload_current_scene()
	Nav.clear()
	tree.paused = false
	var error := tree.change_scene_to_packed(scene)
	if error != OK:
		push_error("Matin impossible · " + error_string(error))


func quit_game() -> void:
	if _quitting:
		return
	_quitting = true
	var tree := get_tree()
	tree.unload_current_scene()
	# Les voix Ogg sont libérées par le mixeur au fil des dernières trames.
	var until := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < until:
		await tree.process_frame
	tree.quit()
