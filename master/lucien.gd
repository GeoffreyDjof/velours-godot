extends Node3D

const Baker := preload("baker.gd")
const WindowLight := preload("window_light.gd")
const Mouse := preload("res://fauna/mouse.gd")
const World := preload("res://world/world.gd")
const HEARING := 3.0
const QUIET := 8.0
const STAGE_INTERVAL := 3.0
const MIN_WAKE_TIME := 10.0
const TIME_EPS := 1e-7
const MATTRESS := Vector3(1.035, 0.0, 0.405)

var state: StringName
var points := 0
var _bed: Vector3
var _second_nap := INF
var _decay_at := INF
var _next_rise := 0.0
var _earliest_startle := 0.0
var _pending_points := 0
# Chaque réveil garde sa propre liste, y compris si seule une souris a fait du bruit.
var wake_voices: Array[Array] = []
var voices: Array[String] = []
# Seules les voix du réveil comptent pour la méprise, même après une ellipse.
var _wakers: Array[String] = []
var _heard: Array[String] = []
var _miso_landed := false
var _awake := false
var _correct_at := INF
var _corrected := false
var _woken := false
var _woken_this_nap := false
var _petted_this_nap := false
var _miso_pet_cycle := 0
var _window_cycle := 0
var _contact := false
var _window := WindowLight.new()
var _next_landing: Dictionary[Node, float] = {}
var _fleeing: Array[Node] = []
var _pair_line_at := INF
var _pair_seen := false

@onready var baker: Baker = $Boulanger


func _ready() -> void:
	voices.assign(Legacy.life.get("lucien_voices", []))
	wake_voices.assign(Legacy.life.get("lucien_wakes", []).duplicate(true))
	for wake in wake_voices:
		for voice: String in wake:
			if voice not in _wakers:
				_wakers.append(voice)
	Events.noise_emitted.connect(_hear)
	Events.prey_released.connect(_release)
	Clock.phase_changed.connect(_schedule.unbind(1))
	var bed := get_tree().get_first_node_in_group(&"cat_bed") as Marker3D
	_bed = bed.global_position if bed else global_position
	global_position = _bed
	if bed and bed.get_parent() is World:
		var world: World = bed.get_parent()
		_second_nap = world.lucien_nap_minute * 60.0
		_window.bind_world(world)
	_schedule()


# Main appelle ce crochet pour les anciens matins qui ne distinguaient pas les voix.
func recognize_miso() -> void:
	_woken = true
	if not Legacy.life.has("lucien_voices"):
		voices.assign(["miso"])


func _nap_time() -> bool:
	var now := Clock.elapsed_seconds
	return Clock.phase == Clock.DAY and (Clock.cycle == 1 or
			(now >= _second_nap and now < _second_nap + Clock.DAY_SECONDS))


func _schedule() -> void:
	var nap := _nap_time()
	if state != &"" and visible == nap and state != &"window":
		return
	_window.finish()
	visible = nap
	global_position = _bed
	_reset()
	_change(&"asleep" if nap else &"away")


func _reset() -> void:
	_heard = []
	_miso_landed = false
	_awake = false
	_correct_at = INF
	points = 0
	_next_rise = 0.0
	_pending_points = 0
	_woken_this_nap = false
	_petted_this_nap = false
	_decay_at = INF
	_pair_line_at = INF
	_fleeing.clear()
	_next_landing.clear()
	baker.reset()


func _physics_process(_delta: float) -> void:
	var now := Clock.elapsed_seconds
	if not visible:
		if state == &"window" and not _window.pulse(now):
			_change(&"away")
		elif _nap_time():
			_schedule()
		return
	if now >= _correct_at:
		_correct_at = INF
		_corrected = true
		_say("Ah. C'est toi.")
		_pair_line_at = maxf(_pair_line_at, now + 2.2)
	_watch_mice()
	while points > 0 and now + TIME_EPS >= _decay_at:
		_pending_points = 0
		points -= 1
		_decay_at += 1.0
		_react()
	_try_rise(now)
	if points == 3:
		_pet()
	if points == 4 and not _pair_seen and now >= _pair_line_at and _both_here():
		_pair_seen = true
		_say("Tu lui as montré le chemin ?")


func _hear(pos: Vector3, _radius: float, kind: StringName, source: Node) -> void:
	var miso := is_instance_valid(source) and source.is_in_group(&"player_cat")
	if not visible:
		if kind == &"meow" and miso:
			_answer(pos)
		return
	if pos.distance_to(_bed) >= HEARING:
		return
	match kind:
		&"land", &"pounce_land":
			var now := Clock.elapsed_seconds
			if now + TIME_EPS < _next_landing.get(source, 0.0):
				return
			_next_landing[source] = now + 0.1
			if miso:
				_miso_landed = true
			_add(1)
		&"meow":
			if miso:
				_meow("miso")
			elif is_instance_valid(source) and source.is_in_group(&"ronce"):
				_meow("ronce")
		&"run":
			if _mouse(source) and not _fleeing.has(source):
				_fleeing.append(source)
				_add(1)


func _meow(voice: String) -> void:
	var mistake := voice == "miso" and "ronce" in _wakers and "miso" not in _wakers and not _corrected
	var familiar := voice in _wakers if voice == "ronce" else voice in voices
	var invite := points <= 1 and (familiar or mistake)
	if not _awake and voice not in _heard:
		_heard.append(voice)
	if _awake and voice not in voices:
		voices.append(voice)
	_add(2)
	if invite:
		baker.invite()
	if invite and mistake and _correct_at == INF:
		# Laisser à la main le temps de faire son premier aller-retour.
		_correct_at = Clock.elapsed_seconds + 0.65


