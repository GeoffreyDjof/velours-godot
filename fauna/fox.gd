extends "res://fauna/animal.gd"
const Animal := preload("res://fauna/animal.gd")

const Places := preload("res://family/places.gd")
const MODEL := preload("res://assets/faune/renard/Renard.tscn")
const REACH := 0.44
enum State { PATROL, HUNT, DOOR, CORNER, RETREAT }

var state := State.PATROL
var cornered: Node3D
var seen := false
var escaped := false
var _cat: Node3D
var _places: Places
var _next := 0
var _step := 1
var _wait := 0.0
var _arrival := 0.0
var _last := Vector3.ZERO
var _outside := false
var _to: StringName


func setup(cat: Node3D, places: Places) -> void:
	_cat = cat
	_places = places
	var rng := Seed.rng_for(&"fauna", &"fox")
	_next = rng.randi_range(0, places.circuit.size() - 1)
	_step = 1 if rng.randi_range(0, 1) else -1
	_arrival = Clock.DAY_SECONDS + rng.randf_range(0.0, 20.0)
	height = 0.4
	species = layout_script.get_script_constant_map().get("FOX", 8)
	dress(MODEL)
	global_position = places.circuit[_next]
	_from = _nearest(global_position)
	_last = _cat.global_position


# Changer de direction à un sommet seulement, même si la cible bouge en chemin.
func _waypoint(dest: Vector3) -> Vector3:
	if _to:
		var point := Nav.point_position(_to)
		if ((point - global_position) * FLAT).length() > 0.001:
			return point
		_from = _to
		_to = &""
	var route := Nav.path(_from, _nearest(dest), species, name)
	if route.is_empty():
		return Vector3.INF
	_to = route[1] if route.size() > 1 else _last_link(dest)
	if not _to:
		return Vector3.INF
	var next := Nav.point_position(_to)
	if _places.sheltered(next) or not clear_to(next, height * 0.82):
		_to = &""
		return Vector3.INF
	return next


# La cible peut se trouver sur la première moitié d'une liaison, plus près
# du sommet actuel que du suivant. Rester sur cet axe jusqu'au contact.
func _last_link(dest: Vector3) -> StringName:
	if not clear_to(dest, height * 0.82):
		return &""
	var start := Nav._ids[_from]
	for end in Nav._graph.get_point_connections(start):
		var edge := Nav.Graph.edge(start, end)
		if (Nav._graph.masks[edge] & species) == 0:
			continue
		var point := Nav._graph.get_point_position(end)
		var near := Geometry3D.get_closest_point_to_segment(dest, global_position, point)
		if near.distance_to(dest) <= REACH:
			return Nav._names[end]
	return &""


func advance(delta: float, siblings: Array[Animal]) -> void:
	_wait -= delta
	if state == State.PATROL and Clock.phase != Clock.DAY and Clock.elapsed_seconds >= _arrival:
		state = State.HUNT
	if state == State.PATROL or state == State.RETREAT:
		_patrol(delta)
	elif state == State.HUNT:
		_hunt(delta, siblings)
	else:
		face(_cat.global_position if state == State.DOOR else cornered.global_position, delta)
		if _wait <= 0.0:
			cornered = null
			state = State.RETREAT
	_observe()
	_last = _cat.global_position


func _patrol(delta: float) -> void:
	var flee := state == State.RETREAT
	var clip := &"flee" if flee else &"walk"
	if travel(_places.circuit[_next], delta, 8.12 if flee else 1.67, clip, 0.001) or blocked:
		_next = posmod(_next + _step, _places.circuit.size())
		state = State.PATROL
		if flee:
			_arrival = Clock.elapsed_seconds + 60.0


func _hunt(delta: float, siblings: Array[Animal]) -> void:
	var closest := INF
	var target: Node3D
	for child: Node3D in [_cat] + siblings:
		if _places.sheltered(child.global_position):
			continue
		var distance := global_position.distance_to(child.global_position)
		if distance < closest:
			closest = distance
			target = child
	if target and target.global_position.distance_to(_places.door) < 0.55:
		target = null
	var dest := target.global_position if target else _places.threshold
	if not travel(dest, delta, 3.22, &"trot", REACH if target else 0.06) and not blocked:
		return
	cornered = target if not blocked else null
	state = State.CORNER if cornered else State.DOOR
	_wait = 3.0 if cornered else 7.0
	pose(&"sniff")


func _observe() -> void:
	if not seen and global_position.distance_to(_cat.global_position) < 12.0 and clear_to(_cat.global_position, 0.14):
		seen = true
		Events.memory_recorded.emit(&"fox_seen", {"position": global_position})
	if state not in [State.HUNT, State.DOOR, State.CORNER]:
		_outside = false
		return
	if not _places.inside(_cat.global_position):
		_outside = true
	elif _outside and not escaped and seen:
		var near := Geometry3D.get_closest_point_to_segment(_places.door, _last, _cat.global_position)
		if near.distance_to(_places.door) < _places.door_radius:
			escaped = true
			Events.memory_recorded.emit(&"fox_escaped_under_door", {"position": near})
		_outside = false
