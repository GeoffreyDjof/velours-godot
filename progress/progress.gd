extends Node

const Lucien := preload("res://master/lucien.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Cat := preload("res://cat/cat.gd")
const Memories := preload("memories.gd")
const Practice := preload("practice.gd")
const Ending := preload("ending.gd")
const MAIN := "res://game/Main.tscn"

var legacy := Legacy.snapshot()
var journal: Array[Dictionary] = Legacy.journal
var practice := Practice.new()
var ending: Ending
var in_lifetime := false
var _cat: Node3D
var _bed: Node3D
var _away := false
var _target: Mouse
var _caught_in_flight: Node
var _time := 0.0
var _landed := 0.0
var _footfall: StringName = &"step"
var _escape_kind: StringName
var _followed := false
var _ronce_departed := false
var _last: Dictionary[StringName, Dictionary] = {}


func _ready() -> void:
	_face_adult_goal()
	Events.memory_recorded.connect(_record)
	Events.passage_opened.connect(_opened)
	Events.prey_caught.connect(_caught)
	Events.noise_emitted.connect(_noise)
	Events.grip_reached.connect(_grip)
	Events.ronce_changed.connect(_ronce)
	Events.sleep_requested.connect(_sleep)
	Events.age_finished.connect(_age_finished)
	# Même si Progress précède le chat parmi les enfants de Main.
	for id: String in legacy.skills:
		Events.skill_learned.emit.call_deferred(StringName(id))


# Cadrer l’objectif de cet âge une seule fois. La pose commune de la cour reste neutre.
func _face_adult_goal() -> void:
	if Life.age != &"adult":
		return
	var cat := get_tree().get_first_node_in_group(&"player_cat") as Cat
	var ridge := get_tree().get_first_node_in_group(&"ridge_view") as Marker3D
	if cat and ridge:
		var offset := ridge.global_position - cat.global_position
		cat.rotation.y = atan2(-offset.x, -offset.z)
		if cat.is_node_ready():
			cat.camera.rotation.y = cat.rotation.y


func _physics_process(delta: float) -> void:
	# Les rencontres continuent même après la butée des 2 160 secondes de Clock.
	_time += delta * Clock.time_scale
	_check_escape()
	if legacy.ronce_found_bed and not _ronce_departed:
		_watch_ronce()
	if not _cat:
		_cat = get_tree().get_first_node_in_group(&"player_cat") as Node3D
	if not _cat:
		return
	if "stalk" not in legacy.skills and practice.observe(_cat, delta * Clock.time_scale):
		_learn(&"stalk")
	_check_home()


func _learn(id: StringName) -> void:
	if String(id) not in legacy.skills:
		legacy.skills.append(String(id))
		Events.skill_learned.emit(id)


func _grip(grip: Node3D, cat: Node) -> void:
	if not ending and cat and cat.is_in_group(&"player_cat") and practice.reached(grip):
		_learn(&"climb_chain")


func _noise(pos: Vector3, _radius: float, kind: StringName, source: Node) -> void:
	if ending or not source:
		return
	if kind == &"squeak" and source == _target:
		_escape_kind = kind
	if not source.is_in_group(&"player_cat"):
		return
	if kind in [&"step", &"run", &"stalk_step", &"land"]:
		_footfall = kind
	if kind != &"pounce_land":
		return
	_target = practice.land(pos, source, _caught_in_flight)
	_caught_in_flight = null
	_escape_kind = kind
	_landed = _time
	if practice.pounces >= 2:
		_learn(&"charge_pivot")


func _check_escape() -> void:
	if not _target:
		return
	if _target.state == Mouse.State.CARRIED or _time - _landed > 2.0 * Practice.PERCEPTION + 1e-7:
		_target = null
	elif _target.state == Mouse.State.FLEE:
		_record(&"mouse_escaped", {"prey": _target.name, "position": _target.global_position,
			"kind": _escape_kind}, true)
		_target = null


func _caught(prey: Node) -> void:
	if ending or not prey:
		return
	# Miso garde ce drapeau jusqu'à pounce_land, même après la prise aux pattes.
	var miso := get_tree().get_first_node_in_group(&"player_cat") as Cat
	if miso and miso._stalk_jump and miso.carried == prey:
		_caught_in_flight = prey
	if prey == _target:
		_target = null
	if prey is Mouse:
		_record(&"mouse_caught", {"prey": prey.name, "position": prey.global_position}, true)
	elif prey is Node3D and prey.is_in_group(&"butterfly"):
		_record(&"butterfly_caught", {"prey": prey.name, "position": prey.global_position}, true)


func _opened(id: StringName) -> void:
	if ending or String(id) in legacy.passages:
		return
	legacy.passages.append(String(id))
	if id == &"planche":
		_record(&"plank_pushed", {"passage": id}, true)


func _check_home() -> void:
	if not _bed:
		var home := StringName(legacy.get("home", "cat_bed"))
		_bed = get_tree().get_first_node_in_group(home) as Node3D
	if not _bed:
		return
	var distance := _cat.global_position.distance_squared_to(_bed.global_position)
	if distance > 36.0:
		_away = true
	if not _away or distance > 2.25:
		return
	_away = false
	if _followed or Clock.phase != Clock.NIGHT:
		return
	var ronce := get_tree().get_first_node_in_group(&"ronce") as Node3D
	if not ronce or ronce.global_position.distance_to(_bed.global_position) > 4.0:
		_record(&"home_alone", {"position": _cat.global_position, "kind": _footfall}, true)


func _ronce(state: StringName) -> void:
	_followed = state == &"follow"
	if ending or not legacy.ronce_found_bed:
		return
	if state != &"nap":
		_ronce_departed = true
	else:
		_watch_ronce(true)


func _watch_ronce(napping := false) -> void:
	var ronce := get_tree().get_first_node_in_group(&"ronce") as Node3D
	var bed := get_tree().get_first_node_in_group(&"cat_bed") as Node3D
	if not ronce or not bed:
		return
	var distance := ronce.global_position.distance_to(bed.global_position)
	if distance > 4.0:
		_ronce_departed = true
	elif napping and distance < 1.0:
		_record(&"ronce_returned", {"position": ronce.global_position}, true)


func _record(id: StringName, data: Dictionary, inferred := false) -> void:
	if ending:
		return
	if id == &"plank_pushed" and data.get("side") in [-1, 1]:
		legacy.passages_dir["planche"] = data.side
	if id == &"ronce_breach_shared" and data.has("passage"):
		legacy.ronce_breach_shared = String(data.passage)
	if id == &"ronce_returned" and not _ronce_departed:
		return
	if id == &"ronce_found_bed" or id == &"ronce_returned":
		_ronce_departed = false
	if id == &"ronce_found_bed" or id == &"lucien_woken":
		legacy[String(id)] = true
	var previous: Dictionary = _last.get(id, {})
	if not previous.is_empty() and _same_event(previous, data, inferred):
		# La source directe peut apporter des précisions après la déduction.
		if not inferred:
			previous.data.merge(data.duplicate(true), true)
			previous.inferred = false
			previous.kind = data.get("kind", previous.kind)
		return
	var line: Array = Memories.LINES.get(id, ["", &""])
	var fact := {"id": id, "age": Life.age, "cycle": Clock.cycle,
		"seconds": Clock.elapsed_seconds, "observed": _time,
		"data": data.duplicate(true), "kind": data.get("kind", line[1]), "inferred": inferred}
	journal.append(fact)
	_last[id] = fact


func _same_event(fact: Dictionary, data: Dictionary, inferred: bool) -> bool:
	if fact.age != Life.age or fact.cycle != Clock.cycle:
		return false
	if fact.data.has("prey") and data.has("prey") and fact.data.prey != data.prey:
		return false
	var lag := maxf(Clock.elapsed_seconds - fact.seconds, _time - fact.observed)
	if inferred != fact.inferred:
		return lag >= 0.0 and lag <= 2.0 * Practice.PERCEPTION
	return lag == 0.0 and data == fact.data


func _sleep(cat: Node) -> void:
	if in_lifetime or ending or not cat is Node3D or not cat.is_in_group(&"player_cat"):
		return
	if Life.age == &"kitten" and get_tree().get_first_node_in_group(&"family"):
		return # Family vérifie le nid et les gestes avant de clore cet âge.
	_save_age()
	set_physics_process(false)
	ending = Ending.new()
	add_child(ending)
	ending.restart_requested.connect(restart, CONNECT_ONE_SHOT)
	ending.begin(cat, Memories.choose(journal, Legacy.multi_age))


func _age_finished(age: StringName) -> void:
	if age == Life.age and not ending:
		_save_age()


func _save_age() -> void:
	_check_escape()
	legacy.positions = _animal_positions()
	var lucien := get_tree().get_first_node_in_group(&"lucien") as Lucien
	if lucien and legacy.lucien_woken:
		legacy.lucien_voices = lucien.voices.duplicate()
		legacy.lucien_wakes = lucien.wake_voices.duplicate(true)
	Legacy.save_age(legacy)
	legacy = Legacy.snapshot()


func _animal_positions() -> Dictionary:
	var positions := {}
	var ronce := get_tree().get_first_node_in_group(&"ronce") as Node3D
	if ronce:
		positions["ronce"] = _coordinates(ronce.global_position)
	for prey in get_tree().get_nodes_in_group(&"prey"):
		if prey is Mouse:
			positions[String(prey.name)] = _coordinates(prey.global_position)
	return positions


func _coordinates(pos: Vector3) -> Array[float]:
	return [pos.x, pos.y, pos.z]


func restart(keep_legacy: bool, new_seed: int) -> void:
	Legacy.start_morning(legacy if keep_legacy else {}, new_seed)
	# Quitter la pile d'appel du bouton avant de libérer la scène qui le porte.
	Legacy.reload_world.call_deferred(MAIN)
