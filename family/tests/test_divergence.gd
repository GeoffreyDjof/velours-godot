extends "fixture.gd"

var _events: Array[Array] = []
var _gestures := 0
var _turns: Array[Vector3] = []
var _arrival := INF
var _at_door := false


func _mark_gaps() -> void:
	super()
	_marker(&"passage_haie", Vector3(3, 0, -2)).add_to_group(&"tomcat_gap")


func _record(kind: StringName, detail: Variant) -> void:
	_events.append([roundi(Clock.elapsed_seconds * 1000.0), kind, detail])


func _observe() -> void:
	# Relever le premier tour aux repères réellement atteints.
	for point in family.places.circuit:
		if point not in _turns and fox.position.distance_to(point) < 0.01:
			_turns.append(point)
			_record(&"circuit", point)
	if fox.state == Fox.State.HUNT and not is_finite(_arrival):
		_arrival = Clock.elapsed_seconds
		_record(&"arrivee", fox.position)
	if fox.state == Fox.State.DOOR and not _at_door:
		_at_door = true
		_record(&"seuil", fox.position)
	while _gestures < mother.seen.size():
		_record(&"geste", mother.seen[_gestures])
		_gestures += 1


func _memory(id: StringName, _data: Dictionary) -> void:
	# Un geste ou un changement d'état peut précéder le souvenir dans le même pas.
	_observe()
	_record(&"souvenir", id)


func _life(value: int) -> Dictionary:
	start(&"kitten", value)
	_events = []
	_gestures = 0
	_turns.clear()
	_arrival = INF
	_at_door = false
	_record(&"breche", family.places.gap)
	_observe()
	Events.memory_recorded.connect(_memory)
	mouse.position = Vector3.FORWARD * 0.09
	mouse.rotation.y = PI
	# Même marche pour les dix graines, puis retour au nid dès l'approche du renard.
	for tick in 390 * 60:
		var goal := Vector3(0.42, 0, -0.8) if tick < 180 else DOOR
		if Clock.elapsed_seconds >= _arrival + 0.5:
			goal = NEST
		cat.position = cat.position.move_toward(goal, 0.025)
		steps(Fauna.STEP)
		_observe()
		if _at_door and fact(&"fox_escaped_under_door"):
			break
	Events.memory_recorded.disconnect(_memory)
	assert(_turns.size() >= 2 and _gestures > 0 and fact(&"fox_seen"))
	assert(_arrival >= Clock.DAY_SECONDS and _arrival <= Clock.DAY_SECONDS + 20.0 + Fauna.STEP)
	assert(_at_door and fact(&"fox_escaped_under_door"))
	return {"litter": family.litter.members, "events": _events}


func test_same_pilot_gives_at_least_four_sequences_and_replays_each_seed() -> void:
	var sequences: Array[Array] = []
	var encounters: Array[Array] = []
	var sizes: Array[int] = []
	for value in range(1234, 1244):
		var run := _life(value)
		print("Rencontres (ms) · ", value, " · ", run.events)
		assert(run == _life(value), str(value))
		sizes.append(run.litter.size())
		if run.events not in sequences:
			sequences.append(run.events)
		# Une heure ou une position d'arrivée différente ne suffit pas à elle seule.
		var order := []
		for event: Array in run.events:
			order.append(event[1] if event[1] in [&"arrivee", &"seuil"] else event.slice(1))
		if order not in encounters:
			encounters.append(order)
	assert(3 in sizes and 4 in sizes)
	print("Divergence · ", sequences.size(), " suites sur 10 graines · ", encounters.size(), " sans horaires")
	assert(sequences.size() >= 4 and encounters.size() >= 4)
