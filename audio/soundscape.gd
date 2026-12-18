extends Node

const Ground := preload("res://world/terrain.gd")
const Band := preload("res://world/tall_grass.gd")
const Plank := preload("res://world/plank.gd")
const POOL_SIZE := 12
const FLEE_LABEL := "Ronce détale"
const STEP := preload("res://assets/sons/pas_terre/pas_terre.ogg")
const GRASS_STEP := preload("res://assets/sons/pas_herbe/pas_herbe.ogg")
const RUN := preload("res://assets/sons/course_terre/course_terre.ogg")
const GRASS_RUN := preload("res://assets/sons/course_herbe/course_herbe.ogg")
const STALK := preload("res://assets/sons/traque_terre/traque_terre.ogg")
const GRASS_STALK := preload("res://assets/sons/traque_herbe/traque_herbe.ogg")
const LAND := preload("res://assets/sons/reception/reception.ogg")
const POUNCE := preload("res://assets/sons/bond/bond.ogg")
const MISO := preload("res://assets/sons/miso/miso.ogg")
const RONCE := preload("res://assets/sons/ronce/ronce.ogg")
const SQUEAK := preload("res://assets/sons/souris/souris.ogg")
const RUSTLE := preload("res://assets/sons/froissement/froissement.ogg")
const CREAK := preload("res://assets/sons/grincement/grincement.ogg")
const FALL := preload("res://assets/sons/planche/planche.ogg")
const FOOD := preload("res://assets/sons/croquettes/croquettes.ogg")
const GRUNT := preload("res://assets/sons/grognement/grognement.ogg")
const STARTLE := preload("res://assets/sons/sursaut/sursaut.ogg")
const FLEE := preload("res://assets/sons/fuite/fuite.ogg")
const OWL := preload("res://assets/sons/chouette/chouette.ogg")

@export_range(-80, 6, 0.5, "suffix:dB") var master_db := -2.0:
	set(value):
		master_db = value
		if is_inside_tree():
			_set_bus(&"Master", value)

@export_range(-80, 6, 0.5, "suffix:dB") var effects_db := 0.0:
	set(value):
		effects_db = value
		if is_inside_tree():
			_set_bus(&"Effets", value)

@export_range(-80, 6, 0.5, "suffix:dB") var ambience_db := -9.0:
	set(value):
		ambience_db = value
		if is_inside_tree():
			_set_bus(&"Ambiance", value)


var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _feet: RandomNumberGenerator
var _elapsed := 0.0
var _next_step := 0.0
var _timber := 1.0
var _barn: RandomNumberGenerator
var _straw: Node3D
var _filters: Array[AudioEffectLowPassFilter] = []
var grunt: AudioStreamPlayer
var _last: Dictionary[String, float] = {}
var _plank: Node3D
var _sleeper: Node3D
var _breath_announced := false
var _ronce_fleeing := false
@onready var _grass := get_tree().get_nodes_in_group(&"tall_grass")
@onready var breath: AudioStreamPlayer3D = $Souffle


func _enter_tree() -> void:
	# Les enfants doivent trouver leurs bus dès leur _ready.
	_set_bus(&"Master", master_db)
	_set_bus(&"Effets", effects_db)
	_set_bus(&"Ambiance", ambience_db)


func _set_bus(bus: StringName, db: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, &"Master")
	AudioServer.set_bus_volume_db(index, db)


func _ready() -> void:
	_feet = Seed.rng_for(&"audio", &"pas")
	_barn = Seed.rng_for(&"audio", &"charpente")
	_straw = get_tree().get_first_node_in_group(&"nest_spawn")
	if Life.age == &"nest":
		_muffle()
	grunt = AudioStreamPlayer.new()
	add_child(grunt)
	grunt.bus = &"Effets"
	grunt.process_mode = Node.PROCESS_MODE_ALWAYS
	grunt.stream = GRUNT
	grunt.pitch_scale = 1.85
	grunt.volume_db = -11
	for i in POOL_SIZE:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 3.0
		voice.max_db = 0.0
		$Effets.add_child(voice)
		_voices.append(voice)
	breath.bus = &"Effets"
	Events.noise_emitted.connect(_noise)
	Events.prey_caught.connect(_caught)
	Events.prey_released.connect(_released)
	Events.passage_opened.connect(_opened)
	Events.cat_fed.connect(_fed)
	Events.lucien_changed.connect(_lucien)
	Events.ronce_changed.connect(_ronce)
	$Ambiance.owl_called.connect(_owl)


