extends Node

signal restart_requested(keep_legacy: bool, new_seed: int)

const Soundscape := preload("res://audio/soundscape.gd")
const Hud := preload("res://ui/hud.gd")
const PULL_BACK := 6.0
const PER_MEMORY := 4.0
const SOUNDS := {
	&"step": Soundscape.STEP, &"stalk_step": Soundscape.STALK, &"land": Soundscape.LAND,
	&"pounce_land": Soundscape.POUNCE, &"ronce_meow": Soundscape.RONCE,
	&"rustle": Soundscape.RUSTLE, &"plank": Soundscape.FALL, &"startle": Soundscape.STARTLE,
	&"squeak": Soundscape.SQUEAK, &"meow": Soundscape.MISO, &"wood": Soundscape.CREAK,
	&"run": Soundscape.RUN,
}

var elapsed := 0.0
var memories: Array[Dictionary]
var index := -1
var camera: Camera3D
var voice := AudioStreamPlayer.new()
var _start: Transform3D
var _end: Transform3D
var _hud: Hud
var _animation: AnimationTree
var _was_paused: bool


func begin(cat: Node3D, selected: Array[Dictionary]) -> void:
	memories = selected
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hud = get_tree().get_first_node_in_group(&"hud") as Hud
	if not _hud:
		_hud = preload("res://ui/Hud.tscn").instantiate()
		add_child(_hud)
	_hud.begin_sleep()
	_hud.restart_requested.connect(restart_requested.emit)
	add_child(voice)
	voice.bus = &"Effets"
	_frame_cat(cat)
	# La pose couchée et sleep_requested arrivent pendant la même étape de simulation.
	# Poursuivre son fondu d'animation sans reprendre les commandes ni la simulation.
	var players := cat.find_children("*", "AnimationTree", true, false)
	if not players.is_empty():
		_animation = players.front()
	_was_paused = get_tree().paused
	get_tree().paused = true


func album(hud: Hud, selected: Array[Dictionary]) -> void:
	_hud = hud
	_hud.prepare_album()
	_hud.restart_requested.connect(restart_requested.emit)
	memories = selected
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(voice)
	voice.bus = &"Effets"
	# Un temps de noir entre le raccord et la première phrase.
	elapsed = PULL_BACK - 0.8


func _exit_tree() -> void:
	get_tree().paused = _was_paused


func _frame_cat(cat: Node3D) -> void:
	var current := get_viewport().get_camera_3d()
	if not current:
		return
	camera = Camera3D.new()
	add_child(camera)
	camera.fov = current.fov
	camera.near = current.near
	_start = current.global_transform
	camera.global_transform = _start
	camera.make_current()
	var focus := cat.global_position + Vector3.UP * 0.16
	var back := _start.basis.z.slide(Vector3.UP).normalized()
	var goal := _start.origin + back * 2.8 + Vector3.UP * 1.65
	# Éviter de reculer dans une haie ou de traverser le toit de l'auvent.
	var space := cat.get_world_3d().direct_space_state
	for from: Vector3 in [_start.origin, focus]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, goal, 9))
		if not hit.is_empty():
			goal = hit.position + (from - hit.position).normalized() * 0.12
	var aim := focus + Vector3.UP * 0.42 - _start.basis.x * goal.distance_to(focus) * 0.20
	_end = Transform3D(Basis.looking_at(aim - goal), goal)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if index == memories.size():
		return
	elapsed += delta
	if _animation and elapsed <= PULL_BACK:
		_animation.advance(delta)
	if camera:
		camera.global_transform = _start.interpolate_with(_end, smoothstep(0.0, PULL_BACK, elapsed))
	var time := elapsed - PULL_BACK
	if time < -1e-7:
		return
	var next := mini(floori((time + 1e-7) / PER_MEMORY), memories.size())
	if next == memories.size():
		index = next
		voice.stop()
		set_process(false)
		_hud.show_menu()
		return
	if index != next:
		index = next
		_play(memories[index].kind)
	var age := time - index * PER_MEMORY
	_hud.show_memory(memories[index], smoothstep(0.0, 0.55, minf(age, PER_MEMORY - age)))


func _play(kind: StringName) -> void:
	var sound := get_tree().get_first_node_in_group(&"soundscape")
	if sound and sound.has_method(&"play_memory"):
		sound.call(&"play_memory", kind)
		return
	# Pas de nouveau noise_emitted : ni réaction animale ni sous-titre parasite.
	if SOUNDS.has(kind):
		voice.stream = SOUNDS[kind]
		voice.play()
