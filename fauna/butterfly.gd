extends CharacterBody3D

signal lifted(pos: Vector3)

enum State { PERCH, FLUTTER, BURST, HELD, NIGHT }

const Carry := preload("res://fauna/carry.gd")
const FLY := &"Flying"
const REST := &"Sitting1"
const FLOWER_HEIGHT := 0.22
const OFFSETS := [Vector3.ZERO, Vector3(0.29, 0, 0.18), Vector3(-0.25, 0, 0.26),
	Vector3(0.13, 0, -0.31), Vector3(-0.38, 0, -0.16), Vector3(0.41, 0, -0.15),
	Vector3(-0.02, 0, 0.38), Vector3(-0.24, 0, -0.41)]

var state := State.PERCH
var _rng: RandomNumberGenerator
var _flowers: Array[Node]
var _perch := Vector3.INF
var _taken: Dictionary
var _start: Vector3
var _target: Vector3
var _elapsed := 0.0
var _duration := 0.0
var _phase := 0.0
var _carrier: Node3D
var _wings: StandardMaterial3D
@onready var _player: AnimationPlayer = $Model/AnimationPlayer


func populate(rng: RandomNumberGenerator, flowers: Array[Node], taken: Dictionary) -> void:
	_rng = rng
	_flowers = flowers
	_taken = taken
	var mesh: MeshInstance3D = $Model.find_child("Butterfly", true, false)
	_wings = mesh.get_active_material(0).duplicate()
	_wings.emission_texture = _wings.albedo_texture
	_wings.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_wings.emission = Color("ffce65")
	_wings.emission_energy_multiplier = 1.65
	mesh.set_surface_override_material(0, _wings)
	_player.get_animation(FLY).loop_mode = Animation.LOOP_LINEAR
	_perch = _flower()
	global_position = _perch
	_land()


func _flower() -> Vector3:
	var count := _flowers.size() * OFFSETS.size()
	var start := _rng.randi_range(0, count - 1)
	for i in count:
		var index := (start + i) % count
		var patch: Node3D = _flowers[index % _flowers.size()]
		var offset: Vector3 = OFFSETS[floori(float(index) / _flowers.size())]
		var pos := patch.global_position + offset + Vector3.UP * FLOWER_HEIGHT
		if not _taken.has(pos):
			_taken.erase(_perch)
			_taken[pos] = true
			return pos
	return _perch


func _land() -> void:
	state = State.NIGHT if Clock.phase == Clock.NIGHT else State.PERCH
	_duration = _rng.randf_range(2.0, 5.0)
	_elapsed = 0.0
	rotation = Vector3(0, _rng.randf_range(-PI, PI), 0)
	_player.play(REST, 0.08)


func _fly(to: Vector3, seconds: float, mode: State) -> void:
	state = mode
	_wings.emission_enabled = mode == State.BURST
	_start = global_position
	_target = to
	_duration = seconds
	_elapsed = 0.0
	_phase = _rng.randf_range(0, TAU)
	_player.play(FLY, 0.05, _rng.randf_range(1.7, 2.4))


func _forage() -> void:
	_perch = _flower()
	_fly(_perch, 0.65 + global_position.distance_to(_perch) / 1.65, State.FLUTTER)


func startled_by(pos: Vector3, radius: float) -> bool:
	if Clock.phase == Clock.NIGHT or state not in [State.PERCH, State.FLUTTER]:
		return false
	if global_position.distance_squared_to(pos) >= radius * radius:
		return false
	_burst()
	return true


func _burst() -> void:
	var side := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf_range(-PI, PI))
	var lift := _rng.randf_range(1.35, 2.0)
	_fly(global_position + side * 0.85 + Vector3.UP * lift, 1.05, State.BURST)
	lifted.emit(global_position)


func think() -> void:
	if state == State.HELD:
		return
	if Clock.phase == Clock.NIGHT:
		if state == State.PERCH:
			_land()
		elif state == State.BURST or (state == State.FLUTTER and _duration - _elapsed > 1.0):
			_fly(_perch, 0.85, State.FLUTTER)
		return
	if state == State.NIGHT or (state == State.PERCH and _elapsed >= _duration):
		_forage()


func advance(delta: float) -> void:
	_elapsed += delta
	if state == State.HELD:
		_follow_paws()
		if _elapsed >= 1.0 - 1e-8:
			on_released(global_position)
			Events.prey_released.emit(self, global_position)
		return
	if state != State.FLUTTER and state != State.BURST:
		return
	var t := minf(1.0, _elapsed / _duration)
	var arc := sin(PI * t)
	var wave := _elapsed * 10.0 + _phase
	var drift := Vector3(0.13 * cos(wave), 0.24 + 0.085 * sin(wave * 1.7), 0.11 * sin(wave))
	global_position = _start.lerp(_target, t) + drift * arc
	var pitch := -arc * (0.95 if state == State.BURST else 0.32)
	var roll := sin(wave) * (0.8 if state == State.BURST else 0.3)
	rotation = Vector3(pitch, atan2(_start.x - _target.x, _start.z - _target.z), roll)
	if t >= 1.0:
		if state == State.BURST:
			_forage()
		else:
			_land()


func can_be_caught() -> bool:
	return state != State.HELD


func on_caught(by: Node3D) -> void:
	state = State.HELD
	_elapsed = 0.0
	_wings.emission_enabled = false
	_carrier = by
	collision_layer = 0
	_player.play(&"Sitting2")
	_follow_paws()


func _follow_paws() -> void:
	if not is_instance_valid(_carrier):
		on_released(global_position)
		return
	global_transform = Carry.pose(_carrier)


func on_released(pos: Vector3) -> void:
	_carrier = null
	collision_layer = 4
	global_position = pos
	_burst()