func brother() -> void:
	grunt.play()


func _muffle() -> void:
	for name_bus: StringName in [&"Ambiance", &"Effets"]:
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = 680
		_filters.append(filter)
		AudioServer.add_bus_effect(AudioServer.get_bus_index(name_bus), filter)
	var heart := AudioStreamPlayer.new()
	add_child(heart)
	heart.stream = breath.stream
	heart.pitch_scale = 0.86
	heart.bus = &"Ambiance"
	heart.play()


func _exit_tree() -> void:
	# Les bus survivent au changement de scène, contrairement à la portée.
	for name_bus: StringName in [&"Ambiance", &"Effets"]:
		var bus := AudioServer.get_bus_index(name_bus)
		for index in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
			if AudioServer.get_bus_effect(bus, index) in _filters:
				AudioServer.remove_bus_effect(bus, index)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if Life.age == &"kitten" and is_instance_valid(_straw):
		_timber -= delta
		if _timber <= 0.0:
			_timber = _barn.randf_range(7.0, 19.0)
			var clip := CREAK if _barn.randf() < 0.4 else RUSTLE
			_play(clip, _straw.global_position, _straw, "", -12, 12, _barn.randf_range(0.65, 1.2))
	if is_instance_valid(_sleeper) or _breath_announced:
		_signal_breath()


func _take_voice() -> AudioStreamPlayer3D:
	# Réutiliser d'abord une voix libre. À saturation, tourner dans la pile.
	for i in POOL_SIZE:
		var index := (_next + i) % POOL_SIZE
		if not _voices[index].playing:
			_next = index
			break
	var voice := _voices[_next]
	_next = (_next + 1) % POOL_SIZE
	return voice


func _play(stream: AudioStream, pos: Vector3, source: Node, label: String,
		db: float, reach := 18.0, pitch := 1.0) -> void:
	var voice := _take_voice()
	voice.stop()
	voice.stream = stream
	voice.global_position = pos
	voice.bus = &"Ambiance" if stream == OWL else &"Effets"
	voice.pitch_scale = pitch
	voice.volume_db = db
	voice.max_distance = reach
	voice.play()
	_caption(label, pos, source, reach)


func _caption(label: String, pos: Vector3, source: Node, reach := INF) -> bool:
	if label.is_empty() or (is_instance_valid(source) and source.is_in_group(&"player_cat")):
		return false
	if _elapsed - _last.get(label, -INF) < 1.0 - 1e-7:
		return false
	var camera := get_viewport().get_camera_3d()
	var side := ""
	if camera:
		var offset := pos - camera.global_position
		if offset.length_squared() >= reach * reach:
			return false
		var lateral := camera.global_basis.x.dot(offset.normalized())
		if absf(lateral) > 0.2:
			side = ", à gauche" if lateral < 0.0 else ", à droite"
	_last[label] = _elapsed
	Events.subtitle.emit("[%s%s]" % [label, side], source, 1.4)
	return true


