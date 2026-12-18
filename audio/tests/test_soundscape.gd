extends Node

const Soundscape := preload("res://audio/soundscape.gd")
const Ambience := preload("res://audio/ambience.gd")
const SCENE := preload("res://audio/Soundscape.tscn")
const DIRT := Vector3(-22, 0, -8.5)
const GRASS := Vector3(-35, 0, -2)
var sound: Soundscape
var ambient: Ambience
var camera := Camera3D.new()
var source := Node3D.new()
var captions: Array[String] = []
var speakers: Array[Node] = []
var _seed := Seed.game_seed
var _phase := Clock.phase
var _master := AudioServer.get_bus_volume_db(0)


func _ready() -> void:
	Seed.game_seed = 1234
	Clock.phase = Clock.DAY
	add_child(camera)
	add_child(source)
	source.position = Vector3(1, 0, -3)
	sound = SCENE.instantiate()
	add_child(sound)
	ambient = sound.get_node("Ambiance")
	Events.subtitle.connect(_subtitle)


func _exit_tree() -> void:
	Seed.game_seed = _seed
	Clock.phase = _phase
	AudioServer.set_bus_volume_db(0, _master)


func _subtitle(text: String, speaker: Node, seconds: float) -> void:
	assert(seconds > 0.0 and text.begins_with("[") and text.ends_with("]"))
	captions.append(text)
	speakers.append(speaker)


func _miso() -> Node3D:
	var cat := Node3D.new()
	add_child(cat)
	cat.add_to_group(&"player_cat")
	return cat


func _expect(clip: String, pos: Vector3) -> AudioStreamPlayer3D:
	var voice := sound._voices[posmod(sound._next - 1, Soundscape.POOL_SIZE)]
	assert(voice.playing)
	assert(voice.stream.resource_path == "res://assets/sons/%s/%s.ogg" % [clip, clip], clip)
	assert(voice.global_position.is_equal_approx(pos), clip)
	assert(voice.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED and voice.max_distance > 0)
	assert(voice.bus == (&"Ambiance" if clip == "chouette" else &"Effets"))
	return voice


func test_allures_et_surfaces() -> void:
	for pos: Vector3 in [DIRT, GRASS]:
		var suffix := "_herbe" if pos == GRASS else "_terre"
		Events.noise_emitted.emit(pos, 0.0, &"step", source)
		var walk := _expect("pas" + suffix, pos)
		Events.noise_emitted.emit(pos, 7.0, &"run", source)
		var run := _expect("course" + suffix, pos)
		Events.noise_emitted.emit(pos, 1.6, &"stalk_step", source)
		var stalk := _expect("traque" + suffix, pos)
		Events.noise_emitted.emit(pos, 0.8, &"stalk_step", source)
		var quiet := _expect("traque" + suffix, pos)
		assert(quiet.volume_db < stalk.volume_db and stalk.volume_db < walk.volume_db)
		assert(walk.volume_db < run.volume_db)
	Events.noise_emitted.emit(DIRT, 0.5, &"step", source)
	_expect("pas_herbe", DIRT)


func test_reception_bond_et_couinement() -> void:
	var pos := Vector3(0, 0.2, -4.5)
	Events.noise_emitted.emit(pos, 3.0, &"land", source)
	_expect("reception", pos)
	Events.noise_emitted.emit(pos, 1.0, &"pounce_land", source)
	_expect("bond", pos)
	Events.noise_emitted.emit(pos, 2.0, &"squeak", source)
	_expect("souris", pos)
	assert(captions.back() == "[Une souris couine]")
	var count := sound._next
	Events.noise_emitted.emit(pos, 2.0, &"autre", source)
	assert(count == sound._next)


