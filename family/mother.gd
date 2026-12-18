extends "res://fauna/animal.gd"

const Mouse := preload("res://fauna/mouse.gd")
const Places := preload("res://family/places.gd")
const MODEL := preload("res://assets/chats/mere/Mere.tscn")
enum State { WALK, LOOK, FETCH, PAW, PICK_UP, CARRY, DROP, RETRY, CUT, WAIT, HOME, RESCUE }

var state := State.WALK
var seen: Array[StringName] = []
var prey: Mouse
var retries := 0
var _cat: CharacterBody3D
var _places: Places
var _rng := Seed.rng_for(&"family", &"mother")
var _pause := 0.0
var _rest := 0.0
var _next := 0
var _carry_first := _rng.randi_range(0, 1) == 1
var _copied := false
var _still := 0.0
var _paw_time := 0.0
var _drops := 0
var _day := 0
var _miss := Vector3.INF
var _rescue := Vector3.INF


func setup(cat: CharacterBody3D, places: Places) -> void:
	_cat = cat
	_places = places
	dress(MODEL)
	species = layout_script.get_script_constant_map().get("MOTHER", Nav.Species.CAT)
	global_position = places.mother
	rotation.y = -PI * 0.5
	if Life.age == &"nest":
		pose(&"lie_nursing")
	else:
		Events.noise_emitted.connect(_noise)


func _noise(pos: Vector3, _radius: float, kind: StringName, source: Node) -> void:
	if source != _cat or not prey:
		return
	if state == State.DROP and kind == &"pounce_land" and pos.distance_to(prey.global_position) < 1.0:
		_miss = prey.global_position


func _witness(gesture: StringName) -> void:
	if gesture not in seen and global_position.distance_to(_cat.global_position) < 6.0 \
			and clear_to(_cat.global_position, 0.15):
		seen.append(gesture)


func advance(delta: float, mice: Array[Mouse]) -> void:
	if _day != Clock.cycle:
		_day = Clock.cycle
		_drops = 0
	_rest -= delta
	_pause -= delta
	if _jump > 0.0:
		_vault(delta, &"carry_mouse" if state == State.CARRY else &"jump")
	elif _rescue.is_finite():
		_return(delta, _rescue, true)
	elif Clock.phase != Clock.DAY:
		_return(delta, _places.mother, false)
	elif global_position.distance_to(_cat.global_position) > 12.0 or state == State.FETCH:
		_fetch(delta)
	elif state in [State.WALK, State.LOOK]:
		_guide(delta, mice)
	elif state == State.PAW:
		_paw(delta)
	elif state in [State.PICK_UP, State.CARRY]:
		_bring(delta)
	elif state in [State.DROP, State.RETRY]:
		_retry(delta)
	else:
		_cut(delta)


func rescue(pos: Vector3) -> void:
	_rescue = pos


func _release() -> void:
	if state == State.CARRY:
		prey.on_released(global_position + global_basis.z * 0.31)
	elif state == State.PAW:
		prey.end_lesson()


func _return(delta: float, dest: Vector3, urgent: bool) -> void:
	_release()
	state = State.RESCUE if urgent else State.HOME
	if travel(dest, delta, 6.0 if urgent else 2.0, &"run" if urgent else &"walk", 0.35 if urgent else 0.04):
		face(_cat.global_position, delta)
		pose(&"idle" if urgent else &"lie_nursing")


func _fetch(delta: float) -> void:
	_release()
	state = State.FETCH
	if travel(_cat.global_position, delta, 4.5, &"run", 1.25):
		_halt()


func _halt() -> void:
	state = State.LOOK
	_pause = _rng.randf_range(1.3, 3.2)
	pose(&"idle_alt")


func _guide(delta: float, mice: Array[Mouse]) -> void:
	if global_position.distance_to(_cat.global_position) < 6.0 and _opportunity(mice):
		return
	if state == State.LOOK and _pause > 0.0:
		face(_cat.global_position, delta)
		return
	state = State.WALK
	if travel(_places.yard[_next], delta, 1.35):
		_next = (_next + 1) % _places.yard.size()
		_halt()
		if Nav._ids.has(_places.ambush) and global_position.distance_to(Nav.point_position(_places.ambush)) < 3.5:
			# Les retours depuis le verger sont longs. Attendre en retrait du repas.
			_pause = _rng.randf_range(16.0, 27.0)