func _noise(pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
	match kind:
		&"step", &"run", &"stalk_step":
			_step(pos, radius, kind, source)
		&"land":
			_play(LAND, pos, source, "Réception", -6)
		&"pounce_land":
			_play(POUNCE, pos, source, "Bond", -10)
		&"meow":
			if is_instance_valid(source) and source.is_in_group(&"ronce"):
				_play(RONCE, pos, source, "Ronce miaule", -1, 24)
			else:
				_play(MISO, pos, source, "Miso miaule", -5, 24)
		&"squeak":
			_play(SQUEAK, pos, source, "Une souris couine", -7, 12)
		&"wood":
			_plank = source as Node3D
			_play(CREAK, pos, source, "Le bois grince", -9)


func _step(pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
	# Même bord de chemin que le maillage. Le rayon de marche signale les herbes hautes.
	var grass := (kind == &"step" and radius > 0.0) or _in_grass(pos)
	var pitch := _feet.randf_range(0.91, 1.09)
	if Life.age == &"old" and source and source.is_in_group(&"player_cat") and kind != &"run":
		if _elapsed < _next_step:
			return
		_next_step = _elapsed + 0.31
		pitch *= 0.80
	match kind:
		&"step":
			_play(GRASS_STEP if grass else STEP, pos, source, "", -9, 9, pitch)
		&"run":
			var label := "Pas rapides"
			if is_instance_valid(source) and source.is_in_group(&"ronce"):
				# L'entrée en fuite annonce déjà toute la course de Ronce.
				label = "" if _ronce_fleeing else FLEE_LABEL
			_play(GRASS_RUN if grass else RUN, pos, source, label, -6, 14, pitch)
		&"stalk_step":
			var db := -21 if radius <= 0.8 else -15
			_play(GRASS_STALK if grass else STALK, pos, source, "", db, 7, pitch)


func _in_grass(pos: Vector3) -> bool:
	if Ground.path_distance(pos.x, pos.z) > 0.0:
		return true
	for band: Node3D in _grass:
		if not is_instance_valid(band):
			continue
		var offset := band.to_local(pos).abs()
		if offset.x <= Band.SIZE.x * 0.5 and offset.z <= Band.SIZE.z * 0.5:
			return true
	return false


func _caught(prey: Node) -> void:
	if prey is Node3D:
		_play(RUSTLE, prey.global_position, prey, "Froissement", -3, 10)


func _released(prey: Node, pos: Vector3) -> void:
	_play(RUSTLE, pos, prey, "Froissement", -5, 10, 0.9)


func _opened(id: StringName) -> void:
	if id != &"planche":
		return
	if not is_instance_valid(_plank):
		for item in get_tree().get_nodes_in_group(&"interactable"):
			if item is Plank:
				_plank = item
				break
	if is_instance_valid(_plank):
		_play(FALL, _plank.global_position, _plank, "La planche tombe", -1, 25)


func _fed(cat: Node) -> void:
	if cat is Node3D:
		_play(FOOD, cat.global_position, cat, "Des croquettes craquent", 0, 10)


func _lucien(state: StringName) -> void:
	breath.stop()
	_sleeper = null
	var lucien := get_tree().get_first_node_in_group(&"lucien") as Node3D
	if not lucien:
		return
	var pos := lucien.global_position
	match state:
		&"asleep":
			breath.global_position = pos
			breath.play()
			_sleeper = lucien
			_signal_breath()
		&"stirring":
			_play(GRUNT, pos, lucien, "Lucien grogne", -5)
		&"eye_open", &"startled":
			_play(STARTLE, pos, lucien, "Lucien s’étonne", -3 if state == &"startled" else -9)


# Le souffle reste placé sur le lit, même si Lucien se réveille entre deux visites.
func _signal_breath() -> void:
	var cat := get_tree().get_first_node_in_group(&"player_cat") as Node3D
	if not cat:
		return
	var distance := cat.global_position.distance_to(breath.global_position)
	if distance > 10.0:
		_breath_announced = false
	elif distance < 6.0 and not _breath_announced and is_instance_valid(_sleeper):
		_breath_announced = _caption("Lucien respire", breath.global_position, _sleeper)


func _ronce(state: StringName) -> void:
	_ronce_fleeing = state == &"flee"
	var cat := get_tree().get_first_node_in_group(&"ronce") as Node3D
	if _ronce_fleeing and cat:
		_play(FLEE, cat.global_position, cat, FLEE_LABEL, -1)


func _owl(pos: Vector3) -> void:
	_play(OWL, pos, self, "Une chouette hulule", 4, 55)