func test_miaulements_direction_et_limite_par_type() -> void:
	var pos := Vector3(-4, 0, -2)
	source.add_to_group(&"ronce")
	Events.noise_emitted.emit(pos, 15.0, &"meow", source)
	_expect("ronce", pos)
	assert(captions == ["[Ronce miaule, à gauche]"] and speakers == [source])
	camera.rotate_y(PI)
	sound._physics_process(0.999)
	Events.noise_emitted.emit(pos, 15.0, &"meow", source)
	assert(captions.size() == 1)
	var miso := _miso()
	Events.noise_emitted.emit(Vector3.BACK, 15.0, &"meow", miso)
	_expect("miso", Vector3.BACK)
	assert(captions.size() == 1 and speakers == [source])
	sound._physics_process(0.001)
	Events.noise_emitted.emit(pos, 15.0, &"meow", source)
	assert(captions.size() == 2 and captions.back() == "[Ronce miaule, à droite]")
	Events.noise_emitted.emit(pos * 20.0, 2.0, &"squeak", source)
	assert(captions.size() == 2)


func test_pas_de_ronce_une_seule_annonce_pendant_la_fuite() -> void:
	source.add_to_group(&"ronce")
	source.position = Vector3(0, 0, -3)
	Events.noise_emitted.emit(source.position, 0.0, &"step", source)
	Events.noise_emitted.emit(source.position, 1.6, &"stalk_step", source)
	assert(captions.is_empty())
	Events.ronce_changed.emit(&"flee")
	_expect("fuite", source.position)
	for i in 15:
		Events.noise_emitted.emit(source.position, 7.0, &"run", source)
		sound._physics_process(0.1)
	assert(captions == ["[Ronce détale]"] and speakers == [source])
	Events.ronce_changed.emit(&"hunt")
	Events.noise_emitted.emit(source.position, 7.0, &"run", source)
	assert(captions == ["[Ronce détale]", "[Ronce détale]"] and speakers.back() == source)


func test_gamelle_de_miso_audible_sans_sous_titre() -> void:
	var miso := _miso()
	Events.cat_fed.emit(miso)
	_expect("croquettes", miso.position)
	assert(captions.is_empty())


func test_proies_gamelle_et_fuite() -> void:
	Events.prey_caught.emit(source)
	_expect("froissement", source.global_position)
	var release := source.global_position + Vector3.LEFT
	Events.prey_released.emit(source, release)
	_expect("froissement", release)
	assert(captions.size() == 1)
	Events.cat_fed.emit(source)
	_expect("croquettes", source.global_position)
	source.add_to_group(&"ronce")
	Events.ronce_changed.emit(&"sit")
	assert(sound._next == 3)
	Events.ronce_changed.emit(&"flee")
	_expect("fuite", source.global_position)
	assert(speakers.back() == source)


func test_sommeil_et_reveil_de_lucien() -> void:
	_miso()
	source.add_to_group(&"lucien")
	Events.lucien_changed.emit(&"asleep")
	assert(sound.breath.playing and sound.breath.stream == preload("res://assets/sons/souffle/souffle.ogg"))
	assert(sound.breath.global_position == source.global_position and speakers.back() == source)
	Events.lucien_changed.emit(&"stirring")
	assert(not sound.breath.playing)
	_expect("grognement", source.global_position)
	Events.lucien_changed.emit(&"eye_open")
	var quiet := _expect("sursaut", source.global_position)
	Events.lucien_changed.emit(&"startled")
	var loud := _expect("sursaut", source.global_position)
	assert(quiet.volume_db < loud.volume_db)
	for state: StringName in [&"petting", &"away", &"window"]:
		Events.lucien_changed.emit(&"asleep")
		Events.lucien_changed.emit(state)
		assert(not sound.breath.playing)
	assert(sound._next == 3)


func test_pile_bornee_sans_interrompre_le_souffle() -> void:
	source.add_to_group(&"lucien")
	Events.lucien_changed.emit(&"asleep")
	var pool := sound.get_node("Effets")
	var original := pool.get_children()
	assert(original.size() == Soundscape.POOL_SIZE)
	for i in 100:
		var pos := Vector3(i, 0, -32)
		Events.noise_emitted.emit(pos, 7.0, &"run", source)
		_expect("course_herbe", pos)
	assert(pool.get_children() == original and sound.breath.playing)


