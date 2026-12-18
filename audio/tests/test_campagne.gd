extends Node

const Soundscape := preload("res://audio/soundscape.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Cat := preload("res://cat/cat.gd")
const World := preload("res://world/world.gd")
const SCENE := preload("res://audio/tests/Campagne.tscn")
var _seed := Seed.game_seed
var _master := AudioServer.get_bus_volume_db(0)
var cat: Cat
var world: World
var sound: Soundscape
var _captions: Array[String] = []


func _ready() -> void:
	Seed.game_seed = 1234
	var game := SCENE.instantiate()
	add_child(game)
	cat = game.get_node("Cat")
	world = game.get_node("World")
	sound = game.get_node("Soundscape")
	Events.subtitle.connect(_subtitle)


func _subtitle(text: String, speaker: Node, _seconds: float) -> void:
	# La balade peut déloger une souris sans que Miso soit sous-titré.
	if speaker is Mouse and text.begins_with("[Une souris couine"):
		return
	_captions.append(text)


func _exit_tree() -> void:
	Input.action_release(&"meow")
	Input.action_release(&"move_right")
	Input.action_release(&"move_forward")
	Seed.game_seed = _seed
	AudioServer.set_bus_volume_db(0, _master)
	Nav.clear()


func test_miso_marche_et_miaule_dans_la_cour() -> void:
	assert(world.scene_file_path == "res://world/World.tscn" and cat.scene_file_path == "res://cat/Cat.tscn")
	for i in 5:
		await get_tree().physics_frame
	assert(cat.is_on_floor())
	var origin := cat.global_position
	Input.action_press(&"meow")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"meow")
	Input.action_press(&"move_right")
	await get_tree().physics_frame
	Input.action_release(&"move_right")
	var call := sound._voices[0]
	var step := sound._voices[1]
	assert(call.stream == Soundscape.MISO and call.global_position.is_equal_approx(origin))
	assert(step.stream == Soundscape.STEP and step.global_position.is_equal_approx(cat.global_position))
	assert(_captions.is_empty())
	await get_tree().physics_frame
	assert(call.playing and call.get_stream_playback() != null)


func test_planche_du_monde_et_veritable_ouverture() -> void:
	var plank: Soundscape.Plank = world.get_node("Planche")
	cat.global_position = plank.global_position + Vector3.BACK
	for i in 5:
		await get_tree().physics_frame
	plank.interact(cat)
	var creak := sound._voices[0]
	assert(creak.stream == Soundscape.CREAK and creak.global_position == plank.global_position)
	for i in 35:
		await get_tree().physics_frame
	assert(sound._next == 1)
	await get_tree().physics_frame
	var fall := sound._voices[1]
	assert(fall.stream == Soundscape.FALL and fall.global_position == plank.global_position)
	assert("[La planche tombe]" in _captions)
	Events.passage_opened.emit(&"autre")
	assert(sound._next == 2)


func test_course_dans_une_bande_du_monde() -> void:
	var band := get_tree().get_first_node_in_group(&"tall_grass") as Area3D
	var pos := band.global_position
	Events.noise_emitted.emit(pos, 7.0, &"run", cat)
	assert(sound._voices[0].stream == Soundscape.GRASS_RUN)
	assert(sound._voices[0].global_position == pos)
	Events.passage_opened.emit(&"planche")
	assert(sound._voices[1].global_position == world.get_node("Planche").global_position)


func test_balade_de_30_s_sur_les_deux_sols_sans_sous_titre_de_miso() -> void:
	var clips: Dictionary[AudioStream, int] = {}
	Events.noise_emitted.connect(func(pos: Vector3, _radius: float, _kind: StringName, source: Node) -> void:
		if source == cat:
			var voice := sound._voices[posmod(sound._next - 1, Soundscape.POOL_SIZE)]
			assert(voice.global_position.is_equal_approx(pos) and voice.playing)
			clips[voice.stream] = clips.get(voice.stream, 0) + 1
	)
	sound.get_parent().set_physics_process(true)
	for i in 1100:
		await get_tree().physics_frame
	assert(cat.global_position.z > 20.0)
	assert(clips.get(Soundscape.MISO) == 3 and clips.get(Soundscape.POUNCE) == 1)
	assert(clips.has(Soundscape.LAND) and clips.has(Soundscape.STEP) and clips.has(Soundscape.GRASS_STEP))
	assert(clips.has(Soundscape.GRASS_RUN) and clips.has(Soundscape.GRASS_STALK))
	# Revenir à pied avant que la balade enregistrée ne coupe le son à 20 s.
	sound.get_parent().set_physics_process(false)
	Input.action_press(&"move_forward")
	for i in 30 * Engine.physics_ticks_per_second - 1100:
		await get_tree().physics_frame
	assert(_captions.is_empty(), str(_captions))


func test_seul_le_couinement_d_une_souris_est_filtre() -> void:
	var mouse: Mouse = sound.get_parent().get_node("Fauna/rousse")
	var squeak := "[Une souris couine]"
	Events.subtitle.emit(squeak, mouse, 1.0)
	assert(_captions.is_empty())
	Events.subtitle.emit(squeak, cat, 1.0)
	Events.subtitle.emit("[Pas]", mouse, 1.0)
	assert(_captions == [squeak, "[Pas]"])