func _add(value: int) -> void:
	var now := Clock.elapsed_seconds
	_decay_at = now + QUIET
	# Le premier point est immédiat, il reste au plus trois paliers à franchir.
	_pending_points = mini(_pending_points + value, 4 - points)
	_try_rise(now)


func _try_rise(now: float) -> void:
	if _pending_points == 0 or now + TIME_EPS < _next_rise:
		return
	_pending_points -= 1
	if points == 0:
		_earliest_startle = now + MIN_WAKE_TIME
	points += 1
	_next_rise = now + STAGE_INTERVAL
	# Le premier geste est immédiat, trois intervalles seuls ne feraient que 9 s.
	if points == 3:
		_next_rise = maxf(_next_rise, _earliest_startle)
	_react()


func _react() -> void:
	match points:
		0:
			_heard = []
			_miso_landed = false
			_awake = false
			_next_rise = 0.0
			_change(&"asleep")
		1:
			_change(&"stirring")
		2:
			_change(&"eye_open")
		3:
			_pet()
		4:
			_startle()


func _startle() -> void:
	_change(&"startled")
	if _awake:
		return
	_awake = true
	_woken = true
	_pair_line_at = Clock.elapsed_seconds
	if _heard == ["miso"] and voices.is_empty():
		_say("Encore toi…")
		_pair_line_at += 2.2
	# Un retour au palier quatre avant le rendormissement appartient au même réveil.
	wake_voices.append(_heard.duplicate())
	for voice in _heard:
		if voice not in _wakers:
			_wakers.append(voice)
		if voice not in voices:
			voices.append(voice)
	if _heard.is_empty() and "miso" not in voices and _silent_miso():
		voices.append("miso")
	if not _woken_this_nap:
		_woken_this_nap = true
		_record(&"lucien_woken")


func _silent_miso() -> bool:
	if _miso_landed:
		return true
	var cat := get_tree().get_first_node_in_group(&"player_cat") as Node3D
	return cat and cat.is_visible_in_tree() and cat.global_position.distance_to(_bed) < HEARING


func _change(next: StringName) -> void:
	if next == state:
		return
	var initial := state == &""
	state = next
	baker.react(state)
	if initial:
		# Laisser les auditeurs frères terminer leur _ready avant le premier signal.
		_announce_start.call_deferred(next)
	else:
		Events.lucien_changed.emit(state)


func _announce_start(initial: StringName) -> void:
	if state == initial:
		Events.lucien_changed.emit(state)


func _pet() -> void:
	var nearest: Node3D
	var reach := 0.59
	for group: StringName in [&"player_cat", &"ronce"]:
		for cat: Node3D in get_tree().get_nodes_in_group(group):
			if not cat.is_visible_in_tree():
				continue
			var distance := baker.reach_to(cat)
			if distance <= reach:
				nearest = cat
				reach = distance
	if not nearest:
		_change(&"eye_open")
	elif baker.target != nearest:
		_change(&"petting")
		baker.target = nearest
		_contact = false
	elif not _contact and baker.pose.reach >= 1.0:
		# Un chat qui repart avant le contact ne laisse pas de souvenir.
		_contact = true
		if nearest.is_in_group(&"player_cat"):
			_miso_pet_cycle = Clock.cycle
		if not _petted_this_nap:
			_petted_this_nap = true
			_record(&"lucien_petted", nearest)


func _both_here() -> bool:
	for group: StringName in [&"player_cat", &"ronce"]:
		var cat := get_tree().get_first_node_in_group(group) as Node3D
		if not cat or not cat.is_visible_in_tree() or cat.global_position.distance_to(_bed) >= 4.0:
			return false
	return true


func _mouse(source: Node) -> bool:
	return is_instance_valid(source) and (source is Mouse or source.is_in_group(&"mouse"))


func _watch_mice() -> void:
	# La faune actuelle ne fait pas de bruit de pas. Compter une fois par fuite.
	var nearby: Array[Node] = []
	for prey in get_tree().get_nodes_in_group(&"prey"):
		if not prey is Mouse or prey.state != Mouse.State.FLEE:
			continue
		if prey.global_position.distance_to(_bed) < HEARING:
			nearby.append(prey)
			if not _fleeing.has(prey):
				_add(1)
	_fleeing = nearby


func _release(prey: Node, pos: Vector3) -> void:
	if not visible or not _mouse(prey):
		return
	var offset := pos - _bed
	if absf(offset.y) > 1.0:
		return
	offset.y = 0.0
	if offset.distance_to(offset.clamp(-MATTRESS, MATTRESS)) >= 0.6:
		return
	var refuge := _bed + Vector3(clampf(offset.x, -0.65, 0.65), -0.54, -0.12)
	if prey.has_method(&"refuge_under_bed"):
		prey.refuge_under_bed(refuge)
	_fleeing.append(prey)
	baker.tuck_feet()
	_add(2)


func _answer(pos: Vector3) -> void:
	if state != &"away" or Clock.phase != Clock.DUSK or _miso_pet_cycle != Clock.cycle:
		return
	if not _window.respond(pos):
		return
	global_position = _window.pane.global_position
	_change(&"window")
	if _window_cycle != Clock.cycle:
		_window_cycle = Clock.cycle
		_say("Par ici, Miso.")
		_record(&"lucien_window")


func _say(line: String) -> void:
	Events.subtitle.emit(line, self, 2.2)


func _record(id: StringName, cat: Node3D = null) -> void:
	var data := {&"position": global_position, &"cycle": Clock.cycle}
	if cat:
		data[&"cat"] = &"ronce" if cat.is_in_group(&"ronce") else &"player_cat"
	Events.memory_recorded.emit(id, data)