func _opportunity(mice: Array[Mouse]) -> bool:
	for mouse in mice:
		var distance := global_position.distance_to(mouse.global_position)
		if mouse.state == Mouse.State.FLEE and distance < 8.0 and _places.gap.is_finite() \
				and mouse.route.passes(_places.gap) and &"cut" not in seen:
			prey = mouse
			state = State.CUT
			return true
		if _rest > 0.0 or mouse.state != Mouse.State.EAT or distance > 3.8:
			continue
		if _copied and &"drop" in seen:
			continue
		if not clear_to(mouse.global_position, 0.1):
			continue
		prey = mouse
		if _drops < 2 and (_carry_first or &"paw" in seen) and &"drop" not in seen:
			state = State.PICK_UP
			retries = 0
		else:
			state = State.PAW
			_still = 0.0
			_paw_time = 0.0
		return true
	return false


func _paw(delta: float) -> void:
	if _paw_time == 0.0:
		if prey.state != Mouse.State.EAT:
			_finish()
			return
		var behind := prey.global_position + prey.global_basis.z * 0.62
		if not travel(behind, delta, 1.8):
			return
		pose(&"paw_raised")
		prey.pause_meal(_cat)
	_paw_time += delta
	face(prey.global_position, delta)
	_witness(&"paw")
	var speed := _cat.velocity.length()
	_still = _still + delta if speed < 0.08 and _cat.global_position.distance_to(global_position) < 2.0 else 0.0
	if prey.state == Mouse.State.LISTEN:
		if _paw_time >= 6.0:
			prey.end_lesson()
			_finish()
		return
	if prey.state == Mouse.State.EAT and _still >= 0.35 and not _copied and &"paw" in seen:
		_copied = true
		Events.memory_recorded.emit(&"paw_copied", {"prey": prey.name})
	_finish()
	if _places.gap.is_finite() and prey.global_position.distance_to(_places.gap) < 6.0:
		# Laisser le prochain départ du garde-manger déclencher la coupe.
		_pause = 9.0


func _bring(delta: float) -> void:
	if state == State.PICK_UP:
		if prey.state != Mouse.State.EAT:
			_finish()
			return
		if travel(prey.global_position, delta, 2.0, &"walk", 0.30):
			_pick_up()
		return
	var dest := _places.straw - _places.outside * 0.31
	if not travel(dest, delta, 0.99, &"carry_mouse"):
		return
	face(_places.straw, delta)
	if global_basis.z.dot(_places.outside) < 0.96:
		return
	prey.on_released(_places.straw)
	_drops += 1
	state = State.DROP
	pose(&"idle")
	_witness(&"drop")
	_miss = Vector3.INF
	_pause = 2.5


func _pick_up() -> void:
	prey.carry_by_mother(self)
	state = State.CARRY
	pose(&"carry_mouse")


func _retry(delta: float) -> void:
	_witness(&"drop")
	if not prey.can_be_caught() or _pause <= 0.0:
		_finish()
		return
	if state == State.DROP:
		face(prey.global_position, delta)
		if not _miss.is_finite() or retries > 0 or _drops >= 2:
			return
		state = State.RETRY
		retries += 1
		_pause = 0.5
	# Un bond vers le dernier point vu. La souris peut déjà avoir tourné.
	if travel(_miss, delta, 5.0, &"run", 0.2):
		if global_position.distance_to(prey.global_position) <= 0.35:
			_pick_up()
		else:
			_finish()


func _cut(delta: float) -> void:
	if state == State.CUT:
		if prey.state != Mouse.State.FLEE or not prey.route.passes(_places.gap):
			_finish()
			return
		if not travel(_places.gap, delta, 6.0, &"run", 0.16):
			return
		state = State.WAIT
		_pause = 4.0
		pose(&"pounce_ready")
	face(prey.global_position, delta)
	_witness(&"cut")
	if global_position.distance_to(prey.global_position) < 0.55:
		prey.cut_off()
		_finish()
	elif _pause <= 0.0 or prey.state != Mouse.State.FLEE:
		_finish()


func _finish() -> void:
	_rest = _rng.randf_range(1.0, 2.0)
	_halt()
