extends Node3D

signal finished

const Cat := preload("res://cat/cat.gd")
const Hud := preload("res://ui/hud.gd")
const Nest := preload("nest.gd")
const CLOSE := 6.0
const CUT := 2.0
const QUESTION_TIME := 1.0

var resting := false
var released := false
var confirmed := false
var elapsed := 0.0
var flashback: Nest
var _cat: Cat
var _hud: Hud
var _player: AnimationPlayer
var _camera: Camera3D
var _start: Transform3D
var _target: Transform3D
var _fov: float
var _free: float = Life.profile().sleep_after_s
var _question_time := 0.0


func begin(cat: Cat, hud: Hud) -> void:
	_cat = cat
	_hud = hud
	_player = cat.visual._player
	# Réserver la touche de repos avant les commandes normales du chat.
	process_physics_priority = cat.process_physics_priority - 1
	set_process(false)


static func can_rest(cat: Cat) -> bool:
	return cat.is_on_floor() and cat.camera.movement().is_zero_approx() \
			and not cat.is_busy() and not is_instance_valid(cat.carried) \
			and not Input.is_action_pressed(&"jump") and not _has_target(cat)


static func _has_target(cat: Cat) -> bool:
	return cat.prey_at_paws() != null or cat.nearest_interaction() != null


func _physics_process(delta: float) -> void:
	if not resting:
		var ready := can_rest(_cat)
		_hud.at_paws(Hud.REST if ready and Clock.elapsed_seconds >= _free else "", _paws())
		if ready and Input.is_action_just_pressed(&"interact"):
			_lie_down()
		return
	if not _cat.camera.movement().is_zero_approx() or Input.is_action_just_pressed(&"meow") \
			or Input.is_action_just_pressed(&"jump"):
		_rise()
		return
	if not Input.is_action_pressed(&"interact"):
		released = true
	if _has_target(_cat):
		_question_time = 0.0
		_hud.at_paws("", _paws())
		if Input.is_action_just_pressed(&"interact"):
			_rise()
			# Les commandes de Miso ne reprendront qu'au prochain pas physique.
			_cat._interact()
		return
	if Clock.elapsed_seconds < _free:
		return
	_hud.at_paws(Hud.FINAL, _paws())
	_question_time += delta
	if released and _question_time >= QUESTION_TIME and Input.is_action_just_pressed(&"interact"):
		_confirm()


func _lie_down() -> void:
	resting = true
	released = false
	_question_time = 0.0
	_cat.set_physics_process(false)
	_cat.visual._tree.active = false
	_player.play(&"knead", 0.32)
	_hud.at_paws(Hud.FINAL if Clock.elapsed_seconds >= _free else "", _paws())
	_hud.get_node("Prompts").hide()


func _rise() -> void:
	resting = false
	_player.stop()
	_cat.visual._tree.active = true
	_cat.set_physics_process(true)
	_hud.at_paws("", _paws())


func _paws() -> Vector3:
	return _cat.to_global(Vector3(0, 0.06, -0.18))


func _confirm() -> void:
	confirmed = true
	Events.memory_recorded.emit(&"last_sleep", {"position": _cat.global_position})
	Events.age_finished.emit(Life.age)
	$"../../HUD/Help".hide()
	_hud.begin_sleep()
	_frame()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(false)
	set_process(true)
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true


func _frame() -> void:
	var current := get_viewport().get_camera_3d()
	_start = current.global_transform
	_fov = current.fov
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.global_transform = _start
	_camera.near = 0.01
	_camera.make_current()
	var focus := _paws()
	var eye := focus + _cat.global_basis * Vector3(-0.44, 0.14, 0.20)
	var query := PhysicsRayQueryParameters3D.create(focus, eye, 9)
	var hit := _cat.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		eye = focus.lerp(hit.position, 0.85)
	_target = Transform3D(Basis.looking_at(focus - eye), eye)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < CLOSE:
		var t := smoothstep(0.0, CLOSE, elapsed)
		_camera.global_transform = _start.interpolate_with(_target, t)
		_camera.fov = lerpf(_fov, 39.0, t)
	elif not flashback:
		_cut()
	elif elapsed >= CLOSE + CUT:
		set_process(false)
		_hud.card("")
		finished.emit()


func _cut() -> void:
	_cat.hide()
	$"../../World/Lumiere".set_phase(Clock.DAY)
	flashback = Nest.new()
	add_child(flashback)
	flashback.match_cut(_player.current_animation_position / _player.current_animation_length)
	for fact in Legacy.journal:
		if fact.age == &"nest" and fact.id == &"brother_bumped":
			$"../../Soundscape".brother()
			break
