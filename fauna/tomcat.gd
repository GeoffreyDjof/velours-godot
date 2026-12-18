extends "res://fauna/animal.gd"

const MODEL := preload("res://assets/chats/matou/Matou.tscn")
enum State { AWAY, GUARD, THREAT, CHASE, SWIPE, YIELD }

var state := State.AWAY
var faced := false
var gap: Vector3
var _cat: Node3D
var opponent: Node3D
var _rng := Seed.rng_for(&"fauna", &"tomcat")
var _pause := 0.0
var _cooldown := 0.0
var _retreat: Vector3


func setup(cat: Node3D, place: Vector3) -> void:
	_cat = cat
	gap = place
	global_position = gap
	dress(MODEL)
	hide()


func advance(delta: float, brother: Node3D) -> void:
	_pause -= delta
	_cooldown -= delta
	if Clock.phase != Clock.DUSK:
		hide()
		state = State.AWAY
		return
	if state == State.AWAY:
		show()
		global_position = gap
		state = State.GUARD
	match state:
		State.GUARD: _guard(delta, brother)
		State.THREAT:
			face(opponent.global_position, delta)
			if _pause <= 0.0:
				_decide()
		State.CHASE:
			if _pause <= 0.0:
				_end()
			elif travel(opponent.global_position, delta, 4.5, &"run", 0.45):
				pose(&"attack")
				state = State.SWIPE
				_pause = 0.60
		State.SWIPE:
			if _pause <= 0.0:
				_end()
		State.YIELD:
			if travel(_retreat, delta, 2.0):
				face(_cat.global_position, delta)
				pose(&"sit")
			if _pause <= 0.0:
				_end()


func _guard(delta: float, brother: Node3D) -> void:
	if not travel(gap, delta, 2.0):
		return
	pose(&"sit")
	if _cooldown > 0.0:
		return
	if brother and brother.global_position.distance_to(gap) <= 1.35:
		opponent = brother
	elif _cat.global_position.distance_to(gap) <= 2.0:
		opponent = _cat
		if not faced:
			faced = true
			Events.memory_recorded.emit(&"tomcat_faced", {"position": gap})
	else:
		return
	state = State.THREAT
	_pause = _rng.randf_range(1.0, 1.6)
	pose(&"threat")


func _decide() -> void:
	if opponent == _cat and _rng.randf() < 0.5:
		state = State.YIELD
		_retreat = gap - global_basis.z * 2.5
		_pause = 6.0
	else:
		state = State.CHASE
		_pause = 2.0


func _end() -> void:
	state = State.GUARD
	_cooldown = 4.0