func test_bus_et_scene_rechargee() -> void:
	assert(sound.is_in_group(&"soundscape"))
	var count := AudioServer.bus_count
	sound.free()
	sound = SCENE.instantiate()
	sound.master_db = -4
	add_child(sound)
	sound.effects_db = -6
	sound.ambience_db = -14
	assert(AudioServer.bus_count == count)
	assert(AudioServer.get_bus_volume_db(0) == -4)
	assert(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Effets")) == -6)
	assert(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Ambiance")) == -14)
	for layer: AudioStreamPlayer3D in sound.get_node("Ambiance").get_children():
		assert(layer.bus == &"Ambiance" and layer.playing)


func _phase_to(phase: StringName) -> void:
	Clock.phase = phase
	Clock.phase_changed.emit(phase)


func test_fondus_de_huit_secondes_et_retour_au_jour() -> void:
	assert(ambient.birds.volume_linear == 1 and ambient.crickets.volume_linear == 0)
	_phase_to(Clock.DUSK)
	ambient._process(4.0)
	assert(is_equal_approx(ambient.birds.volume_linear, sqrt(0.5)))
	assert(ambient.blackbird.volume_linear > ambient.crickets.volume_linear)
	assert(ambient.crickets.volume_linear > 0.0)
	ambient._process(4.0)
	assert(ambient.birds.volume_linear == 0)
	var first := ambient.crickets.volume_linear
	_phase_to(Clock.NIGHT)
	ambient._process(4.0)
	assert(ambient.crickets.volume_linear > first and ambient.blackbird.volume_linear > 0)
	ambient._process(4.0)
	assert(ambient.blackbird.volume_linear == 0)
	_phase_to(Clock.DAY)
	ambient._process(7.9)
	assert(ambient.crickets.volume_linear > 0 and ambient.birds.volume_linear > 0)
	ambient._process(0.1)
	assert(ambient.crickets.volume_linear == 0 and ambient.birds.volume_linear == 1)


func test_transition_interrompue_sans_saut_de_volume() -> void:
	_phase_to(Clock.DUSK)
	ambient._process(2)
	var level := ambient.birds.volume_db
	_phase_to(Clock.NIGHT)
	ambient._process(0)
	assert(is_equal_approx(level, ambient.birds.volume_db))
	ambient._process(8)
	assert(ambient.birds.volume_linear == 0 and ambient.blackbird.volume_linear == 0)


func test_vent_a_la_camera_au_temps_de_rendu() -> void:
	camera.position = Vector3(3.2, 1, -2.7)
	ambient._process(1.25)
	var swell := sin(3.2 * 0.79 - 2.7 * 0.34 - 1.25 * 2.1)
	var gust := sin(3.2 * 1.27 + 2.7 * 0.75 - 1.25 * 3.5)
	var expected := 0.16 + 0.14 * swell + 0.055 * gust
	assert(is_equal_approx(ambient.wind.volume_db, -11.0 + 26.0 * expected))
	assert(ambient.wind.global_position == camera.position)
	ambient._process(ambient._rollover)
	assert(is_equal_approx(ambient.wind.volume_db, -11.0 + 26.0 * expected))


func test_chouette_nocturne_independante_des_pas() -> void:
	var rng := Seed.rng_for(&"audio", &"chouette")
	var delay := rng.randf_range(55.0, 110.0)
	var offset := Vector3(14, 5, 0).rotated(Vector3.UP, rng.randf_range(0.0, TAU))
	ambient._process(150)
	assert(sound._next == 0)
	Events.noise_emitted.emit(GRASS, 0.0, &"step", source)
	_phase_to(Clock.NIGHT)
	ambient._process(delay - 0.1)
	assert(sound._next == 1)
	ambient._process(0.101)
	_expect("chouette", camera.position + offset)
	assert(captions.back().begins_with("[Une chouette hulule"))
	_phase_to(Clock.DAY)
	ambient._process(200)
	assert(sound._next == 2)


func test_demarrage_sans_camera_et_ecoute_de_nuit() -> void:
	sound.free()
	camera.clear_current(false)
	Clock.phase = Clock.NIGHT
	sound = SCENE.instantiate()
	add_child(sound)
	ambient = sound.get_node("Ambiance")
	assert(not ambient.wind.playing)
	camera.make_current()
	ambient._process(0.1)
	assert(ambient.wind.playing and ambient.crickets.playing)
	assert(ambient.crickets.volume_linear > 0.0 and ambient.birds.volume_linear == 0.0)
	camera.clear_current(false)
	ambient._process(0.1)
	assert(not ambient.wind.playing and not ambient.crickets.playing)


func test_souffle_signale_a_moins_de_6_m_du_lit_puis_rearme_au_dela_de_10_m() -> void:
	source.add_to_group(&"lucien")
	source.position = Vector3(0, 0, -22)
	camera.position.z = -20
	var miso := _miso()
	miso.position = source.position + Vector3.BACK * 6.0
	Events.lucien_changed.emit(&"asleep")
	assert(captions.is_empty())
	camera.position = Vector3.ZERO
	miso.position = source.position + Vector3.BACK * 5.9
	sound._physics_process(0.1)
	assert(captions == ["[Lucien respire]"] and speakers == [source])
	for distance: float in [5.0, 6.1, 5.9, 10.0, 5.9]:
		miso.position = source.position + Vector3.BACK * distance
		sound._physics_process(2.0)
	assert(captions.size() == 1)
	for distance: float in [10.1, 6.0]:
		miso.position = source.position + Vector3.BACK * distance
		sound._physics_process(0.1)
		assert(captions.size() == 1)
	miso.position = source.position + Vector3.BACK * 5.9
	sound._physics_process(0.1)
	assert(captions == ["[Lucien respire]", "[Lucien respire]"] and sound.breath.playing)


func test_souffle_sans_rappel_quand_lucien_se_rendort_pres_de_miso() -> void:
	source.add_to_group(&"lucien")
	source.position = Vector3(0, 0, -3)
	Events.lucien_changed.emit(&"asleep")
	assert(captions.is_empty())
	var miso := _miso()
	sound._physics_process(1.0)
	assert(captions == ["[Lucien respire]"] and speakers == [source])
	Events.lucien_changed.emit(&"stirring")
	sound._physics_process(5.0)
	Events.lucien_changed.emit(&"asleep")
	assert(captions == ["[Lucien respire]", "[Lucien grogne]"])
	Events.lucien_changed.emit(&"away")
	miso.position = source.position + Vector3.BACK * 11.0
	sound._physics_process(1.0)
	miso.position = source.position
	sound._physics_process(1.0)
	assert(captions.size() == 2)
	Events.lucien_changed.emit(&"asleep")
	assert(captions.size() == 3 and captions.back() == "[Lucien respire]")


func test_variations_de_pas_reproductibles_et_reutilisation_des_voix() -> void:
	var rng := Seed.rng_for(&"audio", &"pas")
	for i in Soundscape.POOL_SIZE:
		Events.noise_emitted.emit(GRASS, 0.0, &"step", source)
		var walk := _expect("pas_herbe", GRASS)
		assert(is_equal_approx(walk.pitch_scale, rng.randf_range(0.91, 1.09)))
	sound._voices[3].stop()
	Events.noise_emitted.emit(Vector3.ZERO, 3.0, &"land", source)
	var landing := _expect("reception", Vector3.ZERO)
	assert(landing == sound._voices[3] and landing.pitch_scale == 1.0)
