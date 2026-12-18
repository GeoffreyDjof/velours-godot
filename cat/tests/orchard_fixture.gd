extends Node

const SCENE := preload("res://cat/tests/CatOrchard.tscn")
const CAT := preload("res://cat/cat.gd")
const Ground := preload("res://world/terrain.gd")

var cat: CAT
var pear: Node3D
var bowl: Node3D
var subtitles: Array[String] = []
var _seed := Seed.game_seed
var _time := Clock.elapsed_seconds
var _clock_running := Clock.is_physics_processing()
var _pressed: Array[StringName] = []


func _ready() -> void:
	Seed.game_seed = 1234
	Clock.elapsed_seconds = 0.0
	Clock.set_physics_process(false)
	var orchard := SCENE.instantiate()
	add_child(orchard)
	cat = orchard.get_node("Cat")
	pear = get_tree().get_first_node_in_group(&"pear_tree")
	bowl = get_tree().get_first_node_in_group(&"bowl")
	Events.subtitle.connect(_subtitle)


func _subtitle(text: String, source: Node, seconds: float) -> void:
	if source != cat and source != bowl:
		return
	assert(seconds > 0.0)
	if source == bowl:
		assert(text == "Tintement de la gamelle", text)
	else:
		var skill: Variant = CAT.FIRST_USE.find_key(text)
		assert(skill != null and cat._skills.get(skill, false) and not subtitles.has(text), text)
	subtitles.append(text)


func _exit_tree() -> void:
	for action in _pressed:
		Input.action_release(action)
	Seed.game_seed = _seed
	Clock.elapsed_seconds = _time
	Clock.set_physics_process(_clock_running)
	Nav.clear()


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _press(action: StringName) -> void:
	Input.action_press(action)
	_pressed.append(action)


func _hold(action: StringName, frames: int) -> void:
	_press(action)
	await _ticks(frames)
	Input.action_release(action)


func _place(point: Vector3) -> void:
	cat.global_position = Ground.at(point.x, point.z) + Vector3.UP * 0.01
	await _ticks(5)
	assert(cat.is_on_floor())


func _clip() -> StringName:
	var tree := cat.visual.find_children("*", "AnimationTree", true, false)[0] as AnimationTree
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/pose/playback")
	return playback.get_current_node()
